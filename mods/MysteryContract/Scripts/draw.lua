-- MysteryContract / draw.lua - The draws: the card (objective, danger level) with the contract list,
-- then, at departure, the map, how many modifiers and which ones.
-- Plain Lua, no access to the game.

-- Never together (the game's own rules)
INCOMPATIBLE = {
    { "WeaponsCat1", "WeaponsCat2" },
    { "EmergencyPower", "PowerInstable" },
}

pcall(function() math.randomseed(os.time(), math.floor(os.clock() * 1000000)) end)

function shuffled(list)
    local out = { table.unpack(list) }
    for i = #out, 2, -1 do
        local j = math.random(i)
        out[i], out[j] = out[j], out[i]
    end
    return out
end

function conflicts(key, taken)
    for _, pair in ipairs(INCOMPATIBLE) do
        if (key == pair[1] and taken[pair[2]]) or (key == pair[2] and taken[pair[1]]) then return true end
    end
    return false
end

-- Destruction contracts stay on the Hawking: the game has none on Stormrock yet (0.28.2). When it
-- has, add 1 to this list.
DESTRUCTION_MAPS = { 0 }
function drawMap(base)
    if base.ContractType == TYPE_DESTRUCTION then return DESTRUCTION_MAPS[math.random(#DESTRUCTION_MAPS)] end
    local list = {}
    for m in pairs(MAPS) do
        if not (cfg.testOtherMap and m == base.Map) then list[#list + 1] = m end
    end
    table.sort(list)
    return #list > 0 and list[math.random(#list)] or base.Map
end

function modifierRange()
    local lo = math.max(0, math.min(9, math.floor(tonumber(cfg.minModifiers) or 1)))
    local hi = math.max(0, math.min(9, math.floor(tonumber(cfg.maxModifiers) or 6)))
    if hi < lo then lo, hi = hi, lo end
    return lo, hi
end

-- The card: a copy of one of the game's own contracts (so its objective, danger level and respawns
-- go together and are allowed for this crew), without its modifiers. Every objective of the list
-- has the same chance. The game's easiest contracts (danger 0) are left out.
-- mark: the kind of card (KINDS); a kind with an objective is copied from a contract of that
-- objective only (nil when the list has none). noCapture: capture contracts are left out (the
-- shuttle has no containment cell yet).
function drawCard(list, mark, noCapture)
    local kind = KIND_BY_MARK[mark] or {}
    local byType, types = {}, {}
    for _, c in ipairs(list) do
        if c.Valid and not isMystery(c) and c.Difficulty >= 1
            and (kind.type == nil or c.ContractType == kind.type)
            and not (noCapture and c.ContractType == TYPE_CAPTURE) then
            if not byType[c.ContractType] then
                byType[c.ContractType] = {}
                types[#types + 1] = c.ContractType
            end
            table.insert(byType[c.ContractType], c)
        end
    end
    if #types == 0 then return nil end
    local choice = byType[types[math.random(#types)]]
    -- test: always a capture first, so that the second draw is seen every time
    if cfg.testNoCapture and not noCapture and kind.type == nil then choice = byType[TYPE_CAPTURE] or choice end
    local base, out = choice[math.random(#choice)], {}
    for k, v in pairs(base) do out[k] = v end
    out.MaxBounty = base.MaxBounty - modifiersBounty(base)
    for _, m in ipairs(MODIFIERS) do out[m.key] = not m.on end
    out.TimeLimit = mark
    return out
end

-- base: the contract the crew chose. Returns a new contract, base is not modified.
function drawContract(base)
    local out = {}
    for k, v in pairs(base) do out[k] = v end
    for _, m in ipairs(MODIFIERS) do out[m.key] = not m.on end
    out.Map = drawMap(base)
    out.TimeLimit = 0

    local pool = {}
    for _, m in ipairs(MODIFIERS) do
        if type(cfg.modifiers) ~= "table" or cfg.modifiers[m.key] ~= false then pool[#pool + 1] = m end
    end
    local lo, hi = modifierRange()
    local count = math.random(lo, hi)
    local taken, n = {}, 0
    for _, m in ipairs(shuffled(pool)) do
        if n >= count then break end
        if not conflicts(m.key, taken) then
            taken[m.key] = true
            out[m.key] = m.on
            n = n + 1
        end
    end
    out.MaxBounty = base.MaxBounty - modifiersBounty(base) + modifiersBounty(out)
    return out, count, n
end
