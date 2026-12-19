return function(t)
    t.window()
    local ns, M, check = t.ns, t.M, t.check
    local S, Settings = ns.Settings.Get, ns.Settings
    local W, Side, LP = ns.Window, ns.Side, ns.ListingPanel
    local lfg, click, searches = M.lfg, t.click, t.searches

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
    local visible = t.visible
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

    t.populate()
    local Locale = ns.Locale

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
end
