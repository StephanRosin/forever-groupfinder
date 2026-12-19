return function(t)
    local ns, M, check, section = t.ns, t.M, t.check, t.section
    local S, Settings = ns.Settings.Get, ns.Settings
    local W, lfg = ns.Window, M.lfg
    local searches = function() return #lfg.searches end

    section("Blizzard redirection")
    local B = ns.Blizzard
    lfg.reset()
    lfg.cats, lfg.catNames = { 2, 114 }, { [2] = "Dungeons", [114] = "Raids" }
    lfg.activities = {
        [21] = { categoryID = 2, fullName = "Ragefire Chasm", shortName = "RFC", minLevelSuggestion = 13, maxLevelSuggestion = 18, maxNumPlayers = 5 },
        [31] = { categoryID = 114, fullName = "Molten Core", shortName = "MC", minLevelSuggestion = 60, maxLevelSuggestion = 60, maxNumPlayers = 40 },
    }
    M.Fire("LFG_LIST_AVAILABILITY_UPDATE")
    LFGVanilla_ShowFrame, LFGVanilla_ToggleFrame = nil, nil
    W.Hide()
    -- A search may run again: the last one answered, the interval passed.
    local function nextSearch()
        M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
        M.state.time = M.state.time + 100
    end
    nextSearch()
    check("hooked names are strings", (function()
        for _, name in ipairs(B.HOOKED) do if type(name) ~= "string" or name:find("[:%.]") then return false end end
        return true
    end)(), true)
    check("the toggle and show globals are hooked", table.concat(B.HOOKED, ","), "LFGVanilla_ToggleFrame,LFGVanilla_ShowFrame")
    check("nothing hooked before Blizzard's finder loads", B.IsHooked("LFGVanilla_ToggleFrame"), false)
    local hooksBefore = #M.hooks
    local parent = M.LoadBlizzardFinder()
    M.Fire("ADDON_LOADED", "Blizzard_GroupFinder_VanillaStyle")
    check("toggle hooked when it loads", B.IsHooked("LFGVanilla_ToggleFrame"), true)
    check("show hooked when it loads", B.IsHooked("LFGVanilla_ShowFrame"), true)
    B.Hook()
    M.Fire("ADDON_LOADED", "Blizzard_GroupFinder_VanillaStyle")
    check("each hooked once", #M.hooks - hooksBefore, 2)
    check("some hook exists", #M.hooks > 0, true)
    for i, h in ipairs(M.hooks) do check("hook " .. i .. " (" .. tostring(h.name) .. ") is on a global", h.target, "global") end

    -- The key binding: LFGVanilla_ToggleFrame(1).
    local n = searches()
    M.SecurePress(LFGVanilla_ToggleFrame, 1)
    check("binding opens ours", W.IsShown(), true)
    check("its search counts as the key press", searches(), n + 1)
    check("Blizzard's window closed again", parent:IsShown(), false)
    check("through Blizzard's own toggle, no tab", M.blizzard.toggles[2], "none")
    check("closed once", M.blizzard.hides, 1)
    nextSearch()
    M.SecurePress(LFGVanilla_ToggleFrame, 1)
    check("binding again closes ours", W.IsShown(), false)
    check("Blizzard's stays closed", parent:IsShown(), false)
    check("no search on closing", searches(), n + 1)
    -- The micro button and the eye: LFGVanilla_ToggleFrame().
    M.SecurePress(LFGVanilla_ToggleFrame)
    check("micro button opens ours", W.IsShown(), true)
    check("micro button: Blizzard's closed", parent:IsShown(), false)
    nextSearch()
    M.SecurePress(LFGVanilla_ToggleFrame)
    check("micro button closes ours", W.IsShown(), false)
    -- The queue status button / the eye's menu: LFGVanilla_ShowFrame(1).
    M.SecurePress(LFGVanilla_ShowFrame, 1)
    check("show opens ours", W.IsShown(), true)
    check("show: Blizzard's closed", parent:IsShown(), false)
    nextSearch()
    M.SecurePress(LFGVanilla_ShowFrame, 2)
    check("show keeps ours open", W.IsShown(), true)
    W.Hide()
    check("nothing refused out of combat", M.blizzard.refused, 0)
    -- The Who list (tab 3) is Blizzard's.
    M.SecurePress(LFGVanilla_ToggleFrame, 3)
    check("who tab: Blizzard's opens", parent:IsShown(), true)
    check("who tab: ours stays closed", W.IsShown(), false)
    M.SecurePress(LFGVanilla_ToggleFrame, 3)
    check("who tab: Blizzard's closes", parent:IsShown(), false)
    -- Switched off: Blizzard's finder as usual.
    Settings.Set("replaceBlizzard", false)
    nextSearch()
    n = searches()
    M.SecurePress(LFGVanilla_ToggleFrame, 1)
    check("off: Blizzard's opens", parent:IsShown(), true)
    check("off: ours stays closed", W.IsShown(), false)
    check("off: no search", searches(), n)
    M.SecurePress(LFGVanilla_ToggleFrame, 1)
    check("off: Blizzard's closes", parent:IsShown(), false)
    Settings.Set("replaceBlizzard", nil)
    -- Our comment editor opens Blizzard's listing tab on purpose.
    lfg.authenticated[2] = true
    local hidesBefore = M.blizzard.hides
    lfg.click(ns.Listing.OpenCommentEditor, 2)
    check("comment editor: Blizzard's tab stays open", parent:IsShown(), true)
    check("comment editor: not closed by us", M.blizzard.hides, hidesBefore)
    check("comment editor: ours not opened by it", W.IsShown(), false)
    M.SecurePress(LFGVanilla_ToggleFrame, 1)
    check("binding then closes Blizzard's", parent:IsShown(), false)
    check("and does not open ours", W.IsShown(), false)
    lfg.authenticated[2] = nil
    -- In combat the panel manager refuses us: both stay, Blizzard's closes after.
    nextSearch()
    M.state.combat = true
    M.SecurePress(LFGVanilla_ToggleFrame, 1)
    check("combat: ours opens", W.IsShown(), true)
    check("combat: Blizzard's left open", parent:IsShown(), true)
    check("combat: Blizzard's invisible", parent:GetAlpha(), 0)
    check("combat: Blizzard's too small to click", parent:GetScale() < 0.01, true)
    check("combat: we did not try", M.blizzard.refused, 0)
    check("combat: closing waits", ns.PendingAfterCombat(), 1)
    M.state.combat = false
    M.Fire("PLAYER_REGEN_ENABLED")
    check("after combat: Blizzard's closed", parent:IsShown(), false)
    check("after combat: Blizzard's alpha restored", parent:GetAlpha(), 1)
    check("after combat: Blizzard's scale restored", parent:GetScale(), 1)
    check("after combat: ours stays", W.IsShown(), true)
    M.state.combat = true
    M.SecurePress(LFGVanilla_ToggleFrame, 1)
    nextSearch()
    M.SecurePress(LFGVanilla_ToggleFrame, 1)
    check("combat: second press closes both", W.IsShown() or parent:IsShown(), false)
    M.state.combat = false
    M.Fire("PLAYER_REGEN_ENABLED")
    check("combat: nothing waits", ns.PendingAfterCombat(), 0)
    check("second press in combat: Blizzard's restored", parent:GetAlpha() == 1 and parent:GetScale() == 1, true)
    -- The Who list in combat is Blizzard's: the concealed window comes back and stays.
    M.state.combat = true
    nextSearch()
    M.SecurePress(LFGVanilla_ToggleFrame, 1)
    check("who list: concealed first", parent:GetAlpha(), 0)
    M.SecurePress(LFGVanilla_ShowFrame, 3)
    check("who list: visible again", parent:GetAlpha() == 1 and parent:GetScale() == 1, true)
    check("who list: no close waits", ns.PendingAfterCombat(), 0)
    M.state.combat = false
    M.Fire("PLAYER_REGEN_ENABLED")
    check("who list: stays open after combat", parent:IsShown(), true)
    M.SecurePress(LFGVanilla_ToggleFrame)
    W.Hide()
    -- LFG_LIST_SHOW_SEARCH (a "find a group" link, inside its click): Blizzard's
    -- browse frame answers it too and searches; one request, one search, with
    -- the event's activities, whichever handler runs first.
    local browse = M.blizzard.browse
    local function lastSearch()
        local q = lfg.searches[#lfg.searches]
        return q[1] .. ":" .. table.concat(q[7] or {}, ",")
    end
    for _, order in ipairs({ "ours first", "Blizzard's first" }) do
        W.Hide()
        Settings.SetMany({ category = nil, levelRangeOnly = nil })
        W.ResetChecked()
        M.fireFirst = order == "Blizzard's first" and browse or nil
        nextSearch()
        n = searches()
        lfg.click(M.Fire, "LFG_LIST_SHOW_SEARCH", { 31, 21 }, true)
        check(order .. ": show search opens ours", W.IsShown(), true)
        check(order .. ": exactly one search", searches(), n + 1)
        check(order .. ": it searched the event's activities", lastSearch(), "114:31")
        check(order .. ": our category", S("category"), 114)
        check(order .. ": our activities", table.concat(W.CheckedList(), ","), "31")
        check(order .. ": all levels", S("levelRangeOnly"), false)
        check(order .. ": the window waits for that search", W.Status(), "searching")
        check(order .. ": Blizzard's window closed", parent:IsShown(), false)
        M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
        check(order .. ": its results are ours", W.Status(), "idle")
        -- Again while our window is open.
        M.state.time = M.state.time + 100
        n = searches()
        lfg.click(M.Fire, "LFG_LIST_SHOW_SEARCH", { 21 }, false)
        check(order .. ": open: exactly one search", searches(), n + 1)
        check(order .. ": open: its activities", lastSearch(), "2:21")
        check(order .. ": open: our category", S("category") .. ":" .. table.concat(W.CheckedList(), ","), "2:21")
        check(order .. ": open: searching", W.Status(), "searching")
        M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    end
    M.fireFirst = nil
    -- Without Blizzard's finder nobody searches: an event never searches.
    local answers = B.Answers
    B.Answers = function() return false end
    local browseEvents = browse._events
    browse._events = {}
    W.Hide()
    n = searches()
    M.Fire("LFG_LIST_SHOW_SEARCH", { 31 }, false)   -- outside a click: must not even try
    B.Answers, browse._events = answers, browseEvents
    check("no Blizzard finder: ours opens", W.IsShown(), true)
    check("no Blizzard finder: no search", searches(), n)
    check("no Blizzard finder: no search tried", #lfg.blocked, 0)
    check("no Blizzard finder: not waiting for one", W.Status() ~= "searching", true)
    Settings.SetMany({ category = nil, levelRangeOnly = nil })
    W.ResetChecked()
    -- A close queued in combat does not close the comment editor opened later.
    W.Hide()
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    M.state.combat = true
    M.SecurePress(LFGVanilla_ToggleFrame, 1)
    check("combat: a close waits", ns.PendingAfterCombat(), 1)
    lfg.authenticated[2] = true
    M.SecurePress(LFGVanilla_ToggleFrame, 1)      -- both closed by the key
    lfg.click(ns.Listing.OpenCommentEditor, 2)
    check("comment editor drops the waiting close", ns.PendingAfterCombat(), 0)
    M.state.combat = false
    M.Fire("PLAYER_REGEN_ENABLED")
    check("comment editor stays open after combat", parent:IsShown(), true)
    lfg.authenticated[2] = nil
    M.SecurePress(LFGVanilla_ToggleFrame, 1)
    check("closed by the key", parent:IsShown(), false)
    W.Hide()
    nextSearch()
    n = searches()
    lfg.click(SlashCmdList["FOREVERGROUPFINDER"], "search")
    check("/fgf search from chat searches (a key press)", searches(), n + 1)
    nextSearch()
    lfg.click(SlashCmdList["FOREVERGROUPFINDER"], "search")
    check("/fgf search while open searches again", searches(), n + 2)
    W.Hide()
    Settings.Set("replaceBlizzard", false)
    lfg.click(M.Fire, "LFG_LIST_SHOW_SEARCH", { 21 }, false)
    check("show search off: ours stays closed", W.IsShown(), false)
    Settings.SetMany({ replaceBlizzard = nil, category = nil, levelRangeOnly = nil })
    W.ResetChecked()
    check("no search was blocked", #lfg.blocked, 0)
    LFGVanilla_ShowFrame, LFGVanilla_ToggleFrame = nil, nil
    lfg.reset()
end
