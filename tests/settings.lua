return function(t)
    local ns, M, check, section = t.ns, t.M, t.check, t.section
    local S, Settings = ns.Settings.Get, ns.Settings

    section("Shipped defaults")
    check("new account starts in Fieldbook", ns.Layouts.Current(), "FIELDBOOK")
    local D = Settings.DEFAULTS
    local EXPECTED = {
        replaceBlizzard = true, minimapShow = false, minimapAngle = 215, compartment = true,
        point = "CENTER", relPoint = "CENTER", x = 0, y = 40, width = 720, height = 460,
        scale = 104, locked = false, sideWidth = 190,
        layout = "FIELDBOOK", detailsWidth = 994, detailsHeight = 574, bookWidth = 1000, bookHeight = 640,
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
        section("Fieldbook rollout")
        local account = ns.AccountDB()
        local other = {
            layout = "DETAILS", classIconSize = 15, bookWidth = 1040,
            themeSets = { CLASSIC = { layout = "SIDEBAR" }, PITWALL = { layout = "DETAILS", bookHeight = 620 } },
        }
        ns.freshInstall = false
        account.fieldbookDefaultApplied = nil
        account.profiles.Other = other
        ns.DB().layout = "SIDEBAR"
        M.Fire("PLAYER_LOGIN")
        check("active profile starts in Fieldbook", ns.Layouts.Current(), "FIELDBOOK")
        check("inactive profile uses default", other.layout, nil)
        check("stored sidebar cleared", other.themeSets.CLASSIC.layout, nil)
        check("stored details cleared", other.themeSets.PITWALL.layout, nil)
        check("keep custom width", other.bookWidth, 1040)
        check("keep theme height", other.themeSets.PITWALL.bookHeight, 620)
        check("do not repeat the icon migration", other.classIconSize, 15)

        other.themeSets.CLASSIC.layout = "SIDEBAR"
        for _, choice in ipairs({ "DETAILS", "SIDEBAR", "FIELDBOOK" }) do
            Settings.Set("layout", choice)
            M.Fire("PLAYER_LOGIN")
            check("login preserves chosen layout " .. choice, ns.Layouts.Current(), choice)
        end
        check("later theme choice survives login", other.themeSets.CLASSIC.layout, "SIDEBAR")
    end
end
