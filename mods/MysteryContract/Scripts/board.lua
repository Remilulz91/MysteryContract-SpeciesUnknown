-- MysteryContract / board.lua - Our contracts on the boards (one per kind, see KINDS).
--
-- The host's main terminal asks BP_Mission_FunctionLibrairy.GenerateContracts for its list, and the
-- shuttle's terminal shows the same one. Our contracts are added to that list as the game hands it
-- over: the game then draws their cards, on both boards, like the others.
--
-- Plan B (the list was made before our hook was in, or the game drew no card for them): the last
-- contracts of the list become ours, in place.
--
-- WARNING: reading a TArray one past its end from Lua makes it GROW (UE4SS): always check #array.

TERMINAL_CLASS = "BP_ContractManagerTerminal_C"      -- the shuttle's one is a child class
PAGE_CLASS = "WBP_Contract_ChoosePage_C"
BOARD = { retries = 0 }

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

-- mark: one kind of our contracts
function mysteryIndex(list, mark)
    for i, c in ipairs(list or {}) do if c.TimeLimit == mark then return i end end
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
    for _, kind in ipairs(wantedKinds()) do
        if not mysteryIndex(list, kind.mark) then
            local card = drawCard(list, kind.mark)
            if not card then
                log("BOARD: %s not added: no %s contract in the game's list today", kind.name,
                    kind.type and TYPES[kind.type] or "usable")
                goto continue
            end
            local n = count(arr) + 1
            local ok = writeStruct(arr[n], card)   -- arr[n]: the list grows by one contract
            log("BOARD: %s added, no. %d of %d (%s): %s", kind.name, n, count(arr), ok and "kept" or "NOT KEPT", describe(card))
        end
        ::continue::
    end
    scheduleCheck(2000)
end

---------------------------------------------------------------------------
-- Check, and plan B
---------------------------------------------------------------------------
-- a kind whose objective the game did not offer today: no card, and that is fine
function absentToday(list, kind)
    if not list then return false end
    for _, c in ipairs(list) do
        if c.Valid and not isMystery(c) and c.Difficulty >= 1 and (kind.type == nil or c.ContractType == kind.type) then
            return false
        end
    end
    return true
end

function scheduleCheck(ms)
    later("checkBoards", ms, checkBoards)
end

function checkBoards()
    local gs = gameState()
    if not gs or levelOf(gs) ~= "LobbyMap" or not isHost(gs) then return end
    local gi = gameInstance()
    if gi then readFieldNames(gi) end
    local terminals, pages, good = instances(TERMINAL_CLASS), instances(PAGE_CLASS), true
    for _, t in ipairs(terminals) do
        local arr = readProp(t, "generatedContracts")
        local list = readList(arr)
        for _, kind in ipairs(wantedKinds()) do
            local i = mysteryIndex(list, kind.mark)
            local absent = not i and absentToday(list, kind)
            log("CHECK: %s: %d contracts, %s: %s", className(t), count(arr), kind.name,
                i and ("no. " .. i) or (absent and "none (no such contract today)" or "none"))
            if not i and not absent then good = false end
        end
    end
    for _, p in ipairs(pages) do
        local arr, cards = readProp(p, "contracts"), readProp(p, "cards")
        local list = readList(arr)
        for _, kind in ipairs(wantedKinds()) do
            local i = mysteryIndex(list, kind.mark)
            local card = i and i <= count(cards) and cards[i] or nil
            local data = valid(card) and readStruct(readProp(card, "contractData")) or nil
            local shown = data ~= nil and data.TimeLimit == kind.mark
            local absent = not i and absentToday(list, kind)
            log("CHECK: board page: %d contracts, %d cards, card of the %s: %s", count(arr), count(cards),
                kind.name, shown and ("no. " .. i) or (absent and "none (no such contract today)" or "none"))
            if count(cards) > 0 and not shown and not absent then good = false end
            -- drawn before our hook was in: dressed now
            if shown then pcall(dressCard, card) end
        end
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
    local kinds = wantedKinds()
    if n <= #kinds or not list then log("PLAN B: no contract yet, nothing done") return end
    for k, kind in ipairs(kinds) do
        local i, card = n - #kinds + k, drawCard(list, kind.mark)
        if card then
            log("PLAN B: contract no. %d becomes the %s: %s", i, kind.name, describe(card))
            placeCard(i, card, terminals, pages, "PLAN B")
        else log("PLAN B: %s: no such contract to start from", kind.name) end
    end
end

-- the contract no. n of the boards becomes card, its card is drawn again
function placeCard(n, card, terminals, pages, why)
    for _, t in ipairs(terminals) do
        local arr = readProp(t, "generatedContracts")
        for i = 1, count(arr) do
            -- one contract of each kind only: one left without a card becomes the same as this one
            local c = i ~= n and readStruct(arr[i]) or nil
            if i == n or (c and c.TimeLimit == card.TimeLimit) then writeStruct(arr[i], card) end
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
-- contract could not be chosen. Known only once the save is loaded: checked here. Only for the
-- full random contract: the random capture card is locked by the game like its own capture cards.
function checkCapture(terminals, pages)
    if cfg.testNoCapture then log("CAPTURE: TEST, as if the containment cell was not unlocked")
    elseif readProp(pages[1], "CaptureUnlocked") ~= false then return end
    local list = readList(readProp(terminals[1], "generatedContracts"))
    for _, kind in ipairs(wantedKinds()) do
        local i = mysteryIndex(list, kind.mark)
        if i and kind.type == nil and list[i].ContractType == TYPE_CAPTURE then
            local card = drawCard(list, kind.mark, true)
            if not card then log("CAPTURE: not unlocked, no other contract to start from") return end
            log("CAPTURE: not unlocked, %s drawn again: %s", kind.name, describe(card))
            placeCard(i, card, terminals, pages, "CAPTURE")
        end
    end
end
