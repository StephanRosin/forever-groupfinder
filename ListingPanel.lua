local ADDON, ns = ...
local L, Settings, Controls, Activities, Listing = ns.L, ns.Settings, ns.Controls, ns.Activities, ns.Listing
local S = Settings.Get

-- "My listing" (positioned by the active layout), as a table of
-- dim labels and values: Status (a pill: Not listed / Listed · 27 min /
-- Changed – click Update), Roles (a large icon per role my class can play,
-- ns.Roles, and the "Only groups with room for me" check box), For (the
-- ticked activities as read-only chips), Comment (read-only; "Comment..."
-- and a compact "Edit" opens Blizzard's listing tab for players with an
-- authenticator); the one gold Post / Update / Remove button sits right
-- after the status pill. Below: the
-- expiry warning with "Extend" and the leader line ("Missing: ...").
--
-- Posting needs a click: Post, Extend and Remove run from OnClick
-- handlers only.
local Panel = {}
ns.ListingPanel = Panel

local GAP = 4
local EDIT_ICON = "Interface\\Buttons\\UI-GuildButton-PublicNote-Up"   -- a pencil and note
local PILL_PAD = 6   -- the status pill's sides
local ROLE_SIZE = 28              -- a role icon toggle
local LABEL_MIN, LABEL_MAX, COL_GAP = 44, 96, 8   -- the label column
local BUTTON_GAP = 4
local p
local warning = false      -- the expiry warning is showing

-- State -------------------------------------------------------------------------------------

-- My selected roles (ns.Roles), the same everywhere.
function Panel.Roles() return ns.Roles.Selected() end

function Panel.Warning() return warning end
function Panel.Frame() return p end

local function solo()
    return not (IsInGroup and IsInGroup())
end

-- { TANK = n, HEALER = n, DAMAGER = n } still missing while I lead a
-- group (for the first ticked activity, else my listing's); nil otherwise.
function Panel.LeaderMissing()
    if not (UnitIsGroupLeader and UnitIsGroupLeader("player")) then return nil end
    local ids = ns.Window.CheckedList()
    local id = ids[1]
    if not id then   -- plain: an id from our own list
        local entry = ns.Finder.ActiveEntry()
        id = entry and entry.activityIDs[1]   -- plain: Finder converted the entry
    end
    if not id then return nil end   -- plain: an id from our own list
    local missing = Listing.Missing(id)
    local info = Activities.Info(id)
    -- Battlegrounds and outdoor groups don't use dungeon or raid quotas.
    if missing and info and (info.categoryID == 116 or info.categoryID == 118 or info.categoryID == 120) then
        missing.TANK, missing.HEALER, missing.DAMAGER = 0, 0, 0
        missing.openOnly = true
    end
    return missing
end

-- "Missing: 1 Healer, 2 Damage" while I lead a group; nil otherwise.
function Panel.LeaderText()
    local missing = Panel.LeaderMissing()
    if not missing then return nil end
    if missing.open == 0 then return L.LEADER_COMPLETE end
    if missing.openOnly then return L.OPEN_SPOTS:format(missing.open) end
    if missing.unknown > 0 then return L.UNASSIGNED:format(missing.open, missing.unknown) end
    if missing.TANK + missing.HEALER + missing.DAMAGER > missing.open then return L.OPEN_SPOTS:format(missing.open) end
    local parts = {}
    for _, role in ipairs({ "TANK", "HEALER", "DAMAGER" }) do
        local n = missing[role]
        if n and n > 0 then parts[#parts + 1] = L.MISSING_ROLE:format(n, L["ROLE_" .. role]) end
    end
    if #parts == 0 then return L.LEADER_COMPLETE end
    -- Only offer role shortcuts when the actual vacancies are known.
    return L.LEADER_MISSING:format(table.concat(parts, ", ")), missing
end

-- Click paths --------------------------------------------------------------------------------

-- On reload we may have a listing without a local copy of its posted
-- roles. Keep a baseline before editing so the action becomes Update.
function Panel.ChooseRole(key, toggle)
    if solo() and not Listing.roles and ns.Finder.ActiveEntry() then
        Listing.roles = ns.Finder.CurrentRoles() or Panel.Roles()
    end
    if toggle and not ns.Roles.IsAny() then
        ns.Roles.Toggle(key)
    else
        ns.Roles.Choose(key)
    end
    ns.Window.Rebuild()  -- includes the listing, room filter and results
end

local function sameActivities(a, b)
    local set = {}
    for _, id in ipairs(a) do set[id] = true end
    local n = 0
    for _, id in ipairs(b) do
        if not set[id] then return false end
        n = n + 1
    end
    return n == #a
end

-- My ticked activities or roles differ from the active listing.
function Panel.Changed()
    local state = Listing.State()
    if not state.active then return false end
    local ids = ns.Window.CheckedList()
    if not sameActivities(ids, state.activityIDs) then return true end
    if solo() then
        local posted = Listing.roles or ns.Finder.CurrentRoles()
        if posted and not ns.Roles.Same(Panel.Roles(), posted) then return true end
    end
    if ns.Playstyle.Required() then
        local entry = ns.Finder.ActiveEntry()
        local listed = entry and entry.generalPlaystyle   -- plain: Finder converted the entry
        if listed ~= ns.Playstyle.Selected() then return true end
    end
    return false
end

-- The playstyle to post: mine when the category asks for one.
local function playstyle()
    return ns.Playstyle.Required() and ns.Playstyle.Selected() or nil
end

function Panel.SetPlaystyle(v)
    ns.Playstyle.Set(v)
    ns.Window.ListingChanged()
end

-- The one listing button: Post without a listing, Update when something
-- changed, Remove when nothing did. A right click always removes.
function Panel.Action(mouse)
    local state = Listing.State()
    if not state.active then return Panel.Post() end
    if mouse == "RightButton" or not Panel.Changed() then
        Panel.Remove()
        return true
    end
    return Panel.Post()
end

function Panel.Post()
    local ids = ns.Window.CheckedList()
    local ok = Listing.Post(ids, solo() and Panel.Roles() or nil, playstyle())
    if ok then warning = false else ns.Print(L.POST_FAILED) end
    ns.Window.ListingChanged()
    return ok
end

function Panel.Extend()
    local state = Listing.State()
    if not state.active then return false end
    local ok = Listing.Post(state.activityIDs, solo() and Listing.roles or nil, playstyle())
    if ok then warning = false else ns.Print(L.POST_FAILED) end
    ns.Window.ListingChanged()
    return ok
end

function Panel.Remove()
    Listing.Remove()
    warning = false
    ns.Window.ListingChanged()
end

-- Blizzard's listing tab, where the comment is written (authenticator only).
function Panel.OpenComment()
    if InCombatLockdown() then return "UNAVAILABLE" end
    local result = Listing.OpenCommentEditor()
    ns.Window.ListingChanged()
    return result
end

-- Display --------------------------------------------------------------------------------------

local PILL = {   -- the status pill: text colour, fill
    NONE = { Controls.DIM, { 0.35, 0.35, 0.35, 0.25 } },
    LISTED = { Controls.GREEN, { 0.25, 0.75, 0.37, 0.18 } },
    CHANGED = { Controls.GOLD, { 1, 0.83, 0.35, 0.18 } },
}

-- "Not listed" / "Listed · 27 min" / "Changed – click Update", and its look.
local function pillState(state, mode)
    if not state.active then return "NONE", L.LISTING_NONE end
    if mode == "UPDATE" then return "CHANGED", L.LISTING_CHANGED end
    local left = Controls.Age(state.remaining)
    if left then return "LISTED", L.LISTING_ACTIVE:format(left) end
    return "LISTED", L.LISTING_ACTIVE_NO_TIME
end

-- The widest text the pill can show in this language and font, so its
-- width (and the main button after it) does not jump between states.
local function pillWidth()
    local widest = 0
    for _, text in ipairs({ L.LISTING_NONE, L.LISTING_CHANGED, L.LISTING_ACTIVE_NO_TIME,
        L.LISTING_ACTIVE:format(Controls.Age(59 * 60)), L.LISTING_ACTIVE:format(Controls.Age(59)) }) do
        p.status:SetText(text)
        widest = math.max(widest, p.status:GetStringWidth())
    end
    return math.floor(widest + PILL_PAD * 2 + 0.5)
end

local function paintPill(kind, text)
    local look = PILL[kind]
    p.pill.bg:SetColorTexture(look[2][1], look[2][2], look[2][3], look[2][4])
    Controls.PaintOutline(p.pill.edges, { look[1][1], look[1][2], look[1][3], 0.6 })
    -- As tall as the buttons, with their text size (it shares a line with
    -- the main button); as wide as its widest text, the text centred.
    Controls.Restyle(p.status, look[1])
    p.pill:SetSize(pillWidth(), Controls.ButtonHeight())
    p.status:SetText(text)
    p.pill.kind = kind
end

function Panel.UpdateClock()
    if not p then return end
    paintPill(pillState(Listing.State(), p.post.mode))
end

local function chip(i)
    local c = p.chips[i]
    if c then return c end
    -- Display only: the activities are chosen in the activity list; the
    -- tooltip names the full activity.
    c = Controls.Tag(p, { text = "", tip = function(self)
        local name = self.activityID and Activities.Name(self.activityID) or L.UNKNOWN_ACTIVITY   -- plain: our chip's id
        return name .. "\n" .. L.TIP_ACTIVITY_CHIP
    end })
    p.chips[i] = c
    return c
end

-- Chosen: full colour, gold ring. Not chosen: grey at 55 % with a thin grey
-- ring, so both read as toggles.
local OFF_ALPHA, OFF_RING = 0.55, { 0.45, 0.45, 0.45, 0.8 }
local function paintRole(b)
    b.icon:SetDesaturated(not b.on)
    b.icon:SetAlpha(b.on and 1 or OFF_ALPHA)
    Controls.PaintOutline(b.ring, b.on and (Controls.SearchAccent or Controls.GOLD) or OFF_RING)
end

-- Fills the texts and buttons (no layout).
function Panel.Refresh()
    if not p then return end
    local state = Listing.State()
    if not state.active then warning = false end
    local ids = ns.Window.CheckedList()
    local mode = not state.active and "POST" or (Panel.Changed() and "UPDATE" or "REMOVE")
    p.post.mode = mode
    p.post:SetLabel(L[mode])
    local needStyle = mode ~= "REMOVE" and ns.Playstyle.Required() and not ns.Playstyle.Selected()
    p.remove:SetShown(mode == "UPDATE")
    p.remove:SetLabel(L.REMOVE)
    if mode ~= "REMOVE" and #ids == 0 then
        p.post:SetOff(true, L.TIP_POST_NEEDS_ACTIVITY)
    else
        p.post:SetOff(needStyle, ns.Playstyle.RequiredText())
    end
    if mode ~= "REMOVE" and #ids == 0 then p.post:SetLabel(ns.Layouts.Fieldbook() and L.BOOK_PICK or L.NEED_ACTIVITY)
    elseif needStyle then p.post:SetLabel(L.NEED_STYLE) end
    p.post.tip = L["TIP_" .. mode]
    local chosen = ns.Playstyle.Selected()
    for v, b in pairs(p.styles) do
        b:SetLabel(ns.Playstyle.Short(v))
        b:SetOn(chosen == v)
    end
    paintPill(pillState(state, mode))
    for key, fs in pairs(p.labels) do fs:SetText(L["LISTING_LABEL_" .. key]) end
    p.roomOnly:SetLabel(L.FILTER_ROOM_FOR_ME)
    p.roomOnly:SetChecked(S("filterMyRole"))
    -- In combat the client refuses Blizzard's panel from addon code ("Interface action failed").
    if InCombatLockdown() then
        p.comment:SetOff(true, L.TIP_NOT_IN_COMBAT)
    else
        p.comment:SetOff(not Listing.CanComment(), L.TIP_COMMENT_NEEDS_AUTH)
    end
    p.extend:SetLabel(L.EXTEND)
    local comment = state.comment
    local hasComment = type(comment) == "string" and comment ~= ""
    local adding = ns.Layouts.Fieldbook() and not hasComment
    p.comment:SetLabel(adding and L.COMMENT_ADD or L.COMMENT_EDIT)
    p.commentText:SetShown(not adding)
    if hasComment then
        Controls.Restyle(p.commentText)
        p.commentText:SetText(comment)
    else
        Controls.Restyle(p.commentText, Controls.DIM)
        p.commentText:SetText(L.NO_COMMENT)
    end
    local r, any = Panel.Roles(), ns.Roles.IsAny()
    p.anyRole:SetLabel(L.QUEUE_ANY)
    p.anyRole:SetOn(any)
    for _, k in ipairs(ns.Roles.KEYS) do
        p.roles[k].on = not any and r[k] == true
        paintRole(p.roles[k])
    end
    p.hint:SetText(ns.Layouts.Fieldbook() and L.BOOK_HINT or L.HINT_TICK_ACTIVITIES)
    p.warningText:SetText(L.EXPIRY_WARNING)
    if not ns.Layouts.Fieldbook() then p.leader:SetText(Panel.LeaderText() or "") end
end

-- A table: dim labels right-aligned in a fixed column, the values beside
-- them; the main button sits in the value column under the comment.
--   Status   [pill]
--   Roles    [role icons] [x] Only groups with room for me
--   For      [activity chips] (or the hint)
--   Comment  comment text            [Comment...]
--            [ Post / Update / Remove ]
-- Values that do not fit wrap inside the value column. Returns the height.
local LABEL_ORDER = { "STATUS", "ROLES", "PLAYSTYLE", "FOR", "COMMENT" }

local function label(key, y, h)
    local fs = p.labels[key]
    fs:ClearAllPoints()
    fs:SetPoint("RIGHT", p, "TOPLEFT", p.labelW, -y - h / 2)
end

function Panel.Layout(width)
    if not p then return 0 end
    if p.bookLayout then
        p.bookLayout = nil
        p.post.solid, p.post.label.onSolid = nil, nil
        p.post.primary, p.post.labelColor, p.post.offAlpha = true, Controls.GOLD, nil
        Controls.Resize(p.post)
        p.pill:Show()
        p.anyRole:Show()
        for _, fs in pairs(p.labels) do fs:Show(); fs:SetJustifyH("RIGHT") end
    end
    Panel.Refresh()
    local bh, ch = Controls.ButtonHeight(), Controls.ChipHeight()
    local labelW = 0
    for _, key in ipairs(LABEL_ORDER) do
        local fs = p.labels[key]
        Controls.Restyle(fs, Controls.DIM)
        labelW = math.max(labelW, fs:GetStringWidth())
    end
    p.labelW = math.floor(math.min(LABEL_MAX, math.max(LABEL_MIN, labelW)) + 0.5)
    local vx = p.labelW + COL_GAP          -- the value column's left edge
    local vw = math.max(60, width - vx)    -- and its width
    local y = 0
    -- Status: the pill and right after it the main button (gold), which
    -- goes under the pill when the value column is too narrow.
    local h = bh
    label("STATUS", y, h)
    p.pill:ClearAllPoints()
    p.pill:SetPoint("LEFT", p, "TOPLEFT", vx, -y - h / 2)
    p.post:SetHeight(bh)
    p.post:SetWidth(math.min(vw, math.max(80, math.floor(p.post.label:GetStringWidth() + 32))))
    p.post:ClearAllPoints()
    local px = p.pill:GetWidth() + 8
    if px + p.post:GetWidth() > vw then
        y = y + h + GAP
        px = 0
    end
    p.post:SetPoint("LEFT", p, "TOPLEFT", vx + px, -y - h / 2)
    if p.remove:IsShown() then
        local rw = p.remove:Fit()
        px = px + p.post:GetWidth() + GAP
        if px + rw > vw then y = y + h + GAP; px = 0 end
        p.remove:ClearAllPoints()
        p.remove:SetPoint("LEFT", p, "TOPLEFT", vx + px, -y - h / 2)
    end
    y = y + h + GAP
    -- Roles: the icons my class can play, then the check box (next line when
    -- it does not fit).
    local roleSize = math.max(ROLE_SIZE, bh, ch)
    label("ROLES", y, roleSize)
    local rx = 0
    local allowed = ns.Roles.Allowed()
    for _, k in ipairs(ns.Roles.KEYS) do
        local b = p.roles[k]
        b:SetShown(allowed[k])
        if allowed[k] then
            b:SetSize(roleSize, roleSize)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", p, "TOPLEFT", vx + rx, -y)
            rx = rx + roleSize + BUTTON_GAP
        end
    end
    local anyW = p.anyRole:Fit()
    if rx + anyW > vw then
        y, rx = y + roleSize + GAP, 0
    end
    p.anyRole:ClearAllPoints()
    p.anyRole:SetPoint("LEFT", p, "TOPLEFT", vx + rx, -y - roleSize / 2)
    rx = rx + anyW
    local roomW = p.roomOnly:Fit()
    p.roomOnly:ClearAllPoints()
    p.roomOnly:SetShown(ns.Window.View() == "ALL")
    if not p.roomOnly:IsShown() then
        y = y + roleSize + GAP
    elseif rx + 8 + roomW > vw then
        y = y + roleSize + GAP
        p.roomOnly:SetPoint("TOPLEFT", p, "TOPLEFT", vx, -y)
        y = y + ch + GAP
    else
        p.roomOnly:SetPoint("LEFT", p, "TOPLEFT", vx + rx + 8, -y - roleSize / 2)
        y = y + roleSize + GAP
    end
    -- Playstyle, when the category asks for one: four toggles, one chosen.
    local styleShown = ns.Playstyle.Required()
    p.labels.PLAYSTYLE:SetShown(styleShown)
    local sx, sl = 0, 0
    for _, v in ipairs(ns.Playstyle.VALUES) do
        local b = p.styles[v]
        b:SetShown(styleShown)
        if styleShown then
            local w = math.min(b:Fit(), vw)
            if sx > 0 and sx + w > vw then sx, sl = 0, sl + 1 end
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", p, "TOPLEFT", vx + sx, -y - sl * (ch + 2))
            sx = sx + w + 2
        end
    end
    if styleShown then
        label("PLAYSTYLE", y, ch)
        y = y + (sl + 1) * (ch + 2) - 2 + GAP
    end
    -- For: the ticked activities, wrapping inside the value column.
    label("FOR", y, ch)
    local ids = ns.Window.CheckedList()
    local cx, lines = 0, 0
    for i, id in ipairs(ids) do
        local c = chip(i)
        c.activityID = id
        c.label:SetWidth(0)
        c:SetLabel(ns.Abbrev.Chip(id))
        local w = math.min(c:Fit(), vw)
        c:SetWidth(w)
        c.label:SetWidth(math.max(10, w - 8))
        if cx > 0 and cx + w > vw then cx, lines = 0, lines + 1 end
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", p, "TOPLEFT", vx + cx, -y - lines * (ch + 2))
        c:Show()
        cx = cx + w + BUTTON_GAP
    end
    for i = #ids + 1, #p.chips do p.chips[i]:Hide() end
    p.hint:ClearAllPoints()
    p.hint:SetPoint("LEFT", p, "TOPLEFT", vx, -y - ch / 2)
    p.hint:SetWidth(vw)
    p.hint:SetShown(#ids == 0)
    y = y + (lines + 1) * (ch + 2) - 2 + GAP
    -- Comment: the text, then a compact "Edit" button right after it (the
    -- text is cut so the button stays in the value column).
    h = math.max(bh, ch)
    label("COMMENT", y, h)
    p.comment:SetWidth(math.min(vw, math.floor(p.comment.label:GetStringWidth() + 30)))
    local textW = math.max(10, math.min(p.commentText:GetStringWidth() + 2, vw - p.comment:GetWidth() - 8))
    p.commentText:ClearAllPoints()
    p.commentText:SetPoint("LEFT", p, "TOPLEFT", vx, -y - h / 2)
    p.commentText:SetWidth(textW)
    p.comment:ClearAllPoints()
    p.comment:SetPoint("LEFT", p, "TOPLEFT", vx + textW + 8, -y - h / 2)
    y = y + h + GAP
    -- Expiry warning with "Extend".
    p.warningText:SetShown(warning)
    p.extend:SetShown(warning)
    if warning then
        p.warningText:ClearAllPoints()
        p.warningText:SetPoint("LEFT", p, "TOPLEFT", vx, -y - bh / 2)
        p.extend:SetWidth(math.max(56, math.floor(p.extend.label:GetStringWidth() + 18)))
        p.extend:ClearAllPoints()
        p.extend:SetPoint("LEFT", p.warningText, "RIGHT", 8, 0)
        y = y + bh + GAP
    end
    -- Leader line.
    local leader = Panel.LeaderText()
    p.leader:SetShown(leader ~= nil)
    if leader then
        p.leader:ClearAllPoints()
        p.leader:SetPoint("TOPLEFT", p, "TOPLEFT", vx, -y - 2)
        y = y + 16 + GAP
    end
    return y - GAP
end

-- Fieldbook keeps status, goals and the room filter outside the editor.
-- All choices share one baseline. Posting stays at the bottom right.
local function bookControl(b, x, y, w, h)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", p, "TOPLEFT", x, -y)
    b:SetSize(w, h)
    b:Show()
end

local function bookLabel(fs, x, y, h)
    fs:SetJustifyH("LEFT")
    fs:ClearAllPoints()
    fs:SetPoint("LEFT", p, "TOPLEFT", x, -y - h / 2)
    fs:Show()
end

local function bookChoices(width, vx, h)
    local x, y = vx, 0
    local personal = solo()
    p.labels.ROLES:SetShown(personal)
    if personal then bookLabel(p.labels.ROLES, 0, 0, h) end
    local allowed = personal and ns.Roles.Allowed()
    for _, key in ipairs(ns.Roles.KEYS) do
        local b = p.roles[key]
        if personal and allowed[key] then
            bookControl(b, x, 0, h, h)
            x = x + h + GAP
        else
            b:Hide()
        end
    end
    p.anyRole:SetShown(personal)
    if personal then
        bookControl(p.anyRole, x, 0, p.anyRole:Fit(), h)
        x = x + p.anyRole:GetWidth() + 4 * COL_GAP
    end
    local style = p.labels.PLAYSTYLE
    local sw = 0
    for _, v in ipairs(ns.Playstyle.VALUES) do
        sw = math.max(sw, p.styles[v]:Fit())
    end
    local count = #ns.Playstyle.VALUES
    local span = count * sw + (count - 1) * GAP
    if personal and x + style:GetStringWidth() + COL_GAP + span <= width then
        x = width - span
        bookLabel(style, x - style:GetStringWidth() - COL_GAP, y, h)
    else
        if personal then y = h + COL_GAP end
        bookLabel(style, 0, y, h)
        x = vx
    end
    for _, v in ipairs(ns.Playstyle.VALUES) do
        if x + sw > width then x, y = vx, y + h + GAP end
        bookControl(p.styles[v], x, y, sw, h)
        x = x + sw + GAP
    end
    return y + h + COL_GAP
end

local function bookActions(width, vx, y, h, fill)
    local post = p.post
    local primary = post.mode ~= "REMOVE" and not post.off
    post.solid, post.label.onSolid = primary and fill or nil, primary
    -- A disabled action explains which choice is still required.
    post.primary, post.labelColor, post.offAlpha = primary, Controls.TEXT, 0.75
    Controls.Resize(post)
    post:SetOff(post.off, post.offTip)
    local postW = math.max(164, math.ceil(post.label:GetStringWidth()) + 32)
    local editW = math.ceil(p.comment.label:GetStringWidth()) + 32
    local removeW = p.remove:IsShown() and p.remove:Fit() + GAP or 0
    local extendW = warning and math.ceil(p.extend.label:GetStringWidth()) + 24 + GAP or 0
    local right = width - postW - removeW - extendW
    local textX = vx + editW + COL_GAP
    local wrap = right - textX < 160
    bookLabel(p.labels.COMMENT, 0, y, h)
    bookControl(p.comment, vx, y, editW, h)
    p.commentText:ClearAllPoints()
    p.commentText:SetPoint("LEFT", p, "TOPLEFT", textX, -y - h / 2)
    p.commentText:SetWidth((wrap and width or right - 2 * COL_GAP) - textX)
    if wrap then y = y + h + COL_GAP end
    p.extend:SetShown(warning)
    if warning then bookControl(p.extend, right, y, extendW - GAP, h) end
    if removeW > 0 then bookControl(p.remove, right + extendW, y, removeW - GAP, h) end
    bookControl(post, width - postW, y, postW, h)
    return y + h
end

function Panel.LayoutBook(width, fill)
    p.bookLayout = true
    for _, part in ipairs({ p.labels.STATUS, p.labels.FOR, p.pill, p.roomOnly, p.warningText, p.leader, p.hint }) do
        part:Hide()
    end
    for _, c in ipairs(p.chips) do c:Hide() end
    p.labels.ROLES:SetText(L.QUEUE_AS)
    local labelW = 0
    for _, fs in ipairs({ p.labels.ROLES, p.labels.PLAYSTYLE, p.labels.COMMENT }) do
        Controls.Restyle(fs, Controls.TEXT)
        labelW = math.max(labelW, fs:GetStringWidth())
    end
    p.labelW = math.ceil(labelW)
    local vx = p.labelW + 2 * COL_GAP
    local h = math.max(30, Controls.ChipHeight(), Controls.ButtonHeight(), S("buttonTextSize") + 8)
    local y = bookChoices(width, vx, h)
    return bookActions(width, vx, y, h, fill)
end

-- Building -------------------------------------------------------------------------------------

-- A large role icon (our role badge, as in the rows); see paintRole.
local function roleToggle(k)
    local b = CreateFrame("Button", nil, p)
    b:SetSize(ROLE_SIZE, ROLE_SIZE)
    b:RegisterForClicks("LeftButtonUp")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 2, -2)
    b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    b.icon:SetTexture(ns.Rows.RoleTexture(ns.Roles.ID[k]))
    b.ring = Controls.Outline(b, { 0, 0, 0, 0 }, "OVERLAY")
    b.roleKey = k
    b:SetScript("OnClick", function() Panel.ChooseRole(k, true) end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L[ns.Roles.LABEL[k]], Controls.GOLD[1], Controls.GOLD[2], Controls.GOLD[3])
        GameTooltip:AddLine(L.TIP_ROLES, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

function Panel.Create(parent)
    p = CreateFrame("Frame", nil, parent)
    p.labels = {}
    for _, key in ipairs(LABEL_ORDER) do
        local fs = Controls.Text(p, "small")
        fs:SetJustifyH("RIGHT")
        p.labels[key] = fs
    end
    p.pill = CreateFrame("Frame", nil, p)
    p.pill.bg = p.pill:CreateTexture(nil, "BACKGROUND")
    p.pill.bg:SetAllPoints()
    p.pill.edges = Controls.Outline(p.pill, Controls.DIM)
    p.status = Controls.Text(p.pill, "small")
    p.status.sizeKey = "buttonTextSize"
    p.status:SetPoint("CENTER")
    p.post = Controls.Button(p, { text = "", primary = true,
        onClick = function(_, mouse) Panel.Action(mouse) end })
    p.remove = Controls.Chip(p, { onClick = Panel.Remove, tip = function() return L.TIP_REMOVE end })
    p.roles = {}
    for _, k in ipairs(ns.Roles.KEYS) do p.roles[k] = roleToggle(k) end
    p.anyRole = Controls.Chip(p, { onClick = function() Panel.ChooseRole("any") end,
        tip = function() return L.TIP_QUEUE_ANY end })
    p.anyRole:RegisterForClicks("LeftButtonUp")
    p.styles = {}
    for _, v in ipairs(ns.Playstyle.VALUES) do
        p.styles[v] = Controls.Chip(p, { text = "", onClick = function() Panel.SetPlaystyle(v) end,
            tip = function() return ns.Playstyle.Name(v) end })
    end
    p.roomOnly = Controls.CheckLabel(p, { onClick = function() ns.Window.ToggleFilter("filterMyRole") end,
        tip = function() return L.TIP_FILTER_ROOM_FOR_ME end })
    p.chips = {}
    p.hint = Controls.Text(p, "small")
    p.commentText = Controls.Text(p, "comment")
    p.comment = Controls.Button(p, { text = "", iconTexture = EDIT_ICON, onClick = function() Panel.OpenComment() end,
        tip = function()
            local text = p.commentText:GetText()
            if p.bookLayout and p.commentText:IsShown() and text then return text .. "\n" .. L.TIP_COMMENT end
            return L.TIP_COMMENT
        end })
    p.warningText = Controls.Text(p, "comment")
    Controls.Restyle(p.warningText, Controls.RED)
    p.extend = Controls.Button(p, { text = "", onClick = function() Panel.Extend() end, tip = function() return L.TIP_EXTEND end })
    p.leader = Controls.Text(p, "comment")
    Controls.Restyle(p.leader, Controls.GOLD)
    Panel.Refresh()
    return p
end

-- The expiry warning, once per listing (Listing.lua decides when).
Listing.OnExpiryWarning(function(remaining)
    warning = true
    ns.Print(L.MSG_EXPIRING, Controls.Age(remaining) or "")
    if ns.Window.IsShown() then ns.Window.ListingChanged() end
end)
