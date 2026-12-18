local ADDON, ns = ...
local L, Settings = ns.L, ns.Settings
local S = Settings.Get

-- The options window, built like Forever Unit Frames' (Style.lua and
-- Widgets.lua are the same): a title bar, the pages on the left with the
-- language at the bottom, the chosen page on the right, a footer. Opened
-- by /fgf options; the page under Interface Options -> AddOns only has a
-- button to open it. (The finder's own window is ns.Window.)
local Options = {}
ns.Options = Options

local Style, Widgets = ns.Style, ns.Widgets

local function num(key, label, unit, step)
    local range = Settings.RANGES[key]
    return {
        key = key, label = label, min = range[1], max = range[2], step = step or 1, unit = unit or "px",
        get = function() return S(key) end,
        set = function(v) Settings.Set(key, v) end,
    }
end

local function check(key, label)
    return {
        key = key, type = "check", label = label,
        get = function() return S(key) end,
        set = function(v) Settings.Set(key, v) end,
    }
end

-- A dropdown over fixed values, labelled prefix .. value.
local function choice(key, label, values, prefix)
    return {
        key = key, type = "select", label = label,
        choices = function()
            local list = {}
            for _, v in ipairs(values) do list[#list + 1] = { label = L[prefix .. v], value = v } end
            return list
        end,
        get = function() return S(key) end,
        set = function(v) Settings.Set(key, v) end,
    }
end

-- A dropdown over the media of a kind (Blizzard's and LibSharedMedia's).
local function media(key, label, kind)
    return {
        key = key, type = "select", label = label,
        choices = function()
            local list = {}
            for _, name in ipairs(ns.Media.Names(kind)) do
                list[#list + 1] = { label = name, value = name, font = kind == "font" and name or nil }   -- plain: a media name
            end
            return list
        end,
        -- A font stored under an older name shows under the one listed.
        get = function() return kind == "font" and LibForeverThemes.FontName(S(key)) or S(key) end,
        set = function(v) Settings.Set(key, v) end,
    }
end

local function colorRow(key, label, noOpacity)
    return {
        key = key, type = "color", label = label, noOpacity = noOpacity,
        get = function()
            local c = S(key)
            return { c[1], c[2], c[3], c[4] or 1 }
        end,
        set = function(c)
            Settings.Set(key, noOpacity and { c[1], c[2], c[3] } or { c[1], c[2], c[3], c[4] })
        end,
    }
end

-- Shows the row only while cond() holds (the page closes up around it).
local function visibleIf(row, cond)
    row.visible = cond
    return row
end

local function append(rows, more)
    for _, r in ipairs(more) do rows[#rows + 1] = r end
    return rows
end

local function trim(text)
    return ((text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- The theme (Themes.lua, beta): the choice, "Take positions from" another
-- theme (with an undo until the theme changes) and "Reset theme".
local themeUndo
local PICK, UNDO = "__pick", "__undo"
local function refused(ok, why)
    if not ok then ns.Print(L[("MSG_THEME_%s"):format(why)]) end
end

-- While the hub addon "Forever Themes" sets our theme, its window is the
-- place to change it; asked on every refresh (the flag can change in game).
local Lib = LibForeverThemes
local function followsHub() return Lib.Follows(ADDON) end
local function ownTheme() return not followsHub() end
local function noHub() return Lib.Hub() == nil end
local function hubText(key) return function() return Lib.Text(key, ns.Locale.Current()) end end

local function themeRows()
    local Themes = ns.Themes
    local function themed() return Themes.Current() ~= Themes.CLASSIC end
    return {
        { type = "header", label = "OPT_THEME" },
        {
            key = "theme", type = "select", label = "OPT_THEME_CHOICE",
            choices = function()
                local list = {}
                -- HD themes are colours of their base (colour menu below).
                for _, id in ipairs(Lib.MenuIds(Lib.SpecIds(Themes.SPECS))) do
                    list[#list + 1] = { label = L["THEME_" .. id], value = id }
                end
                return list
            end,
            get = function() return Lib.BaseTheme(Themes.Current()) end,
            -- The base shown already (on its HD theme too): nothing changes, HD stays.
            set = function(v)
                if v == Lib.BaseTheme(Themes.Current()) then return end
                refused(Themes.Switch(v))
            end,
            enabled = ownTheme,
        },
        -- The current theme's colours, kept apart from the theme sets.
        visibleIf({
            type = "select", label = "OPT_THEME_COLOR",
            choices = function()
                local list = {}
                for _, e in ipairs(Lib.MenuColors(Themes.SPECS, Themes.Current())) do
                    local label = L["THEME_COLOR_" .. e.theme .. "_" .. e.color]
                    list[#list + 1] = { label = e.hd and "HD " .. label or label, value = Lib.MenuValue(e.theme, e.color) }
                end
                return list
            end,
            get = function() return Lib.MenuValue(Themes.Current(), Themes.Color()) end,
            -- An HD colour switches to the HD theme (same settings), a plain one back.
            set = function(v)
                local theme, color = Lib.ParseMenuValue(v)
                local ok, why = Themes.Switch(theme)
                if ok then ok, why = Themes.SetColor(color, theme) end
                refused(ok, why)
            end,
            enabled = ownTheme,
        }, function() return #Themes.Colors() > 0 end),
        visibleIf({ type = "text", label = hubText("HUB_FOLLOWS") }, followsHub),
        visibleIf({ type = "buttons", buttons = {
            { label = hubText("HUB_OPEN"), width = 240, onClick = function() Lib.Hub().OpenOptions() end },
        } }, followsHub),
        -- Without the hub: where to get it.
        visibleIf({ type = "text", label = hubText("HUB_MISSING") }, noHub),
        visibleIf({ type = "buttons", buttons = {
            { label = hubText("HUB_LINK"), width = 200, onClick = function() Lib.ShowHubLink(nil, ns.Locale.Current()) end },
        } }, noHub),
        { type = "text", label = "OPT_THEME_HINT", height = 66 },
        visibleIf({ type = "buttons", buttons = {
            { label = "OPT_THEME_ALL", width = 240, onClick = function()
                ns.Print(L.MSG_THEME_ALL, Themes.ApplyToAll())
            end },
        } }, function() return Themes.HasOthers() and ownTheme() end),
        visibleIf({
            type = "select", label = "OPT_THEME_COPY_FROM",
            choices = function()
                local stored = Themes.Stored()
                local list = { { label = #stored > 0 and L.OPT_THEME_COPY_PICK or L.OPT_THEME_COPY_NONE, value = PICK } }
                if themeUndo and themeUndo.theme == Themes.Current() then
                    list[#list + 1] = { label = L.OPT_THEME_COPY_UNDO, value = UNDO }
                end
                for _, id in ipairs(stored) do list[#list + 1] = { label = L["THEME_" .. id], value = id } end
                return list
            end,
            get = function() return PICK end,
            set = function(v)
                if v == PICK then return end
                if v == UNDO then
                    local undo = themeUndo
                    themeUndo = nil
                    if undo then Themes.Restore(undo.saved) end
                    return
                end
                local saved, why = Themes.CopyPlacement(v)
                refused(saved, why)
                if saved then themeUndo = { theme = Themes.Current(), saved = saved } end
            end,
        }, themed),
        visibleIf({ type = "buttons", buttons = {
            { label = "OPT_THEME_RESET", width = 200, onClick = function() refused(Themes.Reset()) end },
        } }, themed),
    }
end

-- General: the theme, what opens the finder, the minimap, the addon list.
-- (The language is at the bottom of the navigation.)
local function generalRows()
    return append(themeRows(), {
        { type = "header", label = "OPT_GENERAL" },
        check("replaceBlizzard", "OPT_REPLACE_BLIZZARD"),
        { type = "text", label = "OPT_REPLACE_BLIZZARD_HINT", height = 54 },
        { type = "header", label = "OPT_MINIMAP" },
        check("minimapShow", "OPT_MINIMAP_SHOW"),
        visibleIf(num("minimapAngle", "OPT_MINIMAP_ANGLE", "°"), function() return S("minimapShow") end),
        check("compartment", "OPT_COMPARTMENT"),
    })
end

-- Window: place and size; the sliders write a TOP anchor as dragging does.
local function windowRows()
    local pos = ns.Position.Rows({ point = "point", x = "x", y = "y" }, ns.Window.Frame,
        function() return "TOP" end, { relPoint = "TOP" })
    pos[1].keys, pos[2].keys = { "x", "point", "relPoint" }, { "y", "point", "relPoint" }
    local function inLayout(mode)
        return function() return ns.Layouts.Current() == mode end
    end
    local rows = {
        { type = "header", label = "OPT_LAYOUT" },
        choice("layout", "OPT_LAYOUT", ns.Layouts.ORDER, "LAYOUT_"),
        { type = "text", label = function() return L["LAYOUT_DESC_" .. ns.Layouts.Current()] end, height = 40 },
        { type = "header", label = "OPT_POSITION" },
        check("locked", "OPT_LOCK"),
        { type = "text", label = "OPT_MOVE_HINT", height = 40 },
        pos[1], pos[2],
    }
    -- Each layout keeps its own size; the sliders of the chosen one show.
    for _, mode in ipairs(ns.Layouts.ORDER) do
        local wKey, hKey = ns.Layouts.SizeKeys(mode)
        rows[#rows + 1] = visibleIf(num(wKey, "OPT_WIDTH"), inLayout(mode))
        rows[#rows + 1] = visibleIf(num(hKey, "OPT_HEIGHT"), inLayout(mode))
    end
    return append(rows, {
        visibleIf(num("sideWidth", "OPT_SIDE_WIDTH"), inLayout("SIDEBAR")),
        { type = "buttons", buttons = {
            { label = "OPT_RESET_POSITION", width = 200, onClick = function() ns.ResetWindowPlace() end },
        } },
        { type = "header", label = "OPT_SCALE" },
        num("scale", "OPT_SCALE", "%"),
    })
end

-- Appearance: background, border, corners, shadow (as the combat meter).
local function appearanceRows()
    return {
        { type = "header", label = "OPT_BACKGROUND" },
        choice("bgMode", "OPT_BG_MODE", { "SOLID", "GRADIENT", "TEXTURE" }, "BG_"),
        visibleIf(colorRow("bgColor", "OPT_BG_COLOR", true), function() return S("bgMode") ~= "TEXTURE" end),
        visibleIf(media("bgTexture", "OPT_BG_TEXTURE", "background"), function() return S("bgMode") == "TEXTURE" end),
        num("bgAlpha", "OPT_BG_ALPHA", "%"),
        check("headerLine", "OPT_HEADER_LINE"),
        { type = "header", label = "OPT_BUTTONS" },
        num("buttonHeight", "OPT_BUTTON_HEIGHT"),
        num("buttonTextSize", "OPT_BUTTON_TEXT_SIZE"),
        num("chipHeight", "OPT_CHIP_HEIGHT"),
        { type = "header", label = "OPT_BORDER" },
        choice("borderStyle", "OPT_BORDER_STYLE", { "GOLD", "FLAT", "NONE" }, "BORDER_"),
        visibleIf(num("borderSize", "OPT_BORDER_SIZE"), function() return S("borderStyle") ~= "NONE" end),
        visibleIf(colorRow("borderColor", "OPT_BORDER_COLOR"), function() return S("borderStyle") == "FLAT" end),
        num("cornerRadius", "OPT_CORNER_RADIUS"),
        { type = "header", label = "OPT_SHADOW" },
        check("shadowEnabled", "OPT_SHADOW_SHOW"),
        visibleIf(num("shadowSize", "OPT_SHADOW_SIZE"), function() return S("shadowEnabled") end),
        visibleIf(num("shadowAlpha", "OPT_SHADOW_ALPHA", "%"), function() return S("shadowEnabled") end),
    }
end

-- Font, size, outline and colour of the text style `key` under a header.
local function textStyleRows(key, header)
    return {
        { type = "header", label = header },
        media(key .. "Font", "OPT_FONT", "font"),
        num(key .. "Size", "OPT_FONT_SIZE"),
        {
            key = key .. "Flag", type = "select", label = "OPT_OUTLINE",
            choices = function()
                return {
                    { label = L.OUTLINE_NONE, value = "" },
                    { label = L.OUTLINE_SHADOW, value = "SHADOW" },
                    { label = L.OUTLINE_NORMAL, value = "OUTLINE" },
                    { label = L.OUTLINE_THICK, value = "THICKOUTLINE" },
                }
            end,
            get = function() return S(key .. "Flag") end,
            set = function(v) Settings.Set(key .. "Flag", v) end,
        },
        colorRow(key .. "Color", "OPT_COLOR", true),
    }
end

local function isListStyle(name)
    for _, n in ipairs(Settings.LIST_STYLES) do if n == name then return true end end
    return false
end

-- Text: the styles outside the list (header, small print).
local function textRows()
    local rows = {}
    for _, name in ipairs(Settings.TEXT_STYLES) do
        if not isListStyle(name) then append(rows, textStyleRows(name, "STYLE_" .. name:upper())) end
    end
    return rows
end

-- List look: row heights, markers, icon sizes and the list's text styles.
local function lookRows()
    local rows = {
        { type = "header", label = "OPT_LOOK_ROWS" },
        num("rowHeight", "OPT_ROW_HEIGHT"),
        num("playerRowHeight", "OPT_PLAYER_ROW_HEIGHT"),
        colorRow("openEdgeColor", "OPT_OPEN_EDGE_COLOR", true),
        num("seenAlpha", "OPT_SEEN_ALPHA", "%"),
        num("noRoomAlpha", "OPT_NO_ROOM_ALPHA", "%"),
        check("abbreviate", "OPT_ABBREVIATE"),
        { type = "header", label = "OPT_LOOK_ICONS" },
        num("playerRoleIconSize", "OPT_PLAYER_ROLE_ICON"),
        { type = "text", label = "OPT_PLAYER_ROLE_ICON_HINT" },
        num("groupRoleIconSize", "OPT_GROUP_ROLE_ICON"),
        num("classIconSize", "OPT_CLASS_ICON"),
    }
    for _, name in ipairs(Settings.LIST_STYLES) do
        append(rows, textStyleRows(name, "STYLE_" .. name:upper()))
        if name == "name" then
            -- The colour row above is used while class colours are off.
            rows[#rows + 1] = check("classColorNames", "OPT_CLASS_COLOR_NAMES")
        elseif name == "chip" then
            rows[#rows + 1] = colorRow("chipBorderColor", "OPT_CHIP_BORDER", true)
        end
    end
    return rows
end

-- A list shown in fixed slots (frames cannot be destroyed): slot i shows
-- the i-th entry while there is one, a hint when the list is empty, a
-- line when it is longer than the slots.
Options.LIST_SLOTS = 40
-- Counts the refreshes: a list read during one refresh is read once.
Options.generation = 0
local function listRows(list, slots, slotRow, emptyLabel)
    local rows = {
        visibleIf({ type = "text", label = emptyLabel }, function() return #list() == 0 end),
    }
    for i = 1, slots do rows[#rows + 1] = visibleIf(slotRow(i), function() return list()[i] ~= nil end) end
    rows[#rows + 1] = visibleIf({ type = "text", label = function()
        return L.OPT_LIST_MORE:format(#list() - slots)
    end }, function() return #list() > slots end)
    return rows
end

-- The language filter of the search, one tick per language.
local function languageRow(lang)
    local function has()
        for _, code in ipairs(S("languages")) do if code == lang.code then return true end end
        return false
    end
    return {
        key = "languages", type = "check", label = function() return lang.label end,
        get = has,
        set = function(on)
            local list = {}
            for _, code in ipairs(S("languages")) do if code ~= lang.code then list[#list + 1] = code end end
            if on then list[#list + 1] = lang.code end
            Settings.Set("languages", list)
        end,
    }
end

-- List & Filters: rows, markers, sorting, my role, the search, memory and
-- the ignore list.
local function listFilterRows()
    local rows = {
        { type = "header", label = "OPT_LIST" },
        check("markOpenSlot", "OPT_MARK_OPEN_SLOT"),
        check("showPlayers", "OPT_SHOW_PLAYERS"),
        check("sortFriendsFirst", "OPT_SORT_FRIENDS_FIRST"),
        choice("playerSort", "PLAYER_SORT", ns.Results.PLAYER_SORTS, "PLAYER_SORT_"),
        { type = "header", label = "OPT_SEARCH" },
        {
            key = "category", type = "select", label = "OPT_CATEGORY",
            choices = function()
                local list = {}
                for _, c in ipairs(ns.Activities.Categories()) do list[#list + 1] = { label = c.name, value = c.id } end
                if #list == 0 then list[1] = { label = L["CATEGORY_" .. S("category")], value = S("category") } end
                return list
            end,
            get = function() return S("category") end,
            set = function(v)
                if v == S("category") then return end
                Settings.Set("category", v)
                ns.Window.ResetChecked()   -- the ticked activities belong to the old category
                ns.Window.Refresh()        -- Settings.Set refreshed before they were reset
            end,
        },
        check("levelRangeOnly", "OPT_LEVEL_RANGE_ONLY"),
        check("filterMyRole", "OPT_FILTER_MY_ROLE"),
        check("filterLevelFits", "OPT_FILTER_LEVEL_FITS"),
        check("hideSeen", "OPT_HIDE_SEEN"),
        check("hideLowRatings", "HIDE_LOW"),
        check("whisperMarksSeen", "OPT_WHISPER_MARKS_SEEN"),
        check("hideClassTaken", "OPT_HIDE_CLASS"),
        num("minInterval", "OPT_MIN_INTERVAL", "s"),
        { type = "header", label = "OPT_LANGUAGES" },
        { type = "text", label = "OPT_LANGUAGES_HINT" },
    }
    for _, lang in ipairs(ns.Window.LANGUAGES) do rows[#rows + 1] = languageRow(lang) end
    -- The playstyle filter, one tick per playstyle (none ticked: all).
    rows[#rows + 1] = { type = "header", label = "FILTER_PLAYSTYLE" }
    for _, v in ipairs(ns.Playstyle.VALUES) do
        rows[#rows + 1] = {
            key = "playstyles", type = "check", label = function() return ns.Playstyle.Name(v) end,
            get = function() return ns.Window.PlaystyleSet()[v] == true end,
            set = function() ns.Window.TogglePlaystyle(v) end,
        }
    end
    append(rows, {
        { type = "header", label = "OPT_MEMORY" },
        num("memoryMinutes", "OPT_MEMORY_MINUTES", ""),
        { type = "header", label = "OPT_IGNORE" },
        { type = "text", label = "OPT_IGNORE_HINT", height = 40 },
        {
            type = "input", label = "OPT_IGNORE_ADD", maxLetters = 64,
            get = function() return "" end,
            set = function(text)
                local name = trim(text)
                if name == "" then return end
                ns.Memory.SetIgnored(name, true)
                Options.Refresh()
            end,
        },
    })
    -- Built once per refresh, not once per slot.
    local cache, cachedAt
    local function ignored()
        if cachedAt ~= Options.generation then cache, cachedAt = ns.Memory.IgnoreList(), Options.generation end
        return cache
    end
    append(rows, listRows(ignored, Options.LIST_SLOTS, function(i)
        return {
            type = "item", label = function() return ignored()[i] or "" end, button = "OPT_REMOVE",
            onClick = function()
                ns.Memory.SetIgnored(ignored()[i], false)
                Options.Refresh()
            end,
        }
    end, "OPT_IGNORE_EMPTY"))
    -- Hidden groups (they come back by themselves after the memory time).
    local hiddenCache, hiddenAt
    local function hidden()
        if hiddenAt ~= Options.generation then hiddenCache, hiddenAt = ns.Memory.HiddenList(), Options.generation end
        return hiddenCache
    end
    local function unhidden()
        if ns.Window.IsShown() then ns.Window.Rebuild() end
        Options.Refresh()
    end
    append(rows, {
        { type = "header", label = "OPT_HIDDEN" },
        { type = "text", label = "OPT_HIDDEN_HINT", height = 40 },
        visibleIf({ type = "buttons", buttons = {
            { label = "OPT_UNHIDE_ALL", width = 200, onClick = function()
                ns.Memory.UnhideAll()
                unhidden()
            end },
        } }, function() return #hidden() > 0 end),
    })
    return append(rows, listRows(hidden, Options.LIST_SLOTS, function(i)
        return {
            type = "item", button = "OPT_REMOVE",
            label = function()
                local h = hidden()[i]
                if not h then return "" end
                local names = {}
                for _, id in ipairs(h.activityIDs) do names[#names + 1] = ns.Activities.Name(id) or L.UNKNOWN_ACTIVITY end
                return L.OPT_HIDDEN_ITEM:format(h.leader, table.concat(names, ", "), ns.Controls.Age(h.remaining) or "")
            end,
            onClick = function()
                local h = hidden()[i]
                if h then ns.Memory.Unhide(h.key) end
                unhidden()
            end,
        }
    end, "OPT_HIDDEN_EMPTY"))
end

-- Templates: my listing's expiry warning and the whisper texts (edit; an
-- emptied one is removed).
Options.WHISPER_SLOTS = 10
local function whisperRow(i)
    return {
        key = "whisperTemplates", type = "input", maxLetters = 255,
        label = function() return L.OPT_WHISPER_N:format(i) end,
        get = function() return S("whisperTemplates")[i] or "" end,
        set = function(text)
            local list = S("whisperTemplates")
            text = trim(text)
            if text == "" then table.remove(list, i) else list[i] = text end
            Settings.Set("whisperTemplates", list)
        end,
    }
end

local function templateRows()
    local rows = {
        { type = "header", label = "OPT_LISTING" },
        num("expiryWarnMinutes", "OPT_EXPIRY_WARN", ""),
    }
    append(rows, {
        { type = "header", label = "OPT_WHISPER_TEMPLATES" },
        { type = "text", label = "OPT_WHISPER_HINT", height = 40 },
    })
    for i = 1, Options.WHISPER_SLOTS do
        rows[#rows + 1] = visibleIf(whisperRow(i), function() return S("whisperTemplates")[i] ~= nil end)
    end
    append(rows, {
        visibleIf({
            key = "whisperTemplates", type = "input", label = "OPT_WHISPER_ADD", maxLetters = 255,
            get = function() return "" end,
            set = function(text)
                text = trim(text)
                if text == "" then return end
                local list = S("whisperTemplates")
                list[#list + 1] = text
                Settings.Set("whisperTemplates", list)
            end,
        }, function() return #S("whisperTemplates") < Options.WHISPER_SLOTS end),
        { type = "buttons", buttons = {
            { label = "OPT_WHISPER_DEFAULTS", width = 200, onClick = function() Settings.Set("whisperTemplates", nil) end },
        } },
    })
    return rows
end

-- The export/import field; Options.shareField for the tests.
local shareField = {}
Options.shareField = shareField

local function profileRows()
    return {
        { type = "header", label = "OPT_PROFILES" },
        {
            type = "select", label = "OPT_PROFILE_ACTIVE",
            choices = function()
                local list = {}
                for _, name in ipairs(ns.ProfileList()) do
                    list[#list + 1] = { label = name, value = name }
                end
                return list
            end,
            get = function() return ns.ActiveProfile() end,
            set = function(v)
                ns.SwitchProfile(v)
                Options.Refresh()
            end,
        },
        { type = "buttons", buttons = {
            { label = "OPT_PROFILE_SAVE_AS", width = 150, onClick = function() ns.AskProfileName() end },
            { label = "OPT_PROFILE_DELETE", width = 110, onClick = function() ns.AskDeleteProfile() end },
        } },
        { type = "header", label = "OPT_SHARE" },
        { type = "text", label = "OPT_SHARE_HINT", height = 40 },
        { type = "edit", ref = shareField },
        { type = "buttons", buttons = {
            { label = "OPT_EXPORT", width = 130, onClick = function()
                local box = shareField.box
                box:SetText(ns.Share.Export())
                box:SetFocus()
                box:HighlightText()
            end },
            { label = "OPT_IMPORT", width = 130, onClick = function()
                local ok = ns.Share.Import(shareField.box:GetText())
                ns.Print(ok and L.MSG_IMPORTED or L.MSG_IMPORT_FAILED)
                if ok then Options.Refresh() end
            end },
        } },
        { type = "header", label = "OPT_RESET" },
        { type = "text", label = "OPT_RESET_HINT" },
        { type = "buttons", buttons = {
            { label = "OPT_RESET_BUTTON", width = 200, onClick = function()
                Settings.ResetProfile()
                Options.Refresh()
            end },
        } },
    }
end

Options.PAGES = {
    { id = "general", label = "PAGE_GENERAL", icon = "IconGeneral", rows = generalRows },
    { id = "window", label = "PAGE_WINDOW", icon = "IconWindows", rows = windowRows },
    { id = "appearance", label = "PAGE_APPEARANCE", icon = "IconBackground", rows = appearanceRows },
    { id = "text", label = "PAGE_TEXT", icon = "IconText", rows = textRows },
    { id = "look", label = "PAGE_LOOK", icon = "IconColors", rows = lookRows },
    { id = "list", label = "PAGE_LIST", icon = "IconSearch", rows = listFilterRows },
    { id = "templates", label = "PAGE_TEMPLATES", icon = "IconWhisper", rows = templateRows },
    { id = "profiles", label = "PAGE_PROFILES", icon = "IconProfiles", rows = profileRows },
}

-- --------------------------------------------------------------------------
-- Spec rows into widgets
-- --------------------------------------------------------------------------
local WIDTH, HEIGHT = 800, 580
-- The gold frame is about 17 px thick; everything inside starts here.
local FRAME_IN = 15
local TITLE_H, NAV_W, FOOTER_H = 30, 170, 40
local NAV_ROW_H, NAV_TOP, NAV_ICON = 28, 10, 18
local SCROLLBAR_W, WHEEL_STEP = 12, 40
local CONTENT_W = WIDTH - 2 * FRAME_IN - NAV_W - SCROLLBAR_W
-- Rows of the Divider art (texture pixels): tips, a plain line piece, the gem.
local DIVIDER_TOP, DIVIDER_LINE, DIVIDER_GEM, DIVIDER_BOTTOM = { 0, 16 }, { 30, 60 }, { 90, 125 }, { 199, 215 }
local ORNAMENT_ALPHA, ORNAMENT_W = 0.55, 130
local PAGE_TOP, PAGE_BOTTOM, SECTION_GAP, INSET = 4, 16, 8, 16
local TEXT_AREA_H, HINT_ROW_H = 70, 26
local BUTTON_H, BUTTON_W, BUTTON_GAP = 24, 140, 8

-- A label: a locale key or a function (read again on refresh).
local function labelText(label)
    if type(label) == "function" then return label() end
    return L[label]
end

-- Stacks rows top to bottom; a header after other rows gets a gap.
local function newStack(page)
    local stack = { y = PAGE_TOP, rows = {} }
    function stack.add(row, height)
        if row.isSection and #stack.rows > 0 then stack.y = stack.y + SECTION_GAP end
        row:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -stack.y)
        row:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, -stack.y)
        row:SetHeight(height or row:GetHeight())
        stack.rows[#stack.rows + 1] = row
        stack.y = stack.y + (height or row:GetHeight())
    end
    return stack
end

-- A muted line of explanation.
local function hintRow(page, opt)
    local row = CreateFrame("Frame", nil, page)
    row.text = Style.Text(row, 11, "muted")
    row.text:SetPoint("TOPLEFT", row, "TOPLEFT", INSET, -4)
    row.text:SetPoint("RIGHT", row, "RIGHT", -INSET, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(true)
    row.text:SetText(labelText(opt.label))
    function row:Refresh() row.text:SetText(labelText(opt.label)) end
    function row:SetEnabled() end
    return row, opt.height or HINT_ROW_H
end

-- One entry of a list: its text and a button at the right (remove, delete).
local ITEM_BUTTON_W = 110
local function itemRow(page, opt)
    local row = CreateFrame("Frame", nil, page)
    row.text = Style.Text(row, 12, "text")
    row.text:SetPoint("LEFT", row, "LEFT", INSET, 0)
    row.text:SetPoint("RIGHT", row, "RIGHT", -(2 * INSET + ITEM_BUTTON_W), 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    row.button = Widgets.Button(row, { text = labelText(opt.button), width = ITEM_BUTTON_W, onClick = opt.onClick })
    row.button:SetPoint("RIGHT", row, "RIGHT", -INSET, 0)
    function row:Refresh() row.text:SetText(labelText(opt.label)) end
    function row:SetEnabled(on) row.button:SetEnabled(on) end
    row:Refresh()
    return row, BUTTON_H + 6
end

-- Several buttons side by side.
local function buttonsRow(page, opt)
    local row = CreateFrame("Frame", nil, page)
    local x = INSET
    row.buttons = {}
    for _, b in ipairs(opt.buttons) do
        local button = Widgets.Button(row, { text = labelText(b.label), width = b.width or BUTTON_W,
            onClick = b.onClick })
        button:SetPoint("LEFT", row, "LEFT", x, 0)
        x = x + (b.width or BUTTON_W) + BUTTON_GAP
        row.buttons[#row.buttons + 1] = button
    end
    function row:Refresh() end
    function row:SetEnabled(on) for _, button in ipairs(row.buttons) do button:SetEnabled(on) end end
    return row, BUTTON_H + 12
end

-- A text area to copy from or paste into (export / import).
local function editRow(page, opt)
    local row = CreateFrame("Frame", nil, page)
    local area = Widgets.TextArea(row, { width = CONTENT_W - 2 * INSET, height = TEXT_AREA_H })
    area:SetPoint("TOPLEFT", row, "TOPLEFT", INSET, -4)
    -- The buttons use it like an edit box.
    function area:SetFocus() area.edit:SetFocus() end
    function area:HighlightText() area.edit:HighlightText() end
    if opt.ref then opt.ref.box = area end
    function row:Refresh() end
    function row:SetEnabled() end
    return row, TEXT_AREA_H + 12
end

-- A section's icon: its own, else one matching a word of its label key,
-- else its page's.
local HEADER_KEYWORDS = {
    { "HIDDEN", "IconHide" },
    { "HIDE", "IconHide" },
    { "VISIBILITY", "IconDisplay" },
    { "SHOW", "IconDisplay" },
    { "REPUTATION", "IconReputation" },
    { "WHISPER", "IconWhisper" },
    { "IGNORE", "IconIgnore" },
    { "ADVANCED", "IconAdvanced" },
    { "WEIGHTS", "IconWeights" },
    { "MEMORY", "IconMemory" },
    { "SEARCH", "IconSearch" },
    { "BLIZZARD", "IconBlizzard" },
    { "FOCUS", "IconFocus" },
    { "TASK", "IconQuest" },
    { "PROFILE", "IconProfiles" },
    { "MINIMAP", "IconMinimap" },
    { "THEME", "IconTheme" },
    { "SHADOW", "IconShadow" },
    { "BORDER", "IconBorder" },
    { "BACKGROUND", "IconBackground" },
    { "BACKDROP", "IconBackground" },
    { "COLO", "IconColors" },
    { "FONT", "IconText" },
    { "TEXT", "IconText" },
    { "FADE", "IconOpacity" },
    { "OPACITY", "IconOpacity" },
    { "ALPHA", "IconOpacity" },
    { "POSITION", "IconPosition" },
    { "ANCHOR", "IconPosition" },
    { "SCALE", "IconScale" },
    { "SIZE", "IconSizes" },
    { "SPACING", "IconSpacing" },
    { "LOCK", "IconLock" },
    { "KEY", "IconKey" },
    { "BIND", "IconKey" },
    { "COMBAT", "IconCombat" },
    { "THREAT", "IconWarning" },
    { "REPORT", "IconReport" },
    { "TEST", "IconTest" },
    { "PREVIEW", "IconTest" },
    { "SHARE", "IconShare" },
    { "EXPORT", "IconShare" },
    { "IMPORT", "IconShare" },
    { "RESET", "IconReset" },
    { "LANGUAGE", "IconLanguage" },
    { "QUEST", "IconQuest" },
    { "DUNGEON", "IconDungeon" },
    { "INSTANCE", "IconDungeon" },
    { "RAID", "IconDungeon" },
    { "LOOT", "IconLoot" },
    { "TOOLTIP", "IconWindows" },
    { "WINDOW", "IconWindows" },
    { "BUTTON", "IconButtons" },
    { "LAYOUT", "IconLayout" },
    { "BAR", "IconBars" },
    { "MAP", "IconMap" },
    { "XP", "IconLevel" },
    -- Later additions: only headers nothing above matches (no icon while an addon lacks the art).
    { "DETAIL", "IconBreakdown" },
    { "_AGE", "IconCastbar" },
    { "COPY", "IconCopy" },
}

local function headerIcon(page, opt)
    local icon = opt.icon
    if type(icon) == "function" then icon = icon() end
    if icon then return icon end   -- plain: an art name or texture from our spec
    if type(opt.label) == "string" then
        for _, k in ipairs(HEADER_KEYWORDS) do
            if opt.label:find(k[1], 1, true) and ns.GoldArt[k[2]] then return k[2] end
        end
    end
    return page.icon
end

-- The widget for one spec row, and its height (nil: the widget's own).
local function widgetFor(page, opt)
    local kind = opt.type or "slider"
    if kind == "header" then
        local row = Widgets.Header(page, labelText(opt.label), headerIcon(page, opt))
        row.isSection = true
        return row
    elseif kind == "text" then
        return hintRow(page, opt)
    elseif kind == "buttons" then
        return buttonsRow(page, opt)
    elseif kind == "edit" then
        return editRow(page, opt)
    elseif kind == "item" then
        return itemRow(page, opt)
    end
    local o = { label = labelText(opt.label), get = opt.get, set = opt.set }
    local row
    if kind == "check" then
        row = Widgets.Checkbox(page, o)
    elseif kind == "select" then
        o.items = function()
            local items = {}
            for _, c in ipairs(opt.choices()) do
                items[#items + 1] = { value = c.value, text = c.label, font = c.font }
            end
            return items
        end
        row = Widgets.Dropdown(page, o)
    elseif kind == "input" then
        o.maxLetters = opt.maxLetters
        row = Widgets.TextInput(page, o)
    elseif kind == "color" then
        o.noOpacity = opt.noOpacity
        row = Widgets.Color(page, o)
    else
        o.min, o.max, o.step = opt.min, opt.max, opt.step or 1
        row = Widgets.Slider(page, o)
    end
    -- A label that follows the settings (e.g. "X" for a free level).
    if type(opt.label) == "function" then
        local refresh = row.Refresh
        function row:Refresh()
            row:SetLabel(opt.label())
            refresh(self)
        end
    end
    return row
end

local function buildRows(page, spec)
    local stack = newStack(page)
    page.allRows = {}
    for _, opt in ipairs(spec) do
        local row, height = widgetFor(page, opt)
        row.labelKey = type(opt.label) == "string" and opt.label or nil
        stack.add(row, height)
        row.stackHeight, row.visibleIf, row.enabledIf = height or row:GetHeight(), opt.visible, opt.enabled
        page.allRows[#page.allRows + 1] = row
    end
    page.rows, page.height = stack.rows, stack.y + PAGE_BOTTOM
end

-- Rows with a `visible` condition (e.g. the texture only for a texture
-- background) come and go; the rows below close up.
local function stackVisible(page)
    if not page.allRows then return end
    local y, rows = PAGE_TOP, {}
    for _, row in ipairs(page.allRows) do
        local shown = not row.visibleIf or row.visibleIf()
        row:SetShown(shown)
        if shown and row.enabledIf then row:SetEnabled(row.enabledIf()) end
        if shown then
            if row.isSection and #rows > 0 then y = y + SECTION_GAP end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -y)
            row:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, -y)
            rows[#rows + 1] = row
            row.stackY = y
            y = y + row.stackHeight
        end
    end
    page.rows, page.height = rows, y + PAGE_BOTTOM
    page:SetHeight(page.height)
end

-- --------------------------------------------------------------------------
-- The window
-- --------------------------------------------------------------------------
local frame, current
local pages = {}

local function line(parent, colorKey)
    local t = parent:CreateTexture(nil, "BORDER")
    t:SetColorTexture(unpack(Style.COLORS[colorKey]))
    return t
end

local function horizontalLine(parent, anchor)
    local t = line(parent, "border")
    t:SetHeight(1)
    t:SetPoint(anchor .. "LEFT"); t:SetPoint(anchor .. "RIGHT")
    return t
end

local function pageFor(id)
    if pages[id] then return pages[id] end
    local spec
    for _, p in ipairs(Options.PAGES) do if p.id == id then spec = p end end
    if not spec then return nil end
    local page = CreateFrame("Frame", "ForeverGroupFinderPage" .. id, frame.scrollChild)
    page:SetPoint("TOPLEFT", frame.scrollChild, "TOPLEFT", 0, 0)
    page:SetWidth(CONTENT_W)
    page.icon = spec.icon
    if spec.build then spec.build(page) else buildRows(page, spec.rows()) end
    page:SetHeight(page.height)
    page:Hide()
    pages[id] = page
    return page
end

-- Scrolling: a gold thumb in a gold track.
local function updateScrollbar()
    local scroll, thumb = frame.scroll, frame.scrollThumb
    local range, view = scroll:GetVerticalScrollRange() or 0, scroll:GetHeight() or 0
    if range <= 0 or view <= 0 then thumb:Hide(); return end
    local thumbH = view * view / (view + range)
    thumb:SetHeight(thumbH)
    thumb:ClearAllPoints()
    thumb:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", SCROLLBAR_W - 2,
        -(view - thumbH) * (scroll:GetVerticalScroll() or 0) / range)
    thumb:Show()
end

local function onWheel(scroll, delta)
    local v = (scroll:GetVerticalScroll() or 0) - delta * WHEEL_STEP
    scroll:SetVerticalScroll(math.max(0, math.min(scroll:GetVerticalScrollRange() or 0, v)))
    updateScrollbar()
end

-- Besides the wheel the thumb can be dragged, and a click on the track above
-- or below it turns a page (reported: with a broken wheel the lower options
-- were out of reach). Hovered or dragged, the thumb lights up.
local function setScroll(v)
    local scroll = frame.scroll
    scroll:SetVerticalScroll(math.max(0, math.min(scroll:GetVerticalScrollRange() or 0, v)))
    updateScrollbar()
end

local function cursorY(region)
    return select(2, GetCursorPosition()) / region:GetEffectiveScale()
end

local function followDrag(thumb)
    local scroll = frame.scroll
    local free = (scroll:GetHeight() or 0) - thumb:GetHeight()
    if free > 0 then
        setScroll(thumb.startScroll + (thumb.startY - cursorY(thumb)) * (scroll:GetVerticalScrollRange() or 0) / free)
    end
end

local function createThumb(body)
    local thumb = CreateFrame("Button", nil, body)
    thumb:SetWidth(SCROLLBAR_W - 4)
    thumb:SetFrameLevel(body:GetFrameLevel() + 5)
    local skin = Style.Slice(thumb, "ScrollThumb", "ARTWORK")
    local function wide(on)
        local v = (on or thumb.startY) and 1 or 0.8
        skin:SetVertexColor(v, v, v)
    end
    wide(false)
    thumb:SetScript("OnEnter", function() wide(true) end)
    thumb:SetScript("OnLeave", function() wide(false) end)
    thumb:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" then return end
        self.startY, self.startScroll = cursorY(self), frame.scroll:GetVerticalScroll() or 0
        self:SetScript("OnUpdate", followDrag)
    end)
    thumb:SetScript("OnMouseUp", function(self)
        self.startY = nil
        self:SetScript("OnUpdate", nil)
        wide(self:IsMouseOver())
    end)
    thumb:EnableMouseWheel(true)
    thumb:SetScript("OnMouseWheel", function(_, delta) onWheel(frame.scroll, delta) end)
    thumb:Hide()
    return thumb
end

local function createTrack(body, scroll)
    local track = CreateFrame("Frame", nil, body)
    track:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 0, 0)
    track:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", SCROLLBAR_W, 0)
    local groove = CreateFrame("Frame", nil, track)
    groove:SetPoint("TOPRIGHT", track, "TOPRIGHT", -2, 0)
    groove:SetPoint("BOTTOMRIGHT", track, "BOTTOMRIGHT", -2, 0)
    groove:SetWidth(SCROLLBAR_W - 4)
    Style.Slice(groove, "ScrollTrack")
    track:EnableMouse(true)
    track:EnableMouseWheel(true)
    track:SetScript("OnMouseWheel", function(_, delta) onWheel(scroll, delta) end)
    track:SetScript("OnMouseDown", function(self, button)
        local thumb = frame.scrollThumb
        if button ~= "LeftButton" or not thumb:IsShown() then return end
        local step = (scroll:GetHeight() or 0) - WHEEL_STEP
        setScroll((scroll:GetVerticalScroll() or 0) + (cursorY(self) < thumb:GetBottom() and step or -step))
    end)
end

local function createScroll(body)
    local scroll = CreateFrame("ScrollFrame", "ForeverGroupFinderOptionsScroll", body)
    scroll:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
    scroll:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", -SCROLLBAR_W, 0)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", onWheel)
    scroll:SetScript("OnScrollRangeChanged", updateScrollbar)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(CONTENT_W, 1)
    scroll:SetScrollChild(child)
    createTrack(body, scroll)
    local thumb = createThumb(body)
    frame.scroll, frame.scrollChild, frame.scrollThumb = scroll, child, thumb
end

-- Navigation ----------------------------------------------------------------------
local function paintNav()
    for id, b in pairs(frame.navButtons) do
        local selected = id == current
        Style.Paint(b.text, selected and "accent" or "text")
        b.selected = selected
        b.selectedArt:SetShown(selected)
        if b.icon then b.icon:SetAlpha(selected and 1 or 0.6) end   -- plain: a texture of ours
    end
    -- The ornament only where the page list leaves room for it.
    local ornament, lowest = nil, math.huge
    for _, b in pairs(frame.navButtons) do
        ornament = b:GetParent().ornament
        if b:IsShown() then lowest = math.min(lowest, b:GetBottom() or lowest) end
    end
    if ornament then ornament:SetShown((ornament:GetTop() or 0) < lowest - 8) end
end

local function navButton(nav, page, y)
    local b = CreateFrame("Button", "ForeverGroupFinderNav" .. page.id, nav)
    b:SetHeight(NAV_ROW_H)
    b:SetPoint("TOPLEFT", nav, "TOPLEFT", 0, -y)
    b:SetPoint("TOPRIGHT", nav, "TOPRIGHT", -1, -y)
    b.hover = Style.Fill(b, "hover", "ARTWORK")
    b.hover:Hide()
    b.selectedArt = Style.Slice(b, "NavSelected", "BORDER")
    b.selectedArt:Hide()
    b.text = Style.Text(b, 13, "text")
    b.text:SetPoint("LEFT", b, "LEFT", INSET, 0)
    b.text:SetText(L[page.label])
    if page.icon then   -- plain: an art name from PAGES
        b.icon = Style.Image(b, page.icon, "ARTWORK", NAV_ICON, NAV_ICON)
        b.icon:SetPoint("RIGHT", b, "RIGHT", -INSET, 0)
        b.text:SetPoint("RIGHT", b.icon, "LEFT", -4, 0)
        b.text:SetJustifyH("LEFT")
        b.text:SetWordWrap(false)
    end
    b:SetScript("OnEnter", function(self) self.hover:Show() end)
    b:SetScript("OnLeave", function(self) self.hover:Hide() end)
    b:SetScript("OnClick", function() Options.ShowPage(page.id) end)
    frame.navButtons[page.id] = b
end

-- The language, at the bottom of the navigation: a label above a dropdown
-- as wide as the column; the list opens upwards.
local LANGUAGE_BUTTON_H, LANGUAGE_LABEL_H, LANGUAGE_BOTTOM = 22, 18, 10

local function languageRow(nav)
    local row = Widgets.Dropdown(nav, {
        label = L.OPT_LANGUAGE,
        items = function()
            local list = { { value = "AUTO", text = L.LANGUAGE_AUTO } }
            for _, c in ipairs(ns.Locale.CHOICES) do list[#list + 1] = { value = c.value, text = c.label } end
            return list
        end,
        get = function() return ns.Locale.Setting() end,
        set = function(v) ns.Locale.Set(v) end,
        listAbove = true,
    })
    row:SetHeight(LANGUAGE_LABEL_H + LANGUAGE_BUTTON_H)
    row:SetPoint("BOTTOMLEFT", nav, "BOTTOMLEFT", INSET, LANGUAGE_BOTTOM)
    row:SetPoint("BOTTOMRIGHT", nav, "BOTTOMRIGHT", -INSET, LANGUAGE_BOTTOM)
    row:EnableMouse(false)
    row.hover:SetAlpha(0)
    row.label:ClearAllPoints()
    row.label:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    Style.Paint(row.label, "muted")
    row.button:ClearAllPoints()
    row.button:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
    row.button:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
    row.button:SetHeight(LANGUAGE_BUTTON_H)
    row:Refresh()
    frame.languageRow = row
end

-- The gold line on the navigation's right edge, its gem in the middle.
local function divider(nav)
    local a = ns.GoldArt.Divider
    local w = a.w / 2
    local function piece(rows, layer)
        local t = nav:CreateTexture(nil, layer or "BORDER")
        t:SetTexture(Style.ArtPath("Divider"))
        t:SetTexCoord(0, a.w / a.tw, rows[1] / a.th, rows[2] / a.th)
        t:SetWidth(w)
        return t, (rows[2] - rows[1]) / 2
    end
    local top, topH = piece(DIVIDER_TOP)
    top:SetPoint("TOPRIGHT", nav, "TOPRIGHT", w / 2, 0); top:SetHeight(topH)
    local bottom, bottomH = piece(DIVIDER_BOTTOM)
    bottom:SetPoint("BOTTOMRIGHT", nav, "BOTTOMRIGHT", w / 2, 0); bottom:SetHeight(bottomH)
    local gem, gemH = piece(DIVIDER_GEM, "ARTWORK")
    gem:SetPoint("RIGHT", nav, "RIGHT", w / 2, 0); gem:SetHeight(gemH)
    local upper = piece(DIVIDER_LINE)
    upper:SetPoint("TOP", top, "BOTTOM"); upper:SetPoint("BOTTOM", gem, "TOP")
    local lower = piece(DIVIDER_LINE)
    lower:SetPoint("TOP", gem, "BOTTOM"); lower:SetPoint("BOTTOM", bottom, "TOP")
end

-- The ornament above the language; hidden where the page list reaches it.
local function ornament(nav)
    local o = Style.Image(nav, "NavOrnament", "BORDER")
    local a = ns.GoldArt.NavOrnament
    o:SetSize(ORNAMENT_W, ORNAMENT_W * a.h / a.w)
    o:SetPoint("BOTTOM", frame.languageRow, "TOP", 0, 16)
    o:SetAlpha(ORNAMENT_ALPHA)
    nav.ornament = o
end

local function createNav(parent)
    local nav = CreateFrame("Frame", nil, parent)
    nav:SetWidth(NAV_W)
    Style.Tile(nav, "NavBackground")
    divider(nav)
    frame.navButtons = {}
    for i, page in ipairs(Options.PAGES) do navButton(nav, page, NAV_TOP + (i - 1) * NAV_ROW_H) end
    languageRow(nav)
    ornament(nav)
    return nav
end

-- Footer: lock or unlock the window size.
local function refreshFooter()
    if frame and frame.lockButton then
        frame.lockButton.text:SetText(S("locked") and L.OPT_UNLOCK_FRAME or L.OPT_LOCK_FRAME)
    end
end

local function createFooter(parent)
    local footer = CreateFrame("Frame", nil, parent)
    footer:SetHeight(FOOTER_H)
    footer:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", FRAME_IN, FRAME_IN)
    footer:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -FRAME_IN, FRAME_IN)
    Style.Tile(footer, "NavBackground")
    horizontalLine(footer, "TOP")
    local lock = Widgets.Button(footer, { text = L.OPT_UNLOCK_FRAME, width = 160,
        onClick = function() Settings.SetLocked(not S("locked")) end })
    lock:SetPoint("LEFT", footer, "LEFT", 12, 0)
    frame.lockButton = lock
    refreshFooter()
    return footer
end

-- Title bar with the version and the gold close button.
local CLOSE_SIZE = 22

local function closeButton(titleBar)
    local b = CreateFrame("Button", nil, titleBar)
    b:SetSize(CLOSE_SIZE, CLOSE_SIZE)
    b:SetPoint("RIGHT", titleBar, "RIGHT", -6, 0)
    local normal = Style.Image(b, "Close", "ARTWORK", CLOSE_SIZE, CLOSE_SIZE)
    local hover = Style.Image(b, "CloseHover", "ARTWORK", CLOSE_SIZE, CLOSE_SIZE)
    normal:SetPoint("CENTER"); hover:SetPoint("CENTER")
    hover:Hide()
    b:SetScript("OnEnter", function() hover:Show(); normal:Hide() end)
    b:SetScript("OnLeave", function() hover:Hide(); normal:Show() end)
    b:SetScript("OnClick", function() frame:Hide() end)
    return b
end

local function createTitleBar(parent)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetHeight(TITLE_H)
    bar:SetPoint("TOPLEFT", parent, "TOPLEFT", FRAME_IN, -FRAME_IN)
    bar:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -FRAME_IN, -FRAME_IN)
    Style.Slice(bar, "TitleBar")
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function() frame:StartMoving() end)
    bar:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        Options.SavePosition()
    end)
    local title = Style.Text(bar, 16, "accent")
    title:SetPoint("LEFT", bar, "LEFT", INSET, 0)
    title:SetText(L.ADDON_NAME)
    local getMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local version = Style.Text(bar, 11, "muted")
    version:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 8, 1)
    version:SetText("v" .. ((getMetadata and getMetadata(ADDON, "Version")) or ""))
    bar.close = closeButton(bar)
    return bar
end

local WINDOW_NAME = "ForeverGroupFinderOptions"

-- Where the options window was dragged to: account wide, outside the
-- profiles ({ x, y }: centre from the screen's centre, top from the
-- screen's top, as Position.Read gives them). A new window (another
-- language) opens there too.
function Options.SavePosition()
    local x, y = ns.Position.Read(frame, "TOP")
    if x then ns.AccountDB().optionsPosition = { x = x, y = y } end
end

local function placeWindow()
    local pos = ns.AccountDB().optionsPosition
    frame:ClearAllPoints()
    if type(pos) == "table" and type(pos.x) == "number" and type(pos.y) == "number" then
        frame:SetPoint("TOP", UIParent, "TOP", pos.x, pos.y)
    else
        frame:SetPoint("CENTER")
    end
end

local function createWindow()
    frame = CreateFrame("Frame", WINDOW_NAME, UIParent)
    frame:SetSize(WIDTH, HEIGHT)
    placeWindow()
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    Style.Tile(frame, "Background")
    frame.titleBar = createTitleBar(frame)
    local footer = createFooter(frame)
    local nav = createNav(frame)
    nav:SetPoint("TOPLEFT", frame.titleBar, "BOTTOMLEFT", 0, 0)
    nav:SetPoint("BOTTOMLEFT", footer, "TOPLEFT", 0, 0)
    local body = CreateFrame("Frame", nil, frame)
    body:SetPoint("TOPLEFT", frame.titleBar, "BOTTOMLEFT", NAV_W, 0)
    body:SetPoint("BOTTOMRIGHT", footer, "TOPRIGHT", 0, 0)
    frame.body = body
    createScroll(body)
    -- The gold frame lies over everything; it takes no clicks.
    local border = CreateFrame("Frame", nil, frame)
    border:SetAllPoints(frame)
    border:SetFrameLevel(frame:GetFrameLevel() + 50)
    Style.Slice(border, "Frame", "OVERLAY")
    -- Its rim moves the window, as the title bar does.
    Style.DragRim(frame, frame.titleBar)
    -- Hiding the window (ESC, the cross) takes an open dropdown list along.
    frame:SetScript("OnHide", function() Widgets.CloseList() end)
    frame:SetScript("OnShow", function() Options.Refresh() end)
    frame:Hide()
    if UISpecialFrames then
        local listed = false
        for _, name in ipairs(UISpecialFrames) do if name == WINDOW_NAME then listed = true end end
        if not listed then table.insert(UISpecialFrames, WINDOW_NAME) end
    end
end

local function ensureWindow()
    if not frame then createWindow() end
end

-- Public API ----------------------------------------------------------------------

function Options.ShowPage(id)
    ensureWindow()
    Options.generation = Options.generation + 1
    local page = pageFor(id)
    if not page then return end
    Widgets.CloseList()
    for _, p in pairs(pages) do if p ~= page then p:Hide() end end
    current = id
    if page.rebuild then
        page.rebuild()
        page:SetHeight(page.height)
    end
    frame.scrollChild:SetHeight(page.height)
    frame.scroll:SetVerticalScroll(0)
    page:Show()
    stackVisible(page)
    frame.scrollChild:SetHeight(page.height)
    for _, row in ipairs(page.rows or {}) do row:Refresh() end
    paintNav()
    updateScrollbar()
end

-- Fetches every value on the visible page again.
function Options.Refresh()
    if not frame or not current then return end
    Options.generation = Options.generation + 1
    local page = pages[current]
    if not page then return end
    stackVisible(page)
    frame.scrollChild:SetHeight(page.height)
    for _, row in ipairs(page.rows or {}) do row:Refresh() end
    updateScrollbar()
    if frame.languageRow then frame.languageRow:Refresh() end
    refreshFooter()
end
ns.RefreshOptions = Options.Refresh

-- section: a header's label key on that page to scroll to (the filter
-- bar's "Ignored (n)" opens the ignore list this way).
function Options.Open(pageID, section)
    ensureWindow()
    frame:Show()
    Options.ShowPage(pageID or current or "general")
    if section then Options.ScrollTo(section) end
end

function Options.ScrollTo(section)
    local page = current and pages[current]
    if not page then return end
    for _, row in ipairs(page.rows or {}) do
        if row.isSection and row.labelKey == section then
            local view = frame.scroll:GetHeight() or 0
            local y = row.stackY or 0
            if view > 0 then y = math.min(y, math.max(0, page.height - view)) end
            frame.scroll:SetVerticalScroll(y)
            updateScrollbar()
            return y
        end
    end
end

function Options.ScrollOffset() return frame and frame.scroll:GetVerticalScroll() or 0 end

function Options.Toggle()
    if Options.IsShown() then frame:Hide() else Options.Open() end
end

function Options.IsShown()
    return frame ~= nil and frame:IsShown()
end

-- A change from elsewhere (dragging, a slash command, a profile) shows on
-- the page.
Settings.OnChange(function()
    if frame and frame:IsShown() then Options.Refresh() end
end)

-- Every label is set when its widget is built: a new language gets a new
-- window. Frames cannot be destroyed, so the old one stays hidden and
-- unreferenced; the new one takes over its global name and page.
ns.Locale.OnChange(function()
    if not frame then return end
    local wasOpen, page = frame:IsShown(), current
    Options.SavePosition()   -- the new window opens where this one is
    frame:Hide()
    frame, pages = nil, {}
    if wasOpen then Options.Open(page) end
end)
