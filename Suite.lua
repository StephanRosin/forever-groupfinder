local ADDON, ns = ...

-- This character's settings as one table, out and in again, for the suite
-- addon Forever UI, which knows us by this global. Our own storage stays
-- where it is; without the suite nothing here runs. Tested against the
-- suite: ForeverUI/tests/stories.lua.
local api = {}
_G[ADDON] = api

-- Raised when the table's shape changes.
local FORMAT = 1

function api.SuiteProfile() return ns.ActiveProfile() end

-- "NEW": this account had no settings of ours before this login.
function api.SettingsState() return ns.freshInstall and "NEW" or "EXISTING" end

-- Copies: the active profile with its themes' settings. The name is there to read only.
function api.ExportSettings()
    return CopyTable({ format = FORMAT, profileName = ns.ActiveProfile(), profile = ns.DB() })
end

-- Exported settings onto this character at once, as the profile `name`: no
-- other profile is written, one that exists only with replace. true, or nil
-- and why not, with nothing changed.
function api.ApplySettings(data, name, replace)
    if type(data) ~= "table" or data.format ~= FORMAT or type(data.profile) ~= "table" then
        return nil, "FORMAT"
    end
    if InCombatLockdown() then return nil, "COMBAT" end
    return ns.PutProfile(name, data.profile, replace)
end

-- Docking in the suite. The window can be docked while it is closed.
function api.DockList() return { 1 } end

function api.DockFrame()
    local frame = ns.Window.Prepare()
    return frame, 0, frame:GetWidth(), frame:GetWidth()
end

function api.DockPlace(_, right, top)
    if InCombatLockdown() then return end
    local frame = ns.Window.Prepare()
    ns.Settings.SetMany({ point = "TOP", relPoint = "TOP",
        x = right - (frame:GetWidth() * frame:GetScale() + UIParent:GetWidth()) / 2, y = top - UIParent:GetHeight() })
    -- Settings reach an open window by themselves.
    if not ns.Window.IsShown() then ns.Window.Refresh() end
end
