local _, F = ...
local L = F.Provider
local min = math.min

local tiers = F.Tiers

function F.Buy(id, count, liveTiers)
    local vendor, prices = L.VendorPrice(id), liveTiers or tiers(id)
    local left, spent = count, 0
    for i = 1, #prices - 1, 2 do
        local price = prices[i+1]
        if vendor and vendor <= price then break end
        local n = min(left, prices[i])
        spent, left = spent + price*n, left - n
        if left == 0 then return spent, "AH" end
    end
    if vendor then return spent + left*vendor, left == count and "Vendor" or "Both" end
    return nil, "Short "..left
end

-- Approximate Classic uncommon armor/weapon yields, by item level.
-- These are estimates, not verified Forever drop tables. Skip other qualities.
-- upper level, dust, average dust count, essence, optional shard
local bands = {
    {15,10940,1.5,10938}, {20,10940,2.5,10939,10978},
    {25,10940,5,10998,10978}, {30,11083,1.5,11082,11084},
    {35,11083,3.5,11134,11138}, {40,11137,1.5,11135,11139},
    {45,11137,3.5,11174,11177}, {50,11176,1.5,11175,11178},
    {55,11176,3.5,16202,14343}, {60,16204,1.5,16203,14344},
    {65,16204,3.5,16203,14344},
}

-- Full scans need only the items used by this character's crafting rows.
function F.CraftingItems()
    local wanted = {}
    local professions = L.LearnedProfessions()
    for line in pairs(professions) do
        for _,entry in pairs(L.RecipeData[line]) do
            wanted[entry[5]] = true
            for i=1,#entry[7],2 do wanted[entry[7][i]] = true end
        end
    end
    if next(wanted) and professions[333] then
        for _,band in ipairs(bands) do
            wanted[band[2]],wanted[band[4]] = true,true
            if band[5] then wanted[band[5]] = true end
        end
    end
    return wanted
end

local function disenchant(class, level)
    if (class ~= 2 and class ~= 4) or not level or level < 5 then return end
    for _, b in ipairs(bands) do
        if level <= b[1] then
            local dust, essence = tiers(b[2])[2], tiers(b[4])[2]
            local shard = b[5] and tiers(b[5])[2]
            if not dust or not essence or (b[5] and not shard) then return nil, "Missing prices" end
            local primary = shard and 0.75 or 0.80
            local d, e = class == 4 and primary or 0.20, class == 2 and primary or 0.20
            return dust*b[3]*d + essence*1.5*e + (shard or 0)*0.05
        end
    end
end

local function evaluate(row, entry, enchanting)
    local mats, total = entry[7] or {}, 0
    row.materials = {}
    for i = 1, #mats, 2 do
        local id, count = mats[i], mats[i+1]
        local price, source = F.Buy(id, count)
        row.materials[#row.materials+1] = {id=id, count=count, price=price, source=source}
        total = total and price and total + price
    end
    row.cost = #mats > 0 and total or nil
    local id = entry[5]
    row.itemID = id
    local name, _, quality, level, _, _, _, _, _, _, _, class, _, bind = L.API.ItemInfo(id)
    row.name = L.API.SpellName(row.sid) or name or ("Item "..id)
    row.made = math.max(1, entry[6] or 1)
    if not name then F.waiting[id] = true; return end
    local factor = row.made * (1 - L.PROFIT_AH_CUT)
    row.bound = bind == 1 or bind == 4
    if not row.bound then
        row.sale = tiers(id)[2]
        if row.sale then row.ah = row.sale * factor end
    end
    if quality == 2 then
        local value, reason = disenchant(class, level)
        row.deReason = reason
        if value and enchanting then row.de = value * factor
        elseif value then row.deReason = "Needs Enchanting" end
    end
    local net = row.ah
    if net then row.route = "AH" end
    if row.de and row.de > (net or 0) then net, row.route = row.de, "DE" end
    if net and row.cost then
        row.profit = net - row.cost
        if row.cost > 0 then row.roi = row.profit / row.cost end
    end
end

-- Fishing shows uses even when this character cannot cook the dish yet.
function F.FishRecipes(fishID)
    local recipes = {}
    local cooking = L.RecipeData[185]
    for sid,entry in pairs(cooking or {}) do
        local mats = entry[7] or {}
        for i=1,#mats,2 do
            if mats[i] == fishID and (entry[5] or 0) > 0 then
                local row = {sid=sid}
                evaluate(row,entry,false)
                recipes[#recipes+1] = row
                break
            end
        end
    end
    -- Keep the current page stable while names and prices load.
    table.sort(recipes,function(a,b) return a.sid < b.sid end)
    return recipes,cooking and next(cooking) ~= nil
end

function F.Rows(skillOnly, knownOnly, sortKey, profession)
    local rows, professions = {}, L.LearnedProfessions()
    -- A filter limits recipes, not access to disenchanting from another profession.
    local lines = profession and {[profession]=professions[profession]} or professions
    local saved = L.CharacterData().professions
    local missing = {}
    F.waiting = {}
    for line, skill in pairs(lines) do
        local known = {}
        for _, sid in ipairs((saved[line] or {}).known or {}) do known[sid] = true end
        if not next(known) then missing[#missing+1] = L.ProfessionName(line) end
        for sid, entry in pairs(L.RecipeData[line]) do
            local chance = 0
            if skill.rank < skill.maximum then
                chance = L.CalcSkillUpChance(entry[2], entry[1], skill.rank)
            end
            local canAdvance = (chance and chance > 0) or (chance == nil and entry.active)
            if (not skillOnly or canAdvance) and (entry[5] or 0) > 0 then
                local learned = known[sid] or L.API.KnowsSpell(sid)
                local rank = ((L.db.RecipeOverrides or {})[sid] or {}).learn or L.RecipeLearnRank(sid, entry)
                if learned or (not knownOnly and rank and rank <= skill.rank
                    and (entry[11] or 0) % 2 == 0 and not (L.db.RecipeBlacklist or {})[sid]) then
                    local row = {sid=sid, line=line, learned=learned, chance=chance, difficulty=entry.difficulty, rank=rank, skill=skill.rank}
                    evaluate(row, entry, professions[333])
                    rows[#rows+1] = row
                end
            end
        end
    end
    table.sort(rows, function(a,b)
        local x,y = a[sortKey] or -math.huge, b[sortKey] or -math.huge
        if x == y then return a.sid < b.sid end
        return x > y
    end)
    return rows, table.concat(missing, ", "), next(professions) ~= nil
end
