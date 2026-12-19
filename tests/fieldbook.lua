return function(t)
    local ns, M, check, click = t.ns, t.M, t.check, t.click
    local W, S, D, lfg = ns.Window, ns.Settings, ns.Detail, M.lfg
    local f = W.Frame()
    local saved = { lfg.cats, lfg.activities, lfg.results, lfg.members, lfg.counts }
    local ids = W.CheckedList()
    local before = #lfg.creates + #lfg.updates + lfg.removed
    lfg.cats = { 2, 114, 116, 118, 120 }
    lfg.activities, lfg.results, lfg.members, lfg.counts = {}, {}, {}, {}
    for i, id in ipairs(lfg.cats) do
        lfg.activities[100 + i] = { categoryID = id, fullName = "Goal " .. id, maxNumPlayers = id == 114 and 40 or 5 }
        t.result(i, "Leader" .. i, { t.member("Leader" .. i, "WARRIOR"), t.member("Ally", "PRIEST") },
            { activityIDs = { 100 + i } })
    end
    M.Fire("LFG_LIST_AVAILABILITY_UPDATE")
    W.SetCheckedList({ 101 })
    S.SetMany({ layout = "FIELDBOOK", category = 2, filterMyRole = false, levelRangeOnly = false })
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    check("book: all categories visible", #f.book.tabs, 5)
    check("book: independent size", f:GetWidth(), 1000)
    check("book: queue and room visible", f.queue:IsVisible() and f.filters.chips.room:IsVisible(), true)
    check("book: advanced filters start closed", f.filters:IsVisible(), false)
    local function searchClick(b, cat, target)
        local old = #lfg.searches
        M.state.time = M.state.time + 10
        click(b)
        check("book: one search for " .. cat, #lfg.searches, old + 1)
        local query = lfg.searches[#lfg.searches]
        check("book: category " .. cat, query[1], cat)
        check("book: target for " .. cat, query[7] and query[7][1], target)
        M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    end
    for i = 2, 5 do
        local cat = lfg.cats[i]
        searchClick(f.book.tabs[i], cat, nil)
        check("book: active tab " .. cat, f.book.tabs[i].active, true)
        click(f.activity)
        check("book: picker title", f.popup.header.title:GetText(), ns.Side.CategoryName(cat))
        check("book: only current category", #ns.Side.Visible(), 1)
        searchClick(ns.Side.Items()[1], cat, 100 + i)
        check("book: activity in button", f.activity.label:GetText(), "Goal " .. cat)
        click(f.popup.header.close)
        check("book: only matching groups", #W.Built().groups, 1)
        check("book: group for chosen target", W.Built().groups[1].id, i)
    end
    searchClick(f.book.tabs[1], 2, 101)
    check("book: saved dungeon choice", W.Checked()[101], true)
    local w = f.listWidth
    D.Open(W.Built().groups[1])
    check("book: expanded under selected group", f.inline:IsVisible() and f.inline._points.TOPLEFT[4], -f.list.plan[2].bottom)
    check("book: list keeps its width", f.listWidth, w)
    check("book: no column", f.detail:IsShown(), false)
    check("book: reachable members", f.inline.members[1]:IsVisible(), true)
    check("book: aligned member height", f.inline.members[1]:GetHeight(), math.max(20, S.Get("commentSize") + 6))
    check("book: uniform detail text", f.inline.texts[1].styleName, "comment")
    check("book: icon for whisper", f.inline.whisper.icon:IsShown() and not f.inline.whisper.label:IsShown(), true)
    check("book: space before players", f.list.plan[3].top >= f.list.plan[2].bottom + f.inline:GetHeight(), true)
    W.ToggleSection(101)
    check("book: folding clears inline target", D.OpenID(), nil)
    W.ToggleSection(101)
    D.Open(W.Built().groups[1])
    click(f.views.PLAYER)
    check("book: player view clears group", f.inline:IsShown(), false)
    click(f.views.ALL)
    click(f.fold)
    check("book: form below list", f.listing:IsVisible() and f.listing._points.TOPLEFT[4] < f.rule._points.TOPLEFT[4], true)
    click(f.fold)
    check("book: no change to listing", #lfg.creates + #lfg.updates + lfg.removed, before)
    lfg.cats, lfg.activities, lfg.results, lfg.members, lfg.counts = unpack(saved)
    W.SetCheckedList(ids)
    M.Fire("LFG_LIST_AVAILABILITY_UPDATE")
    S.ResetProfile()
    S.Set("layout", "SIDEBAR")
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    check("book: tabs disappear on switch", f.book:IsShown(), false)
    check("book: filters visible in sidebar", f.filters:IsVisible(), true)
end
