local event, now, zone, fishing, item, count
function CreateFrame()
    return {RegisterEvent=function() end,SetScript=function(_,_,fn) event=fn end}
end
function GetTime() return now end
function GetRealZoneText() return zone end
function IsFishingLoot() return fishing end
function GetNumLootItems() return 1 end
function GetLootSlotLink() return 'item:'..item end
function GetLootSlotInfo() return nil,nil,count end
local prices = {[6358]=200,[13422]=400}
local F = {Tiers=function(id) return {1,prices[id]} end}
assert(loadfile('Fishing.lua'))('ForeverProfit',F)
assert(loadfile('FishingView.lua'))('ForeverProfit',F)
local function loot(time,id,n,skip)
    now,item,count = time,id,n or 1
    event(nil,'LOOT_OPENED')
    if not skip then event(nil,'LOOT_SLOT_CLEARED',1) end
    event(nil,'LOOT_SLOT_CLEARED',2)
    event(nil,'LOOT_CLOSED')
    event(nil,'LOOT_SLOT_CLEARED',1)
end
zone='Tanaris'
loot(0,6358)
fishing=true
loot(1,6358,1,true)
loot(2,9999)
assert(not ForeverProfitFishingDB)
loot(5,13422)
loot(105,6358,2)
loot(205,6359)
local rows,zones,last=F.Fishing.Rows()
assert(rows[1].id==13422 and rows[1].price==400 and last.count==4 and last.value==800 and last.partial)
assert(zones[1].seconds==200 and not zones[1].rate)
loot(305,13422)
rows,zones,last=F.Fishing.Rows()
assert(last.seconds==300 and last.value==1200)
assert(zones[1].rate==800*12 and zones[1].partial)
prices[6359]=100
loot(426,6359)
rows,zones,last=F.Fishing.Rows(true)
assert(rows[1].name=='Darkclaw Lobster' and not zones[1].partial)
assert(last.seconds==0 and last.count==1 and zones[1].rate==900*12)
zone='Feralas'
loot(430,6358)
rows,zones,last=F.Fishing.Rows()
assert(last.zone==zone and last.count==1 and last.seconds==0)
-- A scrolled row must check its current fish, not the one it first displayed.
local buttons,areas,labels = {},{},{}
local function noop() end
local function widget()
    return {SetPoint=noop,SetSize=noop,Hide=noop,SetAllPoints=noop,SetTexture=noop,
        SetHighlightTexture=noop,SetMaxLines=noop,EnableMouseWheel=noop,
        SetShown=function(self,shown) self.shown=shown end,
        SetText=function(self,s) self.text=s end,
        SetScript=function(self,k,fn) self[k]=fn end}
end
function CreateFrame(kind)
    local frame = widget()
    local frames = kind=='Button' and buttons or areas
    frames[#frames+1] = frame
    return frame
end
C_Item = {GetItemIconByID=function(id) return id end}
F.PriceStatus=function() return 'Cached buyout' end
F.CancelCheck=noop
local checked
F.RecipeStatus=F.PriceStatus
F.CheckRecipe=function(row,done)
    assert(row.materials[1].id==checked)
    F.CheckOutput(row.itemID,done)
end
F.CheckOutput=function(id,done) checked=id; prices[id]=999; done() end
local function label(_,_,y)
    labels[y] = widget()
    return labels[y]
end
local cooking = {}
F.Provider = {RecipeData={[185]=cooking},PROFIT_AH_CUT=.05,VendorPrice=function(id)
    if id==159 then return 5 end
end,API={ItemInfo=function(id) return 'Dish '..id end,SpellName=noop}}
assert(loadfile('Pricing.lua'))('ForeverProfit',F)
C_TooltipInfo = {GetItemByID=function(id)
    return {lines={{leftText='Food'},{leftText='Use: Restores mana '..id}}}
end}
local view = F.Fishing.Build({GetWidth=function() return 800 end,GetHeight=function() return 500 end},
    {fill=noop,icon=widget,cell=label,label=label,gold=tostring,profit=tostring})
view:Refresh()
local sort,first = buttons[1],buttons[2]
sort:OnClick()
areas[2]:OnMouseWheel(-1)
local alphabetical = F.Fishing.Rows(true)
first:OnClick()
assert(checked==alphabetical[4].id and first.itemID==checked)
assert(F.Fishing.Rows()[1].price==999)
local nextDish,dish = buttons[#buttons-1],buttons[#buttons]
assert(not dish.shown and labels[175].text:find('Open Cooking'))
local id = checked
cooking[1] = {0,0,0,0,13931,1,{159,1,id,1}}
cooking[2] = {0,0,0,0,13932,1,{id,1}}
cooking[3] = {0,0,0,0,13933,1,{159,id}} -- a quantity isn't a fish ID
prices[13931] = 2000
view:Refresh()
assert(nextDish.shown and dish.shown and dish.itemID==13931)
assert(labels[175].text=='Use: Restores mana 13931')
local recipes = F.FishRecipes(id)
assert(#recipes==2 and recipes[1].profit==896 and recipes[2].profit==nil)
nextDish:OnClick()
assert(dish.itemID==13932 and labels[175].text:find('13932'))
dish:OnClick()
assert(checked==13932 and F.FishRecipes(id)[2].sale==999)
nextDish:OnClick()
assert(dish.itemID==13931)
print('Fishing tests passed')
