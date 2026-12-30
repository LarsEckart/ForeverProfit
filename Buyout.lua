local _, F = ...
local AH, L = C_AuctionHouse, F.Provider
local quotes, failed, request = {}, {}
local queue = {}
local events = CreateFrame('Frame')

-- Keep completed checks for this AH visit. Never write into another addon's scan.
function F.Tiers(id)
    local q, db = quotes[id], L.db
    if q and (q.scan ~= db.AHScanTime or q.target ~= (db.AHItemScanTime or {})[id]) then
        quotes[id], q = nil, nil
    end
    if q then return q.tiers end -- empty means confirmed no buyouts
    local market = db.AHMarketVersion == 1 and db.AHMarketData and db.AHMarketData[id]
    local tiers = market and market.tiers
    if type(tiers) ~= 'string' then return tiers or {} end

    -- ProfLevelHelper packs alternating quantities and unit prices into text.
    local flat = {}
    for value in tiers:gmatch('%S+') do
        flat[#flat+1] = tonumber(value)
    end
    return flat
end

local function position(recipe,item)
    for i,job in ipairs(queue) do
        if job.recipe == recipe and job.item == item then return i end
    end
end

function F.PriceStatus(id)
    if request and request.id == id then return 'Checking buyout...' end
    local place = position(nil,id)
    if place then return 'Queued #'..place end
    if failed[id] then return 'Check failed • last known data' end
    local q = quotes[id]
    if q then return (q.tiers[2] and 'Checked ' or 'No buyouts at ')..date('%H:%M:%S', q.time) end
    return F.Tiers(id)[2] and 'Cached buyout' or 'Not priced'
end

local function finish(r, tiers)
    if request ~= r then return end
    request = nil
    if tiers then
        local db = L.db
        quotes[r.id] = {tiers=tiers, time=L.API.Clock(), scan=db.AHScanTime,
            target=(db.AHItemScanTime or {})[r.id]}
    else
        failed[r.id] = true
    end
    r.done(tiers)
end

local function send(r)
    if request ~= r then return end
    if AH.IsThrottledMessageSystemReady and not AH.IsThrottledMessageSystemReady() then
        C_Timer.After(0.2,function() send(r) end)
        return
    end
    r.sent = true
    local sorts = {{sortOrder=Enum.AuctionHouseSortOrder.Price, reverseSort=false}}
    local ok, sent = pcall(AH.SendSearchQuery,r.key,sorts,true)
    if not ok or sent == false then finish(r) end
end

local function check(id, done)
    failed[id] = nil
    local r = {id=id, key=L.API.Call(AH.MakeItemKey,id) or {itemID=id}, done=done}
    request = r
    C_Timer.After(0.15,function() send(r) end)
    C_Timer.After(10,function() finish(r) end)
end

local function bound(id)
    local bind = select(14,L.API.ItemInfo(id))
    return bind == 1 or bind == 4
end

local function recipeItems(row)
    local ids,seen = {},{}
    local function add(id)
        if seen[id] then return end
        seen[id] = true
        if not bound(id) then ids[#ids+1] = id end
    end
    add(row.itemID)
    for _,mat in ipairs(row.materials) do add(mat.id) end
    return ids
end

-- The first job owns the AH search until all its items finish or time out.
-- Start the next request before redrawing so the selected row shows its new position.
local function advance(tiers)
    local current = queue[1]
    if current.results and current.index > 0 then
        -- A failed search is distinct from a pending search or a confirmed empty AH.
        current.results[current.ids[current.index]] = tiers or false
    end
    local complete = current.index == #current.ids
    if complete then table.remove(queue,1) end
    local nextJob = queue[1]
    if nextJob then
        nextJob.index = nextJob.index+1
        check(nextJob.ids[nextJob.index],advance)
    end
    if complete then current.refresh() else current.progress() end
end

local function enqueue(job)
    if position(job.recipe,job.item) then job.progress(); return end
    if not AH or not AH.SendSearchQuery then
        for _,id in ipairs(job.ids) do
            failed[id] = true
            if job.results then job.results[id] = false end
        end
        job.refresh()
        return
    end
    if #job.ids == 0 then job.progress(); return end
    job.index = 0
    queue[#queue+1] = job
    if #queue == 1 then advance() else job.progress() end
end

-- Only replies to this batch belong in the live comparison, never older quotes.
function F.CheckList(ids,results,redraw)
    enqueue({ids=ids,results=results,refresh=redraw,progress=redraw})
end

function F.CheckOutput(id,refresh)
    if not bound(id) then
        enqueue({item=id,ids={id},refresh=refresh,progress=refresh})
    end
end

function F.CheckRecipe(row,refresh,progress)
    enqueue({recipe=row.sid,ids=recipeItems(row),refresh=refresh,progress=progress or refresh})
end

function F.RecipeStatus(row)
    local place = position(row.sid,nil)
    if place == 1 then
        local job = queue[1]
        return ('Checking buyouts %d/%d...'):format(job.index,#job.ids)
    end
    if place then return ('Queued #%d of %d'):format(place,#queue) end
    local ids = recipeItems(row)
    if #ids == 0 then return 'No auctionable items' end
    local checked = 0
    for _,id in ipairs(ids) do
        if failed[id] then return 'Check failed • using last known prices' end
        if quotes[id] then checked = checked+1 end
    end
    if checked == 0 then return 'Click to check all buyouts' end
    if checked < #ids then return ('%d/%d checked • click to check all'):format(checked,#ids) end
    if row.bound then return ('%d/%d ingredients checked'):format(checked,#ids) end
    return ('%d/%d • %s'):format(checked,#ids,F.PriceStatus(row.itemID))
end

function F.CancelCheck()
    request,queue = nil,{}
end

function F.ResetChecks()
    F.CancelCheck()
    quotes,failed = {},{}
end

for _,event in ipairs({'ITEM_SEARCH_RESULTS_UPDATED','ITEM_SEARCH_RESULTS_ADDED',
    'COMMODITY_SEARCH_RESULTS_UPDATED','COMMODITY_SEARCH_RESULTS_ADDED','AUCTION_HOUSE_CLOSED'}) do
    events:RegisterEvent(event)
end
events:SetScript('OnEvent',function(_,event,key)
    if event == 'AUCTION_HOUSE_CLOSED' then F.ResetChecks(); return end
    local r = request
    if not r or not r.sent then return end
    local commodity = event:find('COMMODITY',1,true) ~= nil
    local id = commodity and key or (type(key)=='table' and key.itemID)
    if id ~= r.id then return end
    local count = commodity and AH.GetNumCommoditySearchResults or AH.GetNumItemSearchResults
    local info = commodity and AH.GetCommoditySearchResultInfo or AH.GetItemSearchResultInfo
    local full = commodity and AH.HasFullCommoditySearchResults or AH.HasFullItemSearchResults
    local n = L.API.Call(count,key)
    if not n then return end
    local units, listings = 0, {}
    for i=1,n do
        local item = L.API.Call(info,key,i)
        if not item then return end
        local qty = item.quantity or 0
        local unit = commodity and item.unitPrice or (qty > 0 and item.buyoutAmount and item.buyoutAmount/qty)
        if unit and unit > 0 and qty > 0 then
            units = units+qty
            listings[#listings+1] = {qty,unit}
        end
    end
    -- Do not replace a cached quote with an incomplete empty page.
    if units == 0 and L.API.Call(full,key) ~= true then return end
    finish(r,F.FlatTiers(listings))
end)
