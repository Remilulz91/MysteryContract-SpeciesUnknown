-- MysteryContract / launch.lua - When the draw happens, and the check on arrival.
--
-- Order of the game's calls (MysteryContractDiag, host, 0.28.2):
--   contract chosen -> BPI_GameState_PreTravelToLobby (in the lobby) -> ~30 s ->
--   OWNER_TravelToMission -> level change -> OnRep_Contract (the mission's game state)
-- The draw is made at the first one. The second one is a safety net: contract changed in between,
-- or first event missed.

GI_PATH = "/Game/Blueprints/Core/BP_MyGameInstance.BP_MyGameInstance_C"
GS_PATH = "/Game/Blueprints/Core/BP_MyGameState.BP_MyGameState_C"

LAUNCH = { base = nil, want = nil, arrived = true, hooks = {}, done = false }

function gameInstance()
    local gi = safe(function() return FindFirstOf("BP_MyGameInstance_C") end)
    return valid(gi) and gi or nil
end

function gameState()
    for _, gs in ipairs(safe(function() return FindAllOf("BP_MyGameState_C") end) or {}) do
        if valid(gs) and not shortName(gs):find("Default__", 1, true) then return gs end
    end
    return nil
end

-- "/Game/Maps/LobbyMap.LobbyMap:PersistentLevel.X" -> "LobbyMap"
function levelOf(o)
    return (fullName(o) or ""):match("([^%./]+)%.[^%.:]+:PersistentLevel") or "?"
end

function isHost(gs) return safe(function() return gs:HasAuthority() end) == true end

function applyDraw(gi, gs, why)
    local ok = writeContract(gi, LAUNCH.want)
    -- the lobby's own copy, for whatever reads it before the level change
    local ok2 = valid(gs) and writeContract(gs, LAUNCH.want)
    log("DRAW: written (%s) - game instance: %s, lobby: %s", why, ok and "kept" or "NOT KEPT", ok2 and "kept" or "NOT KEPT")
    if not ok then return end
    LAUNCH.arrived = false
end

function newDraw(gi, gs, base, why)
    local want, count, n = drawContract(base)
    LAUNCH.base, LAUNCH.want = base, want
    log("---------------- LAUNCH ----------------")
    log("CHOSEN: %s", describe(base))
    log("DRAWN:  %s", describe(want))
    if n < count then log("DRAW: %d modifiers wanted, only %d available", count, n) end
    applyDraw(gi, gs, why)
end

-- the shuttle is leaving the lobby
function onLeaving(gs)
    if levelOf(gs) ~= "LobbyMap" then dlog("LAUNCH: event ignored in %s", levelOf(gs)) return end
    if not isHost(gs) then log("LAUNCH: not the host, nothing drawn") return end
    local gi = gameInstance()
    if not gi then log("LAUNCH: game instance not found, nothing drawn") return end
    readFieldNames(gi)
    local cur = readContract(gi)
    if not cur or cur.Valid ~= true then log("LAUNCH: no contract chosen, nothing drawn") return end
    if not LAUNCH.arrived and sameDraw(cur, LAUNCH.want) then return end   -- already drawn
    newDraw(gi, gs, cur, "departure")
end

-- last moment before the level change
function onTravel(gi)
    local gs = gameState()
    if not gs or not isHost(gs) then return end
    readFieldNames(gi)
    local cur = readContract(gi)
    if not cur or cur.Valid ~= true then log("TRAVEL: no contract, nothing drawn") return end
    if LAUNCH.arrived then
        log("TRAVEL: no draw at departure, drawing now")
        newDraw(gi, gs, cur, "travel")
    elseif sameDraw(cur, LAUNCH.want) then
        log("TRAVEL: the draw is still in place")
    elseif cur.ContractType ~= LAUNCH.base.ContractType or cur.Difficulty ~= LAUNCH.base.Difficulty then
        log("TRAVEL: another contract was chosen since the draw")
        newDraw(gi, gs, cur, "travel")
    else
        log("TRAVEL: the game changed the contract (%s)", describe(cur))
        applyDraw(gi, gs, "travel")
    end
end

-- the mission's game state has received its contract
function onContractReceived(gs)
    if LAUNCH.arrived or not isHost(gs) then return end
    local level = levelOf(gs)
    if level == "LobbyMap" or level == "TravelMap" or level == "?" then return end
    local got = readContract(gs)
    if not got or got.Valid ~= true then return end
    LAUNCH.arrived = true
    local map = MAPS[LAUNCH.want.Map]
    log("ARRIVED: level %s - %s", level, describe(got))
    log("RESULT: level %s, map field %s, modifiers %s",
        level == map.level and "OK" or ("WRONG (expected " .. map.level .. ")"),
        got.Map == LAUNCH.want.Map and "OK" or "WRONG",
        (function()
            local bad = {}
            for _, m in ipairs(MODIFIERS) do
                if got[m.key] ~= LAUNCH.want[m.key] then bad[#bad + 1] = m.name end
            end
            return #bad == 0 and "OK" or ("WRONG: " .. table.concat(bad, ", "))
        end)())
end

---------------------------------------------------------------------------
-- Hooks
---------------------------------------------------------------------------
HOOKS = {
    { path = GS_PATH, fn = "BPI_GameState_PreTravelToLobby", run = onLeaving },
    { path = GS_PATH, fn = "OnRep_Contract", run = onContractReceived },
    { path = GI_PATH, fn = "OWNER_TravelToMission", run = onTravel },
}

function tryHooks()
    local missing = 0
    for _, h in ipairs(HOOKS) do
        local full = h.path .. ":" .. h.fn
        if not LAUNCH.hooks[full] then
            if valid(safe(function() return StaticFindObject(full) end)) then
                local ok, err = pcall(RegisterHook, full, function(ctx)
                    local ok2, err2 = pcall(function()
                        local o = ctx:get()
                        if valid(o) then h.run(o) end
                    end)
                    if not ok2 then logErr(h.fn, err2) end
                end)
                LAUNCH.hooks[full] = ok
                if not ok then logOnce(full, "HOOKS: %s failed: %s", h.fn, tostring(err)) missing = missing + 1 end
            else
                missing = missing + 1
            end
        end
    end
    if missing == 0 and not LAUNCH.done then
        LAUNCH.done = true
        log("HOOKS: in (departure, travel, arrival)")
    end
end

log("MysteryContract v%s loaded. Log: %s", VERSION, LOG_PATH)
if cfgError then log("config.lua ignored, default values used: %s", cfgError) end
if not cfg.enabled then
    log("Disabled (enabled = false in config.lua)")
else
    log("Draw: %d to %d modifiers%s", (modifierRange()), select(2, modifierRange()),
        cfg.testOtherMap and " - TEST: always another map" or "")
    LoopAsync(cfg.hookRetrySeconds * 1000, function()
        if LAUNCH.done then return true end   -- hooks in: the loop stops for good
        ExecuteInGameThread(function()
            local ok, err = pcall(tryHooks)
            if not ok then logErr("hooks", err) end
        end)
        return false
    end)
end
