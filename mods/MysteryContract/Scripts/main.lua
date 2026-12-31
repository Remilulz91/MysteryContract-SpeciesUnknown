-- MysteryContract v1.1.0 - Species: Unknown (UE4SS Lua)
-- Author: Remilulz_91
--
-- A contract whose map and modifiers are drawn at random when the shuttle leaves.
--
-- v1.1.0: one mystery contract per objective (danger level and respawn tickets shown, map,
--       modifiers and estimated bounty secret) instead of the single mystery contract.
-- v1.0.0: first release (test-only scan of the lobby screens removed).
-- v0.5.1: multiplayer: the other players with the mod no longer see the drawn contract during
--       the flight.
-- v0.5.0: two contracts on the boards, the mystery one and a full random one (it replaces the
--       totalMystery option).
-- v0.4.4: "Boarding" screens: the location is hidden, not the word "Location".
-- v0.4.3: the "Boarding" screens of the shuttle no longer show a destination and a location.
-- v0.4.2: the brief of the lobby (top left, Tab) no longer shows a place and a bounty.
-- v0.4.1: crash fix: every timer runs on the game's thread (see core.lua, "Timers").
-- v0.4: totalMystery option (objective, danger level and respawns hidden too); map pictures
--       darkened instead of removed; no capture while the shuttle has no containment cell.
-- v0.3: the boards show "Mystery contract" and "???" instead of a map that means nothing
--       (English or French, like the game).
-- v0.2: one more contract on the boards, the only mystery one: its objective and danger level are
--       drawn with the list, its map and modifiers when the shuttle leaves. The bounty follows
--       the draw.
-- v0.1: the draw alone, applied to every contract.
--
-- Event-driven: the game tells us when it makes its contract list and when the shuttle
-- leaves. The only repeated work installs the hooks (a few StaticFindObject every 3 s) and stops
-- once done.
--
-- The code is split into several files, loaded in this order into one shared environment (same
-- layout as AlliedDefense and SkillTree): a name set at the top of a file is visible to the files
-- loaded after it, and nothing leaks into other mods.
local VERSION = "1.1.0"
local MOD = "MysteryContract"

local FILES = { "core", "contract", "draw", "mask", "board", "launch" }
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
