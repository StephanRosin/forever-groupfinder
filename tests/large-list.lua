-- Opening All in a party with 87 groups and 100 players used to create
-- every widget and then lay out the whole window for every result update.
local function exercise(t)
    local ns, M, result, member, check = t.ns, t.M, t.result, t.member, t.check
    local W, lfg = ns.Window, M.lfg
    local f, saved = W.Frame(), { lfg.results, lfg.members, lfg.counts }
    local oldRoles, targets = ForeverGroupFinderChar.roles, W.CheckedList()
    lfg.results, lfg.members, lfg.counts = {}, {}, {}
    M.state.group = true
    W.SetCheckedList({})
    ns.Roles.Set({ healer = true, dps = true })
    ns.Settings.SetMany({ width = 994, height = 672, bookWidth = 994, bookHeight = 672, layout = t.layout, filterMyRole = true })
    for i = 1, 187 do
        local name = "Player" .. i
        local members = { member(name, "PRIEST", 60, "Westfall", { healer = true, dps = true }) }
        if i <= 87 then members[2] = member("Other" .. i, "MAGE", 60) end
        result(i, name, members, { activityIDs = i <= 87 and { 22 } or { 22, 23, 24, 92, 93 } })
    end
    local layouts, arranges, layout, arrange = 0, 0, ns.Rows.Layout, W.Arrange
    ns.Rows.Layout = function(...) layouts = layouts + 1; return layout(...) end
    W.Arrange = function(...) arranges = arranges + 1; return arrange(...) end
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    check("full result set available", #W.Built().groups .. "/" .. #W.Built().players, "87/100")
    check("only viewport and buffer painted", layouts > 15 and layouts < 30, true)
    check("offscreen players have no frames", f.pool.used[#f.pool.used].kind, "GROUP")
    local scroll = f.list
    local function last() return f.pool.used[#f.pool.used] end
    local first = f.pool.used[5]
    layouts = 0
    scroll:GetScript("OnMouseWheel")(scroll, -1)
    check("one wheel step only binds newly visible rows", layouts > 0 and layouts < 6, true)
    check("scroll keeps overlapping frame", first.entry ~= nil and first:IsShown(), true)
    scroll:SetVerticalScroll(scroll.contentHeight - scroll.viewHeight)
    check("scroll reaches last player", last().entry.id, W.Built().players[100].id)
    local id = last().entry.id
    local player = last().entry.leader
    ns.Ratings.Set(player, 2, "Test")
    W.Rebuild()
    check("rating at the end of the list", last().score.label:IsShown(), true)
    last().score:GetScript("OnEnter")(last().score)
    scroll:SetVerticalScroll(scroll.contentHeight - 3 * scroll.viewHeight)
    for _, widget in ipairs(f.pool.used) do
        check("reused player frame has no stale rating or hover", widget.score.label:IsShown() or widget.score.bg:IsShown(), false)
    end
    ns.Ratings.Remove(player)
    W.Rebuild()
    local made = f.pool.made  -- now includes the extra buffer above the middle rows
    for i = 1, 3 do
        scroll:SetVerticalScroll(0)
        scroll:SetVerticalScroll(scroll.contentHeight - scroll.viewHeight)
    end
    check("jumping between sections reuses frames", f.pool.made, made)
    local function step() f:GetScript("OnUpdate")(f, 0.15) end
    layouts, arranges = 0, 0
    for i = 1, 187 do M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", i) end
    for i = 1, 5 do
        M.Fire("GROUP_ROSTER_UPDATE")
        M.Fire("PLAYER_ROLES_ASSIGNED")
        M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", id)
    end
    check("no synchronous layout storm", arranges + layouts, 0)
    lfg.results[id].comment = "Changed"
    step()
    check("one layout for the entire burst", arranges, 1)
    check("one pass over visible players", layouts, #f.pool.used)
    check("latest change reaches last player", last().entry.comment, "Changed")
    step()
    check("no further layout without new data", arranges, 1)
    W.Hide()
    lfg.results[id].isDelisted = true
    M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", id)
    check("hidden window stays idle", arranges, 1)
    W.Show(false)
    check("reopening drops stale players", #W.Built().players, 99)
    check("scroll clamps to the new end", last().entry.id, W.Built().players[99].id)
    W.SetView("PLAYER")
    check("view change starts at the top", scroll:GetVerticalScroll(), 0)
    check("first player bound after switch", f.pool.used[2].entry.id, W.Built().players[1].id)
    check("unbounded counters cannot allocate more than a raid",
        #ns.Rows.Slots({ members = {}, counts = { TANK_REMAINING = 1000, DAMAGER_REMAINING = 1000 } }), 40)
    ns.Rows.Layout, W.Arrange = layout, arrange
    M.state.group, ForeverGroupFinderChar.roles = nil, oldRoles
    lfg.results, lfg.members, lfg.counts = unpack(saved)
    W.SetCheckedList(targets)
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    W.SetView("ALL")
    ns.Settings.ResetProfile()
    ns.Settings.Set("layout", "SIDEBAR")
end

return function(t)
    t.window()
    t.open()
    for _, layout in ipairs({ "SIDEBAR", "FIELDBOOK" }) do
        t.layout = layout
        exercise(t)
    end
end
