return function(t)
    t.window()
    local ns, M, check = t.ns, t.M, t.check
    local S, Settings = ns.Settings.Get, ns.Settings
    local W, Side, Memory = ns.Window, ns.Side, ns.Memory
    local lfg, click, searches = M.lfg, t.click, t.searches
    local result, member = t.result, t.member
    local f = t.open()
    local D = ns.Detail
    t.populate()

    -- Lock, resize arrows, combat.
    Settings.SetLocked(true)
    check("grips hidden when locked", f.grips.TOPLEFT:IsShown(), false)
    Settings.SetLocked(false)
    check("grips back", f.grips.TOPLEFT:IsShown(), true)
    Settings.Set("width", 800)
    check("width setting applied", f:GetWidth(), 800)
    Settings.Set("width", nil)
    M.state.combat = true
    check("closes in combat", pcall(W.Toggle), true)
    check("opens in combat", pcall(lfg.click, W.Toggle), true)
    check("nothing waits for combat", ns.PendingAfterCombat(), 0)
    M.state.combat = false
    -- The list follows the ticks at once; a dropped search marks it outdated.
    local sideItem = t.sideItem
    lfg.results[2].activityIDs = { 24 }
    result(9, "Raider", { member("Raider", "WARRIOR"), member("R2", "MAGE") }, { activityIDs = { 31 } })
    M.state.time = M.state.time + 10
    W.SetCheckedList({ 22, 24 })
    Side.Refresh()
    click(f.refresh)
    check("current query searched", table.concat(lfg.searches[#lfg.searches][7], ","), "22,24")
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    check("results for the current query: not outdated", W.Outdated(), false)
    check("no glow", f.refresh.glow:IsShown(), false)
    check("both ticked activities listed", #W.Built().groups, 2)
    check("the raid is not ticked", (function()
        for _, r in ipairs(W.Built().groups) do if r.id == 9 then return false end end
        return true
    end)(), true)
    local k = searches()
    click(sideItem(24))
    check("untick inside the interval: no search", searches(), k)
    check("untick filters the list at once", #W.Built().groups, 1)
    check("the list is marked outdated", W.Outdated(), true)
    check("refresh glows", f.refresh.glow:IsShown() and f.refresh.on, true)
    f.refresh:GetScript("OnEnter")(f.refresh)
    check("outdated tooltip", GameTooltip._text, "Click to load results for your current selection.")
    f.refresh:GetScript("OnLeave")(f.refresh)
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    check("results for the old query: still outdated", W.Outdated(), true)
    check("still filtered to the ticks", #W.Built().groups, 1)
    M.state.time = M.state.time + 2
    click(f.refresh)
    check("the next click searches the current query", table.concat(lfg.searches[#lfg.searches][7], ","), "22")
    check("searching the current query: not outdated", W.Outdated(), false)
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    check("its results clear the mark", W.Outdated(), false)
    check("glow gone", f.refresh.glow:IsShown(), false)
    W.SetCheckedList({})
    W.Rebuild()
    check("nothing ticked: the whole category", #W.Built().groups, 2)
    check("nothing ticked: other categories left out", (function()
        for _, r in ipairs(W.Built().groups) do if r.id == 9 then return false end end
        return true
    end)(), true)
    check("a raid result with raids chosen", (function()
        Settings.Set("category", 114)
        W.Rebuild()
        local n = #W.Built().groups
        Settings.Set("category", nil)
        return n
    end)(), 1)
    do   -- the category option resets the ticked activities like the radio buttons
        local spec
        for _, page in ipairs(ns.Options.PAGES) do
            for _, row in ipairs(page.rows()) do if row.key == "category" then spec = row end end
        end
        W.SetChecked(22, true)
        spec.set(114)
        check("options category change clears ticked activities of the old category", #W.CheckedList(), 0)
        spec.set(2)
    end
    lfg.results[9] = nil
    W.SetChecked(22, true)
    W.Rebuild()
    -- Player rows: chips flow over both lines, the comment after them.
    do
    lfg.activities[25] = { categoryID = 2, fullName = "Blackfathom Deeps", shortName = "BFD", minLevelSuggestion = 20, maxLevelSuggestion = 30, maxNumPlayers = 5 }
    lfg.activities[26] = { categoryID = 2, fullName = "Gnomeregan", shortName = "Gnome", minLevelSuggestion = 24, maxLevelSuggestion = 34, maxNumPlayers = 5 }
    Settings.Set("abbreviate", false)   -- full names: the flow over two lines
    local chipPool = ns.Rows.NewPool(CreateFrame("Frame", nil, UIParent))
    local function playerWith(ids, comment)
        local row = chipPool:Acquire("PLAYER")
        ns.Rows.Layout(row, { id = 77, kind = "PLAYER", activityIDs = ids, leader = "Chip", comment = comment, age = 5,
            members = { { name = "Chip", level = 20, classFile = "MAGE" } }, roles = { dps = true } }, 800, 0)
        return row
    end
    do
        local only = playerWith({ 22 }, "")
        check("center solitary chip without comment", only.chips[1]._points.LEFT[4], 0)
        check("center class beside name and location", only.class._points.LEFT[4], 0)
    end
    local one = playerWith({ 22 }, "lf group")
    check("1 activity: one line", one.chipLines, 1)
    check("1 activity: comment on line 2", one.comment:IsShown() and one.comment:GetText(), "lf group")
    local three = playerWith({ 21, 22, 23 }, "three")
    check("3 activities: all shown", three.shownChips, 3)
    check("3 activities: no +n", three.more:GetText(), "")
    check("3 activities: comment still shown", three.comment:IsShown(), true)
    local six = playerWith({ 21, 22, 23, 24, 25, 26 }, "six")
    check("6 activities: both lines used", six.chipLines, 2)
    check("6 activities: more than one line holds", six.shownChips > 4, true)
    check("6 activities: chips on line 2", six.chips[6]:IsShown() and six.chips[6]._points.TOPLEFT[4] < -3, true)
    check("6 activities: +n counts the hidden ones", six.more:GetText(), six.shownChips < 6 and ("+" .. (6 - six.shownChips)) or "")
    check("6 activities: comment only when room is left", six.comment:IsShown() == (six.comment._w >= 40), true)
    local many = playerWith({ 21, 22, 23, 24, 25, 26, 31, 21, 22, 23 }, "hidden")
    check("overflow: +n", many.more:GetText():match("^%+%d+$") ~= nil, true)
    check("overflow: comment in the tooltip only", many.comment:IsShown(), false)

    -- List look settings apply live.
    Settings.Set("groupRoleIconSize", 20)
    local gRow
    for _, row in ipairs(f.pool.used) do if row.kind == "GROUP" then gRow = row end end
    check("group role icon size applied", gRow.squares[1]:GetWidth(), 20)
    Settings.Set("groupRoleIconSize", nil)
    Settings.Set("openEdgeColor", { 0, 0, 1 })
    check("edge colour applied", gRow.edge._texColor[3], 1)
    Settings.Set("openEdgeColor", nil)
    Settings.Set("seenAlpha", 70)
    Memory.MarkSeen(gRow.entry.key)
    W.RefreshRows()
    check("seen dim amount applied", gRow.activity:GetAlpha(), 0.7)
    Settings.Set("seenAlpha", nil)
    ns.AccountDB().memory.seen = {}
    W.RefreshRows()
    local pRow
    for _, row in ipairs(f.pool.used) do if row.kind == "PLAYER" then pRow = row end end
    Settings.Set("classColorNames", false)
    check("names in the name colour when class colours are off", pRow.name._textColor[1] == 1 and pRow.name._textColor[2] == 1, true)
    Settings.Set("classColorNames", nil)
    check("class colour back", pRow.name._textColor[1], RAID_CLASS_COLORS.MAGE.r)
    Settings.Set("levelSize", 20)
    check("level size applied", pRow.level._font[2], 20)
    Settings.Set("levelSize", nil)
    Settings.Set("playerRoleIconSize", 40)
    check("player role icon size applied (two roles: 75 %)", pRow.roles[3]._w, 30)
    Settings.Set("playerRoleIconSize", nil)
    Settings.Set("chipBorderColor", { 1, 0, 0 })
    check("chip border colour applied", pRow.chips[1].edges[1]._texColor[1], 1)
    Settings.Set("chipBorderColor", nil)
    check("bad colour import skipped", ns.Share.Import("FGF1:ts13:openEdgeColors3:red}"), true)
    check("bad colour not stored", ns.DB().openEdgeColor, nil)
    check("size import clamped", (function() ns.Share.Import("FGF1:ts17:groupRoleIconSizen99;}"); return S("groupRoleIconSize") end)(), 28)
    Settings.ResetProfile()
    Settings.Set("layout", "SIDEBAR")   -- the tests below were written for the sidebar layout
    end

    -- A settings refresh keeps the names (and level, class, area) of solo
    -- players whose name came only from the leader info.
    do
    lfg.results, lfg.members, lfg.counts = {}, {}, {}
    lfg.results[41] = { searchResultID = 41, activityIDs = { 22 }, numMembers = 1, age = 30, comment = "" }
    lfg.members[41] = { { level = 20 } }
    lfg.leaders = { [41] = { name = "Lonely", level = 21, classFilename = "MAGE", areaName = "Duskwood",
        lfgRoles = { tank = false, healer = true, dps = false } } }
    W.SetCheckedList({ 22 })
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    local function soloRow()
        for _, row in ipairs(f.pool.used) do if row.kind == "PLAYER" then return row end end
    end
    local function snapshot()
        local r = soloRow()
        return r and table.concat({ r.name:GetText() or "-", r.level:GetText() or "-", r.area:GetText() or "-",
            tostring(r.class._atlas or r.class._texture) }, "|") or "no row"
    end
    local before = snapshot()
    check("solo name from the leader info", before:match("^[^|]*"), "Lonely")
    -- The client forgets the leader info later (seen in game): only the
    -- cached result may be used for a refresh.
    lfg.leaders = nil
    Settings.Set("nameSize", 15)
    check("name size refresh keeps name, level, area, class", snapshot(), before)
    Settings.Set("locationSize", 14)
    check("location size refresh keeps them", snapshot(), before)
    Settings.Set("nameSize", nil)
    Settings.Set("locationSize", nil)
    check("back to the defaults: still the same", snapshot(), before)
    M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", 41)
    check("an update marks the cached location", soloRow().area:GetText(), "Last seen · Duskwood")
    check("a result update keeps the known name", soloRow().name:GetText(), "Lonely")
    lfg.results[41].comment = "still lf group"
    M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", 41)
    Settings.Set("nameSize", 15)
    check("a refresh after an update shows the update", soloRow().comment:GetText(), "still lf group")
    check("and still the name", soloRow().name:GetText(), "Lonely")
    Settings.Set("nameSize", nil)
    lfg.results[41] = nil
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    end

    -- Names take the room they need: player rows and detail members.
    do
    lfg.results, lfg.members, lfg.counts = {}, {}, {}
    result(1, "Otheaa Moonchaser", { member("Otheaa Moonchaser", "DRUID", 20, "The Barrens"),
        member("Bo", "MAGE", 20, "Thousand Needles, Shimmering Flats") })
    result(3, "Gwendolyn Goldhammer", { member("Gwendolyn Goldhammer", "PALADIN", 21, "Stormwind City") })
    W.SetCheckedList({ 22 })
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    local pr, gr
    for _, row in ipairs(f.pool.used) do
        if row.kind == "PLAYER" then pr = row elseif row.kind == "GROUP" then gr = row end
    end
    check("long player name not cut", pr.name:GetWidth() >= pr.name:GetStringWidth(), true)
    check("chips start after the name", pr.chips[1]._points.TOPLEFT[1] == pr and pr.chips[1]._points.TOPLEFT[3]
        >= pr.name._points.TOPLEFT[3] + pr.name:GetStringWidth(), true)
    click(gr)
    local pm = D.Frame().members
    check("long member name not cut", pm[3].name:GetWidth() >= pm[3].name:GetStringWidth(), true)
    check("short area beside the name", pm[3]:GetHeight(), 18)
    check("long area on its own line", pm[4]:GetHeight() > 18 and pm[4].area._points.TOPLEFT ~= nil, true)
    check("second line dim", pm[4].area._textColor[1], ns.Controls.DIM[1])
    D.Close()
    end
end
