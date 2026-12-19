local ADDON, ns = ...
local L, Settings, Controls = ns.L, ns.Settings, ns.Controls
local S = Settings.Get

-- Where the window's parts sit. The parts are the same in every layout and
-- built once by Window.lua (all children of the window, never reparented):
-- the activity list (Side.lua), my listing (ListingPanel.lua), the filter
-- chips, the result list (Rows.lua), the group details (Detail.lua) and
-- the leader line (Column.lua). A layout only places them:
--
--   FIELDBOOK  category tabs, inline group details and a listing footer.
--   SIDEBAR  the activity list as a column on the left; listing, filters
--            and list on the right; details float beside the window.
--   DETAILS  an activity button at the top opens the activity list in a
--            popup; listing, filters and list below; while a group is open
--            a column on the right shows its details (the list gives up the
--            room, the window keeps its width).
--
-- In every layout, while I lead a group, a line above the filters lists
-- the solo players who fit a missing role (Column.lua).
--
-- Each layout has its own size settings, so switching keeps every size.
local Layouts = {}
ns.Layouts = Layouts

Layouts.ORDER = { "FIELDBOOK", "SIDEBAR", "DETAILS" }
local SIZE_KEYS = {
    FIELDBOOK = { "bookWidth", "bookHeight" },
    SIDEBAR = { "width", "height" },
    DETAILS = { "detailsWidth", "detailsHeight" },
}
-- Layouts that are gone and what replaces them (a saved or imported value).
Layouts.RENAMED = { STACKED = "DETAILS" }
Layouts.COLUMN_W = 300     -- the DETAILS layout's right column
local PAD, GAP = 8, 6
local POPUP_W, POPUP_H = 250, 380
local POPUP_HEADER = ns.Header.HEIGHT
local POPUP_NAME = "ForeverGroupFinderActivities"

function Layouts.Current()
    local mode = S("layout")
    if Layouts.RENAMED[mode] then
        -- A profile saved with a layout that is gone: store its successor.
        Settings.Set("layout", Layouts.RENAMED[mode])
        mode = S("layout")
    end
    return SIZE_KEYS[mode] and mode or Settings.DEFAULTS.layout
end

function Layouts.Fieldbook() return Layouts.Current() == "FIELDBOOK" end
function Layouts.EmbedsDetail() return Layouts.Current() == "DETAILS" end

-- The width and height settings of a layout (the current one by default).
function Layouts.SizeKeys(mode)
    local keys = SIZE_KEYS[mode or Layouts.Current()]
    return keys[1], keys[2]
end

function Layouts.Width() return S((Layouts.SizeKeys())) end
function Layouts.Height() return S(select(2, Layouts.SizeKeys())) end

function Layouts.Ranges()
    local w, h = Layouts.SizeKeys()
    return Settings.RANGES[w], Settings.RANGES[h]
end

-- The activity button and its popup (DETAILS) -----------------------------------------

function Layouts.PopupShown(f)
    return f.popup ~= nil and f.popup:IsShown()
end

-- "Dungeons (2)": the category and how many activities are ticked.
function Layouts.ActivityLabel()
    if Layouts.Fieldbook() then
        local ids = ns.Window.CheckedList()
        return #ids > 0 and ns.Rows.ActivityText(ids) or L.BOOK_PICK
    end
    local name = ns.Side.CategoryName(S("category"))
    local n = #ns.Window.CheckedList()
    if n > 0 then return L.ACTIVITY_BUTTON:format(name, n) end
    return name
end

local function updateButton(f)
    local b = f.activity
    b:SetLabel(Layouts.ActivityLabel())
    b:SetOn(Layouts.PopupShown(f))
    if not Layouts.Fieldbook() then b:SetWidth(math.floor(b.label:GetStringWidth() + 32)) end
end

-- The activity list in the popup: above the window's other parts.
local function placeSideInPopup(f, height)
    local popup, side = f.popup, f.side
    local h = math.max(160, math.min(POPUP_H, height - 60))
    -- Wide enough for every category radio on one line (capped to the screen).
    local w = math.min(math.max(POPUP_W, ns.Side.CategoriesWidth()), math.max(POPUP_W, UIParent:GetWidth() - 40))
    if Layouts.Fieldbook() then
        w = math.min(420, f:GetWidth() - 2 * PAD)
        h = math.max(160, math.min(h, height - POPUP_HEADER - 94))
    end
    popup.width = w
    popup:SetSize(w, h)
    popup:ClearAllPoints()
    popup:SetPoint("TOPLEFT", f.activity, "BOTTOMLEFT", 0, -4)
    ns.Window.ApplyLook(popup, w, h)
    popup.header.title:SetText(Layouts.Fieldbook() and ns.Side.CategoryName(S("category")) or L.ACTIVITIES)
    ns.Header.Layout(popup.header, w)
    side:SetFrameStrata("DIALOG")
    side:SetFrameLevel(popup:GetFrameLevel() + 5)
    side:ClearAllPoints()
    side:SetPoint("TOPLEFT", popup, "TOPLEFT", 0, -POPUP_HEADER)
    side:SetPoint("BOTTOMRIGHT", popup, "BOTTOMRIGHT", 0, 0)
    ns.Side.SetSize(w, h - POPUP_HEADER)
    side:SetShown(popup:IsShown())
end

function Layouts.OpenPopup(f)
    if Layouts.Current() == "SIDEBAR" then return end
    f.popup:Show()
    placeSideInPopup(f, f:GetHeight())
    ns.Side.Refresh()
    updateButton(f)
end

function Layouts.ClosePopup(f)
    if not f.popup then return end
    f.popup:Hide()
    if Layouts.Current() ~= "SIDEBAR" then f.side:Hide() end
    updateButton(f)
end

function Layouts.TogglePopup(f)
    if Layouts.PopupShown(f) then Layouts.ClosePopup(f) else Layouts.OpenPopup(f) end
end

local QUEUE_KEYS = { "tank", "healer", "dps", "any" }

local function createQueuePicker(f)
    local q = CreateFrame("Frame", nil, f)
    q.label = Controls.Text(q, "small")
    q.label.sizeKey = "buttonTextSize"
    for _, key in ipairs(QUEUE_KEYS) do
        local roleID = ns.Roles.ID[key]
        local b = Controls.Chip(q, {
            iconTexture = roleID and ns.Rows.RoleTexture(roleID),
            onClick = function() ns.ListingPanel.ChooseRole(key) end,
            tip = function() return key == "any" and L.TIP_QUEUE_ANY or L.TIP_QUEUE_AS end,
        })
        b:RegisterForClicks("LeftButtonUp")
        b.mark = Controls.RadioMark(b, 11)
        b.mark:SetPoint("LEFT", 4, 0)
        q[key] = b
    end
    return q
end

function Layouts.Create(f)
    f.queue = createQueuePicker(f)
    ns.Fieldbook.Create(f)
    f.activity = Controls.Button(f, { text = "", icon = "ChevronDown",
        onClick = function() Layouts.TogglePopup(f) end, tip = function() return L.TIP_ACTIVITY_BUTTON end })
    local tips = { ALL = "TIP_VIEW_ALL", GROUP = "TIP_VIEW_GROUP", PLAYER = "TIP_VIEW_PLAYER" }
    f.views = {}
    for _, key in ipairs({ "ALL", "GROUP", "PLAYER" }) do
        f.views[key] = Controls.Chip(f, { onClick = function() ns.Window.SetView(key) end,
            tip = function() return L[tips[key]] end })
    end
    f.safe = Controls.CheckLabel(f, { onClick = function()
        Settings.Set("hideLowRatings", not S("hideLowRatings"))
    end, tip = function() return L.TIP_LOW end })
    f.fold = Controls.Chip(f, { onClick = function()
        f.foldListing = not f.folded
        ns.Window.Arrange()
        ns.Window.RenderList()
    end, tip = function() return L.TIP_LISTING_TOGGLE end })
    f.summary = Controls.Text(f, "small")
    f.summary:SetWordWrap(true)
    f.summary:SetMaxLines(2)
    local popup = CreateFrame("Frame", POPUP_NAME, f)
    popup:SetFrameStrata("DIALOG")
    popup:EnableMouse(true)
    popup.bg = popup:CreateTexture(nil, "BACKGROUND")
    popup.bg:SetAllPoints()
    popup.clip = {}
    local h = ns.Header.Create(popup)
    h.close = ns.Header.CloseButton(h, function() return L.TIP_CLOSE end, function() Layouts.ClosePopup(f) end)
    popup:Hide()
    f.popup = popup
end

-- Arranging -------------------------------------------------------------------------------------

-- A part from the window's left edge (x) and top (y), w wide.
local function at(part, f, x, y, w, h)
    part:ClearAllPoints()
    part:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
    if w then part:SetWidth(w) end
    if h then part:SetHeight(h) end
    part:Show()
end

local function hline(t, f, x, y, w)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
    t:SetSize(w, 1)
    t:Show()
end

local function vline(t, f, x, top)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", f, "TOPLEFT", x, -top)
    t:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", x, 0)
    t:Show()
end

-- The DETAILS column, only while a group is open: the details from the
-- header down to the bottom; their buttons sit at its foot.
local function placeColumn(f, width, height, top)
    local cw = Layouts.COLUMN_W
    local cx = width - cw
    vline(f.columnLine, f, cx - 1, top)
    at(f.detail, f, cx, top + PAD, cw, height - top - PAD)
    ns.Detail.LayoutEmbedded(cw, height - top - PAD)
end

-- True while the DETAILS layout shows its column (a group is open).
function Layouts.ColumnShown()
    return Layouts.Current() == "DETAILS" and ns.Detail.Row() ~= nil
end

-- Keep my solo listing choices separate from the player search filter.
local function queueRow(f, x, y, width, noFold)
    local q = f.queue
    local allowed, selected, any = ns.Roles.Allowed(), ns.Roles.Selected(), ns.Roles.IsAny()
    local h = math.max(Controls.ChipHeight(), S("buttonTextSize") + 4)
    Controls.Restyle(q.label, Controls.TEXT)
    q.label:SetText(L.QUEUE_AS)
    at(q.label, q, 0, 0, nil, h)
    local offset, top = math.ceil(q.label:GetStringWidth()) + 7, 0
    for _, key in ipairs(QUEUE_KEYS) do
        local b = q[key]
        b:SetShown(key == "any" or allowed[key])
        if b:IsShown() then
            b:SetLabel(key == "any" and L.QUEUE_ANY or L[ns.Roles.LABEL[key]])
            b:SetOn((key == "any" and any) or (not any and selected[key]))
            b.mark:SetChecked(b.on)
            local icon = b.icon and math.min(18, h - 4) or 0
            if b.icon then b.icon:SetSize(icon, icon) end
            b.label:ClearAllPoints()
            b.label:SetPoint("LEFT", b, "LEFT", 18 + icon + (b.icon and 2 or 0), 0)
            local w = math.ceil(b.label:GetStringWidth()) + icon + (b.icon and 25 or 23)
            if offset + w > width then top, offset = top + h + 3, 0 end
            at(b, q, offset, top, w, h)
            offset = offset + w + 4
        end
    end
    at(q, f, x, y, width, top + h)
    if noFold then return y + top + h end
    if offset + f.fold:GetWidth() > width then top = top + h + 3 end
    at(f.fold, f, x + width - f.fold:GetWidth(), y + top + math.floor((h - f.fold:GetHeight()) / 2))
    return y + top + h + GAP
end

-- Search modes and personal rating filter stay visible with the form folded.
local function toolbar(f, x, y, width, folded)
    local W = ns.Window
    local controls = {}
    if Layouts.EmbedsDetail() then controls[1] = f.activity end
    for _, key in ipairs({ "ALL", "GROUP", "PLAYER" }) do
        local button = f.views[key]
        local label = L["VIEW_" .. key]
        if key ~= "ALL" and width >= 550 and W.View() == "ALL" then
            local rows = key == "GROUP" and W.Built().groups or W.Built().players
            label = label .. " (" .. #rows .. ")"
        end
        button:SetLabel(label)
        button:SetOn(key == W.View())
        button:Fit()
        controls[#controls + 1] = button
    end
    if W.View() == "ALL" and S("showPlayers") then
        local filter = W.RoleFilter()
        local picker = f.filters.chips.role
        picker:SetLabel(filter and L.PLAYER_ROLE_CHOICE:format(L[ns.Roles.LABEL[filter]]) or L.PLAYER_FILTER)
        picker:SetOn(filter ~= nil)
        picker:Fit()
        controls[#controls + 1] = picker
    end
    local count = W.LowCount()
    f.safe:SetLabel(L.HIDE_LOW .. (count > 0 and (" (" .. count .. ")") or ""))
    f.safe:SetChecked(S("hideLowRatings"))
    f.safe:Fit()
    controls[#controls + 1] = f.safe
    local showQueue = folded and W.View() ~= "PLAYER" and not (IsInGroup and IsInGroup())
    local create = folded and f.listing.pill.kind == "NONE"
    f.fold:SetLabel((folded and "+ " or "– ") .. (create and L.CREATE_LISTING or L.MY_LISTING))
    f.fold:SetOn(not folded)
    f.fold:Fit()
    if not showQueue then controls[#controls + 1] = f.fold end
    local offset, lineH = 0, math.max(Controls.ButtonHeight(), Controls.ChipHeight())
    for _, item in ipairs(controls) do
        local w = item:GetWidth()
        if offset > 0 and offset + w > width then y, offset = y + lineH + 3, 0 end
        local left = item == f.fold and width - w or offset
        at(item, f, x + left, y + math.floor((lineH - item:GetHeight()) / 2))
        offset = offset + w + (item == f.views.PLAYER and 12 or 5)
    end
    f.folded = folded
    if showQueue then return queueRow(f, x, y + lineH + 3, width) end
    f.queue:Hide()
    return y + lineH + GAP
end

function Layouts.UpdateSummary(f)
    if Layouts.Fieldbook() then return ns.Fieldbook.Summary(f) end
    if not f.folded then f.summary:Hide(); return end
    local p = f.listing
    local fields = {}
    if ns.ListingPanel.Warning() then fields[#fields+1] = L.EXPIRY_WARNING end
    if p.pill.kind ~= "NONE" then fields[#fields+1] = p.status:GetText() end
    local target = ns.Window.CheckedList()
    local inSide = Layouts.Current() == "SIDEBAR" and ns.Window.View() == "ALL"
    if #target > 0 and (not inSide or #fields > 0) then fields[#fields+1] = ns.Rows.ActivityText(target)
    elseif ns.Window.View() == "PLAYER" then fields[#fields+1] = L.PICK_TARGET end
    local missing = ns.ListingPanel.LeaderText()
    local text = table.concat(fields, "   ·   ")
    if missing then
        local sep = #fields == 0 and "" or "   ·   "
        if #fields > 0 and f.listWidth and f.listWidth < 450 then sep = "\n" end
        text = text .. sep .. missing
    end
    f.summary:SetText(text)
    Controls.Restyle(f.summary, Controls.GOLD)
    f.summary:SetShown(text ~= "")
end

-- Places every part for the window's size; f.listWidth is the list's
-- inner width (rows are laid out for it).
function Layouts.Arrange(f, width, height, top)
    local mode = Layouts.Current()
    local book = mode == "FIELDBOOK"
    f.book:SetShown(book)
    if book then
        f.divider:Hide()
        f.columnLine:Hide()
        f.detail:Hide()
        updateButton(f)
        ns.Fieldbook.Arrange(f, width, height, top, queueRow)
        placeSideInPopup(f, f:GetHeight())
        return
    end
    f.filters:Show()
    f.fold.solid, f.fold.label.onSolid = nil, nil
    Controls.Resize(f.fold)
    f.summary:SetJustifyH("LEFT")
    f.summary:SetHeight(0)
    f.activity.label.styleName, f.activity.label.sizeKey = "small", "buttonTextSize"
    f.activity.label:SetWidth(0)
    Controls.Resize(f.activity)
    local x0, areaW = 0, width
    if mode == "SIDEBAR" then
        local sw = S("sideWidth")
        f.popup:Hide()
        f.side:SetFrameStrata(f:GetFrameStrata() or "MEDIUM")
        f.side:SetFrameLevel(f:GetFrameLevel() + 1)
        f.side:ClearAllPoints()
        f.side:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -top)
        f.side:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
        ns.Side.SetSize(sw, height - top)
        f.side:Show()
        vline(f.divider, f, sw, top)
        x0, areaW = sw + 1, width - sw - 1
    else
        f.divider:Hide()
    end
    -- The details column takes its room from the list, not from the window.
    if Layouts.ColumnShown() then
        areaW = width - Layouts.COLUMN_W - 1
        placeColumn(f, width, height, top)
    else
        f.columnLine:Hide()
        f.detail:Hide()
    end
    local inner = areaW - 2 * PAD
    f.listWidth = inner
    ns.ThemeArt.Watermark(f, x0, areaW)   -- a theme's filigree low under the list
    local y = top + PAD
    if mode == "SIDEBAR" then
        f.activity:Hide()
    else
        updateButton(f)
        placeSideInPopup(f, height)
    end
    local listingH = ns.ListingPanel.Layout(inner)
    local leaderH = ns.Column.Layout(inner)
    f.filters:SetWidth(inner)
    -- Browsing starts with the form folded, even on wide screens. An
    -- expiry warning can surface the extend action until the user folds it.
    local fold = f.foldListing
    if fold == nil then fold = not ns.ListingPanel.Warning() end
    y = toolbar(f, x0 + PAD, y, inner, fold)
    local filterH = ns.Window.LayoutFilters()
    local rowH = S("rowHeight")
    if ns.Window.View() == "PLAYER" or (ns.Window.View() == "ALL" and S("showPlayers")) then
        rowH = math.max(rowH, ns.Rows.PlayerHeight(inner))
    end
    local reserve = 18 + 3 * rowH
    Layouts.UpdateSummary(f)
    if fold then
        f.listing:Hide()
        if f.summary:IsShown() then
            at(f.summary, f, x0 + PAD, y, inner)
            y = y + math.max(16, f.summary:GetStringHeight() + 3) + GAP
        end
    else
        at(f.listing, f, x0 + PAD, y, inner, listingH)
        y = y + listingH + GAP
    end
    hline(f.rule, f, x0, y, areaW)
    y = y + GAP
    if leaderH > 0 then
        at(f.column, f, x0 + PAD, y, inner, leaderH)
        y = y + leaderH + GAP
    else
        f.column:Hide()
    end
    at(f.filters, f, x0 + PAD, y, inner)
    y = y + filterH + GAP
    -- Preserve the preferred height. Grow only while a wrapped form or
    -- larger controls would otherwise squeeze the results out of the window.
    local actual = math.max(height, y + PAD + reserve)
    if f:GetHeight() ~= actual then
        f:SetHeight(actual)
        ns.Window.ApplyLook(f, width, actual)
    end
    if actual ~= height then
        if mode == "SIDEBAR" then
            ns.Side.SetSize(S("sideWidth"), actual - top)
            ns.Detail.Layout(actual)
        elseif Layouts.ColumnShown() then
            placeColumn(f, width, actual, top)
        end
    end
    height = actual
    f.list:ClearAllPoints()
    f.list:SetPoint("TOPLEFT", f, "TOPLEFT", x0 + PAD, -y)
    f.list:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -(width - x0 - areaW + PAD), PAD)
    f.list.viewHeight = math.max(0, height - y - PAD)
end
