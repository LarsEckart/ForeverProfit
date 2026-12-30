-- Run from ForeverProfit. Fixtures include cheaper enchanted copies and
-- an unlisted level 16 cloak that sets the breakpoint for a level 17 ask.
local F, timers = {Provider={PROFIT_AH_CUT=.05}}, {}
assert(loadfile('Flipping/Market.lua'))('ForeverProfit',F)
assert(loadfile('Flipping/View.lua'))('ForeverProfit',F)
local M = F.Flips
assert(not M.Source())
local function flush() while #timers > 0 do table.remove(timers,1)() end end
C_Timer = {After=function(_,fn) timers[#timers+1]=fn end}
local levels = {22,23,22,25,16,17,26,21,24}
local ids = {}
for i in ipairs(levels) do ids[i]=1 end
local cold = true
C_Item = {
    GetItemInfo=function(link)
        local i = tonumber(link)
        if i==1 and cold then cold=false; return end
        local slot = (i==5 or i==6) and 'CLOAK' or 'HAND'
        return 'Item '..i,nil,2,levels[i]+5,levels[i],nil,nil,nil,slot,1,nil,4,i==8 and 3 or 2
    end,
    GetItemStats=function(link)
        local i = tonumber(link)
        local n = i==9 and 4 or 5
        return {ITEM_MOD_STAMINA_SHORT=n,ITEM_MOD_INTELLECT_SHORT=n,RESISTANCE0_NAME=levels[i]+33}
    end,
}
CheapUpgrades = {
    db={}, History={RealmKey=function() return 'test' end},
    SuffixData={items=ids,lists={{[14300]=12718,[14301]=12719}}},
    Scanner={LinkFromKey=function(k) assert(k.itemSuffix==14300); return tostring(k.itemID) end,
        KeyFromLink=function(s) return tonumber(s:match('item:(%d+)')),tonumber(s:match(':(%d+)$')) end},
}
local cu, empty = M.Source()
assert(cu and not empty)
local scan={time=30,offers={}}
for id,price in pairs({1535,5052,5800,9000,[6]=7000,[7]=1,[8]=2,[9]=3}) do
    scan.offers[#scan.offers+1]={key=id..':14300',buy=price,copies=1}
end
M.Load(cu,scan,function() error('canceled work published') end)
M.Cancel(); flush()
local rows
M.Load(cu,scan,function(r,missing) rows=r; assert(missing==0) end)
flush()
assert(#rows==7)
local ranked=M.Rank(rows,9900,false,.05)
local gloves=ranked[1]
assert(gloves.item.id==1 and gloves.buy==1535 and gloves.first==22 and gloves.next==5052)
assert(gloves.target==5051 and gloves.fee==253 and gloves.profit==3263)
assert(#M.Rank(rows,9900,true,.05)==4)
for _,row in ipairs(rows) do
    if row.item.id==6 then assert(row.first==16 and not row.next and row.target==9900) end
end
M.Rank(rows,4500,false,.05)
assert(gloves.target==4500 and gloves.profit==2740)
local updated
M.Load(cu,{offers={{key='1:14300',buy=2000,copies=1}}},function(r) updated=r end)
flush()
assert(#updated==1 and not updated[1].next and updated[1].buy==2000)
assert(#M.Rank(updated,2000,false,.05)==0)
-- An outlying 40g ask should not beat a much better return on a 4s buy.
local function offer(buy,other,count,level)
    return {item={level=level,name='test'},first=11,buy=buy,next=other,matches=count}
end
local tunic = offer(6300,400000,1,11)
local cord = offer(396,8999,1,12)
local unknown = offer(1,nil,0,11)
local deals = {tunic,cord,unknown}
local sorted = M.Rank(deals,9900,false,.05,10000,3000)
assert(sorted[1]==cord and sorted[2]==tunic and sorted[3]==unknown)
assert(tunic.discount==1-6300/9900 and tunic.profit==3105)
assert(cord.profit==8152 and cord.roi==8152/396)
assert(#M.Rank(deals,9900,false,.05,2000,3000)==2)
assert(#M.Rank(deals,9900,false,.05,396,8152)==2)
assert(#M.Rank(deals,9900,false,.05,396,8153)==1)
local first, extra = offer(396,8999,1,11), offer(396,8999,2,12)
M.Rank({first,extra,cord},9900,false,.05)
assert(first.score>cord.score and extra.score>cord.score)
-- Reopen after incomplete data: retry just the missing base and variant.
local G = {}
assert(loadfile('Flipping/Market.lua'))('ForeverProfit',G)
local get, stats = C_Item.GetItemInfo,C_Item.GetItemStats
local available, goodReads = false,0
C_Item.DoesItemExistByID=function(i) return i~=9 end
C_Item.GetItemInfo=function(i)
    assert(i~=9)
    if i==1 then goodReads=goodReads+1 end
    if i~=2 or available then return get(i) end
end
C_Item.GetItemStats=function(link)
    if link~='3' or available then return stats(link) end
end
local gaps
G.Flips.Load(cu,scan,function(_,total,bases,variants)
    assert(bases==1 and variants==1)
    gaps=total
end)
flush(); assert(gaps==2)
available=true
G.Flips.Load(cu,scan,function(r,total)
    gaps=total
    assert(#r==6)
end)
flush(); assert(gaps==0 and goodReads==1)
-- Reproduce the pants: 8s44c, seven copies for 11s44c, then 99s14c.
-- The compact scan alone cannot tell us this, so wait for the full listing pass.
local raw, hook = {}, nil
function UnitName() return 'Me' end
C_AuctionHouse = {
    GetNumReplicateItems=function() return #raw end,
    GetReplicateItemInfo=function(i)
        local r=raw[i+1]
        return 'gear',nil,1,2,nil,nil,nil,nil,nil,r[2],nil,nil,nil,r[3],nil,nil,tonumber(r[1]:match('item:(%d+)'))
    end,
    GetReplicateItemLink=function(i) return raw[i+1][1] end,
}
function cu:IngestScan() end
function hooksecurefunc(object,method,fn)
    assert(object==cu and method=='IngestScan'); hook=fn
end
assert(loadfile('Flipping/Competition.lua'))('ForeverProfit',F)
local function snapshot(time)
    local saved={time=time,total=#raw}
    cu.db.scans={test=saved}; cu.Scanner.lastReadCount=#raw
    hook(cu,{},saved)
    return saved
end
raw={{'item:1::14300',9914},{'item:1:99:14300',5},{'item:1::14301',7},
    {'item:1::14300',10,'Me'},{'item:2::14300',3535}}
for i=1,7 do raw[#raw+1]={'item:1::14300',1144} end
raw[#raw+1]={'item:1::14300',844}
local saved=snapshot(50)
local before,reading=M.Competition(cu,saved)
assert(not before and reading); flush()
local function results(s)
    local data = M.Competition(cu,s)
    assert(data and not M.Competition(cu,{time=49,total=s.total}))
    local out
    M.Load(cu,data,function(r) out=r end); flush()
    return out
end
local pants=results(saved)
assert(#pants==2 and #M.Rank(pants,9900,false,.05,2000,3000)==0)
local deal=M.Rank(pants,9900,false,.05,2000,0)[1]
assert(deal.copies==9 and deal.second==1144 and deal.equivalent==3535)
assert(deal.target==1143 and deal.fee==58 and deal.profit==241)
raw[#raw+1]={'item:1::14300',844}
saved=snapshot(51); flush()
local tied=results(saved)
assert(#M.Rank(tied,9900,false,.05,2000,0)==0)
raw={{'item:1::14300',844},{'item:1::14300',9914},{'item:2::14300',3535}}
saved=snapshot(52); flush()
local peers=results(saved)
assert(M.Rank(peers,9900,false,.05,2000,0)[1].target==3534)
assert(M.Rank(peers,2000,false,.05,2000,0)[1].target==2000)
saved=snapshot(53); raw[3]=nil; flush()
assert(not M.Competition(cu,saved))
print('Flipping tests passed')
