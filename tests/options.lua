return function(t)
    local ns, M, check, section = t.ns, t.M, t.check, t.section
    local S, Settings = ns.Settings.Get, ns.Settings
    local Locale = ns.Locale

    section("Options window")
    ns.Options.Open()
    check("window shown", ns.Options.IsShown(), true)
    local rowFor = t.rowFor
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
    local itemFor = t.itemFor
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
end
