-- Lua 5.1. Each group loads the addon in its own mock client so that test
-- order, open windows and saved settings cannot affect another group.
local ROOT = ADDONDIR or os.getenv("ADDONDIR") or ".."
local ADDON = "ForeverGroupFinder"
local groups = {
    "core", "settings", "options", "locale", "finder", "activities", "results", "listing",
    "window", "rows", "players", "listing-ui", "layouts", "undo",
    "recruitment", "fieldbook", "large-list", "blizzard", "themes", "ratings", "lint",
}
local selected, known = {}, {}
for _, name in ipairs(groups) do known[name] = true end
local function selectGroup(name)
    if not known[name] then
        io.stderr:write("Unknown test group: ", name, ". See tests/run --list\n")
        os.exit(2)
    end
    selected[name] = true
end

if #arg == 1 and arg[1] == "--list" then print(table.concat(groups, "\n")); return end
if #arg == 1 and (arg[1] == "--help" or arg[1] == "-h") then
    print("tests/run [--all | --list | --changed [base] | group ...]")
    return
end
if #arg == 0 or (#arg == 1 and arg[1] == "--all") then
    selected = known
elseif arg[1] == "--files" then
    table.remove(arg, 1)
    dofile("changed.lua")(arg, selectGroup, groups)
    if not next(selected) then print("No relevant changes."); return end
else
    for _, name in ipairs(arg) do selectGroup(name) end
end

local lines, files = {}, {}
for line in io.lines(ROOT .. "/" .. ADDON .. ".toc") do
    line = line:gsub("\r", "")
    lines[#lines + 1] = line
    if line ~= "" and not line:match("^#") then files[#files + 1] = line:gsub("\\", "/") end
end
local function read(file)
    local h = assert(io.open(ROOT .. "/" .. file))
    local src = h:read("*a")
    h:close()
    return src
end

-- Compile once per path. Executing a chunk again creates fresh locals and
-- closures bound to this group's environment (including the mock's _G).
local chunks = {}
local function run(name, check, section)
    local env = {}
    for key, value in pairs(_G) do env[key] = value end
    env._G = env
    local function loadInClient(path)
        if not chunks[path] then chunks[path] = assert(loadfile(path)) end
        return setfenv(chunks[path], env)
    end
    local M = loadInClient("wowmock.lua")()
    local ns = {}
    for _, file in ipairs(files) do loadInClient(ROOT .. "/" .. file)(ADDON, ns) end
    M.Fire("ADDON_LOADED", ADDON)
    M.Fire("PLAYER_LOGIN")
    M.Fire("PLAYER_ENTERING_WORLD")
    M.RunTimers()
    local t = {
        ns = ns, M = M, check = check, section = section, root = ROOT, addon = ADDON, read = read,
        tocLines = function() return lines end, tocFiles = function() return files end,
        click = function(frame, button) return M.lfg.click(frame:GetScript("OnClick"), frame, button or "LeftButton") end,
    }
    function t.noIssues(label, issues)
        table.sort(issues)
        check(label, table.concat(issues, "\n"), "")
    end
    function t.rowFor(label, field)
        for _, f in ipairs(M.frames) do
            if f[field] and f.label and f.label._text and f.label._text:find(label, 1, true) and f:IsVisible() then return f end
        end
    end
    function t.itemFor(text)
        for _, f in ipairs(M.frames) do
            if f.button and f.text and f.text._text == text and f:IsVisible() then return f end
        end
    end
    function t.window() loadInClient("window-fixture.lua")()(t) end
    local suite = loadInClient(name .. ".lua")()
    suite(t)
end

local pass, fail, count = 0, 0, 0
for _, name in ipairs(groups) do
    if selected[name] then
        local before, failed, start = pass, fail, os.clock()
        local current = name
        local function section(label) current = name .. " / " .. label end
        local function check(label, got, want)
            if got == want then pass = pass + 1; return end
            fail = fail + 1
            print(("  FAIL [%s] %s: got %s, want %s"):format(current, label, tostring(got), tostring(want)))
        end
        local ok, err = xpcall(function() run(name, check, section) end, debug.traceback)
        if not ok then fail = fail + 1; print(err) end
        if pass == before and fail == failed then check("empty group", 0, "at least one check") end
        count = count + 1
        print(("%-16s %s  %4d checks  %.3fs"):format(name, fail == failed and "ok" or "FAIL",
            pass - before + fail - failed, os.clock() - start))
    end
end
print(("%d %s, %d passed, %d failed"):format(count, count == 1 and "group" or "groups", pass, fail))
os.exit(fail == 0 and 0 or 1)
