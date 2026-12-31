-- MysteryContract / contract.lua - Reading and writing the game's contract (ContractStruct).
--
-- The chosen contract is BP_MyGameInstance_C.Contract: it survives the level change, and the
-- mission's own game state copies it when the map has loaded (MysteryContractDiag, 0.28.2).

-- Fields used, with their generated names in 0.28.2. The names are read again from the running
-- game (same field, new suffix after a game update); these ones are the fallback.
FIELDS = {
    Valid = "Valid_13_7EC50B9D43830CC60C6CFB89C4A56633",
    ContractType = "ContractType_2_AD7B8E08435CF5A38556E7BA67C34760",
    RespawnTicket = "RespawnTicket_8_A88C5BA64BADD031647C7BBAB7B1DCD3",
    MaxBounty = "MaxBounty_40_41D52ADA489C1A0CC271FC8E07865CA3",
    TimeLimit = "TimeLimit_23_33123F0347EBBAC12A84EF8683EDF14B",
    Difficulty = "Difficulty_5_84E907A245C9C4C6CA73B4B492F85329",
    Map = "Map_33_3AB0E6BD42FE920DECF2A89E52105CBF",
    PowerAtStart = "PowerAtStart_11_C457EA0B40DD327B66E17FBA29A033CD",
    ExplosiveItems = "ExplosiveItems_26_911C078943295906DC83AD9AE6E41C50",
    WeaponsCat1 = "WeaponsCat1_18_791AA0694D75543C3E72E9BF6CBDDED7",
    WeaponsCat2 = "WeaponsCat2_20_3287E6454140FA9F9FAEA2BBE0683E3A",
    WeaponBeep = "WeaponBeep_30_A709702A49C40150494FC5A3BC396644",
    PaidAmmoAndHealingPoint = "PaidAmmoAndHealingPoint_28_DD503146439664BB746EE4BCD5F9EB11",
    PowerInstable = "PowerInstable_43_08F6519448E0B007804A8E98E1C81DBB",
    Turret = "Turret_44_40482A9D49BF678F60534D8484469ECC",
    NoMap = "NoMap_48_34E8E3514BB10C8E7A77B3A82C754EE2",
    EmergencyPower = "EmergencyPower_54_C6327D024770227784C5DB8F4D96DDB6",
    CapsuleSingleUse = "CapsuleSingleUse_53_1673FA8947F33D34A839A2BB8668EF14",
}

-- The released modifiers. "on": the field's value when the modifier is active (the game stores
-- "explosive items: yes", so the modifier "no explosive item" is a false).
-- "bounty": what the game adds for it (0.28.2: the 20 contracts of a board and a payout match).
-- PirateInfasion, TestModif and Bonus exist in the game but are not released: never used.
MODIFIERS = {
    { key = "PowerAtStart", on = true, bounty = 200, name = "Power activated" },
    { key = "EmergencyPower", on = true, bounty = 300, name = "Low power" },
    { key = "PowerInstable", on = true, bounty = 800, name = "Unstable power" },
    { key = "WeaponsCat1", on = false, bounty = 500, name = "No category 1 weapon" },
    { key = "WeaponsCat2", on = false, bounty = 500, name = "No category 2 weapon" },
    { key = "WeaponBeep", on = false, bounty = 300, name = "No weapon beep" },
    { key = "ExplosiveItems", on = false, bounty = 300, name = "No explosive item" },
    { key = "PaidAmmoAndHealingPoint", on = true, bounty = 400, name = "Paid ammo and healing" },
    { key = "NoMap", on = true, bounty = 500, name = "No map" },
    { key = "CapsuleSingleUse", on = true, bounty = 400, name = "Single-use capsules" },
    { key = "Turret", on = true, bounty = 500, name = "Sentry turrets" },
}

-- map value -> name, and the level the game loads for it
MAPS = {
    [0] = { name = "HSS Hawking", level = "SpaceShip" },
    [1] = { name = "HGC Stormrock", level = "PolarMap" },
}
TYPES = { [0] = "Elimination", [1] = "Destruction", [2] = "Capture", [3] = "Extraction" }
TYPE_DESTRUCTION, TYPE_CAPTURE = 1, 2

function mapName(m) return MAPS[m] and MAPS[m].name or ("map " .. tostring(m)) end

fieldsRead = false
function readFieldNames(owner)
    if fieldsRead then return end
    local found = {}
    safe(function()
        owner:GetClass():ForEachProperty(function(p)
            if shortName(p) ~= "Contract" then return end
            p:GetStruct():ForEachProperty(function(m)
                local full = shortName(m)
                local nice = full:match("^(.-)_%d+_%x+$")
                if nice then found[nice] = full end
            end)
            return true
        end)
    end)
    if next(found) == nil then
        logOnce("fields", "CONTRACT: field names unreadable, using the ones of game 0.28.2")
        return
    end
    fieldsRead = true
    for k, old in pairs(FIELDS) do
        if not found[k] then log("CONTRACT: field %s not found in this game version", k)
        elseif found[k] ~= old then
            log("CONTRACT: field %s renamed by the game: %s", k, found[k])
            FIELDS[k] = found[k]
        end
    end
end

-- Our contracts are recognised by TimeLimit: the game sets this field to 0 on every contract and
-- does not use it. Back to 0 when the contract is drawn: a mission never sees it.
-- v1.1: one mystery contract per objective (type = ContractType: objective and respawn tickets
-- shown, danger level, map, modifiers and bounty secret) and the full random one (everything secret).
MARK_TOTAL = 9192
-- one card per kind, in this order after the game's own ones
KINDS = {
    { mark = 9193, type = 3, name = "random extraction", option = "randomExtraction" },
    { mark = 9194, type = 0, name = "random elimination", option = "randomElimination" },
    { mark = 9195, type = 2, name = "random capture", option = "randomCapture" },
    { mark = 9196, type = 1, name = "random destruction", option = "randomDestruction" },
    { mark = MARK_TOTAL, name = "full random contract", option = "fullRandomContract" },
}
KIND_BY_MARK = {}
for _, k in ipairs(KINDS) do KIND_BY_MARK[k.mark] = k end
function kindName(mark) return KIND_BY_MARK[mark] and KIND_BY_MARK[mark].name or "contract" end
function isOurMark(t) return KIND_BY_MARK[t] ~= nil end
function wantedKinds()
    local out = {}
    for _, k in ipairs(KINDS) do
        -- (1.0 setting: mysteryContract = false turns the four objective cards off)
        local off = cfg[k.option] == false or (k.type ~= nil and cfg.mysteryContract == false)
        if not off then out[#out + 1] = k end
    end
    return out
end
function isTotal(c) return c ~= nil and c.TimeLimit == MARK_TOTAL end
function isMystery(c) return c ~= nil and isOurMark(c.TimeLimit) end

function modifiersBounty(c)
    local sum = 0
    for _, m in ipairs(MODIFIERS) do if c[m.key] == m.on then sum = sum + m.bounty end end
    return sum
end

-- ContractStruct value -> plain table { Map = 0, NoMap = false, ... }, nil if a field is unreadable
function readStruct(c)
    if c == nil then return nil end
    local out = {}
    for k, field in pairs(FIELDS) do
        local v = readProp(c, field)
        if type(v) ~= "number" and type(v) ~= "boolean" then
            logOnce("read" .. k, "CONTRACT: field %s unreadable (%s)", k, type(v))
            return nil
        end
        out[k] = v
    end
    return out
end

-- writes every field, reads back; returns true when everything was kept
function writeStruct(c, want)
    if c == nil then return false end
    local ok, err = pcall(function()
        for k, field in pairs(FIELDS) do c[field] = want[k] end
    end)
    if not ok then logErr("writeStruct", err) return false end
    return same(readStruct(c), want)
end

function readContract(owner) return valid(owner) and readStruct(readProp(owner, "Contract")) or nil end
function writeContract(owner, want) return valid(owner) and writeStruct(readProp(owner, "Contract"), want) end

function same(a, b)
    if not a or not b then return false end
    for k in pairs(FIELDS) do if a[k] ~= b[k] then return false end end
    return true
end

function describe(c)
    local mods = {}
    for _, m in ipairs(MODIFIERS) do if c[m.key] == m.on then mods[#mods + 1] = m.name end end
    return string.format("%s, %s, danger %s, %s respawns, bounty %s, %d modifier(s): %s", mapName(c.Map),
        TYPES[c.ContractType] or ("type " .. tostring(c.ContractType)), tostring(c.Difficulty),
        tostring(c.RespawnTicket), tostring(c.MaxBounty), #mods, #mods > 0 and table.concat(mods, " + ") or "none")
end
