return function(t)
    local ns, M, check, section = t.ns, t.M, t.check, t.section
    local Settings = ns.Settings

    section("Listing")
    local Li = ns.Listing
    local lfg = M.lfg
    check("Listing exists", Li ~= nil, true)
    lfg.reset()
    lfg.cats = { 2 }
    lfg.activities = {
        [11] = { categoryID = 2, fullName = "Ragefire Chasm", shortName = "RFC", minLevelSuggestion = 13, maxLevelSuggestion = 18, maxNumPlayers = 5 },
        [12] = { categoryID = 2, fullName = "Molten Core", shortName = "MC", minLevelSuggestion = 60, maxLevelSuggestion = 60, maxNumPlayers = 40 },
        [13] = { categoryID = 2, fullName = "Zul'Gurub", shortName = "ZG", minLevelSuggestion = 60, maxLevelSuggestion = 60, maxNumPlayers = 20 },
        [14] = { categoryID = 2, fullName = "Ruins", shortName = "AQ20", minLevelSuggestion = 60, maxLevelSuggestion = 60, maxNumPlayers = 10 },
        [15] = { categoryID = 2, fullName = "Odd", shortName = "Odd", minLevelSuggestion = 1, maxLevelSuggestion = 60, maxNumPlayers = 15 },
    }
    check("state without a listing", Li.State().active, false)
    check("no remaining without a listing", Li.State().remaining, nil)
    check("post without activities does nothing", Li.Post({}, nil), false)
    check("post blocked without a click", Li.Post({ 11 }, { tank = true }), false)
    check("blocked post recorded", lfg.blocked[1], "CreateListing")
    lfg.blocked = {}
    check("post creates", M.lfg.click(Li.Post, { 11 }, { tank = true, healer = false, dps = false }), true)
    check("create call", lfg.creates[1].activityIDs[1], 11)
    check("roles set after the listing", lfg.roles ~= nil and lfg.roles.tank, true)
    check("state active", Li.State().active, true)
    check("state roles", Li.State().roles.tank, true)
    lfg.active.comment = "LF tank"
    check("existing comment read", Li.Comment(), "LF tank")
    M.lfg.click(Li.Post, { 11, 14 }, nil)
    check("second post updates", #lfg.updates, 1)
    check("update keeps creates at one", #lfg.creates, 1)
    check("update carries no comment", lfg.updates[1].comment, nil)
    lfg.secret = true
    check("secret comment reads as empty", Li.Comment(), "")
    lfg.secret = false

    -- countdown and the single warning
    local warnings = 0
    Li.OnExpiryWarning(function() warnings = warnings + 1 end)
    lfg.active.duration = 600
    M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
    check("remaining from duration", Li.State().remaining, 600)
    M.state.time = M.state.time + 100
    check("remaining counts down locally", Li.State().remaining, 500)
    check("no warning above the limit", warnings, 0)
    M.state.time = M.state.time + 201
    Li.Tick()
    check("warns below expiryWarnMinutes", warnings, 1)
    Li.Tick(); Li.State()
    check("warns only once", warnings, 1)
    M.state.time = M.state.time + 10000
    check("remaining never negative", Li.State().remaining, 0)
    lfg.active.duration = 3600
    M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
    M.state.time = M.state.time + 3400
    Li.Tick()
    check("extended listing warns again", warnings, 2)
    Settings.Set("expiryWarnMinutes", 1)
    lfg.active.duration = 3600
    M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
    M.state.time = M.state.time + 3400
    Li.Tick()
    check("warn limit follows the setting", warnings, 2)
    Settings.Set("expiryWarnMinutes", 5)

    -- the ticker warns with the window closed, never searches, and stops with the listing
    do
        lfg.active = nil
        M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
        check("no ticker without an entry", Li.Ticking(), false)
        local before = #M.tickers
        lfg.active = { duration = 3600, activityIDs = { 1 } }
        Settings.Set("expiryWarnMinutes", 5)
        M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
        check("ticker starts with an active entry", #M.tickers, before + 1)
        local t = M.tickers[#M.tickers]
        check("ticker interval", t.interval, 5)
        M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
        check("one ticker for repeated updates", #M.tickers, before + 1)
        local w, searches = warnings, #lfg.searches
        M.state.time = M.state.time + 3400
        t.fn()
        check("ticker fires the warning once", warnings, w + 1)
        t.fn()
        check("ticker warns only once", warnings, w + 1)
        check("ticker never searches", #lfg.searches, searches)
        lfg.active = nil
        M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
        check("ticker stops without an entry", t.cancelled, true)
        check("Ticking false", Li.Ticking(), false)
        lfg.active = { duration = 600, activityIDs = { 1 } }
    end

    Li.Remove()
    check("remove calls Finder", lfg.removed, 1)
    check("state inactive after remove", Li.State().active, false)


    -- missing roles
    UnitIsGroupLeader = function() return false end
    check("not leading: no missing", Li.Missing(11), nil)
    UnitIsGroupLeader = function() return true end
    local assigned, members, raid = {}, 1, false
    GetNumGroupMembers = function() return members end
    IsInRaid = function() return raid end
    UnitGroupRolesAssigned = function(u) return assigned[u] or "NONE" end
    local function missing(id) local m = Li.Missing(id); return m.TANK .. "/" .. m.HEALER .. "/" .. m.DAMAGER end
    check("5-man, only me", missing(11), "1/1/3")
    check("unassigned player occupies a seat", Li.Missing(11).open, 4)
    check("one role unknown", Li.Missing(11).unknown, 1)
    members, assigned = 3, { player = "TANK", party1 = "HEALER", party2 = "DAMAGER" }
    check("5-man with tank, healer, dps", missing(11), "0/0/2")
    members, assigned = 1, {}
    check("10-man empty roles", missing(14), "2/3/5")
    check("20-man", missing(13), "2/5/13")
    check("40-man", missing(12), "4/10/26")
    raid, members = true, 4
    assigned = { raid1 = "TANK", raid2 = "TANK", raid3 = "HEALER", raid4 = "DAMAGER" }
    check("raid counts assigned roles", missing(12), "2/9/25")
    assigned = { raid1 = "TANK", raid2 = "TANK", raid3 = "TANK", raid4 = "TANK" }
    check("surplus never negative", missing(14), "0/3/5")
    raid, members = false, 2
    assigned = {}
    check("other size: dps is max minus members", missing(15), "0/0/13")
    check("unknown activity", Li.Missing(999), nil)
    UnitIsGroupLeader, GetNumGroupMembers, IsInRaid, UnitGroupRolesAssigned = nil, nil, nil, nil

    -- whisper expansion
    lfg.level = 42
    UnitClass = function() return "Priester", "PRIEST" end
    ns.Roles.Set({ healer = true })
    check("expansion", Li.Expand("Hi! {role}, {level} {class} for {activity}", 11), "Hi! Healer, 42 Priester for Ragefire Chasm")
    check("expansion twice", Li.Expand("{level}{level}", 11), "4242")
    check("unknown placeholder kept", Li.Expand("{foo} {role}", 11), "{foo} Healer")
    lfg.active = { activityIDs = { 12 } }
    check("activity from my listing", Li.Expand("{activity}"), "Molten Core")
    lfg.active = nil
    check("no activity expands empty", Li.Expand("[{activity}]"), "[]")
    check("default whisper template expands", Li.Expand(Settings.Get("whisperTemplates")[1], 11),
        "Hi! Still looking for Healer? I'm a level 42 Priester.")
    ns.Roles.Set({ healer = true, dps = true })
    check("{role} is my selected roles", Li.Expand("{role}", 11), "Healer/DPS")
    ForeverGroupFinderChar.roles = nil
    UnitClass = nil

    -- comment editor: only opens Blizzard's listing tab, never writes into it
    local shown, loaded = 0, {}
    LFGVanilla_ShowFrame = function(tab) shown = shown + 1; loaded.tab = tab end
    C_AddOns = { LoadAddOn = function(name) loaded.name = name; return true end }
    lfg.authenticated = {}
    check("CanComment false without authenticator", Li.CanComment(2), false)
    check("editor unavailable without authenticator", Li.OpenCommentEditor(2), "UNAVAILABLE")
    check("Blizzard finder not opened without authenticator", shown, 0)
    lfg.authenticated[2] = true
    check("CanComment true", Li.CanComment(2), true)
    check("CanComment defaults to the category setting", Li.CanComment(), true)
    check("editor opens the tab", Li.OpenCommentEditor(2), "OPENED")
    check("addon loaded", loaded.name, "Blizzard_GroupFinder_VanillaStyle")
    check("finder shown on tab 1", loaded.tab, 1)
    LFGVanilla_ShowFrame = nil
    check("no Blizzard finder", Li.OpenCommentEditor(2), "UNAVAILABLE")
    LFGVanilla_ShowFrame, C_AddOns = nil, nil
    lfg.reset()
end
