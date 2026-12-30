local _, F = ...
local Fish = {}
F.Fishing = Fish

-- Example spots, not a claim that every waterway in a zone works.
Fish.items = {
    [6522]={'Deviate Fish','The Barrens (oases)'},
    [6358]={'Oily Blackmouth','Darkshore, Westfall'},
    [6359]={'Firefin Snapper','Stranglethorn Vale, Tanaris'},
    [13422]={'Stonescale Eel','Tanaris, Azshara'},
    [4603]={'Raw Spotted Yellowtail','Tanaris, Feralas'},
    [6289]={'Raw Longjaw Mud Snapper','Elwynn Forest, Durotar'},
    [6291]={'Raw Brilliant Smallfish','Elwynn Forest, Tirisfal Glades'},
    [6303]={'Raw Slitherskin Mackerel','Westfall, Darkshore'},
    [6308]={'Raw Bristle Whisker Catfish','Redridge Mountains, Hillsbrad'},
    [6317]={'Raw Loch Frenzy','Loch Modan'},
    [6361]={'Raw Rainbow Fin Albacore','Westfall, Wetlands'},
    [6362]={'Raw Rockscale Cod','Tanaris, Stranglethorn Vale'},
    [8365]={'Raw Mithril Head Trout','Arathi Highlands, Desolace'},
    [13754]={'Raw Glossy Mightfish','Tanaris, Feralas'},
    [13755]={'Winter Squid','Azshara (winter)'},
    [13756]={'Raw Summer Bass','Azshara (summer)'},
    [13757]={'Lightning Eel','Winterspring, Eastern Plaguelands'},
    [13758]={'Raw Redgill','Feralas, The Hinterlands'},
    [13759]={'Raw Nightfin Snapper','Feralas, Moonglade (night)'},
    [13760]={'Raw Sunscale Salmon','Feralas, Moonglade (day)'},
    [13888]={'Darkclaw Lobster','Azshara (Bay of Storms)'},
    [13889]={'Raw Whitescale Salmon','Winterspring, Eastern Plaguelands'},
    [13893]={'Large Raw Mightfish','Azshara (Bay of Storms)'},
    [21071]={'Raw Sagefish','Loch Modan, Hillsbrad'},
    [21153]={'Raw Greater Sagefish','Stranglethorn Vale, Alterac Mountains'},
}

local previous, slots
local function caught(id, count)
    ForeverProfitFishingDB = ForeverProfitFishingDB or {zones={}}
    local db = ForeverProfitFishingDB
    local now, zone = GetTime(), GetRealZoneText()
    local fresh = not previous or now-previous > 120 or db.last.zone ~= zone
    if fresh then db.last = {zone=zone,seconds=0,items={}} end
    local last = db.last
    last.items[id] = (last.items[id] or 0)+count
    -- The first fish starts the clock. Only later fish have a measured wait.
    if not fresh then
        local total = db.zones[zone] or {seconds=0,items={}}
        db.zones[zone] = total
        total.items[id] = (total.items[id] or 0)+count
        total.seconds = total.seconds+(now-previous)
        last.seconds = last.seconds+(now-previous)
    end
    previous = now
end

local events = CreateFrame('Frame')
for _,event in ipairs({'LOOT_OPENED','LOOT_SLOT_CLEARED','LOOT_CLOSED'}) do events:RegisterEvent(event) end
events:SetScript('OnEvent',function(_,event,slot)
    if event == 'LOOT_SLOT_CLEARED' then
        local item = slots and slots[slot]
        if item then slots[slot] = nil; caught(item.id,item.count) end
        return
    end
    slots = nil
    if event ~= 'LOOT_OPENED' or not IsFishingLoot or not IsFishingLoot() then return end
    slots = {}
    for i=1,GetNumLootItems() do
        local link = GetLootSlotLink(i)
        local id = link and tonumber(link:match('item:(%d+)') or '')
        if Fish.items[id] then
            local _,_,count = GetLootSlotInfo(i)
            slots[i] = {id=id,count=count or 1}
        end
    end
end)

local function estimate(record,prices)
    local value, count, priced = 0,0,0
    for id,n in pairs(record.items) do
        count = count+n
        if prices[id] then value = value+n*prices[id]; priced = priced+n end
    end
    return {value=priced>0 and value or nil,partial=priced<count,count=count,seconds=record.seconds,zone=record.zone}
end

function Fish.Rows(byName)
    local rows, prices, zones = {},{},{}
    for id,item in pairs(Fish.items) do
        prices[id] = F.Tiers(id)[2]
        rows[#rows+1] = {id=id,name=item[1],spot=item[2],price=prices[id]}
    end
    table.sort(rows,function(a,b)
        if byName or a.price == b.price then return a.name < b.name end
        return (a.price or 0) > (b.price or 0)
    end)
    local db = ForeverProfitFishingDB
    if not db then return rows,zones end
    for name,total in pairs(db.zones) do
        local row = estimate(total,prices)
        row.zone = name
        if row.seconds >= 300 and row.value then row.rate = row.value*3600/row.seconds end
        zones[#zones+1] = row
    end
    table.sort(zones,function(a,b)
        if a.rate == b.rate then return a.zone < b.zone end
        return (a.rate or 0) > (b.rate or 0)
    end)
    return rows,zones,estimate(db.last,prices)
end
