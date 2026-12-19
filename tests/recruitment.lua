return function(t)
    t.window()
    t.open()
    local ns, M, check, result, member, click = t.ns, t.M, t.check, t.result, t.member, t.click
    local W, D, R, S, lfg = ns.Window, ns.Detail, ns.Ratings, ns.Settings, M.lfg
    local f, oldMap = W.Frame(), C_Map
    local function row(id)
        for _, widget in ipairs(f.pool.used) do
            if widget.entry and widget.entry.id == id then return widget end
        end
    end
    C_Map = { GetMapInfo = function(id)
        return { name = ({ [1436] = "Westfall", [1421] = "Silverpine", [1447] = "Azshara" })[id] }
    end }
    lfg.activities[22].mapID, lfg.activities[23].mapID = 36, 33
    lfg.activities[92] = { fullName = "Blackmaw Hold", categoryID = 2, maxNumPlayers = 5 }
    lfg.activities[93] = { fullName = "Dire Maul (West)", mapID = 429, categoryID = 2, maxNumPlayers = 5 }
    M.Fire("LFG_LIST_AVAILABILITY_UPDATE")
    local west = ns.Activities.DestinationMatcher({ [93] = true })
    local id, inside = west({ activityIDs = { 93 }, area = "Dire Maul" })
    check("wing listing matches the reported instance", inside and id, 93)
    check("another named wing is not a match", west({ activityIDs = { 93 }, area = "Dire Maul (North)" }), nil)
    check("cached instance does not count", west({ activityIDs = { 93 }, area = "Dire Maul", areaCached = true }), nil)
    local match = ns.Activities.DestinationMatcher({ [92] = true })
    check("Forever entrance zone", match({ activityIDs = { 92 }, area = "Azshara" }), 92)
    check("other activity in the same zone is not a match", match({ activityIDs = { 22 }, area = "Azshara" }), nil)
    lfg.results, lfg.members, lfg.counts = {}, {}, {}
    result(81, "Guide", { member("Guide", "WARRIOR"), member("Risk", "MAGE"), member("New", "HUNTER") })
    result(82, "Other", { member("Other", "WARRIOR"), member("New", "HUNTER") })
    result(83, "Near", { member("Near", "PRIEST", 20, "Westfall", { healer = true }) }, { activityIDs = { 23, 22 } })
    result(84, "Far", { member("Far", "DRUID", 20, "Silverpine", { healer = true }) }, { activityIDs = { 23, 22 } })
    result(85, "Inside", { member("Inside", "MAGE", 20, "The Deadmines") })
    result(86, "Own", { member("Own", "DRUID") }, { hasSelf = true })
    R.Set("Guide", 5, "Reliable")
    R.Set("Risk", 1, "Leaves early")
    R.Set("Far", 5, "Fast healer")
    R.Set("Near", 3, "Helpful")
    W.SetCheckedList({ 22 })
    S.SetMany({ layout = "DETAILS", filterMyRole = false, whisperTemplates = { "For {activity}?" } })
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    local searches = #lfg.searches
    -- From All it must be possible to evaluate both kinds of listing.
    if not f.folded then click(f.fold) end
    check("All is the initial view", W.View(), "ALL")
    do
        local oldRoles, oldAvailable = ForeverGroupFinderChar.roles, UnitGetAvailableRoles
        local oldLive, oldSaved, oldPosted = C_LFGListRoles.GetRoles, lfg.savedRoles, lfg.roles
        local q, form = f.queue, f.listing
        local creates, updates, removed = #lfg.creates, #lfg.updates, lfg.removed
        UnitGetAvailableRoles = function() return false, true, true end
        ns.Roles.Set({ healer = true })
        W.SetRoleFilter("healer")
        check("solo queue directly in All", q:IsVisible() and q.label:GetText(), "My role")
        check("only playable roles and Any", q.healer:IsShown() and q.dps:IsShown() and q.any:IsShown() and not q.tank:IsShown(), true)
        check("preselected healer", q.healer.mark:GetChecked(), true)
        click(q.dps)
        check("DPS replaces healer", ns.Roles.Text(), "DPS")
        check("my role independent from player filter", W.RoleFilter(), "healer")
        check("room filter follows my role", f.filters.chips.room.text:GetText(), "Room for DPS")
        check("cannot pick unavailable tank", ns.Roles.Choose("tank"), false)
        click(q.any)
        check("any role selected exclusively", q.any.mark:GetChecked() and not q.dps.on and not q.healer.on, true)
        check("any role expands in whispers", ns.Listing.Expand("{role}"), "Healer/DPS")
        check("no automatic post or update", #lfg.creates + #lfg.updates, creates + updates)
        click(f.views.GROUP)
        check("group browser retains my choice", q:IsVisible() and q.any.on, true)
        click(f.fold)
        check("form mirrors my choice", not q:IsShown() and form.anyRole.on, true)
        click(form.roles.healer)
        check("leaving Any selects only the clicked role", ns.Roles.Text(), "Healer")
        click(form.anyRole)
        local oldStyle = ns.Playstyle.Selected()
        click(form.styles[2])
        click(form.post)
        check("Any posts once", #lfg.creates, creates + 1)
        check("Any posts class flags only", lfg.roles.healer and lfg.roles.dps and not lfg.roles.tank, true)
        lfg.active.duration = 1200
        M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
        ns.Listing.roles = nil  -- simulate reload with a live solo listing
        lfg.savedRoles = { dps = true }
        C_LFGListRoles.GetRoles = function() return lfg.roles end
        click(f.fold)
        click(q.dps)
        check("after reload a different role needs Update", form.post.mode, "UPDATE")
        check("selection leaves live roles untouched", lfg.roles.healer and #lfg.updates == updates, true)
        click(f.fold)
        click(form.post)
        check("DPS update sent", #lfg.updates, updates + 1)
        check("DPS update clears healer", lfg.roles.dps and not lfg.roles.healer, true)
        check("role edit never removed the listing", lfg.removed, removed)
        lfg.active = nil
        M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
        click(f.views.ALL)
        UnitGetAvailableRoles = function() return false, false, true end
        click(q.any)
        check("Any for pure DPS stays explicit", q.any.on and ns.Roles.Text(), "DPS")
        click(q.dps)
        check("explicit DPS selectable again", q.dps.on and not q.any.on, true)
        M.state.group = true
        W.ListingChanged()
        check("no solo selector in a party", q:IsShown(), false)
        M.state.group = nil
        ForeverGroupFinderChar.roles, UnitGetAvailableRoles = oldRoles, oldAvailable
        C_LFGListRoles.GetRoles, lfg.savedRoles, lfg.roles = oldLive, oldSaved, oldPosted
        ns.Playstyle.Set(oldStyle)
        W.SetRoleFilter(nil)
    end
    check("All counts only recruitable players", f.views.PLAYER.label:GetText(), "Players (3)")
    check("All shows the group minimum", row(81).entry.ratedName, "Risk")
    check("All excludes own player listing", row(86), nil)
    check("All shows my role with the room filter", f.filters.chips.room.text:GetText(),
        ns.L.ROOM_SHORT:format(ns.Roles.Text()))
    check("All shows reported proximity", row(83).area:GetText(), "Zone · Westfall")
    check("All keeps personal notes out of the list", row(83).note:IsShown(), false)
    check("rated player has a quiet inline score", row(83).score.label:IsShown() and not row(83).score.bg:IsShown()
        and not row(83).score.edges[1]:IsShown(), true)
    check("note remains available in the rating tooltip", row(83).score:tip():find("Helpful", 1, true) ~= nil, true)
    check("unrated group has no placeholder", row(82).score:IsShown() or row(82).ratedMember:IsShown(), false)
    local unrated = row(85)
    check("no permanent empty star", unrated.score.label:IsShown(), false)
    unrated:GetScript("OnEnter")(unrated)
    check("hover reveals rate action", unrated.score.label:IsShown(), true)
    unrated:GetScript("OnLeave")(unrated)
    unrated.score:GetScript("OnEnter")(unrated.score)
    check("star remains visible while pointing at the button", unrated.score.label:IsShown(), true)
    unrated.score:GetScript("OnLeave")(unrated.score)
    check("hover ends quietly", unrated.score.label:IsShown() or unrated.score.bg:IsShown(), false)
    check("All separates rating and activities", row(83).score._points.LEFT[3] + row(83).score:GetWidth()
        <= row(83).chips[1]._points.TOPLEFT[3], true)
    check("All shows a template arrow", row(83).templates:IsShown(), true)
    click(row(83).templates)
    check("All template uses the shared dungeon", M.LastMenu().items[1].text, "For The Deadmines?")
    click(row(83).whisper)
    check("All whispers to the intended player", M.tells[#M.tells].name, "Near")
    click(row(84).invite)
    check("All invites the intended player", M.invited[#M.invited], "Far")
    click(f.safe)
    check("All hides a group with a low member", row(81), nil)
    check("All keeps an unrated group", row(82) ~= nil, true)
    click(f.safe)
    click(f.filters.chips.role)
    M.MenuClick(M.MenuFind(M.LastMenu(), "Healer"))
    check("All filters players only", #W.Built().players, 2)
    check("All retains groups while looking for a healer", #W.Built().groups, 2)
    check("All updates the player count", f.views.PLAYER.label:GetText(), "Players (2)")
    W.SetRecruitSort("ZONE")
    check("All prioritizes nearby candidates on demand", W.Built().players[1].leader, "Near")
    W.SetRecruitSort("RATING")
    check("All prioritizes high ratings on demand", W.Built().players[1].leader, "Far")
    W.SetRoleFilter(nil)
    for i = 100, 125 do result(i, "Tank" .. i, { member("Tank" .. i, "WARRIOR"), member("Friend", "DRUID") }) end
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    f.list:SetVerticalScroll(300)
    W.SetRecruitSort("ZONE")
    check("sorting from the player section keeps scroll", f.list:GetVerticalScroll(), 300)
    W.SetRecruitSort(nil)
    for i = 100, 125 do lfg.results[i] = nil end
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    lfg.results[85].isDelisted = true
    M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", 85)
    check("All removes unavailable contacts immediately", row(85), nil)
    lfg.results[85].isDelisted = false
    M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", 85)
    check("All restores an available contact", row(85) ~= nil, true)
    click(f.views.GROUP)
    check("group view folds listing", f.folded, true)
    check("lowest score includes members", row(81).entry.stars, 1)
    check("lowest score attribution", row(81).entry.ratedName, "Risk")
    check("rated leader counted once", row(81).entry.ratedCount, 2)
    check("low score after role icons identifies affected member", row(81).ratedMember:IsShown()
        and row(81).ratedMember:GetText(), "Risk")
    check("low score red", row(81).score._textColor[1], ns.Controls.RED[1])
    check("coverage stays available on hover", (function()
        for _, line in ipairs(ns.Rows.TooltipLines(row(81).entry, 0)) do
            if line.text == "2/3 rated" then return true end
        end
    end)(), true)
    check("low groups only", W.LowCount(), 1)
    lfg.members[81][2].name = "Safe"
    M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", 81)
    check("low count updates even when not hiding", W.LowCount(), 0)
    check("no stale member attribution", row(81).ratedMember:IsShown(), false)
    check("positive score muted", row(81).score._textColor[1], ns.Controls.DIM[1])
    lfg.members[81][2].name = "Risk"
    M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", 81)
    check("low count increases on joining", W.LowCount(), 1)
    local selected = row(81).entry
    click(row(81))
    check("member note visible", (function()
        for _, line in ipairs(D.Lines(selected)) do if line.text == "Leaves early" then return true end end
    end)(), true)
    for _, slot in ipairs(f.detail.members) do
        if slot.player == "Risk" then click(slot) end
    end
    check("clicking a member opens the correct personal note", R.Frame() and R.Frame().note:GetText(), "Leaves early")
    R.Frame():Hide()
    click(f.safe)
    check("hidden group closes details", D.OpenID(), nil)
    check("local filter does not mark delisted", selected.delisted, false)
    check("unrated group still present", #W.Built().groups == 1 and row(82) ~= nil, true)
    W.SetTextFilter("Guide")
    check("all filtered explained", f.list.empty:GetText(), ns.L.LOW_EMPTY:format(1))
    W.SetTextFilter("")
    lfg.members[81][2].name = "Safe"
    M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", 81)
    check("changed roster can become visible", #W.Built().groups, 2)
    lfg.members[81][2].name = "Risk"
    M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", 81)
    check("new low-rated member removes group", row(81), nil)
    click(f.views.PLAYER)
    check("own listing omitted", row(86), nil)
    check("player view keeps existing note", row(83).note:IsShown() and row(83).note:GetText(), "Helpful")
    check("no unrated label or note placeholder", row(85).note:IsShown(), false)
    check("shared destination prioritized over distant five stars", W.Built().players[1].leader, "Near")
    check("instance recognized", row(85).entry.inDungeon, true)
    check("entrance region distinguished", row(83).entry.inDungeon, false)
    check("unselected entrance ignored", row(84).entry.destination, nil)
    check("shared activity in row", row(83).style:GetText(), "The Deadmines")
    do
        local player = row(85)
        check("player class size", player.class:GetWidth(), 26)
        check("centered class icon", player.class._points.LEFT[4], 0)
        check("centered name without note", player.name._points.LEFT[4], 0)
        check("centered age", player.age._points.LEFT[4], 0)
        check("centered location without zone", row(84).area._points.LEFT[4], 0)
        check("name and note balanced", row(83).name._points.LEFT[4], -row(83).note._points.LEFT[4])
        for _, action in ipairs({ player.invite, player.whisper }) do
            check("icon action with tooltip", action.icon:IsShown() and not action.label:IsShown() and action.tip ~= nil, true)
        end
        local sample = { kind = "PLAYER", leader = "Near", roles = { healer = true }, area = "Westfall",
            activityIDs = { 23, 22, 24 }, target = 22, comment = string.rep("ü", 65) }
        local tip = ns.Rows.TooltipLines(sample, 0)
        check("compact tooltip", #tip, 5)
        check("shared goal and count", tip[3].text, "The Deadmines, +2")
        check("UTF-8 preview", tip[4].text, "«" .. string.rep("ü", 56) .. "…»")
        check("private note separate from comment", tip[5].text, "Note · Helpful")
        local full = ns.Rows.TooltipLines(sample, 0, true)
        check("extra goals on Shift", #full, 6)
        check("full comment on Shift", full[5].text, "«" .. sample.comment .. "»")
    end
    check("score clear of location", row(83).score._points.LEFT[3] + row(83).score:GetWidth() < row(83).pin._points.LEFT[3], true)
    click(row(83), "RightButton")
    local template = M.MenuFind(M.LastMenu(), "Whisper template").items[1]
    check("shared activity in template", template.text, "For The Deadmines?")
    click(row(83).whisper, "RightButton")
    check("right click whisper offers the same activity", M.LastMenu().items[1].text, "For The Deadmines?")
    S.Set("whisperTemplates", nil)
    click(row(83).whisper, "RightButton")
    check("recruiting default invites for shared activity", M.LastMenu().items[1].text,
        "Hi! Would you like to join us for The Deadmines?")
    M.MenuClick(M.LastMenu().items[1])
    check("template is addressed to the selected player", M.tells[#M.tells].name, "Near")
    click(row(83).whisper)
    check("one click whisper", M.tells[#M.tells].name, "Near")
    local invites = #M.invited
    click(row(83).invite, "RightButton")
    check("no right click invite", #M.invited, invites)
    click(row(83).invite)
    check("one click invite", M.invited[#M.invited], "Near")
    W.SetRoleFilter("healer")
    check("healers only", #W.Built().players, 2)
    W.SetRecruitSort("RATING")
    check("best rated first on demand", W.Built().players[1].leader, "Far")
    click(row(83).score)
    local dlg = R.Frame()
    dlg.stars = 2
    click(dlg.save)
    check("rating edit immediately hides player", row(83), nil)
    click(f.safe)
    check("disabled filter brings player back", row(83).entry.stars, 2)
    lfg.members[83][1].areaName = nil
    M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", 83)
    check("cached location clearly marked", row(83).area:GetText(), "Last seen · Westfall")
    check("no stale zone match", row(83).entry.destination, nil)
    click(row(83), "RightButton")
    local oldMenu, beforeInvite, beforeWhisper = M.LastMenu(), #M.invited, #M.tells
    lfg.results[83].partyGUID = "Party-reused"
    lfg.results[83].leaderName, lfg.members[83][1].name = nil, nil
    M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", 83)
    M.MenuClick(M.MenuFind(oldMenu, ns.L.MENU_INVITE))
    M.MenuClick(M.MenuFind(oldMenu, ns.L.MENU_WHISPER))
    M.MenuClick(M.MenuFind(oldMenu, ns.L.MENU_WHISPER_TEMPLATE).items[1])
    check("stale menu cannot invite", #M.invited, beforeInvite)
    check("stale menu cannot whisper", #M.tells, beforeWhisper)
    check("missing location not presented as cached", row(83).area:GetText(), ns.L.UNKNOWN_AREA)
    check("result ID reuse cannot inherit rating", row(83).entry.stars, nil)
    check("unknown player cannot be invited", row(83).invite.off, true)
    lfg.results[83].isDelisted = true
    M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", 83)
    check("delisted player removed", row(83), nil)
    W.SetRoleFilter(nil)
    W.SetRecruitSort("ZONE")
    S.SetMany({ layout = "SIDEBAR", width = 560, height = 320, buttonHeight = 30, buttonTextSize = 16 })
    check("minimum size fits three player rows", f.list.viewHeight >= 18 + row(84):GetHeight() * 3, true)
    check("narrow whisper fits before invite", row(84).whisper._points.LEFT[3] + row(84).whisper:GetWidth() < row(84).invite._points.LEFT[3], true)
    click(f.fold)
    check("expanded form retains results", f.list.viewHeight >= 18 + row(84):GetHeight() * 3, true)
    check("all filters local", #lfg.searches, searches)
    M.state.time = M.state.time + 82
    click(f.refresh)
    M.Fire("LFG_LIST_SEARCH_FAILED", "failed")
    check("failed search keeps previous age", W.Elapsed() >= 82, true)
    check("failed search explains old hits", f.header.note:GetText(), ns.L.STALE_RESULTS)
    check("retry available", f.refresh.outdated, true)
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    check("successful search clears failure", f.header.note:GetText(), "")
    lfg.active = { activityIDs = { 22 }, duration = 1200 }
    M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
    W.SetCheckedList({})
    W.ListingChanged()
    local form = ns.ListingPanel.Frame()
    check("empty update clearly disabled", form.post.off and form.post.label:GetText(), ns.L.NEED_ACTIVITY)
    check("still able to delist", form.remove:IsShown(), true)
    local before = #lfg.updates
    click(form.post)
    check("no empty update", #lfg.updates, before)
    check("empty update cannot accidentally delist", lfg.active ~= nil, true)
    lfg.active = nil
    M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
    C_Map = oldMap
    ns.AccountDB().ratings = nil
    W.SetCheckedList({ 22 })
    S.ResetProfile()
    S.Set("layout", "SIDEBAR")
    click(f.views.ALL)
end
