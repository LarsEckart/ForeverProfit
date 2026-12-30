local _, F = ...
local M, AH = F.Flips, C_AuctionHouse
local active

-- A saved CheapUpgrades link has already lost duplicate auctions. Only use
-- prices collected from the full list behind this exact market snapshot.
function M.Competition(cu, saved)
    if not saved then return end
    if active == saved then return nil,true end
    local db = ForeverProfitFlipDB and ForeverProfitFlipDB[cu.History.RealmKey()]
    if db and db.time == saved.time and db.total == saved.total then return db end
end

local function capture(cu, _, meta)
    local _, saved = M.Source()
    active = nil
    if not saved or not meta or saved.time ~= meta.time or not meta.total or meta.total <= 0
        or meta.total ~= cu.Scanner.lastReadCount or meta.total ~= AH.GetNumReplicateItems() then return end
    active = saved
    local market, player = cu.History.RealmKey(), UnitName('player')
    local eligible, prices, pending, blocked = {}, {}, {}, {}
    local function read(index)
        local _,_,qty,_,_,_,_,_,_,buy,_,_,_,owner,_,_,id,loaded = AH.GetReplicateItemInfo(index)
        if owner == player or (buy and buy <= 0) or (loaded and not buy) then return true end
        if not id then return false end
        if not cu.SuffixData.items[id] then return true end
        if not buy then return false,id end
        if eligible[id] == nil then
            local name,_,quality,_,level = C_Item.GetItemInfo(id)
            if not name or not level then return false,id end
            eligible[id] = quality == 2 and level >= 5 and level <= 25
        end
        if not eligible[id] then return true end
        local link = AH.GetReplicateItemLink(index)
        if not link or not qty or qty < 1 then return false,id end
        local enchant = link:match('item:%d+:(%d+)')
        if enchant and tonumber(enchant) ~= 0 then return true end
        local base,suffix = cu.Scanner.KeyFromLink(link)
        if base ~= id or suffix == nil then return false,id end
        if not M.Wanted[suffix] then return true end
        local key = id..':'..suffix
        local offer = prices[key]
        if not offer then
            offer = {key=key,id=id,copies=0}
            prices[key] = offer
        end
        offer.copies = offer.copies+qty
        local price = buy/qty
        -- Two slots, not two distinct prices: buying one tied listing leaves
        -- another at the same price. Never assume a whole wall was bought.
        for i=1,math.min(2,qty) do
            if not offer.buy or price < offer.buy then
                offer.second,offer.buy = offer.buy,price
            elseif not offer.second or price < offer.second then
                offer.second = price
            end
        end
        return true
    end

    local index, retry = 1,nil
    local function step()
        if active ~= saved then return end
        if AH.GetNumReplicateItems() ~= meta.total then active = nil; return end
        local count = retry and #retry or meta.total
        local last = math.min(index+399,count)
        for i=index,last do
            local pos = retry and retry[i] or i-1
            local ok,id = read(pos)
            if not ok then
                if not retry then pending[#pending+1] = pos
                elseif id then blocked[id] = true
                else active = nil; return end
            end
        end
        index = last+1
        if last < count then return C_Timer.After(0,step) end
        if not retry and #pending > 0 then
            index,retry = 1,pending
            return C_Timer.After(1,step)
        end
        local offers, omitted = {},0
        for _ in pairs(blocked) do omitted = omitted+1 end
        for _,offer in pairs(prices) do
            if not blocked[offer.id] then offers[#offers+1] = offer end
        end
        ForeverProfitFlipDB = ForeverProfitFlipDB or {}
        ForeverProfitFlipDB[market] = {time=saved.time,total=saved.total,offers=offers,omitted=omitted}
        active = nil
    end
    C_Timer.After(0,step)
end

-- Observe a completed shared scan, not the stream of per-item update events.
-- This never asks the server for another scan or touches crafting prices.
if CheapUpgrades and CheapUpgrades.IngestScan and AH and AH.GetNumReplicateItems then
    hooksecurefunc(CheapUpgrades,'IngestScan',capture)
end
