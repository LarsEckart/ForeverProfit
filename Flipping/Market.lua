local _, F = ...
local M = {}
F.Flips = M

-- Forever AH name IDs, not the item-specific bonus list IDs.
M.Wanted = {
    [14299]='Owl', [14300]='Eagle', [14302]='Bear', [14307]='Tiger', [14308]='Agility',
    [14314]='Magic', [14315]='Healing', [14325]='Sorcerer', [14455]='Monkey',
}
local labels = {AGILITY='Agi', STRENGTH='Str', STAMINA='Sta', INTELLECT='Int', SPIRIT='Spi',
    SPELL_POWER='spell power', SPELL_DAMAGE_DONE='spell dmg', SPELL_HEALING_DONE='healing',
    DAMAGE_PER_SECOND='DPS'}

-- Armor can rise while the suffix stays the same. A weapon with different DPS
-- is not a like-for-like replacement, even if its attributes match.
local function signature(stats)
    local keys, text = {}, {}
    for key in pairs(stats) do
        if key ~= 'RESISTANCE0_NAME' then keys[#keys+1] = key end
    end
    if #keys == 0 then return end
    table.sort(keys)
    for i,key in ipairs(keys) do
        local name = key:gsub('^ITEM_MOD_', ''):gsub('_SHORT$', '')
        local value = stats[key]
        keys[i] = name..'='..value
        text[i] = (name == 'DAMAGE_PER_SECOND' and ('%.1f'):format(value) or '+'..value)..' '..(labels[name] or name)
    end
    return table.concat(keys,','), table.concat(text,'  ')
end

function M.Source()
    local cu = CheapUpgrades
    if not (cu and cu.db and cu.History and cu.History.RealmKey and cu.Scanner and cu.Scanner.KeyFromLink
        and cu.Scanner.LinkFromKey and cu.SuffixData and cu.SuffixData.items and cu.SuffixData.lists) then return end
    return cu, cu.db.scans and cu.db.scans[cu.History.RealmKey()]
end

-- Cancel queued batches when leaving the view or replacing a snapshot.
local job
function M.Cancel() job = nil end
local function batch(token, items, size, visit, done, attempt)
    local i, retry = 1, {}
    local function step()
        if job ~= token then return end
        local last = math.min(i+size-1,#items)
        for n=i,last do
            if visit(items[n]) == false then retry[#retry+1] = items[n] end
        end
        i = last+1
        if i <= #items then C_Timer.After(0,step)
        elseif #retry > 0 and (attempt or 0) < 2 then
            C_Timer.After(1,function()
                if job == token then batch(token,retry,size,visit,done,(attempt or 0)+1) end
            end)
        else done(retry) end
    end
    step()
end

local catalogue
local function loadCatalogue(token, cu, ready)
    if catalogue and catalogue.missing == 0 then return ready(catalogue) end
    local data = catalogue or {items={},first={},bases={},variants={}}
    local ids, variants, groups, byKey = data.bases, {}, data.first, data.items
    if not catalogue then
        for id in pairs(cu.SuffixData.items) do
            if not C_Item.DoesItemExistByID or C_Item.DoesItemExistByID(id) then ids[#ids+1] = id end
        end
    end
    -- Keep good results. Only unresolved IDs need another try on a later visit.
    for _,key in ipairs(data.variants) do variants[#variants+1] = key end
    local function base(id)
        local name,_,quality,_,level = C_Item.GetItemInfo(id)
        if not name or not level then return false end
        if quality ~= 2 or level < 5 or level > 25 then return end
        local list = cu.SuffixData.lists[cu.SuffixData.items[id]]
        for suffix in pairs(M.Wanted) do
            if list[suffix] then variants[#variants+1] = {itemID=id,itemSuffix=suffix} end
        end
    end
    local function variant(key)
        local link = cu.Scanner.LinkFromKey(key)
        if not link then return false end
        local name,_,quality,_,level,_,_,_,slot,art,_,class,sub = C_Item.GetItemInfo(link)
        local stats = C_Item.GetItemStats(link)
        if not name or not sub or not stats then return false end
        if quality ~= 2 or level < 5 or level > 25 then return end
        local sig, description = signature(stats)
        if not sig then return false end
        if slot == 'INVTYPE_ROBE' then slot = 'INVTYPE_CHEST' end
        local id, suffix = key.itemID, key.itemSuffix
        local group = table.concat({slot,class,sub,suffix,sig},':')
        local item = {id=id,link=link,name=name,art=art,level=level,stats=description,group=group}
        groups[group] = math.min(level,groups[group] or level)
        byKey[id..':'..suffix] = item
    end
    batch(token,ids,20,base,function(missing)
        batch(token,variants,20,variant,function(skipped)
            data.bases, data.variants = missing, skipped
            data.missing = #missing + #skipped
            catalogue = data
            ready(data)
        end)
    end)
end

function M.Load(cu, scan, done)
    local token = {}
    job = token
    loadCatalogue(token,cu,function(data)
        local groups, rows = {}, {}
        local function read(offer)
            local item = data.items[offer.key]
            if not item then return end
            local group = groups[item.group] or {}
            groups[item.group] = group
            local row = {item=item,buy=offer.buy,second=offer.second,copies=offer.copies,
                first=data.first[item.group],peers=group}
            group[#group+1], rows[#rows+1] = row,row
        end
        batch(token,scan.offers,180,read,function()
            for _,group in pairs(groups) do table.sort(group,function(a,b) return a.buy < b.buy end) end
            for _,row in ipairs(rows) do
                row.next = row.second
                row.matches = row.copies-1
                for _,other in ipairs(row.peers) do
                    if M.Comparable(row,other) then
                        row.equivalent = row.equivalent or other.buy
                        row.next = math.min(row.next or other.buy,other.buy)
                        row.matches = row.matches+1
                    end
                end
            end
            job = nil
            done(rows,data.missing,#data.bases,#data.variants)
        end)
    end)
end

function M.Comparable(row,other)
    return row ~= other and other.item.level <= row.item.level+3
end

function M.Rank(rows, ceiling, onlyFirst, cut, maxBuy, minProfit)
    local out = {}
    for _,r in ipairs(rows) do
        local first = r.first == r.item.level
        if r.buy < ceiling and r.buy <= (maxBuy or ceiling) and (not onlyFirst or first) then
            r.target = math.min(ceiling, r.next and r.next-1 or ceiling)
            r.discount = r.next and 1-r.buy/math.min(ceiling,r.next)
            r.fee = math.ceil(r.target*cut)
            r.profit = r.target-r.fee-r.buy
            r.roi = r.profit/r.buy
            if not minProfit or r.profit >= minProfit then
                -- Scale profit by net margin (ROI / (1 + ROI)). This rewards
                -- efficient buys without letting penny purchases dominate.
                r.score = r.profit
                if r.profit > 0 then
                    r.score = r.profit * (r.profit/(r.target-r.fee))
                    if first then r.score = r.score*1.1 end
                    if r.matches >= 2 then r.score = r.score*1.1 end
                end
                out[#out+1] = r
            end
        end
    end
    -- With no competing ask the entire estimate comes from the user's cap.
    table.sort(out,function(a,b)
        if (a.next == nil) ~= (b.next == nil) then return a.next ~= nil end
        if a.score ~= b.score then return a.score > b.score end
        if a.buy ~= b.buy then return a.buy < b.buy end
        return a.item.name < b.item.name
    end)
    return out
end
