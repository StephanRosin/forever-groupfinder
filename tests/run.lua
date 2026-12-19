-- Tests for Forever Group Finder. Run with tests/run (Lua 5.1, as in WoW).
local M = dofile("wowmock.lua")
-- Events the client knows: registering any other name throws, as in the game.
M.validEvents = { ADDON_LOADED = true, PLAYER_LOGIN = true, PLAYER_ENTERING_WORLD = true,
    PLAYER_REGEN_ENABLED = true, PLAYER_REGEN_DISABLED = true, PLAYER_LEVEL_UP = true,
    LFG_LIST_SEARCH_RESULTS_RECEIVED = true, LFG_LIST_SEARCH_RESULT_UPDATED = true, LFG_LIST_SEARCH_FAILED = true,
    LFG_LIST_ACTIVE_ENTRY_UPDATE = true, LFG_LIST_AVAILABILITY_UPDATE = true, LFG_LIST_ENTRY_EXPIRED_TIMEOUT = true,
    LFG_LIST_ENTRY_EXPIRED_TOO_MANY_PLAYERS = true, LFG_LIST_SHOW_SEARCH = true, LOADING_SCREEN_DISABLED = true }
local ROOT = ADDONDIR
local ADDON = "ForeverGroupFinder"

local function tocLines()
    local lines = {}
    for line in io.lines(ROOT .. "/" .. ADDON .. ".toc") do lines[#lines + 1] = (line:gsub("\r", "")) end
    return lines
end

local function tocFiles()
    local files = {}
    for _, line in ipairs(tocLines()) do
        if line ~= "" and not line:match("^#") then files[#files + 1] = (line:gsub("\\", "/")) end
    end
    return files
end

local function read(f)
    local h = assert(io.open(ROOT .. "/" .. f))
    local src = h:read("*a")
    h:close()
    return src
end

local ns = {}
for _, f in ipairs(tocFiles()) do
    local chunk, err = loadfile(ROOT .. "/" .. f)
    if not chunk then error(f .. ": " .. tostring(err)) end
    local ok, e = pcall(chunk, ADDON, ns)
    if not ok then error(f .. ": " .. tostring(e)) end
end

local pass, fail = 0, 0
local function check(label, got, want)
    if got == want then
        pass = pass + 1
    else
        fail = fail + 1
        print(("  FAIL %-58s -> %s   (want: %s)"):format(label, tostring(got), tostring(want)))
    end
end
local function section(name) print(name) end

local S, Settings = ns.Settings.Get, ns.Settings

M.Fire("ADDON_LOADED", ADDON)
M.Fire("PLAYER_LOGIN")
M.Fire("PLAYER_ENTERING_WORLD")
M.RunTimers()

section("Load")
check("TOC lists existing files only", (function()
    for _, f in ipairs(tocFiles()) do
        local h = io.open(ROOT .. "/" .. f)
        if not h then return f end
        h:close()
    end
    return true
end)(), true)
check("TOC lists every Lua file once", (function()
    local listed = {}
    for _, f in ipairs(tocFiles()) do
        if listed[f] then return "twice: " .. f end
        listed[f] = true
    end
    local found = io.popen("cd '" .. ROOT .. "' && find . -name '*.lua' -not -path './tests/*' -not -path './.superpowers/*' | sed 's|^./||' | sort")
    for f in found:lines() do
        if not listed[f] then return "not in the TOC: " .. f end
    end
    return true
end)(), true)
local toc = {}
for _, line in ipairs(tocLines()) do
    local key, value = line:match("^## ([%w%-]+): *(.-) *$")
    if key then toc[key] = value end
end
check("Interface", toc.Interface, "16001")
check("Title", toc.Title, "Forever Group Finder")
check("Version", toc.Version, "1.13.3")
check("saved variables (account)", toc.SavedVariables, "ForeverGroupFinderProfiles")
check("saved variables (character)", toc.SavedVariablesPerCharacter, "ForeverGroupFinderChar")
check("compartment click", toc.AddonCompartmentFunc, "ForeverGroupFinder_OnAddonCompartmentClick")
check("compartment enter", toc.AddonCompartmentFuncOnEnter, "ForeverGroupFinder_OnAddonCompartmentEnter")
check("compartment leave", toc.AddonCompartmentFuncOnLeave, "ForeverGroupFinder_OnAddonCompartmentLeave")
check("icon", toc.IconTexture, "Interface\\AddOns\\ForeverGroupFinder\\Media\\MinimapIcon.tga")
check("icon file exists", io.open(ROOT .. "/Media/MinimapIcon.tga") ~= nil, true)
for _, lang in ipairs({ "deDE", "esES", "esMX", "frFR" }) do
    check("Notes-" .. lang, (toc["Notes-" .. lang] or "") ~= "", true)
end
for _, name in ipairs({ "L", "Locale", "On", "Print", "AfterCombat", "DB", "AccountDB", "ActiveProfile",
    "SwitchProfile", "DeleteProfile", "CopyProfileFrom", "ProfileList", "Settings", "Share", "Media",
    "Position", "Corners", "Border", "Resize", "Window", "Options", "MinimapButton", "Style", "Widgets" }) do
    check("ns." .. name, ns[name] ~= nil, true)
end
for _, name in ipairs({ "Get", "Set", "SetMany", "OnChange", "Changed", "TextStyle", "ResetProfile", "SetLocked",
    "DEFAULTS", "RANGES", "TEXT_STYLES" }) do
    check("Settings." .. name, Settings[name] ~= nil, true)
end
check("saved variables (account) table", type(ForeverGroupFinderProfiles), "table")
check("saved variables (character) table", type(ForeverGroupFinderChar), "table")
check("default profile", ns.ActiveProfile(), "Default")

section("Shipped defaults")
local D = Settings.DEFAULTS
local EXPECTED = {
    replaceBlizzard = true, minimapShow = false, minimapAngle = 215, compartment = true,
    point = "CENTER", relPoint = "CENTER", x = 0, y = 40, width = 720, height = 460,
    scale = 104, locked = false, sideWidth = 190,
    layout = "DETAILS", detailsWidth = 994, detailsHeight = 574, bookWidth = 1000, bookHeight = 640,
    minInterval = 1, levelRangeOnly = true, category = 2, sortFriendsFirst = true, playerSort = "ROLE",
    filterMyRole = true, filterLevelFits = false, hideSeen = false, hideLowRatings = false, hideClassTaken = false, whisperMarksSeen = false,
    markOpenSlot = true, showPlayers = true, rowHeight = 26, playerRowHeight = 35,
    memoryMinutes = 30,
    expiryWarnMinutes = 5,
    borderStyle = "GOLD", borderSize = 1, cornerRadius = 10,
    shadowEnabled = true, shadowSize = 9, shadowAlpha = 65,
    bgMode = "SOLID", bgAlpha = 100, bgTexture = "Blizzard Dialog Background Gold", headerLine = true,
    headerFont = "Friz Quadrata", headerSize = 17, headerFlag = "SHADOW",
    activityFont = "Friz Quadrata", activitySize = 16, activityFlag = "SHADOW",
    nameFont = "Friz Quadrata", nameSize = 11, nameFlag = "SHADOW",
    commentFont = "Friz Quadrata", commentSize = 11, commentFlag = "SHADOW",
    smallFont = "Friz Quadrata", smallSize = 11, smallFlag = "SHADOW",
    levelFont = "Friz Quadrata", levelSize = 15, levelFlag = "SHADOW",
    locationFont = "Friz Quadrata", locationSize = 12, locationFlag = "SHADOW",
    chipFont = "Friz Quadrata", chipSize = 12, chipFlag = "SHADOW",
    ageFont = "Friz Quadrata", ageSize = 10, ageFlag = "SHADOW",
    playerRoleIconSize = 0, groupRoleIconSize = 24, classIconSize = 26, classColorNames = true, seenAlpha = 45,
    abbreviate = true,
    noRoomAlpha = 45, buttonHeight = 22, chipHeight = 20, buttonTextSize = 12, theme = "CLASSIC",
}
local expectedCount = 0
for key, want in pairs(EXPECTED) do
    expectedCount = expectedCount + 1
    check("default " .. key, D[key], want)
end
local COLORS = {
    borderColor = { 0, 0, 0, 1 }, bgColor = { 0.047, 0.047, 0.055 }, headerColor = { 1, 0.82, 0.29 },
    activityColor = { 1, 0.82, 0.29 }, nameColor = { 1, 1, 1 }, commentColor = { 0.79, 0.76, 0.69 },
    smallColor = { 0.55, 0.54, 0.5 }, levelColor = { 1, 1, 1 }, locationColor = { 1, 0.82, 0.29 },
    chipColor = { 0.79, 0.76, 0.69 }, ageColor = { 0.55, 0.54, 0.5 },
    chipBorderColor = { 0.2, 0.2, 0.2 }, openEdgeColor = { 0.25, 0.75, 0.37 },
}
for key, want in pairs(COLORS) do
    expectedCount = expectedCount + 1
    check("default " .. key, Settings.SameValue(D[key], want), true)
end
check("default languages", next(D.languages), nil)
check("no listing templates any more", D.templates, nil)
check("default whisper templates", #D.whisperTemplates, 1)
check("default whisper text", D.whisperTemplates[1], "Hi! Still looking for {role}? I'm a level {level} {class}.")
local total = 0
for _ in pairs(D) do total = total + 1 end
check("no other default (languages, playstyles and whisperTemplates are the three tables)", total, expectedCount + 3)
local RANGES = {
    width = { 560, 1100 }, height = { 320, 800 }, scale = { 50, 150 }, sideWidth = { 150, 280 },
    detailsWidth = { 720, 1300 }, detailsHeight = { 360, 900 },
    bookWidth = { 720, 1300 }, bookHeight = { 400, 900 },
    minInterval = { 1, 15 }, rowHeight = { 16, 36 }, playerRowHeight = { 26, 50 }, memoryMinutes = { 5, 240 },
    expiryWarnMinutes = { 1, 15 }, borderSize = { 1, 8 }, cornerRadius = { 0, 12 }, shadowSize = { 1, 20 },
    x = { -4000, 4000 }, y = { -4000, 4000 },
    shadowAlpha = { 0, 100 }, bgAlpha = { 0, 100 }, headerSize = { 8, 24 }, activitySize = { 8, 20 },
    nameSize = { 8, 20 }, commentSize = { 8, 18 }, smallSize = { 7, 16 },
    minimapAngle = { 0, 360 },   -- the options slider; dragging sets it too
    playerRoleIconSize = { 0, 48 }, groupRoleIconSize = { 10, 28 }, classIconSize = { 8, 28 }, seenAlpha = { 10, 100 }, noRoomAlpha = { 10, 100 }, buttonHeight = { 18, 32 }, chipHeight = { 14, 28 }, buttonTextSize = { 9, 18 },
    levelSize = { 8, 24 }, locationSize = { 8, 20 }, chipSize = { 7, 16 }, ageSize = { 7, 16 },
}
local rangeCount = 0
for key, want in pairs(RANGES) do
    rangeCount = rangeCount + 1
    local got = Settings.RANGES[key]
    check("range " .. key, got and (got[1] .. "-" .. got[2]), want[1] .. "-" .. want[2])
    check("default of " .. key .. " is in its range", D[key] >= want[1] and D[key] <= want[2], true)
end
local rangesTotal = 0
for _ in pairs(Settings.RANGES) do rangesTotal = rangesTotal + 1 end
check("no other range", rangesTotal, rangeCount)
check("text styles", table.concat(Settings.TEXT_STYLES, ","), "header,activity,name,comment,small,level,location,chip,age")
check("list styles", table.concat(Settings.LIST_STYLES, ","), "activity,name,level,location,chip,comment,age")
for _, name in ipairs(Settings.TEXT_STYLES) do
    for _, part in ipairs({ "Font", "Size", "Flag", "Color" }) do
        check("default " .. name .. part, D[name .. part] ~= nil, true)
    end
end

section("Settings")
Settings.Set("width", 900)
check("set and get", S("width"), 900)
check("stored", ns.DB().width, 900)
Settings.Set("width", D.width)
check("default is not stored", ns.DB().width, nil)
check("get falls back", S("width"), 720)
Settings.Set("width", 5000)
check("clamped to the maximum", S("width"), 1100)
Settings.Set("width", 1)
check("clamped to the minimum", S("width"), 560)
Settings.Set("minInterval", 0)
check("search interval never below 1 s", S("minInterval"), 1)
Settings.Set("scale", 103.6)
check("whole numbers", S("scale"), 104)
check("rounded to the default is not stored", ns.DB().scale, nil)
Settings.ResetProfile()
check("only non-defaults are stored", next(ns.DB()), nil)
local seen = {}
Settings.OnChange(function(key) seen[#seen + 1] = tostring(key) end)
Settings.SetMany({ x = 30, y = 80, width = D.width })
check("SetMany: one change", table.concat(seen, ","), "nil")
check("SetMany values", S("x") + S("y"), 110)
check("SetMany drops defaults", ns.DB().width, nil)
Settings.Set("x", 12)
check("Set reports its key", seen[#seen], "x")
check("text style size", Settings.TextStyle("comment").size, 11)
check("text style font", Settings.TextStyle("header").font, "Friz Quadrata")
Settings.SetLocked(true)
check("lock", S("locked"), true)
Settings.SetLocked(false)
check("unlock", S("locked"), false)
check("unlocked stores nothing", ns.DB().locked, nil)
Settings.ResetProfile()
-- Tables are stored whole, and only when they differ.
Settings.Set("languages", { "deDE", "enUS" })
check("languages stored whole", #ns.DB().languages, 2)
Settings.Set("languages", {})
check("empty languages is the default", ns.DB().languages, nil)
Settings.Set("whisperTemplates", { "Hi! Still looking for {role}? I'm a level {level} {class}." })
check("default whisper templates are not stored", ns.DB().whisperTemplates, nil)
Settings.Set("whisperTemplates", { "one", "two" })
check("whisper templates stored whole", #ns.DB().whisperTemplates, 2)
local wlist = { "one", "two" }
Settings.Set("whisperTemplates", wlist)
wlist[1] = "changed later"
check("a stored table is a copy", ns.DB().whisperTemplates[1], "one")
Settings.Set("whisperTemplates", nil)
check("colour differing from the default is stored", (function()
    Settings.Set("nameColor", { 1, 0, 0 })
    return ns.DB().nameColor[2]
end)(), 0)
Settings.Set("nameColor", { 1, 1, 1 })
check("colour equal to the default is not stored", ns.DB().nameColor, nil)
local got = S("languages")
got[1] = "frFR"
check("Get hands out a copy of a default table", next(D.languages), nil)
Settings.ResetProfile()

section("Profiles")
Settings.Set("width", 800)
ns.SwitchProfile("Raid")
check("new profile starts from the current", S("width"), 800)
check("two profiles", #ns.ProfileList(), 2)
Settings.Set("width", 640)
ns.SwitchProfile("Default")
check("other profile unchanged", S("width"), 800)
check("character stores the name", ForeverGroupFinderChar.active, "Default")
check("copy from", ns.CopyProfileFrom("Raid"), true)
check("copied", S("width"), 640)
ns.SwitchProfile("Raid")
check("delete the active one", ns.DeleteProfile("Raid"), true)
check("falls back to Default", ns.ActiveProfile(), "Default")
check("delete unknown", ns.DeleteProfile("nope"), false)
M.chat = {}
ns.AskDeleteProfile()
check("last profile refused", M.chat[1] ~= nil and M.chat[1]:find("last profile", 1, true) ~= nil, true)
local changes = 0
Settings.OnChange(function(key) if key == nil then changes = changes + 1 end end)
ns.SwitchProfile("Other")
check("a profile switch tells everyone", changes, 1)
ns.SwitchProfile("Default")
ns.DeleteProfile("Other")
Settings.ResetProfile()

section("Export and import")
Settings.Set("width", 777)
Settings.Set("bgColor", { 0.1, 0.2, 0.3 })
Settings.Set("borderStyle", "GOLD")
Settings.Set("languages", { "deDE" })
Settings.Set("whisperTemplates", { "a", "b {role}" })
Settings.Set("headerFlag", "OUTLINE")
local text = ns.Share.Export()
check("prefix", text:sub(1, 5), "FGF1:")
check("prefix constant", ns.Share.PREFIX, "FGF1:")
Settings.ResetProfile()
check("reset", S("width"), D.width)
check("import", ns.Share.Import(text), true)
check("number back", S("width"), 777)
check("colour back", S("bgColor")[3], 0.3)
check("enum back", S("borderStyle"), "GOLD")
check("flag back", S("headerFlag"), "OUTLINE")
check("languages back", S("languages")[1], "deDE")
check("whisper templates back", S("whisperTemplates")[2], "b {role}")
check("export is the same after a round trip", ns.Share.Export(), text)
check("only non-defaults travel", select(2, text:gsub("s%d+:", "")) < 40, true)
check("garbage refused", ns.Share.Import("hello"), nil)
check("a combat meter string is refused", ns.Share.Import("FCM1:t}"), nil)
check("a quest log string is refused", ns.Share.Import("FQL1:t}"), nil)
check("code is never run", ns.Share.Import("FGF1:s5:os.ex"), nil)
check("truncated string refused", ns.Share.Import(text:sub(1, #text - 3)), nil)
check("unknown keys skipped", ns.Share.Import("FGF1:ts6:bogus!b1}"), true)
check("unknown key not stored", ns.DB().bogus, nil)
Settings.ResetProfile()
check("bad enum values skipped", ns.Share.Import("FGF1:ts11:borderStyles3:BAD"
    .. "s6:bgModes5:SOLIDs10:headerFlags6:Italic}"), true)
check("a removed setting (roleOverride) is skipped", ns.Share.Import("FGF1:ts12:roleOverrides4:TANK}"), true)
check("removed setting not stored", ns.DB().roleOverride, nil)
check("bad borderStyle not stored", ns.DB().borderStyle, nil)
check("bad flag not stored", ns.DB().headerFlag, nil)
check("good enum kept", ns.Share.Import("FGF1:ts11:borderStyles4:GOLDs8:nameFlags7:OUTLINE}"), true)
check("enum imported", S("borderStyle"), "GOLD")
check("flag imported", S("nameFlag"), "OUTLINE")
check("wrong type skipped", ns.Share.Import("FGF1:ts5:widths3:abcs6:locked" .. "n1;}"), true)
check("wrong type not stored", ns.DB().width, nil)
check("wrong type (bool) not stored", ns.DB().locked, nil)
check("bad anchors skipped", ns.Share.Import("FGF1:ts5:points6:MIDDLEs8:relPoints3:TOP}"), true)
check("bad point not stored", ns.DB().point, nil)
check("good relPoint kept", S("relPoint"), "TOP")
check("good point kept", ns.Share.Import("FGF1:ts5:points10:BOTTOMLEFT}") and S("point"), "BOTTOMLEFT")
check("x and y are clamped", ns.Share.Import("FGF1:ts1:xn99999;s1:yn-99999;}"), true)
check("x clamped", S("x"), 4000)
check("y clamped", S("y"), -4000)
check("known category kept", ns.Share.Import("FGF1:ts8:categoryn114;}") and S("category"), 114)
check("unknown category dropped", ns.Share.Import("FGF1:ts8:categoryn7;}"), true)
check("unknown category not stored", ns.DB().category, nil)
check("numbers are clamped", ns.Share.Import("FGF1:ts5:widthn99999;}"), true)
check("clamped width", S("width"), 1100)
check("an old listing template list is dropped silently", ns.Share.Import("FGF1:ts9:templatest" .. "n1;s3:abc}}"), true)
check("listing templates not stored", ns.DB().templates, nil)
check("a table where a number belongs is skipped", ns.Share.Import("FGF1:ts5:widtht}}"), true)
check("table for number not stored", ns.DB().width, nil)
Settings.ResetProfile()

section("Locale")
local Locale = ns.Locale
check("game language by default", Locale.Current(), "enUS")
check("setting by default", Locale.Setting(), "AUTO")
check("de resolves", Locale.Resolve("AUTO", "deDE"), "deDE")
check("esMX gets Spanish", Locale.Resolve("AUTO", "esMX"), "esES")
check("unknown game language gets English", Locale.Resolve("AUTO", "koKR"), "enUS")
check("a chosen language beats the game", Locale.Resolve("frFR", "deDE"), "frFR")
Locale.Set("deDE")
check("German applied", ns.L.PAGE_PROFILES, "Profile")
check("stored in the account, not in a profile", ForeverGroupFinderProfiles.language, "deDE")
ns.SwitchProfile("Elsewhere")
check("a profile switch keeps the language", Locale.Current(), "deDE")
ns.SwitchProfile("Default")
ns.DeleteProfile("Elsewhere")
Locale.Set("AUTO")
check("auto stores nothing", ForeverGroupFinderProfiles.language, nil)
check("back to English", ns.L.PAGE_PROFILES, "Profiles")
check("a missing key shows as itself", ns.L.NO_SUCH_KEY, "NO_SUCH_KEY")

section("Options window")
ns.Options.Open()
check("window shown", ns.Options.IsShown(), true)
local function rowFor(label, field)
    for _, f in ipairs(M.frames) do
        if f[field] and f.label and f.label._text and f.label._text:find(label, 1, true) and f:IsVisible() then
            return f
        end
    end
end
local pageIds = {}
for _, page in ipairs(ns.Options.PAGES) do pageIds[#pageIds + 1] = page.id end
check("pages", table.concat(pageIds, ","), "general,window,appearance,text,look,list,templates,profiles")
for _, page in ipairs(ns.Options.PAGES) do
    local ok, err = pcall(ns.Options.ShowPage, page.id)
    check("page " .. page.id .. " builds", ok, true)
    if not ok then print(err) end
end
for _, id in ipairs(pageIds) do check("nav button " .. id, M.byName["ForeverGroupFinderNav" .. id] ~= nil, true) end
ns.Options.ShowPage("general")
check("replace row", rowFor("Open this finder instead", "box") ~= nil, true)
check("minimap row", rowFor("Minimap button", "box") ~= nil, true)
check("compartment row", rowFor("addon list", "box") ~= nil, true)
check("language dropdown in the nav", ns.Options.languageRow ~= nil or rowFor("Language", "button") ~= nil, true)
ns.Options.ShowPage("profiles")
check("profile row", rowFor("Active profile", "button") ~= nil, true)
-- Every setting has a row on some page (the X / Y sliders also write the
-- anchor; minimapAngle is dragged too).
local reachable = {}
for _, page in ipairs(ns.Options.PAGES) do
    local specs = page.rows()
    for _, opt in ipairs(specs) do
        if opt.key then reachable[opt.key] = page.id end
        for _, key in ipairs(opt.keys or {}) do reachable[key] = page.id end
    end
    ns.Options.ShowPage(page.id)
    local built = M.byName["ForeverGroupFinderPage" .. page.id]
    check("page " .. page.id .. " has its rows", built ~= nil and #built.allRows, #specs)
end
for key in pairs(Settings.DEFAULTS) do check("setting " .. key .. " is on an options page", reachable[key] ~= nil, true) end
check("replace Blizzard on General", reachable.replaceBlizzard, "general")
check("compartment on General", reachable.compartment, "general")
check("scale on Window", reachable.scale, "window")
check("side width on Window", reachable.sideWidth, "window")
check("border on Appearance", reachable.borderStyle, "appearance")
check("comment colour on List look", reachable.commentColor, "look")
check("header colour on Text", reachable.headerColor, "text")
for _, key in ipairs({ "rowHeight", "playerRowHeight", "playerRoleIconSize", "groupRoleIconSize", "classIconSize",
    "classColorNames", "chipBorderColor", "openEdgeColor", "seenAlpha", "levelSize", "levelColor", "locationSize",
    "locationColor", "chipSize", "chipColor", "ageSize", "ageColor", "activitySize", "activityColor", "nameSize" }) do
    check(key .. " on List look", reachable[key], "look")
end
check("no role override any more", Settings.DEFAULTS.roleOverride, nil)
check("memory on List", reachable.memoryMinutes, "list")
check("whispers on Templates", reachable.whisperTemplates, "templates")
-- Window page.
ns.Options.ShowPage("window")
Settings.Set("layout", "SIDEBAR")   -- the side width shows for the sidebar layout
ns.Options.ShowPage("window")
local wRow = rowFor("Width of the side panel", "slider")
check("side width slider", wRow ~= nil, true)
wRow.slider:GetScript("OnValueChanged")(wRow.slider, 200, true)
check("side width set", S("sideWidth"), 200)
Settings.Set("sideWidth", nil)
Settings.Set("layout", nil)
local xRow = rowFor("Horizontal", "slider")
xRow.slider:GetScript("OnValueChanged")(xRow.slider, 120, true)
check("X slider: x", S("x"), 120)
check("X slider: anchored at the top", S("point") .. "/" .. S("relPoint"), "TOP/TOP")
local resetButton
for _, f in ipairs(M.frames) do
    if f.text and f.text._text == "Reset position and size" and f:IsVisible() then resetButton = f end
end
check("reset button", resetButton ~= nil, true)
resetButton:GetScript("OnClick")(resetButton)
check("reset: back to the defaults", S("x") .. "/" .. S("point"), "0/CENTER")
check("lock on the Window page", rowFor("Locked", "box") ~= nil, true)
-- The options window keeps its place (and page) when the language changes.
do
local Locale = ns.Locale
ns.Options.Open("look")
local of = M.byName.ForeverGroupFinderOptions
of._rect = { 300, 200, of:GetWidth(), of:GetHeight() }
local bar = of.titleBar
bar:GetScript("OnDragStart")(bar)
bar:GetScript("OnDragStop")(bar)
local saved = ns.AccountDB().optionsPosition
check("options position stored on drag", saved ~= nil and saved.x .. "/" .. saved.y,
    (300 + of:GetWidth() / 2 - 960) .. "/" .. (200 + of:GetHeight() - 1080))
of._rect = { 500, 100, of:GetWidth(), of:GetHeight() }
Locale.Set("deDE")
local nf = M.byName.ForeverGroupFinderOptions
check("a new window for the language", nf ~= of, true)
check("still open", ns.Options.IsShown(), true)
check("same page", M.byName.ForeverGroupFinderPagelook:IsShown(), true)
check("where the old one was", nf._points.TOP and (nf._points.TOP[3] .. "/" .. nf._points.TOP[4]),
    (500 + of:GetWidth() / 2 - 960) .. "/" .. (100 + of:GetHeight() - 1080))
Locale.Set("AUTO")
ns.AccountDB().optionsPosition = nil
end
-- Text page: five styles.
ns.Options.ShowPage("text")
local sizeRows = 0
for _, f in ipairs(M.frames) do
    if f.slider and f.label and f.label._text == "Size" and f:IsVisible() then sizeRows = sizeRows + 1 end
end
check("two text styles outside the list", sizeRows, 2)
ns.Options.ShowPage("look")
sizeRows = 0
for _, f in ipairs(M.frames) do
    if f.slider and f.label and f.label._text == "Size" and f:IsVisible() then sizeRows = sizeRows + 1 end
end
check("seven list styles on List look", sizeRows, 7)
-- Appearance: the flat colour only for a flat border.
ns.Options.ShowPage("appearance")
check("border colour hidden without a flat border", rowFor("Colour (flat)", "swatch") == nil, true)
Settings.Set("borderStyle", "FLAT")
check("border colour shown for a flat border", rowFor("Colour (flat)", "button") ~= nil or rowFor("Colour (flat)", "swatch") ~= nil, true)
Settings.Set("borderStyle", nil)
-- List & Filters: role, languages, the ignore list.
local function itemFor(text)
    for _, f in ipairs(M.frames) do
        if f.button and f.text and f.text._text == text and f:IsVisible() then return f end
    end
end
ns.Options.ShowPage("list")
check("ignore list empty hint", (function()
    for _, f in ipairs(M.frames) do
        if f.text and f.text._text == "No one is ignored." and f:IsVisible() then return true end
    end
    return false
end)(), true)
local addRow = rowFor("Add a name", "edit")
check("ignore input", addRow ~= nil, true)
addRow.edit:SetText("  Grumpy  ")
addRow.edit:GetScript("OnEnterPressed")(addRow.edit)
check("ignored from the options", ns.Memory.IsIgnored("Grumpy"), true)
check("listed", itemFor("Grumpy") ~= nil, true)
check("input empty again", addRow.edit:GetText(), "")
addRow.edit:SetText("   ")
addRow.edit:GetScript("OnEnterPressed")(addRow.edit)
check("blank name ignored", #ns.Memory.IgnoreList(), 1)
local item = itemFor("Grumpy")
item.button:GetScript("OnClick")(item.button)
check("removed from the ignore list", ns.Memory.IsIgnored("Grumpy"), false)
check("its row gone", itemFor("Grumpy"), nil)
for i = 1, ns.Options.LIST_SLOTS + 3 do ns.Memory.Ignore(("P%02d"):format(i)) end
ns.Options.Refresh()
check("more than the slots: a line says how many", (function()
    for _, f in ipairs(M.frames) do
        if f.text and f.text._text == "... and 3 more" and f:IsVisible() then return true end
    end
    return false
end)(), true)
for _, name in ipairs(ns.Memory.IgnoreList()) do ns.Memory.Unignore(name) end
local deRow = rowFor("Deutsch", "box")
check("language tick", deRow ~= nil, true)
deRow.box:GetScript("OnClick")(deRow.box)
check("language ticked", table.concat(S("languages"), ","), "deDE")
deRow.box:GetScript("OnClick")(deRow.box)
check("language unticked: nothing stored", ns.DB().languages, nil)
-- Templates: the whispers (no listing templates any more).
ns.Options.ShowPage("templates")
check("no listing templates in the options", ns.Listing.Templates, nil)
local w1 = rowFor("Whisper 1", "edit")
check("default whisper shown", w1 ~= nil and w1.edit:GetText(), Settings.DEFAULTS.whisperTemplates[1])
check("no second whisper row", rowFor("Whisper 2", "edit"), nil)
local newW = rowFor("New whisper", "edit")
newW.edit:SetText("Need a {role}?")
newW.edit:GetScript("OnEnterPressed")(newW.edit)
check("whisper added", S("whisperTemplates")[2], "Need a {role}?")
check("second whisper row", rowFor("Whisper 2", "edit") ~= nil, true)
w1.edit:SetText("Hello {class}")
w1.edit:GetScript("OnEnterPressed")(w1.edit)
check("whisper edited", S("whisperTemplates")[1], "Hello {class}")
w1.edit:SetText("")
w1.edit:GetScript("OnEnterPressed")(w1.edit)
check("emptied whisper removed", table.concat(S("whisperTemplates"), "|"), "Need a {role}?")
local defaultsButton
for _, f in ipairs(M.frames) do
    if f.text and f.text._text == "Default whispers" and f:IsVisible() then defaultsButton = f end
end
defaultsButton:GetScript("OnClick")(defaultsButton)
check("whispers back to the default: nothing stored", ns.DB().whisperTemplates, nil)
check("nothing left over in the profile", next(ns.DB()), nil)
ns.Options.Toggle()
check("closed", ns.Options.IsShown(), false)
check("interface options page", M.registered[1], "Forever Group Finder")

section("Minimap button, compartment and slash command")
-- The window opens and would search; the finder is unavailable here, so no
-- search is started before the Finder tests.
M.lfg.canUse = false
local mb = M.byName["Forever Group Finder Minimap"]
check("minimap button", mb ~= nil, true)
mb:GetScript("OnClick")(mb, "RightButton")
check("right-click locks", S("locked"), true)
mb:GetScript("OnClick")(mb, "RightButton")
check("right-click unlocks", S("locked"), false)
mb:GetScript("OnClick")(mb, "LeftButton")
check("left-click opens the window", ns.Window.IsShown(), true)
mb:GetScript("OnClick")(mb, "LeftButton")
check("left-click closes the window", ns.Window.IsShown(), false)
check("minimap button hidden by default", mb:IsShown(), false)
Settings.Set("minimapShow", true)
check("shown by the setting", mb:IsShown(), true)
Settings.Set("minimapShow", nil)
check("hidden again", mb:IsShown(), false)
Settings.Set("minimapAngle", 100)
check("angle is stored", ns.DB().minimapAngle, 100)
Settings.Set("minimapAngle", nil)
check("compartment click", type(ForeverGroupFinder_OnAddonCompartmentClick), "function")
check("compartment enter", type(ForeverGroupFinder_OnAddonCompartmentEnter), "function")
check("compartment leave", type(ForeverGroupFinder_OnAddonCompartmentLeave), "function")
ForeverGroupFinder_OnAddonCompartmentClick(nil, "LeftButton")
check("compartment left-click toggles the window", ns.Window.IsShown(), true)
ns.Window.Hide()
ForeverGroupFinder_OnAddonCompartmentClick(nil, "RightButton")
check("compartment right-click locks", S("locked"), true)
ForeverGroupFinder_OnAddonCompartmentClick(nil, "RightButton")
check("compartment tooltip", pcall(ForeverGroupFinder_OnAddonCompartmentEnter, nil, CreateFrame("Frame")), true)
check("compartment tooltip leave", pcall(ForeverGroupFinder_OnAddonCompartmentLeave, nil, CreateFrame("Frame")), true)
-- The setting takes our entry out of a compartment list and puts it back.
AddonCompartmentFrame = { registeredAddons = { { text = "Other" }, { text = "Forever Group Finder" } },
    UpdateDisplay = function() end }
Settings.Set("compartment", false)
check("compartment entry removed", #AddonCompartmentFrame.registeredAddons, 1)
check("the other entry stays", AddonCompartmentFrame.registeredAddons[1].text, "Other")
Settings.Set("compartment", nil)
check("compartment entry back", #AddonCompartmentFrame.registeredAddons, 2)
AddonCompartmentFrame = nil
check("no compartment frame is fine", pcall(Settings.Set, "compartment", false), true)
Settings.Set("compartment", nil)

check("/fgf slash", SLASH_FOREVERGROUPFINDER1, "/fgf")
check("/forevergroupfinder slash", SLASH_FOREVERGROUPFINDER2, "/forevergroupfinder")
local function words(msg)
    local command, args = ns.ParseCommand(msg)
    return command .. "|" .. table.concat(args, ",")
end
check("parse: empty", words(""), "|")
check("parse: nil", words(nil), "|")
check("parse: spaces", words("   "), "|")
check("parse: lower-cased", words("  LOCK  "), "lock|")
check("parse: arguments", words("options  general now"), "options|general,now")
SlashCmdList["FOREVERGROUPFINDER"]("")
check("/fgf toggles the window", ns.Window.IsShown(), true)
SlashCmdList["FOREVERGROUPFINDER"]("")
check("/fgf toggles it back", ns.Window.IsShown(), false)
SlashCmdList["FOREVERGROUPFINDER"]("options")
check("/fgf options opens the options", ns.Options.IsShown(), true)
ns.Options.Toggle()
SlashCmdList["FOREVERGROUPFINDER"]("lock")
check("/fgf lock", S("locked"), true)
SlashCmdList["FOREVERGROUPFINDER"]("unlock")
check("/fgf unlock", S("locked"), false)
SlashCmdList["FOREVERGROUPFINDER"]("LOCK")
check("/fgf is case-insensitive", S("locked"), true)
SlashCmdList["FOREVERGROUPFINDER"]("unlock")
Settings.SetMany({ x = 300, y = 5, width = 900, height = 700, scale = 120, point = "TOP" })
SlashCmdList["FOREVERGROUPFINDER"]("reset")
check("/fgf reset: x", S("x"), 0)
check("/fgf reset: y", S("y"), 40)
check("/fgf reset: size", S("width") + S("height") + S("scale"), 720 + 460 + 104)
check("/fgf reset: point", S("point"), "CENTER")
check("/fgf reset keeps the rest", (function()
    Settings.Set("minimapShow", false)
    SlashCmdList["FOREVERGROUPFINDER"]("reset")
    local kept = S("minimapShow")
    Settings.Set("minimapShow", nil)
    return kept
end)(), false)
check("/fgf reset stores nothing", next(ns.DB()), nil)
SlashCmdList["FOREVERGROUPFINDER"]("search")
check("/fgf search opens the window", ns.Window.IsShown(), true)
check("/fgf search again keeps it open", pcall(SlashCmdList["FOREVERGROUPFINDER"], "search") and ns.Window.IsShown(), true)
ns.Window.Hide()
M.chat = {}
SlashCmdList["FOREVERGROUPFINDER"]("ignore Grumpy-Realm")
check("/fgf ignore", ns.Memory.IsIgnored("Grumpy-Realm"), true)
check("/fgf ignore keeps the case", ns.Memory.IsIgnored("grumpy-realm"), false)
check("/fgf ignore says so", M.chat[1] ~= nil and M.chat[1]:find("Grumpy-Realm is ignored", 1, true) ~= nil, true)
SlashCmdList["FOREVERGROUPFINDER"]("UNIGNORE Grumpy-Realm")
check("/fgf unignore", ns.Memory.IsIgnored("Grumpy-Realm"), false)
check("/fgf unignore says so", M.chat[2] ~= nil and M.chat[2]:find("no longer ignored", 1, true) ~= nil, true)
SlashCmdList["FOREVERGROUPFINDER"]("unignore Grumpy-Realm")
check("/fgf unignore of someone not ignored", M.chat[3] ~= nil and M.chat[3]:find("not on the ignore list", 1, true) ~= nil, true)
SlashCmdList["FOREVERGROUPFINDER"]("ignore")
check("/fgf ignore without a name", M.chat[4] ~= nil and M.chat[4]:find("/fgf ignore <name>", 1, true) ~= nil, true)
SlashCmdList["FOREVERGROUPFINDER"]("unignore")
check("/fgf unignore without a name", M.chat[5] ~= nil and M.chat[5]:find("/fgf unignore <name>", 1, true) ~= nil, true)
check("nothing ignored", #ns.Memory.IgnoreList(), 0)
M.chat = {}
SlashCmdList["FOREVERGROUPFINDER"]("what")
check("usage", M.chat[1] ~= nil and M.chat[1]:find("/fgf", 1, true) ~= nil, true)
check("usage names the new commands", M.chat[1]:find("search, ignore <name>, unignore <name>", 1, true) ~= nil, true)

M.lfg.canUse = true
section("Events and combat")
local fired = 0
check("the client would reject the event", pcall(CreateFrame("Frame").RegisterEvent, CreateFrame("Frame"), "SOME_UNKNOWN_EVENT"), false)
check("ns.On survives an unknown event", (pcall(ns.On, "SOME_UNKNOWN_EVENT", function() fired = fired + 1 end)), true)
ns.On("PLAYER_ENTERING_WORLD", function() fired = fired + 1 end)
M.Fire("PLAYER_ENTERING_WORLD")
check("ns.On delivers", fired, 1)
check("AfterCombat runs at once out of combat", (function()
    local now = 0
    ns.AfterCombat("now", function() now = 1 end)
    return now
end)(), 1)
M.state.combat = true
local ran = 0
ns.AfterCombat("k", function() ran = ran + 1 end)
ns.AfterCombat("k", function() ran = ran + 10 end)
check("deferred in combat", ran, 0)
check("pending", ns.PendingAfterCombat(), 1)
M.state.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
check("runs after combat (the last one under a key)", ran, 10)

section("Mock secrets")
local sv = M.Secret(5)
check("issecretvalue", issecretvalue(sv), true)
check("plain is not secret", issecretvalue(5), false)
check("compare raises", pcall(function() return sv < 3 end), false)
check("secret vs secret raises", pcall(function() return sv == M.Secret(5) end), false)
check("arithmetic raises", pcall(function() return sv + 1 end), false)
check("concatenation raises", pcall(function() return "x" .. sv end), false)
check("%d raises", pcall(string.format, "%d", sv), false)
check("%.0f is allowed", M.Reveal(string.format("%.0f", sv)), "5")
check("%s is allowed", M.Reveal(("<%s>"):format(M.Secret("Bob"))), "<Bob>")
check("a formatted secret stays secret", issecretvalue(string.format("%s", M.Secret("Bob"))), true)
check("secret key found", M.FindSecretKey({ a = { [sv] = 1 } }) ~= nil, true)


section("Languages")
local base = ns.Locales.enUS
local languages = 0
for code, strings in pairs(ns.Locales) do
    languages = languages + 1
    for key in pairs(base) do check(code .. " has " .. key, strings[key] ~= nil, true) end
    for key in pairs(strings) do check(code .. ": " .. key .. " is known", base[key] ~= nil, true) end
    for key, value in pairs(base) do
        local want = select(2, value:gsub("%%[ds]", ""))
        local got = strings[key] and select(2, strings[key]:gsub("%%[ds]", "")) or want
        check(code .. ": placeholders of " .. key, got, want)
        local braces = {}
        for name in value:gmatch("{%w+}") do braces[#braces + 1] = name end
        for _, name in ipairs(braces) do
            check(code .. ": " .. name .. " kept in " .. key, strings[key] and strings[key]:find(name, 1, true) ~= nil, true)
        end
    end
    for key, value in pairs(strings) do
        check(code .. ": " .. key .. " is not empty", value ~= "", true)
    end
end
check("four languages", languages, 4)
check("language choices", #ns.Locale.CHOICES, 4)
for _, choice in ipairs(ns.Locale.CHOICES) do check("choice " .. choice.value .. " exists", ns.Locales[choice.value] ~= nil, true) end
for _, strings in pairs(ns.Locales) do
    check("addon name", strings.ADDON_NAME, "Forever Group Finder")
    for key, value in pairs(strings) do
        check("no combat meter leftovers in " .. key, value:find("Combat Meter", 1, true) or value:find("/fcm", 1, true)
            or value:find("Quest Log", 1, true) or value:find("/fql", 1, true), nil)
    end
end
for key, value in pairs(ns.Locales.deDE) do
    for _, bad in ipairs({ "oess", "oesch", "oehe", "aende", "ueber", "fuer", "Rueck", "schliess" }) do
        check("no umlaut workaround in " .. key .. " (" .. bad .. ")", value:find(bad), nil)
    end
end
-- Every key the code uses exists in English.
local keysUsed = 0
for _, f in ipairs(tocFiles()) do
    local src = read(f)
    for key in src:gmatch("L%.([A-Z][A-Z0-9_]+)") do check(f .. " uses known L." .. key, base[key] ~= nil, true) end
    for key in src:gmatch('"([A-Z]+_[A-Z0-9_]+)"') do
        local prefix = key:match("^(%u+)_")
        if prefix == "OPT" or prefix == "PAGE" or prefix == "STYLE" or prefix == "TIP" or prefix == "MSG" then
            keysUsed = keysUsed + 1
            check(f .. " uses known " .. key, base[key] ~= nil, true)
        end
    end
end
check("label keys are found in the code", keysUsed > 10, true)
-- Every setting that will get a label has one.
for _, name in ipairs(Settings.TEXT_STYLES) do check("style label " .. name, base["STYLE_" .. name:upper()] ~= nil, true) end

section("Finder")
local F, lfg = ns.Finder, M.lfg
check("Finder exists", F ~= nil, true)
lfg.reset()
M.state.time = 5000
local function res(id, extra)
    local r = { searchResultID = id, activityIDs = { 4 }, leaderName = "Lead" .. id, comment = "tank pls", numMembers = 2,
        age = 30, numCharFriends = 1, numBNetFriends = 2, numGuildMates = 3, isDelisted = false, voiceMode = 0,
        newPlayerFriendly = true }
    for k, v in pairs(extra or {}) do r[k] = v end
    lfg.results[id] = r
    lfg.members[id] = { { name = "Lead" .. id, level = 60, classFilename = "WARRIOR", assignedRole = "TANK",
        lfgRoles = { tank = true, healer = false, dps = false }, areaName = "Ragefire Chasm", isLeader = true },
        { name = "Mate", level = 58, classFilename = "MAGE", assignedRole = "DAMAGER",
        lfgRoles = { tank = false, healer = false, dps = true }, areaName = "Orgrimmar", isLeader = false } }
    lfg.counts[id] = { TANK = 1, HEALER = 0, DAMAGER = 1, TANK_REMAINING = 0, HEALER_REMAINING = 1, DAMAGER_REMAINING = 2 }
end

-- search: click gate, throttle, pending, language filter
check("no search yet", F.LastSearchAge(), nil)
check("not searching", F.IsSearching(), false)
local ok, why = lfg.click(F.Search, { categoryID = 2, activityIDs = { 4, 5 } })
check("search accepted", ok, true)
check("search reached the client", #lfg.searches, 1)
check("category passed", lfg.searches[1][1], 2)
check("filters are 0", lfg.searches[1][2] == 0 and lfg.searches[1][3] == 0, true)
check("no language filter when none given", lfg.searches[1][4], nil)
check("cross faction off", lfg.searches[1][5], false)
check("no advanced filter", lfg.searches[1][6], nil)
check("activities passed", lfg.searches[1][7][2], 5)
check("searching", F.IsSearching(), true)
check("age 0 right after", F.LastSearchAge(), 0)
ok, why = lfg.click(F.Search, { categoryID = 2, activityIDs = {} })
check("pending refused", ok, false)
check("pending reason", why, "pending")
M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
check("results end the search", F.IsSearching(), false)
M.state.time = 5000.5
ok, why = lfg.click(F.Search, { categoryID = 2, activityIDs = {} })
check("throttled refused", ok, false)
check("throttled reason", why, "throttled")
check("age counts up", F.LastSearchAge(), 0.5)
M.state.time = 5003
ok = lfg.click(F.Search, { categoryID = 114, activityIDs = {}, languages = {} })
check("after the interval", ok, true)
check("empty activity list searches the whole category", lfg.searches[2][7], nil)
check("empty language set builds no filter", lfg.searches[2][4], nil)
M.Fire("LFG_LIST_SEARCH_FAILED", "throttled")
M.state.time = 5010
ok = lfg.click(F.Search, { categoryID = 2, activityIDs = { 4 }, languages = { deDE = true, enUS = true } })
check("language search accepted", ok, true)
check("language filter is a table of bools", lfg.searches[3][4].deDE, true)
check("language filter keeps every locale", lfg.searches[3][4].enUS, true)
M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
M.state.time = 5020
ok = F.Search({ categoryID = 2, activityIDs = { 4 } })
check("a search without a click does nothing in the client", #lfg.searches, 3)
check("... and is recorded as blocked", lfg.blocked[#lfg.blocked], "Search")
M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
M.state.time = 5100
ok = lfg.click(F.Search, { categoryID = 2, activityIDs = { 4 } })
M.state.time = 5101
ok, why = lfg.click(F.Search, { categoryID = 2, activityIDs = { 4 } })
check("pending", why, "pending")
M.state.time = 5120
ok = lfg.click(F.Search, { categoryID = 2, activityIDs = { 4 } })
check("a search the client swallowed does not block forever", ok, true)
M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")

-- results
lfg.reset()
res(11); res(12, { numMembers = 1 }); lfg.results[13] = nil
local got = F.Results()
check("two results", #got, 2)
local r = got[1]
check("id", r.id, 11)
check("activities", r.activityIDs[1], 4)
check("leader", r.leaderName, "Lead11")
check("comment", r.comment, "tank pls")
check("members count", r.numMembers, 2)
check("age", r.age, 30)
check("friends = char + bnet", r.friends, 3)
check("guild", r.guild, 3)
check("delisted", r.isDelisted, false)
check("voice", r.voiceMode, 0)
check("new player friendly", r.newPlayerFriendly, true)
check("two members", #r.members, 2)
check("member name", r.members[1].name, "Lead11")
check("member level", r.members[2].level, 58)
check("member class", r.members[1].classFile, "WARRIOR")
check("member role", r.members[1].role, "TANK")
check("member wanted roles", r.members[2].lfgRoles.dps, true)
check("member area", r.members[2].area, "Orgrimmar")
check("member leader", r.members[1].isLeader, true)
check("counts", r.counts.TANK, 1)
check("counts remaining", r.counts.DAMAGER_REMAINING, 2)
check("members follow numMembers", #got[2].members, 1)
lfg.members[12] = { lfg.members[12][1] }
check("Result(id)", F.Result(12).members[1].name, "Lead12")
check("Result(gone)", F.Result(99), nil)
lfg.results[14] = { searchResultID = 14 }
check("sparse result survives", F.Result(14).leaderName, nil)
check("sparse result has a friends number", F.Result(14).friends, 0)
lfg.results[14] = nil

-- secret mode
lfg.secret = true
local sr = F.Result(11)
check("secret mode still gives a table", sr ~= nil, true)
check("secret leader becomes nil", sr.leaderName, nil)
check("secret comment becomes nil", sr.comment, nil)
check("secret age becomes nil", sr.age, nil)
check("secret friends nil", sr.friends, nil)
check("secret members: none can be listed", #sr.members, 0)
check("secret counts nil", sr.counts.TANK, nil)
check("secret mode, whole list", #F.Results(), 2)
check("no secret leaks into the data", M.FindSecretKey(F.Results()), nil)
check("no secret value anywhere", (function()
    local function walk(t) for _, v in pairs(t) do if M.IsSecret(v) or (type(v) == "table" and walk(v)) then return true end end end
    return walk(F.Results()) or false
end)(), false)
lfg.secret = false
-- events
local seen = {}
for _, e in ipairs({ "RESULTS", "RESULT_UPDATED", "FAILED", "ACTIVE_ENTRY", "AVAILABILITY", "EXPIRED" }) do
    F.On(e, function(...) seen[#seen + 1] = { e, ... } end)
end
F.On("RESULTS", function() seen[#seen + 1] = { "second" } end)
M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
check("RESULTS", seen[1][1], "RESULTS")
check("every listener hears it", seen[2][1], "second")
M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", 11)
check("RESULT_UPDATED id", seen[3][2], 11)
M.Fire("LFG_LIST_SEARCH_FAILED", "boom")
check("FAILED reason", seen[4][2], "boom")
M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE", true)
check("ACTIVE_ENTRY", seen[5][1], "ACTIVE_ENTRY")
M.Fire("LFG_LIST_AVAILABILITY_UPDATE")
check("AVAILABILITY", seen[6][1], "AVAILABILITY")
M.Fire("LFG_LIST_ENTRY_EXPIRED_TIMEOUT")
check("EXPIRED (timeout)", seen[7][1], "EXPIRED")
M.Fire("LFG_LIST_ENTRY_EXPIRED_TOO_MANY_PLAYERS")
check("EXPIRED (too many)", seen[8][1], "EXPIRED")
check("a throwing listener does not stop the others", (function()
    F.On("RESULTS", function() error("bad listener") end)
    local n = #seen
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    return #seen - n
end)(), 2)

-- listing
lfg.reset()
check("no active entry", F.ActiveEntry(), nil)
local entry = { activityIDs = { 4, 5 }, newPlayerFriendly = true, generalPlaystyle = 0, voiceMode = 1,
    roles = { tank = false, healer = true, dps = false } }
check("create outside a click fails", F.CreateOrUpdate(entry), false)
check("create blocked is recorded", lfg.blocked[#lfg.blocked], "CreateListing")
check("roles not saved when it failed", lfg.roles, nil)
check("create in a click", lfg.click(F.CreateOrUpdate, entry), true)
check("create called", #lfg.creates, 1)
check("create activities", lfg.creates[1].activityIDs[2], 5)
check("create flags", lfg.creates[1].newPlayerFriendly, true)
check("create playstyle", lfg.creates[1].generalPlaystyle, 0)
check("create voice", lfg.creates[1].voiceMode, 1)
check("roles saved", lfg.roles.healer, true)
local a = F.ActiveEntry()
check("active entry activities", a.activityIDs[1], 4)
check("active entry duration", a.duration, 3600)
check("active entry comment", a.comment, "")
check("active entry flag", a.newPlayerFriendly, true)
check("second call updates", lfg.click(F.CreateOrUpdate, { activityIDs = { 4 }, newPlayerFriendly = false }), true)
check("no second create", #lfg.creates, 1)
check("update called", #lfg.updates, 1)
check("update keeps the playstyle key (UpdateListing takes the create data; it would default to None)", lfg.updates[1].generalPlaystyle, 0)
check("roles untouched without entry.roles", lfg.roles.healer, true)
lfg.secret = true
local sa = F.ActiveEntry()
check("secret active entry: activities (never secret)", sa.activityIDs[1], 4)
check("secret active entry: duration nil", sa.duration, nil)
check("secret active entry: no secret inside", M.IsSecret(sa.comment), false)
lfg.secret = false
F.Remove()
check("remove", lfg.removed, 1)
check("entry gone", F.ActiveEntry(), nil)
lfg.createOK = false
check("a refused create reports false", lfg.click(F.CreateOrUpdate, entry), false)
lfg.createOK = true

-- misc
check("invite", (function() F.Invite("Bob-Realm"); return M.invited[#M.invited] end)(), "Bob-Realm")
F.Whisper("Bob", "hi there")
check("whisper with text", M.tells[#M.tells].text, "hi there")
check("whisper name", M.tells[#M.tells].name, "Bob")
F.Whisper("Ann")
check("whisper without text", M.tells[#M.tells].name .. ":" .. tostring(M.tells[#M.tells].text), "Ann:nil")
check("CanUse", select(1, F.CanUse()), true)
lfg.canUse, lfg.failure = false, "Too low"
local cu, cr = F.CanUse()
check("CanUse false", cu, false)
check("CanUse reason", cr, "Too low")
lfg.canUse = true
check("CanComment false", F.CanComment(2), false)
lfg.authenticated[2] = true
check("CanComment true", F.CanComment(2), true)
local saved = C_LFGList.IsPlayerAuthenticatedForLFG
C_LFGList.IsPlayerAuthenticatedForLFG = nil
check("CanComment guarded when the API is missing", F.CanComment(2), false)
C_LFGList.IsPlayerAuthenticatedForLFG = saved
lfg.reset()

section("Activities")
lfg.reset()
local A = ns.Activities
check("Activities exists", A ~= nil, true)
lfg.cats = { 120, 118, 2, 114 }
lfg.catNames = { [2] = "Dungeons (API)", [114] = "", [118] = "Battlegrounds", [120] = "Custom" }
local cats = A.Categories()
local ids = {}
for _, c in ipairs(cats) do ids[#ids + 1] = c.id end
check("category order, only available", table.concat(ids, ","), "2,114,118,120")
check("category name from the API", cats[1].name, "Dungeons (API)")
check("empty API name falls back to the locale", cats[2].name, ns.L.CATEGORY_114)
lfg.cats = { 116 }
check("missing category info falls back", A.Categories()[1].name, ns.L.CATEGORY_116)
lfg.cats = {}
check("no categories", #A.Categories(), 0)
check("every locale names the five categories", (function()
    for _, s in pairs(ns.Locales) do
        for _, id in ipairs({ 2, 114, 116, 118, 120 }) do if not s["CATEGORY_" .. id] then return id end end
    end
    return true
end)(), true)
check("Finder.Categories", (function() lfg.cats = { 2, 114 }; return #F.Categories() end)(), 2)
check("Finder.CategoryInfo unknown", F.CategoryInfo(5), nil)
lfg.catNames[2] = "D"
check("Finder.CategoryInfo name", F.CategoryInfo(2).name, "D")

local function act(id, g, full, short, lo, hi, max)
    lfg.activities[id] = { categoryID = 2, groupFinderActivityGroupID = g, fullName = full, shortName = short,
        minLevelSuggestion = lo, maxLevelSuggestion = hi, maxNumPlayers = max }
end
lfg.groups = { [10] = { name = "Classic", order = 1 } }
act(1, 10, "Ragefire Chasm", "RFC", 13, 18, 5)
act(2, 10, "Deadmines", "", 17, 24, 5)
act(3, 10, "Stratholme", "Strat", 58, 0, 5)
act(4, 10, "Anyone Welcome", "Any", 0, 0, 5)
act(5, 10, "Blackfathom Deeps", "BFD", 20, 30, 5)
act(6, 10, "Wailing Caverns", "WC", 17, 24, 5)
check("Finder.ActivityInfo", F.ActivityInfo(1).fullName, "Ragefire Chasm")
check("Finder.ActivityInfo unknown", F.ActivityInfo(99), nil)
check("Finder.Activities", #F.Activities(2), 6)
check("Finder.Activities other category", #F.Activities(114), 0)
check("Finder.ActivityGroupName", F.ActivityGroupName(10), "Classic")
lfg.secret = true
check("Finder.ActivityInfo hides secrets", F.ActivityInfo(1).fullName, nil)
lfg.secret = false

local info = A.Info(1)
check("info name", info.name, "Ragefire Chasm")
check("info short", info.shortName, "RFC")
check("info levels", info.minLevel .. "-" .. info.maxLevel, "13-18")
check("info players", info.maxPlayers, 5)
check("info group", info.groupName, "Classic")
check("empty short name falls back to the name", A.Info(2).shortName, "Deadmines")
check("name", A.Name(1), "Ragefire Chasm")
check("unknown activity", A.Info(99), nil)
check("unknown name", A.Name(99), nil)

-- fit at the boundaries
local rfc = A.Info(1)
check("fit below min", A.Fit(rfc, 12), "HIGH")
check("fit at min", A.Fit(rfc, 13), "FITS")
check("fit at max", A.Fit(rfc, 18), "FITS")
check("fit above max", A.Fit(rfc, 19), "LOW")
check("open-ended max", A.Fit(A.Info(3), 70), "FITS")
check("open-ended range", A.Fit(A.Info(4), 1), "FITS")

local function listIDs(opts)
    local out = {}
    for _, a in ipairs(A.List(2, opts)) do out[#out + 1] = a.id end
    return table.concat(out, ",")
end
lfg.level = 20
check("fit in the list", A.List(2)[1].fit, "FITS")
-- level 20: FITS = 2,4,5,6 (4: minLevel 0); RFC LOW; Strat HIGH
check("sorted FITS first, then minLevel, then name", listIDs(), "4,2,6,5,1,3")
check("list entry fields", (function()
    local e = A.List(2, { text = "bfd" })[1]
    return e.name .. "|" .. e.shortName .. "|" .. e.minLevel .. "|" .. e.maxLevel .. "|" .. e.maxPlayers .. "|" .. e.groupName .. "|" .. e.fit
end)(), "Blackfathom Deeps|BFD|20|30|5|Classic|FITS")
check("switch on keeps only FITS", listIDs({ levelRangeOnly = true }), "4,2,6,5")
check("switch off keeps all", listIDs({ levelRangeOnly = false }), "4,2,6,5,1,3")
check("LOW and HIGH are classified", (function()
    local f = {}
    for _, a in ipairs(A.List(2)) do f[a.id] = a.fit end
    return f[1] .. f[3]
end)(), "LOWHIGH")
check("text matches the name, any case", listIDs({ text = "DEAD" }), "2")
check("text matches the short name", listIDs({ text = "strat" }), "3")
check("text with the switch", listIDs({ text = "strat", levelRangeOnly = true }), "")
check("text is plain, not a pattern", listIDs({ text = "." }), "")
check("empty text matches all", listIDs({ text = "" }), "4,2,6,5,1,3")
lfg.level = 70
check("level 70", listIDs({ levelRangeOnly = true }), "4,3")

-- cache refresh
check("unknown before it exists", A.Info(7), nil)
act(7, 10, "New Place", "NP", 1, 0, 5)
check("a miss is cached until a refresh", A.Info(7), nil)
M.Fire("LFG_LIST_AVAILABILITY_UPDATE")
check("availability refreshes the cache", A.Info(7).name, "New Place")
lfg.activities[7].fullName = "Renamed"
check("cache holds", A.Name(7), "New Place")
M.Fire("PLAYER_LEVEL_UP")
check("level up refreshes the cache", A.Name(7), "Renamed")

section("Abbreviations")
do
local A = ns.Abbrev
local function ab(name, mapID, short) return A.For({ name = name, mapID = mapID, shortName = short or name }) end
-- (1) by the instance's mapID, whatever the language
check("map: RFC", ab("Sima de Fuego", 389), "RFC")
check("map: Deadmines", ab("Les Mortemines", 36), "DM")
check("map: SFK", ab("Burg Schattenfang", 33), "SFK")
check("map: Stocks", ab("The Stockade", 34), "Stocks")
check("map: Gnomer", ab("Gnomeregan", 90), "Gnomer")
check("map: SM Graveyard", ab("Scarlet Monastery - Graveyard", 189), "SM GY")
check("map: SM Library", ab("Scarlet Monastery - Library", 189), "SM Lib")
check("map: SM Armory", ab("Scarlet Monastery - Armory", 189), "SM Arm")
check("map: SM Cathedral", ab("Scarlet Monastery - Cathedral", 189), "SM Cath")
check("map: LBRS", ab("Lower Blackrock Spire", 229), "LBRS")
check("map: UBRS", ab("Upper Blackrock Spire", 229), "UBRS")
check("map: DM East", ab("Dire Maul - East", 429), "DME")
check("map: DM West", ab("Dire Maul - West", 429), "DMW")
check("map: DM North", ab("Dire Maul - North", 429), "DMN")
check("map: Strat Live", ab("Stratholme - Live", 329), "Strat Live")
check("map: Strat UD", ab("Stratholme - Undead", 329), "Strat UD")
check("map: Strat without a wing", ab("Stratholme", 329), "Strat")
check("map: Scholo", ab("Scholomance", 289), "Scholo")
for mapID, want in pairs({ [409] = "MC", [249] = "Ony", [469] = "BWL", [309] = "ZG", [509] = "AQ20", [531] = "AQ40",
    [533] = "Naxx", [43] = "WC", [48] = "BFD", [47] = "RFK", [129] = "RFD", [70] = "Ulda", [209] = "ZF",
    [349] = "Mara", [109] = "ST", [230] = "BRD" }) do
    check("map " .. mapID, ab("x", mapID), want)
end
-- (2) by the English name (no or unknown mapID), case-insensitive
check("name: Wailing Caverns", ab("Wailing Caverns", nil, "Wailing Caverns"), "WC")
check("name: case-insensitive", ab("THE DEADMINES"), "DM")
check("name: unknown mapID falls back", ab("Molten Core", 99999), "MC")
check("name: SM wing", ab("Scarlet Monastery: Library"), "SM Lib")
check("name: Dire Maul wing", ab("Dire Maul North"), "DMN")
for name, want in pairs({ ["Ruins of Lordaeron"] = "RoL", ["Hall of Thanes"] = "HoT", ["Excavation Site"] = "Excav",
    ["City of Dalaran"] = "Dala", ["The Drowned City"] = "Drowned", ["Krol'dok Stronghold"] = "Krol'dok",
    ["Alcaz Island Prison"] = "Alcaz", ["Blackmaw Hold"] = "Blackmaw", ["Shaper's Terrace"] = "Shaper's" }) do
    check("Forever: " .. name, ab(name), want)
end
-- (3) the client's short name when short, else initials
check("short name used", ab("Some Long Zone Quests", nil, "SLZQ"), "SLZQ")
check("long short name: initials", ab("Hall of Something Else", nil, "Hall of Something Else"), "HSE")
check("initials skip of / the", A.Initials("The Hall of Kings"), "HK")
check("a short full name stays", ab("Duskwood"), "Duskwood")
check("nil info", A.For(nil), nil)
-- The setting.
lfg.activities[22] = lfg.activities[22] or { categoryID = 2, fullName = "The Deadmines", shortName = "DM", minLevelSuggestion = 18, maxLevelSuggestion = 23, maxNumPlayers = 5 }
check("chip text abbreviated by default", A.Chip(22), "DM")
Settings.Set("abbreviate", false)
check("setting off: full name", A.Chip(22), "The Deadmines")
Settings.Set("abbreviate", nil)
check("unknown activity", A.Chip(987654), "Unknown activity")
end

section("Memory")
local Mem = ns.Memory
check("Memory exists", Mem ~= nil, true)
local clock = 1000000
Mem.now = function() return clock end
check("key", Mem.Key({ leaderName = "Anna", activityIDs = { 5, 2, 9 } }), "Anna|2,5,9")
check("key without leader", Mem.Key({ activityIDs = { 1 } }), nil)
check("key without activities", Mem.Key({ leaderName = "Anna" }), "Anna|")
check("key does not reorder the input", (function()
    local r = { leaderName = "B", activityIDs = { 3, 1 } }
    Mem.Key(r)
    return r.activityIDs[1]
end)(), 3)
check("nil key is never seen", Mem.IsSeen(nil), false)
Mem.MarkSeen("Anna|2")
check("seen", Mem.IsSeen("Anna|2"), true)
check("not seen", Mem.IsSeen("Bob|2"), false)
Mem.MarkSeen(nil)
Mem.Hide("Bob|3")
check("hidden", Mem.IsHidden("Bob|3"), true)
check("hidden is not seen", Mem.IsSeen("Bob|3"), false)
clock = clock + 29 * 60
check("seen holds before the limit", Mem.IsSeen("Anna|2"), true)
check("hidden holds before the limit", Mem.IsHidden("Bob|3"), true)
clock = clock + 2 * 60
check("seen expires", Mem.IsSeen("Anna|2"), false)
check("hidden expires", Mem.IsHidden("Bob|3"), false)
check("expired entries are pruned", next(ns.AccountDB().memory.seen), nil)
Settings.Set("memoryMinutes", 60)
Mem.MarkSeen("C|1")
clock = clock + 45 * 60
check("limit follows the setting", Mem.IsSeen("C|1"), true)
Settings.Set("memoryMinutes", nil)
check("shorter setting expires it", Mem.IsSeen("C|1"), false)
Mem.Ignore("Zed")
Mem.Ignore("Abe")
check("ignored", Mem.IsIgnored("Zed"), true)
check("not ignored", Mem.IsIgnored("Y"), false)
check("ignore of nil", Mem.IsIgnored(nil), false)
clock = clock + 1000 * 3600
check("ignore is permanent", Mem.IsIgnored("Zed"), true)
check("ignore list sorted", table.concat(Mem.IgnoreList(), ","), "Abe,Zed")
Mem.Unignore("Zed")
check("unignored", Mem.IsIgnored("Zed"), false)
check("stored account wide", ns.AccountDB().memory.ignore.Abe, true)
check("export carries no memory", ns.Share.Export():find("memory", 1, true), nil)
check("import leaves memory alone", (function()
    ns.Share.Import(ns.Share.Export())
    return Mem.IsIgnored("Abe")
end)(), true)
check("decoded profile drops memory", ns.Share.Decode("FGF1:ts6:memoryt}}").memory, nil)
Mem.Unignore("Abe")
do
    local m = ns.AccountDB().memory
    m.seen = {}; m.hidden = {}
    Mem.MarkSeen("Old|1"); Mem.Hide("Old|2")
    clock = clock + 31 * 60
    Mem.MarkSeen("New|1")
    check("marking prunes expired seen", m.seen["Old|1"], nil)
    check("marking prunes expired hidden", m.hidden["Old|2"], nil)
    check("marking keeps the new entry", m.seen["New|1"] ~= nil, true)
    m.seen["Old|3"] = clock - 3600; m.hidden["Old|4"] = clock - 3600
    M.Fire("PLAYER_LOGIN")
    check("login prunes seen", m.seen["Old|3"], nil)
    check("login prunes hidden", m.hidden["Old|4"], nil)
    check("login keeps fresh entries", m.seen["New|1"] ~= nil, true)
    clock = clock - 3600
    check("future timestamp is expired (seen)", Mem.IsSeen("New|1"), false)
    m.hidden["Fut|1"] = clock + 600
    Mem.Prune()
    check("future timestamp is pruned", m.hidden["Fut|1"], nil)
end

do
    local db = ns.AccountDB()
    local profile = { classIconSize = 15, themeSets = { old = { classIconSize = 15 }, custom = { classIconSize = 20 } } }
    db.profiles.IconTest = profile
    db.playerIconUpgraded = nil
    M.Fire("PLAYER_LOGIN")
    check("upgrade explicit old class icon default", profile.classIconSize, nil)
    check("upgrade theme snapshot", profile.themeSets.old.classIconSize, nil)
    check("keep custom icon size", profile.themeSets.custom.classIconSize, 20)
    profile.classIconSize = 15
    M.Fire("PLAYER_LOGIN")
    check("keep 15 px chosen after upgrade", profile.classIconSize, 15)
    db.profiles.IconTest = nil
end

do
    local fresh, layout = ns.freshInstall, ns.DB().layout
    ns.freshInstall = false
    for _, choice in ipairs({ "DETAILS", "SIDEBAR", "FIELDBOOK" }) do
        ns.DB().layout = choice
        M.Fire("PLAYER_LOGIN")
        check("login preserves chosen layout " .. choice, ns.Layouts.Current(), choice)
    end
    ns.freshInstall, ns.DB().layout = fresh, layout
end

section("Results")
local R = ns.Results
check("Results exists", R ~= nil, true)
local function member(name, role) return { name = name, level = 60, classFile = "MAGE", role = role, area = "Elwynn", isLeader = true,
    lfgRoles = { tank = role == "TANK", healer = role == "HEALER", dps = role == "DAMAGER" } } end
local function group(id, leader, acts, o)
    o = o or {}
    local g = { id = id, activityIDs = acts, leaderName = leader, comment = o.comment, numMembers = o.n or 3, age = o.age or 10,
        friends = o.friends or 0, guild = o.guild or 0, isDelisted = o.delisted, members = { member(leader or "x", "TANK"), member("m2", "DAMAGER"), member("m3", "DAMAGER") },
        counts = { TANK = 1, HEALER = 0, DAMAGER = 2, TANK_REMAINING = o.tankFree or 0, HEALER_REMAINING = o.healFree or 1, DAMAGER_REMAINING = o.dpsFree or 0 } }
    return g
end
local function solo(id, name, acts, o)
    o = o or {}
    return { id = id, activityIDs = acts, leaderName = name, comment = o.comment, numMembers = 1, age = o.age or 5,
        friends = o.friends or 0, guild = o.guild or 0, members = { member(name, "HEALER") }, counts = {} }
end
local fits = { [1] = "FITS", [2] = "HIGH", [3] = "LOW" }
local ctx = function(c)
    c = c or {}
    return { myRoles = c.myRoles or { "HEALER" }, myLevel = 60, filters = c.filters or {}, activityFit = function(id) return fits[id] end }
end
local ids = function(rows) local t = {} for _, r in ipairs(rows) do t[#t + 1] = r.id end return table.concat(t, ",") end

local out = R.Build({ group(1, "A", { 1 }), solo(2, "B", { 1 }), group(3, "C", { 1 }) }, ctx())
check("split groups", ids(out.groups), "1,3")
check("split players", ids(out.players), "2")
check("row kind group", out.groups[1].kind, "GROUP")
check("row kind player", out.players[1].kind, "PLAYER")
check("row leader", out.groups[1].leader, "A")
check("row freeForMe", out.groups[1].freeForMe, true)
check("player area", out.players[1].area, "Elwynn")
check("player roles", out.players[1].roles.healer, true)
check("row delisted flag", R.Build({ group(1, "A", { 1 }, { delisted = true }) }, ctx()).groups[1].delisted, true)
check("one-member result with other members is a group", ids(R.Build({ { id = 9, activityIDs = { 1 }, leaderName = "Q", numMembers = 1,
    members = { member("Q", "TANK"), member("W", "TANK") }, counts = {} } }, ctx()).groups), "9")

-- filters
local mixed = { group(1, "A", { 1 }, { healFree = 0, dpsFree = 1 }), group(2, "B", { 1 }), solo(3, "S", { 1 }) }
check("no role filter keeps all", ids(R.Build(mixed, ctx()).groups), "2,1")
local byRole = R.Build(mixed, ctx({ filters = { myRole = true } }))
check("role filter drops full-for-me groups", ids(byRole.groups), "2")
check("role filter never touches players", ids(byRole.players), "3")
check("role filter follows the role", ids(R.Build(mixed, ctx({ myRoles = { "DAMAGER" }, filters = { myRole = true } })).groups), "1")
local lv = { group(1, "A", { 1 }), group(2, "B", { 2 }), group(3, "C", { 3 }), group(4, "D", { 2, 1 }), solo(5, "E", { 3 }) }
local lvl = R.Build(lv, ctx({ filters = { levelFits = true } }))
check("level filter groups", ids(lvl.groups), "1,4")
check("level filter players", ids(lvl.players), "")
check("best fit of several activities", R.Build(lv, ctx()).groups[1].fit, "FITS")
check("fit of a mismatch", (function() for _, r in ipairs(R.Build(lv, ctx()).groups) do if r.id == 2 then return r.fit end end end)(), "HIGH")
Mem.MarkSeen("A|1")
local seen = R.Build({ group(1, "A", { 1 }), group(2, "B", { 1 }) }, ctx({ filters = { hideSeen = true } }))
check("hide seen", ids(seen.groups), "2")
-- class filter: group members and the player row's class against the set
do
    local warriorGroup = group(10, "W", { 1 })
    warriorGroup.members[2].classFile = "WARRIOR"
    local warriorSolo = solo(11, "Z", { 1 })
    warriorSolo.members[1].classFile = "WARRIOR"
    local noClass = solo(12, "N", { 1 })
    noClass.members[1].classFile = nil
    local rows = { warriorGroup, group(13, "P", { 1 }), warriorSolo, solo(14, "Q", { 1 }), noClass }
    local cls = R.Build(rows, ctx({ filters = { classes = { WARRIOR = true } } }))
    check("class filter: group with my class dropped", ids(cls.groups), "13")
    check("class filter: player of a taken class dropped, unknown class kept", ids(cls.players), "12,14")
    check("no class filter keeps all", #R.Build(rows, ctx()).groups + #R.Build(rows, ctx()).players, 5)
end
check("seen flag without the filter", R.Build({ group(1, "A", { 1 }) }, ctx()).groups[1].seen, true)
local txt = { group(1, "Alice", { 1 }, { comment = "Need healer for RFC" }), group(2, "Bob", { 2 }), group(3, "Carl", { 3 }) }
check("text in comment", ids(R.Build(txt, ctx({ filters = { text = "healer" } })).groups), "1")
check("text in leader", ids(R.Build(txt, ctx({ filters = { text = "BOB" } })).groups), "2")
Mem.Hide("Bob|2")
check("hidden key dropped", ids(R.Build(txt, ctx()).groups), "1,3")
Mem.Ignore("Carl")
check("ignored leader dropped", ids(R.Build(txt, ctx()).groups), "1")
check("ignored player dropped", ids(R.Build({ solo(1, "Carl", { 1 }) }, ctx()).players), "")
Mem.Unignore("Carl")
clock = clock + 100 * 3600
check("text in activity name", ids(R.Build({ group(1, "A", { 1 }), group(2, "B", { 2 }) },
    { myRoles = { "HEALER" }, myLevel = 60, filters = { text = "deadm" }, activityFit = function() return "FITS" end }).groups), "2")

-- sort
local sorted = R.Build({
    group(1, "A", { 1 }, { healFree = 0, age = 5 }),
    group(2, "B", { 2 }, { age = 5 }),
    group(3, "C", { 1 }, { age = 9 }),
    group(4, "D", { 1 }, { age = 2 }),
    group(5, "E", { 1 }, { age = 5, friends = 1 }),
    group(6, "F", { 3 }, { age = 1 }),
    group(7, "G", { 1 }, { age = 5, guild = 2, healFree = 0 }),
    group(8, "H", { 1 }, { age = 5 }),
}, ctx())
check("sort order", ids(sorted.groups), "5,7,4,8,3,2,6,1")
local noFriends = R.Build({ group(1, "A", { 1 }, { age = 3 }), group(2, "B", { 1 }, { age = 1, friends = 1 }) }, ctx())
check("friends first by default", ids(noFriends.groups), "2,1")
Settings.Set("sortFriendsFirst", false)
check("friends first can be off (order differs)", ids(R.Build({ group(1, "A", { 1 }, { age = 1 }), group(2, "B", { 1 }, { age = 3, friends = 1 }) }, ctx()).groups), "1,2")
check("friends off sorts by age", ids(R.Build({ group(1, "A", { 1 }, { age = 1 }), group(2, "B", { 1 }, { age = 3, friends = 1 }) }, ctx()).groups), "1,2")
Settings.Set("sortFriendsFirst", nil)
check("friends first back on", ids(R.Build({ group(1, "A", { 1 }, { age = 1 }), group(2, "B", { 1 }, { age = 3, friends = 1 }) }, ctx()).groups), "2,1")
check("ties by id", ids(R.Build({ group(8, "A", { 1 }), group(3, "B", { 1 }), group(5, "C", { 1 }) }, ctx()).groups), "3,5,8")

-- secret-nil fields
local holes = { id = 1, members = {}, counts = {} }
local ok, res = pcall(R.Build, { holes, { id = 2, numMembers = 3 }, { id = 3, activityIDs = {}, members = { { } }, numMembers = 1 } }, ctx({ filters = { text = "x", levelFits = true, myRole = true, hideSeen = true } }))
check("nil fields do not break filters", ok, true)
ok, res = pcall(R.Build, { holes, { id = 2 }, { id = 3, leaderName = "Z", members = { {} }, numMembers = 1 }, { id = 4, age = 3 } }, ctx())
check("nil fields do not break sort and rows", ok, true)
check("rows with holes are kept", #res.groups + #res.players, 4)
check("nil input", pcall(R.Build, nil, ctx()), true)

-- nil fit and default role
local unknown = R.Build({ group(1, "A", { 99 }, { age = 1 }), group(2, "B", { 3 }, { age = 9 }), group(3, "C", { 1 }, { age = 5 }) }, ctx())
check("unknown fit sorts last", ids(unknown.groups), "3,2,1")
check("unknown fit has no fit", unknown.groups[3].fit, nil)
check("levelFits keeps unknown activities", ids(R.Build({ group(1, "A", { 99 }), group(2, "B", { 3 }) }, ctx({ filters = { levelFits = true } })).groups), "1")
check("room for any of my roles", ids(R.Build({ group(1, "A", { 1 }, { healFree = 1, dpsFree = 0 }), group(2, "B", { 1 }, { healFree = 0, dpsFree = 1 }),
    group(3, "C", { 1 }, { healFree = 0, dpsFree = 0 }) }, ctx({ myRoles = { "HEALER", "DAMAGER" }, filters = { myRole = true } })).groups), "1,2")

-- My roles: only what the class can play, the selection per character.
local Ro = ns.Roles
local function roleSet(t) return (t.tank and "T" or "-") .. (t.healer and "H" or "-") .. (t.dps and "D" or "-") end
ForeverGroupFinderChar.roles = nil
UnitClass = function() return "Krieger", "WARRIOR" end
check("warrior: tank and dps", roleSet(Ro.Allowed()), "T-D")
UnitGroupRolesAssigned = nil
check("warrior default: first allowed (tank)", roleSet(Ro.Selected()), "T--")
check("text for tank", Ro.Text(), "Tank")
check("Results uses my roles", ids(R.Build({ group(1, "A", { 1 }, { tankFree = 1, healFree = 0, dpsFree = 0 }), group(2, "B", { 1 }, { healFree = 1, dpsFree = 0 }) },
    { myLevel = 60, filters = { myRole = true }, activityFit = function() return "FITS" end }).groups), "1")
UnitGroupRolesAssigned = function() return "DAMAGER" end
check("default from the assigned group role", roleSet(Ro.Selected()), "--D")
M.lfg.savedRoles = { tank = true, healer = true, dps = false }
check("default from Blizzard's saved roles, healer dropped", roleSet(Ro.Selected()), "T--")
M.lfg.savedRoles = nil
UnitGroupRolesAssigned = nil
check("healer is not allowed for a warrior", Ro.Toggle("healer"), false)
check("toggle dps on", Ro.Toggle("dps"), true)
check("tank and dps", roleSet(Ro.Selected()), "T-D")
check("stored per character", roleSet(ForeverGroupFinderChar.roles), "T-D")
check("text for two roles", Ro.Text(), "Tank/DPS")
check("toggle tank off", Ro.Toggle("tank"), true)
check("the last role stays", Ro.Toggle("dps"), false)
check("dps only", roleSet(Ro.Selected()), "--D")
UnitClass = function() return "Priester", "PRIEST" end
check("a stored role the class cannot play falls back", roleSet(Ro.Selected()), "--D")
check("priest: heal and dps", roleSet(Ro.Allowed()), "-HD")
UnitGetAvailableRoles = function() return true, false, false end
check("the client's answer wins", roleSet(Ro.Allowed()), "T--")
UnitGetAvailableRoles = function() return false, false, false end
check("an empty answer falls back to the class", roleSet(Ro.Allowed()), "-HD")
UnitGetAvailableRoles = nil
UnitClass = nil
check("unknown class: all roles", roleSet(Ro.Allowed()), "THD")
ForeverGroupFinderChar.roles = nil

-- Player sorting: role then level, level, newest.
do
local R = ns.Results
local function p(id, roles, level, age, friend)
    return { id = id, kind = "PLAYER", roles = roles, members = { { level = level } }, age = age, friend = friend }
end
local function order(list, mode, friendsFirst)
    local copy = {}
    for i, v in ipairs(list) do copy[i] = v end
    table.sort(copy, R.PlayerSorter(mode, friendsFirst))
    local ids = {}
    for _, v in ipairs(copy) do ids[#ids + 1] = v.id end
    return table.concat(ids, ",")
end
local T, H, D = { tank = true }, { healer = true }, { dps = true }
local list = {
    p(1, D, 30, 10), p(2, H, 20, 5), p(3, { tank = true, dps = true }, 18, 50), p(4, T, 25, 60),
    p(5, D, 30, 2), p(6, {}, 40, 1), p(7, H, 20, 5), p(8, { healer = true, dps = true }, 22, 70),
}
check("ROLE: tank, healer, dps, none; level high first; then age, id", order(list, "ROLE"), "4,3,8,2,7,5,1,6")
check("ROLE: tank+dps counts as tank", order({ p(1, T, 10, 1), p(2, { tank = true, dps = true }, 12, 1) }, "ROLE"), "2,1")
check("LEVEL: level high first, then age, then id", order(list, "LEVEL"), "6,5,1,4,8,2,7,3")
check("NEWEST: age, then id", order(list, "NEWEST"), "6,5,2,7,1,3,4,8")
check("friends stay first", order({ p(1, T, 60, 1), p(2, D, 10, 9, 1) }, "ROLE", true), "2,1")
check("without friends first: role", order({ p(1, T, 60, 1), p(2, D, 10, 9, 1) }, "ROLE", false), "1,2")
check("missing level sorts last in LEVEL", order({ { id = 1, members = {} }, p(2, D, 10, 1) }, "LEVEL"), "2,1")
check("import: known player sort kept", ns.Share.Import("FGF1:ts10:playerSorts5:LEVEL}") and S("playerSort"), "LEVEL")
Settings.Set("playerSort", nil)
check("import: unknown player sort dropped", ns.Share.Import("FGF1:ts10:playerSorts4:NAME}") and ns.DB().playerSort, nil)
end

section("Listing")
local Li = ns.Listing
local lfg = M.lfg
check("Listing exists", Li ~= nil, true)
lfg.reset()
lfg.cats = { 2 }
lfg.activities = {
    [11] = { categoryID = 2, fullName = "Ragefire Chasm", shortName = "RFC", minLevelSuggestion = 13, maxLevelSuggestion = 18, maxNumPlayers = 5 },
    [12] = { categoryID = 2, fullName = "Molten Core", shortName = "MC", minLevelSuggestion = 60, maxLevelSuggestion = 60, maxNumPlayers = 40 },
    [13] = { categoryID = 2, fullName = "Zul'Gurub", shortName = "ZG", minLevelSuggestion = 60, maxLevelSuggestion = 60, maxNumPlayers = 20 },
    [14] = { categoryID = 2, fullName = "Ruins", shortName = "AQ20", minLevelSuggestion = 60, maxLevelSuggestion = 60, maxNumPlayers = 10 },
    [15] = { categoryID = 2, fullName = "Odd", shortName = "Odd", minLevelSuggestion = 1, maxLevelSuggestion = 60, maxNumPlayers = 15 },
}
check("state without a listing", Li.State().active, false)
check("no remaining without a listing", Li.State().remaining, nil)
check("post without activities does nothing", Li.Post({}, nil), false)
check("post blocked without a click", Li.Post({ 11 }, { tank = true }), false)
check("blocked post recorded", lfg.blocked[1], "CreateListing")
lfg.blocked = {}
check("post creates", M.lfg.click(Li.Post, { 11 }, { tank = true, healer = false, dps = false }), true)
check("create call", lfg.creates[1].activityIDs[1], 11)
check("roles set after the listing", lfg.roles ~= nil and lfg.roles.tank, true)
check("state active", Li.State().active, true)
check("state roles", Li.State().roles.tank, true)
lfg.active.comment = "LF tank"
check("existing comment read", Li.Comment(), "LF tank")
M.lfg.click(Li.Post, { 11, 14 }, nil)
check("second post updates", #lfg.updates, 1)
check("update keeps creates at one", #lfg.creates, 1)
check("update carries no comment", lfg.updates[1].comment, nil)
lfg.secret = true
check("secret comment reads as empty", Li.Comment(), "")
lfg.secret = false

-- countdown and the single warning
local warnings = 0
Li.OnExpiryWarning(function() warnings = warnings + 1 end)
lfg.active.duration = 600
M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
check("remaining from duration", Li.State().remaining, 600)
M.state.time = M.state.time + 100
check("remaining counts down locally", Li.State().remaining, 500)
check("no warning above the limit", warnings, 0)
M.state.time = M.state.time + 201
Li.Tick()
check("warns below expiryWarnMinutes", warnings, 1)
Li.Tick(); Li.State()
check("warns only once", warnings, 1)
M.state.time = M.state.time + 10000
check("remaining never negative", Li.State().remaining, 0)
lfg.active.duration = 3600
M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
M.state.time = M.state.time + 3400
Li.Tick()
check("extended listing warns again", warnings, 2)
Settings.Set("expiryWarnMinutes", 1)
lfg.active.duration = 3600
M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
M.state.time = M.state.time + 3400
Li.Tick()
check("warn limit follows the setting", warnings, 2)
Settings.Set("expiryWarnMinutes", 5)

-- the ticker warns with the window closed, never searches, and stops with the listing
do
    lfg.active = nil
    M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
    check("no ticker without an entry", Li.Ticking(), false)
    local before = #M.tickers
    lfg.active = { duration = 3600, activityIDs = { 1 } }
    Settings.Set("expiryWarnMinutes", 5)
    M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
    check("ticker starts with an active entry", #M.tickers, before + 1)
    local t = M.tickers[#M.tickers]
    check("ticker interval", t.interval, 5)
    M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
    check("one ticker for repeated updates", #M.tickers, before + 1)
    local w, searches = warnings, #lfg.searches
    M.state.time = M.state.time + 3400
    t.fn()
    check("ticker fires the warning once", warnings, w + 1)
    t.fn()
    check("ticker warns only once", warnings, w + 1)
    check("ticker never searches", #lfg.searches, searches)
    lfg.active = nil
    M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
    check("ticker stops without an entry", t.cancelled, true)
    check("Ticking false", Li.Ticking(), false)
    lfg.active = { duration = 600, activityIDs = { 1 } }
end

Li.Remove()
check("remove calls Finder", lfg.removed, 1)
check("state inactive after remove", Li.State().active, false)


-- missing roles
UnitIsGroupLeader = function() return false end
check("not leading: no missing", Li.Missing(11), nil)
UnitIsGroupLeader = function() return true end
local assigned, members, raid = {}, 1, false
GetNumGroupMembers = function() return members end
IsInRaid = function() return raid end
UnitGroupRolesAssigned = function(u) return assigned[u] or "NONE" end
local function missing(id) local m = Li.Missing(id); return m.TANK .. "/" .. m.HEALER .. "/" .. m.DAMAGER end
check("5-man, only me", missing(11), "1/1/3")
check("unassigned player occupies a seat", Li.Missing(11).open, 4)
check("one role unknown", Li.Missing(11).unknown, 1)
members, assigned = 3, { player = "TANK", party1 = "HEALER", party2 = "DAMAGER" }
check("5-man with tank, healer, dps", missing(11), "0/0/2")
members, assigned = 1, {}
check("10-man empty roles", missing(14), "2/3/5")
check("20-man", missing(13), "2/5/13")
check("40-man", missing(12), "4/10/26")
raid, members = true, 4
assigned = { raid1 = "TANK", raid2 = "TANK", raid3 = "HEALER", raid4 = "DAMAGER" }
check("raid counts assigned roles", missing(12), "2/9/25")
assigned = { raid1 = "TANK", raid2 = "TANK", raid3 = "TANK", raid4 = "TANK" }
check("surplus never negative", missing(14), "0/3/5")
raid, members = false, 2
assigned = {}
check("other size: dps is max minus members", missing(15), "0/0/13")
check("unknown activity", Li.Missing(999), nil)
UnitIsGroupLeader, GetNumGroupMembers, IsInRaid, UnitGroupRolesAssigned = nil, nil, nil, nil

-- whisper expansion
lfg.level = 42
UnitClass = function() return "Priester", "PRIEST" end
ns.Roles.Set({ healer = true })
check("expansion", Li.Expand("Hi! {role}, {level} {class} for {activity}", 11), "Hi! Healer, 42 Priester for Ragefire Chasm")
check("expansion twice", Li.Expand("{level}{level}", 11), "4242")
check("unknown placeholder kept", Li.Expand("{foo} {role}", 11), "{foo} Healer")
lfg.active = { activityIDs = { 12 } }
check("activity from my listing", Li.Expand("{activity}"), "Molten Core")
lfg.active = nil
check("no activity expands empty", Li.Expand("[{activity}]"), "[]")
check("default whisper template expands", Li.Expand(Settings.Get("whisperTemplates")[1], 11),
    "Hi! Still looking for Healer? I'm a level 42 Priester.")
ns.Roles.Set({ healer = true, dps = true })
check("{role} is my selected roles", Li.Expand("{role}", 11), "Healer/DPS")
ForeverGroupFinderChar.roles = nil
UnitClass = nil

-- comment editor: only opens Blizzard's listing tab, never writes into it
local shown, loaded = 0, {}
LFGVanilla_ShowFrame = function(tab) shown = shown + 1; loaded.tab = tab end
C_AddOns = { LoadAddOn = function(name) loaded.name = name; return true end }
lfg.authenticated = {}
check("CanComment false without authenticator", Li.CanComment(2), false)
check("editor unavailable without authenticator", Li.OpenCommentEditor(2), "UNAVAILABLE")
check("Blizzard finder not opened without authenticator", shown, 0)
lfg.authenticated[2] = true
check("CanComment true", Li.CanComment(2), true)
check("CanComment defaults to the category setting", Li.CanComment(), true)
check("editor opens the tab", Li.OpenCommentEditor(2), "OPENED")
check("addon loaded", loaded.name, "Blizzard_GroupFinder_VanillaStyle")
check("finder shown on tab 1", loaded.tab, 1)
LFGVanilla_ShowFrame = nil
check("no Blizzard finder", Li.OpenCommentEditor(2), "UNAVAILABLE")
LFGVanilla_ShowFrame, C_AddOns = nil, nil
lfg.reset()

section("Window")
-- Posting always needs a playstyle; the window tests post with one chosen.
ForeverGroupFinderChar.playstyle = 2
Settings.Set("layout", "SIDEBAR")   -- the tests below were written for the sidebar layout
local W, Side, LP, Memory = ns.Window, ns.Side, ns.ListingPanel, ns.Memory
lfg.reset()
lfg.level = 20
lfg.cats = { 2, 114 }
lfg.catNames = { [2] = "Dungeons", [114] = "Raids" }
lfg.activities = {
    [21] = { categoryID = 2, fullName = "Ragefire Chasm", shortName = "RFC", minLevelSuggestion = 13, maxLevelSuggestion = 18, maxNumPlayers = 5 },
    [22] = { categoryID = 2, fullName = "The Deadmines", shortName = "DM", minLevelSuggestion = 18, maxLevelSuggestion = 23, maxNumPlayers = 5 },
    [23] = { categoryID = 2, fullName = "Shadowfang Keep", shortName = "SFK", minLevelSuggestion = 22, maxLevelSuggestion = 30, maxNumPlayers = 5 },
    [24] = { categoryID = 2, fullName = "Wailing Caverns", shortName = "WC", minLevelSuggestion = 17, maxLevelSuggestion = 24, maxNumPlayers = 5 },
    [31] = { categoryID = 114, fullName = "Molten Core", shortName = "MC", minLevelSuggestion = 60, maxLevelSuggestion = 60, maxNumPlayers = 40 },
}
M.Fire("LFG_LIST_AVAILABILITY_UPDATE")   -- Activities forgets what it cached
M.state.time = M.state.time + 100
local function click(frame, button) return lfg.click(frame:GetScript("OnClick"), frame, button or "LeftButton") end
local function searches() return #lfg.searches end
-- A menu entry is clicked like a button: with a hardware event.
local function menuClick(item) return lfg.click(M.MenuClick, item) end

-- Opening by click searches once.
lfg.click(W.Toggle)
local f = W.Frame()
check("window frame built", f ~= nil and f:GetName(), "ForeverGroupFinderWindow")
check("window shown", W.IsShown(), true)
check("ESC closes it", (function()
    for _, n in ipairs(UISpecialFrames) do if n == "ForeverGroupFinderWindow" then return true end end
    return false
end)(), true)
check("title", f.header.title:GetText(), "Group Finder")
check("opening searches", searches(), 1)
check("search in the category", lfg.searches[1][1], 2)
check("no search blocked", #lfg.blocked, 0)
check("window size from the settings", f:GetWidth() .. "x" .. f:GetHeight(), "720x460")
check("nothing secure", (function()
    for _, fr in ipairs(M.frames) do if fr._secure then return false end end
    return true
end)(), true)

-- The activity list follows the level switch.
local function visible()
    local out = {}
    for _, item in ipairs(Side.Items()) do
        if item:IsShown() and item.activity then out[#out + 1] = item.activity.id end
    end
    return table.concat(out, ",")
end
check("switch on: fitting only", visible(), "24,22")
check("switch box checked", Side.Panel().levelBox:GetChecked(), true)
check("switch label", Side.Panel().levelText:GetText(), "Only in my level range")
M.state.time = M.state.time + 5
M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
click(Side.Panel().level)
check("switch off: everything", visible(), "24,22,21,23")
check("switch setting", S("levelRangeOnly"), false)
check("the switch searched", searches(), 2)
local rfc
for _, item in ipairs(Side.Items()) do if item.activity and item.activity.id == 21 then rfc = item end end
check("too low is grey", rfc and rfc.name._textColor[1], ns.Controls.GREY[1])
check("range shown", rfc and rfc.range:GetText(), "13-18")
click(Side.Panel().level)
check("switch on again", visible(), "24,22")

-- Ticking searches once; the throttle drops a second tick.
M.state.time = M.state.time + 5
M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
local before = searches()
click(Side.Items()[2])
check("ticking searches", searches(), before + 1)
check("ticked activity searched", lfg.searches[#lfg.searches][7] and lfg.searches[#lfg.searches][7][1], 22)
check("ticked", W.Checked()[22], true)
M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
click(Side.Items()[1])
check("second tick inside the interval: no search", searches(), before + 1)
check("still ticked", W.Checked()[24], true)
check("my listing shows both", LP.Frame().chips[1]:IsShown() and LP.Frame().chips[2]:IsShown(), true)
check("listing chips are tags, not buttons", LP.Frame().chips[1]:GetObjectType() ~= "Button"
    and LP.Frame().chips[1]:GetScript("OnClick") == nil and LP.Frame().chips[1].edges == nil, true)
check("tag: faint fill, normal text", LP.Frame().chips[1].bg._texColor[4] < 0.2
    and LP.Frame().chips[1].label._textColor[1] == ns.Controls.TEXT[1], true)
check("listing chip tooltip points to the activity list", (function()
    LP.Frame().chips[1]:GetScript("OnEnter")(LP.Frame().chips[1])
    local t = GameTooltip._text
    LP.Frame().chips[1]:GetScript("OnLeave")(LP.Frame().chips[1])
    return t
end)(), "The Deadmines\nChange the activities in the activity list.")
check("refresh shows the age", f.refresh.label:GetText(), "Refresh|cff8c8a80 · 0 s|r")
M.state.time = M.state.time + 4
click(Side.Items()[1])
check("after the interval it searches again", searches(), before + 2)
check("unticked", W.Checked()[24], nil)
M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")

-- The clock never searches.
local n = searches()
M.state.time = M.state.time + 30
f:GetScript("OnUpdate")(f, 5)
check("ticker: no search", searches(), n)
check("ticker: nothing blocked", #lfg.blocked, 0)
check("ticker updates the age", f.refresh.label:GetText(), "Refresh|cff8c8a80 · 30 s|r")

-- Keyed searches outside a click are blocked by the client: the window
-- calls Search only from clicks (opening, ticking, chips, refresh).
check("refresh button searches", (function()
    M.state.time = M.state.time + 5
    local k = searches()
    click(f.refresh)
    return searches() - k
end)(), 1)
M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")

-- Activities with the switch on: my active listing's stay.
lfg.active = { activityIDs = { 23 }, comment = "", duration = 1800 }
M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
check("listing activity out of range stays visible", visible():find("23", 1, true) ~= nil, true)
lfg.active = nil
M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
check("gone again without the listing", visible():find("23", 1, true), nil)

-- Category switch through the radio buttons.
local cats = Side.Panel().cats
local function catTexts()
    local t = {}
    for _, r in ipairs(cats) do if r:IsShown() then t[#t + 1] = r.label:GetText() end end
    return table.concat(t, ",")
end
check("radios for the available categories", catTexts(), "Dungeons,Raids")
check("current category ticked", cats[1].box:GetChecked() and not cats[2].box:GetChecked(), true)
check("radios side by side", cats[2]._points.TOPLEFT[3] > cats[1]._points.TOPLEFT[3]
    and cats[2]._points.TOPLEFT[4] == cats[1]._points.TOPLEFT[4], true)
check("no category dropdown any more", Side.Panel().category, nil)
M.state.time = M.state.time + 5
local k = searches()
click(cats[2])
check("radio click searches", searches(), k + 1)
check("radio searched the new category", lfg.searches[#lfg.searches][1], 114)
check("new category ticked", cats[2].box:GetChecked() and not cats[1].box:GetChecked(), true)
check("category stored", S("category"), 114)
check("category switch clears ticks", next(W.Checked()), nil)
check("raids: MC out of range hidden", visible(), "")
check("same radio again: no search", (function()
    M.state.time = M.state.time + 5
    local n = searches()
    click(cats[2])
    return searches() - n
end)(), 0)
-- Many categories wrap to a second line; the search box moves down.
lfg.cats = { 2, 114, 116, 118, 120 }
lfg.catNames = { [2] = "Dungeons", [114] = "Raids", [116] = "Quests & Zones", [118] = "Battlegrounds", [120] = "Custom" }
M.Fire("LFG_LIST_AVAILABILITY_UPDATE")
Side.Refresh()
check("five radios", catTexts(), "Dungeons,Raids,Quests & Zones,Battlegrounds,Custom")
check("wrapped to more lines", cats[5]._points.TOPLEFT[4] < cats[1]._points.TOPLEFT[4], true)
check("all inside the panel", (function()
    for _, r in ipairs(cats) do
        if r._points.TOPLEFT[3] + r:GetWidth() > S("sideWidth") - 6 + 1 then return false end
    end
    return true
end)(), true)
check("search box below the radios", Side.Panel().search._points.TOPLEFT[4] < cats[5]._points.TOPLEFT[4], true)
lfg.cats = { 2, 114 }
lfg.catNames = { [2] = "Dungeons", [114] = "Raids" }
M.Fire("LFG_LIST_AVAILABILITY_UPDATE")
Settings.Set("category", nil)
W.SetChecked(22, true)
Side.Refresh()
M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")

-- Rows from results.
local function result(id, leader, members, extra)
    local r = { searchResultID = id, activityIDs = { 22 }, leaderName = leader, comment = "c" .. id, numMembers = #members,
        partyGUID = "Party-" .. id, hasSelf = false,
        age = 60, numCharFriends = 0, numBNetFriends = 0, numGuildMates = 0, isDelisted = false }
    for key, v in pairs(extra or {}) do r[key] = v end
    lfg.results[id] = r
    lfg.members[id] = members
    lfg.counts[id] = { TANK = 0, HEALER = 0, DAMAGER = #members, TANK_REMAINING = 1, HEALER_REMAINING = 1, DAMAGER_REMAINING = 0 }
end
local function member(name, class, level, area, roles)
    return { name = name, level = level or 20, classFilename = class, assignedRole = "DAMAGER", areaName = area,
        lfgRoles = roles or { tank = false, healer = false, dps = true }, isLeader = true }
end
result(1, "Grimnar", { member("Grimnar", "WARRIOR"), member("Ilvea", "MAGE") }, { numGuildMates = 1 })
result(2, "Thal", { member("Thal", "PRIEST"), member("Ra", "ROGUE"), member("Ho", "HUNTER") }, { age = 10 })
result(3, "Solo", { member("Solo", "MAGE", 21, "Stormwind City", { tank = true, healer = false, dps = true }) },
    { activityIDs = { 22, 24, 23 }, comment = "tank lf" })
ForeverGroupFinderChar.roles = nil   -- my roles: the first allowed (tank)
M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
local built = W.Built()
check("groups built", #built.groups, 2)
check("players built", #built.players, 1)
local used = f.pool.used
check("rows: divider, 2 groups, divider, 1 player", #used, 5)
check("one activity ticked: one section", used[1].text:GetText(), "The Deadmines – 2 groups")
check("players divider", used[4].text:GetText(), "Players (1)")
check("gap above the players divider", (select(5, used[3]:GetPoint())) - (select(5, used[4]:GetPoint()))
    > used[3]:GetHeight() + ns.Window.SECTION_GAP - 1, true)
check("players divider: sort button", used[4].sort:IsShown() and used[4].sort.label:GetText(), "Sort: Role, then level")
check("groups divider: no sort button", used[1].sort:IsShown(), false)
click(used[4].sort)
check("sort menu includes zone and rating", M.MenuTexts(M.LastMenu()), "Sort players," .. ns.L.SORT_ZONE .. "," .. ns.L.SORT_RATING .. ",-,Role, then level,Level,Newest first")
do
local k0 = searches()
menuClick(M.MenuFind(M.LastMenu(), "Level"))
check("sort menu sets the order", S("playerSort"), "LEVEL")
check("changing the order does not search", searches(), k0)
used = f.pool.used
check("divider shows the order", used[4].sort.label:GetText(), "Sort: Level")
Settings.Set("playerSort", nil)
used = f.pool.used
built = W.Built()
end
check("group row kind", used[2].kind, "GROUP")
check("one activity ticked: no activity in the rows", used[2].activity:IsShown(), false)
do
local g = used[2].entry.id == 1 and used[2] or used[3]
check("group row: leader name", g.leaderName:GetText(), "Grimnar")
check("group row: leader in class colour", g.leaderName._textColor[1], RAID_CLASS_COLORS.WARRIOR.r)
check("group row: members' levels", g.levels:GetText(), "20")
check("group row: how full", g.count:GetText(), "2/5")
check("group slots 24 px by default", g.squares[1]:GetWidth(), 24)
check("free slot: role icon at half alpha", (function()
    for _, sq in ipairs(g.squares) do if sq:IsShown() and sq.free then return sq.role:GetAlpha() end end
end)(), 0.5)
check("free slot: light outline and a faint fill", (function()
    for _, sq in ipairs(g.squares) do
        if sq:IsShown() and sq.free then return sq.edges[1]._texColor[1] > 0.7 and sq.fill:IsShown() end
    end
end)(), true)
check("slots never taller than the row", (function()
    Settings.Set("rowHeight", 18)
    local w
    for _, row in ipairs(f.pool.used) do if row.kind == "GROUP" then w = row.squares[1]:GetWidth() end end
    Settings.Set("rowHeight", nil)
    return w
end)(), 16)
built = W.Built()
check("group row: title no larger than a name", g.activity._font[2], S("nameSize"))
check("GroupFacts: level range", (function()
    local fct = ns.Rows.GroupFacts({ leader = "A", activityIDs = { 22 }, members = {
        { name = "A", level = 17, classFile = "MAGE", isLeader = true }, { name = "B", level = 20 } } })
    return fct.classFile .. " " .. fct.minLevel .. "-" .. fct.maxLevel .. " " .. fct.count .. "/" .. fct.max
end)(), "MAGE 17-20 2/5")
W.SetChecked(24, true)
W.RenderList()
check("two activities ticked, both groups in Deadmines: one section", f.pool.used[1].text:GetText(), "The Deadmines – 2 groups")
check("rows do not repeat the activity", f.pool.used[2].activity:IsShown(), false)
W.SetChecked(24, false)
W.RenderList()
used = f.pool.used
end
check("guild tag", used[2].entry.id == 1 and used[2].tag:GetText() or used[3].tag:GetText(), "Guild")
local g1 = used[2]
check("free slots from the counts (tank, healer)", (function()
    local free = {}
    for _, sq in ipairs(g1.squares) do if sq:IsShown() and sq.free then free[#free + 1] = sq.role._texture end end
    return table.concat(free, ",")
end)(), "Interface\\AddOns\\ForeverGroupFinder\\Media\\IconRoleTank.tga,Interface\\AddOns\\ForeverGroupFinder\\Media\\IconRoleHealer.tga")
check("free tank and healer first (slots by role)", g1.squares[1].free and g1.squares[2].free and not g1.squares[3].free, true)
check("member slot shows the role on the class colour", g1.squares[3].role._texture == "Interface\\AddOns\\ForeverGroupFinder\\Media\\IconRoleDamage.tga"
    and g1.squares[3].fill:IsShown(), true)
check("room filter on: no green edge (every row has room)", g1.edge:IsShown(), false)
Settings.Set("filterMyRole", false)   -- the edge tells rows apart only with the filter off
used = f.pool.used
built = W.Built()
g1 = used[2]
check("filter off: green edge when there is room for my role", g1.edge:IsShown(), true)
local p1 = used[5]
check("player row kind", p1.kind, "PLAYER")
check("player name", p1.name:GetText(), "Solo")
check("player name in class colour", p1.name._textColor[1], RAID_CLASS_COLORS.MAGE.r)
check("player level", p1.level:GetText(), "21")
check("player location", p1.area:GetText(), "Stormwind City")
check("player chips for the activities that fit", (function()
    local t = {}
    for i = 1, 3 do t[#t + 1] = p1.chips[i] and p1.chips[i]:IsShown() and p1.chips[i].text:GetText() or "-" end
    return table.concat(t, ",")
end)(), "DM,WC,SFK")
check("abbreviated: all fit, nothing counted", p1.more:GetText(), "")
check("row chips are tags: faint fill, no gold edge", p1.chips[1].bg._texColor[4] < 0.2
    and p1.chips[1].edges[1]._texColor[1] < 0.3, true)
p1.chips[1]:GetScript("OnEnter")(p1.chips[1])
check("chip tooltip: full name", GameTooltip._lines and GameTooltip._lines[1] and GameTooltip._lines[1][1], "The Deadmines")
check("chip tooltip: levels", GameTooltip._lines[2] and GameTooltip._lines[2][1], "Levels 18 to 23")
p1.chips[1]:GetScript("OnLeave")(p1.chips[1])
check("row tooltip keeps full names", (function()
    for _, line in ipairs(ns.Rows.TooltipLines(p1.entry, 0)) do
        if (line.text or ""):find("The Deadmines", 1, true) then return true end
    end
    return false
end)(), true)
check("player role column: tank and damage, large", p1.roles[1]:IsShown() and p1.roles[3]:IsShown()
    and not p1.roles[2]:IsShown() and p1.roles[1]._texture, "Interface\\AddOns\\ForeverGroupFinder\\Media\\IconRoleTank.tga")
check("role icons side by side, the same size", p1.roles[1]._w == p1.roles[3]._w and p1.roles[1]._w >= 18, true)
check("one role fills the row height", (ns.Rows.RoleColumn(34, 1)), 28)
check("level beside the roles, larger", p1.level._font[2] > S("nameSize"), true)
check("player roles: tank shown", p1.roles[1]:IsShown(), true)
check("player roles: healer hidden", p1.roles[2]:IsShown(), false)
check("player comment", p1.comment:GetText(), "tank lf")
check("player age", p1.age:GetText(), "1 min")
check("both contacts are visible without hover", p1.invite:IsShown() and p1.whisper:IsShown(), true)
check("rating directly accessible", p1.score:IsShown() and not p1.score.off, true)
check("the age stays visible", p1.age:IsShown(), true)
p1._mouseOver = true
p1:GetScript("OnEnter")(p1)
check("player invite on hover", p1.invite:IsShown(), true)
p1._mouseOver = false
p1:GetScript("OnLeave")(p1)
check("contacts stay visible after hover", p1.invite:IsShown() and p1.whisper:IsShown(), true)
p1:GetScript("OnEnter")(p1)
check("player menu still offers Invite", (function()
    ns.Menu.OpenRowMenu(p1, p1.entry)
    return M.MenuFind(M.LastMenu(), "Invite") ~= nil
end)(), true)
click(p1.invite)
check("invite from the player row", M.invited[#M.invited], "Solo")

-- In place: an update changes the row, not the order.
local firstID = used[2].entry.id
local firstRow = built.groups[1]
lfg.results[firstID].comment = "now full"
lfg.results[firstID].age = 9999
M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", firstID)
check("same row table", W.Built().groups[1], firstRow)
check("row updated in place", firstRow.comment, "now full")
check("widget shows the new comment", used[2].comment:GetText(), "now full")
check("order kept", used[2].entry.id, firstID)
lfg.results[firstID] = nil
M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", firstID)
check("vanished result: delisted", firstRow.delisted, true)
check("delisted is struck through", used[2].strike:IsShown(), true)
check("delisted is dimmed", used[2].activity:GetAlpha() < 1, true)
check("unknown id ignored", pcall(M.Fire, "LFG_LIST_SEARCH_RESULT_UPDATED", 999), true)
result(firstID, firstID == 1 and "Grimnar" or "Thal", firstID == 1 and { member("Grimnar", "WARRIOR"), member("Ilvea", "MAGE") }
    or { member("Thal", "PRIEST"), member("Ra", "ROGUE"), member("Ho", "HUNTER") })
M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
used = f.pool.used

-- Tooltip.
local groupRow
for _, row in ipairs(used) do if row.entry and row.entry.id == 1 then groupRow = row end end
groupRow:GetScript("OnEnter")(groupRow)
local tipText = {}
for _, line in ipairs(GameTooltip._lines or {}) do tipText[#tipText + 1] = table.concat(line, "|") end
tipText = table.concat(tipText, "\n")
check("tooltip: activity", tipText:find("The Deadmines", 1, true) ~= nil, true)
check("tooltip: every member", tipText:find("Grimnar (20)", 1, true) ~= nil and tipText:find("Ilvea (20)", 1, true) ~= nil, true)
check("tooltip: class and role", tipText:find("WARRIOR - DPS", 1, true) ~= nil, true)
check("tooltip: comment", tipText:find("c1", 1, true) ~= nil, true)
check("tooltip: age", tipText:find("Listed 1 min ago", 1, true) ~= nil, true)
check("row tooltip anchored right of the cursor", GameTooltip._anchor, "ANCHOR_CURSOR_RIGHT")
-- Slot tooltips.
local memberSq, freeSq
for _, sq in ipairs(groupRow.squares) do
    if sq:IsShown() and sq.free and not freeSq then freeSq = sq end
    if sq:IsShown() and not sq.free and not memberSq then memberSq = sq end
end
local function tipOf() local t = {} for _, l in ipairs(GameTooltip._lines or {}) do t[#t + 1] = l[1] end return table.concat(t, "|") end
local strip = groupRow.strip
local pitch = memberSq:GetWidth() + 2
check("strip covers the slots", strip:GetWidth() >= 2 * memberSq:GetWidth(), true)
check("slots themselves take no mouse", memberSq._motion, nil)
check("strip: hover only, clicks pass", strip._motion == true and strip._click == false, true)
strip._rect = { 100, 0, strip:GetWidth(), 24 }
local function cursorAt(rel) M.state.cursorX = 100 + rel end
local function slotIndex(sq) for i, q in ipairs(groupRow.squares) do if q == sq then return i end end end
groupRow._mouseOver = true
cursorAt(pitch * 2 + 1)   -- over the third slot (a member)
strip:GetScript("OnEnter")(strip)
check("strip: tooltip of the slot under the cursor", GameTooltip._owner, groupRow.squares[3])
check("strip: slot tooltip anchored right of the cursor", GameTooltip._anchor, "ANCHOR_CURSOR_RIGHT")
check("strip: not the row tooltip", tipOf():find("The Deadmines", 1, true), nil)
check("strip keeps the row hover", groupRow.hover:IsShown(), true)
check("strip follows the cursor via OnUpdate", strip:GetScript("OnUpdate") ~= nil, true)
GameTooltip._lines = {}
strip:GetScript("OnUpdate")(strip, 0.1)
check("same slot: no re-show", #GameTooltip._lines, 0)
cursorAt(pitch * 2 - 1)   -- in the gap before slot 3 -> nearest is slot 3
strip:GetScript("OnUpdate")(strip, 0.1)
check("gap: still the nearest slot, no fallback to the group tooltip", #GameTooltip._lines == 0 and GameTooltip._owner == groupRow.squares[3], true)
cursorAt(pitch + memberSq:GetWidth() + 0.4)   -- gap after slot 2, nearer to slot 2
strip:GetScript("OnUpdate")(strip, 0.1)
check("gap: nearest slot wins", slotIndex(GameTooltip._owner), 2)
check("free slot tooltip", tipOf(), "Free: Healer")
cursorAt(2)
strip:GetScript("OnUpdate")(strip, 0.1)
check("first slot: free tank", tipOf(), "Free: Tank")
cursorAt(-5)   -- just left of the strip but still entered: clamps
strip:GetScript("OnUpdate")(strip, 0.1)
check("clamped to the first slot", slotIndex(GameTooltip._owner), 1)
check("index maths", ns.Rows.SlotIndexAt(1000, 4, 24, 2), 4)
check("no slots", ns.Rows.SlotIndexAt(5, 0, 24, 2), nil)
strip:GetScript("OnLeave")(strip)
check("leaving the strip: row tooltip again", tipOf():find("The Deadmines", 1, true) ~= nil and GameTooltip._anchor == "ANCHOR_CURSOR_RIGHT", true)
check("OnUpdate off outside the strip", strip:GetScript("OnUpdate"), nil)
groupRow._mouseOver = false
strip:GetScript("OnEnter")(strip)
strip:GetScript("OnLeave")(strip)
check("leaving the row from the strip hides the tooltip", tipOf(), "")
groupRow._mouseOver = true
W.Frame():Hide()
strip:GetScript("OnLeave")(strip)
check("window closed under the cursor: no row tooltip again", tipOf(), "")
W.Frame():Show()
groupRow._mouseOver = false
check("slot tooltip: member data", (function()
    local lines = ns.Rows.SlotTooltipLines({ member = { name = "Zed", level = 31, classFile = "MAGE", area = "Ironforge" }, role = "DAMAGER" })
    local t = {}
    for _, l in ipairs(lines) do t[#t + 1] = l.text end
    return table.concat(t, "|")
end)(), "Zed|Level 31|MAGE|DPS|Ironforge")
check("slot tooltip: garbage member survives", #ns.Rows.SlotTooltipLines({ member = { name = {}, level = "x" }, role = {} }), 1)
groupRow:GetScript("OnLeave")(groupRow)
local tl = ns.Rows.TooltipLines(W.Built().players[1], 0)
check("player tooltip: area", (function()
    for _, line in ipairs(tl) do if (line.right or ""):find("Stormwind City", 1, true) then return true end end
    return false
end)(), true)
check("player tooltip: wanted roles", (function()
    for _, line in ipairs(tl) do if line.text == "Roles: Tank, DPS" then return true end end
    return false
end)(), true)
-- Blizzard reports a player alone as DAMAGER, whatever they signed up as:
-- that is no role of theirs, so the member line leaves it out.
check("player tooltip: no group role for a player alone", (function()
    for _, line in ipairs(tl) do if (line.right or ""):find("Stormwind City", 1, true) then return line.right:find("DPS", 1, true) == nil end end
    return false
end)(), true)

-- Left click on a group opens the detail panel (no whisper).
local D = ns.Detail
local tells = #M.tells
click(groupRow)
check("group left click does not whisper", #M.tells, tells)
check("detail panel open", D.IsShown(), true)
check("detail shows this group", D.OpenID(), 1)
check("opening details does not mark seen", Memory.IsSeen(groupRow.entry.key), false)
check("not dimmed by opening", groupRow.activity:GetAlpha(), 1)
check("green edge stays with the panel open", groupRow.edge:IsShown(), true)
for i, e in ipairs(D.ButtonExtents()) do
    check("detail button " .. i .. " inside the panel", e.left >= 0 and e.right <= e.width, true)
    check("detail button " .. i .. " label fits", D.Frame().buttons[i].label._w <= D.Frame().buttons[i]:GetWidth(), true)
end
check("five detail buttons (no invite for a group)", #D.ButtonExtents(), 5)
check("no invite button on the details", D.Frame().invite, nil)
check("row 1: whisper, template", D.Frame().whisper._points.TOPLEFT[4] == D.Frame().template._points.TOPLEFT[4]
    and D.Frame().whisper._points.TOPLEFT[4] > D.Frame().seen._points.TOPLEFT[4], true)
check("row 2: seen, hide, ignore", D.Frame().seen._points.TOPLEFT[4] == D.Frame().ignore._points.TOPLEFT[4], true)
do
local pd0 = D.Frame()
local bodyBottom = pd0.bodyTop + pd0.body:GetHeight()
check("buttons right under the content", -pd0.whisper._points.TOPLEFT[4], bodyBottom + 4)
check("a short group leaves no gap above the buttons", pd0.body:GetHeight(), pd0.body.contentHeight)
check("single activity: no 'Activities' heading", (function()
    for _, line in ipairs(D.Lines(D.Row(), 0)) do if line.kind == "heading" and line.text == "Activities" then return false end end
    return true
end)(), true)
check("two activities keep the heading", (function()
    for _, line in ipairs(D.Lines({ activityIDs = { 22, 24 }, members = {} }, 0)) do
        if line.kind == "heading" and line.text == "Activities" then return true end
    end
    return false
end)(), true)
check("long content scrolls, buttons at the foot", (function()
    local saved = pd0.hostHeight
    D.Layout(150)
    D.Refresh()
    local inside = -pd0.whisper._points.TOPLEFT[4] + 2 * 22 + 4 + 8 <= 150 + 1
        and pd0.body:GetHeight() < pd0.body.contentHeight
    D.Layout(saved)
    D.Refresh()
    return inside
end)(), true)
end
check("row 1 buttons share the width", D.Frame().whisper:GetWidth() > D.Frame().seen:GetWidth(), true)
check("docked right with room", D.Frame().side, "RIGHT")
f._rect = { 1500, 300, 720, 460 }
D.Dock()
check("docked left without room on the right", D.Frame().side, "LEFT")
f._rect = nil
D.Dock()
check("detail docked to the window", D.Frame()._points.TOPLEFT[1], f)
check("detail title", D.Frame().header.title:GetText(), "The Deadmines")
check("selected row outlined", groupRow.selected[1]:IsShown(), true)
check("detail ESC-closable", (function()
    for _, n in ipairs(UISpecialFrames) do if n == "ForeverGroupFinderDetail" then return true end end
    return false
end)(), true)
local function detailTexts()
    local t = {}
    for _, line in ipairs(D.Lines(D.Row(), 0)) do
        if line.kind == "member" then t[#t + 1] = "M:" .. line.member.name .. ":" .. tostring(line.role)
        elseif line.kind == "free" then t[#t + 1] = "F:" .. tostring(line.role)
        else t[#t + 1] = line.text end
    end
    return table.concat(t, "|")
end
check("detail lines", detailTexts(), "Level 18-23|Leader: Grimnar|Listed 1 min ago|Comment|c1"
    .. "|Members (2)|Click a name to rate|F:TANK|F:HEALER|M:Grimnar:DAMAGER|M:Ilvea:DAMAGER")
check("single activity: the name only in the title", D.Frame().header.title:GetText() == "The Deadmines"
    and not detailTexts():find("The Deadmines", 1, true), true)
check("several activities: title first +n, body lists all", (function()
    local row = { activityIDs = { 22, 24 }, members = {}, leader = "X" }
    local t = {}
    for _, line in ipairs(D.Lines(row, 0)) do t[#t + 1] = line.text end
    return ns.Rows.ActivityText(row.activityIDs) .. " / " .. table.concat(t, "|", 1, 3)
end)(), "The Deadmines, +1 / Activities|The Deadmines (18-23)|Wailing Caverns (17-24)")
check("member lines rendered", D.Frame().members[3]:IsShown() and D.Frame().members[3].name:GetText(), "Grimnar")
check("free line rendered first (tank before DPS)", D.Frame().members[1].name:GetText(), "Free: Tank")
check("free line not cut to a recycled name width", D.Frame().members[1].name:GetWidth() > 110, true)
local pd = D.Frame()
click(pd.whisper)
check("detail whispers the leader", M.tells[#M.tells].name, "Grimnar")
check("whispering does not mark seen", Memory.IsSeen(groupRow.entry.key), false)
click(pd.seen)
check("the Seen button marks seen", Memory.IsSeen(groupRow.entry.key), true)
check("seen row dimmed", groupRow.activity:GetAlpha(), 0.45)
check("seen row keeps its frame at full alpha", groupRow:GetAlpha(), 1)
check("seen row keeps the green edge", groupRow.edge:IsShown() and groupRow.edge:GetAlpha(), 1)
click(pd.template)
check("detail template menu", M.LastMenu().items[1] and M.LastMenu().items[1].text ~= nil, true)
-- live update and delisting
lfg.results[1].comment = "need tank now"
M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", 1)
check("detail updates live", detailTexts():find("need tank now", 1, true) ~= nil, true)
local saved1, savedM1 = lfg.results[1], lfg.members[1]
lfg.results[1] = nil
M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", 1)
check("detail shows delisted", detailTexts():sub(1, 16), "No longer listed")
lfg.results[1], lfg.members[1] = saved1, savedM1
lfg.results[1].comment = "c1"
M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
check("new result set: same group, fresh row", D.OpenID() == 1 and D.Row().delisted, false)
used = f.pool.used
for _, row in ipairs(used) do if row.entry and row.entry.id == 1 then groupRow = row end end
local otherRow
for _, row in ipairs(used) do if row.entry and row.entry.id == 2 then otherRow = row end end
click(otherRow)
check("another group switches the panel", D.OpenID(), 2)
click(otherRow)
check("the same row again closes it", D.IsShown(), false)
click(groupRow)
click(pd.header.close)
check("X closes it", D.IsShown(), false)
click(groupRow)
W.Hide()
check("closing the window closes it", D.IsShown(), false)
lfg.click(W.Toggle)
M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
used = f.pool.used
for _, row in ipairs(used) do if row.entry and row.entry.id == 1 then groupRow = row end end
local playerRow
for _, row in ipairs(used) do if row.kind == "PLAYER" then playerRow = row end end
tells = #M.tells
click(playerRow)
check("player left click still whispers", M.tells[#M.tells].name == "Solo" and #M.tells, tells + 1)
check("player left click does not mark seen", Memory.IsSeen(playerRow.entry.key), false)
check("player click opens no panel", D.IsShown(), false)
-- Slots: Tank, Healer, Damage, unknown; free places in the same order.
local function slotText(entry)
    local t = {}
    for _, sl in ipairs(ns.Rows.Slots(entry)) do
        t[#t + 1] = (sl.free and "free:" or (sl.member.name .. ":")) .. tostring(sl.role)
    end
    return table.concat(t, ",")
end
check("slots ordered by role", slotText({ activityIDs = { 22 }, members = {
    { name = "D", role = "DAMAGER" }, { name = "X" }, { name = "H", role = "HEALER" }, { name = "T", role = "TANK" } },
    counts = { TANK_REMAINING = 0, HEALER_REMAINING = 0, DAMAGER_REMAINING = 1 } }),
    "T:TANK,H:HEALER,D:DAMAGER,free:DAMAGER,X:nil")
check("free tank and healer before members of DPS", slotText({ activityIDs = { 22 }, members = {
    { name = "A", role = "DAMAGER" }, { name = "B", role = "DAMAGER" } },
    counts = { TANK_REMAINING = 1, HEALER_REMAINING = 1, DAMAGER_REMAINING = 1 } }),
    "free:TANK,free:HEALER,A:DAMAGER,B:DAMAGER,free:DAMAGER")
lfg.activities[98] = { categoryID = 2, fullName = "Upper Blackrock Spire", shortName = "UBRS", minLevelSuggestion = 59, maxLevelSuggestion = 60, maxNumPlayers = 10 }
do local ubrs = slotText({ activityIDs = { 98 }, members = { { name = "T", role = "TANK" }, { name = "H", role = "HEALER" },
    { name = "A", role = "DAMAGER" }, { name = "B", role = "DAMAGER" }, { name = "C", role = "DAMAGER" }, { name = "D", role = "DAMAGER" } },
    counts = { TANK_REMAINING = 9, HEALER_REMAINING = 9, DAMAGER_REMAINING = 6 } })
check("raid: per-role counts beyond the size are no limits (UBRS 6/10)", ubrs,
    "T:TANK,H:HEALER,A:DAMAGER,B:DAMAGER,C:DAMAGER,D:DAMAGER,free:nil,free:nil,free:nil,free:nil") end
check("without counts free places up to the size", slotText({ activityIDs = { 22 }, members = { { name = "A", role = "TANK" } } }),
    "A:TANK,free:nil,free:nil,free:nil,free:nil")
local flagged = D.Lines({ activityIDs = { 22 }, leader = "L", voice = 1, newPlayerFriendly = true, friend = 2, guild = 0,
    members = {}, counts = {} }, 0)
local flagText = {}
for _, line in ipairs(flagged) do flagText[#flagText + 1] = line.text or "" end
flagText = table.concat(flagText, "|")
check("detail: voice flag", flagText:find("Voice chat", 1, true) ~= nil, true)
check("detail: new players flag", flagText:find("New players welcome", 1, true) ~= nil, true)
check("detail: friends and guild", flagText:find("Friends: 2, guild: 0", 1, true) ~= nil, true)
-- Hide and Ignore from the panel close it.
click(groupRow)
click(D.Frame().hide)
check("detail hide: hidden", Memory.IsHidden(ns.Memory.Key({ leaderName = "Grimnar", activityIDs = { 22 } })), true)
check("detail hide: panel closed", D.IsShown(), false)
ns.AccountDB().memory.hidden = {}
W.Rebuild()
used = f.pool.used
for _, row in ipairs(used) do if row.entry and row.entry.id == 1 then groupRow = row end end
click(groupRow)
click(D.Frame().ignore)
check("detail ignore", Memory.IsIgnored("Grimnar"), true)
check("detail ignore: panel closed", D.IsShown(), false)
Memory.SetIgnored("Grimnar", false)
used = f.pool.used
for _, row in ipairs(used) do if row.entry and row.entry.id == 1 then groupRow = row end end
UnitIsGroupLeader = function() return false end
M.state.group = true
UnitIsGroupLeader, M.state.group = nil, nil
D.Close()
Memory.MarkSeen(groupRow.entry.key)
W.RefreshRows()

-- Right click menu.
click(groupRow, "RightButton")
local menu = M.LastMenu()
check("group menu: no invite", M.MenuTexts(menu), "Grimnar,Whisper,Whisper template,-,Mark as seen,Hide,Ignore the leader,Rate...")
ns.AccountDB().memory.seen = {}
M.MenuClick(M.MenuFind(menu, "Whisper"))
check("menu whisper", M.tells[#M.tells].name, "Grimnar")
check("menu whisper does not mark seen", Memory.IsSeen(groupRow.entry.key), false)
UnitClass = function() return "Warrior", "WARRIOR" end
click(groupRow, "RightButton")
menu = M.LastMenu()
local tmpl = M.MenuFind(menu, "Whisper template")
check("whisper templates expanded", tmpl.items[1] and tmpl.items[1].text, "Hi! Still looking for Tank? I'm a level 20 Warrior.")
M.MenuClick(tmpl.items[1])
check("template whisper text", M.tells[#M.tells].text, "Hi! Still looking for Tank? I'm a level 20 Warrior.")
check("template whisper does not mark seen", Memory.IsSeen(groupRow.entry.key), false)
check("no whisper marked anything seen", next(ns.AccountDB().memory.seen), nil)
Settings.Set("whisperMarksSeen", true)
M.MenuClick(M.MenuFind(menu, "Whisper"))
check("whisper marks the leader's group seen with the option", (next(ns.AccountDB().memory.seen)), "Grimnar|22")
Settings.Set("whisperMarksSeen", false)
ns.AccountDB().memory.seen = {}
W.RefreshRows()
UnitClass = nil
do
local playerEntry = W.Built().players[1]
ns.Menu.OpenRowMenu(f.pool.used[2], playerEntry)
local pMenu = M.LastMenu()
check("player menu keeps invite", M.MenuFind(pMenu, "Invite") ~= nil, true)
M.MenuClick(M.MenuFind(pMenu, "Invite"))
check("player menu invite", M.invited[#M.invited], playerEntry.leader)
end
do
    local opened = {}
    local function reportButton(row)
        ns.Menu.OpenRowMenu(groupRow, row)
        return M.MenuFind(M.LastMenu(), "Report player...")
    end
    check("no report without Blizzard's dialog", reportButton(groupRow.entry), nil)
    Enum.ReportType = { GroupFinderPosting = 4 }
    ReportInfo = { CreateGroupFinderPostingReportInfo = function(_, kind, id)
        return { reportType = kind, groupFinderSearchResultID = id }
    end }
    ReportFrame = { InitiateReport = function(_, info, leader, location, bnet, skipDialog)
        check("report: from a click", lfg.hardware, true)
        check("report: posting", info.reportType, Enum.ReportType.GroupFinderPosting)
        check("report: requires confirmation", skipDialog, nil)
        opened[#opened + 1] = { id = info.groupFinderSearchResultID, leader = leader }
    end }
    click(groupRow, "RightButton")
    local report = M.MenuFind(M.LastMenu(), "Report player...")
    check("opening a menu does not report", #opened, 0)
    menuClick(report)
    check("report: group listing", opened[1].id, 1)
    check("report: group leader", opened[1].leader, "Grimnar")
    menuClick(reportButton(W.Built().players[1]))
    check("report: solo listing", opened[2].id, 3)
    check("report: solo player", opened[2].leader, "Solo")

    local solo, member = lfg.results[3], lfg.members[3][1]
    solo.leaderName, member.name = nil, nil
    local cached = ns.Finder.Result(3)
    check("report: cached name still displays", cached.leaderName, "Solo")
    check("report: cached name alone cannot identify the target", cached.reportPartyGUID, nil)
    solo.leaderName, member.name = "Solo", "Solo"

    local listing = lfg.results[1]
    for field, value in pairs({ hasSelf = true, isDelisted = true, partyGUID = "Party-new", leaderName = "Other" }) do
        local old = listing[field]
        listing[field] = value
        M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", 1)
        if field == "hasSelf" or field == "isDelisted" then
            check("report hidden: " .. field, reportButton(groupRow.entry), nil)
        end
        menuClick(report)
        check("report: stale menu blocked for " .. field, #opened, 2)
        listing[field] = old
        M.Fire("LFG_LIST_SEARCH_RESULT_UPDATED", 1)
    end
    lfg.secret = true
    menuClick(report)
    lfg.secret = false
    lfg.results[1] = nil
    menuClick(report)
    check("report: secret or vanished listing blocked", #opened, 2)
    check("report: explains stale result", M.chat[#M.chat]:find(ns.L.MSG_REPORT_UNAVAILABLE, 1, true) ~= nil, true)
    lfg.results[1] = listing
    ReportInfo, ReportFrame, Enum.ReportType = nil, nil, nil
end
local key1 = groupRow.entry.key
M.MenuClick(M.MenuFind(menu, "Hide"))
check("hidden in memory", Memory.IsHidden(key1), true)
check("hidden row gone", #W.Built().groups, 1)
local other = W.Built().groups[1]
click(f.pool.used[2], "RightButton")
M.MenuClick(M.MenuFind(M.LastMenu(), "Ignore the leader"))
check("leader ignored", Memory.IsIgnored(other.leader), true)
check("ignored group gone", #W.Built().groups, 0)
Memory.Unignore(other.leader)
local store = ns.AccountDB().memory
store.hidden, store.seen = {}, {}
W.Rebuild()
check("back after unhide/unignore", #W.Built().groups, 2)
do   -- "Hide seen" on: a row marked seen leaves the list at once
    local function listed(key) for _, r in ipairs(W.Built().groups) do if r.key == key then return true end end return false end
    local entry = W.Built().groups[1]
    Settings.Set("hideSeen", true)
    check("hide seen: row listed before", listed(entry.key), true)
    ns.Menu.OpenRowMenu(f.pool.used[2], entry)
    M.MenuClick(M.MenuFind(M.LastMenu(), "Mark as seen"))
    check("hide seen: marked row gone at once", listed(entry.key), false)
    Settings.Set("hideSeen", false)
    store.seen = {}
    W.Rebuild()
    check("hide seen off: row back", listed(entry.key), true)
end

-- Our own menu when the client has no MenuUtil.
local menuUtil = MenuUtil
MenuUtil = nil
local own
for _, row in ipairs(f.pool.used) do if row.kind == "PLAYER" then own = row end end
own = ns.Menu.OpenRowMenu(own, own.entry)
check("own menu shown", own ~= nil and own:IsShown(), true)
local inviteLine
for _, line in ipairs(own.lines) do if line:IsShown() and line.text:GetText() == "Invite" then inviteLine = line end end
check("own menu has Invite", inviteLine ~= nil, true)
local invites = #M.invited
inviteLine:GetScript("OnClick")(inviteLine)
check("own menu invites", #M.invited, invites + 1)
check("own menu closes", own:IsShown(), false)
MenuUtil = menuUtil

Settings.Set("filterMyRole", nil)
-- Filter chips toggle their settings.
local chips = f.filters.chips
check("no role chip in the filter bar", chips.filterMyRole, nil)
check("Level fits is a check box", chips.filterLevelFits.box ~= nil and chips.filterLevelFits.text:GetText(), "Level fits")
check("Hide seen is a check box", chips.hideSeen.box ~= nil, true)
-- Reading order: line by line (a chip may wrap), then left to right.
do
    local function at(c) local p = c._points.TOPLEFT return -p[4] * 10000 + p[3] end
    check("filter row order", at(chips.filterLevelFits) < at(chips.hideSeen) and at(chips.hideSeen) < at(chips.hideClassTaken)
        and at(chips.hideClassTaken) < at(chips.language), true)
end
check("text filter at the right end", f.filters.text._points.TOPRIGHT ~= nil and f.filters.text._points.TOPRIGHT[3], 0)
check("All starts with compact listing", f.folded and not f.listing:IsShown(), true)
check("room filter accessible with folded listing", chips.room:IsVisible(), true)
click(f.fold)
check("form opens in place", f.listing:IsShown() and not chips.room:IsShown(), true)
local room = LP.Frame().roomOnly
check("room check box with my roles", room:IsShown() and room.text:GetText(), "Only groups with room for me")
check("room toggle on by default", room.on, true)
check("room check box ticked", room.box:GetChecked(), true)
check("room filter on by default", S("filterMyRole"), true)
M.state.time = M.state.time + 5
k = searches()
click(room)
check("room toggle clears filterMyRole", S("filterMyRole"), false)
check("room toggle searched", searches(), k + 1)
check("room toggle shows off", LP.Frame().roomOnly.on, false)
check("room check box unticked", LP.Frame().roomOnly.box:GetChecked(), false)
-- Off: a group without room for my roles stays, dimmed as a seen one, below.
result(7, "Fullup", { member("Fullup", "WARRIOR"), member("F2", "PRIEST") })
lfg.counts[7] = { TANK = 1, HEALER = 1, DAMAGER = 0, TANK_REMAINING = 0, HEALER_REMAINING = 0, DAMAGER_REMAINING = 3 }
result(8, "Unknown", { member("Unknown", "MAGE"), member("U2", "MAGE") })
lfg.counts[8] = nil
M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
local fullRow, unknownRow
for _, row in ipairs(f.pool.used) do
    if row.entry and row.entry.id == 7 then fullRow = row end
    if row.entry and row.entry.id == 8 then unknownRow = row end
end
check("no room: listed with the filter off", fullRow ~= nil, true)
check("no room: marked", fullRow.entry.noRoom, true)
check("no room: dimmed like seen", fullRow.activity:GetAlpha(), S("seenAlpha") / 100)
check("no room: frame keeps full alpha", fullRow:GetAlpha(), 1)
check("no room: no green edge", fullRow.edge:IsShown(), false)
check("no room: below the groups with room", (function()
    local groups = W.Built().groups
    local seenFull = false
    for _, r in ipairs(groups) do
        if r.id == 7 then seenFull = true elseif seenFull and r.freeForMe then return false end
    end
    return seenFull
end)(), true)
check("unknown counts: not dimmed", unknownRow ~= nil and unknownRow.entry.noRoom == false and unknownRow.activity:GetAlpha(), 1)
check("room for me: not marked", W.Built().groups[1].noRoom, false)
Settings.Set("noRoomAlpha", 70)
for _, row in ipairs(f.pool.used) do if row.entry and row.entry.id == 7 then fullRow = row end end
check("no room dim amount applies", fullRow.activity:GetAlpha(), 0.7)
Settings.Set("noRoomAlpha", nil)
for _, row in ipairs(f.pool.used) do if row.entry and row.entry.id == 7 then fullRow = row end end
ForeverGroupFinderChar.roles = { tank = true, healer = false, dps = true }
W.Rebuild()
check("a second role with room: not dimmed", (function()
    for _, r in ipairs(W.Built().groups) do if r.id == 7 then return r.noRoom end end
end)(), false)
ForeverGroupFinderChar.roles = nil
W.Rebuild()
-- The detail panel says so.
click(fullRow)
check("detail note: no room", D.Frame().header.note:GetText(), "No room for you")
check("detail note in red", D.Frame().header.note._textColor[1], ns.Controls.RED[1])
for _, row in ipairs(f.pool.used) do if row.entry and row.entry.id == 1 then click(row) end end
check("detail note empty with room", D.Frame().header.note:GetText(), "")
D.Close()
M.state.time = M.state.time + 5
click(room)
check("room toggle sets it again", S("filterMyRole"), true)
check("room toggle shows on", LP.Frame().roomOnly.on, true)
check("on: the group without room is hidden", (function()
    for _, r in ipairs(W.Built().groups) do if r.id == 7 then return false end end
    return true
end)(), true)
check("on: unknown counts hidden too (no known room, as before)", (function()
    for _, r in ipairs(W.Built().groups) do if r.id == 8 then return true end end
    return false
end)(), false)
check("room toggle: players stay", #W.Built().players, 1)
lfg.results[7], lfg.results[8] = nil, nil
M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
click(chips.filterLevelFits)
check("level chip", S("filterLevelFits"), true)
click(chips.filterLevelFits)
click(chips.hideSeen)
check("hide seen chip", S("hideSeen"), true)
click(chips.hideSeen)
check("hide seen off", S("hideSeen"), false)
click(chips.hideClassTaken)
check("class chip", S("hideClassTaken"), true)
click(chips.hideClassTaken)
check("class chip off", S("hideClassTaken"), false)
click(chips.language)
local langMenu = M.LastMenu()
menuClick(M.MenuFind(langMenu, "Deutsch"))
check("language stored", table.concat(S("languages"), ","), "deDE")
check("language chip counts", chips.language.label:GetText(), "Language (1)")
M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
M.state.time = M.state.time + 5
click(f.refresh)
check("language filter searched", lfg.searches[#lfg.searches][4] and lfg.searches[#lfg.searches][4].deDE, true)
click(chips.language)
menuClick(M.MenuFind(M.LastMenu(), "Deutsch"))
check("language removed", #S("languages"), 0)
check("nothing stored for no languages", ns.DB().languages, nil)
W.SetTextFilter("thal")
check("text filter", #W.Built().groups, 1)
W.SetTextFilter("")
M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")

-- My listing: post, remove.
local lp = LP.Frame()
check("post label", lp.post.label:GetText(), "Post")
check("status not listed", lp.status:GetText(), "Not listed")
local pillX = { NONE = lp.post._points.LEFT[3] }
check("remove hidden for a new listing", lp.remove:IsShown(), false)
check("roles shown", lp.roles.tank:IsShown(), true)
check("my role preselected", LP.Roles().tank, true)
-- The block is a table: dim labels right-aligned in a column, the values beside them.
check("status pill grey when not listed", lp.pill.kind == "NONE" and lp.status._textColor[1], ns.Controls.DIM[1])
check("main button gold", lp.post.primary, true)
check("labels", lp.labels.STATUS:GetText() .. "," .. lp.labels.ROLES:GetText() .. "," .. lp.labels.FOR:GetText()
    .. "," .. lp.labels.COMMENT:GetText(), "Status,Roles,For,Comment")
check("labels right-aligned in one column", (function()
    for _, key in ipairs({ "STATUS", "ROLES", "FOR", "COMMENT" }) do
        local fs = lp.labels[key]
        if fs._points.RIGHT[3] ~= lp.labelW then return key end
    end
    return true
end)(), true)
local vx = lp.labelW + 8
check("pill in the value column", lp.pill._points.LEFT[3], vx)
check("role icons in the value column", lp.roles.tank._points.TOPLEFT[3], vx)
check("role icon size", lp.roles.tank:GetWidth(), 28)
check("rows top to bottom", lp.labels.STATUS._points.RIGHT[4] > lp.labels.ROLES._points.RIGHT[4]
    and lp.labels.ROLES._points.RIGHT[4] > lp.labels.FOR._points.RIGHT[4]
    and lp.labels.FOR._points.RIGHT[4] > lp.labels.COMMENT._points.RIGHT[4], true)
check("main button right after the status pill", lp.post._points.LEFT[3], vx + lp.pill:GetWidth() + 8)
check("main button on the status row", lp.post._points.LEFT[4], lp.pill._points.LEFT[4])
check("main button: the button size", lp.post:GetHeight(), 22)
check("pill as tall as the main button", lp.pill:GetHeight(), lp.post:GetHeight())
check("pill text the button text size", lp.status._font[2], lp.post.label._font[2])
check("pill and button centred on one line", lp.pill._points.LEFT[4], lp.post._points.LEFT[4])
check("Edit centred on the comment text's line", lp.comment._points.LEFT[4], lp.commentText._points.LEFT[4])
check("no extra row: the comment row is the last", (function()
    local lowest = lp.comment._points.LEFT[4]
    for _, fr in ipairs({ lp.post, lp.pill }) do if fr._points.LEFT[4] < lowest then return false end end
    return true
end)(), true)
check("Edit right after the comment text", lp.comment._points.LEFT[3], vx + lp.commentText:GetWidth() + 8)
check("Edit on the comment row", lp.comment._points.LEFT[4], lp.commentText._points.LEFT[4])
check("Edit label and pencil", lp.comment.label:GetText() == "Edit" and lp.comment.icon ~= nil, true)
check("nothing right-aligned to the edge", lp.comment._points.TOPRIGHT == nil and lp.post._points.TOPRIGHT == nil, true)
check("role icon is our role badge", lp.roles.tank.icon._texture, "Interface\\AddOns\\ForeverGroupFinder\\Media\\IconRoleTank.tga")
check("healer toggle: our healer badge", lp.roles.healer.icon._texture, "Interface\\AddOns\\ForeverGroupFinder\\Media\\IconRoleHealer.tga")
check("damage toggle: our damage badge", lp.roles.dps.icon._texture, "Interface\\AddOns\\ForeverGroupFinder\\Media\\IconRoleDamage.tga")
check("the role badges ship", (function()
    for _, role in ipairs({ "TANK", "HEALER", "DAMAGER" }) do
        local file = io.open(ADDONDIR .. "/" .. ns.Rows.RoleTexture(role):gsub("^Interface\\AddOns\\ForeverGroupFinder\\", ""):gsub("\\", "/"), "rb")
        if not file then return role end
        file:close()
    end
    return true
end)(), true)
check("chosen role: full colour, gold ring", lp.roles.tank.icon._desaturated ~= true and lp.roles.tank.icon:GetAlpha() == 1
    and lp.roles.tank.ring[1]._texColor[1] == ns.Controls.GOLD[1], true)
check("unchosen role: grey at 55 %", lp.roles.healer.icon._desaturated == true and lp.roles.healer.icon:GetAlpha(), 0.55)
check("unchosen role: thin grey ring", lp.roles.healer.ring[1]._texColor[1] > 0.3 and lp.roles.healer.ring[1]._texColor[4] > 0, true)
lp.roles.healer:GetScript("OnEnter")(lp.roles.healer)
check("role tooltip names the role", GameTooltip._lines and GameTooltip._lines[1] and GameTooltip._lines[1][1], "Healer")
lp.roles.healer:GetScript("OnLeave")(lp.roles.healer)
check("room check box beside the roles", lp.roomOnly._points.LEFT[3] > vx, true)
check("chips abbreviated, in the value column", lp.chips[1]:IsShown() and lp.chips[1]._points.TOPLEFT[3] == vx
    and lp.chips[1].label:GetText(), "DM")
check("Edit stays inside the block", lp.comment._points.LEFT[3] + lp.comment:GetWidth() <= lp:GetWidth(), true)
click(lp.roles.healer)
check("role toggled", LP.Roles().healer, true)
click(lp.post)
check("post creates the listing", lfg.creates[#lfg.creates].activityIDs[1], 22)
check("roles posted", lfg.roles and lfg.roles.healer, true)
lfg.active.duration = 1800
M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
check("listed and unchanged: Remove", lp.post.label:GetText(), "Remove")
click(lp.roles.healer)
check("roles changed: Update", lp.post.label:GetText(), "Update listing")
check("pill: changed, gold", lp.pill.kind == "CHANGED" and lp.status:GetText(), "Unsaved changes")
pillX.CHANGED = lp.post._points.LEFT[3]
local upd = #lfg.updates
click(lp.post)
check("update sends the listing", #lfg.updates, upd + 1)
check("updated roles", lfg.roles.healer, false)
check("unchanged again: Remove", lp.post.label:GetText(), "Remove")
W.SetChecked(24, true)
W.ListingChanged()
check("activities changed: Update", lp.post.label:GetText(), "Update listing")
W.SetChecked(24, false)
W.ListingChanged()
check("status listed", lp.status:GetText(), "Listed · 30 min")
check("pill green when listed", lp.pill.kind == "LISTED" and lp.status._textColor[1], ns.Controls.GREEN[1])
pillX.LISTED = lp.post._points.LEFT[3]
check("main button at the same x: not listed, changed, listed", pillX.NONE == pillX.CHANGED and pillX.CHANGED == pillX.LISTED
    and pillX.NONE ~= nil, true)
check("pill width fits the widest text", lp.pill:GetWidth() >= #"Unsaved changes" * 6, true)
-- Expiry warning with Extend.
M.state.time = M.state.time + 1600
f:GetScript("OnUpdate")(f, 1)
check("expiry warning shown", lp.warningText:IsShown() and lp.extend:IsShown(), true)
local updates = #lfg.updates
click(lp.extend)
check("extend re-posts", #lfg.updates, updates + 1)
check("warning gone after extend", LP.Warning(), false)
local removedBefore = lfg.removed
click(lp.roles.healer)
click(lp.post, "RightButton")
check("right click removes even when changed", lfg.removed, removedBefore + 1)
click(lp.roles.healer)
check("remove", lfg.removed > 0, true)
check("not listed after remove", lp.status:GetText(), "Not listed")
lp.post.off = false
W.SetCheckedList({})
W.ListingChanged()
check("post greyed without activities", lp.post.off, true)
check("hint without activities", lp.hint:IsShown() and lp.hint:GetText(), "Tick dungeons in the list")
W.SetChecked(22, true)
W.ListingChanged()

-- Comment: greyed without an authenticator and in combat.
lfg.authenticated = {}
W.ListingChanged()
check("comment button greyed", lp.comment.off, true)
check("greyed tooltip", lp.comment.offTip, "Comments need an authenticator on your account")
lp.comment:GetScript("OnEnter")(lp.comment)
check("greyed tooltip shown", GameTooltip._text, "Comments need an authenticator on your account")
lp.comment:GetScript("OnLeave")(lp.comment)
click(lp.comment)
check("no template button", lp.template, nil)
check("no copy box", lp.copy, nil)
lfg.authenticated[2] = true
local opened = 0
LFGVanilla_ShowFrame = function() opened = opened + 1 end
W.ListingChanged()
check("comment button active", lp.comment.off, false)
check("comment opens Blizzard's tab", click(lp.comment) ~= false and LP.OpenComment(), "OPENED")
M.state.combat = true
M.Fire("PLAYER_REGEN_DISABLED")
check("comment greyed in combat", lp.comment.off, true)
check("combat tooltip", lp.comment.offTip, "Not in combat")
local openedBefore = opened
check("comment does nothing in combat", LP.OpenComment(), "UNAVAILABLE")
check("Blizzard's tab not opened in combat", opened, openedBefore)
M.state.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
check("comment active after combat", lp.comment.off, false)
LFGVanilla_ShowFrame = nil

-- Leader line only when leading.
check("no leader line solo", lp.leader:IsShown(), false)
UnitIsGroupLeader = function() return true end
GetNumGroupMembers = function() return 2 end
IsInRaid = function() return false end
UnitGroupRolesAssigned = function(unit) return unit == "player" and "TANK" or "DAMAGER" end
M.state.group = true
W.ListingChanged()
check("leader line shown", lp.leader:IsShown(), true)
check("leader line text", lp.leader:GetText(), "Missing: 1 Healer, 2 DPS")
check("my roles stay in a group", lp.roles.tank:IsShown(), true)
UnitClass = function() return "Warrior", "WARRIOR" end
W.ListingChanged()
check("warrior: healer role hidden", lp.roles.healer:IsShown(), false)
check("warrior: tank and dps offered", lp.roles.tank:IsShown() and lp.roles.dps:IsShown(), true)
UnitClass = nil
UnitIsGroupLeader = function() return false end
W.ListingChanged()
check("leader line hidden when not leading", lp.leader:IsShown(), false)
UnitIsGroupLeader, GetNumGroupMembers, IsInRaid, UnitGroupRolesAssigned = nil, nil, nil, nil
M.state.group = nil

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
local function sideItem(id)
    for _, item in ipairs(Side.Items()) do if item:IsShown() and item.activity and item.activity.id == id then return item end end
end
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
k = searches()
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

-- Playstyle: chosen in my listing (required where the category asks for
-- it), sent with Post and Update, shown in rows, details and tooltips, and a
-- local filter.
do
local PS = ns.Playstyle
check("names from our locale without the client's", PS.Name(2), "Relaxed")
GROUP_FINDER_GENERAL_PLAYSTYLE2 = "Fun (Relaxed)"
check("the client's name when present", PS.Name(2), "Fun (Relaxed)")
GROUP_FINDER_GENERAL_PLAYSTYLE2 = nil
check("short label", PS.Short(3), "Competitive")
check("no name for none", PS.Name(0), nil)
ForeverGroupFinderChar.playstyle = nil
lfg.active = nil
lfg.createOK = true
lfg.catPlaystyle = {}   -- the client reports false; the row shows anyway
lfg.results, lfg.members, lfg.counts = {}, {}, {}
result(1, "Grimnar", { member("Grimnar", "WARRIOR"), member("Ilvea", "MAGE") }, { generalPlaystyle = 2 })
result(2, "Thal", { member("Thal", "PRIEST"), member("Ra", "ROGUE") }, { generalPlaystyle = 4 })
result(3, "Solo", { member("Solo", "MAGE", 21, "Stormwind City", { tank = true, healer = false, dps = true }) }, { generalPlaystyle = 1 })
W.SetCheckedList({ 22 })
M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
W.ListingChanged()
local lp = LP.Frame()
check("playstyle row always shown", lp.labels.PLAYSTYLE:IsShown() and lp.styles[1]:IsShown(), true)
check("playstyle labels", lp.styles[2].label:GetText(), "Relaxed")
check("Post off until a playstyle is chosen", lp.post.off, true)
check("its tooltip", lp.post.offTip, "Choose a playstyle")
click(lp.styles[3])
check("chosen and remembered per character", ForeverGroupFinderChar.playstyle, 3)
check("chosen one marked", lp.styles[3].on and not lp.styles[2].on, true)
check("Post on again", lp.post.off, false)
click(lp.post)
check("Post sends the playstyle", lfg.creates[#lfg.creates].generalPlaystyle, 3)
M.Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
check("unchanged: Remove", lp.post.mode, "REMOVE")
click(lp.styles[4])
check("another playstyle: Update", lp.post.mode, "UPDATE")
local nUpd = #lfg.updates
click(lp.post)
check("Update sends the new playstyle", #lfg.updates == nUpd + 1 and lfg.updates[#lfg.updates].generalPlaystyle, 4)
click(lp.post, "RightButton")
lfg.catPlaystyle = nil
W.ListingChanged()
check("playstyle row shown whatever the category says", lp.labels.PLAYSTYLE:IsShown() and lp.styles[1]:IsShown(), true)
lfg.catPlaystyle = { [2] = true }
-- Display.
local g, pl
for _, row in ipairs(f.pool.used) do
    if row.entry and row.entry.id == 1 then g = row end
    if row.kind == "PLAYER" then pl = row end
end
check("group row: playstyle tag", g.style:IsShown() and g.style:GetText(), "Relaxed")
check("player row: playstyle tag", pl.style:IsShown() and pl.style:GetText(), "Learning")
check("tooltip names the playstyle", (function()
    for _, line in ipairs(ns.Rows.TooltipLines(g.entry, 0)) do if line.text == "Playstyle: Relaxed" then return true end end
    return false
end)(), true)
click(g)
check("details: Playstyle line", (function()
    for _, line in ipairs(D.Lines(D.Row(), 0)) do if line.text == "Playstyle: Relaxed" then return true end end
    return false
end)(), true)
D.Close()
check("secret playstyle stays nil", (function()
    lfg.secret = true
    local r = ns.Finder.Result(1)
    lfg.secret = false
    return r.generalPlaystyle
end)(), nil)
-- The filter is local.
local k0 = searches()
W.TogglePlaystyle(4)
check("filter: only the chosen playstyle", #W.Built().groups == 1 and W.Built().groups[1].id, 2)
check("filter: players too", #W.Built().players, 0)
check("filter does not search", searches(), k0)
check("filter chip counts", f.filters.chips.playstyle.label:GetText(), "Playstyle (1)")
click(f.filters.chips.playstyle)
check("filter menu lists the playstyles", M.MenuTexts(M.LastMenu()), "Playstyle,Learning,Relaxed,Competitive,Expert")
W.TogglePlaystyle(4)
check("filter off: all", #W.Built().groups, 2)
check("import: playstyles cleaned", ns.Share.Import("FGF1:ts10:playstylestn1;n2;n2;n9;}}") and table.concat(S("playstyles"), ","), "2")
Settings.Set("playstyles", nil)
lfg.catPlaystyle = nil
ForeverGroupFinderChar.playstyle = nil
end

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

-- Undo for hide / ignore; the counters lead to the lists in the options.
do
local U = ns.Undo
U.Clear()
local mem = ns.AccountDB().memory
mem.hidden, mem.seen, mem.ignore = {}, {}, {}
lfg.results, lfg.members, lfg.counts = {}, {}, {}
result(1, "Grimnar", { member("Grimnar", "WARRIOR"), member("Ilvea", "MAGE") })
result(2, "Thal", { member("Thal", "PRIEST"), member("Ra", "ROGUE") })
W.SetCheckedList({ 22 })
M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
local k = searches()
local function rowOf(id)
    for _, row in ipairs(f.pool.used) do if row.entry and row.entry.id == id then return row end end
end
check("no counters without entries", f.filters.chips.ignored:IsShown() or f.filters.chips.hidden:IsShown(), false)
-- Hide from the details.
click(rowOf(1))
click(D.Frame().hide)
check("hidden from the details", #W.Built().groups, 1)
check("undo bar shown", f.undo:IsShown(), true)
check("undo bar text", f.undo.text:GetText(), "Group hidden")
check("undo button", f.undo.button.label:GetText(), "Undo")
check("hidden counter", f.filters.chips.hidden:IsShown() and f.filters.chips.hidden.label:GetText(), "Hidden (1)")
click(f.undo.button)
check("undo brings the group back", #W.Built().groups, 2)
check("undo bar gone", f.undo:IsShown(), false)
check("hidden counter gone", f.filters.chips.hidden:IsShown(), false)
-- Ignore from the menu; the bar goes after a few seconds.
click(rowOf(2), "RightButton")
M.MenuClick(M.MenuFind(M.LastMenu(), "Ignore the leader"))
check("ignored from the menu", Memory.IsIgnored("Thal"), true)
check("undo bar names the leader", f.undo:IsShown() and f.undo.text:GetText(), "Thal ignored")
check("ignored counter", f.filters.chips.ignored:IsShown() and f.filters.chips.ignored.label:GetText(), "Ignored (1)")
M.state.time = M.state.time + 3
W.Tick()
check("bar still there after 3 s", f.undo:IsShown(), true)
M.state.time = M.state.time + 6
W.Tick()
check("bar gone after 8 s", f.undo:IsShown(), false)
check("still ignored after the bar", Memory.IsIgnored("Thal"), true)
click(f.undo.button)
check("a late undo does nothing", Memory.IsIgnored("Thal"), true)
-- Ignore from the details, undone.
click(rowOf(1))
click(D.Frame().ignore)
check("ignored from the details", Memory.IsIgnored("Grimnar"), true)
check("details closed", D.IsShown(), false)
click(f.undo.button)
check("undo unignores", Memory.IsIgnored("Grimnar"), false)
check("none of it searched", searches(), k)
-- The counter opens the ignore list in the options.
click(f.filters.chips.ignored)
check("counter opens the options", ns.Options.IsShown(), true)
check("on the list page", (function()
    local pg = M.byName["ForeverGroupFinderPagelist"]
    return pg ~= nil and pg:IsShown()
end)(), true)
local ignoreHeader
for _, row in ipairs(M.byName["ForeverGroupFinderPagelist"].rows) do
    if row.labelKey == "OPT_IGNORE" then ignoreHeader = row end
end
check("scrolled to the ignore list", ns.Options.ScrollOffset() > 0 and ns.Options.ScrollOffset(), ignoreHeader.stackY)
check("ignored leader listed", itemFor("Thal") ~= nil, true)
check("hint mentions unignore", (function()
    for _, fr in ipairs(M.frames) do
        if fr.text and fr.text._text and fr.text._text:find("/fgf unignore", 1, true) and fr:IsVisible() then return true end
    end
    return false
end)(), true)
local thal = itemFor("Thal")
thal.button:GetScript("OnClick")(thal.button)
check("removed in the options", Memory.IsIgnored("Thal"), false)
check("back in the list", #W.Built().groups, 2)
-- Hidden groups in the options: one by one, or all.
U.Hide(W.Built().groups[1])
U.Hide(W.Built().groups[1])
check("two hidden", #Memory.HiddenList(), 2)
check("hidden list entry", Memory.HiddenList()[1].leader ~= nil and #Memory.HiddenList()[1].activityIDs, 1)
check("remaining time", Memory.HiddenList()[1].remaining <= S("memoryMinutes") * 60, true)
ns.Options.Toggle()
click(f.filters.chips.hidden)
local hiddenHeader
for _, row in ipairs(M.byName["ForeverGroupFinderPagelist"].rows) do
    if row.labelKey == "OPT_HIDDEN" then hiddenHeader = row end
end
check("counter opens the hidden groups", ns.Options.ScrollOffset(), hiddenHeader.stackY)
local itemText = "Grimnar - The Deadmines (30 min left)"
check("hidden group listed with activity and time", itemFor(itemText) ~= nil, true)
local g = itemFor(itemText)
g.button:GetScript("OnClick")(g.button)
check("one unhidden", #Memory.HiddenList(), 1)
check("its group back", #W.Built().groups, 1)
local unhide
for _, fr in ipairs(M.frames) do
    if fr.text and fr.text._text == "Unhide all" and fr:IsVisible() then unhide = fr end
end
check("unhide all button", unhide ~= nil, true)
unhide:GetScript("OnClick")(unhide)
check("all unhidden", #Memory.HiddenList(), 0)
check("all groups back", #W.Built().groups, 2)
check("empty hint", (function()
    for _, fr in ipairs(M.frames) do
        if fr.text and fr.text._text == "No group is hidden." and fr:IsVisible() then return true end
    end
    return false
end)(), true)
ns.Options.Toggle()
U.Clear()
end

-- The header as Forever Quest Log's (Tracker.lua): 32 high, shine and line,
-- grip and title, the age as a grey note, flat 22 px icon buttons from the
-- right edge, 5 in and 1 apart.
do
local H, hd = ns.Header, f.header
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
check("layout default", Layouts.Current(), "SIDEBAR")
check("sidebar: activity column shown", f.side:IsShown(), true)
check("sidebar: no activity button", f.activity:IsShown(), false)
check("sidebar: no details column", f.detail:IsShown() or f.column:IsShown(), false)
check("sidebar: list beside the column", f.listWidth, 720 - 190 - 1 - 16)
check("sidebar: listing on the right", f.listing._points.TOPLEFT[3], 190 + 1 + 8)
check("an unknown layout counts as the default (details)", (function()
    ns.DB().layout = "BOGUS"
    local m = Layouts.Current()
    ns.DB().layout = nil
    return m
end)(), "DETAILS")
check("the removed STACKED layout becomes DETAILS", (function()
    ns.DB().layout = "STACKED"
    local m = Layouts.Current()
    local stored = ns.DB().layout
    Settings.Set("layout", "SIDEBAR")
    return m .. "/" .. tostring(stored)
end)(), "DETAILS/nil")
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

section("Group search and recruitment")
dofile("recruitment.lua")({ ns = ns, M = M, check = check, result = result, member = member, click = click })
dofile("fieldbook.lua")({ ns = ns, M = M, check = check, result = result, member = member, click = click })
for _, layout in ipairs({ "SIDEBAR", "FIELDBOOK" }) do
    dofile("large-list.lua")({ ns = ns, M = M, check = check, result = result, member = member, layout = layout })
end
click(f.header.close)
check("close button", W.IsShown(), false)
check("no search was ever blocked", #lfg.blocked, 0)
ForeverGroupFinderChar.roles = nil
lfg.reset()

-- The invite label follows a language change (it was fixed at row creation).
Locale.Set("frFR"); ns.Window.Refresh()
check("invite label follows the language", (function() for _, r in ipairs(ns.Window.Frame().pool.used) do if r.kind == "PLAYER" and r.invite.leader then return r end end end)().invite.label:GetText(), ns.L.INVITE)
check("invite label is French", ns.L.INVITE, "Inviter")
Locale.Set("AUTO"); ns.Window.Refresh()
check("invite label back to the game language", (function() for _, r in ipairs(ns.Window.Frame().pool.used) do if r.kind == "PLAYER" and r.invite.leader then return r end end end)().invite.label:GetText(), ns.L.INVITE)

-- Closing with the key: the window closes its own tooltip.
do
    local onHide = W.Frame():GetScript("OnHide")
    GameTooltip:SetOwner(CreateFrame("Button", nil, CreateFrame("Frame", nil, W.Frame())), "ANCHOR_RIGHT")
    GameTooltip:Show()
    onHide()
    check("closing hides the tooltip of a window child", GameTooltip:IsShown(), false)
    GameTooltip:SetOwner(CreateFrame("Button", nil, UIParent), "ANCHOR_RIGHT")
    GameTooltip:Show()
    onHide()
    check("closing keeps a foreign tooltip", GameTooltip:IsShown(), true)
    GameTooltip:Hide()
end

section("Blizzard redirection")
local B = ns.Blizzard
lfg.reset()
lfg.cats, lfg.catNames = { 2, 114 }, { [2] = "Dungeons", [114] = "Raids" }
lfg.activities = {
    [21] = { categoryID = 2, fullName = "Ragefire Chasm", shortName = "RFC", minLevelSuggestion = 13, maxLevelSuggestion = 18, maxNumPlayers = 5 },
    [31] = { categoryID = 114, fullName = "Molten Core", shortName = "MC", minLevelSuggestion = 60, maxLevelSuggestion = 60, maxNumPlayers = 40 },
}
M.Fire("LFG_LIST_AVAILABILITY_UPDATE")
LFGVanilla_ShowFrame, LFGVanilla_ToggleFrame = nil, nil
W.Hide()
-- A search may run again: the last one answered, the interval passed.
local function nextSearch()
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    M.state.time = M.state.time + 100
end
nextSearch()
check("hooked names are strings", (function()
    for _, name in ipairs(B.HOOKED) do if type(name) ~= "string" or name:find("[:%.]") then return false end end
    return true
end)(), true)
check("the toggle and show globals are hooked", table.concat(B.HOOKED, ","), "LFGVanilla_ToggleFrame,LFGVanilla_ShowFrame")
check("nothing hooked before Blizzard's finder loads", B.IsHooked("LFGVanilla_ToggleFrame"), false)
local hooksBefore = #M.hooks
local parent = M.LoadBlizzardFinder()
M.Fire("ADDON_LOADED", "Blizzard_GroupFinder_VanillaStyle")
check("toggle hooked when it loads", B.IsHooked("LFGVanilla_ToggleFrame"), true)
check("show hooked when it loads", B.IsHooked("LFGVanilla_ShowFrame"), true)
B.Hook()
M.Fire("ADDON_LOADED", "Blizzard_GroupFinder_VanillaStyle")
check("each hooked once", #M.hooks - hooksBefore, 2)
check("some hook exists", #M.hooks > 0, true)
for i, h in ipairs(M.hooks) do check("hook " .. i .. " (" .. tostring(h.name) .. ") is on a global", h.target, "global") end

-- The key binding: LFGVanilla_ToggleFrame(1).
local n = searches()
M.SecurePress(LFGVanilla_ToggleFrame, 1)
check("binding opens ours", W.IsShown(), true)
check("its search counts as the key press", searches(), n + 1)
check("Blizzard's window closed again", parent:IsShown(), false)
check("through Blizzard's own toggle, no tab", M.blizzard.toggles[2], "none")
check("closed once", M.blizzard.hides, 1)
nextSearch()
M.SecurePress(LFGVanilla_ToggleFrame, 1)
check("binding again closes ours", W.IsShown(), false)
check("Blizzard's stays closed", parent:IsShown(), false)
check("no search on closing", searches(), n + 1)
-- The micro button and the eye: LFGVanilla_ToggleFrame().
M.SecurePress(LFGVanilla_ToggleFrame)
check("micro button opens ours", W.IsShown(), true)
check("micro button: Blizzard's closed", parent:IsShown(), false)
nextSearch()
M.SecurePress(LFGVanilla_ToggleFrame)
check("micro button closes ours", W.IsShown(), false)
-- The queue status button / the eye's menu: LFGVanilla_ShowFrame(1).
M.SecurePress(LFGVanilla_ShowFrame, 1)
check("show opens ours", W.IsShown(), true)
check("show: Blizzard's closed", parent:IsShown(), false)
nextSearch()
M.SecurePress(LFGVanilla_ShowFrame, 2)
check("show keeps ours open", W.IsShown(), true)
W.Hide()
check("nothing refused out of combat", M.blizzard.refused, 0)
-- The Who list (tab 3) is Blizzard's.
M.SecurePress(LFGVanilla_ToggleFrame, 3)
check("who tab: Blizzard's opens", parent:IsShown(), true)
check("who tab: ours stays closed", W.IsShown(), false)
M.SecurePress(LFGVanilla_ToggleFrame, 3)
check("who tab: Blizzard's closes", parent:IsShown(), false)
-- Switched off: Blizzard's finder as usual.
Settings.Set("replaceBlizzard", false)
nextSearch()
n = searches()
M.SecurePress(LFGVanilla_ToggleFrame, 1)
check("off: Blizzard's opens", parent:IsShown(), true)
check("off: ours stays closed", W.IsShown(), false)
check("off: no search", searches(), n)
M.SecurePress(LFGVanilla_ToggleFrame, 1)
check("off: Blizzard's closes", parent:IsShown(), false)
Settings.Set("replaceBlizzard", nil)
-- Our comment editor opens Blizzard's listing tab on purpose.
lfg.authenticated[2] = true
local hidesBefore = M.blizzard.hides
lfg.click(ns.Listing.OpenCommentEditor, 2)
check("comment editor: Blizzard's tab stays open", parent:IsShown(), true)
check("comment editor: not closed by us", M.blizzard.hides, hidesBefore)
check("comment editor: ours not opened by it", W.IsShown(), false)
M.SecurePress(LFGVanilla_ToggleFrame, 1)
check("binding then closes Blizzard's", parent:IsShown(), false)
check("and does not open ours", W.IsShown(), false)
lfg.authenticated[2] = nil
-- In combat the panel manager refuses us: both stay, Blizzard's closes after.
nextSearch()
M.state.combat = true
M.SecurePress(LFGVanilla_ToggleFrame, 1)
check("combat: ours opens", W.IsShown(), true)
check("combat: Blizzard's left open", parent:IsShown(), true)
check("combat: Blizzard's invisible", parent:GetAlpha(), 0)
check("combat: Blizzard's too small to click", parent:GetScale() < 0.01, true)
check("combat: we did not try", M.blizzard.refused, 0)
check("combat: closing waits", ns.PendingAfterCombat(), 1)
M.state.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
check("after combat: Blizzard's closed", parent:IsShown(), false)
check("after combat: Blizzard's alpha restored", parent:GetAlpha(), 1)
check("after combat: Blizzard's scale restored", parent:GetScale(), 1)
check("after combat: ours stays", W.IsShown(), true)
M.state.combat = true
M.SecurePress(LFGVanilla_ToggleFrame, 1)
nextSearch()
M.SecurePress(LFGVanilla_ToggleFrame, 1)
check("combat: second press closes both", W.IsShown() or parent:IsShown(), false)
M.state.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
check("combat: nothing waits", ns.PendingAfterCombat(), 0)
check("second press in combat: Blizzard's restored", parent:GetAlpha() == 1 and parent:GetScale() == 1, true)
-- The Who list in combat is Blizzard's: the concealed window comes back and stays.
M.state.combat = true
nextSearch()
M.SecurePress(LFGVanilla_ToggleFrame, 1)
check("who list: concealed first", parent:GetAlpha(), 0)
M.SecurePress(LFGVanilla_ShowFrame, 3)
check("who list: visible again", parent:GetAlpha() == 1 and parent:GetScale() == 1, true)
check("who list: no close waits", ns.PendingAfterCombat(), 0)
M.state.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
check("who list: stays open after combat", parent:IsShown(), true)
M.SecurePress(LFGVanilla_ToggleFrame)
W.Hide()
-- LFG_LIST_SHOW_SEARCH (a "find a group" link, inside its click): Blizzard's
-- browse frame answers it too and searches; one request, one search, with
-- the event's activities, whichever handler runs first.
local browse = M.blizzard.browse
local function lastSearch()
    local q = lfg.searches[#lfg.searches]
    return q[1] .. ":" .. table.concat(q[7] or {}, ",")
end
for _, order in ipairs({ "ours first", "Blizzard's first" }) do
    W.Hide()
    Settings.SetMany({ category = nil, levelRangeOnly = nil })
    W.ResetChecked()
    M.fireFirst = order == "Blizzard's first" and browse or nil
    nextSearch()
    n = searches()
    lfg.click(M.Fire, "LFG_LIST_SHOW_SEARCH", { 31, 21 }, true)
    check(order .. ": show search opens ours", W.IsShown(), true)
    check(order .. ": exactly one search", searches(), n + 1)
    check(order .. ": it searched the event's activities", lastSearch(), "114:31")
    check(order .. ": our category", S("category"), 114)
    check(order .. ": our activities", table.concat(W.CheckedList(), ","), "31")
    check(order .. ": all levels", S("levelRangeOnly"), false)
    check(order .. ": the window waits for that search", W.Status(), "searching")
    check(order .. ": Blizzard's window closed", parent:IsShown(), false)
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    check(order .. ": its results are ours", W.Status(), "idle")
    -- Again while our window is open.
    M.state.time = M.state.time + 100
    n = searches()
    lfg.click(M.Fire, "LFG_LIST_SHOW_SEARCH", { 21 }, false)
    check(order .. ": open: exactly one search", searches(), n + 1)
    check(order .. ": open: its activities", lastSearch(), "2:21")
    check(order .. ": open: our category", S("category") .. ":" .. table.concat(W.CheckedList(), ","), "2:21")
    check(order .. ": open: searching", W.Status(), "searching")
    M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
end
M.fireFirst = nil
-- Without Blizzard's finder nobody searches: an event never searches.
local answers = B.Answers
B.Answers = function() return false end
local browseEvents = browse._events
browse._events = {}
W.Hide()
n = searches()
M.Fire("LFG_LIST_SHOW_SEARCH", { 31 }, false)   -- outside a click: must not even try
B.Answers, browse._events = answers, browseEvents
check("no Blizzard finder: ours opens", W.IsShown(), true)
check("no Blizzard finder: no search", searches(), n)
check("no Blizzard finder: no search tried", #lfg.blocked, 0)
check("no Blizzard finder: not waiting for one", W.Status() ~= "searching", true)
Settings.SetMany({ category = nil, levelRangeOnly = nil })
W.ResetChecked()
-- A close queued in combat does not close the comment editor opened later.
W.Hide()
M.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
M.state.combat = true
M.SecurePress(LFGVanilla_ToggleFrame, 1)
check("combat: a close waits", ns.PendingAfterCombat(), 1)
lfg.authenticated[2] = true
M.SecurePress(LFGVanilla_ToggleFrame, 1)      -- both closed by the key
lfg.click(ns.Listing.OpenCommentEditor, 2)
check("comment editor drops the waiting close", ns.PendingAfterCombat(), 0)
M.state.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
check("comment editor stays open after combat", parent:IsShown(), true)
lfg.authenticated[2] = nil
M.SecurePress(LFGVanilla_ToggleFrame, 1)
check("closed by the key", parent:IsShown(), false)
W.Hide()
nextSearch()
n = searches()
lfg.click(SlashCmdList["FOREVERGROUPFINDER"], "search")
check("/fgf search from chat searches (a key press)", searches(), n + 1)
nextSearch()
lfg.click(SlashCmdList["FOREVERGROUPFINDER"], "search")
check("/fgf search while open searches again", searches(), n + 2)
W.Hide()
Settings.Set("replaceBlizzard", false)
lfg.click(M.Fire, "LFG_LIST_SHOW_SEARCH", { 21 }, false)
check("show search off: ours stays closed", W.IsShown(), false)
Settings.SetMany({ replaceBlizzard = nil, category = nil, levelRangeOnly = nil })
W.ResetChecked()
check("no search was blocked", #lfg.blocked, 0)
LFGVanilla_ShowFrame, LFGVanilla_ToggleFrame = nil, nil
lfg.reset()

section("Solo names")
lfg.reset()
lfg.results[5] = { searchResultID = 5, activityIDs = { 1 }, leaderName = "Lacey", numMembers = 1, age = 3 }
lfg.members[5] = { { level = 20, classFilename = "WARRIOR" } }
local r5 = ns.Finder.Result(5)
check("solo: member without a name gets leaderName", r5.members[1].name, "Lacey")
lfg.results[6] = { searchResultID = 6, activityIDs = { 1 }, numMembers = 1, age = 3 }
lfg.members[6] = { { level = 20 } }
lfg.leaders = { [6] = { name = "Ilvea", level = 20, classFilename = "MAGE", areaName = "Stormwind City" } }
local r6 = ns.Finder.Result(6)
check("solo: name from the leader info", r6.leaderName, "Ilvea")
check("solo: member name from the leader info", r6.members[1].name, "Ilvea")
check("solo: class from the leader info", r6.members[1].classFile, "MAGE")
check("solo: area from the leader info", r6.members[1].area, "Stormwind City")
check("solo row shows the name", ns.Results.Build({ r6 }, { filters = {} }).players[1].leader, "Ilvea")
lfg.results[7] = { searchResultID = 7, activityIDs = { 1 }, numMembers = 1, age = 3 }
lfg.members[7] = {}
lfg.leaders = { [7] = { name = "Grim", level = 21, classFilename = "WARRIOR" } }
check("solo without member info: member from the leader info", ns.Finder.Result(7).members[1].name, "Grim")
lfg.results[8] = { searchResultID = 8, activityIDs = { 1 }, numMembers = 1, age = 3 }
lfg.members[8] = { { level = 20 } }
lfg.leaders = { [8] = { level = 20 } }
check("no name anywhere: unknown (nil)", ns.Results.Build({ ns.Finder.Result(8) }, { filters = {} }).players[1].leader, nil)
lfg.secret = true
lfg.leaders = { [6] = { name = "Ilvea" } }
check("secret leader name stays nil", ns.Finder.Result(6).leaderName, nil)
lfg.secret = false
lfg.leaders = nil
lfg.reset()

dofile("themes.lua")({ ns = ns, M = M, check = check, section = section })

section("Ratings")
do
local R, L = ns.Ratings, ns.L
ns.AccountDB().ratings = nil
check("key: own realm drops", R.Key("Anna-Testrealm"), "Anna")
check("key: realm with spaces", R.Key("Bob", "Other Realm"), "Bob-OtherRealm")
check("key: other realm kept", R.Key("Bob-OtherRealm"), "Bob-OtherRealm")
check("key: secret name", R.Key(M.Secret("Anna")), nil)
check("key: secret realm", R.Key("Anna", M.Secret("X")), nil)
check("unrated", R.Get("Anna"), nil)
check("unrated badge", R.Badge("Anna"), "")
check("no stars, no save", R.Set("Anna", 0, "x"), false)
check("six stars, no save", R.Set("Anna", 6, "x"), false)
check("save", R.Set("Anna-Testrealm", 4, "  good healer  "), true)
check("stored under the short name", R.Get("Anna").stars, 4)
check("note trimmed", R.Get("Anna").note, "good healer")
check("note capped", (function() R.Set("Long", 2, ("x"):rep(500)) return #R.Get("Long").note end)(), 200)
check("badge", R.Badge("Anna"):find("4$") ~= nil, true)
check("five stars drawn", select(2, R.Stars(3):gsub("|T", "")), 5)
check("menu text rated", R.MenuText("Anna"):find(L.RATING_MENU_RATED:sub(1, 5), 1, true) ~= nil, true)
check("menu text unrated", R.MenuText("Nobody"), L.RATING_MENU)
-- Who a unit or chat menu is about.
M.units.party1 = { "Anna", nil, true }
M.units.target = { "Wolf", nil, false }
M.units.party2 = { M.Secret("Anna"), nil, true }
check("menu: party member", R.MenuName({ unit = "party1" }), "Anna")
check("menu: no NPC", R.MenuName({ unit = "target" }), nil)
check("menu: no secret name", R.MenuName({ unit = "party2" }), nil)
check("menu: not yourself", R.MenuName({ unit = "player" }), nil)
check("menu: chat name with realm", R.MenuName({ name = "Kel-OtherRealm" }), "Kel-OtherRealm")
check("menu: chat name and server", R.MenuName({ name = "Kel", server = "Testrealm" }), "Kel")
for _, tag in ipairs({ "MENU_UNIT_PARTY", "MENU_UNIT_RAID_PLAYER", "MENU_UNIT_FRIEND", "MENU_UNIT_TARGET" }) do
    check("registered for " .. tag, M.menuMods[tag] ~= nil, true)
end
local unitMenu = MenuUtil.CreateContextMenu(nil, function(_, root) M.menuMods.MENU_UNIT_PARTY[1](nil, root, { unit = "party1" }) end)
local entry = unitMenu.items[3]
check("unit menu: our title", unitMenu.items[2].text, L.ADDON_NAME)
check("unit menu: rated entry", entry.text, R.MenuText("Anna"))
check("unit menu: comment as tooltip", entry.tooltip ~= nil, true)
local npcMenu = MenuUtil.CreateContextMenu(nil, function(_, root) R.ModifyMenu(nil, root, { unit = "target" }) end)
check("npc menu untouched", #npcMenu.items, 0)
do   -- a secret identity (dungeon) or the gamepad UI: unit menus stay untouched
    local function partyMenu(ctx)
        return #MenuUtil.CreateContextMenu(nil, function(_, root) R.ModifyMenu(nil, root, ctx) end).items
    end
    local secrets, inputUtil = C_Secrets, InputUtil
    C_Secrets = { ShouldUnitIdentityBeSecret = function() return true end }
    check("secret identity: unit menu untouched", partyMenu({ unit = "party1" }), 0)
    check("secret identity: chat menu keeps the entry", partyMenu({ name = "Kel" }) > 0, true)
    C_Secrets = { ShouldUnitIdentityBeSecret = function() return M.Secret(false) end }
    check("secret answer counts as secret", partyMenu({ unit = "party1" }), 0)
    C_Secrets = { ShouldUnitIdentityBeSecret = function() return false end }
    check("open identity: unit menu gets the entry", partyMenu({ unit = "party1" }) > 0, true)
    InputUtil = { IsGamepadUIEnabled = function() return true end }
    check("gamepad UI: no entry", partyMenu({ unit = "party1" }), 0)
    C_Secrets, InputUtil = secrets, inputUtil
end
-- The window.
M.MenuClick(entry)
local dlg = R.Frame()
check("window opens", dlg:IsShown(), true)
check("window holds the stars", dlg.stars, 4)
check("window holds the note", dlg.note:GetText(), "good healer")
check("remove shown when rated", dlg.remove:IsShown(), true)
click(dlg.starButtons[2])
dlg.note:SetText("late")
click(dlg.save)
check("window saves", R.Get("Anna").stars, 2)
check("window saves the note", R.Get("Anna").note, "late")
check("window closes", dlg:IsShown(), false)
R.Open("Neu")
check("new: no stars", dlg.stars, 0)
check("new: no remove", dlg.remove:IsShown(), false)
click(dlg.save)
check("save needs stars", R.Get("Neu"), nil)
R.Open("Anna")
click(dlg.remove)
check("remove", R.Get("Anna"), nil)
-- In the list: tooltip and detail lines.
R.Set("Grimnar", 5, "tank")
local tipText = {}
for _, line in ipairs(ns.Rows.TooltipLines({ leader = "Grimnar", kind = "GROUP", activityIDs = {}, members = {} })) do tipText[#tipText + 1] = line.text end
check("tooltip shows the rating", table.concat(tipText, "|"):find("tank", 1, true) ~= nil, true)
local detailText = {}
for _, line in ipairs(ns.Detail.Lines({ leader = "Grimnar", activityIDs = { 1 }, members = {} })) do detailText[#detailText + 1] = line.text or "" end
check("detail shows the rating", table.concat(detailText, "|"):find("tank", 1, true) ~= nil, true)
ns.AccountDB().ratings = nil
end

section("Source rules")
-- Listing.lua may name exactly one Blizzard thing: the global that shows the finder.
local function touchesBlizzardFinder(code, file)
    if file == "Listing.lua" then
        code = code:gsub("LFGVanilla_ShowFrame", "")
    elseif file == "Blizzard.lua" then
        -- The one read of Blizzard's window: is it shown?
        code = code:gsub('type%(LFGParentFrame%) == "table" and LFGParentFrame', "")
    end
    return code:find("LFGParentFrame", 1, true) or code:find("GroupFinder[%w_]*Frame") or code:find("LFGListing", 1, true)
end
check("lint: LFGVanilla_ShowFrame allowed in Listing.lua", touchesBlizzardFinder("LFGVanilla_ShowFrame(1)", "Listing.lua"), nil)
check("lint: LFGListingComment caught everywhere", touchesBlizzardFinder("LFGListingComment.EditBox", "Listing.lua") ~= nil, true)
check("lint: other LFGListing frames caught in Listing.lua", touchesBlizzardFinder("LFGListingFrame:Hide()", "Listing.lua") ~= nil, true)
check("lint: LFGParentFrame caught in Listing.lua", touchesBlizzardFinder("LFGParentFrame:Hide()", "Listing.lua") ~= nil, true)
check("lint: the IsShown read allowed in Blizzard.lua", touchesBlizzardFinder('return type(LFGParentFrame) == "table" and LFGParentFrame:IsShown() == true', "Blizzard.lua"), nil)
check("lint: other LFGParentFrame use caught in Blizzard.lua", touchesBlizzardFinder("LFGParentFrame:SetAlpha(0)", "Blizzard.lua") ~= nil, true)
check("lint: IsShown read caught elsewhere", touchesBlizzardFinder('type(LFGParentFrame) == "table" and LFGParentFrame:IsShown()', "Window.lua") ~= nil, true)
-- Blizzard.lua hooks by global name only (Blizzard.HOOKED, checked above).
local function strayHooks(code, file)
    if file == "Blizzard.lua" then code = code:gsub("hooksecurefunc%(name, function", "") end
    return code:find("hooksecurefunc")
end
check("lint: the named hook allowed in Blizzard.lua", strayHooks("hooksecurefunc(name, function(tab) end)", "Blizzard.lua"), nil)
check("lint: a method hook caught in Blizzard.lua", strayHooks("hooksecurefunc(LFGParentFrame, \"Show\", f)", "Blizzard.lua") ~= nil, true)
check("lint: a hook caught elsewhere", strayHooks("hooksecurefunc(name, function() end)", "Window.lua") ~= nil, true)
check("Listing.lua never calls SetText directly", (read("Listing.lua"):gsub("%-%-[^\n]*", "")):find("[:%.]SetText%s*%(") , nil)
for _, f in ipairs(tocFiles()) do
    local code = read(f):gsub("%-%-%[%[.-%]%]", ""):gsub("%-%-[^\n]*", "")
    check("only Finder.lua calls C_LFGList (" .. f .. ")", f == "Finder.lua" or code:find("C_LFGList", 1, true) == nil, true)
    check("no CVar write in " .. f, code:find("SetCVar", 1, true), nil)
    check("no combat log event in " .. f, code:find("COMBAT_LOG_EVENT_UNFILTERED", 1, true), nil)
    check("no hooksecurefunc call in " .. f, strayHooks(code, f), nil)
    -- The one allowed call closes the Settings panel before our options open.
    local rest = code
    if f == "Options/Panel.lua" then rest = rest:gsub("HideUIPanel and SettingsPanel", ""):gsub("pcall%(HideUIPanel, SettingsPanel%)", "") end
    check("no HideUIPanel in " .. f, rest:find("HideUIPanel", 1, true), nil)
    check("no SetParent in " .. f, rest:find("SetParent", 1, true), nil)
    check("no LFG or GroupFinder frame touched in " .. f, touchesBlizzardFinder(rest, f), nil)
    check("no loadstring in " .. f, code:find("loadstring", 1, true), nil)
end

section("Secret lint")
-- A cheap static check, because the mock cannot catch it: on the client even
-- `secret == nil`, `secret ~= nil`, `not secret`, `secret and/or x` and
-- `if secret then` raise, while Lua 5.1 has no __eq across types and lets
-- them pass here. Every line that tests one of the field names below in one
-- of those ways must, on the same line, either check issecret( / issecretvalue( / present( /
-- Present( first, or say why the value is plain with a "-- plain: ..."
-- comment. Keep the list in step with what C_LFGList's GetSearchResultInfo /
-- LeaderInfo / PlayerInfo / GetActiveEntryInfo can hand out in secret
-- (Finder.lua converts them once; nothing else may test them).
local SECRET_FIELDS = {
    "name", "comment", "leaderName", "voiceChat", "numMembers", "age", "level", "class", "classFilename",
    "areaName", "guid", "activityIDs", "activityID", "role", "isLeader", "playerName", "fullName",
    "requiredItemLevel", "itemLevel", "autoAccept", "isDelisted", "hasSelf", "searchResultID", "id", "title",
    "value", "timestamp", "playstyle", "generalPlaystyle",
}
-- Every file the TOC loads except the strings.
local LINT_FILES = {}
for _, f in ipairs(tocFiles()) do
    if not f:match("^Locales/") then LINT_FILES[#LINT_FILES + 1] = f end
end
local function lintLine(line)
    if line:find("%-%- plain:") then return nil end
    local code = line:gsub("%-%-.*$", "")
    if code:find("issecret(", 1, true) or code:find("issecretvalue(", 1, true) or code:find("present(", 1, true) or code:find("Present(", 1, true) then return nil end
    for _, field in ipairs(SECRET_FIELDS) do
        local w = "%f[%w_]" .. field .. "%f[^%w_]"
        for _, pat in ipairs({ w .. "%s*[=~]=%s*nil", "nil%s*[=~]=%s*[%w_%.]*" .. w, w .. "%s+or%f[^%w_]",
            w .. "%s+and%f[^%w_]", "not%s+[%w_%.]*" .. w, "if%s+[%w_%.]*" .. w .. "%s+then" }) do
            if code:find(pat) then return field end
        end
    end
end
check("lint: == nil caught", lintLine("        if comment == nil then comment = \"\" end"), "comment")
check("lint: ~= nil caught", lintLine("    if info.leaderName ~= nil then x() end"), "leaderName")
check("lint: or caught", lintLine("    local n = info.name or \"?\""), "name")
check("lint: truthiness caught", lintLine("    if info.areaName then return 1 end"), "areaName")
check("lint: not caught", lintLine("    if not r.numMembers then return end"), "numMembers")
check("lint: guarded line passes", lintLine("    if not issecretvalue(comment) and comment == nil then comment = 1 end"), nil)
check("lint: plain note passes", lintLine("    if line.title then   -- plain: a flag"), nil)
check("lint: other names pass", lintLine("    if names == nil or titles then end"), nil)
for _, f in ipairs(LINT_FILES) do
    local n = 0
    for line in io.lines(ROOT .. "/" .. f) do
        n = n + 1
        local hit = lintLine(line)
        if hit then check(("secret lint %s:%d (%s)"):format(f, n, hit), line, "explicit issecret or -- plain:") end
    end
end


section("Announcement")
;(function()   -- a function: the main chunk is at its 200 locals
    local News, Themes = ns.News, ns.Themes
    local before = Themes.Current()
    local function shown()
        local n = 0
        for _, popup in ipairs(M.popups) do
            if popup.which == "FOREVERGROUPFINDER_NEWS" then n = n + 1 end
        end
        return n
    end
    local function loadingDone()
        M.Fire("LOADING_SCREEN_DISABLED")
        M.RunTimers()
    end
    check("fresh install: told", ns.freshInstall, true)
    check("fresh install: recorded", ForeverGroupFinderProfiles.newsSeen, News.VERSION)
    loadingDone()
    check("fresh install: nothing shown", shown(), 0)
    Themes.Switch("CLASSIC")
    ForeverGroupFinderProfiles.newsSeen = nil   -- an update: saved settings, not yet told
    M.state.combat = true
    loadingDone()
    check("update, in combat: waits", shown(), 0)
    check("update, in combat: not recorded", ForeverGroupFinderProfiles.newsSeen, nil)
    M.state.combat = false
    M.Fire("PLAYER_REGEN_ENABLED")
    check("update: shown after combat", shown(), 1)
    local popup = M.popups[#M.popups]
    check("update: names the addon", popup.text:find(ns.L.ADDON_NAME, 1, true), 1)
    check("update: try button", popup.button1, ns.L.NEWS_TRY)
    check("update: recorded", ForeverGroupFinderProfiles.newsSeen, News.VERSION)
    loadingDone()
    check("only once", shown(), 1)
    local dialog = StaticPopupDialogs.FOREVERGROUPFINDER_NEWS
    check("close: no handler that switches", dialog.OnCancel, nil)
    check("close: theme unchanged", Themes.Current(), "CLASSIC")
    dialog.OnAccept()
    check("try it: Classic 2.0", Themes.Current(), "CLASSIC2")
    Themes.Switch("CLASSIC")
    local opened = 0
    _G.ForeverThemesHub = { Follows = function(folder) return folder == ADDON end,
        OpenOptions = function() opened = opened + 1 end }
    dialog.OnAccept()
    check("try it, following the hub: hub opens", opened, 1)
    check("try it, following the hub: own theme kept", Themes.Current(), "CLASSIC")
    _G.ForeverThemesHub = nil
    ForeverGroupFinderProfiles.newsSeen = "old"
    M.popupBlocked = true
    loadingDone()
    check("blocked popup: not recorded", ForeverGroupFinderProfiles.newsSeen, "old")
    M.popupBlocked = nil
    loadingDone()
    check("blocked popup: shown next time", shown(), 2)
    for code, strings in pairs(ns.Locales) do
        check(code .. ": news text", type(strings.NEWS_TEXT) == "string" and strings.NEWS_TEXT:find("%", 1, true) == nil, true)
        check(code .. ": try label", type(strings.NEWS_TRY), "string")
    end
    check("German without sharp s", (ns.Locales.deDE.NEWS_TEXT .. ns.Locales.deDE.NEWS_TRY):find("\195\159"), nil)
    Themes.Switch(before)
end)()

section("Embedded LibForeverThemes")
-- The copy in Libs/ is the library's own (ForeverThemes, tools/sync there):
-- checked when that repository sits next to this one (not in CI).
do
local LIBREPO = ROOT .. "/../ForeverThemes"
if io.open(LIBREPO .. "/LibForeverThemes.lua") then
    local diff = io.popen("diff -rq '" .. LIBREPO .. "/LibForeverThemes.lua' '" .. ROOT
        .. "/Libs/LibForeverThemes/LibForeverThemes.lua' && diff -rq '" .. LIBREPO .. "/Media' '" .. ROOT
        .. "/Libs/LibForeverThemes/Media' 2>&1"):read("*a")
    check("copy equals ForeverThemes (run its tools/sync)", diff, "")
else
    print("  (skipped: ForeverThemes not next to this addon)")
end
end
check("library loaded from our copy", LibForeverThemes.FOLDER, ADDON)

section("No accidental globals")
local allowed = { SLASH_FOREVERGROUPFINDER1 = true, SLASH_FOREVERGROUPFINDER2 = true, ForeverGroupFinderProfiles = true,
    ForeverGroupFinderChar = true, ForeverGroupFinder_OnAddonCompartmentClick = true,
    ForeverGroupFinder_OnAddonCompartmentEnter = true, ForeverGroupFinder_OnAddonCompartmentLeave = true }
for _, f in ipairs(tocFiles()) do
    local listing = io.popen("luac5.1 -l -p '" .. ROOT .. "/" .. f .. "' 2>/dev/null"):read("*a")
    for name in listing:gmatch("SETGLOBAL%s+%d+%s+[%-%d]*%s*; ([%w_]+)") do
        check(f .. " sets global " .. name, allowed[name] or false, true)
    end
end

print(("%d passed, %d failed"):format(pass, fail))
os.exit(fail == 0 and 0 or 1)
