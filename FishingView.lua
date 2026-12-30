local _, F = ...
local Fish = F.Fishing

local function duration(seconds)
    return ('%d:%02d'):format(math.floor(seconds/60),math.floor(seconds%60))
end

-- Use the client's localized food effect, including any well-fed bonus.
local function foodEffect(id)
    local data = C_TooltipInfo and C_TooltipInfo.GetItemByID and C_TooltipInfo.GetItemByID(id)
    local prefix = ITEM_SPELL_TRIGGER_ONUSE or 'Use:'
    for _,line in ipairs(data and data.lines or {}) do
        local value = line.leftText
        if value and value:find(prefix,1,true) then return value end
    end
    local _,spell
    if C_Item.GetItemSpell then _,spell = C_Item.GetItemSpell(id) end
    if spell and C_Spell and C_Spell.GetSpellDescription then
        return C_Spell.GetSpellDescription(spell)
    end
end

function Fish.Build(host,ui)
    local view = CreateFrame('Frame',nil,host)
    view:Hide(); view:SetAllPoints()
    local w,h = host:GetWidth(),host:GetHeight()
    local split = math.floor(w*.65)
    ui.fill(view,0,0,w,h,.057,.053,.048,1)
    ui.fill(view,0,0,w,61,.19,.16,.12,.55)
    ui.fill(view,split,62,w-split,h-90,.14,.12,.10,.55)
    local function text(x,y,width,title)
        local t = ui.cell(view,x,y,width,title and 'GameFontNormalSmall' or 'GameFontHighlightSmall')
        if title then t:SetText(title) end
        return t
    end
    local function button(x,title)
        local b = CreateFrame('Button',nil,view,'UIPanelButtonTemplate')
        b:SetPoint('TOPLEFT',x,-8); b:SetSize(112,24); b:SetText(title)
        return b
    end
    local sort = button(186,'Sort: Price')
    text(310,14,w-490,'Lowest buyouts before fees, not sales')
    text(15,74,185,'Fish'); text(204,74,86,'Each'); text(294,74,92,'Per 20')
    text(390,74,split-398,'Example spots')
    local x,width = split+12,w-split-24
    local selected,page
    text(x,74,width,'Cooking')
    local source = text(x,95,width)
    text(x,262,width,'Last trip at current prices')
    local trip,summary = text(x,282,width),text(x,299,width)
    text(x,326,width,'By zone  •  Estimated value per hour')
    text(x,344,width):SetText('Rates start at 5 min of timed catches.')
    text(12,h-20,w-24,'Click a fish to check its buyout.   •   Scroll for more.   •   * Partial value   •   Times are minutes:seconds.')

    local function list(left,top,size,step,columns)
        local area = CreateFrame('Frame',nil,view)
        area:SetPoint('TOPLEFT',left,-top); area:SetSize(size,h-top-28)
        local lines,offset,data = {},0,{}
        for i=1,math.floor((h-top-28)/step) do
            local y = top+(i-1)*step
            if i%2 == 1 then ui.fill(view,left,y,size,step,.4,.35,.27,.15) end
            lines[i] = columns(y+6,area,y-top,size,step)
        end
        local function draw(rows)
            data = rows or data
            offset = math.max(0,math.min(offset,#data-#lines))
            for i,line in ipairs(lines) do line(data[offset+i]) end
        end
        area:EnableMouseWheel(true)
        area:SetScript('OnMouseWheel',function(_,d) offset=offset-d*3; draw() end)
        return function(rows,reset)
            if reset then offset=0 end
            draw(rows)
        end
    end
    local function refreshPrices() view:Refresh() end
    view:SetScript('OnHide',F.CancelCheck)
    local fish = list(7,94,split-14,39,function(y,area,top,size,step)
        local button = CreateFrame('Button',nil,area)
        button:SetPoint('TOPLEFT',0,-top); button:SetSize(size,step)
        button:SetHighlightTexture('Interface/QuestFrame/UI-QuestTitleHighlight')
        button:SetScript('OnClick',function(b)
            if selected ~= b.itemID then selected,page = b.itemID,1 end
            F.CheckOutput(b.itemID,refreshPrices)
        end)
        local status = text(204,y+14,182)
        local icon = ui.icon(view,15,y,26)
        local name = ui.label(view,48,y,152)
        local each,stack = text(204,y,86),text(294,y,92)
        local spot = ui.label(view,390,y,split-398)
        return function(row)
            button.itemID = row and row.id
            button:SetShown(row ~= nil)
            status:SetText(row and F.PriceStatus(row.id) or '')
            icon:SetTexture(row and (C_Item.GetItemIconByID(row.id) or 134400) or nil)
            name:SetText(row and (row.id == selected and '|cffffce67'..row.name..'|r' or row.name) or '')
            each:SetText(row and ui.gold(row.price) or '')
            stack:SetText(row and ui.gold(row.price and row.price*20) or '')
            spot:SetText(row and row.spot or '')
        end
    end)
    local nextRecipe = CreateFrame('Button',nil,view,'UIPanelButtonTemplate')
    nextRecipe:SetPoint('TOPRIGHT',-12,-68); nextRecipe:SetSize(94,23)
    nextRecipe:SetScript('OnClick',function()
        page = page+1
        refreshPrices()
    end)
    local dish = CreateFrame('Button',nil,view,'UIPanelButtonTemplate')
    dish:SetPoint('TOPLEFT',x,-112); dish:SetSize(width,24)
    dish:SetScript('OnClick',function(b)
        F.CheckRecipe(b.row,refreshPrices)
    end)
    dish:SetScript('OnEnter',function(b)
        GameTooltip:SetOwner(b,'ANCHOR_RIGHT')
        GameTooltip:SetItemByID(b.itemID)
        GameTooltip:Show()
    end)
    dish:SetScript('OnLeave',function() GameTooltip:Hide() end)
    local prices,check = text(x,140,width),text(x,157,width)
    local benefit = ui.label(view,x,175,width)
    benefit:SetMaxLines(6)
    local function cooking()
        F.waiting = {}
        local recipes,available = {},false
        if selected then recipes,available = F.FishRecipes(selected) end
        if page and page > #recipes then page = 1 end
        local row = recipes[page]
        nextRecipe:SetShown(#recipes > 1)
        if #recipes > 1 then nextRecipe:SetText(('Next (%d/%d)'):format(page,#recipes)) end
        dish:SetShown(row ~= nil)
        source:SetText(selected and Fish.items[selected][1] or 'Choose a fish to see recipes and effects.')
        if not row then
            prices:SetText(''); check:SetText('')
            if not selected then benefit:SetText('')
            elseif not available then benefit:SetText('Open Cooking to load recipes.')
            else benefit:SetText('No matches in the available recipes.') end
            return
        end
        dish.row,dish.itemID = row,row.itemID
        dish:SetText(row.name)
        prices:SetText('Each: '..ui.gold(row.sale)..'   •   Profit/craft: '..ui.profit(row.profit))
        check:SetText(F.RecipeStatus(row))
        benefit:SetText(foodEffect(row.itemID) or 'Hover over the dish for its effect.')
    end

    local zones = list(split+5,364,w-split-10,46,function(y)
        local zone,details = text(x,y,width),text(x,y+17,width)
        return function(row)
            zone:SetText(row and row.zone or '')
            local rate = row and row.seconds < 300 and 'Timing...' or ui.gold(row and row.rate)
            details:SetText(row and (duration(row.seconds)..'   •   '..row.count..' fish   •   '..rate..(row.rate and row.partial and '*' or '')) or '')
        end
    end)
    local byName = false
    function view:Refresh(reset)
        local rows,totals,last = Fish.Rows(byName)
        fish(rows,reset); zones(totals); cooking()
        trip:SetText(last and last.zone or (IsFishingLoot and 'No catches yet.' or 'Fishing loot API unavailable.'))
        summary:SetText(last and (duration(last.seconds)..'   •   '..last.count..' fish   •   '..ui.gold(last.value)..(last.partial and '*' or '')) or (IsFishingLoot and 'Loot fish to start tracking a trip.' or ''))
    end
    sort:SetScript('OnClick',function(b)
        byName = not byName
        b:SetText(byName and 'Sort: Name' or 'Sort: Price'); view:Refresh(true)
    end)
    return view
end
