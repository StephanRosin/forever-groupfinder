local ADDON, ns = ...
local L = ns.L
local Lib = LibForeverThemes

-- The announcement of a new theme: once per account, the standard popup, a
-- moment after the loading screen and out of combat. VERSION is a fixed key,
-- not the addon's version: a new announcement gets a new key.
local News = {}
ns.News = News

News.VERSION = "classic2"
News.THEME = "CLASSIC2"
local SHOW_DELAY = 3    -- seconds: UIParent showing after the loading screen closes open windows
local DIALOG = "FOREVERGROUPFINDER_NEWS"

-- "Try it": the same as the theme choice in our options; while the hub
-- sets our theme, its window is the place (as our options' button does).
function News.Try()
    if Lib.Follows(ADDON) then
        Lib.Hub().OpenOptions()
        return
    end
    local ok, why = ns.Themes.Switch(News.THEME)
    if not ok then ns.Print(L[("MSG_THEME_%s"):format(why)]) end
end

StaticPopupDialogs[DIALOG] = {
    text = "",
    button1 = "",
    button2 = CLOSE or OKAY or "OK",
    OnAccept = function() News.Try() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

function News.Due()
    return ns.AccountDB().newsSeen ~= News.VERSION
end

local pending = false

local function show()
    pending = false
    if not News.Due() then return end
    local dialog = StaticPopupDialogs[DIALOG]
    dialog.text = ("%s\n\n%s"):format(L.ADDON_NAME, L.NEWS_TEXT)
    dialog.button1 = L.NEWS_TRY
    -- Recorded only if it really showed, or it could never be seen.
    if StaticPopup_Show(DIALOG) then ns.AccountDB().newsSeen = News.VERSION end
end

-- A new player has nothing to be told what changed: Profiles' first setup
-- (ADDON_LOADED, through the language) tells a fresh install.
ns.On("PLAYER_LOGIN", function()
    if ns.freshInstall then ns.AccountDB().newsSeen = News.VERSION end
end)

ns.On("LOADING_SCREEN_DISABLED", function()
    if pending or not News.Due() then return end
    pending = true
    C_Timer.After(SHOW_DELAY, function() ns.AfterCombat("news", show) end)
end)
