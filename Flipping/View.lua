local _, F = ...
local M = F.Flips
local goldText, dim, green = '|cffffce67','|cffb9b6aa','|cff79e69a'

local function tooltip(b)
    GameTooltip:SetOwner(b,'ANCHOR_RIGHT')
    GameTooltip:SetHyperlink(b.row.item.link)
    GameTooltip:Show()
end
local function leave() GameTooltip:Hide() end

function M.Build(host,ui)
    local view = CreateFrame('Frame',nil,host)
    view:Hide(); view:SetAllPoints()
    local w,h = host:GetWidth(),host:GetHeight()
    local split = math.floor(w*.56)
    local width = w-split-26
    local function text(x,y,size,title,font,right)
        local t = ui.cell(view,x,y,size,font or 'GameFontNormalSmall',right)
        t:SetText(title)
        return t
    end
    ui.fill(view,0,0,w,h,.057,.053,.048,1)
    ui.fill(view,0,0,w,61,.19,.16,.12,.55)
    ui.fill(view,split,62,w-split,h-90,.14,.12,.10,.55)
    ui.fill(view,split,62,1,h-90,.75,.59,.32,.5)
    ui.fill(view,0,h-28,w,1,.75,.59,.32,.42)
    local rank
    local function silver(x,title,labelWidth,initial,minimum)
        text(x,14,labelWidth,title,'GameFontHighlightSmall')
        local box = CreateFrame('EditBox',nil,view,'InputBoxTemplate')
        box:SetPoint('TOPLEFT',x+labelWidth+5,-8); box:SetSize(32,23); box:SetAutoFocus(false)
        box:SetNumeric(true); box:SetMaxLetters(3); box:SetNumber(initial)
        text(x+labelWidth+40,14,12,'s')
        local value = initial
        box:SetScript('OnEnterPressed',function(b) b:ClearFocus() end)
        box:SetScript('OnEscapePressed',function(b) b:SetNumber(value); b:ClearFocus() end)
        box:SetScript('OnEditFocusLost',function(b)
            value = math.min(500,math.max(minimum,b:GetNumber()))
            b:SetNumber(value); rank()
        end)
        return function() return value*100 end
    end
    local maxBuy = silver(187,'Max buy',48,20,1)
    local minProfit = silver(292,'Min profit',57,30,0)
    local resale = silver(406,'Resale cap',60,99,1)
    local first = CreateFrame('CheckButton',nil,view,'UICheckButtonTemplate')
    first:SetPoint('TOPLEFT',519,-4)
    text(551,14,100,'Breakpoints only','GameFontHighlightSmall')
    local scan = CreateFrame('Button',nil,view,'UIPanelButtonTemplate')
    scan:SetPoint('TOPRIGHT',-8,-8); scan:SetSize(125,24)
    local status = text(92,39,w-100,'')
    local hint = text(12,h-19,w-136,'','GameFontHighlightSmall')
    local position = text(w-124,h-19,112,'',nil,true)
    local buttons, peers, rows, all = {}, {}, {}, {}
    local offset, selected = 0,nil
    local snapshot, ticker, loading, missing, retry
    local info = CreateFrame('Frame',nil,view)
    info:SetPoint('TOPLEFT',split+13,-72); info:SetSize(width,h-105)
    local function line(y,font)
        return ui.cell(info,0,y,width,font or 'GameFontHighlightSmall')
    end
    local name, stats, level = line(0,'GameFontNormal'),line(23),line(42)
    local target, cost, net = line(73,'GameFontHighlight'),line(94),line(115,'GameFontHighlight')
    local basis = line(138)
    local reason = line(164)
    local heading = line(191,'GameFontNormal')
    local context = line(211)
    local find = ui.buyButton(info)
    find:SetSize(width,25); find:SetPoint('BOTTOM',0,1)
    ui.fill(find,0,0,width,25,.16,.25,.32,1)
    find:SetHighlightTexture('Interface/QuestFrame/UI-QuestTitleHighlight')
    ui.cell(find,10,5,width-20,'GameFontHighlight'):SetText('|cff80ceffFind in Buy  >  Verify current price|r')
    find:SetScript('OnEnter',tooltip); find:SetScript('OnLeave',leave)
    for i=1,math.max(1,math.floor((h-367)/23)) do
        local b = CreateFrame('Button',nil,info)
        b:SetSize(width,22); b:SetPoint('TOPLEFT',0,-231-(i-1)*23)
        b.title = ui.cell(b,0,3,width-85)
        b.ask = ui.cell(b,width-83,3,83,'GameFontHighlightSmall',true)
        b:SetScript('OnEnter',tooltip); b:SetScript('OnLeave',leave)
        peers[i] = b
    end
    local function detail(r)
        info:SetShown(r ~= nil)
        if not r then return end
        local item = r.item
        name:SetText(item.name); stats:SetText(item.stats)
        level:SetText(('Requires %d   •   %s'):format(item.level,r.first == item.level and green..'First known level for these stats|r' or 'Same stats from level '..r.first))
        target:SetText('Modeled sale: '..goldText..ui.gold(r.target)..'|r')
        cost:SetText('Buy '..ui.gold(r.buy)..'   +   AH cut '..ui.gold(r.fee))
        net:SetText('If sold: '..ui.profit(r.profit)..('   (%.0f%% ROI)'):format(100*r.roi))
        local basisText = 'At your cap'
        if r.target < resale() then
            basisText = r.next == r.second and '1c below identical copy' or '1c below equivalent gear'
        end
        basis:SetText(dim..basisText..' • excludes lost deposits|r')
        if r.second then
            reason:SetText(('Next identical: %s  •  %d left after buying'):format(ui.gold(r.second),r.copies-1))
        else reason:SetText('No other identical copies in this scan.') end
        local n = 0
        for _,other in ipairs(r.peers) do
            if M.Comparable(r,other) then
                n = n+1
                local b = peers[n]
                if b then
                    b.row = other; b:Show()
                    b.title:SetText(other.item.level..'   '..other.item.name)
                    b.ask:SetText(ui.gold(other.buy))
                end
            end
        end
        for i=n+1,#peers do peers[i]:Hide() end
        heading:SetText(n == 0 and 'No equivalent gear listed' or ('Equivalent gear: %d of %d'):format(math.min(n,#peers),n))
        context:SetText(n == 0 and (r.second and 'Only identical copies to compare.' or 'Your cap is not evidence of demand.') or 'Same type and bonus stats • up to level '..math.min(25,item.level+3))
        find.row,find.searchName = r,item.name
    end

    text(14,73,split-213,'Level 5–25 greens','GameFontNormal')
    text(split-194,74,78,'Buy',nil,true)
    text(split-108,74,94,'Profit if sold',nil,true)
    local function draw()
        offset = math.max(0,math.min(offset,#rows-#buttons))
        local active
        for i,b in ipairs(buttons) do
            local r = rows[offset+i]
            b.row = r; b:SetShown(r ~= nil)
            if r then
                local item = r.item
                if item == selected then active = r end
                b.shade:SetColorTexture(1,.74,.28,item == selected and .19 or (i%2)*.045)
                b.art:SetTexture(item.art or 134400)
                b.name:SetText(item.name)
                b.stats:SetText((item.level == r.first and '|TInterface/TargetingFrame/UI-RaidTargetingIcon_1:12|t ' or '')..'Lv '..item.level..'   '..item.stats)
                b.buy:SetText(ui.gold(r.buy)); b.net:SetText(ui.profit(r.profit))
                local gap = r.discount
                b.gap:SetText(not gap and dim..'No match|r' or gap > 0 and green..('%.0f%% below|r'):format(100*gap) or 'Not cheaper')
                b.roi:SetText(('%.0f%% ROI'):format(100*r.roi))
            end
        end
        if not active and rows[1+offset] then selected = rows[1+offset].item; return draw() end
        detail(active)
        hint:SetText(loading and 'Matching stats and saved prices...' or #rows > 0 and 'Ranked by profit and ROI. Star = earliest known level. Asks are not sales.' or #all > 0 and 'No matches. Raise Max buy, lower Min profit or clear Breakpoints only.' or 'No priced matches yet.')
        position:SetText(#rows > 0 and ('%d–%d of %d'):format(offset+1,math.min(#rows,offset+#buttons),#rows) or '')
    end
    for i=1,math.max(1,math.floor((h-121)/43)) do
        local b = CreateFrame('Button',nil,view)
        buttons[i] = b
        b:SetPoint('TOPLEFT',7,-93-(i-1)*43); b:SetSize(split-14,43)
        b.shade = ui.fill(b,0,0,split-14,43,0,0,0,0)
        b:SetHighlightTexture('Interface/QuestFrame/UI-QuestTitleHighlight')
        b.art = ui.icon(b,5,6,30)
        b.name = ui.cell(b,42,6,split-247,'GameFontHighlight')
        b.stats = ui.cell(b,42,24,split-247)
        b.buy = ui.cell(b,split-201,6,78,'GameFontHighlight',true)
        b.gap = ui.cell(b,split-201,24,78,'GameFontHighlightSmall',true)
        b.net = ui.cell(b,split-115,6,94,'GameFontHighlight',true)
        b.roi = ui.cell(b,split-115,24,94,'GameFontHighlightSmall',true)
        b:SetScript('OnEnter',tooltip); b:SetScript('OnLeave',leave)
        b:SetScript('OnClick',function() selected = b.row.item; draw() end)
    end
    rank = function()
        offset = 0
        rows = M.Rank(all,resale(),first:GetChecked(),F.Provider.PROFIT_AH_CUT or .05,maxBuy(),minProfit())
        draw()
    end
    first:SetScript('OnClick',rank)
    view:EnableMouseWheel(true)
    view:SetScript('OnMouseWheel',function(_,d) offset = offset-d*3; draw() end)

    local function refresh()
        local cu, saved = M.Source()
        local prices, reading = M.Competition(cu,saved)
        local scanner = cu and cu.Scanner
        local busy = scanner and scanner:Busy()
        local left = scanner and scanner:CooldownLeft() or 0
        local source = scanner and scanner.ResolveSource and scanner:ResolveSource()
        local shared = source and source.key ~= 'self'
        scan:SetEnabled(cu ~= nil and not busy and not shared and left == 0)
        scan:SetText(busy and 'Scanning...' or left > 0 and ('Scan AH (%d:%02d)'):format(math.floor(left/60),left%60) or 'Scan AH')
        local msg = not cu and 'Enable CheapUpgrades and reload to use Flipping.' or not saved and 'No saved prices.' or
            ('Last saved scan: %d min ago'):format(math.max(0,math.floor((GetServerTime()-saved.time)/60)))
        if reading then msg = msg..' • Checking identical listings...'
        elseif busy then msg = msg..' • Waiting for new prices'
        elseif shared then msg = msg..' • Use /cu source self for full scans.'
        elseif saved and not prices then msg = msg..' • Run a full scan to check identical copies.'
        elseif cu and left > 0 and (cu.db.lastScan or 0) > (saved and saved.time or 0) then
            msg = msg..' • No newer scan received'
        elseif cu and not saved then msg = msg..' Run a full AH scan.' end
        if not prices and snapshot then
            M.Cancel()
            snapshot,loading,missing,all = nil,false,nil,{}
            rank()
        elseif prices and (prices ~= snapshot or retry) then
            if prices ~= snapshot then all = {} end
            snapshot,loading,missing,retry = prices,true,nil,false
            rank()
            M.Load(cu,prices,function(results,skipped,bases,variants)
                all,loading = results,false
                if skipped > 0 then missing = (' • Unresolved: %d bases, %d variants'):format(bases,variants) end
                rank()
            end)
        end
        if prices and prices.omitted > 0 then msg = msg..' • Incomplete items skipped: '..prices.omitted end
        if missing then msg = msg..missing end
        status:SetText(msg)
    end
    scan:SetScript('OnClick',function() CheapUpgrades.Scanner:Start(false); refresh() end)
    view:SetScript('OnShow',function() draw(); refresh(); ticker = C_Timer.NewTicker(1,refresh) end)
    view:SetScript('OnHide',function()
        ticker:Cancel(); M.Cancel()
        retry = loading or missing ~= nil
        loading = false
    end)
    return view
end
