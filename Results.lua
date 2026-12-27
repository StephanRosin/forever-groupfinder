local ADDON, ns = ...

-- Results: Finder's plain results become rows for the window. Pure: no
-- client calls. Every field of a result may be nil (a secret that Finder
-- converted), so every read is checked by type.

local Results = {}
ns.Results = Results

local Memory = ns.Memory

local FIT_RANK = { FITS = 0, HIGH = 1, LOW = 2 }
local NO_FIT = 3

-- nil means we cannot confirm a vacancy, but should not dim the row.
local function roomFor(counts, myRoles)
    local known = #myRoles > 0
    for _, role in ipairs(myRoles) do
        local remaining = counts[role .. "_REMAINING"]
        if type(remaining) ~= "number" then known = false
        elseif remaining > 0 then return true end
    end
    if known then return false end
end

-- Use the activity under which this result appears, including when a
-- group lists several raids and the player checked only one of them.
local function sectionID(ids, checked)
    if type(ids) ~= "table" then return nil end
    if checked and next(checked) then
        for _, id in ipairs(ids) do
            if checked[id] then return id end
        end
    end
    return ids[1]
end

local function assignedRoles(members, counts, occupied)
    local have = { TANK = 0, HEALER = 0, DAMAGER = 0 }
    for _, member in ipairs(members) do
        local role = member.role
        if have[role] then have[role] = have[role] + 1 end
    end
    if have.TANK + have.HEALER + have.DAMAGER == occupied then return have end
    -- Individual player info can still be loading when the totals arrive.
    if type(counts.TANK) == "number" and type(counts.HEALER) == "number" and type(counts.DAMAGER) == "number"
        and counts.TANK + counts.HEALER + counts.DAMAGER == occupied then return counts end
end

-- Raids can report "size minus members of this role" for each role.
-- Trust concrete vacancies when they account for the actual open places.
-- Otherwise reserve missing tanks and required healers before offering DPS.
local function groupRoom(result, members, counts, myRoles, checked)
    if #myRoles == 0 then return nil end
    local id = sectionID(result.activityIDs, checked)
    local needs = id and ns.Activities.RaidNeeds(id)   -- plain: Finder converted the activity ids
    if not needs then return roomFor(counts, myRoles) end

    local occupied = #members
    if type(result.numMembers) == "number" then occupied = math.max(occupied, result.numMembers) end
    local open = needs.size - occupied
    if open <= 0 then return false end
    local remaining = 0
    for _, role in pairs(ns.Roles.ID) do
        local n = counts[role .. "_REMAINING"]
        if type(n) == "number" and n > 0 then remaining = remaining + n end
    end
    if remaining == open then return roomFor(counts, myRoles) end

    local have = assignedRoles(members, counts, occupied)
    if not have then return nil end
    local tanks = math.max(0, needs.tanks - have.TANK)
    local healers = math.max(0, needs.healers - have.HEALER)
    local fits = {
        TANK = tanks > 0,
        HEALER = healers > 0 or (have.HEALER < needs.maxHealers and open > tanks),
        DAMAGER = open > tanks + healers,
    }
    for _, role in ipairs(myRoles) do
        if fits[role] then return true end
    end
    return false
end

-- The best (lowest rank) fit of the activities; nil when none is known.
local function bestFit(ids, activityFit)
    local best, rank = nil, NO_FIT
    if type(ids) ~= "table" or not activityFit then return nil end
    for _, id in ipairs(ids) do
        local fit = activityFit(id)
        local r = FIT_RANK[fit]
        if r and r < rank then best, rank = fit, r end
    end
    return best
end

local function activityText(ids)
    local names = {}
    if type(ids) == "table" then
        for _, id in ipairs(ids) do
            local name = ns.Activities and ns.Activities.Name(id)
            if type(name) == "string" then names[#names + 1] = name:lower() end
        end
    end
    return table.concat(names, "\n")
end

local function isPlayer(r)
    local members = type(r.members) == "table" and r.members or {}
    return r.numMembers == 1 and #members <= 1
end

local function buildRow(r, myRoles, checked)
    local members = type(r.members) == "table" and r.members or {}
    local player = isPlayer(r)
    local first = members[1] or {}
    local counts = type(r.counts) == "table" and r.counts or {}
    local room
    if not player then room = groupRoom(r, members, counts, myRoles, checked) end
    local leader = r.leaderName
    if player and type(leader) ~= "string" then leader = first.name end
    local key = Memory.Key(r)
    local row = {
        id = r.id, kind = player and "PLAYER" or "GROUP",
        activityIDs = r.activityIDs, leader = leader, comment = r.comment, age = r.age,
        members = members, counts = counts,
        freeForMe = room == true, noRoom = room == false,
        friend = r.friends, guild = r.guild,
        seen = Memory.IsSeen(key),
        area = player and first.area or nil, areaCached = r.areaCached, partyGUID = r.partyGUID,
        own = r.hasSelf, numMembers = r.numMembers,
        roles = player and first.lfgRoles or nil,
        delisted = r.isDelisted, reportPartyGUID = r.reportPartyGUID,
        voice = r.voiceMode, newPlayerFriendly = r.newPlayerFriendly,
        playstyle = ns.Playstyle.Valid(r.generalPlaystyle) and r.generalPlaystyle or nil,   -- plain: Finder converted the row
        key = key,
    }
    row.stars, row.ratedName, row.ratedCount = ns.Ratings.Lowest(row)
    return row
end

-- A class from the set already in the row: any member of a group, the
-- player of a player row. A member without a known class never counts.
local function classTaken(row, classes)
    for _, m in ipairs(row.members) do
        if type(m) == "table" and m.classFile and classes[m.classFile] then return true end   -- plain: Finder converted the row
    end
    return false
end

local function matchesText(row, text)
    if type(row.comment) == "string" and row.comment:lower():find(text, 1, true) then return true end
    if type(row.leader) == "string" and row.leader:lower():find(text, 1, true) then return true end
    return activityText(row.activityIDs):find(text, 1, true) ~= nil
end

local function positive(n) return type(n) == "number" and n > 0 end

-- Friends or guild members listed: the two sort together.
local function known(row) return positive(row.friend) or positive(row.guild) end

local function sorter(friendsFirst)
    return function(a, b)
        if friendsFirst then
            local ka, kb = known(a), known(b)
            if ka ~= kb then return ka end
        end
        if a.freeForMe ~= b.freeForMe then return a.freeForMe end
        local fa, fb = FIT_RANK[a.fit] or NO_FIT, FIT_RANK[b.fit] or NO_FIT
        if fa ~= fb then return fa < fb end
        local ga, gb = a.age or math.huge, b.age or math.huge   -- plain: our row, Finder already cleaned it
        if ga ~= gb then return ga < gb end
        return (a.id or 0) < (b.id or 0)   -- plain: our row
    end
end

-- The checked activities (a set): a row matches when any of its activities
-- is checked; with none checked, when any is in the category (an activity
-- of unknown category counts as in it).
local function matchesActivities(row, checked, categoryID, categoryOf)
    local ids = type(row.activityIDs) == "table" and row.activityIDs or {}   -- plain: Finder converted the row
    if next(checked) ~= nil then
        for _, id in ipairs(ids) do
            if checked[id] then return true end
        end
        return false
    end
    if not (categoryID and categoryOf) then return true end
    if #ids == 0 then return true end
    for _, id in ipairs(ids) do
        local c = categoryOf(id)
        if c == nil or c == categoryID then return true end
    end
    return false
end

-- Players: by role (Tank, Healer, DPS; several roles count as the first
-- of them; none last), then level, highest first; or by level only; or
-- newest first. Ties: level, then age, then id. Friends and guild first
-- with friendsFirst.
local ROLE_RANK = { tank = 1, healer = 2, dps = 3 }
Results.PLAYER_SORTS = { "ROLE", "LEVEL", "NEWEST" }

local function roleRank(row)
    local roles = type(row.roles) == "table" and row.roles or {}   -- plain: Finder converted the row
    local best = 4
    for key, rank in pairs(ROLE_RANK) do
        if roles[key] == true and rank < best then best = rank end
    end
    return best
end

local function levelOf(row)
    local m = type(row.members) == "table" and row.members[1] or nil   -- plain: Finder converted the row
    return m and type(m.level) == "number" and m.level or 0   -- plain: Finder converted the row
end

function Results.PlayerSorter(mode, friendsFirst)
    return function(a, b)
        if friendsFirst then
            local ka, kb = known(a), known(b)
            if ka ~= kb then return ka end
        end
        if mode == "ROLE" then
            local ra, rb = roleRank(a), roleRank(b)
            if ra ~= rb then return ra < rb end
        end
        if mode ~= "NEWEST" then
            local la, lb = levelOf(a), levelOf(b)
            if la ~= lb then return la > lb end
        end
        local ga, gb = a.age or math.huge, b.age or math.huge   -- plain: our row, Finder already cleaned it
        if ga ~= gb then return ga < gb end
        return (a.id or 0) < (b.id or 0)   -- plain: our row
    end
end

-- Group rows in one section per activity: { id = activityID or false,
-- rows = { ... } }. A group goes once, into the section of its first
-- activity that is checked (its first activity when nothing is checked).
-- Sections follow order (activity ids as the activity list shows them),
-- unknown ones after, by id; rows keep their order. Pure.
function Results.Sections(groups, checked, order)
    local checkedSet = {}
    for _, id in ipairs(checked or {}) do checkedSet[id] = true end
    local byID, sections = {}, {}
    for _, row in ipairs(groups or {}) do
        local key = sectionID(row.activityIDs, checkedSet) or false
        local section = byID[key]
        if not section then
            section = { id = key, rows = {} }
            byID[key] = section
            sections[#sections + 1] = section
        end
        section.rows[#section.rows + 1] = row
    end
    local rank = {}
    for i, id in ipairs(order or {}) do rank[id] = i end
    table.sort(sections, function(a, b)
        local ra, rb = rank[a.id] or math.huge, rank[b.id] or math.huge
        if ra ~= rb then return ra < rb end
        local ia, ib = a.id or math.huge, b.id or math.huge   -- plain: our own value
        return ia < ib
    end)
    return sections
end

function Results.Build(results, ctx)
    local filters = ctx.filters or {}
    local text = type(filters.text) == "string" and filters.text ~= "" and filters.text:lower() or nil
    local out = { groups = {}, players = {}, lowGroups = 0, lowPlayers = 0 }
    -- ctx.myRoles: my selected roles; ns.Roles.List() by default.
    local myRoles = ctx.myRoles or ns.Roles.List()
    for _, r in ipairs(results or {}) do
        local row = buildRow(r, myRoles, filters.activities)
        row.fit = bestFit(row.activityIDs, ctx.activityFit)
        local keep = not Memory.IsIgnored(row.leader) and not Memory.IsHidden(row.key)
        if keep and filters.activities and not matchesActivities(row, filters.activities, filters.categoryID, ctx.activityCategory) then keep = false end
        if keep and filters.myRole and row.kind == "GROUP" and not row.freeForMe then keep = false end
        if keep and filters.levelFits and row.fit ~= nil and row.fit ~= "FITS" then keep = false end
        if keep and filters.hideSeen and row.seen then keep = false end
        -- filters.classes: my class and my party's (a set); nil keeps all.
        if keep and type(filters.classes) == "table" and classTaken(row, filters.classes) then keep = false end
        -- filters.playstyles: a set of playstyles; nil or empty keeps all.
        if keep and type(filters.playstyles) == "table" and next(filters.playstyles) ~= nil
            and not (row.playstyle and filters.playstyles[row.playstyle]) then keep = false end   -- plain: our own value
        if keep and text and not matchesText(row, text) then keep = false end
        if ctx.recruiting and row.kind == "PLAYER" and (row.own or row.delisted) then keep = false end
        if keep and row.kind == "PLAYER" and ctx.roleFilter and not (row.roles and row.roles[ctx.roleFilter]) then keep = false end
        if keep and row.stars and row.stars <= ns.Ratings.LOW then
            local key = row.kind == "GROUP" and "lowGroups" or "lowPlayers"
            out[key] = out[key] + 1
            keep = not filters.hideLowRatings
        end
        if keep then
            if ctx.destination then
                row.destination, row.inDungeon, row.target = ctx.destination(row)
            end
            local list = row.kind == "PLAYER" and out.players or out.groups
            list[#list + 1] = row
        end
    end
    local sort = sorter(ns.Settings.Get("sortFriendsFirst"))
    table.sort(out.groups, sort)
    local normal = Results.PlayerSorter(ns.Settings.Get("playerSort"), ns.Settings.Get("sortFriendsFirst"))
    table.sort(out.players, function(a, b)
        if ctx.recruitSort == "ZONE" and (a.destination ~= nil) ~= (b.destination ~= nil) then
            return a.destination ~= nil
        end
        if ctx.recruitSort and (a.stars or 0) ~= (b.stars or 0) then
            -- Unknown is neutral, ahead of a known poor rating.
            return (a.stars or 2.5) > (b.stars or 2.5)
        end
        return normal(a, b)
    end)
    return out
end
