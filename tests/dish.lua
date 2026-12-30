-- Exercise the real buyout event handler with one outstanding AH search.
local event,send,timeout,sent
function CreateFrame()
    return {RegisterEvent=function() end,SetScript=function(_,_,fn) event=fn end}
end
C_Timer = {After=function(delay,fn)
    if delay==10 then timeout=fn else send=fn end
end}
Enum = {AuctionHouseSortOrder={Price=1}}
local prices = {[13931]=2000,[13759]=500,[159]=20}
C_AuctionHouse = {
    MakeItemKey=function(id) return {itemID=id} end,
    SendSearchQuery=function(key) sent=key.itemID end,
    GetNumCommoditySearchResults=function() return 1 end,
    GetCommoditySearchResultInfo=function(id) return {quantity=10,unitPrice=prices[id]} end,
}
function date() return '12:00' end
local L = {db={},PROFIT_AH_CUT=.05,API={Clock=function() return 1 end,
    Call=function(fn,...) return fn(...) end,ItemInfo=function() return 'Soup' end,SpellName=function() end},
    RecipeData={[185]={[18243]={0,0,0,0,13931,1,{13759,1,159,1}}}},
    VendorPrice=function(id) if id==159 then return 5 end end}
local F = {Provider=L}
for _,file in ipairs({'Scanner','Buyout','Pricing'}) do
    assert(loadfile(file..'.lua'))('ForeverProfit',F)
end
local function row() return F.FishRecipes(13759)[1] end
local function respond(id)
    sent=nil; send(); assert(sent==id)
    event(nil,'COMMODITY_SEARCH_RESULTS_UPDATED',id)
end
local status
local function refresh() status=F.RecipeStatus(row()) end
local dish=row()
dish.materials[3]=dish.materials[1] -- duplicate ingredients need just one lookup
F.CheckRecipe(dish,refresh)
assert(status:find('1/3'))
respond(13931); assert(status:find('2/3'))
respond(13759); assert(status:find('3/3'))
respond(159); assert(status:find('Checked') and row().profit==1395)
-- A timed-out ingredient keeps its last quote and the next check still runs.
prices[13931]=1000
F.CheckRecipe(row(),refresh); respond(13931); timeout(); respond(159)
assert(status:find('failed') and row().profit==445)
-- Cancellation must stop the chain, including any scheduled send.
F.CheckRecipe(row(),refresh); respond(13931); F.CancelCheck()
sent=nil; send(); timeout(); assert(not sent)
-- Bat Hachee: the snapshot has three wings at 2s50c, now 2s93c.
L.db.AHMarketVersion=1
L.db.AHMarketData={[12223]={tiers={3,250}},[3713]={tiers={2,10}}}
L.RecipeData[185][1250144]={280,310,1,1,250067,1,{12223,3,3713,2}}
L.LearnedProfessions=function() return {[185]={rank=300,maximum=300}} end
L.CharacterData=function() return {professions={[185]={known={1250144}}}} end
L.API.KnowsSpell=function() return false end
L.RecipeLearnRank=function() return 1 end
local function bat() return F.Rows(false,true,'profit',185)[1] end
assert(bat().materials[1].price==750)
prices[250067],prices[12223],prices[3713]=2000,293,20
local updates,draws=0,0
F.CheckRecipe(bat(),function() updates=updates+1 end,function() draws=draws+1 end)
respond(250067); respond(12223)
assert(updates==0 and draws==3)
respond(3713)
assert(updates==1 and bat().materials[1].price==879 and bat().profit==981)
-- A bound crafted output must not block checking its tradeable materials.
L.API.ItemInfo=function(id)
    return 'Item',nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,id==500 and 1 or 0
end
local bound={sid=99,itemID=500,bound=true,materials={{id=12223}}}
F.CheckRecipe(bound,function() status=F.RecipeStatus(bound) end)
respond(12223)
assert(status=='1/1 ingredients checked')
-- Rapid clicks queue whole recipes without restarting the current search.
local function noop() end
local second = bat()
F.CheckRecipe(dish,noop)
F.CheckRecipe(second,noop)
F.CheckRecipe(second,noop)
F.CheckOutput(159,noop)
assert(F.RecipeStatus(second)=='Queued #2 of 3')
assert(F.PriceStatus(159)=='Queued #3')
respond(13931); respond(13759); timeout()
assert(F.RecipeStatus(second):find('1/3'))
respond(250067); respond(12223); respond(3713)
assert(F.PriceStatus(159)=='Checking buyout...')
respond(159)
assert(F.RecipeStatus(second):find('Checked'))
-- Leaving the view drops both the active search and pending jobs.
F.CheckRecipe(dish,noop)
F.CheckRecipe(second,noop)
F.CancelCheck()
sent=nil; send(); timeout()
assert(not sent and not F.RecipeStatus(second):find('Queued'))
F.CheckRecipe(second,noop)
respond(250067); respond(12223); respond(3713)
print('Recipe checks passed')
