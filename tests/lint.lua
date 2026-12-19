return function(t)
    local check, section = t.check, t.section
    local ROOT, ADDON, tocFiles, read = t.root, t.addon, t.tocFiles, t.read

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
    local violations = {}
    local function report(file, rule, hit)
        if hit then violations[#violations + 1] = file .. ": " .. rule end
    end
    for _, f in ipairs(tocFiles()) do
        local code = read(f):gsub("%-%-%[%[.-%]%]", ""):gsub("%-%-[^\n]*", "")
        report(f, "only Finder.lua may call C_LFGList", f ~= "Finder.lua" and code:find("C_LFGList", 1, true))
        report(f, "CVar write", code:find("SetCVar", 1, true))
        report(f, "combat log event", code:find("COMBAT_LOG_EVENT_UNFILTERED", 1, true))
        report(f, "hooksecurefunc call", strayHooks(code, f))
        -- The one allowed call closes the Settings panel before our options open.
        if f == "Options/Panel.lua" then code = code:gsub("HideUIPanel and SettingsPanel", ""):gsub("pcall%(HideUIPanel, SettingsPanel%)", "") end
        report(f, "HideUIPanel", code:find("HideUIPanel", 1, true))
        report(f, "SetParent", code:find("SetParent", 1, true))
        report(f, "LFG or GroupFinder frame touched", touchesBlizzardFinder(code, f))
        report(f, "loadstring", code:find("loadstring", 1, true))
    end
    t.noIssues("source rules", violations)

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
    -- Build the patterns once and only test fields actually present on the line.
    local patterns = {}
    for _, field in ipairs(SECRET_FIELDS) do
        local w = "%f[%w_]" .. field .. "%f[^%w_]"
        patterns[field] = { w .. "%s*[=~]=%s*nil", "nil%s*[=~]=%s*[%w_%.]*" .. w, w .. "%s+or%f[^%w_]",
            w .. "%s+and%f[^%w_]", "not%s+[%w_%.]*" .. w, "if%s+[%w_%.]*" .. w .. "%s+then" }
    end
    local function lintLine(line)
        if line:find("-- plain:", 1, true) then return nil end
        local code = line:gsub("%-%-.*$", "")
        if code:find("issecret(", 1, true) or code:find("issecretvalue(", 1, true) or code:find("present(", 1, true) or code:find("Present(", 1, true) then return nil end
        for field in code:gmatch("[%w_]+") do
            local tests = patterns[field]
            if tests then
                for _, pat in ipairs(tests) do
                    if code:find(pat) then return field end
                end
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
    local unsafe = {}
    for _, f in ipairs(LINT_FILES) do
        local n = 0
        for line in io.lines(ROOT .. "/" .. f) do
            n = n + 1
            local hit = lintLine(line)
            if hit then unsafe[#unsafe + 1] = ("%s:%d (%s) %s"):format(f, n, hit, line) end
        end
    end

    t.noIssues("secret fields need a guard or -- plain:", unsafe)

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
end
