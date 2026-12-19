return function(t)
    t.window()
    local ns, M, check = t.ns, t.M, t.check
    local S, Settings = ns.Settings.Get, ns.Settings
    local W, LP, Memory = ns.Window, ns.ListingPanel, ns.Memory
    local lfg, click, menuClick, searches = M.lfg, t.click, t.menuClick, t.searches
    local result, member = t.result, t.member
    local f = t.open()
    local D = ns.Detail
    t.populate()

    local built = W.Built()
    check("groups built", #built.groups, 2)
    check("players built", #built.players, 1)
    local used = f.pool.used
    check("rows: divider, 2 groups, divider, 1 player", #used, 5)
    check("one activity ticked: one section", used[1].text:GetText(), "The Deadmines – 2 groups")
    check("players divider", used[4].text:GetText(), "Players (1)")
    check("gap above the players divider", (select(5, used[3]:GetPoint())) - (select(5, used[4]:GetPoint()))
        > used[3]:GetHeight() + ns.Window.SECTION_GAP - 1, true)
    check("players divider: sort button", used[4].sort:IsShown() and used[4].sort.label:GetText(), "Sort: Role, then level")
    check("groups divider: no sort button", used[1].sort:IsShown(), false)
    click(used[4].sort)
    check("sort menu includes zone and rating", M.MenuTexts(M.LastMenu()), "Sort players," .. ns.L.SORT_ZONE .. "," .. ns.L.SORT_RATING .. ",-,Role, then level,Level,Newest first")
    do
    local k0 = searches()
    menuClick(M.MenuFind(M.LastMenu(), "Level"))
    check("sort menu sets the order", S("playerSort"), "LEVEL")
    check("changing the order does not search", searches(), k0)
    used = f.pool.used
    check("divider shows the order", used[4].sort.label:GetText(), "Sort: Level")
    Settings.Set("playerSort", nil)
    used = f.pool.used
    built = W.Built()
    end
    check("group row kind", used[2].kind, "GROUP")
    check("one activity ticked: no activity in the rows", used[2].activity:IsShown(), false)
    do
    local g = used[2].entry.id == 1 and used[2] or used[3]
    check("group row: leader name", g.leaderName:GetText(), "Grimnar")
    check("group row: leader in class colour", g.leaderName._textColor[1], RAID_CLASS_COLORS.WARRIOR.r)
    check("group row: members' levels", g.levels:GetText(), "20")
    check("group row: how full", g.count:GetText(), "2/5")
    check("group slots 24 px by default", g.squares[1]:GetWidth(), 24)
    check("free slot: role icon at half alpha", (function()
        for _, sq in ipairs(g.squares) do if sq:IsShown() and sq.free then return sq.role:GetAlpha() end end
    end)(), 0.5)
    check("free slot: light outline and a faint fill", (function()
        for _, sq in ipairs(g.squares) do
            if sq:IsShown() and sq.free then return sq.edges[1]._texColor[1] > 0.7 and sq.fill:IsShown() end
        end
    end)(), true)
    check("slots never taller than the row", (function()
        Settings.Set("rowHeight", 18)
        local w
        for _, row in ipairs(f.pool.used) do if row.kind == "GROUP" then w = row.squares[1]:GetWidth() end end
        Settings.Set("rowHeight", nil)
        return w
    end)(), 16)
    built = W.Built()
    check("group row: title no larger than a name", g.activity._font[2], S("nameSize"))
    check("GroupFacts: level range", (function()
        local fct = ns.Rows.GroupFacts({ leader = "A", activityIDs = { 22 }, members = {
            { name = "A", level = 17, classFile = "MAGE", isLeader = true }, { name = "B", level = 20 } } })
        return fct.classFile .. " " .. fct.minLevel .. "-" .. fct.maxLevel .. " " .. fct.count .. "/" .. fct.max
    end)(), "MAGE 17-20 2/5")
    W.SetChecked(24, true)
    W.RenderList()
    check("two activities ticked, both groups in Deadmines: one section", f.pool.used[1].text:GetText(), "The Deadmines – 2 groups")
    check("rows do not repeat the activity", f.pool.used[2].activity:IsShown(), false)
    W.SetChecked(24, false)
    W.RenderList()
    used = f.pool.used
    end
    check("guild tag", used[2].entry.id == 1 and used[2].tag:GetText() or used[3].tag:GetText(), "Guild")
    local g1 = used[2]
    check("free slots from the counts (tank, healer)", (function()
        local free = {}
        for _, sq in ipairs(g1.squares) do if sq:IsShown() and sq.free then free[#free + 1] = sq.role._texture end end
        return table.concat(free, ",")
    end)(), "Interface\\AddOns\\ForeverGroupFinder\\Media\\IconRoleTank.tga,Interface\\AddOns\\ForeverGroupFinder\\Media\\IconRoleHealer.tga")
    check("free tank and healer first (slots by role)", g1.squares[1].free and g1.squares[2].free and not g1.squares[3].free, true)
    check("member slot shows the role on the class colour", g1.squares[3].role._texture == "Interface\\AddOns\\ForeverGroupFinder\\Media\\IconRoleDamage.tga"
        and g1.squares[3].fill:IsShown(), true)
    check("room filter on: no green edge (every row has room)", g1.edge:IsShown(), false)
    Settings.Set("filterMyRole", false)   -- the edge tells rows apart only with the filter off
    used = f.pool.used
    built = W.Built()
    g1 = used[2]
    check("filter off: green edge when there is room for my role", g1.edge:IsShown(), true)
    local p1 = used[5]
    check("player row kind", p1.kind, "PLAYER")
    check("player name", p1.name:GetText(), "Solo")
    check("player name in class colour", p1.name._textColor[1], RAID_CLASS_COLORS.MAGE.r)
    check("player level", p1.level:GetText(), "21")
    check("player location", p1.area:GetText(), "Stormwind City")
    check("player chips for the activities that fit", (function()
        local t = {}
        for i = 1, 3 do t[#t + 1] = p1.chips[i] and p1.chips[i]:IsShown() and p1.chips[i].text:GetText() or "-" end
        return table.concat(t, ",")
    end)(), "DM,WC,SFK")
    check("abbreviated: all fit, nothing counted", p1.more:GetText(), "")
    check("row chips are tags: faint fill, no gold edge", p1.chips[1].bg._texColor[4] < 0.2
        and p1.chips[1].edges[1]._texColor[1] < 0.3, true)
    p1.chips[1]:GetScript("OnEnter")(p1.chips[1])
    check("chip tooltip: full name", GameTooltip._lines and GameTooltip._lines[1] and GameTooltip._lines[1][1], "The Deadmines")
    check("chip tooltip: levels", GameTooltip._lines[2] and GameTooltip._lines[2][1], "Levels 18 to 23")
    p1.chips[1]:GetScript("OnLeave")(p1.chips[1])
    check("row tooltip keeps full names", (function()
        for _, line in ipairs(ns.Rows.TooltipLines(p1.entry, 0)) do
            if (line.text or ""):find("The Deadmines", 1, true) then return true end
        end
        return false
    end)(), true)
    check("player role column: tank and damage, large", p1.roles[1]:IsShown() and p1.roles[3]:IsShown()
        and not p1.roles[2]:IsShown() and p1.roles[1]._texture, "Interface\\AddOns\\ForeverGroupFinder\\Media\\IconRoleTank.tga")
    check("role icons side by side, the same size", p1.roles[1]._w == p1.roles[3]._w and p1.roles[1]._w >= 18, true)
    check("one role fills the row height", (ns.Rows.RoleColumn(34, 1)), 28)
    check("level beside the roles, larger", p1.level._font[2] > S("nameSize"), true)
    check("player roles: tank shown", p1.roles[1]:IsShown(), true)
    check("player roles: healer hidden", p1.roles[2]:IsShown(), false)
    check("player comment", p1.comment:GetText(), "tank lf")
    check("player age", p1.age:GetText(), "1 min")
    check("both contacts are visible without hover", p1.invite:IsShown() and p1.whisper:IsShown(), true)
    check("rating directly accessible", p1.score:IsShown() and not p1.score.off, true)
    check("the age stays visible", p1.age:IsShown(), true)
    p1._mouseOver = true
    p1:GetScript("OnEnter")(p1)
    check("player invite on hover", p1.invite:IsShown(), true)
    p1._mouseOver = false
    p1:GetScript("OnLeave")(p1)
    check("contacts stay visible after hover", p1.invite:IsShown() and p1.whisper:IsShown(), true)
    p1:GetScript("OnEnter")(p1)
    check("player menu still offers Invite", (function()
        ns.Menu.OpenRowMenu(p1, p1.entry)
        return M.MenuFind(M.LastMenu(), "Invite") ~= nil
    end)(), true)
    click(p1.invite)
    check("invite from the player row", M.invited[#M.invited], "Solo")

    -- In place: an update changes the row, not the order.
    local firstID = used[2].entry.id
    local firstRow = built.groups[1]
    lfg.results[firstID].comment = "now full"
    lfg.results[firstID].age = 9999
    M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", firstID)
    check("same row table", W.Built().groups[1], firstRow)
    check("row updated in place", firstRow.comment, "now full")
    check("widget shows the new comment", used[2].comment:GetText(), "now full")
    check("order kept", used[2].entry.id, firstID)
    lfg.results[firstID] = nil
    M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", firstID)
    check("vanished result: delisted", firstRow.delisted, true)
    check("delisted is struck through", used[2].strike:IsShown(), true)
    check("delisted is dimmed", used[2].activity:GetAlpha() < 1, true)
    check("unknown id ignored", pcall(M.Fire, "LFG_LIST_SEARCH_RESULT_UPDATED", 999), true)
    result(firstID, firstID == 1 and "Grimnar" or "Thal", firstID == 1 and { member("Grimnar", "WARRIOR"), member("Ilvea", "MAGE") }
        or { member("Thal", "PRIEST"), member("Ra", "ROGUE"), member("Ho", "HUNTER") })
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    used = f.pool.used

    -- Tooltip.
    local groupRow
    for _, row in ipairs(used) do if row.entry and row.entry.id == 1 then groupRow = row end end
    groupRow:GetScript("OnEnter")(groupRow)
    local tipText = {}
    for _, line in ipairs(GameTooltip._lines or {}) do tipText[#tipText + 1] = table.concat(line, "|") end
    tipText = table.concat(tipText, "\n")
    check("tooltip: activity", tipText:find("The Deadmines", 1, true) ~= nil, true)
    check("tooltip: every member", tipText:find("Grimnar (20)", 1, true) ~= nil and tipText:find("Ilvea (20)", 1, true) ~= nil, true)
    check("tooltip: class and role", tipText:find("WARRIOR - DPS", 1, true) ~= nil, true)
    check("tooltip: comment", tipText:find("c1", 1, true) ~= nil, true)
    check("tooltip: age", tipText:find("Listed 1 min ago", 1, true) ~= nil, true)
    check("row tooltip anchored right of the cursor", GameTooltip._anchor, "ANCHOR_CURSOR_RIGHT")
    -- Slot tooltips.
    local memberSq, freeSq
    for _, sq in ipairs(groupRow.squares) do
        if sq:IsShown() and sq.free and not freeSq then freeSq = sq end
        if sq:IsShown() and not sq.free and not memberSq then memberSq = sq end
    end
    local function tipOf() local t = {} for _, l in ipairs(GameTooltip._lines or {}) do t[#t + 1] = l[1] end return table.concat(t, "|") end
    local strip = groupRow.strip
    local pitch = memberSq:GetWidth() + 2
    check("strip covers the slots", strip:GetWidth() >= 2 * memberSq:GetWidth(), true)
    check("slots themselves take no mouse", memberSq._motion, nil)
    check("strip: hover only, clicks pass", strip._motion == true and strip._click == false, true)
    strip._rect = { 100, 0, strip:GetWidth(), 24 }
    local function cursorAt(rel) M.state.cursorX = 100 + rel end
    local function slotIndex(sq) for i, q in ipairs(groupRow.squares) do if q == sq then return i end end end
    groupRow._mouseOver = true
    cursorAt(pitch * 2 + 1)   -- over the third slot (a member)
    strip:GetScript("OnEnter")(strip)
    check("strip: tooltip of the slot under the cursor", GameTooltip._owner, groupRow.squares[3])
    check("strip: slot tooltip anchored right of the cursor", GameTooltip._anchor, "ANCHOR_CURSOR_RIGHT")
    check("strip: not the row tooltip", tipOf():find("The Deadmines", 1, true), nil)
    check("strip keeps the row hover", groupRow.hover:IsShown(), true)
    check("strip follows the cursor via OnUpdate", strip:GetScript("OnUpdate") ~= nil, true)
    GameTooltip._lines = {}
    strip:GetScript("OnUpdate")(strip, 0.1)
    check("same slot: no re-show", #GameTooltip._lines, 0)
    cursorAt(pitch * 2 - 1)   -- in the gap before slot 3 -> nearest is slot 3
    strip:GetScript("OnUpdate")(strip, 0.1)
    check("gap: still the nearest slot, no fallback to the group tooltip", #GameTooltip._lines == 0 and GameTooltip._owner == groupRow.squares[3], true)
    cursorAt(pitch + memberSq:GetWidth() + 0.4)   -- gap after slot 2, nearer to slot 2
    strip:GetScript("OnUpdate")(strip, 0.1)
    check("gap: nearest slot wins", slotIndex(GameTooltip._owner), 2)
    check("free slot tooltip", tipOf(), "Free: Healer")
    cursorAt(2)
    strip:GetScript("OnUpdate")(strip, 0.1)
    check("first slot: free tank", tipOf(), "Free: Tank")
    cursorAt(-5)   -- just left of the strip but still entered: clamps
    strip:GetScript("OnUpdate")(strip, 0.1)
    check("clamped to the first slot", slotIndex(GameTooltip._owner), 1)
    check("index maths", ns.Rows.SlotIndexAt(1000, 4, 24, 2), 4)
    check("no slots", ns.Rows.SlotIndexAt(5, 0, 24, 2), nil)
    strip:GetScript("OnLeave")(strip)
    check("leaving the strip: row tooltip again", tipOf():find("The Deadmines", 1, true) ~= nil and GameTooltip._anchor == "ANCHOR_CURSOR_RIGHT", true)
    check("OnUpdate off outside the strip", strip:GetScript("OnUpdate"), nil)
    groupRow._mouseOver = false
    strip:GetScript("OnEnter")(strip)
    strip:GetScript("OnLeave")(strip)
    check("leaving the row from the strip hides the tooltip", tipOf(), "")
    groupRow._mouseOver = true
    W.Frame():Hide()
    strip:GetScript("OnLeave")(strip)
    check("window closed under the cursor: no row tooltip again", tipOf(), "")
    W.Frame():Show()
    groupRow._mouseOver = false
    check("slot tooltip: member data", (function()
        local lines = ns.Rows.SlotTooltipLines({ member = { name = "Zed", level = 31, classFile = "MAGE", area = "Ironforge" }, role = "DAMAGER" })
        local t = {}
        for _, l in ipairs(lines) do t[#t + 1] = l.text end
        return table.concat(t, "|")
    end)(), "Zed|Level 31|MAGE|DPS|Ironforge")
    check("slot tooltip: garbage member survives", #ns.Rows.SlotTooltipLines({ member = { name = {}, level = "x" }, role = {} }), 1)
    groupRow:GetScript("OnLeave")(groupRow)
    local tl = ns.Rows.TooltipLines(W.Built().players[1], 0)
    check("player tooltip: area", (function()
        for _, line in ipairs(tl) do if (line.right or ""):find("Stormwind City", 1, true) then return true end end
        return false
    end)(), true)
    check("player tooltip: wanted roles", (function()
        for _, line in ipairs(tl) do if line.text == "Roles: Tank, DPS" then return true end end
        return false
    end)(), true)
    -- Blizzard reports a player alone as DAMAGER, whatever they signed up as:
    -- that is no role of theirs, so the member line leaves it out.
    check("player tooltip: no group role for a player alone", (function()
        for _, line in ipairs(tl) do if (line.right or ""):find("Stormwind City", 1, true) then return line.right:find("DPS", 1, true) == nil end end
        return false
    end)(), true)

    -- Left click on a group opens the detail panel (no whisper).
    local D = ns.Detail
    local tells = #M.tells
    click(groupRow)
    check("group left click does not whisper", #M.tells, tells)
    check("detail panel open", D.IsShown(), true)
    check("detail shows this group", D.OpenID(), 1)
    check("opening details does not mark seen", Memory.IsSeen(groupRow.entry.key), false)
    check("not dimmed by opening", groupRow.activity:GetAlpha(), 1)
    check("green edge stays with the panel open", groupRow.edge:IsShown(), true)
    for i, e in ipairs(D.ButtonExtents()) do
        check("detail button " .. i .. " inside the panel", e.left >= 0 and e.right <= e.width, true)
        check("detail button " .. i .. " label fits", D.Frame().buttons[i].label._w <= D.Frame().buttons[i]:GetWidth(), true)
    end
    check("five detail buttons (no invite for a group)", #D.ButtonExtents(), 5)
    check("no invite button on the details", D.Frame().invite, nil)
    check("row 1: whisper, template", D.Frame().whisper._points.TOPLEFT[4] == D.Frame().template._points.TOPLEFT[4]
        and D.Frame().whisper._points.TOPLEFT[4] > D.Frame().seen._points.TOPLEFT[4], true)
    check("row 2: seen, hide, ignore", D.Frame().seen._points.TOPLEFT[4] == D.Frame().ignore._points.TOPLEFT[4], true)
    do
    local pd0 = D.Frame()
    local bodyBottom = pd0.bodyTop + pd0.body:GetHeight()
    check("buttons right under the content", -pd0.whisper._points.TOPLEFT[4], bodyBottom + 4)
    check("a short group leaves no gap above the buttons", pd0.body:GetHeight(), pd0.body.contentHeight)
    check("single activity: no 'Activities' heading", (function()
        for _, line in ipairs(D.Lines(D.Row(), 0)) do if line.kind == "heading" and line.text == "Activities" then return false end end
        return true
    end)(), true)
    check("two activities keep the heading", (function()
        for _, line in ipairs(D.Lines({ activityIDs = { 22, 24 }, members = {} }, 0)) do
            if line.kind == "heading" and line.text == "Activities" then return true end
        end
        return false
    end)(), true)
    check("long content scrolls, buttons at the foot", (function()
        local saved = pd0.hostHeight
        D.Layout(150)
        D.Refresh()
        local inside = -pd0.whisper._points.TOPLEFT[4] + 2 * 22 + 4 + 8 <= 150 + 1
            and pd0.body:GetHeight() < pd0.body.contentHeight
        D.Layout(saved)
        D.Refresh()
        return inside
    end)(), true)
    end
    check("row 1 buttons share the width", D.Frame().whisper:GetWidth() > D.Frame().seen:GetWidth(), true)
    check("docked right with room", D.Frame().side, "RIGHT")
    f._rect = { 1500, 300, 720, 460 }
    D.Dock()
    check("docked left without room on the right", D.Frame().side, "LEFT")
    f._rect = nil
    D.Dock()
    check("detail docked to the window", D.Frame()._points.TOPLEFT[1], f)
    check("detail title", D.Frame().header.title:GetText(), "The Deadmines")
    check("selected row outlined", groupRow.selected[1]:IsShown(), true)
    check("detail ESC-closable", (function()
        for _, n in ipairs(UISpecialFrames) do if n == "ForeverGroupFinderDetail" then return true end end
        return false
    end)(), true)
    local function detailTexts()
        local t = {}
        for _, line in ipairs(D.Lines(D.Row(), 0)) do
            if line.kind == "member" then t[#t + 1] = "M:" .. line.member.name .. ":" .. tostring(line.role)
            elseif line.kind == "free" then t[#t + 1] = "F:" .. tostring(line.role)
            else t[#t + 1] = line.text end
        end
        return table.concat(t, "|")
    end
    check("detail lines", detailTexts(), "Level 18-23|Leader: Grimnar|Listed 1 min ago|Comment|c1"
        .. "|Members (2)|Click a name to rate|F:TANK|F:HEALER|M:Grimnar:DAMAGER|M:Ilvea:DAMAGER")
    check("single activity: the name only in the title", D.Frame().header.title:GetText() == "The Deadmines"
        and not detailTexts():find("The Deadmines", 1, true), true)
    check("several activities: title first +n, body lists all", (function()
        local row = { activityIDs = { 22, 24 }, members = {}, leader = "X" }
        local t = {}
        for _, line in ipairs(D.Lines(row, 0)) do t[#t + 1] = line.text end
        return ns.Rows.ActivityText(row.activityIDs) .. " / " .. table.concat(t, "|", 1, 3)
    end)(), "The Deadmines, +1 / Activities|The Deadmines (18-23)|Wailing Caverns (17-24)")
    check("member lines rendered", D.Frame().members[3]:IsShown() and D.Frame().members[3].name:GetText(), "Grimnar")
    check("free line rendered first (tank before DPS)", D.Frame().members[1].name:GetText(), "Free: Tank")
    check("free line not cut to a recycled name width", D.Frame().members[1].name:GetWidth() > 110, true)
    local pd = D.Frame()
    click(pd.whisper)
    check("detail whispers the leader", M.tells[#M.tells].name, "Grimnar")
    check("whispering does not mark seen", Memory.IsSeen(groupRow.entry.key), false)
    click(pd.seen)
    check("the Seen button marks seen", Memory.IsSeen(groupRow.entry.key), true)
    check("seen row dimmed", groupRow.activity:GetAlpha(), 0.45)
    check("seen row keeps its frame at full alpha", groupRow:GetAlpha(), 1)
    check("seen row keeps the green edge", groupRow.edge:IsShown() and groupRow.edge:GetAlpha(), 1)
    click(pd.template)
    check("detail template menu", M.LastMenu().items[1] and M.LastMenu().items[1].text ~= nil, true)
    -- live update and delisting
    lfg.results[1].comment = "need tank now"
    M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", 1)
    check("detail updates live", detailTexts():find("need tank now", 1, true) ~= nil, true)
    local saved1, savedM1 = lfg.results[1], lfg.members[1]
    lfg.results[1] = nil
    M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", 1)
    check("detail shows delisted", detailTexts():sub(1, 16), "No longer listed")
    lfg.results[1], lfg.members[1] = saved1, savedM1
    lfg.results[1].comment = "c1"
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    check("new result set: same group, fresh row", D.OpenID() == 1 and D.Row().delisted, false)
    used = f.pool.used
    for _, row in ipairs(used) do if row.entry and row.entry.id == 1 then groupRow = row end end
    local otherRow
    for _, row in ipairs(used) do if row.entry and row.entry.id == 2 then otherRow = row end end
    click(otherRow)
    check("another group switches the panel", D.OpenID(), 2)
    click(otherRow)
    check("the same row again closes it", D.IsShown(), false)
    click(groupRow)
    click(pd.header.close)
    check("X closes it", D.IsShown(), false)
    click(groupRow)
    W.Hide()
    check("closing the window closes it", D.IsShown(), false)
    lfg.click(W.Toggle)
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    used = f.pool.used
    for _, row in ipairs(used) do if row.entry and row.entry.id == 1 then groupRow = row end end
    local playerRow
    for _, row in ipairs(used) do if row.kind == "PLAYER" then playerRow = row end end
    tells = #M.tells
    click(playerRow)
    check("player left click still whispers", M.tells[#M.tells].name == "Solo" and #M.tells, tells + 1)
    check("player left click does not mark seen", Memory.IsSeen(playerRow.entry.key), false)
    check("player click opens no panel", D.IsShown(), false)
    -- Slots: Tank, Healer, Damage, unknown; free places in the same order.
    local function slotText(entry)
        local t = {}
        for _, sl in ipairs(ns.Rows.Slots(entry)) do
            t[#t + 1] = (sl.free and "free:" or (sl.member.name .. ":")) .. tostring(sl.role)
        end
        return table.concat(t, ",")
    end
    check("slots ordered by role", slotText({ activityIDs = { 22 }, members = {
        { name = "D", role = "DAMAGER" }, { name = "X" }, { name = "H", role = "HEALER" }, { name = "T", role = "TANK" } },
        counts = { TANK_REMAINING = 0, HEALER_REMAINING = 0, DAMAGER_REMAINING = 1 } }),
        "T:TANK,H:HEALER,D:DAMAGER,free:DAMAGER,X:nil")
    check("free tank and healer before members of DPS", slotText({ activityIDs = { 22 }, members = {
        { name = "A", role = "DAMAGER" }, { name = "B", role = "DAMAGER" } },
        counts = { TANK_REMAINING = 1, HEALER_REMAINING = 1, DAMAGER_REMAINING = 1 } }),
        "free:TANK,free:HEALER,A:DAMAGER,B:DAMAGER,free:DAMAGER")
    lfg.activities[98] = { categoryID = 2, fullName = "Upper Blackrock Spire", shortName = "UBRS", minLevelSuggestion = 59, maxLevelSuggestion = 60, maxNumPlayers = 10 }
    do local ubrs = slotText({ activityIDs = { 98 }, members = { { name = "T", role = "TANK" }, { name = "H", role = "HEALER" },
        { name = "A", role = "DAMAGER" }, { name = "B", role = "DAMAGER" }, { name = "C", role = "DAMAGER" }, { name = "D", role = "DAMAGER" } },
        counts = { TANK_REMAINING = 9, HEALER_REMAINING = 9, DAMAGER_REMAINING = 6 } })
    check("raid: per-role counts beyond the size are no limits (UBRS 6/10)", ubrs,
        "T:TANK,H:HEALER,A:DAMAGER,B:DAMAGER,C:DAMAGER,D:DAMAGER,free:nil,free:nil,free:nil,free:nil") end
    check("without counts free places up to the size", slotText({ activityIDs = { 22 }, members = { { name = "A", role = "TANK" } } }),
        "A:TANK,free:nil,free:nil,free:nil,free:nil")
    local flagged = D.Lines({ activityIDs = { 22 }, leader = "L", voice = 1, newPlayerFriendly = true, friend = 2, guild = 0,
        members = {}, counts = {} }, 0)
    local flagText = {}
    for _, line in ipairs(flagged) do flagText[#flagText + 1] = line.text or "" end
    flagText = table.concat(flagText, "|")
    check("detail: voice flag", flagText:find("Voice chat", 1, true) ~= nil, true)
    check("detail: new players flag", flagText:find("New players welcome", 1, true) ~= nil, true)
    check("detail: friends and guild", flagText:find("Friends: 2, guild: 0", 1, true) ~= nil, true)
    -- Hide and Ignore from the panel close it.
    click(groupRow)
    click(D.Frame().hide)
    check("detail hide: hidden", Memory.IsHidden(ns.Memory.Key({ leaderName = "Grimnar", activityIDs = { 22 } })), true)
    check("detail hide: panel closed", D.IsShown(), false)
    ns.AccountDB().memory.hidden = {}
    W.Rebuild()
    used = f.pool.used
    for _, row in ipairs(used) do if row.entry and row.entry.id == 1 then groupRow = row end end
    click(groupRow)
    click(D.Frame().ignore)
    check("detail ignore", Memory.IsIgnored("Grimnar"), true)
    check("detail ignore: panel closed", D.IsShown(), false)
    Memory.SetIgnored("Grimnar", false)
    used = f.pool.used
    for _, row in ipairs(used) do if row.entry and row.entry.id == 1 then groupRow = row end end
    UnitIsGroupLeader = function() return false end
    M.state.group = true
    UnitIsGroupLeader, M.state.group = nil, nil
    D.Close()
    Memory.MarkSeen(groupRow.entry.key)
    W.RefreshRows()

    -- Right click menu.
    click(groupRow, "RightButton")
    local menu = M.LastMenu()
    check("group menu: no invite", M.MenuTexts(menu), "Grimnar,Whisper,Whisper template,-,Mark as seen,Hide,Ignore the leader,Rate...")
    ns.AccountDB().memory.seen = {}
    M.MenuClick(M.MenuFind(menu, "Whisper"))
    check("menu whisper", M.tells[#M.tells].name, "Grimnar")
    check("menu whisper does not mark seen", Memory.IsSeen(groupRow.entry.key), false)
    UnitClass = function() return "Warrior", "WARRIOR" end
    click(groupRow, "RightButton")
    menu = M.LastMenu()
    local tmpl = M.MenuFind(menu, "Whisper template")
    check("whisper templates expanded", tmpl.items[1] and tmpl.items[1].text, "Hi! Still looking for Tank? I'm a level 20 Warrior.")
    M.MenuClick(tmpl.items[1])
    check("template whisper text", M.tells[#M.tells].text, "Hi! Still looking for Tank? I'm a level 20 Warrior.")
    check("template whisper does not mark seen", Memory.IsSeen(groupRow.entry.key), false)
    check("no whisper marked anything seen", next(ns.AccountDB().memory.seen), nil)
    Settings.Set("whisperMarksSeen", true)
    M.MenuClick(M.MenuFind(menu, "Whisper"))
    check("whisper marks the leader's group seen with the option", (next(ns.AccountDB().memory.seen)), "Grimnar|22")
    Settings.Set("whisperMarksSeen", false)
    ns.AccountDB().memory.seen = {}
    W.RefreshRows()
    UnitClass = nil
    do
    local playerEntry = W.Built().players[1]
    ns.Menu.OpenRowMenu(f.pool.used[2], playerEntry)
    local pMenu = M.LastMenu()
    check("player menu keeps invite", M.MenuFind(pMenu, "Invite") ~= nil, true)
    M.MenuClick(M.MenuFind(pMenu, "Invite"))
    check("player menu invite", M.invited[#M.invited], playerEntry.leader)
    end
    do
        local opened = {}
        local function reportButton(row)
            ns.Menu.OpenRowMenu(groupRow, row)
            return M.MenuFind(M.LastMenu(), "Report player...")
        end
        check("no report without Blizzard's dialog", reportButton(groupRow.entry), nil)
        Enum.ReportType = { GroupFinderPosting = 4 }
        ReportInfo = { CreateGroupFinderPostingReportInfo = function(_, kind, id)
            return { reportType = kind, groupFinderSearchResultID = id }
        end }
        ReportFrame = { InitiateReport = function(_, info, leader, location, bnet, skipDialog)
            check("report: from a click", lfg.hardware, true)
            check("report: posting", info.reportType, Enum.ReportType.GroupFinderPosting)
            check("report: requires confirmation", skipDialog, nil)
            opened[#opened + 1] = { id = info.groupFinderSearchResultID, leader = leader }
        end }
        click(groupRow, "RightButton")
        local report = M.MenuFind(M.LastMenu(), "Report player...")
        check("opening a menu does not report", #opened, 0)
        menuClick(report)
        check("report: group listing", opened[1].id, 1)
        check("report: group leader", opened[1].leader, "Grimnar")
        menuClick(reportButton(W.Built().players[1]))
        check("report: solo listing", opened[2].id, 3)
        check("report: solo player", opened[2].leader, "Solo")

        local solo, member = lfg.results[3], lfg.members[3][1]
        solo.leaderName, member.name = nil, nil
        local cached = ns.Finder.Result(3)
        check("report: cached name still displays", cached.leaderName, "Solo")
        check("report: cached name alone cannot identify the target", cached.reportPartyGUID, nil)
        solo.leaderName, member.name = "Solo", "Solo"

        local listing = lfg.results[1]
        for field, value in pairs({ hasSelf = true, isDelisted = true, partyGUID = "Party-new", leaderName = "Other" }) do
            local old = listing[field]
            listing[field] = value
            M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", 1)
            if field == "hasSelf" or field == "isDelisted" then
                check("report hidden: " .. field, reportButton(groupRow.entry), nil)
            end
            menuClick(report)
            check("report: stale menu blocked for " .. field, #opened, 2)
            listing[field] = old
            M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", 1)
        end
        lfg.secret = true
        menuClick(report)
        lfg.secret = false
        lfg.results[1] = nil
        menuClick(report)
        check("report: secret or vanished listing blocked", #opened, 2)
        check("report: explains stale result", M.chat[#M.chat]:find(ns.L.MSG_REPORT_UNAVAILABLE, 1, true) ~= nil, true)
        lfg.results[1] = listing
        ReportInfo, ReportFrame, Enum.ReportType = nil, nil, nil
    end
    local key1 = groupRow.entry.key
    M.MenuClick(M.MenuFind(menu, "Hide"))
    check("hidden in memory", Memory.IsHidden(key1), true)
    check("hidden row gone", #W.Built().groups, 1)
    local other = W.Built().groups[1]
    click(f.pool.used[2], "RightButton")
    M.MenuClick(M.MenuFind(M.LastMenu(), "Ignore the leader"))
    check("leader ignored", Memory.IsIgnored(other.leader), true)
    check("ignored group gone", #W.Built().groups, 0)
    Memory.Unignore(other.leader)
    local store = ns.AccountDB().memory
    store.hidden, store.seen = {}, {}
    W.Rebuild()
    check("back after unhide/unignore", #W.Built().groups, 2)
    do   -- "Hide seen" on: a row marked seen leaves the list at once
        local function listed(key) for _, r in ipairs(W.Built().groups) do if r.key == key then return true end end return false end
        local entry = W.Built().groups[1]
        Settings.Set("hideSeen", true)
        check("hide seen: row listed before", listed(entry.key), true)
        ns.Menu.OpenRowMenu(f.pool.used[2], entry)
        M.MenuClick(M.MenuFind(M.LastMenu(), "Mark as seen"))
        check("hide seen: marked row gone at once", listed(entry.key), false)
        Settings.Set("hideSeen", false)
        store.seen = {}
        W.Rebuild()
        check("hide seen off: row back", listed(entry.key), true)
    end

    -- Our own menu when the client has no MenuUtil.
    local menuUtil = MenuUtil
    MenuUtil = nil
    local own
    for _, row in ipairs(f.pool.used) do if row.kind == "PLAYER" then own = row end end
    own = ns.Menu.OpenRowMenu(own, own.entry)
    check("own menu shown", own ~= nil and own:IsShown(), true)
    local inviteLine
    for _, line in ipairs(own.lines) do if line:IsShown() and line.text:GetText() == "Invite" then inviteLine = line end end
    check("own menu has Invite", inviteLine ~= nil, true)
    local invites = #M.invited
    inviteLine:GetScript("OnClick")(inviteLine)
    check("own menu invites", #M.invited, invites + 1)
    check("own menu closes", own:IsShown(), false)
    MenuUtil = menuUtil

    Settings.Set("filterMyRole", nil)
    -- Filter chips toggle their settings.
    local chips = f.filters.chips
    check("no role chip in the filter bar", chips.filterMyRole, nil)
    check("Level fits is a check box", chips.filterLevelFits.box ~= nil and chips.filterLevelFits.text:GetText(), "Level fits")
    check("Hide seen is a check box", chips.hideSeen.box ~= nil, true)
    -- Reading order: line by line (a chip may wrap), then left to right.
    do
        local function at(c) local p = c._points.TOPLEFT return -p[4] * 10000 + p[3] end
        check("filter row order", at(chips.filterLevelFits) < at(chips.hideSeen) and at(chips.hideSeen) < at(chips.hideClassTaken)
            and at(chips.hideClassTaken) < at(chips.language), true)
    end
    check("text filter at the right end", f.filters.text._points.TOPRIGHT ~= nil and f.filters.text._points.TOPRIGHT[3], 0)
    check("All starts with compact listing", f.folded and not f.listing:IsShown(), true)
    check("room filter accessible with folded listing", chips.room:IsVisible(), true)
    click(f.fold)
    check("form opens in place", f.listing:IsShown() and not chips.room:IsShown(), true)
    local room = LP.Frame().roomOnly
    check("room check box with my roles", room:IsShown() and room.text:GetText(), "Only groups with room for me")
    check("room toggle on by default", room.on, true)
    check("room check box ticked", room.box:GetChecked(), true)
    check("room filter on by default", S("filterMyRole"), true)
    M.state.time = M.state.time + 5
    local k = searches()
    click(room)
    check("room toggle clears filterMyRole", S("filterMyRole"), false)
    check("room toggle searched", searches(), k + 1)
    check("room toggle shows off", LP.Frame().roomOnly.on, false)
    check("room check box unticked", LP.Frame().roomOnly.box:GetChecked(), false)
    -- Off: a group without room for my roles stays, dimmed as a seen one, below.
    result(7, "Fullup", { member("Fullup", "WARRIOR"), member("F2", "PRIEST") })
    lfg.counts[7] = { TANK = 1, HEALER = 1, DAMAGER = 0, TANK_REMAINING = 0, HEALER_REMAINING = 0, DAMAGER_REMAINING = 3 }
    result(8, "Unknown", { member("Unknown", "MAGE"), member("U2", "MAGE") })
    lfg.counts[8] = nil
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    local fullRow, unknownRow
    for _, row in ipairs(f.pool.used) do
        if row.entry and row.entry.id == 7 then fullRow = row end
        if row.entry and row.entry.id == 8 then unknownRow = row end
    end
    check("no room: listed with the filter off", fullRow ~= nil, true)
    check("no room: marked", fullRow.entry.noRoom, true)
    check("no room: dimmed like seen", fullRow.activity:GetAlpha(), S("seenAlpha") / 100)
    check("no room: frame keeps full alpha", fullRow:GetAlpha(), 1)
    check("no room: no green edge", fullRow.edge:IsShown(), false)
    check("no room: below the groups with room", (function()
        local groups = W.Built().groups
        local seenFull = false
        for _, r in ipairs(groups) do
            if r.id == 7 then seenFull = true elseif seenFull and r.freeForMe then return false end
        end
        return seenFull
    end)(), true)
    check("unknown counts: not dimmed", unknownRow ~= nil and unknownRow.entry.noRoom == false and unknownRow.activity:GetAlpha(), 1)
    check("room for me: not marked", W.Built().groups[1].noRoom, false)
    Settings.Set("noRoomAlpha", 70)
    for _, row in ipairs(f.pool.used) do if row.entry and row.entry.id == 7 then fullRow = row end end
    check("no room dim amount applies", fullRow.activity:GetAlpha(), 0.7)
    Settings.Set("noRoomAlpha", nil)
    for _, row in ipairs(f.pool.used) do if row.entry and row.entry.id == 7 then fullRow = row end end
    ForeverGroupFinderChar.roles = { tank = true, healer = false, dps = true }
    W.Rebuild()
    check("a second role with room: not dimmed", (function()
        for _, r in ipairs(W.Built().groups) do if r.id == 7 then return r.noRoom end end
    end)(), false)
    ForeverGroupFinderChar.roles = nil
    W.Rebuild()
    -- The detail panel says so.
    click(fullRow)
    check("detail note: no room", D.Frame().header.note:GetText(), "No room for you")
    check("detail note in red", D.Frame().header.note._textColor[1], ns.Controls.RED[1])
    for _, row in ipairs(f.pool.used) do if row.entry and row.entry.id == 1 then click(row) end end
    check("detail note empty with room", D.Frame().header.note:GetText(), "")
    D.Close()
    M.state.time = M.state.time + 5
    click(room)
    check("room toggle sets it again", S("filterMyRole"), true)
    check("room toggle shows on", LP.Frame().roomOnly.on, true)
    check("on: the group without room is hidden", (function()
        for _, r in ipairs(W.Built().groups) do if r.id == 7 then return false end end
        return true
    end)(), true)
    check("on: unknown counts hidden too (no known room, as before)", (function()
        for _, r in ipairs(W.Built().groups) do if r.id == 8 then return true end end
        return false
    end)(), false)
    check("room toggle: players stay", #W.Built().players, 1)
    lfg.results[7], lfg.results[8] = nil, nil
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    click(chips.filterLevelFits)
    check("level chip", S("filterLevelFits"), true)
    click(chips.filterLevelFits)
    click(chips.hideSeen)
    check("hide seen chip", S("hideSeen"), true)
    click(chips.hideSeen)
    check("hide seen off", S("hideSeen"), false)
    click(chips.hideClassTaken)
    check("class chip", S("hideClassTaken"), true)
    click(chips.hideClassTaken)
    check("class chip off", S("hideClassTaken"), false)
    click(chips.language)
    local langMenu = M.LastMenu()
    menuClick(M.MenuFind(langMenu, "Deutsch"))
    check("language stored", table.concat(S("languages"), ","), "deDE")
    check("language chip counts", chips.language.label:GetText(), "Language (1)")
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    M.state.time = M.state.time + 5
    click(f.refresh)
    check("language filter searched", lfg.searches[#lfg.searches][4] and lfg.searches[#lfg.searches][4].deDE, true)
    click(chips.language)
    menuClick(M.MenuFind(M.LastMenu(), "Deutsch"))
    check("language removed", #S("languages"), 0)
    check("nothing stored for no languages", ns.DB().languages, nil)
    W.SetTextFilter("thal")
    check("text filter", #W.Built().groups, 1)
    W.SetTextFilter("")
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
end
