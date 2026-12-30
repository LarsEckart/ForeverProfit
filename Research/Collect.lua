-- Temporary, independent collector. Only the slash command starts work.
local active
local function say(message)
    print('Gear research: '..message)
end

-- A missing item may simply be loading. Give it two more passes without
-- holding up the other items or publishing a half-finished sample.
local function batches(run, jobs, size, visit, done, attempt)
    local index, retry = 1, {}
    local function step()
        if active ~= run then return end
        local last = math.min(index + size - 1, #jobs)
        for i = index, last do
            if not visit(jobs[i]) then retry[#retry+1] = jobs[i] end
        end
        index = last + 1
        if index <= #jobs then
            C_Timer.After(0.02, step)
        elseif #retry > 0 and (attempt or 0) < 2 then
            C_Timer.After(1, function()
                if active == run then batches(run, retry, size, visit, done, (attempt or 0)+1) end
            end)
        else
            done(#retry)
        end
    end
    step()
end

local function collect(cu)
    local market = cu.History.RealmKey()
    local scan = cu.db.scans and cu.db.scans[market]
    local run = {market=market, scanTime=scan and scan.time, rows={}, priced=0, cheap=0}
    active = run
    local prices, bases, variants = {}, {}, {}
    for id in pairs(cu.SuffixData.items) do bases[#bases+1] = id end

    -- Keep only the lowest asking price for an unenchanted copy. Never
    -- change the saved scan or use the player's filtered upgrade results.
    local function price(entry)
        local link, copper
        if type(entry) == 'string' then
            link, copper = entry:match('^(.-)#(%d+)$')
            copper = tonumber(copper)
        else
            link, copper = entry.l, entry.p
        end
        if not link or not copper or copper <= 0 then return true end
        local enchant = link:match('item:%d+:(%d+)')
        if enchant and tonumber(enchant) ~= 0 then return true end
        local id, suffix = cu.Scanner.KeyFromLink(link)
        if suffix and suffix > 0 then
            local key = id..':'..suffix
            prices[key] = math.min(prices[key] or copper, copper)
        end
        return true
    end

    local function base(id)
        local name, _, quality, _, level = C_Item.GetItemInfo(id)
        if not name or not level then return false end
        if quality == 2 and level >= 5 and level <= 25 then
            local list = cu.SuffixData.lists[cu.SuffixData.items[id]]
            for suffix in pairs(list) do
                variants[#variants+1] = {itemID=id, itemSuffix=suffix}
            end
        end
        return true
    end

    local function variant(key)
        local link = cu.Scanner.LinkFromKey(key)
        if not link then return false end
        local name, _, quality, ilvl, level, _, _, _, slot, _, _, class, sub = C_Item.GetItemInfo(link)
        local stats = C_Item.GetItemStats(link)
        if not name or not sub or not stats or not next(stats) then return false end
        if quality ~= 2 or level < 5 or level > 25 then return true end
        local values = {}
        for stat, value in pairs(stats) do
            values[#values+1] = stat:gsub('^ITEM_MOD_', ''):gsub('_SHORT$', '')..'='..value
        end
        table.sort(values)
        local id, suffix = key.itemID, key.itemSuffix
        local ask = prices[id..':'..suffix]
        if ask then
            run.priced = run.priced + 1
            if ask <= 2000 then run.cheap = run.cheap + 1 end
        end
        run.rows[#run.rows+1] = table.concat({id,suffix,level,ilvl,slot,class,sub,ask or '',
            table.concat(values,','),name}, ';')
        return true
    end

    local function finish(missing)
        active = nil
        if #run.rows == 0 then return say('No usable stats. Previous sample kept.') end
        run.missingVariants, run.time = missing, GetServerTime()
        ForeverProfitResearchDB = run
        say(('%d variants, %d with asking prices, %d at 20s or less.'):format(#run.rows,run.priced,run.cheap))
        say(('Missing: %d base items, %d variants. Type /reload to save.'):format(run.missingBases,missing))
    end

    local items = scan and scan.items or {}
    say(#items > 0 and ('Reading saved prices for '..market..'.') or 'No saved scan. Collecting stats only.')
    batches(run, items, 150, price, function()
        batches(run, bases, 20, base, function(missing)
            run.missingBases = missing
            say(('Checking %d variants. Use /fpresearch stop to cancel.'):format(#variants))
            batches(run, variants, 12, variant, finish)
        end)
    end)
end

SLASH_FOREVERPROFITRESEARCH1 = '/fpresearch'
SlashCmdList.FOREVERPROFITRESEARCH = function(message)
    if message == 'stop' then
        active = nil
        return say('Stopped. Previous sample kept.')
    end
    if active then return say('Already running. Use /fpresearch stop to cancel.') end
    if message == 'clear' then
        ForeverProfitResearchDB = nil
        return say('Sample cleared.')
    end
    if message ~= '' then return say('Use /fpresearch, /fpresearch stop or /fpresearch clear.') end
    local cu = CheapUpgrades
    if not (cu and cu.db and cu.History and cu.History.RealmKey and cu.Scanner and cu.Scanner.KeyFromLink
        and cu.Scanner.LinkFromKey and cu.SuffixData and cu.SuffixData.items and cu.SuffixData.lists) then
        return say('Enable a compatible version of CheapUpgrades and reload.')
    end
    collect(cu)
end
