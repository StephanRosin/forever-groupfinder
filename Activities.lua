local ADDON, ns = ...

-- Activities: categories, activities, how well the player's level fits, and
-- the level-range switch. Built on the read-only Finder accessors.

local Activities = {}
ns.Activities = Activities

local Finder = ns.Finder

-- The categories the client knows in the Classic group finder, in display order.
local CATEGORY_ORDER = { 2, 114, 116, 118, 120 }

local cache = {}

local function clear() cache = {} end
Finder.On("AVAILABILITY", clear)
ns.On("PLAYER_LEVEL_UP", clear)

function Activities.Categories()
    local available = {}
    for _, id in ipairs(Finder.Categories()) do available[id] = true end
    local out = {}
    for _, id in ipairs(CATEGORY_ORDER) do
        if available[id] then
            local info = Finder.CategoryInfo(id)
            local name = info and info.name
            if type(name) ~= "string" or name == "" then name = ns.L["CATEGORY_" .. id] end
            out[#out + 1] = { id = id, name = name }
        end
    end
    return out
end

-- nil when the client does not know the activity.
function Activities.Info(id)
    local c = cache[id]
    if c ~= nil then return c or nil end
    local a = Finder.ActivityInfo(id)
    if not a then
        cache[id] = false
        return nil
    end
    local name = a.fullName or ""   -- plain: Finder.ActivityInfo converted it
    local short = a.shortName
    if type(short) ~= "string" or short == "" then short = name end
    c = {
        id = id, name = name, shortName = short, categoryID = a.categoryID,
        minLevel = a.minLevelSuggestion or 0, maxLevel = a.maxLevelSuggestion or 0,
        maxPlayers = a.maxNumPlayers or 0,
        mapID = a.mapID,       -- the instance (Abbrev.lua's first key)
        groupID = a.groupFinderActivityGroupID,
        groupName = a.groupFinderActivityGroupID and Finder.ActivityGroupName(a.groupFinderActivityGroupID) or nil,
    }
    cache[id] = c
    return c
end

function Activities.Name(id)
    local a = Activities.Info(id)
    return a and a.name or nil   -- plain: our own cache entry
end

-- Raid search only. Some activities omit the instance map, so also
-- recognise the client names in the addon's supported languages.
local BARROW, HYJAL = 3052, 2981
local raidNames = {
    ["The Barrow Deeps"] = BARROW, ["Barrow Deeps"] = BARROW, ["Die Tiefengrabhügel"] = BARROW,
    ["Cavernas del Túmulo"] = BARROW, ["Les profondeurs des Saisons"] = BARROW,
    ["Hyjal Summit"] = HYJAL, ["Hyjalgipfel"] = HYJAL, ["Cima Hyjal"] = HYJAL,
    ["Sommet d’Hyjal"] = HYJAL, ["Sommet d'Hyjal"] = HYJAL,
}
local raidNeeds = {
    [BARROW] = { size = 10, tanks = 2, healers = 2, maxHealers = 2 },
    [HYJAL] = { size = 20, tanks = 2, healers = 4, maxHealers = 5 },
}

function Activities.RaidNeeds(id)
    local info = Activities.Info(id)
    if not info or info.categoryID ~= 114 then return nil end
    return raidNeeds[info.mapID] or raidNeeds[raidNames[info.name]]
end

-- Blizzard's rule (LFGUtil_GetFilteredActivities): a bound of 0 means "no bound".
function Activities.Fit(info, level)
    if info.minLevel > 0 and level < info.minLevel then return "HIGH" end
    if info.maxLevel > 0 and level > info.maxLevel then return "LOW" end
    return "FITS"
end

-- Instance map -> world map containing the entrance. Compare localised
-- zone names only. A matching zone says nothing about distance to the portal.
local ENTRANCE_ZONE = {
    [33] = 1421, [34] = 1453, [36] = 1436, [43] = 1413, [47] = 1413, [48] = 1440,
    [70] = 1418, [90] = 1426, [109] = 1435, [129] = 1413, [189] = 1420, [209] = 1446,
    [229] = 1427, [230] = 1427, [289] = 1422, [329] = 1423, [349] = 1443, [389] = 1454, [429] = 1444,
}

-- Forever-specific entrances (ForeverDungeonJournal). The client does
-- not always supply an instance ID. Unknown names never imply proximity.
local FOREVER_ZONE = {
    ["City of Dalaran"] = 1416, ["The Drowned City"] = 1434, ["Krol'dok Stronghold"] = 2548,
    ["Alcaz Prison"] = 1445, ["Alcaz Island Prison"] = 1445, ["Blackmaw Hold"] = 1447,
    ["Shaper's Terrace"] = 1449, ["Hall of Thanes"] = 1455, ["Excavation Site: Wetlands"] = 1437,
    ["Ruins of Lordaeron"] = 1420,
}

-- Only a shared, selected activity counts, never another dungeon on the
-- candidate's list. Missing geography leaves the reported location untouched.
function Activities.DestinationMatcher(checked)
    local zones = {}
    for id in pairs(checked) do
        local info = Activities.Info(id)
        if info then
            local map = ENTRANCE_ZONE[info.mapID] or FOREVER_ZONE[info.name]
            local zone = map and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
            -- A wing may be listed as "Dire Maul (West)" while the
            -- location is only "Dire Maul". Never infer the actual wing.
            local instance = info.name:match("^(.+) %([^()]+%)$")
            zones[id] = { dungeon = info.name, instance = instance, area = zone and zone.name }
        end
    end
    return function(row)
        local target, nearby
        for _, id in ipairs(row.activityIDs or {}) do   -- plain: Finder converted the ids
            if checked[id] then
                target = target or id
                local z = zones[id]
                if z and not row.areaCached and type(row.area) == "string" and row.area ~= "" then
                    if row.area == z.dungeon or row.area == z.instance then return id, true, id end
                    if row.area == z.area then nearby = nearby or id end
                end
            end
        end
        return nearby, false, nearby or target
    end
end

local FIT_RANK = { FITS = 0, LOW = 1, HIGH = 1 }

-- opts = { levelRangeOnly = bool, text = string }
function Activities.List(categoryID, opts)
    opts = opts or {}
    local level = UnitLevel("player")
    local text = opts.text and opts.text ~= "" and opts.text:lower() or nil
    local out = {}
    for _, id in ipairs(Finder.Activities(categoryID)) do
        local a = Activities.Info(id)
        if a then
            local fit = Activities.Fit(a, level)
            local keep = not (opts.levelRangeOnly and fit ~= "FITS")
            if keep and text then
                keep = a.name:lower():find(text, 1, true) ~= nil or a.shortName:lower():find(text, 1, true) ~= nil
            end
            if keep then
                out[#out + 1] = {
                    id = id, name = a.name, shortName = a.shortName, minLevel = a.minLevel, maxLevel = a.maxLevel,
                    maxPlayers = a.maxPlayers, groupName = a.groupName, fit = fit,
                }
            end
        end
    end
    table.sort(out, function(x, y)
        if x.fit ~= y.fit and (x.fit == "FITS" or y.fit == "FITS") then return x.fit == "FITS" end
        if x.minLevel ~= y.minLevel then return x.minLevel < y.minLevel end
        local nx, ny = x.name:lower(), y.name:lower()
        if nx ~= ny then return nx < ny end
        return x.id < y.id
    end)
    return out
end
