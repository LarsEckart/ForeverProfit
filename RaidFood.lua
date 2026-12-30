local _, F = ...
local Raid = {}
F.RaidFood = Raid

-- Buffed/Items.lua bonuses and Forever Cooking recipes. Each craft makes one.
-- Keep this shortlist usable even without Cooking or either recipe addon.
local foods = {
    {13934,'Mightfish Steak','+40 Attack Power',{13893,1,2692,1,3713,1}},
    {13932,'Poached Sunscale Salmon','+40 Attack Power',{13760,1}},
    {20452,'Smoked Desert Dumplings','+20 Strength',{20424,1,3713,1}},
    {250070,'Bear Bruscitti','+20 Strength',{3730,3,3713,3}},
    {250071,'Steaming Stag Steak','+20 Strength',{5471,3,3713,4}},
    {250069,'Flank au Poivre','+20 Agility',{12203,3,3713,3}},
    {250072,'Swiftstrike Steak','+20 Agility',{12202,3,3713,2}},
    {13933,'Lobster Stew','+28 Spell Power',{13888,1,159,1}},
    {13935,'Baked Salmon','+28 Spell Power',{13889,1,3713,1}},
    {249870,"Sage's Tea",'+44 Healing',{8766,1,13465,2}},
    {250068,'Savory Turtle Stew','+20 Stamina',{3712,3,3713,3}},
    {250081,'Clam Linguine','+20 Stamina',{7974,3,3713,4}},
}

-- Group each dish with its inputs so the first complete result appears early.
local function searches()
    local ids,seen = {},{}
    local function add(id)
        if not seen[id] then ids[#ids+1] = id; seen[id] = true end
    end
    for _,food in ipairs(foods) do
        add(food[1])
        for i=1,#food[4],2 do add(food[4][i]) end
    end
    return ids
end

local function cost(mats,results)
    local total = 0
    for i=1,#mats,2 do
        local id,count = mats[i],mats[i+1]
        local tiers = results[id]
        if tiers == nil then return nil,'Pending' end
        if not tiers then return nil,'Failed' end
        local price = F.Buy(id,count,tiers)
        if not price then return nil,'Short' end
        total = total+price
    end
    return total
end

local function compare(a,b)
    if a.profit == b.profit then return a.name < b.name end
    return (a.profit or -math.huge) > (b.profit or -math.huge)
end

function Raid.Rows(results,complete)
    local rows = {}
    for _,food in ipairs(foods) do
        local row = {id=food[1],name=food[2],buff=food[3]}
        local tiers = results[row.id]
        if tiers == nil then row.saleStatus = 'Pending'
        elseif not tiers then row.saleStatus = 'Failed'
        elseif not tiers[2] then row.saleStatus = 'No listing'
        else row.sale = tiers[2] end
        row.cost,row.costStatus = cost(food[4],results)
        if row.sale and row.cost then
            row.profit = row.sale*(1-F.Provider.PROFIT_AH_CUT)-row.cost
            if row.cost > 0 then row.roi = row.profit/row.cost end
        end
        rows[#rows+1] = row
    end
    if complete then table.sort(rows,compare) end
    return rows
end

function Raid.Build(host,ui)
    local view = CreateFrame('Frame',nil,host)
    view:Hide(); view:SetAllPoints()
    local w,h = host:GetWidth(),host:GetHeight()
    ui.fill(view,0,0,w,h,.057,.053,.048,1)
    ui.fill(view,0,0,w,61,.19,.16,.12,.55)
    ui.fill(view,8,66,w-16,23,.36,.28,.16,.36)
    local status = ui.cell(view,192,14,w-320,'GameFontNormal')
    local refresh = CreateFrame('Button',nil,view,'UIPanelButtonTemplate')
    refresh:SetPoint('TOPRIGHT',-10,-8); refresh:SetSize(108,24); refresh:SetText('Refresh')
    ui.cell(view,92,39,w-100,'GameFontHighlightSmall'):SetText('One craft per dish   •   Known vendor prices included   •   Profit after 5% AH fee')
    ui.cell(view,12,h-20,w-24,'GameFontHighlightSmall'):SetText('Buyouts are asking prices.   Short = not enough ingredients.   Failed = no fresh price.   Refresh to retry.')
    local function columns(y,header)
        local font = header and 'GameFontNormalSmall' or 'GameFontHighlightSmall'
        return {
            name=ui.cell(view,48,y,192,font),buff=ui.cell(view,242,y,w-622,font),
            cost=ui.cell(view,w-378,y,96,font,true),sale=ui.cell(view,w-277,y,96,font,true),
            profit=ui.cell(view,w-176,y,99,font,true),roi=ui.cell(view,w-74,y,56,font,true),
        }
    end
    local header = columns(72,true)
    header.name:SetText('Raid food'); header.buff:SetText('Benefit')
    header.cost:SetText('Cost'); header.sale:SetText('Buyout')
    header.profit:SetText('Profit'); header.roi:SetText('ROI')
    local lines,ids = {},searches()
    local step = math.floor((h-120)/#foods)
    local size = math.min(step-4,26)
    for i=1,#foods do
        local top = 92+(i-1)*step
        if i%2 == 1 then ui.fill(view,8,top,w-16,step,.4,.35,.27,.15) end
        local line = columns(top+(step-12)/2)
        line.icon = ui.icon(view,14,top+(step-size)/2,size)
        lines[i] = line
    end
    local function run()
        local results = {}
        refresh:Disable()
        F.CheckList(ids,results,function()
            local done,failed = 0,0
            for _,tiers in pairs(results) do
                done = done+1
                if not tiers then failed = failed+1 end
            end
            local complete = done == #ids
            if complete then
                refresh:Enable()
                status:SetText(('Finished %s   •   %d checks   •   %d failed'):format(date('%H:%M:%S'),done,failed))
            else
                status:SetText(('Checking buyouts: %d / %d'):format(done,#ids))
            end
            for i,row in ipairs(Raid.Rows(results,complete)) do
                local line = lines[i]
                line.icon:SetTexture(C_Item.GetItemIconByID(row.id) or 134400)
                line.name:SetText(row.name); line.buff:SetText(row.buff)
                line.cost:SetText(row.costStatus or ui.gold(row.cost))
                line.sale:SetText(row.saleStatus or ui.gold(row.sale))
                line.profit:SetText(ui.profit(row.profit))
                line.roi:SetText(row.roi and ('%.0f%%'):format(row.roi*100) or '--')
            end
        end)
    end
    view:SetScript('OnShow',run)
    view:SetScript('OnHide',F.CancelCheck)
    refresh:SetScript('OnClick',run)
    return view
end
