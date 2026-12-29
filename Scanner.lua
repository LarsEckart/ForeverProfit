local _, F = ...
local L, AH = F.Provider, C_AuctionHouse

-- A tier is a quantity followed by its unit price, cheapest first.
function F.FlatTiers(rows)
    table.sort(rows,function(a,b) return a[2] < b[2] end)
    local tiers = {}
    for _,row in ipairs(rows) do
        local n = #tiers
        if tiers[n] == row[2] then
            tiers[n-1] = tiers[n-1] + row[1]
        else
            tiers[n+1],tiers[n+2] = row[1],row[2]
        end
    end
    return tiers
end

local lastRequest = 0
local active, completed
local function stopProcessing()
    if not active then return end
    if active.worker then active.worker:Cancel() end
    if active.watch then active.watch:Cancel() end
    active,L.AHScanRunning = nil,false
end

-- Use elapsed time for scan stages, not the server timestamps saved for cooldowns.
local function timings(scan)
    local now = GetTime()
    local received = scan.received or now
    local retry = scan.retryStarted or now
    return ('Wait %.1fs  •  Read %.1fs  •  Retry %.1fs'):format(
        received-scan.started,retry-received,now-retry)
end
function F.ScanProgress()
    local now = L.API.Clock()
    if active then
        local elapsed = math.floor(GetTime() - active.started)
        if not active.index then
            return ('Waiting for auction data... %ds'):format(elapsed),0
        end
        if active.retry then
            local missing = active.count-active.index+#active.pending
            return ('Retrying missing listings: %d  •  %.1fs / 15s'):format(
                missing,GetTime()-active.retryStarted),1-missing/active.total
        end
        local progress = active.index / active.count
        return ('Processing auctions: %d / %d (%d%%)  •  %ds'):format(active.index,active.count,
            math.floor(progress*100),elapsed),progress
    end
    if not F.standalone and L.AHScanRunning and lastRequest > 0 then
        return ('Recording shared scan... %ds'):format(now-lastRequest),0
    end
    if completed and now-completed.at < 10 then
        return completed.message,1
    end
end
function F.ScanCooldown()
    return math.max(0,math.max(lastRequest,L.db.lastRequest or 0,L.db.AHScanTime or 0)+900-L.API.Clock())
end
local native = {}
function native:Busy() return L.AHScanRunning end
function native:CooldownLeft() return F.ScanCooldown() end
function native:Start()
    if self:Busy() or self:CooldownLeft() > 0 then return end
    F.scanFailure = nil
    local ok,sent = pcall(AH.ReplicateItems)
    if not ok or sent == false then
        completed = nil
        F.scanFailure = 'Scan failed: the auction request could not be sent.'
        stopProcessing()
    end
end
function F.Scanner()
    local cu = CheapUpgrades
    local scanner = cu and cu.db and cu.Scanner
    if scanner and scanner.Start and scanner.Busy and scanner.CooldownLeft then return scanner end
    if AH and AH.ReplicateItems then return native end
end

local function changed()
    if F.ScanChanged then F.ScanChanged() end
end
if not AH or not AH.ReplicateItems then return end
if not F.standalone then
    -- ProfLevelHelper already reads and publishes the full list.
    hooksecurefunc(AH,'ReplicateItems',function() lastRequest = L.API.Clock(); F.scanFailure = nil; changed() end)
    return
end

local function finish(scan,reason,market,items)
    if not scan or active ~= scan then return end
    stopProcessing()
    if market then
        local now = L.API.Clock()
        L.db.AHMarketData,L.db.AHMarketVersion,L.db.AHScanTime = market,1,scan.recoveredAt or now
        completed = {at=now,message=('Scan complete  •  %d crafting items  •  %s'):format(items,timings(scan))}
        print(('ForeverProfit: %s  •  Total %.1fs'):format(completed.message,GetTime()-scan.started))
    else
        F.scanFailure = ('Scan failed: %s  •  %s'):format(reason,timings(scan))
    end
    changed()
end

local function read(scan,index)
    local _,_,qty,_,_,_,_,_,_,buyout,_,_,_,_,_,_,id = AH.GetReplicateItemInfo(index)
    if not buyout then return false end
    if buyout <= 0 then return true end
    if not id or id <= 0 then
        local link = L.API.Call(AH.GetReplicateItemLink,index)
        id = link and tonumber(link:match('item:(%d+)'))
    end
    if not id then return false end
    if not scan.wanted[id] then return true end
    if not qty or qty <= 0 then return false end
    local rows = scan.rows[id] or {}
    rows[#rows+1] = {qty,buyout/qty}
    scan.rows[id] = rows
    return true
end

-- Keep incomplete scans out of the saved snapshot. Retry unloaded rows only.
local function batch(scan)
    if scan.retry and GetTime()-scan.retryStarted >= 15 then
        local missing = scan.count-scan.index+#scan.pending
        finish(scan,('missing listings: %d'):format(missing))
        return
    end
    if scan.resumeAt and GetTime()<scan.resumeAt then return end
    -- Closing the AH can clear the client's list. Never publish a partial scan.
    if (AH.GetNumReplicateItems() or 0) < scan.total then
        finish(scan,'auction listings no longer available')
        return
    end
    local stop = math.min(scan.index+150,scan.count)
    for i=scan.index+1,stop do
        local index = scan.retry and scan.retry[i] or i-1
        scan.listing = index+1
        if not read(scan,index) then scan.pending[#scan.pending+1] = index end
    end
    scan.index,scan.lastProgress = stop,GetTime()
    if stop < scan.count then return end
    if #scan.pending > 0 then
        scan.retryStarted = scan.retryStarted or GetTime()
        scan.index,scan.count,scan.retry,scan.pending = 0,#scan.pending,scan.pending,{}
        scan.resumeAt = GetTime()+1
    else
        local market,items = {},0
        for id,rows in pairs(scan.rows) do
            market[id] = {tiers=F.FlatTiers(rows)}
            items = items+1
        end
        finish(scan,nil,market,items)
    end
end

local function process(scan,count)
    scan.received,scan.total,scan.count = GetTime(),count,count
    scan.wanted = F.CraftingItems()
    if not next(scan.wanted) then finish(scan,'open a crafting profession first'); return end
    scan.index,scan.rows,scan.pending = 0,{},{}
    scan.lastProgress = scan.received
    local function tick()
        if scan ~= active then return end
        local ok,err = pcall(batch,scan)
        if not ok then
            finish(scan,('listing %d: %s'):format(scan.listing or 0,tostring(err)))
        end
    end
    scan.worker = C_Timer.NewTicker(.02,tick)
    -- Separate from the worker so a stopped worker cannot leave the UI spinning.
    scan.watch = C_Timer.NewTicker(1,function()
        if active == scan and GetTime()-scan.lastProgress >= 10 then
            finish(scan,('no progress for 10s after listing %d'):format(scan.listing or 0))
        end
    end)
    tick()
end

local function begin()
    stopProcessing()
    completed,F.scanFailure = nil,nil
    active,L.AHScanRunning = {started=GetTime()},true
    return active
end

-- Read only an outstanding request. Replaying a list is not a new scan and
-- must not extend the cooldown or make old prices look fresh.
local recovery = {}
function F.ExistingScan()
    local db = L.db
    if not active and db.lastRequest and db.lastRequest > (db.AHScanTime or 0)
        and (AH.GetNumReplicateItems() or 0)>0 then return recovery end
end
function recovery:Start()
    if not F.ExistingScan() then return end
    local scan = begin()
    scan.recoveredAt = L.db.lastRequest
    process(scan,AH.GetNumReplicateItems())
    changed()
end

hooksecurefunc(AH,'ReplicateItems',function()
    if not L.db then return end
    L.db.lastRequest = L.API.Clock()
    local scan = begin()
    C_Timer.After(120,function()
        if active == scan and not scan.received then
            finish(scan,'no auction data after 120s')
        end
    end)
    changed()
end)
local events = CreateFrame('Frame')
events:RegisterEvent('REPLICATE_ITEM_LIST_UPDATE')
-- The response may arrive after the AH closes. Keep listening until timeout.
events:SetScript('OnEvent',function()
    local scan = active
    if not scan or scan.index then return end
    local count = AH.GetNumReplicateItems() or 0
    if count > 0 then process(scan,count) end
end)
