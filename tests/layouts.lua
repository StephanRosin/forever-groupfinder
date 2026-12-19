return function(t)
    t.window()
    local ns, M, check = t.ns, t.M, t.check
    local S, Settings = ns.Settings.Get, ns.Settings
    local W, Side, LP, Memory = ns.Window, ns.Side, ns.ListingPanel, ns.Memory
    local lfg, click, searches = M.lfg, t.click, t.searches
    local result, member = t.result, t.member
    local rowFor, sideItem, visible = t.rowFor, t.sideItem, t.visible
    local f = t.open()
    local D = ns.Detail

    -- The activity popup is wide enough for every category radio on one line.
    do
    Settings.Set("layout", "STACKED")
    lfg.cats = { 2, 116, 120 }
    for _, names in ipairs({
        { [2] = "Dungeons", [116] = "Quests & Zones", [120] = "Custom" },
        { [2] = "Dungeons", [116] = "Quests und Gebiete", [120] = "Benutzerdefiniert" },
        { [2] = "Donjons", [116] = "Quêtes et zones de la carte", [120] = "Personnalisée" },
    }) do
        lfg.catNames = names
        M.Fire("LFG_LIST_AVAILABILITY_UPDATE")
        click(f.activity)
        local cats = Side.Panel().cats
        local oneLine = cats[1]._points.TOPLEFT[4] == cats[3]._points.TOPLEFT[4]
        local inside = cats[3]._points.TOPLEFT[3] + cats[3]:GetWidth() <= f.popup:GetWidth()
        check("popup fits the radios on one line: " .. names[116], oneLine and inside, true)
        click(f.activity)
    end
    check("never wider than the screen", f.popup:GetWidth() <= UIParent:GetWidth(), true)
    lfg.cats = { 2, 114 }
    lfg.catNames = { [2] = "Dungeons", [114] = "Raids" }
    M.Fire("LFG_LIST_AVAILABILITY_UPDATE")
    Settings.Set("layout", nil)
    end

    -- Group sections, one per activity.
    do
    local R = ns.Results
    local function g(id, ids) return { id = id, activityIDs = ids } end
    local function shape(sections)
        local t = {}
        for _, sec in ipairs(sections) do
            local ids = {}
            for _, row in ipairs(sec.rows) do ids[#ids + 1] = row.id end
            t[#t + 1] = tostring(sec.id) .. ":" .. table.concat(ids, ",")
        end
        return table.concat(t, " ")
    end
    local groups = { g(1, { 22 }), g(2, { 23 }), g(3, { 24, 22 }), g(4, { 22 }), g(5, { 23, 24 }), g(6, {}) }
    check("sections in the activity list's order, first checked activity", shape(R.Sections(groups, { 22, 24 }, { 24, 22, 23 })),
        "24:3,5 22:1,4 23:2 false:6")
    check("each group exactly once", (function()
        local n = 0
        for _, sec in ipairs(R.Sections(groups, { 22, 24 }, { 24, 22, 23 })) do n = n + #sec.rows end
        return n
    end)(), 6)
    check("nothing checked: each group's first activity", shape(R.Sections(groups, {}, { 22, 23, 24 })),
        "22:1,4 23:2,5 24:3 false:6")
    check("rows keep their order inside a section", shape(R.Sections({ g(9, { 22 }), g(2, { 22 }) }, {}, { 22 })), "22:9,2")
    -- In the window.
    lfg.results, lfg.members, lfg.counts = {}, {}, {}
    result(1, "Grimnar", { member("Grimnar", "WARRIOR"), member("Ilvea", "MAGE") })
    result(2, "Thal", { member("Thal", "PRIEST"), member("Ra", "ROGUE") }, { activityIDs = { 24 } })
    result(4, "Duo", { member("Duo", "PRIEST"), member("D2", "ROGUE") }, { activityIDs = { 24, 22 } })
    W.SetCheckedList({ 22, 24 })
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    local function texts()
        local t = {}
        for _, row in ipairs(f.pool.used) do
            if row.kind == "DIVIDER" then t[#t + 1] = row.text:GetText()
            elseif row.entry then t[#t + 1] = row.entry.id end
        end
        return table.concat(t, "|")
    end
    local listed = texts()
    check("a section per activity, Wailing Caverns first (fits better)", listed:match("^Wailing Caverns – 2 groups|") ~= nil
        and listed:find("|The Deadmines – 1 group|", 1, true) ~= nil, true)
    check("several activities: placed once, in its first checked activity", select(2, listed:gsub("|4|", "")) + select(2, listed:gsub("|4$", "")), 1)
    local multi
    for _, row in ipairs(f.pool.used) do if row.entry and row.entry.id == 4 then multi = row end end
    check("a group with more activities shows +n", multi.activity:IsShown() and multi.activity:GetText(), "+1")
    check("a small gap between sections", (function()
        local secs = {}
        for _, row in ipairs(f.pool.used) do if row.kind == "DIVIDER" then secs[#secs + 1] = row end end
        local prev = secs[1]
        local lastRow
        for _, row in ipairs(f.pool.used) do if row.entry and row.entry.activityIDs and row._points.TOPLEFT[4] > secs[2]._points.TOPLEFT[4] then lastRow = row end end
        return -secs[2]._points.TOPLEFT[4] - (-lastRow._points.TOPLEFT[4] + lastRow:GetHeight())
    end)(), 6)
    -- Collapse.
    local wc
    for _, row in ipairs(f.pool.used) do if row.kind == "DIVIDER" and row.text:GetText():find("Wailing", 1, true) then wc = row end end
    check("section header shows a chevron", wc.chev:IsShown(), true)
    local k0 = searches()
    wc:GetScript("OnMouseUp")(wc, "LeftButton")
    check("folded: its groups hidden", texts():find("|2|", 1, true) == nil and texts():find("|4|", 1, true) == nil, true)
    check("folded: header and count stay", texts():match("^Wailing Caverns – 2 groups") ~= nil, true)
    check("folding does not search", searches(), k0)
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    check("stays folded after new results", W.Collapsed()[24], true)
    for _, row in ipairs(f.pool.used) do if row.kind == "DIVIDER" and row.text:GetText():find("Wailing", 1, true) then wc = row end end
    wc:GetScript("OnMouseUp")(wc, "LeftButton")
    check("unfolded again", texts():find("|2|", 1, true) ~= nil, true)
    check("players stay one list", select(2, texts():gsub("Players", "")), 1)
    end

    -- Button and chip sizes from the settings; nothing leaves its container at
    -- the smallest and the largest sizes, in every layout.
    do
    local C, Layouts = ns.Controls, ns.Layouts
    lfg.results, lfg.members, lfg.counts = {}, {}, {}
    result(1, "Grimnar", { member("Grimnar", "WARRIOR"), member("Ilvea", "MAGE") })
    result(3, "Solo", { member("Solo", "MAGE", 21, "Stormwind City", { tank = true, healer = false, dps = true }) })
    W.SetCheckedList({ 22 })
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    check("button height default", LP.Frame().comment:GetHeight(), 22)
    check("chip height default", f.filters.chips.language:GetHeight(), 20)
    check("button text size default", LP.Frame().comment.label._font[2], 12)
    local function x0(fr)
        local pt = fr._points.TOPLEFT or fr._points.LEFT
        return pt and pt[3]
    end
    local function insideListing()
        local lp = LP.Frame()
        local w = lp:GetWidth()
        for _, fr in ipairs({ lp.post, lp.roomOnly, lp.roles.tank, lp.chips[1] }) do
            if fr and fr:IsShown() and x0(fr) and x0(fr) + fr:GetWidth() > w + 0.5 then return false end
        end
        local left = x0(lp.comment)
        return left + lp.comment:GetWidth() <= w + 0.5 and left >= lp.labelW
    end
    local function insideFilters()
        local bar = f.filters
        local w = bar:GetWidth()
        for _, key in ipairs({ "filterLevelFits", "hideSeen", "language", "ignored", "hidden" }) do
            local c = bar.chips[key]
            if c:IsShown() then
                local top = c._points.TOPLEFT[4]
                local limit = top == 0 and (w - bar.text:GetWidth() - 8) or w
                if c._points.TOPLEFT[3] + c:GetWidth() > limit + 0.5 then return key end
            end
        end
        return true
    end
    Memory.Ignore("Somebody")
    for _, mode in ipairs(Layouts.ORDER) do
        for _, sz in ipairs({ { 18, 14, 9 }, { 32, 28, 18 } }) do
            Settings.SetMany({ layout = mode, buttonHeight = sz[1], chipHeight = sz[2], buttonTextSize = sz[3] })
            local tag = mode .. " " .. sz[1] .. "/" .. sz[2] .. "/" .. sz[3] .. ": "
            local editor = LP.Frame()
            if mode == "FIELDBOOK" then
                if f.folded then click(f.fold) end
                check(tag .. "editor height", editor.comment:GetHeight(), math.max(30, sz[1]))
                check(tag .. "aligned submit and comment", editor.post:GetHeight(), editor.comment:GetHeight())
                check(tag .. "status in header", not editor.pill:IsShown() and f.summary:IsVisible(), true)
                for _, b in ipairs(editor.styles) do
                    check(tag .. "style stays within editor", x0(b) + b:GetWidth() <= editor:GetWidth(), true)
                end
            else
                check(tag .. "button height applied", editor.comment:GetHeight(), sz[1])
                check(tag .. "pill as tall as the main button", editor.pill:GetHeight() .. "/" .. editor.post:GetHeight(), sz[1] .. "/" .. sz[1])
            end
            check(tag .. "chip height applied", f.filters.chips.language:GetHeight(), sz[2])
            check(tag .. "text size applied", f.filters.chips.language.label._font[2], sz[3])
            check(tag .. "listing values inside", insideListing(), true)
            check(tag .. "filter row inside, text box clear", insideFilters(), true)
            if mode == "FIELDBOOK" then
                check(tag .. "filters folded initially", f.filters:IsShown(), false)
                click(f.book.filters)
            end
            check(tag .. "list below the filters", f.list._points.TOPLEFT[4] <= f.filters._points.TOPLEFT[4] - f.filters:GetHeight(), true)
            if mode == "FIELDBOOK" then click(f.book.filters) end
            local pr
            for _, row in ipairs(f.pool.used) do if row.kind == "PLAYER" then pr = row end end
            if pr then check(tag .. "row invite fits the row", pr.invite:GetHeight() <= S("playerRowHeight") - 8, true) end
            for _, row in ipairs(f.pool.used) do
                if row.kind == "GROUP" then click(row); break end
            end
            local host = mode == "FIELDBOOK" and f.inline or mode == "DETAILS" and f.detail or D.Frame()
            check(tag .. "a group is open", D.IsShown(), true)
            if host and D.IsShown() then
                for i, e in ipairs(D.ButtonExtents(host)) do
                    check(tag .. "detail button " .. i .. " inside", e.left >= 0 and e.right <= e.width, true)
                end
                check(tag .. "detail buttons take the set height", host.whisper:GetHeight(), sz[1])
            end
            D.Close()
        end
    end
    Memory.Unignore("Somebody")
    Settings.ResetProfile()
    Settings.Set("layout", "SIDEBAR")   -- the tests below were written for the sidebar layout
    check("sizes back to the defaults", LP.Frame().comment:GetHeight(), 22)
    end

    -- The header as Forever Quest Log's (Tracker.lua): 32 high, shine and line,
    -- grip and title, the age as a grey note, flat 22 px icon buttons from the
    -- right edge, 5 in and 1 apart.
    do
    local H, hd = ns.Header, f.header
    -- Start the header scenario with fresh results for the current selection.
    M.state.time = M.state.time + 10
    click(f.refresh)
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    check("header height", hd:GetHeight(), 32)
    check("header spans the top", hd._points.TOPLEFT ~= nil and hd._points.TOPRIGHT ~= nil, true)
    check("header shine under the rounded corners", (hd.shine._masks or 0) > 0, true)
    check("header shine gradient", hd.shine._gradient and hd.shine._gradient[1], "VERTICAL")
    check("header line", hd.line:IsShown() and hd.line._texColor[4], 0.45)
    Settings.Set("headerLine", false)
    check("header line follows the setting", hd.line:IsShown(), false)
    Settings.Set("headerLine", nil)
    check("buttons right to left: close, options, lock", hd.buttons[1] == hd.close and hd.buttons[2] == hd.options
        and hd.buttons[3] == hd.lock and #hd.buttons, 3)
    check("no refresh in the header", hd.refresh, nil)
    check("no age next to the title", hd.note:GetText() or "", "")
    for i, b in ipairs(hd.buttons) do
        check("header button " .. i .. " size", b:GetWidth() .. "x" .. b:GetHeight(), "22x22")
        check("header button " .. i .. " place", b._points.RIGHT[3], -(5 + (i - 1) * 23))
    end
    check("options icon", hd.options.icon._texture, ns.Media.Icon("Gear"))
    check("refresh: a labelled button with the reset icon", f.refresh.icon._texture == ns.Media.Icon("Reset")
        and f.refresh.label:GetText():sub(1, 7), "Refresh")
    check("refresh first in the filter row", f.refresh._points.TOPLEFT[3], 0)
    check("refresh in the button size", f.refresh:GetHeight(), S("buttonHeight"))
    check("icon size", hd.options.icon:GetWidth(), 14)
    check("close is a drawn cross", #hd.close.lines, 2)
    check("title in the header style", hd.title._font[2], S("headerSize"))
    check("title after the grip while unlocked", hd.title._points.LEFT[3], 26)
    check("grip while unlocked", hd.grip:IsShown(), true)
    check("lock blue while unlocked", hd.lock.icon._vertex[1], ns.Controls.ACCENT[1])
    check("unlock icon", hd.lock.icon._texture, ns.Media.Icon("Unlock"))
    Settings.SetLocked(true)
    check("title stays after the grip when locked", hd.title._points.LEFT[3], 26)
    check("grip stays when locked", hd.grip:IsShown(), true)
    check("lock dim when locked", hd.lock.icon._vertex[1], H.OFF[1])
    check("lock icon", hd.lock.icon._texture, ns.Media.Icon("Lock"))
    check("locked: no resize grips", f.grips.BOTTOMRIGHT:IsShown(), false)
    f.grips.BOTTOMRIGHT:GetScript("OnMouseDown")(f.grips.BOTTOMRIGHT, "LeftButton")
    check("locked: a grip does not resize", f.resizing, nil)
    hd:GetScript("OnMouseDown")(hd, "RightButton")
    check("locked: right button does not drag", f.moving, nil)
    hd:GetScript("OnMouseDown")(hd, "LeftButton")
    check("locked: the title still drags", f.moving, true)
    f._rect = { 400, 200, 994, 574 }
    hd:GetScript("OnMouseUp")(hd, "LeftButton")
    f._rect = nil
    check("locked: drag ends", f.moving, nil)
    check("locked: position stored", S("point"), "TOP")
    Settings.SetLocked(false)
    check("refresh not gold when not outdated", W.Outdated() or f.refresh.on, false)
    hd.options:GetScript("OnEnter")(hd.options)
    check("hover colour", hd.options.icon._vertex[1], H.HOVER[1])
    hd.options:GetScript("OnLeave")(hd.options)
    check("idle again", hd.options.icon._vertex[1], H.IDLE[1])
    click(hd.options)
    check("gear opens the options", ns.Options.IsShown(), true)
    ns.Options.Toggle()
    end

    -- Layouts: the same parts, arranged three ways; switched live.
    do
    local Layouts, Column = ns.Layouts, ns.Column
    lfg.results, lfg.members, lfg.counts = {}, {}, {}
    result(1, "Grimnar", { member("Grimnar", "WARRIOR"), member("Ilvea", "MAGE") })
    result(3, "Solo", { member("Solo", "MAGE", 21, "Stormwind City", { tank = true, healer = false, dps = true }) })
    result(4, "Healy", { member("Healy", "PRIEST", 20, "Ironforge", { tank = false, healer = true, dps = false }) })
    result(5, "Stabby", { member("Stabby", "ROGUE", 19, "Darnassus", { tank = false, healer = false, dps = true }) })
    W.SetCheckedList({ 22 })
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    check("sidebar selected", Layouts.Current(), "SIDEBAR")
    check("sidebar: activity column shown", f.side:IsShown(), true)
    check("sidebar: no activity button", f.activity:IsShown(), false)
    check("sidebar: no details column", f.detail:IsShown() or f.column:IsShown(), false)
    check("sidebar: list beside the column", f.listWidth, 720 - 190 - 1 - 16)
    check("sidebar: listing on the right", f.listing._points.TOPLEFT[3], 190 + 1 + 8)
    check("an unknown layout counts as the default (Fieldbook)", (function()
        ns.DB().layout = "BOGUS"
        local m = Layouts.Current()
        ns.DB().layout = nil
        return m
    end)(), "FIELDBOOK")
    check("the removed STACKED layout becomes DETAILS", (function()
        ns.DB().layout = "STACKED"
        local m = Layouts.Current()
        local stored = ns.DB().layout
        Settings.Set("layout", "SIDEBAR")
        return m .. "/" .. tostring(stored)
    end)(), "DETAILS/DETAILS")
    check("three layouts", table.concat(Layouts.ORDER, ","), "FIELDBOOK,SIDEBAR,DETAILS")
    -- The floating details panel (sidebar layout) wears the window's header.
    local gRow
    for _, row in ipairs(f.pool.used) do if row.entry and row.entry.id == 1 then gRow = row end end
    click(gRow)
    check("sidebar: details in the floating panel", D.Frame():IsShown() and D.OpenID(), 1)
    check("detail header as the window's", D.Frame().header:GetHeight() .. "/" .. D.Frame().header.close:GetWidth(), "32/22")
    check("detail header title style", D.Frame().header.title._font[2], S("headerSize"))
    check("detail close at the quest log's place", D.Frame().header.close._points.RIGHT[3], -5)
    check("detail shine clipped", (D.Frame().header.shine._masks or 0) > 0, true)
    check("detail click does not mark seen", Memory.IsSeen(gRow.entry.key), false)
    D.Close()

    -- Details layout: live, its own size, the activity list in a popup.
    local k = searches()
    Settings.Set("layout", "DETAILS")
    check("switching does not search", searches(), k)
    check("details: own size", f:GetWidth() .. "x" .. f:GetHeight(), "994x574")
    check("details: activity column gone", f.side:IsShown(), false)
    check("details: activity button at the top", f.activity:IsShown() and f.activity._points.TOPLEFT[4], -(ns.Header.HEIGHT + 8))
    check("details: button names the category and the ticks", f.activity.label:GetText(), "Dungeons (1)")
    check("details: list over the full width (no group open)", f.listWidth, 994 - 16)
    check("details: listing below the button", f.listing._points.TOPLEFT[4] < f.activity._points.TOPLEFT[4], true)
    check("details: filters below the listing", f.filters._points.TOPLEFT[4] < f.listing._points.TOPLEFT[4], true)
    check("details: rows laid out for the width", f.pool.used[2]:GetWidth(), 994 - 16)
    click(f.activity)
    check("popup opens", f.popup:IsShown(), true)
    check("the activity list shows in it", f.side:IsShown(), true)
    check("the list sits in the popup", f.side._points.TOPLEFT[1], f.popup)
    check("popup above the window's parts", f.side:GetFrameStrata(), "DIALOG")
    check("popup title", f.popup.header.title:GetText(), "Activities")
    check("popup header as the window's", f.popup.header:GetHeight() .. "/" .. f.popup.header.close:GetWidth(), "32/22")
    check("popup header shine clipped", (f.popup.header.shine._masks or 0) > 0, true)
    check("popup has the category radios and switch", Side.Panel().cats[1]:IsShown() and Side.Panel().level:IsShown(), true)
    check("popup list: the same items", visible():find("24,22", 1, true) ~= nil, true)
    M.state.time = M.state.time + 5
    k = searches()
    click(sideItem(24))
    check("popup tick searches (same path)", searches(), k + 1)
    check("popup tick searched the ticks", table.concat(lfg.searches[#lfg.searches][7], ","), "22,24")
    check("button counts the ticks", f.activity.label:GetText(), "Dungeons (2)")
    check("popup stays open for more ticks", f.popup:IsShown(), true)
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    click(sideItem(24))
    check("second popup tick inside the interval: no search", searches(), k + 1)
    check("and the list is marked outdated", W.Outdated(), true)
    M.state.time = M.state.time + 5
    click(Side.Panel().level)
    check("popup level switch searches", searches(), k + 2)
    click(Side.Panel().level)
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    click(f.popup.header.close)
    check("popup X closes it", f.popup:IsShown() or f.side:IsShown(), false)
    click(f.activity)
    click(f.activity)
    check("the button closes it again", f.popup:IsShown(), false)
    -- Sizes per layout: a resize writes the current layout's keys.
    f._rect = { 400, 200, 994, 574 }
    local grip = f.grips.BOTTOMRIGHT
    M.state.cursorX, M.state.cursorY = 1394, 200
    grip:GetScript("OnMouseDown")(grip, "LeftButton")
    M.state.cursorX, M.state.cursorY = 1414, 160
    grip:GetScript("OnUpdate")(grip, 0.1)
    check("dragging: live size (scale 104 %)", f:GetWidth(), 1013)
    grip:GetScript("OnMouseUp")(grip, "LeftButton")
    f._rect = nil
    check("details size stored", S("detailsWidth") .. "x" .. S("detailsHeight"), "1013x612")
    check("sidebar size untouched", S("width") .. "x" .. S("height"), "720x460")
    check("details: window follows its size", f:GetWidth(), 1013)
    check("details: width range", (Layouts.Ranges())[1], 720)
    Settings.SetMany({ detailsWidth = 994, detailsHeight = 574 })
    Settings.Set("layout", "SIDEBAR")
    for _, row in ipairs(f.pool.used) do if row.entry and row.entry.id == 1 then gRow = row end end
    click(gRow)

    -- Details: listing, filters and list over the full width; a column with
    -- the open group's details only while one is open.
    Settings.Set("layout", "DETAILS")
    check("details: own size", f:GetWidth() .. "x" .. f:GetHeight(), "994x574")
    check("details: open group moves into the column", D.OpenID(), 1)
    check("details: floating panel closed", D.Frame():IsShown(), false)
    check("details: embedded shown", f.detail:IsShown(), true)
    check("details: embedded title", f.detail.header.title:GetText(), "The Deadmines")
    check("details: embedded no-room note empty with room", f.detail.header.note:GetText(), "")
    D.Row().noRoom = true
    D.Refresh()
    check("details: embedded no-room note", f.detail.header.note:GetText(), "No room for you")
    D.Row().noRoom = false
    D.Refresh()
    check("details: embedded members (by role, free tank first)", f.detail.members[3]:IsShown() and f.detail.members[3].name:GetText(), "Grimnar")
    check("details: column at the right edge", f.detail._points.TOPLEFT[3], 994 - Layouts.COLUMN_W)
    check("details: column from the header down", f.detail._points.TOPLEFT[4], -(ns.Header.HEIGHT + 8))
    check("details: column to the bottom", -f.detail._points.TOPLEFT[4] + f.detail:GetHeight(), 574)
    check("details: list left of the column", f.listWidth, 994 - Layouts.COLUMN_W - 1 - 16)
    check("details: activity button at the top left", f.activity:IsShown() and f.activity._points.TOPLEFT[3], 8)
    check("details: listing in the main area", f.listing._points.TOPLEFT[3], 8)
    check("details: listing below the activity button", f.listing._points.TOPLEFT[4] < f.activity._points.TOPLEFT[4], true)
    check("details: listing as wide as the list", f.listing:GetWidth(), f.listWidth)
    check("details: filters below the listing", f.filters._points.TOPLEFT[4] < f.listing._points.TOPLEFT[4], true)
    check("details: detail buttons under the content", f.detail.whisper._points.TOPLEFT[1], f.detail)
    for i, e in ipairs(D.ButtonExtents(f.detail)) do
        check("embedded button " .. i .. " inside the column", e.left >= 0 and e.right <= e.width, true)
    end
    check("details: rows laid out for the narrower list", f.pool.used[2]:GetWidth(), 994 - Layouts.COLUMN_W - 1 - 16)
    local tells = #M.tells
    click(f.detail.whisper)
    check("embedded whisper", #M.tells, tells + 1)
    check("embedded: no invite", f.detail.invite, nil)
    check("embedded: five buttons", #D.ButtonExtents(f.detail), 5)
    for _, row in ipairs(f.pool.used) do if row.entry and row.entry.id == 1 then gRow = row end end
    click(gRow)
    check("same row again closes the column", D.OpenID() == nil and f.detail:IsShown(), false)
    check("no column: the list takes the full width", f.listWidth, 994 - 16)
    check("no column: rows laid out for it", f.pool.used[2]:GetWidth(), 994 - 16)
    check("no column: listing full width", f.listing:GetWidth(), 994 - 16)
    check("the window keeps its width", f:GetWidth(), 994)
    for _, row in ipairs(f.pool.used) do if row.entry and row.entry.id == 1 then gRow = row end end
    click(gRow)
    check("selecting shows the column again", f.detail:IsShown() and f.listWidth, 994 - Layouts.COLUMN_W - 1 - 16)
    click(f.detail.header.close)
    check("embedded X closes the column", D.OpenID() == nil and f.listWidth, 994 - 16)
    -- Leading a group: a line with the fitting solo players above the filters.
    check("not leading: no leader line", f.column:IsShown(), false)
    UnitIsGroupLeader = function() return true end
    GetNumGroupMembers = function() return 2 end
    IsInRaid = function() return false end
    UnitGroupRolesAssigned = function(unit) return unit == "player" and "TANK" or "DAMAGER" end
    M.state.group = true
    W.ListingChanged()
    check("leader line shown", f.column:IsShown(), true)
    check("leader line in the main area", f.column._points.TOPLEFT[3], 8)
    check("leader line above the filters", f.column._points.TOPLEFT[4] > f.filters._points.TOPLEFT[4]
        and f.column._points.TOPLEFT[4] < f.listing._points.TOPLEFT[4], true)
    check("missing roles in my listing", LP.Frame().leader:GetText(), "Missing: 1 Healer, 2 DPS")
    local fitNames = {}
    for _, row in ipairs(Column.Players()) do fitNames[#fitNames + 1] = row.leader end
    table.sort(fitNames)
    check("leader line: players for missing roles", table.concat(fitNames, ","), "Healy,Solo,Stabby")
    check("leader line: count", f.column.title:GetText(), "Quick invite (3)")
    check("Fitting: only missing roles", (function()
        local out = Column.Fitting(W.Built().players, { TANK = 0, HEALER = 1, DAMAGER = 0 })
        return #out == 1 and out[1].leader
    end)(), "Healy")
    check("Fitting: none when not leading", #Column.Fitting(W.Built().players, nil), 0)
    local chip1 = f.column.chips[1]
    check("leader line: a chip per player", chip1:IsShown() and chip1.label:GetText() == chip1.row.leader, true)
    check("leader line: missing role icon", chip1.role._texture, "Interface\\AddOns\\ForeverGroupFinder\\Media\\IconRoleDamage.tga")
    click(chip1)
    check("one-click invite", M.invited[#M.invited], chip1.row.leader)
    Settings.Set("layout", "SIDEBAR")
    check("sidebar: the leader line too", f.column:IsShown() and f.column._points.TOPLEFT[3], 190 + 1 + 8)
    Settings.Set("layout", "DETAILS")
    UnitGroupRolesAssigned = function(unit) return unit == "player" and "TANK" or (unit == "party1" and "HEALER" or "DAMAGER") end
    GetNumGroupMembers = function() return 5 end
    W.ListingChanged()
    check("complete group: no players", #Column.Players(), 0)
    check("complete group: no line", f.column:IsShown(), false)
    UnitIsGroupLeader, GetNumGroupMembers, IsInRaid, UnitGroupRolesAssigned = nil, nil, nil, nil
    M.state.group = nil
    W.ListingChanged()
    check("leader line gone", f.column:IsShown(), false)
    -- The popup in the details layout searches the same way.
    click(f.activity)
    check("details: popup", f.popup:IsShown() and f.side:IsShown(), true)
    M.state.time = M.state.time + 5
    k = searches()
    click(sideItem(24))
    check("details: popup tick searches", searches(), k + 1)
    click(sideItem(24))
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    -- Back to the sidebar: popup closed, the column back, the size back.
    click(gRow)
    Settings.Set("layout", "SIDEBAR")
    check("sidebar again: size", f:GetWidth() .. "x" .. f:GetHeight(), "720x460")
    check("sidebar again: popup closed", f.popup:IsShown(), false)
    check("sidebar again: activity column", f.side:IsShown() and f.side._points.TOPLEFT[1], f)
    check("sidebar again: back in the window's strata", f.side:GetFrameStrata(), "MEDIUM")
    check("sidebar again: details float", D.Frame():IsShown() and D.OpenID(), 1)
    check("sidebar again: column hidden", f.detail:IsShown() or f.column:IsShown(), false)
    D.Close()
    -- Every layout builds and lists the rows.
    for _, mode in ipairs(Layouts.ORDER) do
        Settings.Set("layout", mode)
        check(mode .. ": builds the rows", #f.pool.used > 0 and f.pool.used[2].kind, "GROUP")
        check(mode .. ": group roles Tank, Healer, DPS", ns.Rows.Slots({ activityIDs = { 22 }, members = {
            { name = "d", role = "DAMAGER" }, { name = "h", role = "HEALER" }, { name = "t", role = "TANK" } } })[1].role, "TANK")
        local pr
        for _, row in ipairs(f.pool.used) do if row.kind == "PLAYER" then pr = row end end
        check(mode .. ": player row role column and level", pr ~= nil and (pr.roles[1]:IsShown() or pr.roles[2]:IsShown() or pr.roles[3]:IsShown()) and pr.level:GetText() ~= nil, true)
        check(mode .. ": remove only alongside update", LP.Frame().post:IsShown() and LP.Frame().remove:IsShown() == (LP.Frame().post.mode == "UPDATE"), true)
        check(mode .. ": window size from its keys", f:GetWidth(), S((Layouts.SizeKeys(mode))))
    end
    Settings.Set("layout", "SIDEBAR")
    -- Options: the dropdown, the description, the size sliders of the layout.
    ns.Options.Open("window")
    check("layout dropdown on the Window page", rowFor("Layout", "button") ~= nil, true)
    check("layout description", (function()
        for _, fr in ipairs(M.frames) do
            if fr.text and fr.text._text and fr.text._text:find("activity list as a column", 1, true) and fr:IsVisible() then return true end
        end
        return false
    end)(), true)
    Settings.Set("layout", "DETAILS")
    check("description follows the layout", (function()
        for _, fr in ipairs(M.frames) do
            if fr.text and fr.text._text and fr.text._text:find("Wide:", 1, true) and fr:IsVisible() then return true end
        end
        return false
    end)(), true)
    check("side width hidden for details", rowFor("Width of the side panel", "slider"), nil)
    Settings.Set("layout", "SIDEBAR")
    ns.Options.Toggle()
    -- Import validation of the layout.
    check("layout import: known value kept", ns.Share.Import("FGF1:ts6:layouts7:SIDEBAR}") and S("layout"), "SIDEBAR")
    Settings.Set("layout", nil)
    check("layout import: unknown value skipped", ns.Share.Import("FGF1:ts6:layouts5:GRIDS}"), true)
    check("layout import: not stored", ns.DB().layout, nil)
    check("layout import: STACKED becomes DETAILS", ns.Share.Import("FGF1:ts6:layouts7:SIDEBAR}") and ns.Share.Import("FGF1:ts6:layouts7:STACKED}")
        and S("layout"), "DETAILS")
    check("layout sizes clamped on import", ns.Share.Import("FGF1:ts12:detailsWidthn99999;}") and S("detailsWidth"), 1300)
    check("a removed size key is skipped", ns.Share.Import("FGF1:ts12:stackedWidthn500;}") and ns.DB().stackedWidth, nil)
    Settings.ResetProfile()
    Settings.Set("layout", "SIDEBAR")   -- the tests below were written for the sidebar layout
    check("reset to the sidebar", f:GetWidth(), 720)
    end
end
