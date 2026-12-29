--[[---------------------------------------------------------------------------
Profiles.lua -- named profiles: position, size, look and behaviour of
the finder window.

Split like AceDB and Details! do it:

    ForeverGroupFinderProfiles   account wide   the profiles themselves
    ForeverGroupFinderChar       per character  which profile is active

A character stores only the NAME of its profile, so two characters can share
one profile: they point to the same entry, not to a copy.
-----------------------------------------------------------------------------]]

local ADDON, ns = ...
local L = ns.L

-- Every character starts on this one.
local DEFAULT = "Default"
ns.DEFAULT_PROFILE = DEFAULT

local ready = false

-- Deep copy. Profiles must not share sub tables, or a change to one would
-- silently change the profile it was copied from.
local function Copy(t)
    if type(t) ~= "table" then return t end
    local new = {}
    for k, v in pairs(t) do new[k] = Copy(v) end
    return new
end

local function Init()
    if ready then return end
    ready = true

    -- Nothing saved before this login: a fresh install (News.lua).
    ns.freshInstall = ForeverGroupFinderProfiles == nil
    ForeverGroupFinderProfiles = ForeverGroupFinderProfiles or {}
    ForeverGroupFinderProfiles.profiles = ForeverGroupFinderProfiles.profiles or {}
    ForeverGroupFinderChar = ForeverGroupFinderChar or {}

    local profiles, char = ForeverGroupFinderProfiles.profiles, ForeverGroupFinderChar
    if not char.active then
        char.active = DEFAULT
    end
    -- A new character, or its profile was deleted on another character:
    -- start from an empty profile (the defaults) rather than from nothing.
    if not profiles[char.active] then
        profiles[char.active] = {}
    end
end

-- The active profile's settings. Initialised lazily, so it does not matter
-- who asks first.
function ns.DB()
    Init()
    return ForeverGroupFinderProfiles.profiles[ForeverGroupFinderChar.active]
end

-- Account wide values outside the profiles (the language).
function ns.AccountDB()
    Init()
    return ForeverGroupFinderProfiles
end

function ns.ActiveProfile()
    Init()
    return ForeverGroupFinderChar.active
end

-- Every profile's name, sorted.
function ns.ProfileList()
    Init()
    local list = {}
    for name in pairs(ForeverGroupFinderProfiles.profiles) do list[#list + 1] = name end
    table.sort(list)
    return list
end

-- A switch, copy or fallback replaced the theme: a hub that sets ours puts
-- its own back.
local function applyLook()
    if ns.Themes then ns.Themes.Upgrade() end
    if ns.Settings then ns.Settings.Changed(nil) end
    LibForeverThemes.HubSync()
end

-- Switches to a profile. A name that does not exist yet is created from the
-- CURRENT settings, so "save as" is the same operation.
function ns.SwitchProfile(name)
    if type(name) ~= "string" or name == "" then return false end
    Init()
    if not ForeverGroupFinderProfiles.profiles[name] then
        ForeverGroupFinderProfiles.profiles[name] = Copy(ns.DB())
    end
    ForeverGroupFinderChar.active = name
    applyLook()
    return true
end

-- settings as the profile `name`, and onto it (Suite.lua). A name in use is
-- refused unless replace says it is the caller's own.
function ns.PutProfile(name, settings, replace)
    Init()
    local profiles = ForeverGroupFinderProfiles.profiles
    if profiles[name] and not replace then return nil, "TAKEN" end
    profiles[name] = Copy(settings)
    ForeverGroupFinderChar.active = name
    applyLook()
    return true
end

-- Copies another profile into the active one; you stay on your own profile.
function ns.CopyProfileFrom(name)
    Init()
    local source = ForeverGroupFinderProfiles.profiles[name]
    if not source or name == ForeverGroupFinderChar.active then return false end
    ForeverGroupFinderProfiles.profiles[ForeverGroupFinderChar.active] = Copy(source)
    applyLook()
    return true
end

-- Deletes a profile. If it was the active one, the character falls back to
-- the default profile instead of pointing to nothing.
function ns.DeleteProfile(name)
    Init()
    local profiles = ForeverGroupFinderProfiles.profiles
    if not profiles[name] then return false end
    local wasActive = (ForeverGroupFinderChar.active == name)
    profiles[name] = nil
    if wasActive then
        profiles[DEFAULT] = profiles[DEFAULT] or {}
        ForeverGroupFinderChar.active = DEFAULT
        applyLook()
    end
    return true
end

-- ---------------------------------------------------------------------------
-- The dialogs behind the two profile buttons in the options. Written after
-- Blizzard's own dialogs: `hasEditBox = 1` and `dialog:GetEditBox()`. Their
-- text is set when they open, so it follows the chosen language.
-- ---------------------------------------------------------------------------
-- The options window (Options/Window.lua) sets ns.RefreshOptions.
local function refreshOptions()
    if ns.RefreshOptions then pcall(ns.RefreshOptions) end
end

local function saveAs(name)
    if name and name ~= "" then   -- plain: a typed profile name
        ns.SwitchProfile(name)
        refreshOptions()
    end
end

if StaticPopupDialogs then
    StaticPopupDialogs["FOREVERGROUPFINDER_PROFILE_NEW"] = {
        text = "",
        button1 = SAVE or "Save",
        button2 = CANCEL or "Cancel",
        hasEditBox = 1,
        maxLetters = 40,
        OnAccept = function(dialog)
            local box = dialog.GetEditBox and dialog:GetEditBox()
            saveAs(box and box:GetText())
        end,
        EditBoxOnEnterPressed = function(editBox)
            saveAs(editBox:GetText())
            editBox:GetParent():Hide()
        end,
        EditBoxOnEscapePressed = function(editBox) editBox:GetParent():Hide() end,
        timeout = 0, whileDead = true, hideOnEscape = true, exclusive = true,
    }

    StaticPopupDialogs["FOREVERGROUPFINDER_PROFILE_DELETE"] = {
        text = "",
        button1 = DELETE or "Delete",
        button2 = CANCEL or "Cancel",
        OnAccept = function(_, name)
            ns.DeleteProfile(name)
            refreshOptions()
        end,
        timeout = 0, whileDead = true, hideOnEscape = true, exclusive = true,
    }
end

function ns.AskProfileName()
    if not StaticPopup_Show then return end
    StaticPopupDialogs["FOREVERGROUPFINDER_PROFILE_NEW"].text = L.POPUP_PROFILE_NAME
    StaticPopup_Show("FOREVERGROUPFINDER_PROFILE_NEW")
end

function ns.AskDeleteProfile()
    local name = ns.ActiveProfile()
    -- The last profile stays, or the character would have none.
    if #ns.ProfileList() <= 1 then
        if DEFAULT_CHAT_FRAME then
            DEFAULT_CHAT_FRAME:AddMessage("|cffffd100" .. L.ADDON_NAME .. ":|r " .. L.MSG_LAST_PROFILE)
        end
        return
    end
    if not StaticPopup_Show then return end
    StaticPopupDialogs["FOREVERGROUPFINDER_PROFILE_DELETE"].text = L.POPUP_PROFILE_DELETE
    StaticPopup_Show("FOREVERGROUPFINDER_PROFILE_DELETE", name, nil, name)
end
