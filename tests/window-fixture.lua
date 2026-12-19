return function(t)
    local ns, M = t.ns, t.M
    local Settings, lfg = ns.Settings, M.lfg
    -- Posting always needs a playstyle; the window tests post with one chosen.
    ForeverGroupFinderChar.playstyle = 2
    Settings.Set("layout", "SIDEBAR")   -- the tests below were written for the sidebar layout
    local W, Side = ns.Window, ns.Side
    lfg.reset()
    lfg.level = 20
    lfg.cats = { 2, 114 }
    lfg.catNames = { [2] = "Dungeons", [114] = "Raids" }
    lfg.activities = {
        [21] = { categoryID = 2, fullName = "Ragefire Chasm", shortName = "RFC", minLevelSuggestion = 13, maxLevelSuggestion = 18, maxNumPlayers = 5 },
        [22] = { categoryID = 2, fullName = "The Deadmines", shortName = "DM", minLevelSuggestion = 18, maxLevelSuggestion = 23, maxNumPlayers = 5 },
        [23] = { categoryID = 2, fullName = "Shadowfang Keep", shortName = "SFK", minLevelSuggestion = 22, maxLevelSuggestion = 30, maxNumPlayers = 5 },
        [24] = { categoryID = 2, fullName = "Wailing Caverns", shortName = "WC", minLevelSuggestion = 17, maxLevelSuggestion = 24, maxNumPlayers = 5 },
        [31] = { categoryID = 114, fullName = "Molten Core", shortName = "MC", minLevelSuggestion = 60, maxLevelSuggestion = 60, maxNumPlayers = 40 },
    }
    M.Fire("LFG_LIST_AVAILABILITY_UPDATE")   -- Activities forgets what it cached
    M.state.time = M.state.time + 100
    local function searches() return #lfg.searches end
    -- A menu entry is clicked like a button: with a hardware event.
    local function menuClick(item) return lfg.click(M.MenuClick, item) end
    -- Rows from results.
    local function result(id, leader, members, extra)
        local r = { searchResultID = id, activityIDs = { 22 }, leaderName = leader, comment = "c" .. id, numMembers = #members,
            partyGUID = "Party-" .. id, hasSelf = false,
            age = 60, numCharFriends = 0, numBNetFriends = 0, numGuildMates = 0, isDelisted = false }
        for key, v in pairs(extra or {}) do r[key] = v end
        lfg.results[id] = r
        lfg.members[id] = members
        lfg.counts[id] = { TANK = 0, HEALER = 0, DAMAGER = #members, TANK_REMAINING = 1, HEALER_REMAINING = 1, DAMAGER_REMAINING = 0 }
    end
    local function member(name, class, level, area, roles)
        return { name = name, level = level or 20, classFilename = class, assignedRole = "DAMAGER", areaName = area,
            lfgRoles = roles or { tank = false, healer = false, dps = true }, isLeader = true }
    end
    t.result, t.member = result, member
    t.menuClick, t.searches = menuClick, searches
    t.open = function()
        lfg.click(W.Toggle)
        return W.Frame()
    end
    t.populate = function()
        W.SetCheckedList({ 22 })
        Side.Refresh()
        result(1, "Grimnar", { member("Grimnar", "WARRIOR"), member("Ilvea", "MAGE") }, { numGuildMates = 1 })
        result(2, "Thal", { member("Thal", "PRIEST"), member("Ra", "ROGUE"), member("Ho", "HUNTER") }, { age = 10 })
        result(3, "Solo", { member("Solo", "MAGE", 21, "Stormwind City", { tank = true, healer = false, dps = true }) },
            { activityIDs = { 22, 24, 23 }, comment = "tank lf" })
        ForeverGroupFinderChar.roles = nil   -- my roles: the first allowed (tank)
        M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    end
    function t.visible()
        local out = {}
        for _, item in ipairs(Side.Items()) do
            if item:IsShown() and item.activity then out[#out + 1] = item.activity.id end
        end
        return table.concat(out, ",")
    end
    function t.sideItem(id)
        for _, item in ipairs(Side.Items()) do if item:IsShown() and item.activity and item.activity.id == id then return item end end
    end
end
