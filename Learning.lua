local addon, F = ...
local L = ProfLevelHelper
local db

local function sourceHint(id)
    -- Conflicting reports for this pattern. Neither implies current stock.
    if id == 18949 then
        local seller = UnitFactionGroup('player') == 'Horde' and 'Joseph Moore, Undercity' or 'Saenorion, Darnassus'
        return 'Reported drop: Withered Ancient, Ashenvale\nReported vendor: '..seller..' (unverified)'
    end
    if not GetLibQuestieDB then return end
    db = db or GetLibQuestieDB(6, addon)
    if not db then return end
    local sources = {}
    for _,field in ipairs({'npcDrops', 'vendors'}) do
        for _,npc in pairs(db.Item.Get(id,field) or {}) do
            local name = db.Npc.Get(npc,'name')
            if name then
                local area = next(db.Npc.Get(npc,'spawns') or {})
                local zone = area and C_Map.GetAreaInfo and C_Map.GetAreaInfo(area)
                local kind = field == 'npcDrops' and 'Drop' or 'Vendor'
                sources[#sources+1] = kind..': '..name..(zone and ', '..zone or '')
                break
            end
        end
    end
    if #sources > 0 then return table.concat(sources,'\n') end
end

-- Only resolve the selected recipe; no extra per-row catalog or NPC lookups.
function F.Learning(row)
    local rec = L.CatalogRecipe(row.sid, L.RecipeData[row.line][row.sid])
    local result = {books={}}
    local function offer(price, source, rank)
        if price and (not rank or rank <= row.skill) and (not result.cost or price < result.cost) then
            result.cost, result.source = price, source
        end
    end
    local recorded = L.db.TrainerCosts[row.sid]
    result.trainer = recorded or rec.dataTrainerCost
    result.reference = recorded == nil
    result.trainerRank = (L.db.TrainerSkillReq or {})[row.sid] or rec.dataTrainerRank
    offer(result.trainer,'trainer',result.trainerRank)
    for _,book in ipairs(rec.recipeItems or {}) do
        local id = book.itemID
        local price = F.Tiers(id)[2]
        local vendor = L.VendorPrice(id,true)
        local reference = not vendor and not L.LocalVendorRecord(id)
        if reference then vendor = L.RecipeVendorOffer(id) end
        local name, _, _, _, _, _, _, _, _, _, _, _, _, bind = L.API.ItemInfo(id)
        if not name then F.waiting[id] = true end
        local bound = bind == 1 or bind == 4
        if bound then price = nil end
        local hint = sourceHint(id)
        if not hint and not vendor and C_TradeSkillUI then
            hint = L.API.Call(C_TradeSkillUI.GetRecipeSourceText,row.sid)
            if type(hint) ~= 'string' or hint == '' then hint = nil end
        end
        result.books[#result.books+1] = {id=id, name=name or L.db.IDToName[id] or ('Recipe item '..id),
            rank=book.rank, auction=price, vendor=vendor, reference=reference, hint=hint, bound=bound}
        offer(price,'AH',book.rank)
        offer(vendor,'vendor',book.rank)
    end
    if result.cost == nil and not result.books[1] and C_TradeSkillUI then
        result.hint = L.API.Call(C_TradeSkillUI.GetRecipeSourceText,row.sid)
    end
    if result.cost and row.profit and row.profit > 0 then
        result.crafts = math.ceil(result.cost / row.profit - 1e-9)
    end
    return result
end
