local ADDON, ns = ...
local L, Settings, Controls, Activities, Rows = ns.L, ns.Settings, ns.Controls, ns.Activities, ns.Rows
local S = Settings.Get

-- The details of a group, in one of three hosts with the same content: the
-- floating panel docked to the window's right edge, in its look (header with
-- the activity name, rounded corners, border; height follows the window),
-- embedded in the DETAILS column, or inline in FIELDBOOK. A left click on a group
-- row opens it, the same row again, its X or ESC closes it, another group
-- switches it. It shows the
-- activities with their levels, leader, age, the full comment, flags,
-- friends and guild, every member (Tank, Healer, Damage, then the free
-- places) and the actions: whisper, whisper template, seen, hide,
-- ignore. RESULT_UPDATED and new result sets update it in place.
local Detail = {}
ns.Detail = Detail

local NAME = "ForeverGroupFinderDetail"
local WIDTH = 270
local function buttonH() return Controls.ButtonHeight() end
local HEADER_H = ns.Header.HEIGHT
local TITLE_H = 22          -- the embedded host's title line
local PAD, GAP = 8, 4
local LINE_H, MEMBER_H, ICON = 16, 18, 14

local p            -- the floating panel (SIDEBAR)
local e            -- the embedded host (the DETAILS layout's column)
local inline       -- a single expansion in the scroll child (FIELDBOOK)
local current      -- the row shown (a row table of Window.Built())
local height = 0

local host   -- the host in use; defined with the display below

function Detail.IsShown()
    local h = host()
    return h ~= nil and h:IsShown() and current ~= nil
end

function Detail.OpenID()
    if Detail.IsShown() then return current.id end
    return nil
end

function Detail.Row() return current end
function Detail.Frame() return p end

local function leaderOf(row)
    return type(row.leader) == "string" and row.leader ~= "" and row.leader or nil
end

local function positive(n) return type(n) == "number" and n > 0 end

-- What the panel shows, top to bottom: { kind = "text" | "heading" | "member" | "free", ... }.
function Detail.Lines(row, elapsed)
    local lines = {}
    local book = ns.Layouts.Fieldbook()
    local function text(t, color, style, wrap)
        lines[#lines + 1] = { kind = "text", text = t, color = color, style = style or "comment", wrap = wrap }
    end
    local function heading(t) lines[#lines + 1] = { kind = "heading", text = t } end
    if row.delisted == true then text(L.DELISTED, Controls.RED, "name") end
    local comment = type(row.comment) == "string" and row.comment ~= ""   -- plain: Finder converted the row
    -- Fieldbook uses the title for the leader. Other layouts already
    -- show a single activity in their title, leaving just its levels here.
    local ids = type(row.activityIDs) == "table" and row.activityIDs or {}   -- plain: Finder converted the row
    if #ids == 1 and not book then
        local info = Activities.Info(ids[1])
        if info and info.minLevel > 0 and info.maxLevel > 0 then
            text(L.DETAIL_LEVELS:format(L.LEVEL_RANGE:format(info.minLevel, info.maxLevel)), Controls.DIM, "small")
        end
    else
        heading(L.DETAIL_ACTIVITIES)
        for _, id in ipairs(ids) do
            local info = Activities.Info(id)
            local name = Activities.Name(id) or L.UNKNOWN_ACTIVITY
            if info and info.minLevel > 0 and info.maxLevel > 0 then
                name = L.DETAIL_ACTIVITY:format(name, L.LEVEL_RANGE:format(info.minLevel, info.maxLevel))
            end
            text(name, Controls.TEXT, "comment", true)
        end
    end
    if book then
        -- Names already carry the personal score in the adjacent roster.
        -- Include private notes once and always attribute them to a member.
        if comment then text("«" .. row.comment .. "»", Controls.TEXT, "comment", true) end   -- plain: a flag
        local function note(name)
            local rating = ns.Ratings.Get(name)
            if rating and rating.note ~= "" then
                text(L.PRIVATE_NOTE .. " · " .. name .. " · " .. rating.note, Controls.DIM, "comment", true)
            end
        end
        note(leaderOf(row))
        if row.ratedName ~= row.leader then note(row.ratedName) end
    else
        text(L.DETAIL_LEADER:format(leaderOf(row) or L.UNKNOWN_PLAYER))
        ns.Ratings.AddLines(function(t, color, wrap) text(t, color, "small", wrap) end, leaderOf(row))
        if row.stars and row.ratedName ~= row.leader then
            text(L.LOWEST_MEMBER:format(row.ratedName, ns.Ratings.Score(row.stars)), Controls.GOLD, "small", true)
            local rating = ns.Ratings.Get(row.ratedName)
            if rating and rating.note ~= "" then text(rating.note, Controls.TEXT, "small", true) end
        end
        local age = Controls.Age(type(row.age) == "number" and row.age + (elapsed or 0) or nil)   -- plain: Finder converted the row
        if age then text(L.TIP_AGE:format(age), Controls.DIM, "small") end   -- plain: our formatted text
        if comment then   -- plain: a flag
            heading(L.DETAIL_COMMENT)
            text(row.comment, { 1, 1, 1 }, "comment", true)
        end
    end
    if (type(row.voice) == "number" and row.voice > 0) or (type(row.voice) == "string" and row.voice ~= "") then
        text(L.DETAIL_VOICE, Controls.ACCENT, "small")
    end
    if row.newPlayerFriendly == true then text(L.DETAIL_NEW_PLAYERS, Controls.GREEN, "small") end
    if not book and row.playstyle then text(L.DETAIL_PLAYSTYLE:format(ns.Playstyle.Name(row.playstyle)), Controls.ACCENT, "small") end   -- plain: our own value
    if positive(row.friend) or positive(row.guild) then
        text(L.DETAIL_KNOWN:format(positive(row.friend) and row.friend or 0, positive(row.guild) and row.guild or 0),
            { 0.5, 0.82, 1 }, "small")
    end
    local members = type(row.members) == "table" and row.members or {}   -- plain: Finder converted the row
    local title = L.DETAIL_MEMBERS:format(row.numMembers or #members)   -- plain: Finder converted this count
    heading(not book and row.stars and title .. " · " .. ns.Ratings.Coverage(row) or title)
    lines[#lines].roster = true
    if not book and #members > 0 then text(L.MEMBER_HINT, Controls.ACCENT, "small", true) end
    for _, slot in ipairs(Rows.Slots(row)) do
        lines[#lines + 1] = slot.free and { kind = "free", role = slot.role } or { kind = "member", member = slot.member, role = slot.role }
    end
    return lines
end

-- Content: one builder for all hosts -------------------------------------------------------
--
-- A host is a frame that carries the content: the floating panel (with its
-- own header) or the embedded column of the DETAILS layout. Each has
-- .body (scroll), .texts, .members, .buttons and the six buttons.

local function textLine(host, i)
    local fs = host.texts[i]
    if not fs then
        fs = Controls.Text(host.body.child, "comment")
        host.texts[i] = fs
    end
    return fs
end

local function memberLine(host, i)
    local m = host.members[i]
    if m then return m end
    m = CreateFrame("Button", nil, host.body.child)
    m:SetScript("OnClick", function(self)
        if self.player then ns.Ratings.Open(self.player) end
    end)
    m:SetScript("OnEnter", function(self)
        if not self.player then return end
        local rating = ns.Ratings.Get(self.player)
        local info = rating and (ns.Ratings.Stars(rating.stars) .. " " .. rating.note) or L.UNRATED
        Controls.Tooltip(self, self.player .. "\n" .. info .. "\n" .. L.RATE_MEMBER)
    end)
    m:SetScript("OnLeave", function() GameTooltip:Hide() end)
    m.inline = host.inline
    m:SetHeight(MEMBER_H)
    m.slot = Rows.NewSlot(m)
    m.slot:SetSize(ICON + 2, ICON + 2)
    if host == inline then m.slot:SetPoint("LEFT", 0, 0)
    else m.slot:SetPoint("TOPLEFT", 0, -1) end
    m.class = m:CreateTexture(nil, "ARTWORK")
    m.class:SetSize(ICON, ICON)
    m.class:SetPoint("LEFT", m.slot, "RIGHT", 4, 0)
    m.name = Controls.Text(m, "name")
    m.name:SetPoint("LEFT", m.class, "RIGHT", 4, 0)
    m.level = Controls.Text(m, "small")
    m.area = Controls.Text(m, "small")
    m.area:SetJustifyH("RIGHT")
    if host == inline then
        for _, field in ipairs({ m.name, m.level, m.area }) do field.styleName = "comment" end
        m.level:SetJustifyH("CENTER")
    end
    host.members[i] = m
    return m
end

-- One member: role slot, class icon, the name in class colour (as wide as
-- it needs; cut only when the line is too short), the level, and the area
-- right-aligned after it, or on a second, dim line when it does not fit.
-- Returns the line's height.
local function layoutMember(m, line, width, step)
    Rows.PaintSlot(m.slot, { free = line.kind == "free", role = line.role, member = line.member })
    for _, fs in ipairs({ m.name, m.level, m.area }) do Controls.Restyle(fs) end
    m:SetWidth(width)
    local lead = ICON + 2 + 4 + ICON + 4
    m.area:ClearAllPoints()
    m.player = line.member and ns.Ratings.Key(line.member.name)
    m:EnableMouse(m.player ~= nil)
    if line.kind == "free" then
        m.class:Hide()
        m.name:SetText(line.role and L.DETAIL_FREE:format(L[Rows.ROLE_LABEL[line.role]]) or L.DETAIL_FREE_ANY)   -- plain: our own value
        Controls.Color(m.name, Controls.DIM)
        m.name:SetWidth(math.max(10, width - lead))
        m.level:SetText("")
        m.area:SetText("")
        m:SetHeight(step)
        return step
    end
    local member = line.member
    Rows.SetClassIcon(m.class, member.classFile)
    m.class:Show()
    m.level:SetText(type(member.level) == "number" and tostring(member.level) or "")
    local levelW = m.level:GetStringWidth()
    m.name:SetText(type(member.name) == "string" and member.name .. ns.Ratings.Badge(member.name) or L.UNKNOWN_PLAYER)   -- plain: Finder converted the member
    m.name:SetTextColor(Rows.ClassColor(member.classFile))
    if m.inline then
        local nameW = math.floor((width - lead) * 0.47)
        m.name:SetWidth(nameW)
        m.level:ClearAllPoints()
        m.level:SetPoint("LEFT", m.name, "RIGHT", 4, 0)
        m.level:SetWidth(math.max(24, levelW))
        m.area:SetText(type(member.area) == "string" and member.area or "")
        m.area:SetPoint("RIGHT", m, "RIGHT", 0, 0)
        m.area:SetWidth(math.max(1, width - lead - nameW - m.level:GetWidth() - 10))
        Controls.Color(m.area, Controls.TEXT)
        m:SetHeight(step)
        return step
    end
    local nameW = math.min(m.name:GetStringWidth() + 2, width - lead - 4 - levelW)
    m.name:SetWidth(math.max(10, nameW))
    m.level:ClearAllPoints()
    m.level:SetPoint("LEFT", m.name, "RIGHT", 4, 0)
    m.area:SetText(type(member.area) == "string" and member.area or "")
    local room = width - lead - m.name:GetWidth() - 4 - levelW - 8
    if m.area:GetStringWidth() <= room then
        m.area:SetWidth(math.max(10, room))
        m.area:SetJustifyH("RIGHT")
        m.area:SetPoint("RIGHT", m, "TOPRIGHT", 0, -MEMBER_H / 2)
        Controls.Restyle(m.area)
        m:SetHeight(MEMBER_H)
        return MEMBER_H
    end
    -- Not enough room beside the name: the area on its own dim line.
    m.area:SetWidth(math.max(10, width - lead))
    m.area:SetJustifyH("LEFT")
    m.area:SetPoint("TOPLEFT", m, "TOPLEFT", lead, -MEMBER_H + 2)
    Controls.Restyle(m.area, Controls.DIM)
    m:SetHeight(2 * MEMBER_H - 4)
    return 2 * MEMBER_H - 4
end

local function detailColor(line)
    if line.kind == "heading" then return Controls.SearchAccent or { 0.78, 0.59, 0.12 } end
    if line.color == Controls.GOLD then return Controls.SearchAccent or Controls.GOLD end
    return line.color
end

local function lineHeight()
    return math.max(20, S("commentSize") + 6)
end

local function render(host)
    local width = (host.contentWidth or WIDTH) - 2 * PAD - 4
    local step = host == inline and lineHeight() or MEMBER_H
    local rosterW = host == inline and math.floor(width * 0.48) or width
    local infoX = 0
    if host == inline then
        infoX = rosterW + 4 * PAD
        host.separator:ClearAllPoints()
        host.separator:SetPoint("TOPLEFT", host.body, "TOPLEFT", rosterW + 2 * PAD, 0)
        host.separator:SetSize(1, host.body:ViewHeight())
    end
    local x, columnW, infoH = infoX, width - infoX, 0
    local child = host.body.child
    child:SetWidth(width)
    for _, fs in ipairs(host.texts) do fs:Hide() end
    for _, m in ipairs(host.members) do m:Hide() end
    local y, nt, nm = 0, 0, 0
    for _, line in ipairs(Detail.Lines(current, ns.Window.Elapsed())) do
        if host == inline and line.roster then
            infoH, x, y, columnW = y, 0, 0, rosterW
        end
        if line.kind == "member" or line.kind == "free" then
            nm = nm + 1
            local m = memberLine(host, nm)
            m:ClearAllPoints()
            m:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
            local mh = layoutMember(m, line, columnW, step)
            m:Show()
            y = y + mh
        else
            nt = nt + 1
            local fs = textLine(host, nt)
            fs.styleName = host == inline and "comment" or line.kind == "heading" and "small" or line.style
            Controls.Restyle(fs, detailColor(line))
            fs:SetWordWrap(line.wrap and true or false)
            fs:SetWidth(columnW)
            fs:ClearAllPoints()
            fs:SetText(line.text)
            fs:Show()
            if host == inline then
                local textH = line.wrap and fs:GetStringHeight() or S("commentSize")
                local height = step * math.max(1, math.ceil(textH / step))
                fs:SetPoint("LEFT", child, "TOPLEFT", x, -y - height / 2)
                y = y + height
            else
                if line.kind == "heading" and y > 0 then y = y + GAP end
                fs:SetPoint("TOPLEFT", child, "TOPLEFT", x, -y)
                y = y + math.max(LINE_H, (line.wrap and fs:GetStringHeight() or 0) + 2)
            end
        end
    end
    if host == inline then
        host.body:SetContentHeight(math.max(y, infoH))
        return
    end
    -- The body is as tall as its content (the buttons follow right under
    -- it); only content taller than the host scrolls, buttons at the foot.
    local maxBody = math.max(0, (host.hostHeight or 0) - (host.bodyTop or 0) - PAD - 2 * buttonH() - 2 * GAP)
    local bodyH = math.min(y, maxBody)
    host.body:SetHeight(bodyH)
    host.body.viewHeight = bodyH
    host.body:SetContentHeight(y)
    local top = (host.bodyTop or 0) + bodyH + GAP
    for _, b in ipairs(host.buttons) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", host, "TOPLEFT", b.layoutX or PAD, -(top + (b.line - 1) * (buttonH() + GAP)))
    end
end

local function updateButtons(host)
    local row = current
    local leader = leaderOf(row)
    local unavailable = leader == nil or row.delisted or row.own
    host.whisper:SetOff(unavailable, row.delisted and L.DELISTED or L.UNKNOWN_PLAYER)
    host.template:SetOff(unavailable, row.delisted and L.DELISTED or L.UNKNOWN_PLAYER)
    if not host.inline then
        host.ignore:SetOff(leader == nil, L.UNKNOWN_PLAYER)
        host.seen:SetOn(row.seen == true)
    end
    for _, b in ipairs(host.buttons) do b:SetLabel(L[b.labelKey]) end
    if host.inline then
        host.whisper:SetWidth(math.ceil(host.whisper.label:GetStringWidth()) + 36)
    end
end

-- Two rows at the host's foot: Whisper, Template / Seen, Hide, Ignore (no
-- Invite: a group is joined by whispering its leader). A label too long
-- for its button is cut off with "...", never past the button.
local function layoutButtons(host, width)
    host.contentWidth = width
    local rows = { { host.whisper, host.template }, { host.seen, host.hide, host.ignore } }
    for line, list in ipairs(rows) do
        local n = #list
        local bw = math.floor((width - 2 * PAD - (n - 1) * GAP) / n)
        for col, b in ipairs(list) do
            b:SetWidth(bw)
            b.label:SetWidth(bw - (b.icon and 24 or 8))
            b.layoutX = PAD + (col - 1) * (bw + GAP)
            b.line = line
        end
    end
end

local function button(host, labelKey, tipKey, onClick, icon)
    if host.inline and labelKey == "DETAIL_WHISPER" then icon = "Whisper" end
    local b = Controls.Button(host, { text = L[labelKey], icon = icon, iconOnly = host.inline and labelKey == "DETAIL_TEMPLATE", onClick = onClick,
        tip = function() return L[tipKey] end })
    b.labelKey = labelKey
    host.buttons[#host.buttons + 1] = b
    return b
end

-- The body and the buttons on a host; top: the frame the body hangs below.
local function buildContent(host, top)
    host.body = Controls.Scroll(host)
    host.body:SetPoint("TOPLEFT", top, "BOTTOMLEFT", PAD, -PAD)
    host.body:SetPoint("TOPRIGHT", top, "BOTTOMRIGHT", -PAD, -PAD)
    host.texts, host.members, host.buttons = {}, {}, {}
    host.whisper = button(host, "DETAIL_WHISPER", "TIP_DETAIL_WHISPER", function() Detail.Whisper() end)
    host.template = button(host, "DETAIL_TEMPLATE", "TIP_DETAIL_TEMPLATE", function(self)
        local row = current
        if row then ns.Menu.Open(self, function(root) ns.Menu.AddWhisperTemplates(root, row) end) end
    end, "ChevronDown")
    -- The inline header already offers these actions in its More menu.
    if host.inline then return end
    host.seen = button(host, "DETAIL_SEEN", "TIP_DETAIL_SEEN", function() Detail.MarkSeen() end)
    host.hide = button(host, "MENU_HIDE", "TIP_DETAIL_HIDE", function() Detail.HideGroup() end)
    host.ignore = button(host, "DETAIL_IGNORE", "TIP_DETAIL_IGNORE", function() Detail.Ignore() end)
end

-- Display ---------------------------------------------------------------------------------------

-- Use only the host of the active layout.
function host()
    if ns.Layouts.Fieldbook() then return inline end
    if ns.Layouts.EmbedsDetail() then return e end
    return p
end

-- Everything again for the current row (no search).
function Detail.Refresh()
    local h = host()
    if not (h and current and h:IsShown()) then return end
    if h == inline then
        local title = L.DETAIL_LEADER:format(leaderOf(current) or L.UNKNOWN_PLAYER)
        if current.playstyle then title = title .. "   ·   " .. ns.Playstyle.Name(current.playstyle) end   -- plain: validated playstyle
        Controls.Restyle(h.header.title, Controls.TEXT)
        h.header.title:SetText(title)
    else
        Controls.Restyle(h.header.title)
        h.header.title:SetText(Rows.ActivityText(current.activityIDs))
    end
    -- A group without a free place for any of my roles says so.
    h.header.note:SetText(current.noRoom == true and L.NO_ROOM or "")
    if h == p then
        Detail.Layout(height)
        ns.Header.Layout(p.header, WIDTH)
    end
    Controls.Color(h.header.note, Controls.RED)
    updateButtons(h)
    render(h)
end

-- The window's height; the panel's buttons and list fit into it.
function Detail.Layout(h)
    height = h or height
    if not p then return end
    p:SetSize(WIDTH, height)
    ns.Window.ApplyLook(p, WIDTH, height)
    Detail.Dock()
    layoutButtons(p, WIDTH)
    p.hostHeight, p.bodyTop = height, HEADER_H + PAD
end

-- The embedded host's size (Layouts.lua anchors it).
function Detail.LayoutEmbedded(w, h)
    if not e then return end
    e:SetSize(w, h)
    layoutButtons(e, w)
    e.hostHeight, e.bodyTop = h, TITLE_H + GAP
    if current and e:IsShown() then
        updateButtons(e)
        render(e)
    end
end

-- Docked to the window's right edge; to its left edge when the screen has
-- no room on the right.
function Detail.Dock()
    local window = ns.Window.Frame()
    if not (p and window) then return end
    local right = window:GetRight()
    local scale = window:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local roomRight = not right or (right + 4 + WIDTH) * scale <= UIParent:GetWidth()
    p.side = roomRight and "RIGHT" or "LEFT"
    p:ClearAllPoints()
    if roomRight then
        p:SetPoint("TOPLEFT", window, "TOPRIGHT", 4, 0)
        p:SetPoint("BOTTOMLEFT", window, "BOTTOMRIGHT", 4, 0)
    else
        p:SetPoint("TOPRIGHT", window, "TOPLEFT", -4, 0)
        p:SetPoint("BOTTOMRIGHT", window, "BOTTOMLEFT", -4, 0)
    end
end

-- Every button's left and right edge inside its host (for the tests).
function Detail.ButtonExtents(which)
    local h = which or p
    local out = {}
    for _, b in ipairs(h and h.buttons or {}) do
        local x = b.layoutX or 0
        out[#out + 1] = { left = x, right = x + b:GetWidth(), width = h == inline and h:GetWidth() or h.contentWidth or WIDTH }
    end
    return out
end

-- Actions (clicks) --------------------------------------------------------------------------------

local function seen()
    ns.Memory.MarkSeen(current.key)
    ns.Window.SeenChanged()
    Detail.Refresh()
end

function Detail.Whisper()
    if current then Rows.Whisper(current) end
end

function Detail.MarkSeen()
    if current then seen() end
end

function Detail.HideGroup()
    local row = current
    if not row then return end
    Detail.Close()
    ns.Undo.Hide(row)
end

function Detail.Ignore()
    local leader = current and leaderOf(current)
    if not leader then return end
    Detail.Close()
    ns.Undo.Ignore(leader)
end

-- Building --------------------------------------------------------------------------------------

local function create()
    local window = ns.Window.Frame()
    p = CreateFrame("Frame", NAME, window)
    p:SetFrameStrata("MEDIUM")
    p:EnableMouse(true)
    p.bg = p:CreateTexture(nil, "BACKGROUND")
    p.bg:SetAllPoints()
    p.clip = {}
    -- The window's header look: shine, line, title, a close button.
    local h = ns.Header.Create(p)
    h.close = ns.Header.CloseButton(h, function() return L.TIP_CLOSE end, function() Detail.Close() end)
    h.more = ns.Header.Button(h, "ChevronDown", function() return L.MORE_ACTIONS end,
        function(self) if current then ns.Menu.OpenRowMenu(self, current) end end)
    buildContent(p, h)
    p:SetScript("OnHide", function()
        if ns.Layouts.EmbedsDetail() then return end
        local was = current
        current = nil
        if was then ns.Window.RefreshRows() end
    end)
    p:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, NAME) end
end

-- The DETAILS layout's column part: a child of the window, placed by
-- Layouts.lua; a title line (activity name, close cross) over the content.
local function embedded(parent, frameName, isInline)
    local e = CreateFrame("Frame", frameName, parent)
    e.inline = isInline
    local h = CreateFrame("Frame", nil, e)
    e.header = h
    h:SetHeight(TITLE_H)
    h:SetPoint("TOPLEFT", PAD, 0)
    h:SetPoint("TOPRIGHT", -PAD, 0)
    h.buttons = {}
    h.close = ns.Header.CloseButton(h, function() return L.TIP_CLOSE end, function() Detail.Close() end)
    h.close:SetPoint("RIGHT", h, "RIGHT", 4, 0)
    h.note = Controls.Text(h, "small")
    h.note:SetJustifyH("RIGHT")
    h.note:SetPoint("RIGHT", h.close, "LEFT", -4, 0)
    h.title = Controls.Text(h, "activity")
    h.title:SetPoint("LEFT", h, "LEFT", 0, 0)
    h.more = Controls.Button(h, { text = "…", width = 26, height = 18,
        tip = function() return L.MORE_ACTIONS end,
        onClick = function(self) if current then ns.Menu.OpenRowMenu(self, current) end end })
    h.more:SetPoint("RIGHT", h.note, "LEFT", -4, 0)
    h.title:SetPoint("RIGHT", h.more, "LEFT", -4, 0)
    buildContent(e, h)
    e.body:ClearAllPoints()
    e.body:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -GAP)
    e.body:SetPoint("TOPRIGHT", h, "BOTTOMRIGHT", 0, -GAP)
    e:Hide()
    return e
end

function Detail.CreateEmbedded(parent)
    e = embedded(parent, NAME .. "Column")
    return e
end

-- One shared frame, independent of the row pool. Rebinding a scrolled-out
-- row cannot transfer the open group's actions to another leader.
function Detail.CreateInline(parent)
    inline = embedded(parent, nil, true)
    inline.whisper.primary = true
    inline.template:SetWidth(22)
    inline.template:SetPoint("RIGHT", inline.header.more, "LEFT", -GAP, 0)
    inline.whisper:SetPoint("RIGHT", inline.template, "LEFT", -1, 0)
    inline.whisper.label:ClearAllPoints()
    inline.whisper.label:SetPoint("CENTER", 10, 0)
    inline.header.title.styleName = "comment"
    inline.header.title.sizeKey = "buttonTextSize"
    inline.header.title:ClearAllPoints()
    inline.header.title:SetPoint("LEFT", inline.header, "LEFT", 0, 0)
    inline.header.title:SetPoint("RIGHT", inline.whisper, "LEFT", -PAD, 0)
    inline.tint = inline:CreateTexture(nil, "BACKGROUND")
    inline.tint:SetAllPoints()
    inline.separator = inline:CreateTexture(nil, "ARTWORK")
    inline.body:SetScript("OnMouseWheel", function(self, delta)
        local list = ns.Window.Frame().list
        local pos = self:GetVerticalScroll()
        if (delta > 0 and pos <= 0) or (delta < 0 and pos >= self.contentHeight - self:ViewHeight()) then
            list:GetScript("OnMouseWheel")(list, delta)
        else
            self:SetVerticalScroll(math.max(0, math.min(self.contentHeight - self:ViewHeight(), pos - 40 * delta)))
            self:UpdateThumb()
        end
    end)
    return inline
end

function Detail.LayoutInline(width, top)
    local h = inline
    local accent = Controls.SearchAccent
    h.tint:SetColorTexture(accent[1], accent[2], accent[3], 0.07)
    h.separator:SetColorTexture(accent[1], accent[2], accent[3], 0.22)
    local headH = buttonH() + 2 * GAP
    local bodyH = 6 * lineHeight()
    local total = headH + bodyH + GAP
    h:ClearAllPoints()
    h:SetPoint("TOPLEFT", ns.Window.Frame().list.child, "TOPLEFT", 0, -top)
    h:SetSize(width, total)
    h.header:SetHeight(headH)
    h.header.more:SetHeight(buttonH())
    h.contentWidth = width
    h.body:ClearAllPoints()
    h.body:SetPoint("TOPLEFT", h.header, "BOTTOMLEFT", 0, 0)
    h.body:SetSize(width - 2 * PAD, bodyH)
    h.body.viewHeight = bodyH
    h.template.icon:SetSize(12, 12)
    h.whisper.icon:SetSize(16, 16)
    h:Show()
    Detail.Refresh()
    return total
end

-- The anchoring row was collapsed, filtered or removed. Called during
-- RenderList, so do not start another layout pass here.
function Detail.ClearInline()
    inline:Hide()
    inline.reveal = nil
    current = nil
end

-- Public ----------------------------------------------------------------------------------------

-- The DETAILS layout's column comes and goes with the open group: the
-- window arranges again and the list is laid out for its new width.
local function relayout()
    if not ((ns.Layouts.EmbedsDetail() or ns.Layouts.Fieldbook()) and ns.Window.Frame()) then return end
    ns.Window.Arrange()
    ns.Window.RenderList()
end

function Detail.Open(row)
    if not ns.Window.Frame() then return end
    current = row
    if ns.Layouts.Fieldbook() then
        inline.reveal = true
        inline.body:SetVerticalScroll(0)
        inline:Show()
        ns.Window.RenderList()
    elseif ns.Layouts.EmbedsDetail() then
        if p then p:Hide() end
        e:Show()
        relayout()
        Detail.Refresh()
    else
        if not p then create() end
        p:Show()
        Detail.Layout(ns.Layouts.Height())
        Detail.Refresh()
    end
    ns.Window.RefreshRows()
end

function Detail.Close()
    if p then p:Hide() end
    if e then e:Hide() end
    if inline then inline:Hide() end
    local was = current
    current = nil
    if was then
        relayout()
        ns.Window.RefreshRows()
    end
end

-- The layout changed: the open group moves to the other host.
function Detail.Rehost()
    local row = current
    if p then p:Hide() end
    if e then e:Hide() end
    if inline then inline:Hide() end
    current = nil
    if row then Detail.Open(row) end
end

-- The same group again closes the panel; another one switches it.
function Detail.Toggle(row)
    if Detail.OpenID() ~= nil and Detail.OpenID() == row.id then
        Detail.Close()
    else
        Detail.Open(row)
    end
end

-- A new result set: the same group's new row, or the old one as delisted.
function Detail.OnResults(results)
    local id = Detail.OpenID()
    if id == nil then return end   -- plain: our own value
    local built = ns.Window.Built()
    for _, list in ipairs({ built.groups, built.players }) do
        for _, row in ipairs(list) do
            if row.id == id then
                if row.kind ~= "GROUP" or (current.partyGUID and row.partyGUID and current.partyGUID ~= row.partyGUID) then
                    Detail.Close()
                    return
                end
                current = row
                Detail.Refresh()
                return
            end
        end
    end
    -- A local filter removing the row says nothing about its server status.
    for _, result in ipairs(results or {}) do
        if result.id == id then Detail.Close(); return end
    end
    current.delisted = true
    Detail.Refresh()
end

-- One result changed (Window updated its row in place).
function Detail.OnUpdated(row)
    if Detail.OpenID() ~= nil and Detail.OpenID() == row.id then
        current = row
        Detail.Refresh()
    end
end
