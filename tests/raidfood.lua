-- Run the real queue and Raid Food view without a profession or a saved scan.
local event,send,timeout,sent,refresh
local function noop() end
local function widget()
    return {SetScript=function(self,key,fn) self[key]=fn end,SetPoint=noop,SetSize=noop,
        SetAllPoints=noop,Hide=noop,SetTexture=noop,SetText=function(self,s) self.text=s end,
        Enable=function(self) self.enabled=true end,Disable=function(self) self.enabled=false end}
end
function CreateFrame(kind)
    local frame = widget()
    function frame:RegisterEvent() event=self end
    if kind=='Button' then refresh=frame end
    return frame
end
C_Timer = {After=function(delay,fn) if delay==10 then timeout=fn else send=fn end end}
C_Item = {GetItemIconByID=function(id) return id end}
Enum = {AuctionHouseSortOrder={Price=1}}
C_AuctionHouse = {
    MakeItemKey=function(id) return {itemID=id} end,
    SendSearchQuery=function(key) sent=key.itemID end,
    GetNumCommoditySearchResults=function(id) return id==13933 and 0 or 1 end,
    HasFullCommoditySearchResults=function() return true end,
    GetCommoditySearchResultInfo=function(id)
        return {quantity=10,unitPrice=id==13932 and 2000 or 100}
    end,
}
function date() return '12:00' end
local F={Provider={db={},PROFIT_AH_CUT=.05,API={Clock=function() return 1 end,
    Call=function(fn,...) return fn(...) end},VendorPrice=function(id) if id==3713 then return 5 end end}}
for _,file in ipairs({'Scanner','Buyout','Pricing','RaidFood'}) do
    assert(loadfile(file..'.lua'))('ForeverProfit',F)
end
local status,names
local function cell(_,x,y)
    local field=widget()
    if y==14 then status=field end
    if x==48 and y>90 then names[#names+1]=field end
    return field
end
names={}
local view=F.RaidFood.Build({GetWidth=function() return 800 end,GetHeight=function() return 480 end},
    {fill=noop,cell=cell,icon=widget,profit=tostring,gold=tostring})
local function run(missing)
    assert(not refresh.enabled and status.text:find('0 / 28'))
    local seen={}
    for i=1,28 do
        sent=nil; send(); assert(sent and not seen[sent]); seen[sent]=true
        if missing==sent then timeout() else event:OnEvent('COMMODITY_SEARCH_RESULTS_UPDATED',sent) end
    end
    assert(seen[3713] and seen[250081] and not seen[250067])
    assert(refresh.enabled and status.text:find('Finished'))
end
view:OnShow(); run()
assert(#names==12 and names[1].text=='Poached Sunscale Salmon')
refresh:OnClick(); run(13760)
assert(status.text:find('1 failed') and names[1].text~='Poached Sunscale Salmon')
refresh:OnClick(); view:OnHide(); sent=nil; send(); assert(not sent)
local function get(id,results)
    for _,row in ipairs(F.RaidFood.Rows(results,false)) do if row.id==id then return row end end
end
-- Neither pending nor failed ingredients may reuse the successful first run.
assert(get(13932,{}).costStatus=='Pending')
assert(get(13932,{[13760]=false}).costStatus=='Failed')
assert(get(13933,{[13933]={}}).saleStatus=='No listing')
local values={[250070]={1,1000},[3730]={2,100},[3713]={}}
assert(get(250070,values).costStatus=='Short')
values[3730]={2,100,1,200}
local bear=get(250070,values)
assert(bear.cost==415 and bear.profit==535 and bear.roi==535/415)
print('Raid Food checks passed')
