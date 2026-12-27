local function raidFilter(t)
    t.section("Raid vacancies")
    t.window()
    t.open()
    local ns, M, check = t.ns, t.M, t.check
    local W, lfg = ns.Window, M.lfg
    lfg.activities[101] = { categoryID = 114, fullName = "Die Tiefengrabhügel", mapID = 3052, maxNumPlayers = 10 }
    lfg.activities[102] = { categoryID = 114, fullName = "Hyjal Summit", maxNumPlayers = 20 }
    lfg.activities[103] = { categoryID = 114, fullName = "Other", maxNumPlayers = 20 }
    M.Fire("LFG_LIST_AVAILABILITY_UPDATE")
    ns.Settings.SetMany({ category = 114, filterMyRole = true, layout = "FIELDBOOK" })
    ns.Roles.Set({ dps = true })
    local function raid(id, tanks, heals, dps)
        local size = lfg.activities[id].maxNumPlayers
        local members = {}
        for i = 1, tanks + heals + dps do
            members[i] = t.member("Member" .. i, "DRUID", 60)
            members[i].assignedRole = i <= tanks and "TANK" or i <= tanks + heals and "HEALER" or "DAMAGER"
        end
        t.result(1, "Member1", members, { activityIDs = { id } })
        lfg.counts[1] = { TANK_REMAINING = size - tanks, HEALER_REMAINING = size - heals, DAMAGER_REMAINING = size - dps }
    end
    local function fits(...)
        return #ns.Results.Build(ns.Finder.Results(), { myRoles = { ... }, filters = { myRole = true } }).groups == 1
    end
    raid(101, 1, 2, 6)
    check("Barrow needs second tank", fits("DAMAGER"), false)
    check("tank still fits", fits("TANK"), true)
    raid(101, 2, 1, 6)
    check("Barrow needs second healer", fits("DAMAGER"), false)
    check("any selected role may fit", fits("DAMAGER", "HEALER"), true)
    raid(101, 1, 1, 6)
    check("both vacancies reserved", fits("DAMAGER"), false)
    raid(101, 1, 1, 5)
    check("one spare place after support", fits("DAMAGER"), true)
    raid(101, 2, 2, 5)
    check("Barrow sixth DPS", fits("DAMAGER"), true)
    check("Barrow healer cap", fits("HEALER"), false)
    lfg.counts[1] = { TANK_REMAINING = 0, HEALER_REMAINING = 1, DAMAGER_REMAINING = 0 }
    check("specific client vacancy takes precedence", fits("DAMAGER"), false)
    check("specific client vacancy accepts healer", fits("HEALER"), true)
    lfg.counts[1] = nil
    check("derive vacancies from roster alone", fits("DAMAGER"), true)
    lfg.members[1][1] = nil
    check("pending roles cannot confirm a DPS vacancy", fits("DAMAGER"), false)
    local unknown = ns.Results.Build(ns.Finder.Results(), { myRoles = { "DAMAGER" } }).groups[1]
    check("pending roles stay neutral without filter", unknown.noRoom, false)
    lfg.counts[1] = { TANK = 2, HEALER = 2, DAMAGER = 5 }
    check("role totals bridge missing player data", fits("DAMAGER"), true)
    raid(102, 2, 4, 13)
    check("Hyjal optional fifth healer", fits("HEALER"), true)
    check("Hyjal four healers sufficient", fits("DAMAGER"), true)
    check("Hyjal tank cap", fits("TANK"), false)
    raid(102, 2, 5, 12)
    check("Hyjal healer cap", fits("HEALER"), false)
    check("Hyjal with five healers accepts DPS", fits("DAMAGER"), true)
    raid(102, 2, 3, 14)
    check("Hyjal fourth healer required", fits("DAMAGER"), false)
    raid(102, 1, 4, 14)
    check("Hyjal last tank before optional healer", fits("HEALER"), false)
    check("Hyjal last tank before DPS", fits("DAMAGER"), false)
    raid(102, 2, 4, 14)
    check("no room in full raid", fits("DAMAGER", "HEALER", "TANK"), false)
    raid(101, 1, 2, 6)
    lfg.results[1].activityIDs = { 102, 101 }
    local selected = ns.Results.Build(ns.Finder.Results(), { myRoles = { "DAMAGER" },
        filters = { myRole = true, activities = { [101] = true } } })
    check("only checked raid decides for a shared listing", #selected.groups, 0)
    raid(103, 1, 4, 14)
    check("other raids keep their own rules", fits("DAMAGER"), true)

    raid(101, 2, 2, 5)
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    check("DPS listing visible", #W.Built().groups, 1)
    raid(101, 2, 1, 6)
    M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", 1)
    check("role change removes listing immediately", #W.Built().groups, 0)
    ns.Settings.Set("filterMyRole", false)
    check("unfiltered listing marked unavailable", W.Built().groups[1].noRoom, true)
    ns.Settings.Set("filterMyRole", true)
    raid(101, 2, 2, 5)
    M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", 1)
    check("vacancy reappears", #W.Built().groups, 1)
end

return function(t)
    local ns, M, check, section = t.ns, t.M, t.check, t.section
    local S, Settings = ns.Settings.Get, ns.Settings
    local lfg = M.lfg

    section("Memory")
    local Mem = ns.Memory
    check("Memory exists", Mem ~= nil, true)
    local clock = 1000000
    Mem.now = function() return clock end
    check("key", Mem.Key({ leaderName = "Anna", activityIDs = { 5, 2, 9 } }), "Anna|2,5,9")
    check("key without leader", Mem.Key({ activityIDs = { 1 } }), nil)
    check("key without activities", Mem.Key({ leaderName = "Anna" }), "Anna|")
    check("key does not reorder the input", (function()
        local r = { leaderName = "B", activityIDs = { 3, 1 } }
        Mem.Key(r)
        return r.activityIDs[1]
    end)(), 3)
    check("nil key is never seen", Mem.IsSeen(nil), false)
    Mem.MarkSeen("Anna|2")
    check("seen", Mem.IsSeen("Anna|2"), true)
    check("not seen", Mem.IsSeen("Bob|2"), false)
    Mem.MarkSeen(nil)
    Mem.Hide("Bob|3")
    check("hidden", Mem.IsHidden("Bob|3"), true)
    check("hidden is not seen", Mem.IsSeen("Bob|3"), false)
    clock = clock + 29 * 60
    check("seen holds before the limit", Mem.IsSeen("Anna|2"), true)
    check("hidden holds before the limit", Mem.IsHidden("Bob|3"), true)
    clock = clock + 2 * 60
    check("seen expires", Mem.IsSeen("Anna|2"), false)
    check("hidden expires", Mem.IsHidden("Bob|3"), false)
    check("expired entries are pruned", next(ns.AccountDB().memory.seen), nil)
    Settings.Set("memoryMinutes", 60)
    Mem.MarkSeen("C|1")
    clock = clock + 45 * 60
    check("limit follows the setting", Mem.IsSeen("C|1"), true)
    Settings.Set("memoryMinutes", nil)
    check("shorter setting expires it", Mem.IsSeen("C|1"), false)
    Mem.Ignore("Zed")
    Mem.Ignore("Abe")
    check("ignored", Mem.IsIgnored("Zed"), true)
    check("not ignored", Mem.IsIgnored("Y"), false)
    check("ignore of nil", Mem.IsIgnored(nil), false)
    clock = clock + 1000 * 3600
    check("ignore is permanent", Mem.IsIgnored("Zed"), true)
    check("ignore list sorted", table.concat(Mem.IgnoreList(), ","), "Abe,Zed")
    Mem.Unignore("Zed")
    check("unignored", Mem.IsIgnored("Zed"), false)
    check("stored account wide", ns.AccountDB().memory.ignore.Abe, true)
    check("export carries no memory", ns.Share.Export():find("memory", 1, true), nil)
    check("import leaves memory alone", (function()
        ns.Share.Import(ns.Share.Export())
        return Mem.IsIgnored("Abe")
    end)(), true)
    check("decoded profile drops memory", ns.Share.Decode("FGF1:ts6:memoryt}}").memory, nil)
    Mem.Unignore("Abe")
    do
        local m = ns.AccountDB().memory
        m.seen = {}; m.hidden = {}
        Mem.MarkSeen("Old|1"); Mem.Hide("Old|2")
        clock = clock + 31 * 60
        Mem.MarkSeen("New|1")
        check("marking prunes expired seen", m.seen["Old|1"], nil)
        check("marking prunes expired hidden", m.hidden["Old|2"], nil)
        check("marking keeps the new entry", m.seen["New|1"] ~= nil, true)
        m.seen["Old|3"] = clock - 3600; m.hidden["Old|4"] = clock - 3600
        M.Fire("PLAYER_LOGIN")
        check("login prunes seen", m.seen["Old|3"], nil)
        check("login prunes hidden", m.hidden["Old|4"], nil)
        check("login keeps fresh entries", m.seen["New|1"] ~= nil, true)
        clock = clock - 3600
        check("future timestamp is expired (seen)", Mem.IsSeen("New|1"), false)
        m.hidden["Fut|1"] = clock + 600
        Mem.Prune()
        check("future timestamp is pruned", m.hidden["Fut|1"], nil)
    end

    section("Results")
    local R = ns.Results
    check("Results exists", R ~= nil, true)
    local function member(name, role) return { name = name, level = 60, classFile = "MAGE", role = role, area = "Elwynn", isLeader = true,
        lfgRoles = { tank = role == "TANK", healer = role == "HEALER", dps = role == "DAMAGER" } } end
    local function group(id, leader, acts, o)
        o = o or {}
        local g = { id = id, activityIDs = acts, leaderName = leader, comment = o.comment, numMembers = o.n or 3, age = o.age or 10,
            friends = o.friends or 0, guild = o.guild or 0, isDelisted = o.delisted, members = { member(leader or "x", "TANK"), member("m2", "DAMAGER"), member("m3", "DAMAGER") },
            counts = { TANK = 1, HEALER = 0, DAMAGER = 2, TANK_REMAINING = o.tankFree or 0, HEALER_REMAINING = o.healFree or 1, DAMAGER_REMAINING = o.dpsFree or 0 } }
        return g
    end
    local function solo(id, name, acts, o)
        o = o or {}
        return { id = id, activityIDs = acts, leaderName = name, comment = o.comment, numMembers = 1, age = o.age or 5,
            friends = o.friends or 0, guild = o.guild or 0, members = { member(name, "HEALER") }, counts = {} }
    end
    local fits = { [1] = "FITS", [2] = "HIGH", [3] = "LOW" }
    local ctx = function(c)
        c = c or {}
        return { myRoles = c.myRoles or { "HEALER" }, myLevel = 60, filters = c.filters or {}, activityFit = function(id) return fits[id] end }
    end
    local ids = function(rows) local t = {} for _, r in ipairs(rows) do t[#t + 1] = r.id end return table.concat(t, ",") end

    local out = R.Build({ group(1, "A", { 1 }), solo(2, "B", { 1 }), group(3, "C", { 1 }) }, ctx())
    check("split groups", ids(out.groups), "1,3")
    check("split players", ids(out.players), "2")
    check("row kind group", out.groups[1].kind, "GROUP")
    check("row kind player", out.players[1].kind, "PLAYER")
    check("row leader", out.groups[1].leader, "A")
    check("row freeForMe", out.groups[1].freeForMe, true)
    check("player area", out.players[1].area, "Elwynn")
    check("player roles", out.players[1].roles.healer, true)
    check("row delisted flag", R.Build({ group(1, "A", { 1 }, { delisted = true }) }, ctx()).groups[1].delisted, true)
    check("one-member result with other members is a group", ids(R.Build({ { id = 9, activityIDs = { 1 }, leaderName = "Q", numMembers = 1,
        members = { member("Q", "TANK"), member("W", "TANK") }, counts = {} } }, ctx()).groups), "9")

    -- filters
    local mixed = { group(1, "A", { 1 }, { healFree = 0, dpsFree = 1 }), group(2, "B", { 1 }), solo(3, "S", { 1 }) }
    check("no role filter keeps all", ids(R.Build(mixed, ctx()).groups), "2,1")
    local byRole = R.Build(mixed, ctx({ filters = { myRole = true } }))
    check("role filter drops full-for-me groups", ids(byRole.groups), "2")
    check("role filter never touches players", ids(byRole.players), "3")
    check("role filter follows the role", ids(R.Build(mixed, ctx({ myRoles = { "DAMAGER" }, filters = { myRole = true } })).groups), "1")
    local lv = { group(1, "A", { 1 }), group(2, "B", { 2 }), group(3, "C", { 3 }), group(4, "D", { 2, 1 }), solo(5, "E", { 3 }) }
    local lvl = R.Build(lv, ctx({ filters = { levelFits = true } }))
    check("level filter groups", ids(lvl.groups), "1,4")
    check("level filter players", ids(lvl.players), "")
    check("best fit of several activities", R.Build(lv, ctx()).groups[1].fit, "FITS")
    check("fit of a mismatch", (function() for _, r in ipairs(R.Build(lv, ctx()).groups) do if r.id == 2 then return r.fit end end end)(), "HIGH")
    Mem.MarkSeen("A|1")
    local seen = R.Build({ group(1, "A", { 1 }), group(2, "B", { 1 }) }, ctx({ filters = { hideSeen = true } }))
    check("hide seen", ids(seen.groups), "2")
    -- class filter: group members and the player row's class against the set
    do
        local warriorGroup = group(10, "W", { 1 })
        warriorGroup.members[2].classFile = "WARRIOR"
        local warriorSolo = solo(11, "Z", { 1 })
        warriorSolo.members[1].classFile = "WARRIOR"
        local noClass = solo(12, "N", { 1 })
        noClass.members[1].classFile = nil
        local rows = { warriorGroup, group(13, "P", { 1 }), warriorSolo, solo(14, "Q", { 1 }), noClass }
        local cls = R.Build(rows, ctx({ filters = { classes = { WARRIOR = true } } }))
        check("class filter: group with my class dropped", ids(cls.groups), "13")
        check("class filter: player of a taken class dropped, unknown class kept", ids(cls.players), "12,14")
        check("no class filter keeps all", #R.Build(rows, ctx()).groups + #R.Build(rows, ctx()).players, 5)
    end
    check("seen flag without the filter", R.Build({ group(1, "A", { 1 }) }, ctx()).groups[1].seen, true)
    local txt = { group(1, "Alice", { 1 }, { comment = "Need healer for RFC" }), group(2, "Bob", { 2 }), group(3, "Carl", { 3 }) }
    check("text in comment", ids(R.Build(txt, ctx({ filters = { text = "healer" } })).groups), "1")
    check("text in leader", ids(R.Build(txt, ctx({ filters = { text = "BOB" } })).groups), "2")
    Mem.Hide("Bob|2")
    check("hidden key dropped", ids(R.Build(txt, ctx()).groups), "1,3")
    Mem.Ignore("Carl")
    check("ignored leader dropped", ids(R.Build(txt, ctx()).groups), "1")
    check("ignored player dropped", ids(R.Build({ solo(1, "Carl", { 1 }) }, ctx()).players), "")
    Mem.Unignore("Carl")
    clock = clock + 100 * 3600
    lfg.activities[1] = { categoryID = 2, fullName = "Ragefire Chasm" }
    lfg.activities[2] = { categoryID = 2, fullName = "Deadmines" }
    M.Fire("LFG_LIST_AVAILABILITY_UPDATE")
    check("text in activity name", ids(R.Build({ group(1, "A", { 1 }), group(2, "B", { 2 }) },
        { myRoles = { "HEALER" }, myLevel = 60, filters = { text = "deadm" }, activityFit = function() return "FITS" end }).groups), "2")

    -- sort
    local sorted = R.Build({
        group(1, "A", { 1 }, { healFree = 0, age = 5 }),
        group(2, "B", { 2 }, { age = 5 }),
        group(3, "C", { 1 }, { age = 9 }),
        group(4, "D", { 1 }, { age = 2 }),
        group(5, "E", { 1 }, { age = 5, friends = 1 }),
        group(6, "F", { 3 }, { age = 1 }),
        group(7, "G", { 1 }, { age = 5, guild = 2, healFree = 0 }),
        group(8, "H", { 1 }, { age = 5 }),
    }, ctx())
    check("sort order", ids(sorted.groups), "5,7,4,8,3,2,6,1")
    local noFriends = R.Build({ group(1, "A", { 1 }, { age = 3 }), group(2, "B", { 1 }, { age = 1, friends = 1 }) }, ctx())
    check("friends first by default", ids(noFriends.groups), "2,1")
    Settings.Set("sortFriendsFirst", false)
    check("friends first can be off (order differs)", ids(R.Build({ group(1, "A", { 1 }, { age = 1 }), group(2, "B", { 1 }, { age = 3, friends = 1 }) }, ctx()).groups), "1,2")
    check("friends off sorts by age", ids(R.Build({ group(1, "A", { 1 }, { age = 1 }), group(2, "B", { 1 }, { age = 3, friends = 1 }) }, ctx()).groups), "1,2")
    Settings.Set("sortFriendsFirst", nil)
    check("friends first back on", ids(R.Build({ group(1, "A", { 1 }, { age = 1 }), group(2, "B", { 1 }, { age = 3, friends = 1 }) }, ctx()).groups), "2,1")
    check("ties by id", ids(R.Build({ group(8, "A", { 1 }), group(3, "B", { 1 }), group(5, "C", { 1 }) }, ctx()).groups), "3,5,8")

    -- secret-nil fields
    local holes = { id = 1, members = {}, counts = {} }
    local ok, res = pcall(R.Build, { holes, { id = 2, numMembers = 3 }, { id = 3, activityIDs = {}, members = { { } }, numMembers = 1 } }, ctx({ filters = { text = "x", levelFits = true, myRole = true, hideSeen = true } }))
    check("nil fields do not break filters", ok, true)
    ok, res = pcall(R.Build, { holes, { id = 2 }, { id = 3, leaderName = "Z", members = { {} }, numMembers = 1 }, { id = 4, age = 3 } }, ctx())
    check("nil fields do not break sort and rows", ok, true)
    check("rows with holes are kept", #res.groups + #res.players, 4)
    check("nil input", pcall(R.Build, nil, ctx()), true)

    -- nil fit and default role
    local unknown = R.Build({ group(1, "A", { 99 }, { age = 1 }), group(2, "B", { 3 }, { age = 9 }), group(3, "C", { 1 }, { age = 5 }) }, ctx())
    check("unknown fit sorts last", ids(unknown.groups), "3,2,1")
    check("unknown fit has no fit", unknown.groups[3].fit, nil)
    check("levelFits keeps unknown activities", ids(R.Build({ group(1, "A", { 99 }), group(2, "B", { 3 }) }, ctx({ filters = { levelFits = true } })).groups), "1")
    check("room for any of my roles", ids(R.Build({ group(1, "A", { 1 }, { healFree = 1, dpsFree = 0 }), group(2, "B", { 1 }, { healFree = 0, dpsFree = 1 }),
        group(3, "C", { 1 }, { healFree = 0, dpsFree = 0 }) }, ctx({ myRoles = { "HEALER", "DAMAGER" }, filters = { myRole = true } })).groups), "1,2")

    -- My roles: only what the class can play, the selection per character.
    local Ro = ns.Roles
    local function roleSet(t) return (t.tank and "T" or "-") .. (t.healer and "H" or "-") .. (t.dps and "D" or "-") end
    ForeverGroupFinderChar.roles = nil
    UnitClass = function() return "Krieger", "WARRIOR" end
    check("warrior: tank and dps", roleSet(Ro.Allowed()), "T-D")
    UnitGroupRolesAssigned = nil
    check("warrior default: first allowed (tank)", roleSet(Ro.Selected()), "T--")
    check("text for tank", Ro.Text(), "Tank")
    check("Results uses my roles", ids(R.Build({ group(1, "A", { 1 }, { tankFree = 1, healFree = 0, dpsFree = 0 }), group(2, "B", { 1 }, { healFree = 1, dpsFree = 0 }) },
        { myLevel = 60, filters = { myRole = true }, activityFit = function() return "FITS" end }).groups), "1")
    UnitGroupRolesAssigned = function() return "DAMAGER" end
    check("default from the assigned group role", roleSet(Ro.Selected()), "--D")
    M.lfg.savedRoles = { tank = true, healer = true, dps = false }
    check("default from Blizzard's saved roles, healer dropped", roleSet(Ro.Selected()), "T--")
    M.lfg.savedRoles = nil
    UnitGroupRolesAssigned = nil
    check("healer is not allowed for a warrior", Ro.Toggle("healer"), false)
    check("toggle dps on", Ro.Toggle("dps"), true)
    check("tank and dps", roleSet(Ro.Selected()), "T-D")
    check("stored per character", roleSet(ForeverGroupFinderChar.roles), "T-D")
    check("text for two roles", Ro.Text(), "Tank/DPS")
    check("toggle tank off", Ro.Toggle("tank"), true)
    check("the last role stays", Ro.Toggle("dps"), false)
    check("dps only", roleSet(Ro.Selected()), "--D")
    UnitClass = function() return "Priester", "PRIEST" end
    check("a stored role the class cannot play falls back", roleSet(Ro.Selected()), "--D")
    check("priest: heal and dps", roleSet(Ro.Allowed()), "-HD")
    UnitGetAvailableRoles = function() return true, false, false end
    check("the client's answer wins", roleSet(Ro.Allowed()), "T--")
    UnitGetAvailableRoles = function() return false, false, false end
    check("an empty answer falls back to the class", roleSet(Ro.Allowed()), "-HD")
    UnitGetAvailableRoles = nil
    UnitClass = nil
    check("unknown class: all roles", roleSet(Ro.Allowed()), "THD")
    ForeverGroupFinderChar.roles = nil

    -- Player sorting: role then level, level, newest.
    do
    local R = ns.Results
    local function p(id, roles, level, age, friend)
        return { id = id, kind = "PLAYER", roles = roles, members = { { level = level } }, age = age, friend = friend }
    end
    local function order(list, mode, friendsFirst)
        local copy = {}
        for i, v in ipairs(list) do copy[i] = v end
        table.sort(copy, R.PlayerSorter(mode, friendsFirst))
        local ids = {}
        for _, v in ipairs(copy) do ids[#ids + 1] = v.id end
        return table.concat(ids, ",")
    end
    local T, H, D = { tank = true }, { healer = true }, { dps = true }
    local list = {
        p(1, D, 30, 10), p(2, H, 20, 5), p(3, { tank = true, dps = true }, 18, 50), p(4, T, 25, 60),
        p(5, D, 30, 2), p(6, {}, 40, 1), p(7, H, 20, 5), p(8, { healer = true, dps = true }, 22, 70),
    }
    check("ROLE: tank, healer, dps, none; level high first; then age, id", order(list, "ROLE"), "4,3,8,2,7,5,1,6")
    check("ROLE: tank+dps counts as tank", order({ p(1, T, 10, 1), p(2, { tank = true, dps = true }, 12, 1) }, "ROLE"), "2,1")
    check("LEVEL: level high first, then age, then id", order(list, "LEVEL"), "6,5,1,4,8,2,7,3")
    check("NEWEST: age, then id", order(list, "NEWEST"), "6,5,2,7,1,3,4,8")
    check("friends stay first", order({ p(1, T, 60, 1), p(2, D, 10, 9, 1) }, "ROLE", true), "2,1")
    check("without friends first: role", order({ p(1, T, 60, 1), p(2, D, 10, 9, 1) }, "ROLE", false), "1,2")
    check("missing level sorts last in LEVEL", order({ { id = 1, members = {} }, p(2, D, 10, 1) }, "LEVEL"), "2,1")
    check("import: known player sort kept", ns.Share.Import("FGF1:ts10:playerSorts5:LEVEL}") and S("playerSort"), "LEVEL")
    Settings.Set("playerSort", nil)
    check("import: unknown player sort dropped", ns.Share.Import("FGF1:ts10:playerSorts4:NAME}") and ns.DB().playerSort, nil)
    end
    raidFilter(t)
end
