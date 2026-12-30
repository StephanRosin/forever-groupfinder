local ADDON, ns = ...
local L, Settings, Media, Controls = ns.L, ns.Settings, ns.Media, ns.Controls
local Finder, Activities, Results, Rows, Layouts = ns.Finder, ns.Activities, ns.Results, ns.Rows, ns.Layouts
local S = Settings.Get

-- The finder's main window: Forever Quest Log's header (Header.lua: shine,
-- line, grip, title; lock, options, close), the refresh in the filter row,
-- its parts: the activity
-- list (Side.lua), my listing (ListingPanel.lua), the filter chips, the
-- result list (Rows.lua: groups first, players below), the group details
-- (Detail.lua) and the leader line (Column.lua). Layouts.lua places the
-- parts for the chosen layout; this file builds them once and fills them.
--
-- Searching: C_LFGList.Search works only from a click or a key press. So
-- Window.Search is called from OnClick handlers and from the open-by-click
-- path (Toggle / Show) only, never from OnUpdate, timers or events. The
-- throttle lives in Finder; a dropped search just leaves the age showing.
local Window = {}
ns.Window = Window

local NAME = "ForeverGroupFinderWindow"
local HEADER_H = ns.Header.HEIGHT
local PAD = 8
local TICK = 1           -- seconds between two clock updates (ages, remaining time)
local LANGUAGES = {      -- the language filter, each in its own name
    { code = "enUS", label = "English" }, { code = "deDE", label = "Deutsch" },
    { code = "esES", label = "Español" }, { code = "frFR", label = "Français" },
    { code = "itIT", label = "Italiano" }, { code = "ptBR", label = "Português" },
}
Window.LANGUAGES = LANGUAGES
Window.SECTION_GAP = 12   -- space above the players divider

local f
local checked = {}         -- activity id -> true: the search and my listing
local results = {}         -- Finder.Results() of the last full result set
local built = { groups = {}, players = {} }
local receivedAt = nil     -- GetTime() of the last full result set
local status = "idle"      -- idle, searching, failed, unavailable
local filterText = ""
local receivedQuery = nil  -- Finder.QueryKey of the results on screen

-- The purpose of this search is local to the window. A new session
-- starts with the combined list and the user's normal sort order.
local view, roleFilter = "ALL", nil
local recruitSort = { PLAYER = "ZONE" }

function Window.View() return view end
function Window.RoleFilter() return roleFilter end
function Window.RecruitSort() return recruitSort[view] end

local function resetList()
    f.list:SetVerticalScroll(0)
    Window.Rebuild()
end

function Window.SetView(mode)
    if view == mode then return end
    view = mode
    if mode == "PLAYER" then ns.Detail.Close() end
    f.foldListing = nil
    resetList()
end

function Window.SetRoleFilter(role)
    roleFilter = role
    Window.Rebuild()
end

-- A vacancy opens the filtered player list in a single rebuild.
function Window.FindPlayers(role)
    if view == "PLAYER" then
        if roleFilter == role then role = nil end
        roleFilter = role
        resetList()
    else
        roleFilter = role
        Window.SetView("PLAYER")
    end
end

function Window.SetRecruitSort(mode)
    recruitSort[view] = mode
    Window.Rebuild()
end

-- Checked activities ----------------------------------------------------------------------

function Window.Checked() return checked end

function Window.CheckedList()
    local list = {}
    for id in pairs(checked) do list[#list + 1] = id end
    table.sort(list)
    return list
end

function Window.SetChecked(id, on)
    checked[id] = on and true or nil
end

function Window.SetCheckedList(ids)
    checked = {}
    for _, id in ipairs(type(ids) == "table" and ids or {}) do checked[id] = true end
end

-- A new category starts empty, except for my listing's activities in it.
function Window.ResetChecked(category)
    checked = {}
    local entry = Finder.ActiveEntry()
    local inCategory = {}
    for _, id in ipairs(Finder.Activities(category or S("category"))) do inCategory[id] = true end
    for _, id in ipairs(entry and entry.activityIDs or {}) do   -- plain: Finder converted the entry
        if inCategory[id] then checked[id] = true end
    end
end

function Window.Elapsed()
    if not receivedAt then return 0 end
    return GetTime() - receivedAt
end

function Window.Frame() return f end
function Window.Built() return built end
function Window.Status() return status end

-- Searching --------------------------------------------------------------------------------

local function languageSet()
    local set = {}
    for _, code in ipairs(S("languages")) do set[code] = true end
    return set
end

function Window.Query()
    return { categoryID = S("category"), activityIDs = Window.CheckedList(), languages = languageSet() }
end

-- The list does not show results for the current selection: the search
-- for it was dropped (interval, one in flight) or results came back for an
-- older query. The refresh button glows; the next click that may search
-- runs the current query.
function Window.Outdated()
    if status == "failed" or status == "unavailable" then return true end
    local current = Finder.QueryKey(Window.Query())
    if Finder.IsSearching() then return Finder.LastQuery() ~= current end
    return receivedQuery ~= current
end

-- Click or key press only. Returns Finder.Search's ok, reason. The list is
-- filtered to the checked activities at once, searched or not.
local function startSearch()
    -- The cached rows were already built by Show or Search. Only the empty
    -- state depends on the new request status.
    local empty = f and #f.pool.used == 0
    local canUse = Finder.CanUse()
    if not canUse then
        status = "unavailable"
        Window.UpdateRefresh()
        if empty then Window.RenderList() end
        return false, "unavailable"
    end
    local ok, reason = Finder.Search(Window.Query())
    if ok then status = "searching" end
    Window.UpdateHeader()
    if empty then Window.RenderList() end
    return ok, reason
end

-- The synchronous settings notification already refreshes the list.
-- Prepare the selection first so no row uses a target from the old category.
function Window.ChangeCategory(id, saved)
    if saved then
        Window.SetCheckedList(saved)
    else
        Window.ResetChecked(id)
    end
    Settings.Set("category", id)
    return startSearch()
end

function Window.Search()
    Window.Rebuild()
    return startSearch()
end

-- A search Blizzard's own finder issues in this click (its "find a group"
-- handler): no second search; its results arrive as ours do.
function Window.AdoptSearch()
    Finder.ExpectSearch()
    status = "searching"
    Window.UpdateHeader()
    Window.RenderList()
end

-- Results ----------------------------------------------------------------------------------

-- My class and my party members' (a set). shortcut: a party change shows
-- with the next search or filter click, no roster event; add one if asked.
local function myClasses()
    local set = {}
    for _, unit in ipairs({ "player", "party1", "party2", "party3", "party4" }) do
        local class = UnitExists and UnitClass and UnitExists(unit) and select(2, UnitClass(unit))
        if type(class) == "string" and not (issecretvalue and issecretvalue(class)) then set[class] = true end
    end
    return set
end

local function context()
    local level = UnitLevel("player")
    local activities = {}
    for id in pairs(checked) do activities[id] = true end
    return {
        roleFilter = view ~= "GROUP" and roleFilter or nil,
        recruiting = true,
        recruitSort = Window.RecruitSort(),
        destination = Activities.DestinationMatcher(activities),
        filters = { hideLowRatings = S("hideLowRatings"), myRole = S("filterMyRole"), levelFits = S("filterLevelFits"),
            hideSeen = S("hideSeen"), text = filterText, activities = activities, categoryID = S("category"),
            playstyles = Window.PlaystyleSet(), classes = S("hideClassTaken") and myClasses() or nil },
        activityCategory = function(id)
            local info = Activities.Info(id)
            return info and info.categoryID or nil
        end,
        activityFit = function(id)
            local info = Activities.Info(id)
            return info and Activities.Fit(info, level) or nil
        end,
    }
end

-- A search can deliver a burst of per-result and roster events together.
-- Merge by ID and refresh the filtered view at most once per batch. A user
-- action that rebuilds sooner consumes the same pending data.
local BATCH_SIZE, BATCH_INTERVAL = 24, 0.1
local resultIndex, changedIDs, rosterDirty, batchAge = {}, {}, false, 0

local function flushChanges()
    rosterDirty, batchAge = false, 0
    if not next(changedIDs) then return end
    local batch = changedIDs
    changedIDs = {}
    for key in pairs(batch) do
        local i = resultIndex[key]
        local fresh = Finder.Result(key)
        if fresh then results[i] = fresh else results[i].isDelisted = true end
    end
end

-- Sorted and filtered anew from the last full result set (a filter changed).
function Window.Rebuild()
    flushChanges()
    built = Results.Build(results, context())
    if f then
        if ns.Detail.OpenID() then ns.Detail.OnResults(results) end
        Window.Arrange()
        Window.RenderList()
    end
end

local function onResults()
    changedIDs, resultIndex = {}, {}
    results = Finder.Results()
    for i, r in ipairs(results) do resultIndex[r.id] = i end
    receivedAt = GetTime()
    receivedQuery = Finder.LastQuery()
    status = "idle"
    -- A hidden window builds its rows when it opens (Show -> Refresh).
    if Window.IsShown() then
        Window.Rebuild()
        Window.UpdateHeader()
    end
end

-- Keep changes in place unless they can affect visibility, recruitment order,
-- the low rating count or an open group detail.
local function onResultUpdated(id)
    local i = resultIndex[id]
    if not i then return end
    if not Window.IsShown() or #results >= BATCH_SIZE then
        changedIDs[id] = true
        return
    end
    -- Filtered players can become eligible again even without a visible row.
    local fresh = Finder.Result(id)
    if fresh then results[i] = fresh else results[i].isDelisted = true end
    if view == "PLAYER" or roleFilter or Window.RecruitSort() or S("hideLowRatings") or ns.Detail.OpenID() == id then
        Window.Rebuild()
        return
    end
    for _, list in ipairs({ built.groups, built.players }) do
        for _, row in ipairs(list) do
            if row.id == id then
                local new
                if fresh then
                    local b = Results.Build({ fresh }, context())
                    new = b.groups[1] or b.players[1]
                end
                if not new and (fresh or row.kind == "PLAYER") then
                    Window.Rebuild()
                    return
                end
                if new then
                    local oldLow = row.stars and row.stars <= ns.Ratings.LOW or false
                    local newLow = new.stars and new.stars <= ns.Ratings.LOW or false
                    if row.kind ~= new.kind or oldLow ~= newLow then
                        Window.Rebuild()
                        return
                    end
                    for k in pairs(row) do row[k] = nil end
                    for k, v in pairs(new) do row[k] = v end
                else
                    row.delisted = true
                end
                Window.RelayoutRow(row)
                ns.Detail.OnUpdated(row)
                if f then Window.Arrange() end
                return
            end
        end
    end
    if fresh then Window.Rebuild() end
end

-- The list -----------------------------------------------------------------------------------

-- The list's inner width in the current layout (Layouts.Arrange sets it).
local function listWidth()
    return f and f.listWidth or 0
end

local function emptyText()
    if status == "unavailable" then return L.MSG_CANNOT_USE end
    if status == "failed" then return L.MSG_SEARCH_FAILED end
    if status == "searching" then return L.SEARCHING end
    if not receivedAt then return Layouts.Fieldbook() and L.BOOK_HINT or L.HINT_START end
    return L.NO_RESULTS
end

Window.GROUP_SECTION_GAP = 6
local collapsed = {}   -- activity id -> true: its group section is folded (this session)

function Window.SectionTitle(name, n)
    return (n == 1 and L.SECTION_GROUPS_ONE or L.SECTION_GROUPS):format(name, n)
end

function Window.Collapsed() return collapsed end

function Window.ToggleSection(id)
    collapsed[id] = not collapsed[id] or nil
    Window.RenderList()
end

-- The scroll child spans every result, but only visible rows and a short
-- buffer get frames. Scrolling keeps overlapping rows and reuses the rest.
local function paintVisible()
    local plan = f.list.plan
    if not plan then return end
    local scroll = f.list:GetVerticalScroll()
    local top = scroll - plan.buffer
    local bottom = scroll + f.list:ViewHeight() + plan.buffer
    local first, last = 1, #plan
    while first <= last and plan[first].bottom <= top do first = first + 1 end
    while last >= first and plan[last].top >= bottom do last = last - 1 end
    if plan.first == first and plan.last == last then return end
    local pool, child = f.pool, f.list.child
    if plan.first then
        for i = plan.first, plan.last do
            if i < first or i > last then
                pool:Release(plan[i].widget)
                plan[i].widget = nil
            end
        end
    end
    pool.used = {}
    local elapsed = Window.Elapsed()
    for i = first, last do
        local item = plan[i]
        if item.widget then
            pool.used[#pool.used + 1] = item.widget
        else
            local row = pool:Acquire(item.kind)
            item.widget = row
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -item.top)
            Rows.Layout(row, item.entry, plan.width, elapsed)
        end
    end
    plan.first, plan.last = first, last
end

function Window.RenderList()
    if not f then return end
    f.list.plan = nil  -- ignore scroll clamping until the new height is set
    f.pool:ReleaseAll()
    local width = listWidth()
    f.list.child:SetWidth(width)
    local heights = { GROUP = S("rowHeight"), PLAYER = Rows.PlayerHeight(width), DIVIDER = Rows.DIVIDER_H }
    local plan = { width = width, buffer = math.max(heights.GROUP, heights.PLAYER) }
    local y = 0
    local inline = Layouts.Fieldbook() and ns.Detail.Row()
    local detailTop
    local function place(kind, entry)
        local bottom = y + heights[kind]
        plan[#plan + 1] = { kind = kind, entry = entry, top = y, bottom = bottom }
        y = bottom
        if inline and not detailTop and kind == "GROUP" and entry.id == inline.id then
            detailTop = y
            y = y + ns.Detail.LayoutInline(width, y)
        end
    end
    local showGroups = view ~= "PLAYER"
    local showPlayers = view == "PLAYER" or (view == "ALL" and S("showPlayers"))
    local total = (showGroups and #built.groups or 0) + (showPlayers and #built.players or 0)
    if total > 0 then
        -- Groups in one section per activity, in the activity list's order;
        -- a click on a section header folds it (remembered this session).
        local order = {}
        for _, a in ipairs(Activities.List(S("category"))) do order[#order + 1] = a.id end
        local sections = showGroups and Results.Sections(built.groups, Window.CheckedList(), order) or {}
        if showGroups and #sections == 0 then place("DIVIDER", { text = L.DIVIDER_GROUPS:format(0) }) end
        for i, section in ipairs(sections) do
            if i > 1 then y = y + Window.GROUP_SECTION_GAP end
            local id = section.id
            local name = id and Activities.Name(id) or L.UNKNOWN_ACTIVITY   -- plain: our own value
            local folded = collapsed[id] == true
            place("DIVIDER", { text = Window.SectionTitle(name, #section.rows), collapsed = folded,
                onToggle = function() Window.ToggleSection(id) end })
            if not folded then
                for _, row in ipairs(section.rows) do place("GROUP", row) end
            end
        end
        if showPlayers then
            if showGroups and #built.groups > 0 then y = y + Window.SECTION_GAP end   -- breathing room between the two lists
            place("DIVIDER", { text = L.DIVIDER_PLAYERS:format(#built.players), sort = true })
            for _, row in ipairs(built.players) do place("PLAYER", row) end
        end
    end
    if inline and not detailTop then ns.Detail.ClearInline() end
    local message = emptyText()
    if status == "idle" and receivedAt and S("hideLowRatings") and Window.LowCount() > 0 then
        message = L.LOW_EMPTY:format(Window.LowCount())
    end
    f.list.empty:SetWidth(width - 8)
    f.list.empty:SetWordWrap(true)
    f.list.empty:SetText(total > 0 and "" or message)
    f.list.empty:SetShown(total == 0)
    f.list:SetContentHeight(y)
    f.list.plan = plan
    if detailTop and f.inline.reveal then
        f.inline.reveal = nil
        local scroll = f.list:GetVerticalScroll()
        local rowTop = detailTop - heights.GROUP
        local endY = detailTop + f.inline:GetHeight()
        if rowTop < scroll or endY > scroll + f.list:ViewHeight() then
            f.list:SetVerticalScroll(math.max(0, math.min(rowTop, y - f.list:ViewHeight())))
            f.list:UpdateThumb()
        end
    end
    paintVisible()
end

-- Lays one row out again where it is (its height does not change).
function Window.RelayoutRow(entry)
    if not f then return end
    for _, row in ipairs(f.pool.used) do
        if row.entry == entry then
            Rows.Layout(row, entry, listWidth(), Window.Elapsed())
            return row
        end
    end
end

-- A row was marked seen: with "Hide seen" on it leaves the list at once,
-- otherwise it only dims.
function Window.SeenChanged()
    if S("hideSeen") then Window.Rebuild() else Window.RefreshRows() end
end

-- A whisper to a row's leader: marks the row seen when the option says so.
function Window.Whispered(key)
    if not (S("whisperMarksSeen") and key) then return end
    ns.Memory.MarkSeen(key)
    Window.SeenChanged()
end

-- Seen marks changed: dim the rows in place, no new order.
function Window.RefreshRows()
    for _, list in ipairs({ built.groups, built.players }) do
        for _, row in ipairs(list) do row.seen = ns.Memory.IsSeen(row.key) end
    end
    if not f then return end
    local width, elapsed = listWidth(), Window.Elapsed()
    for _, row in ipairs(f.pool.used) do
        if row.entry then Rows.Layout(row, row.entry, width, elapsed) end
    end
end

function Window.LowCount()
    local groups = view ~= "PLAYER" and built.lowGroups or 0
    local players = (view == "PLAYER" or view == "ALL" and S("showPlayers")) and built.lowPlayers or 0
    return (groups or 0) + (players or 0)
end

-- Filters ------------------------------------------------------------------------------------

-- "Only groups with room for me" (filterMyRole) sits with my roles in
-- ListingPanel.lua.
local FILTER_KEYS = { "filterLevelFits", "hideSeen", "hideClassTaken" }

-- A filter chip: toggles its setting and searches (a user action).
function Window.ToggleFilter(key)
    Settings.Set(key, not S(key))
    Window.Search()
end

function Window.SetTextFilter(text)
    filterText = type(text) == "string" and text or ""
    Window.Rebuild()
end

function Window.PlaystyleSet()
    local set = {}
    for _, v in ipairs(S("playstyles")) do set[v] = true end
    return set
end

-- The playstyle filter is local: the list follows at once, no search.
function Window.TogglePlaystyle(v)
    local list, found = {}, false
    for _, x in ipairs(S("playstyles")) do
        if x == v then found = true else list[#list + 1] = x end
    end
    if not found then list[#list + 1] = v end
    table.sort(list)
    Settings.Set("playstyles", list)
end

local function openPlaystyleMenu(owner)
    ns.Menu.Open(owner, function(root)
        root:CreateTitle(L.FILTER_PLAYSTYLE)
        for _, v in ipairs(ns.Playstyle.VALUES) do
            root:CreateCheckbox(ns.Playstyle.Name(v), function(x) return Window.PlaystyleSet()[x] == true end,
                function(x) Window.TogglePlaystyle(x) end, v)
        end
    end)
end

function Window.ToggleLanguage(code)
    local list, found = {}, false
    for _, c in ipairs(S("languages")) do
        if c == code then found = true else list[#list + 1] = c end
    end
    if not found then list[#list + 1] = code end
    Settings.Set("languages", list)
    Window.Search()
end

local function openLanguageMenu(owner)
    ns.Menu.Open(owner, function(root)
        root:CreateTitle(L.FILTER_LANGUAGE)
        for _, lang in ipairs(LANGUAGES) do
            root:CreateCheckbox(lang.label, function(code) return languageSet()[code] == true end,
                function(code) Window.ToggleLanguage(code) end, lang.code)
        end
    end)
end

-- The filter row: [x] Level fits  [x] Hide seen  [x] Class free  Language  Ignored (n)
-- Hidden (n) ... and the text filter at the right end. Items that do not
-- fit wrap to another line. Returns the row's height.
local TEXT_W = 110
function Window.LayoutFilters()
    local bar = f.filters
    local chips = bar.chips
    local chipH = Controls.ChipHeight()
    local width = bar:GetWidth()
    chips.filterLevelFits:SetLabel(L.FILTER_LEVEL_FITS)
    chips.hideSeen:SetLabel(L.FILTER_HIDE_SEEN)
    chips.hideClassTaken:SetLabel(L.FILTER_HIDE_CLASS)
    for _, key in ipairs(FILTER_KEYS) do chips[key]:SetChecked(S(key)) end
    local n = #S("languages")
    chips.language:SetLabel(n > 0 and L.FILTER_LANGUAGE_N:format(n) or L.FILTER_LANGUAGE)
    chips.language:SetOn(n > 0)
    local ps = #S("playstyles")
    chips.playstyle:SetLabel(ps > 0 and L.FILTER_PLAYSTYLE_N:format(ps) or L.FILTER_PLAYSTYLE)
    chips.playstyle:SetOn(ps > 0)
    -- The refresh button first, as wide as its longest label (no jumping).
    local rb = f.refresh
    local widest = 0
    local age = L.AGE_MINUTES:format(59)
    local labels = { L.REFRESH_BUTTON .. " · " .. age, L.SEARCHING, L.SEARCH_ERROR .. " · " .. age }
    if Layouts.Fieldbook() then
        rb.icon:SetSize(16, 16)
        labels = { age, L.SEARCHING, L.SEARCH_ERROR .. " · " .. age }
    end
    for _, label in ipairs(labels) do
        rb:SetLabel(label)
        widest = math.max(widest, rb.label:GetStringWidth())
    end
    rb:SetWidth(math.floor(widest + (Layouts.Fieldbook() and 38 or 34)))
    Window.UpdateRefresh()
    local items = Layouts.Fieldbook() and {} or { rb }
    chips.room:SetLabel(ns.Roles.IsAny() and L.ROOM_ME or L.ROOM_SHORT:format(ns.Roles.Text()))
    chips.room:SetChecked(S("filterMyRole"))
    local showRoom = view == "GROUP" or (view == "ALL" and (f.folded or Layouts.Fieldbook()))
    chips.room:SetShown(showRoom)
    if showRoom and not Layouts.Fieldbook() then items[#items + 1] = chips.room end
    if view == "PLAYER" and not Layouts.Fieldbook() then
        chips.role:SetLabel(roleFilter and L[ns.Roles.LABEL[roleFilter]] or L.ANY_ROLE)
        chips.role:SetOn(roleFilter ~= nil)
        items[#items + 1] = chips.role
    end
    chips.role:SetShown(view == "PLAYER" or (view == "ALL" and S("showPlayers")))
    for _, key in ipairs({ "filterLevelFits", "hideSeen", "hideClassTaken", "language", "playstyle" }) do
        items[#items + 1] = chips[key]
    end
    for _, entry in ipairs({ { chips.ignored, #ns.Memory.IgnoreList(), L.CHIP_IGNORED },
        { chips.hidden, #ns.Memory.HiddenList(), L.CHIP_HIDDEN } }) do
        local c, count = entry[1], entry[2]
        c:SetLabel(entry[3]:format(count))
        c:SetShown(count > 0)
        if count > 0 then items[#items + 1] = c end
    end
    -- A slightly shorter search field saves a full line when just
    -- the last filter would wrap, e.g. with "Room for Healer".
    local needed = -6
    for _, c in ipairs(items) do
        needed = needed + (c.Fit and c:Fit() or c:GetWidth()) + 6
    end
    local textW = math.min(TEXT_W, math.max(62, width - rb:GetWidth() - 8))
    if width - needed - 8 >= 76 then textW = math.min(textW, width - needed - 8) end
    bar.text:SetSize(textW, chipH)
    bar.text.hint:SetText(L.FILTER_TEXT)
    bar.text:ClearAllPoints()
    bar.text:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, 0)
    local x, line = 0, 0
    local lineH = math.max(chipH, Controls.ButtonHeight())
    for _, c in ipairs(items) do
        local w = c:GetWidth()
        local limit = line == 0 and (width - textW - 8) or width
        if x + w > limit and (x > 0 or line == 0) then x, line = 0, line + 1 end
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", bar, "TOPLEFT", x, -line * (lineH + 4))
        c:Show()
        x = x + w + 6
    end
    local h = (line + 1) * (lineH + 4) - 4
    bar:SetHeight(h)
    return h
end

local function createFilters(parent)
    local bar = CreateFrame("Frame", nil, parent)
    bar.chips = {}
    for _, key in ipairs(FILTER_KEYS) do
        bar.chips[key] = Controls.CheckLabel(bar, { onClick = function() Window.ToggleFilter(key) end,
            tip = function() return L["TIP_" .. key:upper()] end })
    end
    -- The refresh: a large labelled button with the list's age; searches
    -- (a click), glows while the list is outdated.
    f.refresh = Controls.Button(parent, { text = "", icon = "Reset", onClick = function() Window.Search() end,
        tip = function(self)
            if status == "failed" then return L.MSG_SEARCH_FAILED end
            if status == "unavailable" then return L.MSG_CANNOT_USE end
            return self.outdated and L.TIP_OUTDATED or L.TIP_REFRESH
        end })
    f.refresh.glow = f.refresh:CreateTexture(nil, "BACKGROUND", nil, -1)
    f.refresh.glow:SetPoint("TOPLEFT", -3, 3)
    f.refresh.glow:SetPoint("BOTTOMRIGHT", 3, -3)
    f.refresh.glow:SetColorTexture(1, 0.79, 0.19, 0.5)
    f.refresh.glow:Hide()
    bar.chips.room = Controls.CheckLabel(parent, { onClick = function() Window.ToggleFilter("filterMyRole") end,
        tip = function() return L.TIP_FILTER_ROOM_FOR_ME end })
    bar.chips.role = Controls.Chip(parent, { icon = "ChevronDown",
        tip = function() return L.TIP_PLAYER_ROLE end, onClick = function(owner)
        ns.Menu.Open(owner, function(root)
            root:CreateRadio(L.ANY_ROLE, function() return not roleFilter end, function() Window.SetRoleFilter(nil) end)
            for _, role in ipairs(ns.Roles.KEYS) do
                root:CreateRadio(L[ns.Roles.LABEL[role]], function(r) return roleFilter == r end, Window.SetRoleFilter, role)
            end
        end)
    end })
    bar.chips.language = Controls.Chip(bar, { text = "", icon = "ChevronDown",
        onClick = function(self) openLanguageMenu(self) end, tip = function() return L.TIP_LANGUAGES end })
    bar.chips.playstyle = Controls.Chip(bar, { text = "", icon = "ChevronDown",
        onClick = function(self) openPlaystyleMenu(self) end, tip = function() return L.TIP_FILTER_PLAYSTYLE end })
    -- The way back to ignored leaders and hidden groups: their lists in the
    -- options (only shown while there are any).
    bar.chips.ignored = Controls.Chip(bar, { text = "", onClick = function() ns.Options.Open("list", "OPT_IGNORE") end,
        tip = function() return L.TIP_CHIP_IGNORED end })
    bar.chips.hidden = Controls.Chip(bar, { text = "", onClick = function() ns.Options.Open("list", "OPT_HIDDEN") end,
        tip = function() return L.TIP_CHIP_HIDDEN end })
    bar.text = Controls.EditBox(bar, L.FILTER_TEXT, 40)
    bar.text:HookScript("OnTextChanged", function(self) Window.SetTextFilter(self:GetText()) end)
    bar.text:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        Window.Search()
    end)
    return bar
end

-- Header ---------------------------------------------------------------------------------------

-- The header: the lock is blue while unlocked, dim while locked (as the
-- quest log's; under a theme in its accent, Header.ButtonColor). The list's age and the refresh live in the filter row.
function Window.UpdateHeader()
    if not f then return end
    local h = f.header
    h.lock.iconName = S("locked") and "Lock" or "Unlock"   -- drawn by Header.Layout
    ns.Header.Layout(h, f.layoutWidth)
    Window.UpdateRefresh()
end

-- "Refresh · 21 s" (the age dim) or "Refresh · Searching..."; gold with a
-- pulsing glow while the list is outdated.
local AGE_COLOR = "|cff8c8a80"
function Window.RefreshLabel()
    if Finder.IsSearching() then return L.SEARCHING end
    local failed = status == "failed" or status == "unavailable"
    if Layouts.Fieldbook() and not failed then return receivedAt and Controls.Age(Window.Elapsed()) or "" end
    local title = failed and L.SEARCH_ERROR or L.REFRESH_BUTTON
    if not receivedAt then return title end
    return title .. AGE_COLOR .. " · " .. Controls.Age(Window.Elapsed()) .. "|r"
end

function Window.UpdateRefresh()
    if not f then return end
    local b = f.refresh
    b:SetLabel(Window.RefreshLabel())
    local outdated = receivedAt ~= nil and Window.Outdated()
    b.outdated = outdated
    b:SetOn(outdated)
    b.glow:SetShown(outdated)
    local failed = status == "failed" or status == "unavailable"
    if failed then Controls.Color(b.label, Controls.RED) end
    local note = failed and receivedAt and L.STALE_RESULTS or ""
    if f.header.note:GetText() ~= note then
        f.header.note:SetText(note)
        ns.Header.Layout(f.header, f.layoutWidth)
    end
    if failed then Controls.Color(f.header.note, Controls.RED) end
end

local function savePosition()
    local x, y = ns.Position.Read(f, "TOP")
    if x then Settings.SetMany({ point = "TOP", relPoint = "TOP", x = x, y = y }) end
end

-- The quest log's header: grip, title, and from the right close, options,
-- lock.
local function createHeader()
    local Header = ns.Header
    local h = Header.Create(f, { movable = function() return true end })
    h.title:SetText(L.WINDOW_TITLE)
    h.close = Header.CloseButton(h, function() return L.TIP_CLOSE end, function() Window.Hide() end)
    h.options = Header.Button(h, "Gear", function() return L.TIP_OPTIONS end, function() ns.Options.Toggle() end)
    h.lock = Header.Button(h, "Lock", function() return S("locked") and L.TIP_UNLOCK_WINDOW or L.TIP_LOCK_WINDOW end,
        function() ns.ToggleLock() end, function() return not S("locked") end)
    h.lock.activeColor = Controls.ACCENT
    -- Dragging the header always moves the window; the lock only stops resizing.
    h:SetScript("OnMouseDown", function(_, mouse)
        if mouse == "LeftButton" then
            f:StartMoving()
            f.moving = true
        end
    end)
    h:SetScript("OnMouseUp", function()
        if not f.moving then return end
        f:StopMovingOrSizing()
        f.moving = nil
        if f.SetUserPlaced then f:SetUserPlaced(false) end
        savePosition()
    end)
end

local resizeSpec   -- below with moving and resizing; layout() sets its ranges

-- Look and layout --------------------------------------------------------------------------------

-- x / y are UIParent units: the frame's own offsets are scaled.
local function place(point, relPoint, x, y)
    local scale = S("scale") / 100
    f:SetScale(scale)
    f:ClearAllPoints()
    f:SetPoint(point, UIParent, relPoint, x / scale, y / scale)
end

-- The window's look on a frame with .bg, .clip and a header glow (the
-- detail panel wears it too).
function Window.ApplyLook(frame, width, height)
    Media.ApplyBackground(frame.bg, S("bgMode"), S("bgColor"), S("bgAlpha") / 100, S("bgTexture"))
    local radius = ns.Corners.Clamp(S("cornerRadius"), width, height)
    ns.Corners.Fit(frame.clip, frame, radius, { frame.bg, frame.header.shine })
    -- A theme's backdrop frames the window: the ring goes round it.
    local box, ringRadius = ns.ThemeArt.Style(frame, radius)
    ns.Border.Draw(frame, box, {
        style = S("borderStyle"), size = S("borderSize"), color = ns.Themes.RingColor(), radius = ringRadius,
        shadow = S("shadowEnabled"), shadowSize = S("shadowSize"), shadowAlpha = S("shadowAlpha") / 100,
    })
end

-- Places the parts for the current layout (the listing's height changes).
function Window.Arrange()
    if not f then return end
    Layouts.Arrange(f, f.layoutWidth or Layouts.Width(), f.layoutHeight or Layouts.Height(), HEADER_H)
end

local LINE = { 0.16, 0.16, 0.16, 1 }   -- the dividers' grey (a theme may have its own)

local function layout(width, height)
    f.layoutWidth, f.layoutHeight = width, height
    Controls.SearchAccent = Layouts.Fieldbook() and ns.Fieldbook.Accent() or nil
    Controls.ApplySizes()   -- button / chip heights and text size from the settings
    f:SetSize(width, height)
    Controls.Restyle(f.header.title)
    f.header.title:SetText(L.WINDOW_TITLE)
    for _, grip in pairs(f.grips) do grip:SetShown(not S("locked")) end
    Window.ApplyLook(f, width, height)
    local line = ns.Themes.DividerColor(LINE)
    for _, t in ipairs({ f.divider, f.columnLine, f.rule }) do t:SetColorTexture(line[1], line[2], line[3], line[4]) end
    resizeSpec.widthRange, resizeSpec.heightRange = Layouts.Ranges()
    local mode = Layouts.Current()
    local switched = f.mode ~= nil and f.mode ~= mode
    if switched then Layouts.ClosePopup(f) end
    f.mode = mode
    ns.Detail.Layout(height)
    Window.UpdateHeader()
    Window.Arrange()
    if switched then ns.Detail.Rehost() end
end

-- Everything again from the settings (no search).
function Window.Refresh()
    if not f then return end
    place(S("point"), S("relPoint"), S("x"), S("y"))
    layout(Layouts.Width(), Layouts.Height())
    ns.Side.Refresh()
    ns.ListingPanel.Refresh()
    Window.Rebuild()
    ns.Detail.Refresh()
end

-- Called when the checked activities or my listing changed.
function Window.ListingChanged()
    ns.ListingPanel.Refresh()
    Window.Arrange()
    paintVisible()
end

-- The clock: ages, the remaining time and the expiry warning. Never searches.
function Window.Tick()
    if not f then return end
    if status == "searching" and not Finder.IsSearching() then
        status = "failed"
        Window.RenderList()
    end
    Window.UpdateRefresh()
    ns.Listing.Tick()
    ns.Undo.Tick()
    ns.ListingPanel.UpdateClock()
    if f.folded or Layouts.Fieldbook() then Layouts.UpdateSummary(f) end
    local elapsed = Window.Elapsed()
    for _, row in ipairs(f.pool.used) do
        if row.entry then Rows.SetAge(row, row.entry, elapsed) end
    end
end

-- Moving and resizing (the size settings are the layout's) ------------------------------

resizeSpec = {
    locked = function() return S("locked") end,
    width = function() return Layouts.Width() end,
    height = function() return Layouts.Height() end,
    widthRange = Settings.RANGES.width,
    heightRange = Settings.RANGES.height,
    live = function(_, r)
        place("TOP", "TOP", r.x * r.scale, r.y * r.scale)
        layout(r.width, r.height)
        Window.RenderList()
    end,
    commit = function(_, r)
        local wKey, hKey = Layouts.SizeKeys()
        Settings.SetMany({ [wKey] = r.width, [hKey] = r.height, point = "TOP", relPoint = "TOP",
            x = math.floor(r.x * r.scale + 0.5), y = math.floor(r.y * r.scale + 0.5) })
    end,
    done = function() Window.Refresh() end,
}

-- Building ---------------------------------------------------------------------------------------------

local function create()
    f = CreateFrame("Frame", NAME, UIParent)
    f:SetFrameStrata("MEDIUM")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    if f.SetDontSavePosition then f:SetDontSavePosition(true) end
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    f.clip = {}
    createHeader()
    -- The parts, all children of the window; Layouts.lua places them.
    f.side = ns.Side.Create(f)
    f.divider = f:CreateTexture(nil, "ARTWORK")
    f.divider:SetWidth(1)
    f.columnLine = f:CreateTexture(nil, "ARTWORK")
    f.columnLine:SetWidth(1)
    f.listing = ns.ListingPanel.Create(f)
    f.rule = f:CreateTexture(nil, "ARTWORK")
    f.rule:SetHeight(1)
    f.filters = createFilters(f)
    f.detail = ns.Detail.CreateEmbedded(f)
    f.column = ns.Column.Create(f)
    Layouts.Create(f)
    f.list = Controls.Scroll(f)
    f.inline = ns.Detail.CreateInline(f.list.child)
    f.list.empty = Controls.Text(f.list, "comment")
    f.list.empty:SetPoint("TOPLEFT", 4, -6)
    f.pool = Rows.NewPool(f.list.child)
    f.list:SetScript("OnVerticalScroll", paintVisible)
    f.undo = ns.Undo.Create(f.list)
    ns.Resize.Attach(f, resizeSpec)
    local acc = 0
    f:SetScript("OnUpdate", function(_, elapsed)
        local glow = f.refresh.glow
        if glow:IsShown() then glow:SetAlpha(0.45 + 0.4 * math.sin(GetTime() * 5)) end
        if rosterDirty or next(changedIDs) then
            batchAge = batchAge + (elapsed or 0)
            if batchAge >= BATCH_INTERVAL then Window.Rebuild() end
        end
        acc = acc + (elapsed or 0)
        if acc < TICK then return end
        acc = 0
        Window.Tick()
    end)
    f:SetScript("OnHide", function()
        ns.Menu.CloseOwn()
        Layouts.ClosePopup(f)
        ns.Detail.Close()
        ns.Undo.Clear()
        -- A row's OnLeave cannot be relied on when the window hides under the
        -- cursor. Only our own: the key may be pressed over an action button.
        if RegionUtil.IsDescendantOfOrSame(GameTooltip:GetOwner(), f) then GameTooltip:Hide() end
        if f.moving then
            f:StopMovingOrSizing()
            f.moving = nil
        end
    end)
    f:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, NAME) end
end

-- Public -------------------------------------------------------------------------------------------------

function Window.IsShown() return f ~= nil and f:IsShown() end

-- The window, made and laid out if need be, without opening it.
function Window.Prepare()
    if f then return f end
    create()
    if next(checked) == nil then Window.ResetChecked() end
    Window.Refresh()
    return f
end

-- Opens the window. From a click or a key press only: it searches.
-- search: "adopt" (Blizzard searches in this click) or false (no search:
-- opened from an event) instead of searching.
function Window.Show(search)
    if not f then create() end
    if next(checked) == nil then Window.ResetChecked() end
    f:Show()
    Window.Refresh()
    if search == "adopt" then
        Window.AdoptSearch()
    elseif search ~= false then
        startSearch()
    end
end

function Window.Hide()
    ns.Detail.Close()
    if f then f:Hide() end
end

function Window.Toggle()
    if Window.IsShown() then Window.Hide() else Window.Show() end
end

-- Events (never search) -------------------------------------------------------------------------------------

Finder.On("RESULTS", onResults)
Finder.On("RESULT_UPDATED", onResultUpdated)
Finder.On("FAILED", function()
    status = "failed"
    if Window.IsShown() then
        Window.UpdateHeader()
        Window.RenderList()
    end
end)
local function listingEvent()
    if not Window.IsShown() then return end
    ns.Side.Refresh()
    Window.ListingChanged()
end
Finder.On("ACTIVE_ENTRY", listingEvent)
-- The Comment button greys out in combat and comes back after it.
ns.On("PLAYER_REGEN_DISABLED", function() if f then Window.ListingChanged() end end)
ns.On("PLAYER_REGEN_ENABLED", function() if f then Window.ListingChanged() end end)
Finder.On("EXPIRED", listingEvent)
Finder.On("AVAILABILITY", function()
    if not Window.IsShown() then return end
    ns.Side.Refresh()
    if Layouts.Fieldbook() then Window.Arrange(); paintVisible() end
end)
local function rosterChanged()
    if Window.IsShown() then rosterDirty = true end
end
ns.On("GROUP_ROSTER_UPDATE", rosterChanged)
ns.On("PLAYER_ROLES_ASSIGNED", rosterChanged)

Settings.OnChange(function()
    if Window.IsShown() then Window.Refresh() end
end)
ns.Locale.OnChange(function()
    if Window.IsShown() then Window.Refresh() end
end)
