-- MysteryContract v0.1.0 - Species: Unknown (UE4SS Lua)
-- Author: Remilulz_91
--
-- A contract whose map and modifiers are drawn at random when the shuttle leaves.
--
-- v0.1 (step 2 of the roadmap): the draw alone. EVERY contract becomes a mystery contract, and
--       the game's screens still show the contract as it was chosen.
--
-- Event-driven: nothing runs between two launches. The only loop installs the hooks (a few
-- StaticFindObject every 3 s) and stops once done.
--
-- The code is split into several files, loaded in this order into one shared environment (same
-- layout as AlliedDefense and SkillTree): a name set at the top of a file is visible to the files
-- loaded after it, and nothing leaks into other mods.
local VERSION = "0.1.0"
local MOD = "MysteryContract"

local FILES = { "core", "contract", "draw", "launch" }
local Env = setmetatable({ VERSION = VERSION, MOD = MOD }, { __index = _G })
MYSTERY_CONTRACT_ENV = Env   -- (each UE4SS mod has its own Lua state: only for tests / debugging)

local function scriptsDir()
    local src = (debug.getinfo(1, "S") or {}).source or ""
    local dirs = { src:gsub("^@", ""):match("^(.*[/\\])") or "", "", "ue4ss/Mods/MysteryContract/Scripts/" }
    for _, d in ipairs(dirs) do
        local f = io.open(d .. "core.lua", "r")
        if f then f:close() return d end
    end
    return dirs[1]
end

local dir = scriptsDir()
for _, name in ipairs(FILES) do
    local chunk, err = loadfile(dir .. name .. ".lua", "t", Env)
    if not chunk then
        print("[" .. MOD .. "] " .. name .. ".lua failed to load: " .. tostring(err) .. "\n")
        return
    end
    local ok, errRun = pcall(chunk)
    if not ok then
        print("[" .. MOD .. "] " .. name .. ".lua failed: " .. tostring(errRun) .. "\n")
        if Env.log then pcall(Env.log, "%s.lua failed: %s", name, tostring(errRun)) end
        return
    end
end
