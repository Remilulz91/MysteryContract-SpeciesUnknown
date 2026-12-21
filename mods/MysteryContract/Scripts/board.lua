-- MysteryContract / board.lua - One more contract on the boards.
--
-- The host's main terminal asks BP_Mission_FunctionLibrairy.GenerateContracts for its list, and the
-- shuttle's terminal shows the same one. Our contract is added to that list as the game hands it
-- over: the game then draws its card, on both boards, like the others.
--
-- Plan B (the list was made before our hook was in, or the game drew no card for it): the last
-- contract of the list becomes the mystery contract, in place.
--
-- WARNING: reading a TArray one past its end from Lua makes it GROW (UE4SS): always check #array.

TERMINAL_CLASS = "BP_ContractManagerTerminal_C"      -- the shuttle's one is a child class
PAGE_CLASS = "WBP_Contract_ChoosePage_C"
BOARD = { checking = false, retries = 0 }

function instances(cname)
    local out = {}
    for _, o in ipairs(safe(function() return FindAllOf(cname) end) or {}) do
        local fn = fullName(o) or ""
        -- no default object, no widget template
        if valid(o) and not fn:find("Default__", 1, true) and (fn:find("PersistentLevel", 1, true)
            or fn:find("/Engine/Transient", 1, true)) then out[#out + 1] = o end
    end
    return out
end

function count(arr) return arr ~= nil and safe(function() return #arr end) or 0 end

function readList(arr)
    local out = {}
    for i = 1, count(arr) do
        local c = readStruct(arr[i])
        if not c then return nil end
        out[i] = c
    end
    return out
end

function mysteryIndex(list)
    for i, c in ipairs(list or {}) do if isMystery(c) then return i end end
    return nil
end

---------------------------------------------------------------------------
-- Plan A: the list the game has just made
---------------------------------------------------------------------------
-- GenerateContracts(forceDebugStub, __WorldContext, contracts (out), ...)
function onContractsGenerated(_, _, _, contractsParam)
    local gs = gameState()
    if gs and not isHost(gs) then return end   -- another player's game: the host's list comes later
    local gi = gameInstance()
    if gi then readFieldNames(gi) end
    local arr = contractsParam:get()
    local list = readList(arr)
    if not list or #list == 0 then log("BOARD: contract list unreadable or empty") scheduleCheck(2000) return end
    if mysteryIndex(list) then return end
    local card = drawCard(list)
    if not card then log("BOARD: no contract to start from (%d in the list)", #list) return end
    local n = #list + 1
    local ok = writeStruct(arr[n], card)   -- arr[n]: the list grows by one contract
    log("BOARD: mystery contract added, no. %d of %d (%s): %s", n, count(arr), ok and "kept" or "NOT KEPT", describe(card))
    scheduleCheck(2000)
end

---------------------------------------------------------------------------
-- Check, and plan B
---------------------------------------------------------------------------
function scheduleCheck(ms)
    if BOARD.checking then return end
    BOARD.checking = true
    ExecuteWithDelay(ms, function()
        ExecuteInGameThread(function()
            BOARD.checking = false
            local ok, err = pcall(checkBoards)
            if not ok then logErr("checkBoards", err) end
        end)
    end)
end

function checkBoards()
    local gs = gameState()
    if not gs or levelOf(gs) ~= "LobbyMap" or not isHost(gs) then return end
    local gi = gameInstance()
    if gi then readFieldNames(gi) end
    local terminals, pages, good = instances(TERMINAL_CLASS), instances(PAGE_CLASS), true
    for _, t in ipairs(terminals) do
        local arr = readProp(t, "generatedContracts")
        local i = mysteryIndex(readList(arr))
        log("CHECK: %s: %d contracts, mystery contract: %s", className(t), count(arr), i and ("no. " .. i) or "none")
        if not i then good = false end
    end
    for _, p in ipairs(pages) do
        local arr, cards = readProp(p, "contracts"), readProp(p, "cards")
        local i = mysteryIndex(readList(arr))
        local card = i and i <= count(cards) and cards[i] or nil
        local shown = valid(card) and isMystery(readStruct(readProp(card, "contractData")))
        log("CHECK: board page: %d contracts, %d cards, mystery card: %s", count(arr), count(cards),
            shown and ("no. " .. i) or "none")
        if count(cards) > 0 and not shown then good = false end
        -- drawn before our hook was in: dressed now
        if shown then pcall(dressCard, card) end
    end
    if #terminals == 0 then log("CHECK: no contract terminal") return end
    -- the save is loaded after the level: the list or the cards may not be there yet
    local ready = #pages > 0 and count(readProp(terminals[1], "generatedContracts")) > 0
    for _, p in ipairs(pages) do if count(readProp(p, "cards")) == 0 then ready = false end end
    if not ready and BOARD.retries < 8 then
        BOARD.retries = BOARD.retries + 1
        log("CHECK: boards not ready, checking again in 2 s")
        scheduleCheck(2000)
        return
    end
    BOARD.retries = 0
    if good then log("CHECK: OK") else planB(terminals, pages) end
    if #pages > 0 then checkCapture(terminals, pages) end
end

function planB(terminals, pages)
    -- every array involved must have the contract we replace
    local first = readProp(terminals[1], "generatedContracts")
    local n = count(first)
    for _, p in ipairs(pages) do
        local c = count(readProp(p, "cards"))
        if c > 0 then n = math.min(n, c) end
    end
    local list = readList(first)
    if n == 0 or not list then log("PLAN B: no contract yet, nothing done") return end
    local card = drawCard(list)
    if not card then log("PLAN B: no contract to start from") return end
    log("PLAN B: contract no. %d becomes the mystery contract: %s", n, describe(card))
    placeCard(n, card, terminals, pages, "PLAN B")
end

-- the contract no. n of the boards becomes card, its card is drawn again
function placeCard(n, card, terminals, pages, why)
    for _, t in ipairs(terminals) do
        local arr = readProp(t, "generatedContracts")
        for i = 1, count(arr) do
            -- one mystery contract only: ours left without a card becomes the same as this one
            if i == n or isMystery(readStruct(arr[i])) then writeStruct(arr[i], card) end
        end
    end
    for _, p in ipairs(pages) do
        local arr, cards = readProp(p, "contracts"), readProp(p, "cards")
        if n <= count(arr) then writeStruct(arr[n], card) end
        local w = n <= count(cards) and cards[n] or nil
        if valid(w) then
            local data = readProp(w, "contractData")
            local ok = writeStruct(data, card)
            local ok2, err = pcall(function() w:Setup(data) end)
            pcall(dressCard, w)
            log("%s: card %s, redrawn: %s", why, ok and "kept" or "NOT KEPT", ok2 and "yes" or tostring(err))
            if card.ContractType ~= TYPE_CAPTURE and readProp(w, "LockCapture") == true then
                local ok3 = pcall(function()
                    w.LockCapture = false
                    w:UpdateUnavailableVisibility()
                end)
                log("%s: capture lock removed: %s", why, ok3 and "yes" or "NO")
            end
        end
    end
end

-- A capture needs the shuttle's containment cell: without it the game locks the card, and the
-- mystery contract could not be chosen. Known only once the save is loaded: checked here.
function checkCapture(terminals, pages)
    if readProp(pages[1], "CaptureUnlocked") ~= false then return end
    local list = readList(readProp(terminals[1], "generatedContracts"))
    local i = mysteryIndex(list)
    if not i or list[i].ContractType ~= TYPE_CAPTURE then return end
    local card = drawCard(list, true)
    if not card then log("CAPTURE: not unlocked, no other contract to start from") return end
    log("CAPTURE: not unlocked, drawn again: %s", describe(card))
    placeCard(i, card, terminals, pages, "CAPTURE")
end
