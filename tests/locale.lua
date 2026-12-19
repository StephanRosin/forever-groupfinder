return function(t)
    local ns, check, section = t.ns, t.check, t.section
    local Settings = ns.Settings
    local tocFiles, read = t.tocFiles, t.read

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

    section("Languages")
    local base = ns.Locales.enUS
    local function signature(text)
        local slots = {}
        for slot in text:gmatch("%%[ds]") do slots[#slots + 1] = slot end
        return table.concat(slots)
    end
    local placeholders, tokens = {}, {}
    for key, value in pairs(base) do
        placeholders[key] = signature(value)
        for token in value:gmatch("{%w+}") do
            tokens[key] = tokens[key] or {}
            table.insert(tokens[key], token)
        end
    end

    local leftovers = { "Combat Meter", "/fcm", "Quest Log", "/fql" }
    local umlauts = { "oess", "oesch", "oehe", "aende", "ueber", "fuer", "Rueck", "schliess" }
    local languages = 0
    for code, strings in pairs(ns.Locales) do
        languages = languages + 1
        check(code .. " addon name", strings.ADDON_NAME, "Forever Group Finder")
        local errors = {}
        local function issue(key, reason)
            errors[#errors + 1] = code .. "." .. key .. ": " .. reason
        end
        if strings ~= base then
            for key in pairs(base) do
                if strings[key] == nil then issue(key, "missing") end
            end
        end
        for key, value in pairs(strings) do
            if not base[key] then issue(key, "unknown key") end
            if value == "" then issue(key, "empty") end
            if strings ~= base and base[key] then
                if signature(value) ~= placeholders[key] then issue(key, "expected " .. placeholders[key]) end
                for _, token in ipairs(tokens[key] or {}) do
                    if not value:find(token, 1, true) then issue(key, "missing " .. token) end
                end
            end
            for _, word in ipairs(leftovers) do
                if value:find(word, 1, true) then issue(key, "unrelated addon: " .. word) end
            end
            if code == "deDE" then
                for _, word in ipairs(umlauts) do
                    if value:find(word, 1, true) then issue(key, "umlaut workaround: " .. word) end
                end
            end
        end
        t.noIssues(code .. " translations", errors)
    end
    check("four languages", languages, 4)
    check("language choices", #ns.Locale.CHOICES, 4)
    for _, choice in ipairs(ns.Locale.CHOICES) do check("choice " .. choice.value, ns.Locales[choice.value] ~= nil, true) end

    -- Validate each referenced label once, retaining the first source file.
    local references, missing = {}, {}
    local prefixes = { OPT = true, PAGE = true, STYLE = true, TIP = true, MSG = true }
    local labels = 0
    for _, file in ipairs(tocFiles()) do
        if not file:match("^Locales/") then
            local src = read(file)
            for key in src:gmatch("L%.([A-Z][A-Z0-9_]+)") do references[key] = references[key] or file end
            for key in src:gmatch('"([A-Z]+_[A-Z0-9_]+)"') do
                if prefixes[key:match("^(%u+)_")] then
                    references[key] = references[key] or file
                    labels = labels + 1
                end
            end
        end
    end
    check("label keys are found in the code", labels > 10, true)
    for _, name in ipairs(Settings.TEXT_STYLES) do references["STYLE_" .. name:upper()] = "Settings.lua" end
    for key, file in pairs(references) do
        if not base[key] then missing[#missing + 1] = file .. ": unknown L." .. key end
    end
    t.noIssues("translation references", missing)
end
