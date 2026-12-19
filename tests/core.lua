return function(t)
    local ns, M, check, section = t.ns, t.M, t.check, t.section
    local Settings = ns.Settings
    local ROOT, ADDON, tocFiles, tocLines = t.root, t.addon, t.tocFiles, t.tocLines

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

    section("Announcement")
    do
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
    end

    section("Test selection")
    local selectChanges = dofile("changed.lua")
    local function chosen(paths)
        local seen = {}
        selectChanges(paths, function(name) seen[name] = true end, { "core", "fieldbook", "finder" })
        local names = {}
        for name in pairs(seen) do names[#names + 1] = name end
        table.sort(names)
        return table.concat(names, ",")
    end
    check("documentation only", chosen({ "README.md", "docs/help.txt" }), "")
    check("select a test file", chosen({ "tests/fieldbook.lua" }), "fieldbook")
    check("combine source and test changes", chosen({ "Locales/frFR.lua", "tests/finder.lua" }), "finder,locale")
    check("fieldbook includes large searches", chosen({ "Fieldbook.lua" }), "fieldbook,large-list,layouts,lint,locale")
    check("unmapped file needs everything", chosen({ "NewModule.lua" }), "core,fieldbook,finder")
end
