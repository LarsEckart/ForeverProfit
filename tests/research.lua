-- Run from ForeverProfit. No crafting files, AH API or frames are loaded.
local timers, calls, cold = {}, 0, true
C_Timer = {After=function(_,fn) timers[#timers+1] = fn end}
local function flush()
    while #timers > 0 do table.remove(timers,1)() end
end
SlashCmdList = {}
function GetServerTime() return 100 end
C_Item = {
    GetItemInfo=function(link)
        calls = calls + 1
        if link == 3 then return nil end
        if link == 2 then return 'Too high',nil,2,31,26 end
        return 'Cloak of the Eagle',nil,2,20,15,nil,nil,nil,'INVTYPE_CLOAK',nil,nil,4,1
    end,
    GetItemStats=function(link)
        if link == 'missing' then return {} end
        if cold then cold = false; return nil end
        return {ITEM_MOD_STAMINA_SHORT=2, ITEM_MOD_INTELLECT_SHORT=2}
    end,
}
local saved = {rows={'previous'}}
ForeverProfitResearchDB = saved
dofile('Research/Collect.lua')
local command = SlashCmdList.FOREVERPROFITRESEARCH
assert(calls == 0 and #timers == 0)
command('') -- no CheapUpgrades
assert(calls == 0 and ForeverProfitResearchDB == saved)
local items = {'item:1:99#10','item:1::#3000',{l='item:1::',p=1500}}
CheapUpgrades = {
    History={RealmKey=function() return 'market' end},
    db={scans={market={items=items,time=90}}},
    SuffixData={items={[1]=1,[2]=1,[3]=1},lists={{[14300]=12718,[14301]=12719}}},
    Scanner={KeyFromLink=function() return 1,14300 end,
        LinkFromKey=function(k) return k.itemSuffix == 14300 and 'cloak' or 'missing' end},
}
command(''); command('stop'); flush()
assert(ForeverProfitResearchDB == saved)
command(''); flush()
local result = ForeverProfitResearchDB
assert(result.missingBases == 1 and result.missingVariants == 1)
assert(#result.rows == 1 and result.priced == 1 and result.cheap == 1 and result.scanTime == 90)
assert(result.rows[1] == '1;14300;15;20;INVTYPE_CLOAK;4;1;1500;INTELLECT=2,STAMINA=2;Cloak of the Eagle')
assert(items[1]=='item:1:99#10' and #items==3)
CheapUpgrades.db.scans = nil
command(''); flush()
assert(#ForeverProfitResearchDB.rows == 1 and ForeverProfitResearchDB.priced == 0)
command('clear'); assert(not ForeverProfitResearchDB)
print('Research tests passed')
