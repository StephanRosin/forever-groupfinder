--[[---------------------------------------------------------------------------
Share.lua -- the active profile as a string to pass on, and back.

    FGF1:<value>

A value is n<number>; (a number), b1 / b0 (on, off), s<length>:<text> (a
text, its length in bytes, so any character may follow) or t ... } (a
table: key and value, key and value, then "}").

Decoding is a small reader of exactly this grammar, never loadstring: an
imported string comes from someone else and must not run as code. What it
yields is checked again before anything is applied: only settings the
addon knows, with the type of their default; numbers are clamped to their
range by Settings.Set. Unknown keys are skipped, so a string from a newer
version still imports what this one understands.

Table settings (languages, whisperTemplates) go through a cleaner
below: it receives the decoded data and returns what may be kept, or nil. Other
files may register more with Share.RegisterTable.
-----------------------------------------------------------------------------]]

local ADDON, ns = ...
local Settings = ns.Settings

local Share = {}
ns.Share = Share

Share.PREFIX = "FGF1:"
-- Guards against a string that nests without end.
local MAX_DEPTH = 4

-- Encoding ------------------------------------------------------------------------
local function sortedKeys(t)
    local keys = {}
    for k in pairs(t) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b)
        if type(a) == type(b) then return a < b end
        return type(a) == "number"
    end)
    return keys
end

local encode
function encode(v, out)
    local kind = type(v)
    if kind == "number" then
        out[#out + 1] = "n" .. (v == math.floor(v) and ("%d"):format(v) or ("%.4f"):format(v)) .. ";"
    elseif kind == "boolean" then
        out[#out + 1] = v and "b1" or "b0"
    elseif kind == "string" then
        out[#out + 1] = "s" .. #v .. ":" .. v
    elseif kind == "table" then
        out[#out + 1] = "t"
        for _, k in ipairs(sortedKeys(v)) do
            encode(k, out)
            encode(v[k], out)
        end
        out[#out + 1] = "}"
    end
end

-- Not passed on: which theme is in use and the other themes' sets
-- (Themes.lua). An import replaces the current theme's settings.
local LOCAL = { theme = true, themeSets = true }

-- The active profile: everything it stores (only what differs from the
-- defaults, so the string stays short).
function Share.Export()
    local out, settings = { Share.PREFIX }, {}
    for k, v in pairs(ns.DB()) do
        if not LOCAL[k] then settings[k] = v end
    end
    encode(settings, out)
    return table.concat(out)
end

-- Decoding ------------------------------------------------------------------------
-- Reads one value at position i; returns the value and the next position,
-- or nil on anything that does not fit the grammar.
local decode
function decode(s, i, depth)
    local tag = s:sub(i, i)
    if tag == "n" then
        local j = s:find(";", i + 1, true)
        if not j then return nil end
        local n = tonumber(s:sub(i + 1, j - 1))
        if not n or n ~= n or n == math.huge or n == -math.huge then return nil end
        return n, j + 1
    elseif tag == "b" then
        local flag = s:sub(i + 1, i + 1)
        if flag ~= "0" and flag ~= "1" then return nil end
        return flag == "1", i + 2
    elseif tag == "s" then
        local colon = s:find(":", i + 1, true)
        if not colon then return nil end
        local len = tonumber(s:sub(i + 1, colon - 1))
        if not len or len < 0 or len ~= math.floor(len) or colon + len > #s then return nil end
        return s:sub(colon + 1, colon + len), colon + len + 1
    elseif tag == "t" then
        if depth >= MAX_DEPTH then return nil end
        local t, pos = {}, i + 1
        while s:sub(pos, pos) ~= "}" do
            if pos > #s then return nil end
            local k, v
            k, pos = decode(s, pos, depth + 1)
            if k == nil or type(k) == "table" then return nil end
            v, pos = decode(s, pos, depth + 1)
            if v == nil then return nil end
            t[k] = v
        end
        return t, pos + 1
    end
    return nil
end

-- What may come in: every setting with a default, of the default's type
-- (colours: three or four numbers).
local function sameType(value, default)
    if type(default) == "table" then
        if type(value) ~= "table" then return false end
        for i = 1, #default do
            if type(value[i]) ~= "number" then return false end
        end
        return true
    end
    return type(value) == type(default)
end

-- Settings that take one of a fixed set of values; anything else is skipped.
local ANCHORS = { TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true, RIGHT = true,
    BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true }
local ENUMS = {
    point = ANCHORS,
    relPoint = ANCHORS,
    category = { [2] = true, [114] = true, [116] = true, [118] = true, [120] = true },
    borderStyle = { NONE = true, FLAT = true, GOLD = true },
    bgMode = { SOLID = true, GRADIENT = true, TEXTURE = true },
    layout = { FIELDBOOK = true, SIDEBAR = true, DETAILS = true },
    playerSort = { ROLE = true, LEVEL = true, NEWEST = true },
}
for _, name in ipairs(Settings.TEXT_STYLES) do
    ENUMS[name .. "Flag"] = { [""] = true, OUTLINE = true, THICKOUTLINE = true, SHADOW = true }
end

-- key -> function(value) returning the checked value or nil.
local tables = {}
function Share.RegisterTable(key, clean)
    tables[key] = clean
end

-- Limits for what a string may bring in; a string comes from someone else.
local MAX_LIST, MAX_TEXT = 50, 255

local function text(v, max)
    if type(v) == "string" and #v <= max then return v end
end

-- An array of short strings, or nil when none is left.
local function stringList(v, maxItems, maxLength)
    if type(v) ~= "table" then return nil end
    local list = {}
    for i = 1, maxItems do
        local item = text(v[i], maxLength)
        if item == nil then break end
        list[i] = item
    end
    return #list > 0 and list or nil
end

Share.RegisterTable("languages", function(v) return stringList(v, 16, 8) end)
Share.RegisterTable("playstyles", function(v)
    if type(v) ~= "table" then return nil end
    local list = {}
    for i = 1, 4 do
        local x = v[i]
        if not (type(x) == "number" and x >= 1 and x <= 4 and x == math.floor(x)) then break end
        list[i] = x
    end
    return #list > 0 and list or nil
end)
Share.RegisterTable("whisperTemplates", function(v) return stringList(v, MAX_LIST, MAX_TEXT) end)
-- Values that were renamed: key -> { old = new }.
local RENAMED = { layout = { STACKED = "DETAILS" } }

local function allowed(key, value)
    local enum = ENUMS[key]
    return not enum or enum[value] == true
end

-- The decoded profile, checked; nil and a reason when the string is not
-- one of ours.
function Share.Decode(text)
    if type(text) ~= "string" then return nil, "format" end
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    if text:sub(1, #Share.PREFIX) ~= Share.PREFIX then return nil, "format" end
    local body = text:sub(#Share.PREFIX + 1)
    local value, pos = decode(body, 1, 0)
    if type(value) ~= "table" or pos ~= #body + 1 then return nil, "format" end
    local clean = {}
    for key, v in pairs(value) do
        -- A value renamed since (an old layout): its successor.
        local renamed = RENAMED[key]
        if renamed and renamed[v] then v = renamed[v] end
        local default = Settings.DEFAULTS[key]
        if tables[key] then
            clean[key] = tables[key](v)
        elseif default ~= nil and not LOCAL[key] and sameType(v, default) and allowed(key, v) then
            clean[key] = v
        end
    end
    return clean
end

-- Replaces the active profile with the string's settings. True, or nil and
-- the reason.
function Share.Import(text)
    local clean, why = Share.Decode(text)
    if not clean then return nil, why end
    -- Written in one go, clamped as Settings.Set does, then one change for
    -- everything (as a profile switch), instead of a relayout per key.
    local db = ns.DB()
    for k in pairs(db) do
        if not LOCAL[k] then db[k] = nil end
    end
    for key, v in pairs(clean) do
        v = Settings.Clamp(key, v)
        if not Settings.SameValue(v, Settings.DEFAULTS[key]) then db[key] = v end
    end
    Settings.Changed(nil)
    LibForeverThemes.HubSync()   -- a hub that sets our theme keeps it
    return true
end
