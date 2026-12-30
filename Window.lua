local _, F = ...
local L = F.Provider
local profession
local toolbar, fishing
local host, panel, tab, status, hint, skill, learned, sortButton
local rows, buttons, offset, sortKey = {}, {}, 0, 'profit'
local selected, queued, scroll, child
local function gold(copper)
    if not copper then return '--' end
    local n = math.floor(math.abs(copper)+0.5)
    local s = (n >= 10000 and math.floor(n/10000)..'g ' or '') ..
        (n >= 100 and math.floor(n/100)%100 ..'s ' or '') .. n%100 ..'c'
    return copper < 0 and '|cffff7777-'..s..'|r' or s
end

local function label(parent,x,y,w,font)
    local t = parent:CreateFontString(nil,'OVERLAY',font or 'GameFontHighlightSmall')
    t:SetPoint('TOPLEFT',x,-y); t:SetWidth(w); t:SetJustifyH('LEFT')
    return t
end

local pending, position
local reagents, fields, rules = {}, {}, {}
local muted, amber, green, red = '|cffb9b6aa', '|cffffce67', '|cff79e69a', '|cffff8980'
local function profit(n)
    if not n then return muted..'--|r' end
    return (n > 0 and green..'+' or n < 0 and red or '')..gold(n)..'|r'
end

local function route(row)
    if row.route == 'DE' then return 'Disenchant' end
    if row.route == 'AH' then return 'Sell item' end
    return 'No estimate'
end

local function fill(parent,x,y,w,h,r,g,b,a)
    local t = parent:CreateTexture(nil,'BACKGROUND')
    t:SetPoint('TOPLEFT',x,-y); t:SetSize(w,h)
    t:SetColorTexture(r,g,b,a)
    return t
end

local function icon(parent,x,y,size)
    local t = parent:CreateTexture(nil,'ARTWORK')
    t:SetSize(size,size); t:SetPoint('TOPLEFT',x,-y)
    t:SetTexCoord(.07,.93,.07,.93)
    return t
end

local function texture(id)
    local _,_,_,_,_,_,_,_,_,art = L.API.ItemInfo(id)
    return art or 134400
end

local function cell(parent,x,y,width,font,right)
    local t = label(parent,x,y,width,font)
    t:SetWordWrap(false)
    if right then t:SetJustifyH('RIGHT') end
    return t
end

local function amount(t,text)
    t:SetFontObject('GameFontHighlight')
    t:SetText(text)
    if t:IsTruncated() then t:SetFontObject('GameFontHighlightSmall') end
end

local function inBuy()
    local ah = AuctionHouseFrame
    return not ah.GetDisplayMode or not AuctionHouseFrameDisplayMode or
        ah:GetDisplayMode() == AuctionHouseFrameDisplayMode.Buy
end

local function search()
    if not pending or not inBuy() then return end
    local name = pending
    pending = nil
    local bar = AuctionHouseFrame.SearchBar
    bar.SearchBox:SetText('"'..name..'"')
    bar:StartSearch()
end

local function closeProfit(restoreTab)
    if not host:IsShown() then return end
    host:Hide()
    if not tab then return end
    PanelTemplates_DeselectTab(tab)
    if restoreTab then
        local ah = AuctionHouseFrame
        local selected = ah.Tabs and ah.Tabs[PanelTemplates_GetSelectedTab(ah)]
        if selected then PanelTemplates_SelectTab(selected) end
    end
end

local function findItem(b)
    local name = b.searchName or L.API.ItemInfo(b.itemID) or L.db.IDToName[b.itemID]
    if not name then print('ForeverProfit: Item name still loading. Try again.'); return end
    GameTooltip:Hide()
    closeProfit(true)
    pending = name
    if inBuy() then search()
    else print('ForeverProfit: Click Buy to search for '..name..'.') end
end

local function buyButton(parent)
    local ah = AuctionHouseFrame
    -- Forward the actual player click to Blizzard, not SetDisplayMode from addon code.
    local buy = ah.BuyTab or AuctionHouseFrameBuyTab or (ah.Tabs and ah.Tabs[1])
    local b = CreateFrame('Button',nil,parent,buy and 'SecureActionButtonTemplate' or nil)
    if buy then
        b:SetAttribute('type','click')
        b:SetAttribute('clickbutton',buy)
        b:SetAttribute('useOnKeyDown',false)
        b:RegisterForClicks('LeftButtonUp')
        b:SetScript('PostClick',findItem)
    else b:SetScript('OnClick',findItem) end
    return b
end

local function reagentButton()
    local b = buyButton(child)
    b:SetWidth(child:GetWidth())
    b:SetHighlightTexture('Interface/QuestFrame/UI-QuestTitleHighlight')
    b.art = icon(b,0,4,29)
    b.text = label(b,36,3,b:GetWidth()-36,'GameFontHighlight')
    b.value = cell(b,b:GetWidth()-92,3,92,'GameFontHighlight',true)
    b.sub = label(b,36,20,b:GetWidth()-36)
    b.sub:SetSpacing(2); b.sub:SetTextColor(.77,.75,.7)
    b:SetScript('OnEnter',function(self)
        GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
        GameTooltip:SetItemByID(self.itemID)
        GameTooltip:Show()
    end)
    b:SetScript('OnLeave',function() GameTooltip:Hide() end)
    return b
end

-- Reuse widgets as selection and prices change. Only the detail pane scrolls here.
local function detail(row)
    for _,pool in ipairs({reagents, fields, rules}) do
        for _,widget in ipairs(pool) do widget:Hide() end
    end
    local width = child:GetWidth()
    local y, index, line, rule = 2, 0, 0, 0
    local function field(x,top,w,text,font,right)
        line = line+1
        local t = fields[line] or label(child,0,0,w)
        fields[line] = t
        t:SetFontObject(font or 'GameFontHighlight')
        t:SetPoint('TOPLEFT',x,-top)
        t:SetWidth(w); t:SetJustifyH(right and 'RIGHT' or 'LEFT')
        t:SetSpacing(2); t:SetText(text); t:Show()
        return t:GetStringHeight()
    end
    local function note(text)
        y = y + field(0,y,width,muted..text..'|r','GameFontHighlightSmall')+5
    end
    local function pair(title,value,emphasis)
        local split = math.floor(width*.53)
        local font = emphasis and 'GameFontNormal' or 'GameFontHighlight'
        local left = field(0,y,split-4,title,font)
        local right = field(split,y,width-split,value,emphasis and 'GameFontHighlightLarge' or 'GameFontHighlight',true)
        y = y + math.max(left,right)+6
    end
    local function heading(title)
        rule = rule+1
        local bar = rules[rule] or fill(child,0,0,width,1,.72,.56,.27,.55)
        rules[rule] = bar
        bar:SetPoint('TOPLEFT',0,-y-5); bar:Show()
        y = y+14
        y = y+field(0,y,width,title,'GameFontNormal')+7
    end
    local function itemLine(id,name,sub,total,bound)
        index = index + 1
        local b = reagents[index] or reagentButton()
        reagents[index], b.itemID = b, id
        b:SetEnabled(not bound)
        b.art:SetTexture(texture(id))
        b.text:SetWidth(width-37-(total and 94 or 0))
        b.text:SetText((bound and '' or '|cff91d5ff')..name..'|r')
        b.value:SetText(total or '')
        local h = math.max(14,b.text:GetStringHeight())
        b.sub:SetPoint('TOPLEFT',36,-h-5); b.sub:SetText(sub or '')
        b:SetPoint('TOPLEFT',0,-y)
        b:SetHeight(math.max(38,h+b.sub:GetStringHeight()+11))
        b:Show()
        y = y + b:GetHeight()
    end
    if not row then
        note('Select a recipe to see its cost and estimated profit.')
    else
        local name = L.API.ItemInfo(row.itemID) or L.db.IDToName[row.itemID] or row.name
        local subtitle = L.ProfessionName(row.line)..(row.learned and '' or '  •  '..amber..'Unlearned|r')
        itemLine(row.itemID,name..(row.made > 1 and ' x '..row.made or ''),subtitle,nil,row.bound)
        y = y+4
        if row.profit then
            pair(row.profit < 0 and 'Est. loss per craft' or 'Est. profit per craft',profit(row.profit),true)
            note(route(row)..'  •  '..(row.roi and ('%.0f%% return on cost'):format(row.roi*100) or 'Return unknown'))
        else
            pair('Profit per craft',muted..'Unknown|r',true)
            note(not row.cost and 'Missing reagent prices or insufficient supply.' or 'No priced sale route.')
        end
        heading('Price breakdown')
        note(F.RecipeStatus(row))
        if row.bound then note('This item cannot be auctioned.')
        else
            pair('Buyout per item',gold(row.sale))
            pair('Sale after 5% fee',gold(row.ah))
        end
        if row.de then pair('Disenchant, net',gold(row.de))
        elseif row.deReason then note('Disenchant: '..row.deReason) end
        pair('Cost to craft',gold(row.cost))
        if row.de then note('Disenchant value uses estimated Classic yields after the 5% fee. Check skill and eligibility.') end
        heading('Reagents per craft')
        for _,m in ipairs(row.materials) do
            local mat = L.API.ItemInfo(m.id)
            if not mat then F.waiting[m.id] = true end
            local source = m.source == 'Both' and 'AH + vendor' or m.source
            local unit = m.price and m.count > 1 and '  •  '..gold(m.price/m.count)..' each (avg)' or ''
            itemLine(m.id,m.count..' x '..(mat or L.db.IDToName[m.id] or ('Item '..m.id)),source..unit,gold(m.price))
        end
        if not row.learned then
            local learning = F.Learning(row)
            heading('Learn this recipe  •  Skill '..row.rank)
            if learning.trainer then
                local rank = learning.trainerRank
                pair('Trainer'..(learning.reference and ' (est.)' or ''),gold(learning.trainer))
                if rank and rank ~= row.rank then note('Trainer requires skill '..rank) end
            elseif not learning.books[1] then
                note(type(learning.hint) == 'string' and learning.hint ~= '' and learning.hint or 'Source unknown')
            end
            for _,book in ipairs(learning.books) do
                local info = {}
                if book.rank and book.rank ~= row.rank then info[#info+1] = 'Requires skill '..book.rank end
                if book.hint then info[#info+1] = book.hint end
                if book.vendor then info[#info+1] = 'Vendor'..(book.reference and ' (est.)' or '')..': '..gold(book.vendor) end
                info[#info+1] = book.bound and 'Bound' or 'AH: '..(book.auction and gold(book.auction) or 'No cached price')
                itemLine(book.id,book.name,table.concat(info,'\n'),nil,book.bound)
            end
            if learning.cost == 0 then note('No learning fee.')
            elseif learning.cost then
                pair('Learn via '..learning.source,gold(learning.cost))
                note(learning.crafts and ('Crafts to break even: '..learning.crafts)
                    or (row.profit and 'No payback at this profit.' or 'Payback unknown.'))
            else note('Learning cost and payback unknown.') end
            note('One-time costs are excluded from profit per craft.')
        end
    end
    local sid = row and row.sid
    local previous = child.sid == sid and scroll:GetVerticalScroll() or 0
    child.sid = sid
    child:SetHeight(y+8)
    scroll:SetVerticalScroll(math.min(previous,math.max(0,y+8-scroll:GetHeight())))
end

local function draw()
    local active
    for i,b in ipairs(buttons) do
        local r = rows[i+offset]
        b.row = r
        b:SetShown(r ~= nil)
        if r then
            local focused = r.sid == selected
            b.shade:SetColorTexture(1,.74,.28,focused and .19 or (i%2)*.045)
            b.stripe:SetShown(focused)
            if focused then active = r end
            b.art:SetTexture(texture(r.itemID))
            b.name:SetText((focused and amber or '')..r.name..'|r')
            b.sub:SetText(r.learned and muted..L.ProfessionName(r.line)..'|r' or amber..'Unlearned|r')
            local chance = r.chance or 0
            local color = chance == 1 and '|cffffa144' or chance >= .5 and '|cffffdf62' or chance > 0 and green or muted
            b.chance:SetText(r.chance and (color..math.ceil(chance*100)..'% skill-up|r') or r.difficulty or 'Unknown')
            amount(b.cost,gold(r.cost))
            amount(b.profit,profit(r.profit))
            b.method:SetText(muted..route(r)..'|r')
            amount(b.roi,r.roi and string.format('%.0f%%',r.roi*100) or '--')
        end
    end
    if not active and rows[1+offset] then selected = rows[1+offset].sid; return draw() end
    position:SetText(#rows > 0 and ('%d–%d of %d'):format(offset+1,math.min(#rows,offset+#buttons),#rows) or '')
    detail(active)
end

local scanButton, scanTimer, requested, lastScanTime, scanBar

local function scanState()
    local scanner = F.Scanner()
    if not scanner then return nil, 'Full scans unavailable.' end
    if scanner:Busy() or L.AHScanRunning then
        return nil, 'Scanning AH... Showing previous prices until the shared scan is recorded.', 'Scanning...'
    end
    if not F.standalone and not L.db.CaptureOtherScans then
        return nil, 'Enable Record other addons\' full scans in /plh > Prices.'
    end
    if scanner.ResolveSource and scanner:ResolveSource().key ~= 'self' then
        return nil, 'Use /cu source self to share a full scan.'
    end
    local left = math.max(scanner:CooldownLeft(),F.ScanCooldown())
    if left > 0 then
        local existing = F.ExistingScan and F.ExistingScan()
        if existing then
            return existing, 'Read the listings already in memory without a new AH request.', 'Read existing scan'
        end
        return nil, nil, ('Scan AH (%d:%02d)'):format(math.floor(left/60), left%60)
    end
    return scanner
end

local function stopTimer()
    if scanTimer then scanTimer:Cancel(); scanTimer = nil end
end

local function updateScan()
    if not toolbar or not toolbar:IsVisible() then return end
    local scanner, message, caption = scanState()
    scanButton:SetText(caption or 'Scan AH')
    scanButton:SetEnabled(scanner ~= nil)
    local progress, fraction = F.ScanProgress()
    scanBar:SetShown(progress ~= nil)
    status:SetShown(not progress)
    if progress then
        scanBar:SetValue(fraction)
        scanBar.text:SetText(progress)
    end
    if caption and not scanTimer then
        scanTimer = C_Timer.NewTicker(1,updateScan)
    elseif not caption then stopTimer() end
    local db = L.db
    if requested and db.AHScanTime ~= requested.previous then requested = nil end
    if F.scanFailure then message = F.scanFailure end
    if not message and requested then
        message = 'No new shared prices received. Previous prices kept.'
    end
    if not message and db.AHScanTime and db.AHMarketVersion == 1 then
        local mins = math.max(0,math.floor((L.API.Clock()-db.AHScanTime)/60))
        message = 'Full scan: '..mins..' min ago   •   '..(F.standalone and 'ForeverProfit' or 'ProfLevelHelper   •   Market unverified')
    end
    status:SetText(message or 'No prices yet. Click Scan AH.')
end

local function startScan()
    local scanner = scanState()
    if scanner then
        F.CancelCheck()
        if fishing and fishing:IsShown() then fishing:Refresh() end
        requested = {previous=L.db.AHScanTime}
        scanner:Start(false)
    end
    updateScan()
end
local function refresh()
    if not toolbar or not toolbar:IsVisible() then return end
    if lastScanTime ~= L.db.AHScanTime then
        lastScanTime = L.db.AHScanTime
        F.ResetChecks()
    end
    if fishing and fishing:IsShown() then fishing:Refresh(); updateScan(); return end
    local missing, any
    rows, missing, any = F.Rows(skill:GetChecked(),learned:GetChecked(),sortKey,profession)
    updateScan()
    if not any then hint:SetText('No supported crafting professions found on this character.')
    elseif missing ~= '' then hint:SetText('Open to verify learned recipes: '..missing)
    elseif #rows == 0 then hint:SetText('No matches. Try clearing filters or check your skill cap.')
    else hint:SetText('Click a recipe to check output and ingredient prices. Click a blue item name to search the AH.') end
    if selected then
        for i,r in ipairs(rows) do
            if r.sid == selected then
                if i <= offset or i > offset+#buttons then offset = i-1 end
                break
            end
        end
    end
    offset = math.max(0,math.min(offset,#rows-#buttons))
    draw()
end

local function schedule()
    if queued or not toolbar or not toolbar:IsVisible() then return end
    queued = true
    C_Timer.After(0.25,function() queued = false; refresh() end)
end

local function reset()
    offset, selected = 0, nil; refresh()
end
local function check(x,text,on)
    local b = CreateFrame('CheckButton',nil,panel,'UICheckButtonTemplate')
    b:SetPoint('TOPLEFT',x,-5); b:SetChecked(on); b:SetScript('OnClick',reset)
    label(panel,x+32,14,145,'GameFontHighlight'):SetText(text)
    return b
end

local function build(ah)
    host = CreateFrame('Frame',nil,ah); host:Hide()
    host:SetPoint('TOPLEFT',5,-24); host:SetPoint('BOTTOMRIGHT',-5,28)
    -- Sell draws its item and Post button above the rest of the form. Cover
    -- both without hiding the form or clearing the player's pending sale.
    local level = ah:GetFrameLevel()+30
    for _,sell in pairs({ah.ItemSellFrame,ah.CommoditiesSellFrame}) do
        for _,control in pairs({sell.ItemDisplay,sell.PostButton}) do
            level = math.max(level,control:GetFrameLevel()+1)
        end
    end
    host:SetFrameLevel(level); host:EnableMouse(true)
    panel = CreateFrame('Frame',nil,host); panel:SetAllPoints()
    local w,h = panel:GetWidth(),panel:GetHeight()
    local split = math.floor(w*.56)
    local listWidth = split-14
    local rowHeight = 42
    local bg = panel:CreateTexture(nil,'BACKGROUND'); bg:SetAllPoints(); bg:SetColorTexture(.057,.053,.048,1)
    fill(panel,0,0,w,61,.19,.16,.12,.55)
    fill(panel,0,61,w,1,.75,.59,.32,.6)
    fill(panel,split,62,w-split,h-90,.14,.12,.10,.55)
    fill(panel,split,62,1,h-90,.75,.59,.32,.55)
    fill(panel,0,h-28,w,1,.75,.59,.32,.42)
    -- Leave room for the Auction House portrait in the upper-left corner.
    local switch = CreateFrame('Button',nil,host,'UIPanelButtonTemplate')
    switch:SetFrameLevel(host:GetFrameLevel()+6)
    switch:SetPoint('TOPLEFT',88,-8); switch:SetSize(90,24); switch:SetText('Crafting v')
    local flips,raidFood
    local ui = {cell=cell,label=label,fill=fill,icon=icon,gold=gold,profit=profit,buyButton=buyButton}
    local function choose(name)
        if name == 'Flipping' and not flips then flips = F.Flips.Build(host,ui) end
        if name == 'Fishing' and not fishing then fishing = F.Fishing.Build(host,ui) end
        if name == 'Raid Food' and not raidFood then raidFood = F.RaidFood.Build(host,ui) end
        switch:SetText(name..' v')
        panel:SetShown(name == 'Crafting')
        if flips then flips:SetShown(name == 'Flipping') end
        if fishing then fishing:SetShown(name == 'Fishing') end
        if raidFood then raidFood:SetShown(name == 'Raid Food') end
        if name == 'Flipping' or name == 'Raid Food' then toolbar:Hide()
        elseif toolbar:IsShown() then refresh()
        else toolbar:Show() end
    end
    switch:SetScript('OnClick',function(b)
        MenuUtil.CreateContextMenu(b,function(_,menu)
            for _,name in ipairs({'Crafting','Flipping','Fishing','Raid Food'}) do
                menu:CreateButton(name,function() choose(name) end)
            end
        end)
    end)
    local controlsX = 184
    skill = check(controlsX,'Skill-ups only',true)
    learned = check(controlsX+137,'Learned recipes only',false)
    sortButton = CreateFrame('Button',nil,panel,'UIPanelButtonTemplate')
    sortButton:SetPoint('TOPRIGHT',-170,-8); sortButton:SetSize(124,24); sortButton:SetText('Sort: Profit')
    sortButton:SetScript('OnClick',function(b)
        sortKey = sortKey == 'profit' and 'roi' or 'profit'
        b:SetText(sortKey == 'profit' and 'Sort: Profit' or 'Sort: ROI'); reset()
    end)
    -- Crafting and Fishing read the same snapshot and share one scan control.
    toolbar = CreateFrame('Frame',nil,host); toolbar:SetAllPoints()
    toolbar:SetFrameLevel(host:GetFrameLevel()+3)
    scanButton = CreateFrame('Button',nil,toolbar,'UIPanelButtonTemplate')
    scanButton:SetPoint('TOPRIGHT',-6,-9)
    scanButton:SetSize(156,22)
    scanButton:SetText('Scan AH')
    scanButton:SetScript('OnClick',startScan)
    status = label(toolbar,92,39,w-100,'GameFontNormalSmall')
    scanBar = CreateFrame('StatusBar',nil,toolbar)
    scanBar:SetPoint('TOPLEFT',92,-35)
    scanBar:SetPoint('TOPRIGHT',-8,-35)
    scanBar:SetHeight(20)
    scanBar:SetStatusBarTexture('Interface\\TargetingFrame\\UI-StatusBar')
    scanBar:SetStatusBarColor(.12,.48,.32)
    scanBar:SetMinMaxValues(0,1)
    local track = scanBar:CreateTexture(nil,'BACKGROUND')
    track:SetAllPoints()
    track:SetColorTexture(.06,.06,.05,.95)
    scanBar.text = scanBar:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
    scanBar.text:SetPoint('CENTER')
    scanBar:Hide()
    hint = cell(panel,13,h-19,w-145,'GameFontHighlightSmall')
    position = cell(panel,w-132,h-19,117,'GameFontNormalSmall',true)
    fill(panel,7,67,listWidth,24,.36,.28,.16,.36)
    local nameWidth = listWidth-270
    local costX,profitX,roiX = listWidth-216,listWidth-136,listWidth-52
    local function header(x,width,title)
        cell(panel,7+x,73,width,'GameFontNormalSmall',true):SetText(title)
    end
    local professionButton = CreateFrame('Button',nil,panel,'UIPanelButtonTemplate')
    professionButton:SetPoint('TOPLEFT',10,-67)
    professionButton:SetSize(costX-6,24)
    professionButton:SetText('All professions v')
    professionButton:SetScript('OnClick',function(b)
        MenuUtil.CreateContextMenu(b,function(_,menu)
            local function option(line,name)
                menu:CreateRadio(name,function() return profession == line end,function()
                    profession = line
                    b:SetText(name..' v')
                    reset()
                end)
            end
            option(nil,'All professions')
            local lines = {}
            for line in pairs(L.LearnedProfessions()) do lines[#lines+1] = line end
            table.sort(lines,function(a,b) return L.ProfessionName(a) < L.ProfessionName(b) end)
            for _,line in ipairs(lines) do option(line,L.ProfessionName(line)) end
        end)
    end)
    header(costX,75,'Cost')
    header(profitX,80,'Profit')
    header(roiX,46,'ROI')
    for i=1,math.max(1,math.floor((h-121)/rowHeight)) do
        local b = CreateFrame('Button',nil,panel); buttons[i] = b
        b:SetPoint('TOPLEFT',7,-93-(i-1)*rowHeight); b:SetSize(listWidth,rowHeight)
        b.shade = b:CreateTexture(nil,'BACKGROUND'); b.shade:SetAllPoints()
        b.stripe = fill(b,0,1,3,rowHeight-2,1,.77,.3,1)
        b:SetHighlightTexture('Interface/QuestFrame/UI-QuestTitleHighlight')
        b.art = icon(b,8,6,30)
        b.name = cell(b,45,6,nameWidth,'GameFontHighlight')
        b.sub = cell(b,45,23,nameWidth-80,'GameFontHighlightSmall')
        b.chance = cell(b,45+nameWidth-78,23,78,'GameFontHighlightSmall',true)
        b.cost = cell(b,costX,14,75,'GameFontHighlight',true)
        b.profit = cell(b,profitX,6,80,'GameFontHighlight',true)
        b.method = cell(b,profitX,23,80,'GameFontHighlightSmall',true)
        b.roi = cell(b,roiX,14,46,'GameFontHighlight',true)
        b:SetScript('OnEnter',function(self)
            if self.name:IsTruncated() or self.sub:IsTruncated() or self.cost:IsTruncated() or self.profit:IsTruncated() or self.roi:IsTruncated() then
                local r = self.row
                GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
                GameTooltip:SetText(r.name)
                GameTooltip:AddLine(L.ProfessionName(r.line))
                GameTooltip:AddDoubleLine('Cost',gold(r.cost))
                GameTooltip:AddDoubleLine('Profit',profit(r.profit))
                if r.roi then GameTooltip:AddDoubleLine('Return on cost',('%.0f%%'):format(r.roi*100)) end
                GameTooltip:Show()
            end
        end)
        b:SetScript('OnLeave',function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
        b:SetScript('OnClick',function(self)
            selected = self.row.sid
            F.CheckRecipe(self.row,refresh,draw)
        end)
    end
    panel:EnableMouseWheel(true)
    panel:SetScript('OnMouseWheel',function(_,d)
        offset = math.max(0,math.min(offset-d*3,#rows-#buttons)); draw()
    end)
    scroll = CreateFrame('ScrollFrame',nil,panel,'UIPanelScrollFrameTemplate')
    scroll:SetPoint('TOPLEFT',split+14,-74); scroll:SetPoint('BOTTOMRIGHT',-30,35)
    child = CreateFrame('Frame',nil,scroll); child:SetSize(w-split-46,1)
    scroll:SetScrollChild(child)
    host:SetScript('OnShow',function() pending = nil end)
    toolbar:SetScript('OnShow',refresh)
    toolbar:SetScript('OnHide',stopTimer)
    panel:SetScript('OnHide',F.CancelCheck)
    if CheapUpgrades and CheapUpgrades.Scanner and CheapUpgrades.Scanner.Start then
        hooksecurefunc(CheapUpgrades.Scanner,'Start',updateScan)
    end
    hooksecurefunc(ah,'SetDisplayMode',function()
        if pending then C_Timer.After(0,search) end
    end)
    F.ScanChanged = schedule
    if not F.standalone then hooksecurefunc(L,'CancelScan',schedule) end
end

local function attach()
    local ah = AuctionHouseFrame
    if not ah or panel then return end
    build(ah)
    local lib = LibStub and LibStub('LibAHTab-1-0',true)
    if lib then lib:CreateTab('ForeverProfit',host,'Profit','ForeverProfit'); return end
    local tabs = ah.Tabs or {}
    local last = CheapUpgradesAHTab_alts or CheapUpgradesAHTab_upgrades or tabs[#tabs] or AuctionHouseFrameAuctionsTab
    tab = CreateFrame('Button','ForeverProfitTab',ah,'AuctionHouseFrameDisplayModeTabTemplate')
    tab:SetText('Profit'); PanelTemplates_TabResize(tab,20,nil,70); PanelTemplates_DeselectTab(tab)
    if last then tab:SetPoint('TOPLEFT',last,'TOPRIGHT',3,0) else tab:SetPoint('TOPLEFT',ah,'BOTTOMLEFT',415,2) end
    tab:SetScript('OnClick',function()
        if host:IsShown() then closeProfit(true); return end
        -- Change only the tab artwork. Blizzard still owns the active mode.
        for _,button in ipairs(tabs) do PanelTemplates_DeselectTab(button) end
        host:Show(); PanelTemplates_SelectTab(tab)
    end)
    local function close() closeProfit(true) end
    hooksecurefunc(ah,'SetDisplayMode',close)
    ah:HookScript('OnHide',close)
    for _,b in pairs({CheapUpgradesAHTab_upgrades,CheapUpgradesAHTab_alts}) do
        b:HookScript('OnClick',function() closeProfit(false) end)
    end
end

local events = CreateFrame('Frame')
for _,event in ipairs({'AUCTION_HOUSE_SHOW','AUCTION_HOUSE_CLOSED','SKILL_LINES_CHANGED','TRADE_SKILL_LIST_UPDATE','GET_ITEM_INFO_RECEIVED'}) do events:RegisterEvent(event) end
events:SetScript('OnEvent',function(_,event,id)
    if event == 'AUCTION_HOUSE_CLOSED' then pending, requested = nil, nil; stopTimer()
    elseif event == 'AUCTION_HOUSE_SHOW' then C_Timer.After(0,attach)
    elseif event ~= 'GET_ITEM_INFO_RECEIVED' or (F.waiting and F.waiting[id]) then schedule() end
end)
