local function raidRosters(t)
    local ns, M, check = t.ns, t.M, t.check
    local W, D, lfg = ns.Window, ns.Detail, M.lfg
    local f = W.Frame()
    local list, detail = f.list, f.inline
    lfg.results, lfg.members, lfg.counts = {}, {}, {}
    W.SetCheckedList({})
    ns.Settings.Set("category", 114)
    local function raid(size, occupied)
        local id = 200 + size
        lfg.activities[id] = { categoryID = 114, fullName = "Raid " .. size, maxNumPlayers = size }
        local members = {}
        for i = 1, occupied do members[i] = t.member("Raider" .. i, "MAGE", 60) end
        members[1].assignedRole = "TANK"
        members[2].assignedRole = "HEALER"
        t.result(1, "Raider1", members, { activityIDs = { id } })
        lfg.counts[1] = { TANK_REMAINING = size - 1, HEALER_REMAINING = size - 1, DAMAGER_REMAINING = size - occupied + 2 }
    end
    for _, size in ipairs({ 10, 20, 40 }) do
        raid(size, size)
        M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
        local row = list.plan[2].widget
        check("raid slots " .. size, row.strip.count, size)
        check("raid comment still fits " .. size, row.comment:IsShown(), true)
        check("no extra places label " .. size, row.roleSummary:IsShown(), false)
        if not D.IsShown() then t.click(row) end
        local last = detail.members[size]
        check("last raider " .. size, last and last.player, "Raider" .. size)
        check("roster fits expansion " .. size, last and -last._points.TOPLEFT[4] + last:GetHeight() <= detail.body:GetHeight(), true)
        check("next section below roster " .. size, list.plan[3].top >= list.plan[2].bottom + detail:GetHeight(), true)
    end
    -- At the default mock width even 40/40 fits the minimum count column.
    -- Use a wider font to catch shifts between 9 and 10 occupied places.
    for _, size in ipairs({ 20, 40 }) do
        local row = list.plan[2].widget
        local measure = row.count.GetStringWidth
        row.count.GetStringWidth = function(self) return #self:GetText() * 8 end
        local function positions(n, comment, stars)
            local entry = { kind = "GROUP", activityIDs = { 200 + size }, numMembers = n,
                members = {}, comment = comment, stars = stars }
            ns.Rows.Layout(row, entry, f.listWidth, 0)
            return row.strip._points.TOPLEFT[3], row.strip:GetWidth(), row.comment._points.LEFT[3]
        end
        local x, width, commentX = positions(10, "Ready")
        local singleX, _, singleCommentX = positions(9, "Ready")
        check("aligned icons across 9 and 10 in " .. size, singleX, x)
        check("aligned comments across 9 and 10 in " .. size, singleCommentX, commentX)
        check("empty comment keeps strip width in " .. size, select(2, positions(10, "")), width)
        check("rating keeps strip width in " .. size, select(2, positions(10, "Ready", 4)), width)
        row.count.GetStringWidth = measure
        W.RenderList()
    end
    local full = list.plan[2].widget
    ns.Rows.Layout(full, full.entry, 500, 0)
    check("narrow raid: no partial strip", full.strip:IsShown(), false)
    check("narrow raid: totals for all members", full.roleSummary:IsShown() and full.roleSummary:GetText():gsub("|T.-|t", ""), "1 1 38")
    ns.Rows.Layout(full, full.entry, f.listWidth, 0)
    check("wide raid: last slot restored", full.squares[40].slot.member.name, "Raider40")
    check("wide raid: no stale totals", full.roleSummary:IsShown(), false)
    check("main list scrolls through raid", list.contentHeight > list:ViewHeight(), true)
    list:SetVerticalScroll(list.contentHeight - list:ViewHeight())
    check("last raider reachable by scrolling results", list.plan[2].bottom + detail:GetHeight() <= list:GetVerticalScroll() + list:ViewHeight(), true)
    raid(10, 6)
    M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", 1)
    local row = list.plan[2].widget
    check("partial raid: actual membership", row.count:GetText(), "6/10")
    check("partial raid: sixth player", row.squares[6] and row.squares[6].slot.member.name, "Raider6")
    check("partial raid: vacant place", row.squares[7] and row.squares[7].free, true)
    check("partial raid: no leftover icons", row.squares[11] and row.squares[11]:IsShown(), false)
    check("partial raid: group equivalent vacancies", detail.members[7].name:GetText(), "4 × " .. ns.L.DETAIL_FREE_ANY)
    check("partial raid: no leftover names", detail.members[11]:IsShown(), false)
    check("shorter roster clamps scroll", list:GetVerticalScroll(), 0)
    lfg.members[1][6] = nil
    lfg.counts[1] = { TANK_REMAINING = 0, HEALER_REMAINING = 0, DAMAGER_REMAINING = 0 }
    M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", 1)
    check("pending member data: keep occupied", detail.members[6].name:GetText(), ns.L.UNKNOWN_PLAYER)
    check("pending member data: only four vacancies", detail.members[7].name:GetText(), "4 × " .. ns.L.DETAIL_FREE_ANY)
    D.Close()
end

return function(t)
    t.window()
    t.open()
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
    check("book: choosing a role is not signing up", f.queue.label:GetText(), "My role")
    check("book: prominent primary action", f.fold.solid ~= nil and f.fold:GetHeight() >= 30 and f.fold:GetWidth() >= 164, true)
    check("book: creation opens an editor", f.fold.label:GetText(), "+ Create listing …")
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
    check("book: clear contact action", f.inline.whisper.icon:IsShown() and f.inline.whisper.label:GetText(), "Whisper")
    check("book: only contact actions beside More", #f.inline.buttons, 2)
    click(f.inline.header.more)
    for _, label in ipairs({ ns.L.MENU_MARK_SEEN, ns.L.MENU_HIDE, ns.L.MENU_IGNORE }) do
        check("book: retained action " .. label, M.MenuFind(M.LastMenu(), label) ~= nil, true)
    end
    check("book: space before players", f.list.plan[3].top >= f.list.plan[2].bottom + f.inline:GetHeight(), true)
    W.ToggleSection(101)
    check("book: folding clears inline target", D.OpenID(), nil)
    W.ToggleSection(101)
    D.Open(W.Built().groups[1])
    click(f.views.PLAYER)
    check("book: player view clears group", f.inline:IsShown(), false)
    click(f.views.ALL)
    click(f.fold)
    check("book: collapse is secondary", f.fold.solid, nil)
    local form = f.listing
    check("book: readable goal at top of editor", f.book.goals:IsVisible() and f.book.goals.label:GetText(), "Goal 2")
    click(f.book.goals)
    check("book: goal picker opens from editor", f.popup:IsShown(), true)
    click(f.book.goals)
    check("book: goal picker closes", f.popup:IsShown(), false)
    check("book: filter stays with search", f.filters.chips.room:IsVisible() and not form.roomOnly:IsVisible(), true)
    check("book: status shown once", f.summary:IsVisible() and not form.pill:IsVisible(), true)
    check("book: solo roles", form.labels.ROLES:IsVisible() and form.anyRole:IsVisible(), true)
    check("book: add comment without empty placeholder", form.comment.label:GetText() == "Add" and not form.commentText:IsShown(), true)
    check("book: equal control heights", form.styles[2]:GetHeight(), form.comment:GetHeight())
    check("book: equal style widths", form.styles[1]:GetWidth(), form.styles[3]:GetWidth())
    check("book: submit at right", form.post._points.TOPLEFT[3] + form.post:GetWidth(), form:GetWidth())
    local savedStyle = ns.Playstyle.Selected()
    click(form.styles[2])
    check("book: valid post highlighted", form.post.solid ~= nil and not form.post.off, true)
    W.SetCheckedList({})
    W.ListingChanged()
    check("book: missing target disables post", form.post.off and not form.post.solid, true)
    check("book: empty goal selection", f.book.goals.label:GetText(), ns.L.BOOK_PICK)
    W.SetCheckedList({ 101 })
    lfg.active = { activityIDs = { 101 }, duration = 1200, generalPlaystyle = 2, comment = "Ready now" }
    M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
    check("book: listed comment", form.commentText:IsVisible() and form.commentText:GetText(), "Ready now")
    check("book: no primary emphasis on removal", form.post.mode == "REMOVE" and not form.post.solid, true)
    click(form.styles[3])
    check("book: update highlighted and remove separate", form.post.mode == "UPDATE" and form.post.solid ~= nil and form.remove:IsVisible(), true)
    lfg.active.duration = 10
    M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
    W.Tick()
    check("book: open warning includes an extend button", form.extend:IsVisible() and f.summary:GetText():find(ns.L.EXPIRY_WARNING, 1, true) == 1, true)
    lfg.active = nil
    ns.Playstyle.Set(savedStyle)
    M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
    check("book: form below list", f.listing:IsVisible() and f.listing._points.TOPLEFT[4] < f.rule._points.TOPLEFT[4], true)
    click(f.fold)
    do
        local oldLeader, oldCount, oldRoles = UnitIsGroupLeader, GetNumGroupMembers, UnitGroupRolesAssigned
        local oldGroup, oldRaid = M.state.group, IsInRaid
        UnitIsGroupLeader = function() return true end
        GetNumGroupMembers = function() return 3 end
        UnitGroupRolesAssigned = function(unit) return unit == "player" and "TANK" or "DAMAGER" end
        IsInRaid = function() return false end
        M.state.group = true
        t.result(6, "Medic", { t.member("Medic", "PRIEST", 60, "Town", { healer = true }) }, { activityIDs = { 101 } })
        t.result(7, "Mage", { t.member("Mage", "MAGE") }, { activityIDs = { 101, 102 } })
        M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
        click(f.fold)
        check("book: no solo controls while grouped", form:IsVisible() and not form.labels.ROLES:IsVisible() and not form.anyRole:IsVisible(), true)
        check("book: group requirements shown only in header", f.book.need:IsVisible() and not form.leader:IsVisible(), true)
        click(f.fold)
        local buttons = f.book.vacancies
        local searches, myRole = #lfg.searches, ns.Roles.Text()
        check("book: only actual vacancies", buttons.healer:IsVisible() and buttons.dps:IsVisible() and not buttons.tank:IsShown(), true)
        local function candidate(id)
            for _, widget in ipairs(f.pool.used) do
                if widget.entry and widget.entry.id == id then return widget end
            end
        end
        check("book: omit repeated chip", candidate(6).shownChips, 0)
        check("book: count additional targets", candidate(7).more:GetText(), "+1 goal")
        click(buttons.healer)
        check("book: vacancy opens players", W.View(), "PLAYER")
        check("book: role selection", buttons.healer.on and W.RoleFilter(), "healer")
        check("book: matching players", #W.Built().players, 1)
        check("book: no repeated goal", candidate(6).style:IsShown(), false)
        check("book: comment can wrap", candidate(6).comment._maxLines, 2)
        check("book: centered comment", candidate(6).comment._points.LEFT[4], 0)
        click(buttons.dps)
        check("book: switch missing role", W.Built().players[1].leader, "Mage")
        check("book: count in player view", candidate(7).style:GetText(), "+1 goal")
        click(buttons.dps)
        check("book: clear vacancy filter", W.RoleFilter(), nil)
        check("book: all candidates again", #W.Built().players, 2)
        check("book: filter is local", #lfg.searches, searches)
        check("book: own role untouched", ns.Roles.Text(), myRole)
        W.SetCheckedList({ 101, 102 })
        W.Rebuild()
        check("book: multiple goals show target", candidate(6).style:GetText(), "Goal 2")
        W.SetCheckedList({ 101 })
        UnitGroupRolesAssigned = function() return "NONE" end
        W.Rebuild()
        check("book: no shortcuts for unassigned roles", buttons.healer:IsShown() or buttons.dps:IsShown(), false)
        UnitIsGroupLeader, GetNumGroupMembers, UnitGroupRolesAssigned = oldLeader, oldCount, oldRoles
        M.state.group, IsInRaid = oldGroup, oldRaid
        click(f.views.ALL)
    end
    check("book: no change to listing", #lfg.creates + #lfg.updates + lfg.removed, before)
    raidRosters(t)
    lfg.cats, lfg.activities, lfg.results, lfg.members, lfg.counts = unpack(saved)
    W.SetCheckedList(ids)
    M.Fire("LFG_LIST_AVAILABILITY_UPDATE")
    S.ResetProfile()
    S.Set("layout", "SIDEBAR")
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    check("book: restore regular listing controls", form.pill:IsShown() and form.labels.STATUS:IsShown() and form.anyRole:IsShown(), true)
    check("book: footer style stays in Fieldbook", f.fold.solid, nil)
    check("book: tabs disappear on switch", f.book:IsShown(), false)
    check("book: filters visible in sidebar", f.filters:IsVisible(), true)
end
