-- MysteryContract / launch.lua - When the draw happens, and the check on arrival.
--
-- Order of the game's calls (MysteryContractDiag, host, 0.28.2):
--   contract chosen -> BPI_GameState_PreTravelToLobby (in the lobby) -> ~30 s ->
--   OWNER_TravelToMission -> level change -> OnRep_Contract (the mission's game state)
-- The draw is made at the first one. The second one is a safety net: contract changed in between,
-- or first event missed. Only the mystery contract is drawn, the others are left alone.

GI_PATH = "/Game/Blueprints/Core/BP_MyGameInstance.BP_MyGameInstance_C"
GS_PATH = "/Game/Blueprints/Core/BP_MyGameState.BP_MyGameState_C"

LIB_PATH = "/Game/Blueprints/Mission/BP_Mission_FunctionLibrairy.BP_Mission_FunctionLibrairy_C"

-- total: the drawn contract was the full random one
LAUNCH = { want = nil, total = false, arrived = true, hooks = {}, done = false }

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
    LAUNCH.want, LAUNCH.total = want, isTotal(base)
    log("---------------- LAUNCH ----------------")
    log("CHOSEN: %s: %s", LAUNCH.total and "full random contract" or "mystery contract", describe(base))
    log("DRAWN:  %s", describe(want))
    if n < count then log("DRAW: %d modifiers wanted, only %d available", count, n) end
    applyDraw(gi, gs, why)
end

-- the shuttle is leaving the lobby
function onLeaving(gs)
    if levelOf(gs) ~= "LobbyMap" then dlog("LAUNCH: event ignored in %s", levelOf(gs)) return end
    if not isHost(gs) then
        -- v0.5.1: the host's draw reaches this game during the flight; kept secret until the arrival
        local c = readProp(gs, "Contract")
        if marked(c) then
            LAUNCH.arrived, LAUNCH.total = false, markedTotal(c)
            log("LAUNCH: not the host, %s: kept secret until the arrival",
                LAUNCH.total and "full random contract" or "mystery contract")
            startScreens()
        else log("LAUNCH: not the host, nothing drawn") end
        return
    end
    local gi = gameInstance()
    if not gi then log("LAUNCH: game instance not found, nothing drawn") return end
    readFieldNames(gi)
    local cur = readContract(gi)
    if not cur or cur.Valid ~= true then log("LAUNCH: no contract chosen, nothing drawn") return end
    if isMystery(cur) then newDraw(gi, gs, cur, "departure")
    elseif LAUNCH.arrived or not same(cur, LAUNCH.want) then
        log("LAUNCH: ordinary contract, left alone (%s)", describe(cur))
    end
end

-- last moment before the level change
function onTravel(gi)
    local gs = gameState()
    if not gs or not isHost(gs) then return end
    readFieldNames(gi)
    local cur = readContract(gi)
    if not cur then return end
    if isMystery(cur) then
        log("TRAVEL: mystery contract not drawn yet, drawing now")
        newDraw(gi, gs, cur, "travel")
    elseif not LAUNCH.arrived then
        if same(cur, LAUNCH.want) then log("TRAVEL: the draw is still in place")
        else
            log("TRAVEL: another contract was chosen since the draw (%s)", describe(cur))
            LAUNCH.arrived = true
        end
    end
end

-- the mission's game state has received its contract
function onContractReceived(gs)
    if LAUNCH.arrived then return end
    local level = levelOf(gs)
    if not isHost(gs) then
        if level ~= "LobbyMap" and level ~= "TravelMap" and level ~= "?" then
            LAUNCH.arrived = true
            log("ARRIVED: level %s (not the host): the contract is shown", level)
        end
        return
    end
    if level == "LobbyMap" or level == "TravelMap" or level == "?" then return end
    local got = readContract(gs)
    if not got or got.Valid ~= true then return end
    LAUNCH.arrived = true
    local map = MAPS[LAUNCH.want.Map]
    log("ARRIVED: level %s - %s", level, describe(got))
    log("RESULT: level %s, map field %s, bounty %s, modifiers %s",
        level == map.level and "OK" or ("WRONG (expected " .. map.level .. ")"),
        got.Map == LAUNCH.want.Map and "OK" or "WRONG",
        got.MaxBounty == LAUNCH.want.MaxBounty and "OK" or "WRONG",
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
function onObject(fn)
    return function(ctx)
        local o = ctx:get()
        if valid(o) then fn(o) end
    end
end

HOOKS = {
    { path = GS_PATH, fn = "BPI_GameState_PreTravelToLobby", run = onObject(onLeaving) },
    { path = GS_PATH, fn = "OnRep_Contract", run = onObject(onContractReceived) },
    { path = GI_PATH, fn = "OWNER_TravelToMission", run = onObject(onTravel) },
    { path = LIB_PATH, fn = "GenerateContracts", run = onContractsGenerated },
    { path = CARD_PATH, fn = "Setup", run = onCardSetup },
    { path = DETAIL_PATH, fn = "Setup Contract Detail Page", run = onDetailSetup },
    { path = RECAP_PATH, fn = "SetupContractRecapPage", run = onRecapSetup },
    { path = MAPPAGE_PATH, fn = "SetupMapDetailPage", run = onMapPageSetup },
    { path = BRIEF_PATH, fn = "Create Modifier List", run = onBriefSetup },
}

-- A class can be unloaded and loaded again (main menu -> lobby): the function has then another
-- address and is hooked again.
function tryHooks()
    local missing = 0
    LAUNCH.tries = (LAUNCH.tries or 0) + 1
    for _, h in ipairs(HOOKS) do
        local full = h.path .. ":" .. h.fn
        local f = safe(function() return StaticFindObject(full) end)
        if not valid(f) then
            missing = missing + 1
            -- ~3 min: renamed by a game update? (tried again at every level start anyway)
            if LAUNCH.tries == 60 then log("HOOKS: %s not found", full) end
        else
            local a = safe(function() return f:GetAddress() end) or 0
            if LAUNCH.hooks[full] ~= a then
                local ok, err = pcall(RegisterHook, full, function(...)
                    local ok2, err2 = pcall(h.run, ...)
                    if not ok2 then logErr(h.fn, err2) end
                end)
                if ok then
                    LAUNCH.hooks[full] = a
                    log("HOOKS: %s in", h.fn)
                else
                    logOnce(full, "HOOKS: %s failed: %s", h.fn, tostring(err))
                    missing = missing + 1
                end
            end
        end
    end
    if missing == 0 then LAUNCH.done = true end
end

log("MysteryContract v%s loaded. Log: %s", VERSION, LOG_PATH)
if cfgError then log("config.lua ignored, default values used: %s", cfgError) end
if not cfg.enabled then
    log("Disabled (enabled = false in config.lua)")
else
    local lo, hi = modifierRange()
    log("Draw: %d to %d modifiers%s", lo, hi, (cfg.testOtherMap and " - TEST: always another map" or "")
        .. (cfg.testNoCapture and " - TEST: as if capture was locked" or ""))
    if #wantedKinds() == 0 then log("Both contracts are off in config.lua: nothing is added to the boards") end
    -- the lobby has just been loaded and its terminals have not started yet: last moment to hook
    -- the function that makes their list
    local ok1, err1 = pcall(RegisterInitGameStatePostHook, function()
        local ok, err = pcall(tryHooks)
        if not ok then logErr("hooks (level start)", err) end
    end)
    if not ok1 then log("HOOKS: level start not watched: %s", tostring(err1)) end
    local ok2, err2 = pcall(RegisterLoadMapPostHook, function()
        scheduleCheck(4000)
    end)
    if not ok2 then log("HOOKS: level change not watched: %s", tostring(err2)) end
    -- the hooks that can be set before the lobby; tried again until all are in, ~3 min at most
    local function attempt()
        local ok, err = pcall(tryHooks)
        if not ok then logErr("hooks", err) end
        return LAUNCH.done or (LAUNCH.tries or 0) >= 60
    end
    if hasTimers then
        local function nextTry()
            if not attempt() then later("hooks", cfg.hookRetrySeconds * 1000, nextTry) end
        end
        later("hooks", cfg.hookRetrySeconds * 1000, nextTry)
        log("TIMERS: game thread")
    else
        ExecuteInGameThread(attempt)   -- then at every level start
        log("TIMERS: not available in this UE4SS version, delayed checks run at once")
    end
end
