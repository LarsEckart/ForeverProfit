-- Run from ForeverProfit with lua5.1 tests/providers.lua. Simulate the event
-- boundary, not the AH panel or the server's actual profession coverage.
local frames, timers, now, requests, timeout, elapsed
function GetTime() return elapsed end
function CreateFrame()
    local f = {}
    function f:RegisterEvent(event) self[event] = true end
    function f:UnregisterEvent(event) self[event] = nil end
    function f:SetScript(_,fn) self.run = fn end
    frames[#frames+1] = f
    return f
end
local function fire(event,...)
    for _,f in ipairs(frames) do if f[event] then f:run(event,...) end end
end
function hooksecurefunc(obj,key,after)
    local old = obj[key]
    obj[key] = function(...) old(...); after(...) end
end
function GetServerTime() return now end
function GetProfessions() return 1 end
function GetProfessionInfo() return 'Tailoring',nil,60,75,nil,nil,2948 end
C_Item = {GetItemInfo=function() return 'Cloth' end}
C_TradeSkillUI = {
    GetBaseProfessionInfo=function() return {professionID=197} end,
    GetAllRecipeIDs=function() return {123} end,
    GetRecipeInfo=function() return {learned=true,maxTrivialLevel=80} end,
    GetRecipeSchematic=function() return {outputItemID=22, reagentSlotSchematics={
        {quantityRequired=10,reagents={{itemID=11}}}}} end,
}
C_Timer = {After=function(delay,fn)
    if delay == 120 then timeout = fn
    elseif delay < 2 then
        timers[#timers+1] = function() elapsed = elapsed+delay; fn() end
    end
end}
local tickers = {}
function C_Timer.NewTicker(delay,fn)
    local ticker = {delay=delay,run=fn,due=elapsed+delay}
    function ticker:Cancel() tickers[self] = nil end
    tickers[ticker] = true
    return ticker
end
local function flush()
    while #timers > 0 do table.remove(timers,1)() end
    local ticks = 0
    while next(tickers) do
        ticks = ticks+1
        assert(ticks<5000,'worker did not stop')
        elapsed = elapsed+.02
        for ticker in pairs(tickers) do
            if elapsed >= ticker.due then
                ticker.due = elapsed+ticker.delay
                ticker.run()
            end
        end
    end
end
local listings = {{11,8,16000},{11,2,2000},{22,1,30000},{6358,4,800}}
-- Force a second batch so the UI can observe a partially processed list.
for i=5,300 do listings[i] = {99,1,2} end
local function check(plh,cu)
    frames,timers,now,requests,elapsed = {},{},10000,0,0
    ForeverProfitDB = nil
    ProfLevelHelper = plh and {db={},API={Clock=GetServerTime}} or nil
    C_AuctionHouse = {
        ReplicateItems=function() requests=requests+1 end,
        GetNumReplicateItems=function() return #listings end,
        GetReplicateItemInfo=function(i)
            local r = listings[i+1]
            return nil,nil,r[2],nil,nil,nil,nil,nil,nil,r[3],nil,nil,nil,nil,nil,nil,r[1]
        end,
    }
    CheapUpgrades = cu and {db={},Scanner={Start=function() C_AuctionHouse.ReplicateItems() end,
        Busy=function() return false end,CooldownLeft=function() return 0 end}} or nil
    local F = {}
    for _,file in ipairs({'Provider','Fishing','Scanner','Buyout','Pricing','Learning','Window'}) do
        assert(loadfile(file..'.lua'))('ForeverProfit',F)
    end
    fire('ADDON_LOADED','ForeverProfit')
    fire('TRADE_SKILL_SHOW'); flush()
    if cu then assert(F.Scanner()==CheapUpgrades.Scanner) end
    local output,originalPrint = {},print
    print = function(message) output[#output+1] = message end
    F.Scanner():Start(false)
    assert(requests==1 and F.ScanCooldown()==900)
    if not plh then
        local text,fraction = F.ScanProgress()
        assert(text:find('Waiting') and fraction==0)
    end
    fire('REPLICATE_ITEM_LIST_UPDATE')
    if not plh then
        local text,fraction = F.ScanProgress()
        assert(text:find('150 / 300') and fraction==.5)
    end
    flush()
    print = originalPrint
    if plh then
        assert(#output==0)
        assert(F.Provider==ProfLevelHelper and not ForeverProfitDB and not next(ProfLevelHelper.db))
        ProfLevelHelper.VendorPrice = function() return nil end
        local market = {tiers='1996 20 11314 21'}
        ProfLevelHelper.db.AHMarketVersion = 1
        ProfLevelHelper.db.AHMarketData = {[2589]=market}
        assert(F.Buy(2589,2)==40 and F.Buy(2589,1997)==1996*20+21)
        assert(F.PriceStatus(2589)=='Cached buyout')
        assert(market.tiers=='1996 20 11314 21')
    else
        local text,fraction = F.ScanProgress()
        assert(text:find('3 priced items') and fraction==1)
        assert(F.Tiers(6358)[2]==200)
        assert(#output==1 and output[1]:find('ForeverProfit: Scan complete.*Wait.*Read.*Retry.*Total'))
        now = now+10
        assert(not F.ScanProgress())
        assert(F.Buy(11,10)==18000 and F.Buy(11,11)==nil)
        assert(not ForeverProfitDB.AHMarketData[99])
        local rows = F.Rows(true,true,'profit')
        assert(#rows==1 and rows[1].profit==10500)
        assert(#F.Rows(true,true,'profit',197)==1)
        assert(#F.Rows(true,true,'roi',171)==0)
        assert(#F.Rows(true,true,'roi',nil)==1)
        local function start()
            now = now+901
            C_AuctionHouse.ReplicateItems()
            assert(not F.scanFailure)
        end
        -- Closing while waiting must not discard a late response or send a second request.
        start()
        local beforeClose = requests
        fire('AUCTION_HOUSE_CLOSED')
        assert(F.ScanProgress():find('Waiting'))
        fire('REPLICATE_ITEM_LIST_UPDATE'); flush()
        assert(ForeverProfitDB.AHScanTime==now and requests==beforeClose)

        -- Closing between batches is safe if the client keeps the list.
        start()
        fire('REPLICATE_ITEM_LIST_UPDATE')
        fire('AUCTION_HOUSE_CLOSED'); flush()
        assert(ForeverProfitDB.AHScanTime==now and not F.Provider.AHScanRunning)

        -- Losing the list mid-read must leave the last successful prices intact.
        local previous = ForeverProfitDB.AHMarketData
        local count = C_AuctionHouse.GetNumReplicateItems
        start()
        fire('REPLICATE_ITEM_LIST_UPDATE')
        C_AuctionHouse.GetNumReplicateItems = function() return 0 end
        fire('AUCTION_HOUSE_CLOSED'); flush()
        assert(F.scanFailure:find('no longer available') and not next(tickers))
        assert(ForeverProfitDB.AHMarketData==previous and not F.ExistingScan())
        C_AuctionHouse.GetNumReplicateItems = count

        start()
        fire('AUCTION_HOUSE_CLOSED')
        elapsed = elapsed+120
        timeout()
        assert(F.scanFailure:find('no auction data') and not F.ScanProgress())

        -- A response near the deadline must still get a full processing pass.
        start()
        elapsed = elapsed+119
        fire('REPLICATE_ITEM_LIST_UPDATE')
        elapsed = elapsed+3
        timeout()
        assert(F.Provider.AHScanRunning)
        flush()
        assert(F.ScanProgress():find('Wait 119.0s') and ForeverProfitDB.AHScanTime==now)

        local read = C_AuctionHouse.GetReplicateItemInfo
        local attempts = 0
        C_AuctionHouse.GetReplicateItemInfo = function(index)
            if index==0 then
                attempts = attempts+1
                if attempts < 4 then return end
            end
            return read(index)
        end
        start()
        fire('REPLICATE_ITEM_LIST_UPDATE'); flush()
        assert(F.ScanProgress():find('Retry 3.0s') and F.Buy(11,10)==18000)
        assert(F.Buy(11,11)==nil and attempts==4)

        local saved = ForeverProfitDB.AHMarketData
        C_AuctionHouse.GetReplicateItemInfo = function(index)
            if index~=0 then return read(index) end
        end
        start()
        fire('REPLICATE_ITEM_LIST_UPDATE'); flush()
        assert(F.scanFailure:find('missing listings: 1') and F.scanFailure:find('Retry 15.0s'))
        assert(not F.ScanProgress() and ForeverProfitDB.AHMarketData==saved)

        -- Simulate a stalled worker while the independent status timer runs.
        C_AuctionHouse.GetReplicateItemInfo = read
        start()
        fire('REPLICATE_ITEM_LIST_UPDATE')
        elapsed = elapsed+10
        for ticker in pairs(tickers) do
            if ticker.delay==1 then ticker.run(); break end
        end
        assert(F.scanFailure:find('no progress') and not next(tickers))
        assert(ForeverProfitDB.AHMarketData==saved)
        C_AuctionHouse.GetNumReplicateItems = function() return 0 end
        assert(not F.ExistingScan())

        if not cu then
            -- Same size and batch boundary as the reported in-game stall.
            C_AuctionHouse.GetNumReplicateItems = function() return 330370 end
            local fail = true
            C_AuctionHouse.GetReplicateItemInfo = function(index)
                if fail and index==85500 then error('test read failure') end
                return read(math.min(index,299))
            end
            start()
            fire('REPLICATE_ITEM_LIST_UPDATE'); flush()
            assert(F.scanFailure:find('85501') and F.scanFailure:find('test read failure'))
            assert(ForeverProfitDB.AHMarketData==saved and not next(tickers))
            local before,started = requests,now
            now,fail = now+60,false
            F.ExistingScan():Start(); flush()
            assert(not F.scanFailure and not F.ExistingScan() and F.Buy(11,10)==18000)
            assert(requests==before and ForeverProfitDB.AHScanTime==started and F.ScanCooldown()==840)
        end
    end
end
for _,plh in ipairs({true,false}) do for _,cu in ipairs({true,false}) do check(plh,cu) end end
print('Four provider combinations passed')
