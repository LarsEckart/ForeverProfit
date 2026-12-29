local addon, F = ...
F.Provider = ProfLevelHelper or {}
if ProfLevelHelper then return end

-- Only the fallback provider registers profession, merchant and trainer events.
F.standalone = true
local L = F.Provider
local trade = C_TradeSkillUI
local names = {}
local parent = {[2937]=171,[2938]=164,[2939]=185,[2940]=333,[2941]=202,
    [2942]=129,[2945]=165,[2946]=186,[2948]=197,[2988]=40}
local supported = {[171]=true,[164]=true,[185]=true,[333]=true,[202]=true,
    [129]=true,[165]=true,[186]=true,[197]=true,[40]=true}

local function call(fn,...)
    if not fn then return end
    local ok,a,b,c,d = pcall(fn,...)
    if ok then return a,b,c,d end
end
L.API = {Call=call, Clock=GetServerTime or time, ItemInfo=C_Item and C_Item.GetItemInfo or GetItemInfo}
function L.API.SpellName(id)
    local info = call(C_Spell and C_Spell.GetSpellInfo,id)
    return info and info.name or call(GetSpellInfo,id)
end
function L.API.KnowsSpell(id)
    return call(IsPlayerSpell,id) == true or call(IsSpellKnown,id) == true
end
L.PROFIT_AH_CUT = .05
function L.CharacterData() return L.db end
function L.ProfessionName(line) return names[line] or tostring(line) end
function L.LearnedProfessions()
    local professions = {}
    for _,index in pairs({GetProfessions()}) do
        local name,_,rank,maximum,_,_,line = GetProfessionInfo(index)
        line = parent[line] or line
        if supported[line] then
            names[line] = name
            professions[line] = {rank=rank,maximum=maximum}
            L.RecipeData[line] = L.RecipeData[line] or {}
        end
    end
    return professions
end
function L.VendorPrice(id) return L.db.vendor[id] end
function L.RecipeLearnRank(sid,entry) return L.db.TrainerSkillReq[sid] or entry[3] end
function L.CatalogRecipe() return {} end
function L.CalcSkillUpChance(grey,yellow,rank)
    if grey and rank >= grey then return 0 end
    if not grey or not yellow then return nil end
    if rank <= yellow then return 1 end
    return (grey-rank)/(grey-yellow)
end

-- Match the existing pricing rows: yellow, grey, learn rank, skill points,
-- output, average yield and alternating reagent IDs and quantities.
local function recipe(sid,info)
    local schema = call(trade.GetRecipeSchematic,sid,false)
    if not schema or not schema.outputItemID then return end
    local mats = {}
    for _,slot in ipairs(schema.reagentSlotSchematics or {}) do
        if not slot.optional then
            local choices = slot.reagents or {}
            if #choices ~= 1 or not choices[1].itemID or (slot.quantityRequired or 0) <= 0 then return end
            mats[#mats+1] = choices[1].itemID
            mats[#mats+1] = slot.quantityRequired
        end
    end
    if #mats == 0 then return end
    local lo = schema.quantityMin or 1
    local grey = info.maxTrivialLevel
    if grey and grey <= 0 then grey = nil end
    local rank = info.requiredSkillRank
    if rank and rank <= 0 then rank = nil end
    local row = {nil,grey,rank,info.numSkillUps,schema.outputItemID,(lo+(schema.quantityMax or lo))/2,mats}
    if grey or info.canSkillUp then row.active,row.difficulty = true,'Skill-up' end
    if info.relativeDifficulty and Enum.TradeskillRelativeDifficulty then
        for label,value in pairs(Enum.TradeskillRelativeDifficulty) do
            if value == info.relativeDifficulty then
                row.active,row.difficulty = label ~= 'Trivial',label
            end
        end
    end
    return row
end

local function capture()
    if not trade or call(trade.IsTradeSkillLinked) or call(trade.IsTradeSkillGuild)
        or call(trade.IsDataSourceChanging) or call(trade.IsTradeSkillReady) == false then return end
    local base = call(trade.GetBaseProfessionInfo)
    local line = base and base.professionID or call(trade.GetTradeSkillLine)
    line = parent[line] or line
    if not L.LearnedProfessions()[line] then return end
    local ids = call(trade.GetAllRecipeIDs)
    local recipes, learned = {}, {}
    if not ids or #ids == 0 then
        -- A filtered list can update visible recipes but can't tell us what
        -- disappeared from the full profession.
        ids = call(trade.GetFilteredRecipeIDs)
        if not ids or #ids == 0 then return end
        recipes = L.RecipeData[line]
        for _,sid in ipairs((L.db.professions[line] or {}).known or {}) do learned[sid] = true end
    end
    for _,sid in ipairs(ids) do
        local info = call(trade.GetRecipeInfo,sid)
        if info then
            recipes[sid] = recipe(sid,info) or L.RecipeData[line][sid]
            learned[sid] = info.learned
        end
    end
    if next(recipes) then
        local known = {}
        for sid,isKnown in pairs(learned) do if isKnown then known[#known+1] = sid end end
        L.RecipeData[line] = recipes
        L.db.professions[line] = {known=known}
    end
end

local function merchant()
    for i=1,GetMerchantNumItems() do
        local link = call(GetMerchantItemLink,i)
        local id = link and tonumber(link:match('item:(%d+)'))
        local item = call(C_MerchantFrame and C_MerchantFrame.GetItemInfo,i)
        local price,quantity,stock,extra
        if item then
            price,quantity,stock,extra = item.price,item.stackCount,item.numAvailable,item.hasExtendedCost
        elseif GetMerchantItemInfo then
            local _,_,p,q,n,_,_,x = GetMerchantItemInfo(i)
            price,quantity,stock,extra = p,q,n,x
        end
        if id and stock == -1 and not extra and (price or 0)>0 and (quantity or 0)>0 then
            L.db.vendor[id] = price/quantity
        end
    end
end

local function trainer()
    for i=1,call(GetNumTrainerServices) or 0 do
        local id = call(C_Trainer and C_Trainer.GetServiceSpellID,i) or call(GetTrainerServiceSpellID,i)
        local cost,extra = call(GetTrainerServiceCost,i)
        local _,rank = call(GetTrainerServiceSkillReq,i)
        if not id then
            local link = call(GetTrainerServiceItemLink,i)
            id = link and tonumber(link:match('spell:(%d+)') or link:match('enchant:(%d+)'))
        end
        if id and cost and (not extra or extra == 0) then
            L.db.TrainerCosts[id] = cost
            if type(rank)=='number' and rank > 0 then L.db.TrainerSkillReq[id] = rank end
        end
    end
end

local events = CreateFrame('Frame')
events:RegisterEvent('ADDON_LOADED')
local pending
events:SetScript('OnEvent',function(self,event,name)
    if event == 'ADDON_LOADED' then
        if name ~= addon then return end
        self:UnregisterEvent(event)
        ForeverProfitDB = ForeverProfitDB or {professions={},recipes={},vendor={},TrainerCosts={},TrainerSkillReq={},IDToName={}}
        L.db = ForeverProfitDB
        L.RecipeData = L.db.recipes
        for _,e in ipairs({'TRADE_SKILL_SHOW','TRADE_SKILL_LIST_UPDATE','MERCHANT_SHOW','TRAINER_SHOW','TRAINER_UPDATE'}) do self:RegisterEvent(e) end
    elseif event == 'MERCHANT_SHOW' then merchant()
    elseif event == 'TRAINER_SHOW' or event == 'TRAINER_UPDATE' then trainer()
    elseif not pending then
        pending = true
        C_Timer.After(.2,function() pending = nil; capture() end)
    end
end)
