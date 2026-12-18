local ADDON, ns = ...

-- My listing: state and countdown, the leader's missing roles and
-- the way to Blizzard's own comment field. The addon never writes the
-- comment itself: the client only lets the player do that, and only with an
-- authenticator. No C_LFGList call here; Finder does that.

local Finder, Activities = ns.Finder, ns.Activities
local Listing = {}
ns.Listing = Listing

local warners = {}
local anchor = nil      -- { base = seconds left when the entry was read, at = GetTime() }
local warned = false

-- State ----------------------------------------------------------------------------
local function remainingOf(entry)
    local base = entry and entry.duration
    if type(base) ~= "number" then return nil end
    if not anchor then anchor = { base = base, at = GetTime() } end
    return math.max(0, anchor.base - (GetTime() - anchor.at))
end

local function checkWarning(remaining)
    if remaining == nil or warned then return end
    if remaining < ns.Settings.Get("expiryWarnMinutes") * 60 then
        warned = true
        for _, fn in ipairs(warners) do pcall(fn, remaining) end
    end
end

-- Call from a timer or the window's update; fires the warning once.
function Listing.Tick()
    local remaining = remainingOf(Finder.ActiveEntry())
    checkWarning(remaining)
    return remaining
end

function Listing.State()
    local entry = Finder.ActiveEntry()
    if not entry then return { active = false, activityIDs = {}, comment = "", roles = Listing.roles } end
    local remaining = remainingOf(entry)
    checkWarning(remaining)
    return { active = true, activityIDs = entry.activityIDs, comment = entry.comment or "", remaining = remaining, roles = Listing.roles }   -- plain: Finder converted the entry
end

function Listing.Comment()
    local entry = Finder.ActiveEntry()
    return entry and entry.comment or ""   -- plain: Finder converted it
end

function Listing.OnExpiryWarning(fn)
    warners[#warners + 1] = fn
end

-- A light ticker keeps the warning working with the window closed. It runs only
-- while a listing is active and never searches or posts.
local TICK_SECONDS = 5
local ticker = nil

local function stopTicker()
    if ticker then ticker:Cancel(); ticker = nil end
end

local function syncTicker(active)
    if not active then return stopTicker() end
    if ticker or not (C_Timer and C_Timer.NewTicker) then return end
    ticker = C_Timer.NewTicker(TICK_SECONDS, function() Listing.Tick() end)
end

function Listing.Ticking() return ticker ~= nil end

-- A new or updated entry restarts the countdown; no entry resets everything.
local function reanchor()
    local entry = Finder.ActiveEntry()
    if entry and type(entry.duration) == "number" then
        local fresh = not anchor or entry.duration > remainingOf(entry) + 1
        anchor = { base = entry.duration, at = GetTime() }
        if fresh then warned = false end
        checkWarning(remainingOf(entry))
    else
        anchor, warned, Listing.roles = nil, false, nil
    end
    syncTicker(entry ~= nil)
end
Finder.On("ACTIVE_ENTRY", reanchor)
Finder.On("EXPIRED", function() anchor, warned, Listing.roles = nil, false, nil; stopTicker() end)

-- Posting ---------------------------------------------------------------------------
-- Click path only. An existing listing is updated, which keeps its comment.
function Listing.Post(activityIDs, roles, playstyle)
    if type(activityIDs) ~= "table" or #activityIDs == 0 then return false end
    local ok = Finder.CreateOrUpdate({ activityIDs = activityIDs, roles = roles, generalPlaystyle = playstyle })
    if ok then Listing.roles = roles end
    return ok
end

function Listing.Remove()
    Finder.Remove()
    anchor, warned, Listing.roles = nil, false, nil
    stopTicker()
end

-- Comment ---------------------------------------------------------------------------
function Listing.CanComment(categoryID)
    return Finder.CanComment(categoryID or ns.Settings.Get("category"))
end

-- Opens Blizzard's listing tab, where the player types the comment. Returns
-- "OPENED", or "UNAVAILABLE" (no authenticator or no Blizzard finder).
function Listing.OpenCommentEditor(categoryID)
    if not Listing.CanComment(categoryID) then return "UNAVAILABLE" end
    if C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn, "Blizzard_GroupFinder_VanillaStyle") end
    if type(LFGVanilla_ShowFrame) ~= "function" then return "UNAVAILABLE" end
    ns.Blizzard.PassThrough(LFGVanilla_ShowFrame, 1)   -- our own opening: the hooks stand aside
    return "OPENED"
end

-- Whisper templates -------------------------------------------------------------------
-- {role} (my selected roles, "Tank/Damage") {level} {class} {activity}; activityID defaults to the first of my listing.
function Listing.Expand(text, activityID)
    if type(text) ~= "string" then return "" end
    if activityID == nil then   -- plain: an id from our own list
        local entry = Finder.ActiveEntry()
        activityID = entry and entry.activityIDs[1]
    end
    local values = {
        role = ns.Roles.Text(),
        level = tostring(UnitLevel("player") or ""),
        class = (UnitClass and (UnitClass("player"))) or "",
        activity = activityID and Activities.Name(activityID) or "",   -- plain: an id from our own list
    }
    return (text:gsub("{(%a+)}", function(key)
        local v = values[key]
        if v == nil then return nil end
        return v
    end))
end

-- Leader help -------------------------------------------------------------------------
local WANTED = {
    [5] = { TANK = 1, HEALER = 1, DAMAGER = 3 },
    [10] = { TANK = 2, HEALER = 3, DAMAGER = 5 },
    [20] = { TANK = 2, HEALER = 5, DAMAGER = 13 },
    [40] = { TANK = 4, HEALER = 10, DAMAGER = 26 },
}

local function groupUnits()
    local units = {}
    local n = (GetNumGroupMembers and GetNumGroupMembers()) or 0
    if n < 1 then return { "player" } end
    if IsInRaid and IsInRaid() then
        for i = 1, n do units[#units + 1] = "raid" .. i end
    else
        units[1] = "player"
        for i = 1, n - 1 do units[#units + 1] = "party" .. i end
    end
    return units
end

-- nil unless I lead a group and know the activity.
function Listing.Missing(activityID)
    if not (UnitIsGroupLeader and UnitIsGroupLeader("player")) then return nil end
    local info = Activities.Info(activityID)
    local max = info and info.maxPlayers
    if type(max) ~= "number" or max < 1 then return nil end
    local units = groupUnits()
    local have = { TANK = 0, HEALER = 0, DAMAGER = 0 }
    for _, unit in ipairs(units) do
        local role = UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit)
        if have[role] then have[role] = have[role] + 1 end
    end
    local want = WANTED[max]
    local missing = { open = math.max(0, max - #units), unknown = #units - have.TANK - have.HEALER - have.DAMAGER }
    if want then
        for role, n in pairs(want) do missing[role] = math.max(0, n - have[role]) end
    else
        missing.TANK, missing.HEALER = 0, 0
        missing.DAMAGER = math.max(0, max - #units)
    end
    return missing
end
