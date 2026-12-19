return function(t)
    t.window()
    local ns, M, check = t.ns, t.M, t.check
    local S, Settings = ns.Settings.Get, ns.Settings
    local W, LP = ns.Window, ns.ListingPanel
    local lfg, click, searches = M.lfg, t.click, t.searches
    local result, member = t.result, t.member
    local f = t.open()
    local D = ns.Detail
    t.populate()
    if f.folded then click(f.fold) end

    -- My listing: post, remove.
    local lp = LP.Frame()
    check("post label", lp.post.label:GetText(), "Post")
    check("status not listed", lp.status:GetText(), "Not listed")
    local pillX = { NONE = lp.post._points.LEFT[3] }
    check("remove hidden for a new listing", lp.remove:IsShown(), false)
    check("roles shown", lp.roles.tank:IsShown(), true)
    check("my role preselected", LP.Roles().tank, true)
    -- The block is a table: dim labels right-aligned in a column, the values beside them.
    check("status pill grey when not listed", lp.pill.kind == "NONE" and lp.status._textColor[1], ns.Controls.DIM[1])
    check("main button gold", lp.post.primary, true)
    check("labels", lp.labels.STATUS:GetText() .. "," .. lp.labels.ROLES:GetText() .. "," .. lp.labels.FOR:GetText()
        .. "," .. lp.labels.COMMENT:GetText(), "Status,Roles,For,Comment")
    check("labels right-aligned in one column", (function()
        for _, key in ipairs({ "STATUS", "ROLES", "FOR", "COMMENT" }) do
            local fs = lp.labels[key]
            if fs._points.RIGHT[3] ~= lp.labelW then return key end
        end
        return true
    end)(), true)
    local vx = lp.labelW + 8
    check("pill in the value column", lp.pill._points.LEFT[3], vx)
    check("role icons in the value column", lp.roles.tank._points.TOPLEFT[3], vx)
    check("role icon size", lp.roles.tank:GetWidth(), 28)
    check("rows top to bottom", lp.labels.STATUS._points.RIGHT[4] > lp.labels.ROLES._points.RIGHT[4]
        and lp.labels.ROLES._points.RIGHT[4] > lp.labels.FOR._points.RIGHT[4]
        and lp.labels.FOR._points.RIGHT[4] > lp.labels.COMMENT._points.RIGHT[4], true)
    check("main button right after the status pill", lp.post._points.LEFT[3], vx + lp.pill:GetWidth() + 8)
    check("main button on the status row", lp.post._points.LEFT[4], lp.pill._points.LEFT[4])
    check("main button: the button size", lp.post:GetHeight(), 22)
    check("pill as tall as the main button", lp.pill:GetHeight(), lp.post:GetHeight())
    check("pill text the button text size", lp.status._font[2], lp.post.label._font[2])
    check("pill and button centred on one line", lp.pill._points.LEFT[4], lp.post._points.LEFT[4])
    check("Edit centred on the comment text's line", lp.comment._points.LEFT[4], lp.commentText._points.LEFT[4])
    check("no extra row: the comment row is the last", (function()
        local lowest = lp.comment._points.LEFT[4]
        for _, fr in ipairs({ lp.post, lp.pill }) do if fr._points.LEFT[4] < lowest then return false end end
        return true
    end)(), true)
    check("Edit right after the comment text", lp.comment._points.LEFT[3], vx + lp.commentText:GetWidth() + 8)
    check("Edit on the comment row", lp.comment._points.LEFT[4], lp.commentText._points.LEFT[4])
    check("Edit label and pencil", lp.comment.label:GetText() == "Edit" and lp.comment.icon ~= nil, true)
    check("nothing right-aligned to the edge", lp.comment._points.TOPRIGHT == nil and lp.post._points.TOPRIGHT == nil, true)
    check("role icon is our role badge", lp.roles.tank.icon._texture, "Interface\\AddOns\\ForeverGroupFinder\\Media\\IconRoleTank.tga")
    check("healer toggle: our healer badge", lp.roles.healer.icon._texture, "Interface\\AddOns\\ForeverGroupFinder\\Media\\IconRoleHealer.tga")
    check("damage toggle: our damage badge", lp.roles.dps.icon._texture, "Interface\\AddOns\\ForeverGroupFinder\\Media\\IconRoleDamage.tga")
    check("the role badges ship", (function()
        for _, role in ipairs({ "TANK", "HEALER", "DAMAGER" }) do
            local file = io.open(t.root .. "/" .. ns.Rows.RoleTexture(role):gsub("^Interface\\AddOns\\ForeverGroupFinder\\", ""):gsub("\\", "/"), "rb")
            if not file then return role end
            file:close()
        end
        return true
    end)(), true)
    check("chosen role: full colour, gold ring", lp.roles.tank.icon._desaturated ~= true and lp.roles.tank.icon:GetAlpha() == 1
        and lp.roles.tank.ring[1]._texColor[1] == ns.Controls.GOLD[1], true)
    check("unchosen role: grey at 55 %", lp.roles.healer.icon._desaturated == true and lp.roles.healer.icon:GetAlpha(), 0.55)
    check("unchosen role: thin grey ring", lp.roles.healer.ring[1]._texColor[1] > 0.3 and lp.roles.healer.ring[1]._texColor[4] > 0, true)
    lp.roles.healer:GetScript("OnEnter")(lp.roles.healer)
    check("role tooltip names the role", GameTooltip._lines and GameTooltip._lines[1] and GameTooltip._lines[1][1], "Healer")
    lp.roles.healer:GetScript("OnLeave")(lp.roles.healer)
    check("room check box beside the roles", lp.roomOnly._points.LEFT[3] > vx, true)
    check("chips abbreviated, in the value column", lp.chips[1]:IsShown() and lp.chips[1]._points.TOPLEFT[3] == vx
        and lp.chips[1].label:GetText(), "DM")
    check("Edit stays inside the block", lp.comment._points.LEFT[3] + lp.comment:GetWidth() <= lp:GetWidth(), true)
    click(lp.roles.healer)
    check("role toggled", LP.Roles().healer, true)
    click(lp.post)
    check("post creates the listing", lfg.creates[#lfg.creates].activityIDs[1], 22)
    check("roles posted", lfg.roles and lfg.roles.healer, true)
    lfg.active.duration = 1800
    M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
    check("listed and unchanged: Remove", lp.post.label:GetText(), "Remove")
    click(lp.roles.healer)
    check("roles changed: Update", lp.post.label:GetText(), "Update listing")
    check("pill: changed, gold", lp.pill.kind == "CHANGED" and lp.status:GetText(), "Unsaved changes")
    pillX.CHANGED = lp.post._points.LEFT[3]
    local upd = #lfg.updates
    click(lp.post)
    check("update sends the listing", #lfg.updates, upd + 1)
    check("updated roles", lfg.roles.healer, false)
    check("unchanged again: Remove", lp.post.label:GetText(), "Remove")
    W.SetChecked(24, true)
    W.ListingChanged()
    check("activities changed: Update", lp.post.label:GetText(), "Update listing")
    W.SetChecked(24, false)
    W.ListingChanged()
    check("status listed", lp.status:GetText(), "Listed · 30 min")
    check("pill green when listed", lp.pill.kind == "LISTED" and lp.status._textColor[1], ns.Controls.GREEN[1])
    pillX.LISTED = lp.post._points.LEFT[3]
    check("main button at the same x: not listed, changed, listed", pillX.NONE == pillX.CHANGED and pillX.CHANGED == pillX.LISTED
        and pillX.NONE ~= nil, true)
    check("pill width fits the widest text", lp.pill:GetWidth() >= #"Unsaved changes" * 6, true)
    -- Expiry warning with Extend.
    M.state.time = M.state.time + 1600
    f:GetScript("OnUpdate")(f, 1)
    check("expiry warning shown", lp.warningText:IsShown() and lp.extend:IsShown(), true)
    local updates = #lfg.updates
    click(lp.extend)
    check("extend re-posts", #lfg.updates, updates + 1)
    check("warning gone after extend", LP.Warning(), false)
    local removedBefore = lfg.removed
    click(lp.roles.healer)
    click(lp.post, "RightButton")
    check("right click removes even when changed", lfg.removed, removedBefore + 1)
    click(lp.roles.healer)
    check("remove", lfg.removed > 0, true)
    check("not listed after remove", lp.status:GetText(), "Not listed")
    lp.post.off = false
    W.SetCheckedList({})
    W.ListingChanged()
    check("post greyed without activities", lp.post.off, true)
    check("hint without activities", lp.hint:IsShown() and lp.hint:GetText(), "Tick dungeons in the list")
    W.SetChecked(22, true)
    W.ListingChanged()

    -- Comment: greyed without an authenticator and in combat.
    lfg.authenticated = {}
    W.ListingChanged()
    check("comment button greyed", lp.comment.off, true)
    check("greyed tooltip", lp.comment.offTip, "Comments need an authenticator on your account")
    lp.comment:GetScript("OnEnter")(lp.comment)
    check("greyed tooltip shown", GameTooltip._text, "Comments need an authenticator on your account")
    lp.comment:GetScript("OnLeave")(lp.comment)
    click(lp.comment)
    check("no template button", lp.template, nil)
    check("no copy box", lp.copy, nil)
    lfg.authenticated[2] = true
    local opened = 0
    LFGVanilla_ShowFrame = function() opened = opened + 1 end
    W.ListingChanged()
    check("comment button active", lp.comment.off, false)
    check("comment opens Blizzard's tab", click(lp.comment) ~= false and LP.OpenComment(), "OPENED")
    M.state.combat = true
    M.Fire("PLAYER_REGEN_DISABLED")
    check("comment greyed in combat", lp.comment.off, true)
    check("combat tooltip", lp.comment.offTip, "Not in combat")
    local openedBefore = opened
    check("comment does nothing in combat", LP.OpenComment(), "UNAVAILABLE")
    check("Blizzard's tab not opened in combat", opened, openedBefore)
    M.state.combat = false
    M.Fire("PLAYER_REGEN_ENABLED")
    check("comment active after combat", lp.comment.off, false)
    LFGVanilla_ShowFrame = nil

    -- Leader line only when leading.
    check("no leader line solo", lp.leader:IsShown(), false)
    UnitIsGroupLeader = function() return true end
    GetNumGroupMembers = function() return 2 end
    IsInRaid = function() return false end
    UnitGroupRolesAssigned = function(unit) return unit == "player" and "TANK" or "DAMAGER" end
    M.state.group = true
    W.ListingChanged()
    check("leader line shown", lp.leader:IsShown(), true)
    check("leader line text", lp.leader:GetText(), "Missing: 1 Healer, 2 DPS")
    check("my roles stay in a group", lp.roles.tank:IsShown(), true)
    UnitClass = function() return "Warrior", "WARRIOR" end
    W.ListingChanged()
    check("warrior: healer role hidden", lp.roles.healer:IsShown(), false)
    check("warrior: tank and dps offered", lp.roles.tank:IsShown() and lp.roles.dps:IsShown(), true)
    UnitClass = nil
    UnitIsGroupLeader = function() return false end
    W.ListingChanged()
    check("leader line hidden when not leading", lp.leader:IsShown(), false)
    UnitIsGroupLeader, GetNumGroupMembers, IsInRaid, UnitGroupRolesAssigned = nil, nil, nil, nil
    M.state.group = nil

    -- Playstyle: chosen in my listing (required where the category asks for
    -- it), sent with Post and Update, shown in rows, details and tooltips, and a
    -- local filter.
    do
    local PS = ns.Playstyle
    check("names from our locale without the client's", PS.Name(2), "Relaxed")
    GROUP_FINDER_GENERAL_PLAYSTYLE2 = "Fun (Relaxed)"
    check("the client's name when present", PS.Name(2), "Fun (Relaxed)")
    GROUP_FINDER_GENERAL_PLAYSTYLE2 = nil
    check("short label", PS.Short(3), "Competitive")
    check("no name for none", PS.Name(0), nil)
    ForeverGroupFinderChar.playstyle = nil
    lfg.active = nil
    lfg.createOK = true
    lfg.catPlaystyle = {}   -- the client reports false; the row shows anyway
    lfg.results, lfg.members, lfg.counts = {}, {}, {}
    result(1, "Grimnar", { member("Grimnar", "WARRIOR"), member("Ilvea", "MAGE") }, { generalPlaystyle = 2 })
    result(2, "Thal", { member("Thal", "PRIEST"), member("Ra", "ROGUE") }, { generalPlaystyle = 4 })
    result(3, "Solo", { member("Solo", "MAGE", 21, "Stormwind City", { tank = true, healer = false, dps = true }) }, { generalPlaystyle = 1 })
    W.SetCheckedList({ 22 })
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    W.ListingChanged()
    local lp = LP.Frame()
    check("playstyle row always shown", lp.labels.PLAYSTYLE:IsShown() and lp.styles[1]:IsShown(), true)
    check("playstyle labels", lp.styles[2].label:GetText(), "Relaxed")
    check("Post off until a playstyle is chosen", lp.post.off, true)
    check("its tooltip", lp.post.offTip, "Choose a playstyle")
    click(lp.styles[3])
    check("chosen and remembered per character", ForeverGroupFinderChar.playstyle, 3)
    check("chosen one marked", lp.styles[3].on and not lp.styles[2].on, true)
    check("Post on again", lp.post.off, false)
    click(lp.post)
    check("Post sends the playstyle", lfg.creates[#lfg.creates].generalPlaystyle, 3)
    M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
    check("unchanged: Remove", lp.post.mode, "REMOVE")
    click(lp.styles[4])
    check("another playstyle: Update", lp.post.mode, "UPDATE")
    local nUpd = #lfg.updates
    click(lp.post)
    check("Update sends the new playstyle", #lfg.updates == nUpd + 1 and lfg.updates[#lfg.updates].generalPlaystyle, 4)
    click(lp.post, "RightButton")
    lfg.catPlaystyle = nil
    W.ListingChanged()
    check("playstyle row shown whatever the category says", lp.labels.PLAYSTYLE:IsShown() and lp.styles[1]:IsShown(), true)
    lfg.catPlaystyle = { [2] = true }
    -- Display.
    local g, pl
    for _, row in ipairs(f.pool.used) do
        if row.entry and row.entry.id == 1 then g = row end
        if row.kind == "PLAYER" then pl = row end
    end
    check("group row: playstyle tag", g.style:IsShown() and g.style:GetText(), "Relaxed")
    check("player row: playstyle tag", pl.style:IsShown() and pl.style:GetText(), "Learning")
    check("tooltip names the playstyle", (function()
        for _, line in ipairs(ns.Rows.TooltipLines(g.entry, 0)) do if line.text == "Playstyle: Relaxed" then return true end end
        return false
    end)(), true)
    click(g)
    check("details: Playstyle line", (function()
        for _, line in ipairs(D.Lines(D.Row(), 0)) do if line.text == "Playstyle: Relaxed" then return true end end
        return false
    end)(), true)
    D.Close()
    check("secret playstyle stays nil", (function()
        lfg.secret = true
        local r = ns.Finder.Result(1)
        lfg.secret = false
        return r.generalPlaystyle
    end)(), nil)
    -- The filter is local.
    local k0 = searches()
    W.TogglePlaystyle(4)
    check("filter: only the chosen playstyle", #W.Built().groups == 1 and W.Built().groups[1].id, 2)
    check("filter: players too", #W.Built().players, 0)
    check("filter does not search", searches(), k0)
    check("filter chip counts", f.filters.chips.playstyle.label:GetText(), "Playstyle (1)")
    click(f.filters.chips.playstyle)
    check("filter menu lists the playstyles", M.MenuTexts(M.LastMenu()), "Playstyle,Learning,Relaxed,Competitive,Expert")
    W.TogglePlaystyle(4)
    check("filter off: all", #W.Built().groups, 2)
    check("import: playstyles cleaned", ns.Share.Import("FGF1:ts10:playstylestn1;n2;n2;n9;}}") and table.concat(S("playstyles"), ","), "2")
    Settings.Set("playstyles", nil)
    lfg.catPlaystyle = nil
    ForeverGroupFinderChar.playstyle = nil
    end
end
