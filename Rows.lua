local ADDON, ns = ...
local L, Settings, Controls, Activities, Media = ns.L, ns.Settings, ns.Controls, ns.Activities, ns.Media
local S = Settings.Get

-- The rows of the result list: dividers ("Groups (3)"), group rows (one
-- line) and player rows (two lines). Rows are pooled per kind and reused;
-- Rows.Layout fills one for an entry and returns its height. Every field of
-- a result row may be nil (Finder turned a secret into nil): each read is
-- checked by type.
local Rows = {}
ns.Rows = Rows

local EDGE_W = 3
local SQUARE_GAP, MIN_SQUARE = 2, 10
Rows.PARTY_SIZE = 5
local RATING_RESERVE, COMMENT_RESERVE = 56, 128
local MAX_SLOTS = 40  -- never expand arbitrary client counts beyond a raid
local AGE_W = 46
local PAD = 6
local PLAYER_LEFT_W = 160
local LEVEL_W = 24
local ACTION_W = 32
local LEADER_W, LEVELS_W, COUNT_W = 96, 38, 30   -- a group row's leader, levels, "2/5"
local MORE_ACT_W = 24                              -- "+n" more activities
local CHIP_GAP = 3
local DIVIDER_H = 18
local TAG_COLOR = { 0.5, 0.82, 1 }
local DELISTED_ALPHA = 0.5
local FREE_ICON_ALPHA = 0.5                -- a free place's role icon
local FREE_EDGE = { 0.78, 0.74, 0.62, 0.9 } -- and its outline
local CLASS_SHEET = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"
local PIN_ATLAS = "Waypoint-MapPin-Untracked"
-- Our own round role badges (Media/IconRole*.tga): Blizzard's finder icons
-- blur when scaled up.
local ROLE_TEXTURE = { TANK = ns.Media.Icon("RoleTank"), HEALER = ns.Media.Icon("RoleHealer"),
    DAMAGER = ns.Media.Icon("RoleDamage") }
local ROLE_ORDER = { "tank", "healer", "dps" }
local ROLE_OF = { tank = "TANK", healer = "HEALER", dps = "DAMAGER" }
-- Members and free slots: tanks, then healers, then damage, then unknown.
Rows.ROLES = { "TANK", "HEALER", "DAMAGER" }
local ROLE_RANK = { TANK = 1, HEALER = 2, DAMAGER = 3 }
local ROLE_LABEL = { tank = "ROLE_TANK", healer = "ROLE_HEALER", dps = "ROLE_DAMAGER",
    TANK = "ROLE_TANK", HEALER = "ROLE_HEALER", DAMAGER = "ROLE_DAMAGER" }
Rows.ROLE_LABEL = ROLE_LABEL

Rows.DIVIDER_H = DIVIDER_H

function Rows.RoleTexture(role) return ROLE_TEXTURE[role] end

-- The slots of a group: { member = m, role = } for every member and
-- { free = true, role = } per free place from the counts' *_REMAINING, all
-- in Rows.SlotOrder: Tank (members, then free), Healer, DPS, unknown.
-- Without counts the free places up to the activity's size have no role
-- (last).
function Rows.Slots(entry)
    local members = type(entry.members) == "table" and entry.members or {}   -- plain: Finder converted the row
    local slots = {}
    for i, m in ipairs(members) do
        local role = type(m.role) == "string" and ROLE_RANK[m.role] and m.role or nil   -- plain: Finder converted the member
        slots[#slots + 1] = { member = m, role = role, index = i }
    end
    local counts = type(entry.counts) == "table" and entry.counts or {}
    local max = Rows.MaxPlayers(entry.activityIDs)
    -- Player info can arrive later than the group size. Keep those places
    -- occupied even when the client has no name or role for them yet.
    local occupied = type(entry.numMembers) == "number" and entry.numMembers or #members   -- plain: Finder converted the count
    for i = #slots + 1, math.min(occupied, MAX_SLOTS) do
        slots[i] = { member = {}, index = i }
    end
    local free = math.max(0, math.min(max, MAX_SLOTS) - #slots)
    -- Raids (UBRS: 10) give every role "size minus that role", not a limit
    -- per role: 6/10 came out as 24 free places. Counts that do not fit the
    -- free places are no role limits; then the free places have no role.
    local remaining, sum = {}, 0
    for _, role in ipairs(Rows.ROLES) do
        local n = counts[role .. "_REMAINING"]
        if type(n) == "number" and n >= 0 then
            remaining[#remaining + 1] = { role = role, n = n }
            sum = sum + n
        end
    end
    if #remaining > 0 and (max == 0 or sum <= free) then
        for _, r in ipairs(remaining) do
            for _ = 1, math.min(r.n, MAX_SLOTS - #slots) do slots[#slots + 1] = { free = true, role = r.role, index = #slots + 1 } end
        end
        -- A raid may also have vacancies without a role requirement.
        free = max > Rows.PARTY_SIZE and free - sum or 0
    end
    for _ = 1, free do slots[#slots + 1] = { free = true, index = #slots + 1 } end
    table.sort(slots, Rows.SlotOrder)
    return slots
end

-- The one order of slots everywhere (rows, details): by role - Tank, Healer,
-- DPS, unknown - and inside a role the members before the free places,
-- then as listed.
function Rows.SlotOrder(a, b)
    local ra, rb = ROLE_RANK[a.role] or 4, ROLE_RANK[b.role] or 4
    if ra ~= rb then return ra < rb end
    local fa, fb = a.free and 1 or 0, b.free and 1 or 0
    if fa ~= fb then return fa < fb end
    return a.index < b.index
end

-- Colours and names -------------------------------------------------------------------

function Rows.ClassColor(classFile)
    if type(classFile) ~= "string" then return 0.6, 0.6, 0.6 end
    if C_ClassColor and C_ClassColor.GetClassColor then
        local c = C_ClassColor.GetClassColor(classFile)
        if c then return c.r, c.g, c.b end
    end
    local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
    if c then return c.r, c.g, c.b end
    return 0.6, 0.6, 0.6
end

function Rows.ClassName(classFile)
    if type(classFile) ~= "string" then return nil end
    local names = LOCALIZED_CLASS_NAMES_MALE
    return names and names[classFile] or classFile
end

local function atlasExists(name)
    if C_Texture and C_Texture.GetAtlasInfo then return C_Texture.GetAtlasInfo(name) ~= nil end
    return true
end

-- The class icon as the combat meter draws it: the finder's own class atlas,
-- else the character-creation sheet.
local function setClassIcon(tex, classFile)
    tex:SetTexCoord(0, 1, 0, 1)
    if type(classFile) ~= "string" then
        tex:Hide()
        return
    end
    local atlas = "groupfinder-icon-class-" .. classFile:lower()
    if atlasExists(atlas) then
        tex:SetAtlas(atlas)
    else
        local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[classFile]
        if not coords then
            tex:Hide()
            return
        end
        tex:SetTexture(CLASS_SHEET)
        tex:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
    end
    tex:Show()
end
Rows.SetClassIcon = setClassIcon

-- "Deadmines, +1": the first activity and how many more.
function Rows.ActivityText(ids)
    if type(ids) ~= "table" or #ids == 0 then return L.UNKNOWN_ACTIVITY end
    local first = Activities.Name(ids[1]) or L.UNKNOWN_ACTIVITY
    if #ids > 1 then return L.ACTIVITY_MORE:format(first, #ids - 1) end
    return first
end

-- What decides on a group at a glance: the leader (name, class), the
-- members' level range and how full it is. Pure; fields may be nil.
function Rows.GroupFacts(entry)
    local members = type(entry.members) == "table" and entry.members or {}   -- plain: Finder converted the row
    local leader = type(entry.leader) == "string" and entry.leader or nil
    local facts = { leader = leader, count = #members, max = Rows.MaxPlayers(entry.activityIDs) }
    if type(entry.numMembers) == "number" then facts.count = entry.numMembers end
    for _, m in ipairs(members) do
        if (m.isLeader == true or (leader ~= nil and m.name == leader)) and not facts.classFile then
            facts.classFile = m.classFile
        end
        if type(m.level) == "number" then
            facts.minLevel = math.min(facts.minLevel or m.level, m.level)
            facts.maxLevel = math.max(facts.maxLevel or m.level, m.level)
        end
    end
    return facts
end


function Rows.MaxPlayers(ids)
    local max = 0
    for _, id in ipairs(type(ids) == "table" and ids or {}) do
        local info = Activities.Info(id)
        if info and info.maxPlayers > max then max = info.maxPlayers end
    end
    return max
end

local function insideLabel(row)
    local goal = row.destination and Activities.Info(row.destination)
    if goal and goal.categoryID ~= 2 then return L.AT_GOAL end
    return L.INSIDE
end

local function roleNames(roles)
    local out = {}
    if type(roles) ~= "table" then return out end
    for _, key in ipairs(ROLE_ORDER) do
        if roles[key] == true then out[#out + 1] = L[ROLE_LABEL[key]] end
    end
    return out
end

local function ageOf(row, elapsed)
    if type(row.age) ~= "number" then return nil end
    return row.age + (elapsed or 0)
end

-- Tooltip ------------------------------------------------------------------------------

-- Mouseover is a short recruiting summary. Shift on entry reveals full
-- free text and all activities, without repeating ratings or locations.
local function preview(text, full)
    if type(text) ~= "string" then return "" end
    text = strtrim((text:gsub("%s+", " ")))
    if full then return text end
    local count = 0
    for at in text:gmatch("()[^\128-\191]") do
        count = count + 1
        if count > 56 then return text:sub(1, at - 1) .. "…" end
    end
    return text
end

local function playerTip(row, add, full)
    local m = type(row.members) == "table" and row.members[1] or {}
    local name = type(row.leader) == "string" and row.leader or L.UNKNOWN_PLAYER
    local label = type(m.level) == "number" and L.TIP_MEMBER:format(name, m.level) or name
    local r, g, b = Rows.ClassColor(m.classFile)
    add(label .. ns.Ratings.Badge(row.leader), { r, g, b }, Rows.ClassName(m.classFile))
    local area = type(row.area) == "string" and row.area ~= "" and row.area or L.UNKNOWN_AREA
    if row.areaCached then area = L.CACHED_AREA:format(area)
    elseif row.inDungeon then area = insideLabel(row) .. " · " .. area
    elseif row.destination then area = L.ZONE_SHORT .. " " .. area end
    local wanted = roleNames(row.roles)
    local roles = #wanted > 0 and L.TIP_WANTED_ROLES:format(table.concat(wanted, ", ")) or L.LOCATION
    add(roles, Controls.TEXT, area, false, row.destination and Controls.GREEN)
    local ids = type(row.activityIDs) == "table" and row.activityIDs or {}   -- plain: Finder converted the row
    local goal = row.target or ids[1]
    local target = goal and Activities.Name(goal) or L.UNKNOWN_ACTIVITY
    if #ids > 1 then target = L.ACTIVITY_MORE:format(target, #ids - 1) end
    add(target, Controls.SearchAccent or Controls.GOLD, row.playstyle and ns.Playstyle.Name(row.playstyle))   -- plain: validated playstyle
    if full and #ids > 1 then
        local extra = {}
        for _, id in ipairs(ids) do
            if id ~= goal then extra[#extra + 1] = Activities.Name(id) or L.UNKNOWN_ACTIVITY end
        end
        add(table.concat(extra, ", "), Controls.TEXT, nil, true)
    end
    local comment = preview(row.comment, full)
    if comment ~= "" then add("«" .. comment .. "»", Controls.TEXT, nil, true) end   -- plain: preview returns a string
    local rating = ns.Ratings.Get(row.leader)
    if rating and rating.note ~= "" then
        add(L.PRIVATE_NOTE .. " · " .. preview(rating.note, full), Controls.ACCENT, nil, true)
    end
    if row.delisted == true then add(L.DELISTED, Controls.RED) end
end

-- The lines of a row's tooltip: { text, color, right, wrap }.
function Rows.TooltipLines(row, elapsed, full)
    local lines = {}
    local function add(text, color, right, wrap, rightColor)
        lines[#lines + 1] = { text = text, color = color or Controls.TEXT, right = right, wrap = wrap, rightColor = rightColor }
    end
    if row.kind == "PLAYER" then
        playerTip(row, add, full)
        return lines
    end
    local names = {}
    for _, id in ipairs(type(row.activityIDs) == "table" and row.activityIDs or {}) do   -- plain: Finder converted the row
        names[#names + 1] = Activities.Name(id) or L.UNKNOWN_ACTIVITY
    end
    add(#names > 0 and table.concat(names, ", ") or L.UNKNOWN_ACTIVITY, Controls.GOLD, nil, true)
    for _, m in ipairs(type(row.members) == "table" and row.members or {}) do
        local name = type(m.name) == "string" and m.name or L.UNKNOWN_PLAYER   -- plain: Finder converted the member
        local left = (type(m.level) == "number" and L.TIP_MEMBER:format(name, m.level) or name) .. ns.Ratings.Badge(m.name)
        local parts = {}
        parts[#parts + 1] = Rows.ClassName(m.classFile)
        local role = type(m.role) == "string" and ROLE_LABEL[m.role]
        if role then parts[#parts + 1] = L[role] end   -- plain: our own lookup
        if type(m.area) == "string" and m.area ~= "" then
            parts[#parts + 1] = row.areaCached and L.CACHED_AREA:format(m.area) or m.area
        end
        local r, g, b = Rows.ClassColor(m.classFile)
        add(left, { r, g, b }, table.concat(parts, " - "))
    end
    if row.stars and row.kind == "GROUP" then
        add(ns.Ratings.Coverage(row), Controls.DIM)
        add(L.LOWEST_MEMBER:format(row.ratedName, ns.Ratings.Score(row.stars)), Controls.GOLD)
        if row.ratedName ~= row.leader then
            local r = ns.Ratings.Get(row.ratedName)
            if r and r.note ~= "" then add(r.note, Controls.TEXT, nil, true) end
        end
    end
    if row.inDungeon then
        add(insideLabel(row) .. " · " .. row.area, Controls.GREEN)
    elseif row.destination then
        add(L.ZONE_HINT:format(Activities.Name(row.destination)), Controls.GREEN, nil, true)
    end
    local wanted = roleNames(row.roles)
    if #wanted > 0 then add(L.TIP_WANTED_ROLES:format(table.concat(wanted, ", ")), Controls.DIM) end
    if type(row.comment) == "string" and row.comment ~= "" then add(row.comment, { 1, 1, 1 }, nil, true) end
    ns.Ratings.AddLines(function(text, color, wrap) add(text, color, nil, wrap) end, row.leader)
    if row.playstyle then add(L.DETAIL_PLAYSTYLE:format(ns.Playstyle.Name(row.playstyle)), Controls.ACCENT) end   -- plain: our own value
    local age = Controls.Age(ageOf(row, elapsed))
    if age then add(L.TIP_AGE:format(age), Controls.DIM) end   -- plain: our formatted text
    if row.delisted == true then add(L.DELISTED, Controls.RED) end
    add(L.TIP_GROUP_CLICKS, Controls.ACCENT, nil, true)
    return lines
end

-- Both row tooltips sit right of the mouse cursor (so the pointer never covers them).
Rows.TOOLTIP_ANCHOR = "ANCHOR_CURSOR_RIGHT"

-- A group slot's tooltip lines: the member's player info, or the free role.
function Rows.SlotTooltipLines(slot)
    if type(slot) ~= "table" then return {} end
    local roleKey = type(slot.role) == "string" and ROLE_LABEL[slot.role]
    local roleText = roleKey and L[roleKey] or nil   -- plain: our own lookup
    if slot.free or type(slot.member) ~= "table" then
        return { { text = roleText and L.DETAIL_FREE:format(roleText) or L.DETAIL_FREE_ANY, color = Controls.DIM } }
    end
    local m = slot.member
    local r, g, b = Rows.ClassColor(m.classFile)
    local lines = { { text = type(m.name) == "string" and m.name or L.UNKNOWN_PLAYER, color = { r, g, b } } }   -- plain: Finder converted the member
    if type(m.level) == "number" then lines[#lines + 1] = { text = L.TIP_SLOT_LEVEL:format(m.level), color = Controls.TEXT } end
    local class = Rows.ClassName(m.classFile)
    if class then lines[#lines + 1] = { text = class, color = { r, g, b } } end   -- plain: our own class lookup
    if roleText then lines[#lines + 1] = { text = roleText, color = Controls.TEXT } end
    if type(m.area) == "string" and m.area ~= "" then lines[#lines + 1] = { text = m.area, color = Controls.DIM } end
    ns.Ratings.AddLines(function(text, color) lines[#lines + 1] = { text = text, color = color } end, m.name)
    return lines
end

function Rows.ShowSlotTooltip(owner, slot)
    GameTooltip:SetOwner(owner, Rows.TOOLTIP_ANCHOR)
    for _, line in ipairs(Rows.SlotTooltipLines(slot)) do
        local c = line.color
        GameTooltip:AddLine(line.text, c[1], c[2], c[3])
    end
    GameTooltip:Show()
end

function Rows.ShowTooltip(owner, row, elapsed)
    GameTooltip:SetOwner(owner, Rows.TOOLTIP_ANCHOR)
    local full = IsShiftKeyDown and IsShiftKeyDown()
    for _, line in ipairs(Rows.TooltipLines(row, elapsed, full)) do
        local c = line.color
        if line.right then
            local right = line.rightColor or { 0.8, 0.8, 0.8 }
            GameTooltip:AddDoubleLine(line.text, line.right, c[1], c[2], c[3], right[1], right[2], right[3])
        else
            GameTooltip:AddLine(line.text, c[1], c[2], c[3], line.wrap)
        end
    end
    GameTooltip:Show()
end

-- Shared pieces ------------------------------------------------------------------------

local function newBase(parent)
    local row = CreateFrame("Button", nil, parent)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:EnableMouse(true)
    row.hover = row:CreateTexture(nil, "BACKGROUND")
    row.hover:SetAllPoints()
    row.hover:SetColorTexture(1, 1, 1, 0.05)
    row.hover:Hide()
    row.open = row:CreateTexture(nil, "BACKGROUND", nil, 1)
    row.open:SetPoint("TOPLEFT")
    row.open:SetPoint("BOTTOMRIGHT")
    row.open:SetColorTexture(Controls.GREEN[1], Controls.GREEN[2], Controls.GREEN[3], 0.08)
    row.edge = row:CreateTexture(nil, "ARTWORK")
    row.edge:SetPoint("TOPLEFT")
    row.edge:SetPoint("BOTTOMLEFT")
    row.edge:SetWidth(EDGE_W)
    row.edge:SetColorTexture(Controls.GREEN[1], Controls.GREEN[2], Controls.GREEN[3], 1)
    row.line = row:CreateTexture(nil, "BORDER")
    row.line:SetPoint("BOTTOMLEFT")
    row.line:SetPoint("BOTTOMRIGHT")
    row.line:SetHeight(1)
    row.line:SetColorTexture(0.11, 0.13, 0.19, 1)
    row.age = Controls.Text(row, "age")
    row.style = Controls.Text(row, "small")   -- the playstyle tag, left of the age
    row.style:SetJustifyH("RIGHT")
    row.age:SetJustifyH("RIGHT")
    row.age:SetWidth(AGE_W)
    row.strike = row:CreateTexture(nil, "OVERLAY")
    row.strike:SetHeight(1)
    row.strike:SetColorTexture(Controls.RED[1], Controls.RED[2], Controls.RED[3], 0.9)
    row:SetScript("OnEnter", function(self)
        self.hover:Show()
        if self.entry then Rows.ShowTooltip(self, self.entry, ns.Window.Elapsed()) end
    end)
    row:SetScript("OnLeave", function(self)
        self.hover:Hide()
        GameTooltip:Hide()
    end)
    row:SetScript("OnClick", function(self, mouse)
        local entry = self.entry
        if not entry then return end
        if mouse == "RightButton" then
            ns.Menu.OpenRowMenu(self, entry)
        elseif entry.kind == "GROUP" then
            ns.Detail.Toggle(entry)
        else
            Rows.Whisper(entry)
        end
    end)
    return row
end

-- Whisper the leader (or the player): a player row's left click; groups
-- open the detail panel instead. Marks seen only with the option
-- "Whispering marks seen".
function Rows.Whisper(entry)
    if entry.delisted or entry.own or type(entry.leader) ~= "string" then return end
    if not ns.Finder.CanContact(entry.id, entry.partyGUID, entry.leader) then return end
    ns.Finder.Whisper(entry.leader)
    ns.Window.Whispered(entry.key)
end

-- The parts of a row that seen / no room / delisted dim: text and icons. The green
-- "room for me" edge, its tint and the selection outline keep full colour.
local function dimmable(row)
    local list = {}
    for _, key in ipairs({ "activity", "leaderName", "levels", "count", "more", "roleSummary", "tag", "comment", "age", "style", "strike", "level", "class", "name", "pin",
        "area", "invite", "score", "ratedMember", "note", "zone", "whisper", "templates" }) do
        if row[key] then list[#list + 1] = row[key] end
    end
    for _, group in ipairs({ row.squares, row.roles, row.chips }) do
        for _, part in ipairs(group or {}) do list[#list + 1] = part end
    end
    return list
end
Rows.Dimmable = dimmable

local function markers(row, entry)
    -- The edge tells rows with room apart; with "Only groups with room for
    -- me" on every row has room, so it says nothing and stays off.
    local open = entry.freeForMe == true and S("markOpenSlot") and entry.kind == "GROUP" and not S("filterMyRole")
    local c = S("openEdgeColor")
    row.edge:SetColorTexture(c[1], c[2], c[3], 1)
    row.open:SetColorTexture(c[1], c[2], c[3], 0.08)
    row.edge:SetShown(open and true or false)
    row.open:SetShown(open and true or false)
    local alpha = 1
    if entry.seen == true then alpha = S("seenAlpha") / 100 end
    -- A group without room for any of my roles dims as a seen one.
    if entry.noRoom == true then alpha = math.min(alpha, S("noRoomAlpha") / 100) end
    if entry.delisted == true then alpha = math.min(alpha, DELISTED_ALPHA) end
    row:SetAlpha(1)
    row.dimmed = alpha
    for _, part in ipairs(dimmable(row)) do part:SetAlpha(alpha) end
end

-- The playstyle tag left of the age; returns the room it takes.
local function styleTag(row, entry)
    local label = entry.playstyle and ns.Playstyle.Short(entry.playstyle)   -- plain: our own value
    Controls.Restyle(row.style, Controls.ACCENT)
    row.style:SetText(label or "")
    row.style:ClearAllPoints()
    row.style:SetPoint("RIGHT", row, "RIGHT", -PAD - AGE_W, 0)
    row.style:SetShown(label ~= nil)
    if not label then return 0 end
    return math.floor(row.style:GetStringWidth() + 6)
end

function Rows.SetAge(row, entry, elapsed)
    if not row.age then return end   -- plain: a font string
    row.age:SetText(Controls.Age(ageOf(entry, elapsed)) or "")
end

-- Dividers ------------------------------------------------------------------------------

local function newDivider(parent)
    local row = CreateFrame("Frame", nil, parent)
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.bg:SetColorTexture(0.08, 0.1, 0.15, 1)
    row.text = Controls.Text(row, "small")
    -- A section header collapses / expands with a click.
    row.chev = row:CreateTexture(nil, "ARTWORK")
    row.chev:SetSize(10, 10)
    row.chev:SetPoint("LEFT", PAD, 0)
    row.chev:SetVertexColor(0.78, 0.59, 0.12)
    row:EnableMouse(true)
    row:SetScript("OnMouseUp", function(self, mouse)
        local e = self.divEntry
        if mouse == "LeftButton" and e and e.onToggle then e.onToggle() end
    end)
    -- The players' divider: "Sort: Role" with a menu of the orders.
    row.sort = Controls.Button(row, { text = "", size = "fixed", height = DIVIDER_H - 2, icon = "ChevronDown",
        onClick = function(self) Rows.OpenSortMenu(self) end, tip = function() return L.TIP_PLAYER_SORT end })
    row.sort:SetPoint("RIGHT", row, "RIGHT", -PAD, 0)
    row.sort:Hide()
    return row
end

function Rows.OpenSortMenu(owner)
    ns.Menu.Open(owner, function(root)
        root:CreateTitle(L.PLAYER_SORT)
        for _, mode in ipairs({ "ZONE", "RATING" }) do
            root:CreateRadio(L["SORT_" .. mode], function(m) return ns.Window.RecruitSort() == m end,
                ns.Window.SetRecruitSort, mode)
        end
        root:CreateDivider()
        for _, mode in ipairs(ns.Results.PLAYER_SORTS) do
            root:CreateRadio(L["PLAYER_SORT_" .. mode], function(m)
                return not ns.Window.RecruitSort() and S("playerSort") == m
            end, function(m)
                if ns.Window.RecruitSort() then ns.Window.SetRecruitSort(nil) end
                Settings.Set("playerSort", m)
            end, mode)
        end
    end)
end

local function layoutDivider(row, entry, width)
    local color = Controls.SearchAccent or { 0.78, 0.59, 0.12 }
    Controls.Restyle(row.text, color)
    row.chev:SetVertexColor(color[1], color[2], color[3])
    row.text:SetText(entry.text)
    row.divEntry = entry
    row:SetSize(width, DIVIDER_H)
    local toggle = entry.onToggle ~= nil
    row.chev:SetShown(toggle)
    if toggle then
        local name = entry.collapsed and "ChevronRight" or "ChevronDown"
        row.chev:SetTexture(Media.ThemedIcon(name))
        -- A theme's own icon is gold already: untinted.
        if Media.ThemeIcon(name) then row.chev:SetVertexColor(1, 1, 1) else row.chev:SetVertexColor(0.78, 0.59, 0.12) end
    end
    row.text:ClearAllPoints()
    row.text:SetPoint("LEFT", toggle and (PAD + 14) or (PAD + 2), 0)
    row.sort:SetShown(entry.sort == true)
    if entry.sort then
        local mode = ns.Window.RecruitSort()
        local title = mode and L["SORT_" .. mode] or L["PLAYER_SORT_" .. S("playerSort")]
        row.sort.label:SetWidth(0)
        row.sort:SetLabel(L.PLAYER_SORT_BUTTON:format(title))
        if row.sort.label:GetStringWidth() + 28 > width - 100 then row.sort:SetLabel(title) end
        row.sort:SetWidth(math.min(width - 100, math.floor(row.sort.label:GetStringWidth() + 28)))
        row.sort.label:SetWidth(row.sort:GetWidth() - 20)
        row.text:SetWidth(width - row.sort:GetWidth() - 20)
    else
        row.text:SetWidth(width - 24)
    end
    return DIVIDER_H
end

-- Groups ---------------------------------------------------------------------------------

local function newSquare(row)
    local sq = CreateFrame("Frame", nil, row)
    sq:SetSize(16, 16)
    sq.fill = sq:CreateTexture(nil, "ARTWORK")
    sq.fill:SetPoint("TOPLEFT", 1, -1)
    sq.fill:SetPoint("BOTTOMRIGHT", -1, 1)
    sq.role = sq:CreateTexture(nil, "OVERLAY")
    sq.role:SetPoint("TOPLEFT", 1, -1)
    sq.role:SetPoint("BOTTOMRIGHT", -1, 1)
    sq.edges = Controls.Outline(sq, { 0, 0, 0, 1 })
    return sq
end
Rows.NewSlot = newSquare

-- One slot: a member's role icon on his class colour, or a free place
-- (dim outline, the wanted role's icon faded).
function Rows.PaintSlot(sq, slot)
    sq.free = slot.free == true
    if slot.role then   -- plain: our own value
        sq.role:SetTexture(ROLE_TEXTURE[slot.role])
        sq.role:SetAlpha(sq.free and FREE_ICON_ALPHA or 1)
        sq.role:Show()
    else
        sq.role:Hide()
    end
    if sq.free then
        -- An empty place: a clear light outline on a faint fill.
        sq.fill:SetColorTexture(1, 1, 1, 0.06)
        sq.fill:Show()
        Controls.PaintOutline(sq.edges, FREE_EDGE)
    else
        local r, g, b = Rows.ClassColor(slot.member and slot.member.classFile)
        sq.fill:SetColorTexture(r, g, b, 0.85)
        sq.fill:Show()
        Controls.PaintOutline(sq.edges, { 0, 0, 0, 1 })
    end
end

-- The slot under the cursor: a cursor in a gap belongs to the nearest slot.
function Rows.SlotIndexAt(rel, count, size, gap)
    if count < 1 then return nil end
    local idx = math.floor((rel - size / 2) / (size + gap) + 0.5) + 1
    return math.max(1, math.min(count, idx))
end

-- One invisible hover zone over all slots (hover only, clicks fall through to
-- the row): the tooltip follows the slot under the cursor and never drops to
-- the row tooltip between two slots.
local function newStrip(row)
    local strip = CreateFrame("Frame", nil, row)
    strip:SetMouseMotionEnabled(true)
    strip:SetMouseClickEnabled(false)   -- left: details, right: menu, on the row
    local function follow()
        local left = strip:GetLeft()
        if not left or not strip.count then return end
        local cx = GetCursorPosition() / strip:GetEffectiveScale()
        local idx = Rows.SlotIndexAt(cx - left, strip.count, strip.size, SQUARE_GAP)
        local slot = idx and row.squares[idx].slot
        if slot and slot ~= strip.shown then
            strip.shown = slot
            Rows.ShowSlotTooltip(row.squares[idx], slot)
        end
    end
    strip:SetScript("OnEnter", function(self)
        row.hover:Show()
        self.shown = nil
        self:SetScript("OnUpdate", follow)
        follow()
    end)
    strip:SetScript("OnLeave", function(self)
        self.shown = nil
        self:SetScript("OnUpdate", nil)
        if row:IsVisible() and row:IsMouseOver() and row.entry then
            Rows.ShowTooltip(row, row.entry, ns.Window.Elapsed())
        else
            GameTooltip:Hide()
        end
    end)
    return strip
end

local function newGroup(parent)
    local row = newBase(parent)
    row.activity = Controls.Text(row, "activity")
    row.activity.sizeKey = "nameSize"   -- the title no larger than a name
    row.leaderName = Controls.Text(row, "name")
    row.score = Controls.Text(row, "small")
    row.ratedMember = Controls.Text(row, "small")
    row.levels = Controls.Text(row, "small")
    row.count = Controls.Text(row, "small")
    row.squares = {}
    row.strip = newStrip(row)
    row.roleSummary = Controls.Text(row, "small")
    row.tag = Controls.Text(row, "small")
    row.comment = Controls.Text(row, "comment")
    row.selected = Controls.Outline(row, Controls.GOLD, "OVERLAY")
    return row
end

-- In a narrow list, summarise occupied roles instead of cutting a raid
-- off after a few members. Vacancies already show in the occupancy fraction.
local function roleSummary(slots)
    local counts, parts = {}, {}
    for _, slot in ipairs(slots) do
        if not slot.free then
            local key = slot.role or "?"   -- plain: validated by Rows.Slots
            counts[key] = (counts[key] or 0) + 1
        end
    end
    for _, role in ipairs(Rows.ROLES) do
        if counts[role] then
            parts[#parts + 1] = "|T" .. ROLE_TEXTURE[role] .. ":0|t" .. counts[role]
        end
    end
    if counts["?"] then parts[#parts + 1] = "?" .. counts["?"] end
    return table.concat(parts, " ")
end

local function layoutSquares(row, entry, x, right)
    local slots = Rows.Slots(entry)
    local columns = math.max(Rows.PARTY_SIZE, #slots)
    local room = right - x - RATING_RESERVE
    if columns > Rows.PARTY_SIZE then
        -- Equal-sized raids share a grid, even with different comments or ratings.
        local withComment = right - x - COMMENT_RESERVE
        if withComment >= columns * (MIN_SQUARE + SQUARE_GAP) then room = withComment end
    end
    local fit = math.floor(room / columns) - SQUARE_GAP
    local compact = #slots > Rows.PARTY_SIZE and fit < MIN_SQUARE
    local count = compact and 0 or #slots
    local size = math.min(S("groupRoleIconSize"), S("rowHeight") - 2, math.max(MIN_SQUARE, fit))
    local pitch = size + SQUARE_GAP
    for i = 1, count do
        local sq = row.squares[i]
        if not sq then
            sq = newSquare(row)
            row.squares[i] = sq
        end
        sq:SetSize(size, size)
        sq:ClearAllPoints()
        sq:SetPoint("LEFT", row, "LEFT", x + (i - 1) * pitch, 0)
        Rows.PaintSlot(sq, slots[i])
        sq.slot = slots[i]
        sq:Show()
    end
    for i = count + 1, #row.squares do
        row.squares[i].slot = nil
        row.squares[i]:Hide()
    end
    local strip = row.strip
    strip.count, strip.size, strip.shown = count, size, nil
    strip:ClearAllPoints()
    strip:SetPoint("TOPLEFT", row, "LEFT", x, size / 2)
    strip:SetSize(math.max(1, count * pitch - SQUARE_GAP), size)
    strip:SetShown(count > 0)
    row.roleSummary:SetText(compact and roleSummary(slots) or "")
    row.roleSummary:SetShown(compact)
    if compact then
        row.roleSummary:ClearAllPoints()
        row.roleSummary:SetPoint("LEFT", row, "LEFT", x, 0)
        row.roleSummary:SetWidth(0)
        local w = math.ceil(row.roleSummary:GetStringWidth())
        if w + PAD > right - x - (entry.stars and RATING_RESERVE or 0) then
            row.roleSummary:Hide()
            return 0
        end
        return w + PAD
    end
    return columns * pitch + 4
end

local function tagText(entry)
    if type(entry.friend) == "number" and entry.friend > 0 then return L.TAG_FRIEND end
    if type(entry.guild) == "number" and entry.guild > 0 then return L.TAG_GUILD end
    return ""
end

local function scoreColor(stars)
    return stars and stars <= ns.Ratings.LOW and Controls.RED or Controls.DIM
end

-- Show the lowest known score beside the party, not beside its leader.
-- Only a warning needs the member name in the list. The tooltip has the breakdown.
local function groupRating(row, entry, x, right)
    row.ratedMember:Hide()
    row.score:Hide()
    if not entry.stars then return x end
    row.ratedMember:SetWidth(0)
    Controls.Restyle(row.score, scoreColor(entry.stars))
    row.score:SetText(ns.Ratings.Score(entry.stars))
    row.score:ClearAllPoints()
    row.score:SetPoint("LEFT", row, "LEFT", x, 0)
    row.score:Show()
    x = x + math.ceil(row.score:GetStringWidth()) + PAD
    if entry.stars <= ns.Ratings.LOW and entry.ratedName and entry.ratedName ~= entry.leader and right - x >= 56 then
        local label = row.ratedMember
        Controls.Restyle(label, Controls.DIM)
        label:SetText(entry.ratedName)
        label:SetWidth(math.min(100, right - x, math.ceil(label:GetStringWidth()) + 2))
        label:ClearAllPoints()
        label:SetPoint("LEFT", row, "LEFT", x, 0)
        label:Show()
        x = x + label:GetWidth() + PAD
    end
    return x
end

local function layoutGroup(row, entry, width, elapsed)
    local h = S("rowHeight")
    row:SetSize(width, h)
    for _, fs in ipairs({ row.activity, row.leaderName, row.levels, row.count, row.roleSummary, row.tag, row.comment, row.age }) do
        Controls.Restyle(fs)
    end
    Controls.Color(row.tag, TAG_COLOR)
    local x = EDGE_W + PAD
    -- The section header names the activity; a group listing more shows
    -- "+n" (the tooltip lists them all).
    local n = type(entry.activityIDs) == "table" and #entry.activityIDs or 0   -- plain: Finder converted the row
    row.activity:ClearAllPoints()
    row.activity:SetPoint("LEFT", row, "LEFT", x, 0)
    row.activity:SetShown(n > 1 and width >= 530)
    if n > 1 then
        row.activity:SetWidth(MORE_ACT_W)
        row.activity:SetText(L.MORE_MEMBERS:format(n - 1))
    end
    if width >= 530 then x = x + MORE_ACT_W + PAD end
    -- Leader (class colour), the members' levels, how full.
    local facts = Rows.GroupFacts(entry)
    row.leaderName:ClearAllPoints()
    row.leaderName:SetPoint("LEFT", row, "LEFT", x, 0)
    row.leaderName:SetText(facts.leader or L.UNKNOWN_PLAYER)
    if S("classColorNames") and facts.classFile then row.leaderName:SetTextColor(Rows.ClassColor(facts.classFile)) end
    local nameW = width < 380 and math.min(78, width - 225) or LEADER_W
    row.leaderName:SetWidth(nameW)
    x = x + nameW + PAD
    local showLevel = width >= 430
    row.levels:SetShown(showLevel)
    if showLevel then
        row.levels:ClearAllPoints()
        row.levels:SetPoint("LEFT", row, "LEFT", x, 0)
        row.levels:SetWidth(LEVELS_W)
        row.levels:SetText(facts.minLevel and (facts.minLevel == facts.maxLevel and tostring(facts.minLevel)
            or L.LEVEL_RANGE:format(facts.minLevel, facts.maxLevel)) or "")
        x = x + LEVELS_W + PAD
    end
    row.count:ClearAllPoints()
    row.count:SetPoint("LEFT", row, "LEFT", x, 0)
    row.count:SetWidth(0)
    -- Measure the same two-digit fraction for every raid in the active font.
    local raid = math.max(facts.max, facts.count) > Rows.PARTY_SIZE
    local label = facts.max > 0 and L.MEMBER_COUNT:format(facts.count, facts.max) or tostring(facts.count)
    row.count:SetJustifyH(raid and "RIGHT" or "LEFT")
    row.count:SetText(raid and L.MEMBER_COUNT:format(MAX_SLOTS, MAX_SLOTS) or label)
    local countW = math.max(COUNT_W, math.ceil(row.count:GetStringWidth()))
    row.count:SetWidth(countW)
    if raid then row.count:SetText(label) end
    x = x + countW + PAD
    local right = width - AGE_W - PAD
    x = x + layoutSquares(row, entry, x, right)
    x = groupRating(row, entry, x, right)
    local tag = tagText(entry)
    row.tag:ClearAllPoints()
    row.tag:SetPoint("LEFT", row, "LEFT", x, 0)
    row.tag:SetText(tag)
    local tagW = row.tag:GetStringWidth() + 6
    row.tag:SetShown(tag ~= "" and x + tagW <= right)
    if row.tag:IsShown() then x = x + tagW end
    local styleW = styleTag(row, entry)
    if x + styleW > right then row.style:Hide(); styleW = 0 end
    row.comment:SetShown(right - x - styleW >= 64)
    row.comment:ClearAllPoints()
    row.comment:SetPoint("LEFT", row, "LEFT", x, 0)
    row.comment:SetWidth(math.max(10, width - x - AGE_W - PAD - styleW))
    row.comment:SetText(type(entry.comment) == "string" and entry.comment or "")   -- plain: Finder converted the row
    row.age:ClearAllPoints()
    row.age:SetPoint("RIGHT", row, "RIGHT", -PAD, 0)
    Rows.SetAge(row, entry, elapsed)
    row.strike:ClearAllPoints()
    row.strike:SetPoint("LEFT", row, "LEFT", EDGE_W + PAD, 0)
    row.strike:SetPoint("RIGHT", row, "RIGHT", -AGE_W - PAD, 0)
    row.strike:SetShown(entry.delisted == true)
    local open = ns.Detail and ns.Detail.OpenID()
    Controls.PaintOutline(row.selected, Controls.SearchAccent or Controls.GOLD)
    for _, t in ipairs(row.selected) do t:SetShown(open ~= nil and open == entry.id) end
    markers(row, entry)
    return h
end

-- Players --------------------------------------------------------------------------------

-- A chip's tooltip: the activity's full name and level range.
function Rows.ShowChipTooltip(chip)
    local info = Activities.Info(chip.activityID)
    GameTooltip:SetOwner(chip, "ANCHOR_RIGHT")
    local name = info and info.name or L.UNKNOWN_ACTIVITY   -- plain: our own cache entry
    GameTooltip:AddLine(name, Controls.GOLD[1], Controls.GOLD[2], Controls.GOLD[3])
    if info and info.minLevel > 0 and info.maxLevel > 0 then
        GameTooltip:AddLine(L.TIP_LEVELS:format(info.minLevel, info.maxLevel), 1, 1, 1)
    end
    GameTooltip:Show()
end

local function newChip(row)
    local chip = CreateFrame("Frame", nil, row)
    chip.bg = chip:CreateTexture(nil, "BACKGROUND")
    chip.bg:SetAllPoints()
    chip.bg:SetColorTexture(Controls.TAG_FILL[1], Controls.TAG_FILL[2], Controls.TAG_FILL[3], Controls.TAG_FILL[4])
    chip.edges = Controls.Outline(chip, S("chipBorderColor"))
    chip.text = Controls.Text(chip, "chip")
    chip.text:SetPoint("CENTER")
    -- Hover only: the full name and levels; clicks go through to the row.
    if chip.SetMouseMotionEnabled then
        chip:SetMouseMotionEnabled(true)
        if chip.SetMouseClickEnabled then chip:SetMouseClickEnabled(false) end
    end
    chip:SetScript("OnEnter", function(self) Rows.ShowChipTooltip(self) end)
    chip:SetScript("OnLeave", function()
        if row:IsVisible() and row:IsMouseOver() and row.entry then
            Rows.ShowTooltip(row, row.entry, ns.Window.Elapsed())
        else
            GameTooltip:Hide()
        end
    end)
    return chip
end

-- Keep the hit target, but only draw the rating control on hover.
local function paintRating(row)
    local b = row.score
    local stars = row.entry and row.entry.stars
    local hovered = b.hover and not b.off
    b.bg:SetShown(hovered or false)
    for _, edge in ipairs(b.edges) do edge:SetShown(hovered or false) end
    b.label:SetShown(stars ~= nil or (not b.off and (hovered or row.hover:IsShown())))
end

local function newPlayer(parent)
    local row = newBase(parent)
    row.roles = {}
    for i in ipairs(ROLE_ORDER) do row.roles[i] = row:CreateTexture(nil, "ARTWORK") end
    row.level = Controls.Text(row, "level")
    row.level:SetJustifyH("CENTER")
    row.class = row:CreateTexture(nil, "ARTWORK")
    row.name = Controls.Text(row, "name")
    row.pin = row:CreateTexture(nil, "ARTWORK")
    row.pin:SetSize(12, 12)
    row.pin:SetAtlas(PIN_ATLAS)
    row.area = Controls.Text(row, "location")
    row.chips = {}
    row.more = Controls.Text(row, "chip")
    row.comment = Controls.Text(row, "comment")
    row.invite = Controls.Button(row, { text = L.INVITE, icon = "Invite", iconOnly = true, width = ACTION_W, size = "row",
        tip = function(self) return self.leader and L.TIP_COLUMN_INVITE:format(self.leader) or L.INVITE end,
        onClick = function(self, button)
            if button ~= "RightButton" and self.leader and row.entry then ns.Column.Invite(row.entry) end
        end })
    local function templates(owner)
        if row.entry then ns.Menu.Open(owner, function(root) ns.Menu.AddWhisperTemplates(root, row.entry) end) end
    end
    row.templates = Controls.Button(row, { icon = "ChevronDown", width = 19, size = "row",
        tip = function() return L.MENU_WHISPER_TEMPLATE end, onClick = templates })
    row.whisper = Controls.Button(row, { text = "", icon = "Whisper", iconOnly = true, width = ACTION_W, size = "row",
        tip = function() return L.WHISPER_HELP end,
        onClick = function(owner, button)
            if not row.entry then return end
            if button == "RightButton" then
                templates(owner)
            else
                Rows.Whisper(row.entry)
            end
        end })
    row.score = Controls.Chip(row, { text = "", onClick = function()
        if row.entry and row.entry.leader then ns.Ratings.Open(row.entry.leader) end
    end, tip = function()
        local entry = row.entry
        local rating = entry and ns.Ratings.Get(entry.leader)
        if not entry or type(entry.leader) ~= "string" then return L.RATING_MENU end
        local value = rating and ns.Ratings.Score(rating.stars) or L.UNRATED
        local note = rating and rating.note ~= "" and ("\n" .. rating.note) or ""
        return entry.leader .. "  " .. value .. note .. "\n" .. L.RATE_MEMBER
    end })
    local function refreshRating() paintRating(row) end
    row:HookScript("OnEnter", refreshRating)
    row:HookScript("OnLeave", refreshRating)
    row.score:HookScript("OnEnter", refreshRating)
    row.score:HookScript("OnLeave", refreshRating)
    row.note = Controls.Text(row, "small")
    row.zone = Controls.Text(row, "small")
    return row
end

-- The role column's icon size and width for a row height: one role fills
-- the height (or the playerRoleIconSize setting), two or three sit side by
-- side, smaller.
function Rows.RoleColumn(h, n)
    local set = S("playerRoleIconSize")
    local big = set > 0 and set or math.max(12, h - 6)
    local size = n <= 1 and big or (n == 2 and math.floor(big * 0.75) or math.floor(big * 0.6))
    return size, math.floor(big * 1.8)
end

local function layoutRoles(row, entry, x, h, y)
    local wanted = {}
    for i, key in ipairs(ROLE_ORDER) do
        if type(entry.roles) == "table" and entry.roles[key] == true then wanted[#wanted + 1] = i end
    end
    local size, colW = Rows.RoleColumn(h, #wanted)
    local start = x + math.floor((colW - #wanted * size - (#wanted - 1)) / 2)
    for _, tex in ipairs(row.roles) do tex:Hide() end
    for k, i in ipairs(wanted) do
        local tex = row.roles[i]
        tex:SetTexture(ROLE_TEXTURE[ROLE_OF[ROLE_ORDER[i]]])
        tex:SetSize(size, size)
        tex:ClearAllPoints()
        tex:SetPoint("LEFT", row, "LEFT", start + (k - 1) * (size + 1), y or 0)
        tex:Show()
    end
    row.shownRoles = #wanted
    return colW
end

-- The activity chips flow over both lines of the right side; "+n" counts
-- the ones that do not fit. Returns where line 2 is free from (nil when the
-- chips use only line 1).
local MORE_W = 24
local function layoutChips(row, entry, x, top, bottom, w)
    local ids = type(entry.activityIDs) == "table" and entry.activityIDs or {}   -- plain: Finder converted the row
    local line, used, shown, used2 = 1, 0, 0, nil
    row.more:Show()
    local border = S("chipBorderColor")
    for i, id in ipairs(ids) do
        local chip = row.chips[i] or newChip(row)
        row.chips[i] = chip
        Controls.Restyle(chip.text)
        Controls.PaintOutline(chip.edges, border)
        chip.activityID = id
        chip.text:SetText(ns.Abbrev.Chip(id))
        local cw = math.floor(chip.text:GetStringWidth() + 10 + 0.5)
        local last = i == #ids
        local room = w - used - (line == 2 and not last and MORE_W or 0)
        if cw > room and used > 0 and line == 1 then
            line, used = 2, 0
            room = w - (not last and MORE_W or 0)
        end
        if cw > room and used > 0 then
            -- Do not allocate widgets for the remaining hidden activities.
            break
        end
        cw = math.min(cw, room)
        chip.text:SetWidth(cw - 6)
        chip:SetSize(cw, 14)
        chip:ClearAllPoints()
        chip:SetPoint("TOPLEFT", row, "TOPLEFT", x + used, line == 1 and top or bottom)
        chip:Show()
        used, shown = used + cw + CHIP_GAP, shown + 1
        if line == 2 then used2 = used end
    end
    for i = shown + 1, #row.chips do row.chips[i]:Hide() end
    row.more:ClearAllPoints()
    row.more:SetPoint("TOPLEFT", row, "TOPLEFT", x + used, (line == 1 and top or bottom) - 1)
    row.more:SetText(#ids > shown and L.MORE_MEMBERS:format(#ids - shown) or "")
    row.shownChips, row.chipLines = shown, line
    if #ids > shown then used2 = w end
    return used2
end

-- In recruitment view keep actions in fixed columns. The name, personal
-- rating and reported location must survive even the narrowest sidebar.
function Rows.RecruitHeight(width)
    local narrow = width < 680
    local h = math.max(S("playerRowHeight"), 2 * math.max(18, S("nameSize") + 3, S("locationSize") + 3) + 6)
    if narrow then h = h + math.max(28, Controls.ButtonHeight() + 4) end
    return h, narrow
end

-- Compact rows keep dungeon tags and comments. Very small windows use the
-- three-line player layout to keep the name and both actions readable.
local function compact(width)
    return ns.Window.View() == "ALL" and width >= 480
end

function Rows.PlayerHeight(width)
    if not compact(width) then return (Rows.RecruitHeight(width)) end
    return math.max(S("playerRowHeight"), S("nameSize") + S("locationSize") + 8, 34)
end

local function playerActions(row, entry, width, y)
    local name = entry.leader
    local usable = type(name) == "string" and name ~= "" and not entry.delisted and not entry.own
    row.invite.leader = usable and name or nil   -- plain: Finder converted this player
    row.invite:SetLabel(L.INVITE)
    row.whisper:SetLabel(L.MENU_WHISPER)
    local right = width - PAD
    local arrow = row.templates
    local muted = ns.Layouts.Fieldbook() or ns.Window.View() == "ALL"
    arrow:SetShown(width >= 720)
    if arrow:IsShown() then
        arrow.muted = muted
        arrow:SetOff(not usable, entry.delisted and L.DELISTED or L.UNKNOWN_PLAYER)
        arrow.icon:ClearAllPoints()
        arrow.icon:SetPoint("CENTER", arrow, "CENTER")
    end
    for _, b in ipairs({ row.invite, row.whisper }) do
        if b == row.whisper and arrow:IsShown() then
            right = right - arrow:GetWidth()
            arrow:ClearAllPoints()
            arrow:SetPoint("LEFT", row, "LEFT", right, y)
            right = right - 1
        end
        right = right - ACTION_W
        b:ClearAllPoints()
        b:SetPoint("LEFT", row, "LEFT", right, y)
        b.muted = muted
        b:SetOff(not usable, entry.delisted and L.DELISTED or L.UNKNOWN_PLAYER)
        b:Show()
        right = right - PAD
    end
    return right
end

local SCORE_W = 30
local function playerRating(row, entry, x, y)
    row.score:ClearAllPoints()
    row.score:SetPoint("LEFT", row, "LEFT", x, math.min(y, (row:GetHeight() - row.score:GetHeight()) / 2))
    row.score:SetWidth(SCORE_W)
    row.score:SetLabel(entry.stars and ns.Ratings.Score(entry.stars) or ns.Ratings.RateIcon())
    row.score:SetOff(type(entry.leader) ~= "string" or entry.own, L.UNKNOWN_PLAYER)
    Controls.Color(row.score.label, scoreColor(entry.stars))
    paintRating(row)
end

-- The class icon occupies its own column spanning both text lines.
local function playerClass(row, member, x, center)
    local size = S("classIconSize")
    setClassIcon(row.class, member.classFile)
    row.class:SetSize(size, size)
    row.class:ClearAllPoints()
    row.class:SetPoint("LEFT", row, "LEFT", x, center)
    return x + size + PAD
end

-- The Fieldbook target is already visible above the list. Only suppress
-- a confirmed match, never another goal while a search is in progress.
local function additionalGoals(entry)
    if not ns.Layouts.Fieldbook() or not entry.target then return nil end
    local checked = ns.Window.Checked()
    if next(checked) ~= entry.target or next(checked, entry.target) then return nil end
    return math.max(0, #entry.activityIDs - 1)
end

local function goalLabel(entry, extra)
    if extra == 1 then return L.EXTRA_GOAL end
    if extra then return extra > 0 and L.EXTRA_GOALS:format(extra) or "" end
    return (entry.target and Activities.Name(entry.target)) or Rows.ActivityText(entry.activityIDs)
end

local function recruitRow(row, entry, width, elapsed)
    local h, narrow = Rows.RecruitHeight(width)
    row:SetSize(width, h)
    local function place(part, x, y, w)
        part:ClearAllPoints()
        part:SetPoint("LEFT", row, "LEFT", x, y)
        if w then part:SetWidth(math.max(1, w)) end
        part:Show()
    end
    local m = entry.members[1] or {}
    local name = entry.leader
    local rating = ns.Ratings.Get(name)
    local area = entry.area
    if type(area) ~= "string" or area == "" then area = L.UNKNOWN_AREA end
    local note = rating and rating.note ~= "" and rating.note or nil
    Controls.Restyle(row.note, Controls.DIM)
    row.note:SetText(note or "")
    row.style:Hide()
    row.more:Hide()
    for _, c in ipairs(row.chips) do c:Hide() end
    local left = PAD + EDGE_W
    local y = narrow and math.floor(math.max(28, Controls.ButtonHeight() + 4) / 2) or 0
    local x = left + layoutRoles(row, entry, left, S("playerRowHeight"), y)
    local gap = math.max(10, math.ceil((S("nameSize") + 3) / 2))
    row.level:SetText(type(m.level) == "number" and tostring(m.level) or "")
    place(row.level, x, y, LEVEL_W)
    x = playerClass(row, m, x + LEVEL_W + 4, y)
    local nameW = math.min(narrow and 185 or 145, width - x - SCORE_W - 14)
    local scoreX = x + nameW
    local nameY = y + ((narrow or note) and gap or 0)
    place(row.name, x, nameY, nameW - 4)
    row.name:SetText(type(name) == "string" and name or L.UNKNOWN_PLAYER)   -- plain: Finder converted this player
    if S("classColorNames") then row.name:SetTextColor(Rows.ClassColor(m.classFile)) end
    playerRating(row, entry, math.min(scoreX, x + 4 + row.name:GetStringWidth()), nameY)
    local actionsY = narrow and (-h / 2 + Controls.ButtonHeight() / 2 + 3) or 0
    local right = playerActions(row, entry, width, actionsY)
    local extraGoals = additionalGoals(entry)
    local goal = goalLabel(entry, extraGoals)
    local comment = type(entry.comment) == "string" and strtrim(entry.comment) or ""   -- plain: Finder converted the row
    local areaX = narrow and x or scoreX + SCORE_W + 12
    -- Reserve room for the destination before expanding the location column.
    local space = right - AGE_W - areaX - 2 * PAD
    local goalWidth = extraGoals and 138 or 100
    local areaW = narrow and (scoreX - x - 4) or math.min(196, math.max(90, space - goalWidth))
    local areaY = y - ((narrow or entry.destination) and gap or 0)
    place(row.pin, areaX, areaY)
    place(row.area, areaX + 16, areaY, areaW - 16)
    row.area:SetText(entry.areaCached and L.CACHED_AREA:format(area) or area)
    Controls.Color(row.area, entry.destination and Controls.GREEN or Controls.TEXT)
    Controls.Restyle(row.zone, entry.destination and Controls.GREEN or Controls.DIM)
    if entry.destination and not narrow then
        local zone = L.ENTRANCE_ZONE
        if entry.inDungeon then zone = insideLabel(entry)
        elseif not extraGoals then zone = L.ZONE_MATCH:format(ns.Abbrev.For(Activities.Info(entry.destination))) end
        row.zone:SetText(zone)
    end
    if narrow then
        row.zone:Hide()
        if entry.destination then
            row.area:SetText((entry.inDungeon and (insideLabel(entry) .. " ·") or L.ZONE_SHORT) .. " " .. area)
        end
        place(row.age, PAD, actionsY, AGE_W)
        place(row.note, PAD * 2 + AGE_W, actionsY, right - PAD * 2 - AGE_W)
        row.note:SetShown(note ~= nil and right - PAD * 2 - AGE_W >= 38)
        row.comment:Hide()
        local extra = scoreX + SCORE_W + PAD
        if width - extra > 84 then
            if goal ~= "" then
                row.style:SetJustifyH("LEFT")
                row.style:SetText(goal)
                Controls.Restyle(row.style, Controls.ACCENT)
                place(row.style, extra, y, width - extra - PAD)
            elseif comment ~= "" then
                row.comment:SetText(comment)
                place(row.comment, extra, y, width - extra - PAD)
            end
        end
    else
        if entry.destination then place(row.zone, areaX, gap, areaW) else row.zone:Hide() end
        place(row.age, right - AGE_W, 0, AGE_W)
        place(row.note, x, -gap, nameW)
        row.note:SetShown(note ~= nil)
        local extra = areaX + areaW + PAD
        local available = right - extra - AGE_W - PAD
        row.comment:Hide()
        if available >= 60 then
            local hasComment = comment ~= ""   -- plain: trimmed string
            if goal ~= "" then
                row.style:SetJustifyH("LEFT")
                row.style:SetText(goal)
                Controls.Restyle(row.style, Controls.ACCENT)
                place(row.style, extra, hasComment and gap or 0, available)
            end
            if hasComment then
                row.comment:SetText(comment)
                local wrap = goal == "" and h >= 2 * (S("commentSize") + 3)
                row.comment:SetWordWrap(wrap)
                row.comment:SetMaxLines(wrap and 2 or 1)
                place(row.comment, extra, goal ~= "" and -gap or 0, available)
            end
        end
    end
    Rows.SetAge(row, entry, elapsed)
    row.strike:ClearAllPoints()
    row.strike:SetPoint("LEFT", row, "LEFT", PAD, y)
    row.strike:SetPoint("RIGHT", row, "RIGHT", -PAD, y)
    row.strike:SetShown(entry.delisted == true)
    markers(row, entry)
    return h
end

local function layoutPlayer(row, entry, width, elapsed)
    for _, fs in ipairs({ row.name, row.level, row.area, row.more, row.comment, row.age }) do Controls.Restyle(fs) end
    row.comment:SetWordWrap(false)
    row.comment:SetMaxLines(1)
    if not compact(width) then return recruitRow(row, entry, width, elapsed) end
    local h = Rows.PlayerHeight(width)
    row:SetSize(width, h)
    row.note:Hide()
    row.zone:Hide()
    local right = playerActions(row, entry, width, 0)
    local style = entry.playstyle and ns.Playstyle.Short(entry.playstyle)   -- plain: validated playstyle
    Controls.Restyle(row.style, Controls.ACCENT)
    row.style:SetText(style or "")
    row.style:SetJustifyH("RIGHT")
    row.style:SetWidth(0)
    local metaW = math.max(AGE_W, math.min(84, row.style:GetStringWidth() + 2))
    row.style:ClearAllPoints()
    row.style:SetPoint("RIGHT", row, "LEFT", right, type(entry.age) == "number" and 8 or 0)
    row.style:SetWidth(metaW)
    row.style:SetShown(style ~= nil)
    row.age:ClearAllPoints()
    row.age:SetPoint("RIGHT", row, "LEFT", right, style and -8 or 0)
    Rows.SetAge(row, entry, elapsed)
    right = right - metaW - PAD
    local first = type(entry.members) == "table" and entry.members[1] or {}
    local top, bottom = -math.floor(h / 2) + 16, -math.floor(h / 2) - 1
    -- Role column, the level beside it.
    local x = EDGE_W + PAD
    x = x + layoutRoles(row, entry, x, S("playerRowHeight"))
    row.level:ClearAllPoints()
    row.level:SetPoint("LEFT", row, "LEFT", x, 0)
    row.level:SetWidth(LEVEL_W)
    row.level:SetText(type(first.level) == "number" and tostring(first.level) or "")
    x = x + LEVEL_W + PAD
    -- Name (class icon, class colour) over the location.
    local nx = playerClass(row, first, x, 0)
    row.name:SetText(type(entry.leader) == "string" and entry.leader or L.UNKNOWN_PLAYER)
    local area = type(entry.area) == "string" and entry.area ~= "" and entry.area or L.UNKNOWN_AREA
    if entry.areaCached then area = L.CACHED_AREA:format(area)
    elseif entry.inDungeon then area = insideLabel(entry) .. " · " .. area
    elseif entry.destination then area = L.ZONE_SHORT .. " " .. area end
    row.area:SetText(area)
    Controls.Color(row.area, entry.destination and Controls.GREEN or Controls.TEXT)
    -- Leave a full chip and the score reachable at every width.
    local desired = width >= 720 and S("abbreviate") and 194 or PLAYER_LEFT_W
    local leftW = math.min(desired, right - x - SCORE_W - PAD - 56)
    row.name:ClearAllPoints()
    row.name:SetPoint("TOPLEFT", row, "TOPLEFT", nx, top)
    row.name:SetWidth(math.max(1, x + leftW - nx))
    if S("classColorNames") then row.name:SetTextColor(Rows.ClassColor(first.classFile)) end
    row.pin:ClearAllPoints()
    row.pin:SetPoint("TOPLEFT", row, "TOPLEFT", nx, bottom)
    row.area:ClearAllPoints()
    row.area:SetPoint("TOPLEFT", row, "TOPLEFT", nx + 15, bottom)
    row.area:SetWidth(math.max(1, x + leftW + SCORE_W - nx - 15))
    if entry.destination and row.area:GetStringWidth() > row.area:GetWidth() then
        row.area:SetText(entry.area)
    end
    -- Chips over the comment.
    playerRating(row, entry, math.min(x + leftW, nx + row.name:GetStringWidth() + 4), top + h / 2 - 7)
    local bx = x + leftW + SCORE_W + PAD
    local bw = right - bx
    -- The comment after the chips on line 2 while room remains (cut off
    -- with "..."), else only in the tooltip.
    local extra = additionalGoals(entry)
    row.more:SetWidth(0)
    local used2 = 0
    if extra then
        for _, chip in ipairs(row.chips) do chip:Hide() end
        row.shownChips, row.chipLines = 0, 0
        row.more:ClearAllPoints()
        row.more:SetPoint("LEFT", row, "LEFT", bx, 0)
        row.more:SetText(goalLabel(entry, extra))
        row.more:SetShown(extra > 0)
        if extra > 0 then
            used2 = math.min(bw, row.more:GetStringWidth() + PAD)
            row.more:SetWidth(math.max(1, used2 - PAD))
        end
    else
        used2 = layoutChips(row, entry, bx, top, bottom, bw) or 0
    end
    local roomLeft = bw - used2
    row.comment:ClearAllPoints()
    local comment = type(entry.comment) == "string" and strtrim(entry.comment) or ""   -- plain: Finder converted the row
    local showComment = roomLeft >= 40 and comment ~= ""   -- plain: trimmed string
    row.comment:SetPoint("LEFT", row, "LEFT", bx + used2, row.shownChips > 0 and -8 or 0)
    row.comment:SetWidth(math.max(1, roomLeft))
    row.comment:SetText(comment)
    row.comment:SetShown(showComment)
    if row.chipLines == 1 and not showComment then
        local dx = bx
        for i = 1, row.shownChips do
            local chip = row.chips[i]
            chip:ClearAllPoints()
            chip:SetPoint("LEFT", row, "LEFT", dx, 0)
            dx = dx + chip:GetWidth() + CHIP_GAP
        end
    end
    row.strike:ClearAllPoints()
    row.strike:SetPoint("LEFT", row, "LEFT", nx, 0)
    row.strike:SetPoint("RIGHT", row, "LEFT", right, 0)
    row.strike:SetShown(entry.delisted == true)
    markers(row, entry)
    return h
end

-- Pools ----------------------------------------------------------------------------------

local MAKERS = { DIVIDER = newDivider, GROUP = newGroup, PLAYER = newPlayer }
local LAYOUTS = { DIVIDER = layoutDivider, GROUP = layoutGroup, PLAYER = layoutPlayer }

-- A pool of rows on parent: Acquire(kind) hands out a free row of that kind
-- (made once, reused afterwards); ReleaseAll hides every row.
function Rows.NewPool(parent)
    local pool = { free = {}, used = {}, made = 0 }
    function pool.Acquire(self, kind)
        self.free[kind] = self.free[kind] or {}
        local row = table.remove(self.free[kind])
        if not row then
            row = MAKERS[kind](parent)
            row.kind = kind
            self.made = self.made + 1
        end
        self.used[#self.used + 1] = row
        row:Show()
        return row
    end
    function pool.Release(self, row)
        row:Hide()
        row.entry = nil
        row.divEntry = nil
        if row.hover then row.hover:Hide() end
        if row.kind == "PLAYER" then row.score.hover = nil end
        table.insert(self.free[row.kind], row)
    end
    function pool.ReleaseAll(self)
        for _, row in ipairs(self.used) do self:Release(row) end
        self.used = {}
    end
    return pool
end

-- Fills row for entry; returns its height.
function Rows.Layout(row, entry, width, elapsed)
    if row.kind ~= "DIVIDER" then row.entry = entry end
    return LAYOUTS[row.kind](row, entry, width, elapsed)
end
