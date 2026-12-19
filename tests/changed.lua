-- Fast local feedback only. Anything without a narrow mapping (e.g.
-- Controls, Settings, Window, the TOC or the runner) needs the full suite.
local affected = {
    Abbrev = "activities rows players",
    Activities = "activities window layouts fieldbook recruitment",
    Blizzard = "blizzard",
    Column = "layouts fieldbook recruitment",
    Commands = "options blizzard layouts",
    Detail = "rows layouts fieldbook recruitment undo",
    Fieldbook = "fieldbook layouts large-list",
    Finder = "finder activities results listing window blizzard recruitment large-list",
    Header = "layouts window options",
    Layouts = "window layouts listing-ui fieldbook recruitment large-list",
    Listing = "listing listing-ui fieldbook recruitment",
    ListingPanel = "listing listing-ui layouts fieldbook recruitment",
    Memory = "results rows undo recruitment",
    Menu = "rows ratings fieldbook recruitment undo",
    News = "core themes",
    Playstyle = "listing listing-ui fieldbook results",
    Profiles = "settings options themes",
    Ratings = "ratings rows results recruitment fieldbook",
    Results = "results rows players layouts recruitment large-list fieldbook",
    Roles = "listing listing-ui recruitment fieldbook rows results",
    Rows = "rows players layouts recruitment fieldbook large-list",
    Share = "settings options layouts results",
    Side = "window layouts fieldbook activities",
    ThemeArt = "themes layouts fieldbook",
    Themes = "themes settings layouts fieldbook",
    Undo = "undo rows",
}

return function(paths, selectGroup, groups)
    local function all()
        for _, name in ipairs(groups) do selectGroup(name) end
    end
    local function include(names)
        for name in names:gmatch("%S+") do selectGroup(name) end
    end
    local tests = {}
    for _, name in ipairs(groups) do tests["tests/" .. name .. ".lua"] = name end
    for _, path in ipairs(paths) do
        local module = path:match("^([%w]+)%.lua$")
        if tests[path] then
            selectGroup(tests[path])
        elseif path:match("^Locales/[^/]+%.lua$") then
            include("locale")
        elseif path:match("^Options/[^/]+%.lua$") then
            include("options layouts undo themes locale lint")
        elseif affected[module] then
            include(affected[module])
            include("locale lint")
        elseif path ~= "" and not path:match("%.md$") and not path:match("^docs/") then
            return all()
        end
    end
end
