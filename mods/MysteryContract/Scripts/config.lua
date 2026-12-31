-- MysteryContract - configuration
-- Edit then restart the game. Every value has a default in core.lua.

return {
    enabled = true,          -- false: the mod does nothing, no contract added to the boards

    -- How many modifiers are drawn (every number has the same chance). 9 at most: the game has
    -- 11 modifiers and two pairs of them cannot be drawn together.
    minModifiers = 1,
    maxModifiers = 6,

    -- The contracts added to the boards; false: not added.
    -- One "Mystery contract" per objective: objective, danger level and respawn tickets shown;
    -- map, modifiers and estimated bounty secret until the arrival. A card is missing on a day when the
    -- game offers no contract of that objective.
    randomExtraction = true,
    randomElimination = true,
    randomCapture = true,       -- locked by the game, like its own captures, without the containment cell
    randomDestruction = true,   -- always on the HSS Hawking (the game has no destruction on Stormrock yet)
    fullRandomContract = true,  -- everything is "???" until the arrival

    -- A modifier can be left out of the draw: set it to false
    modifiers = {
        PowerAtStart = true,             -- power activated
        EmergencyPower = true,           -- low power system
        PowerInstable = true,            -- unstable power system
        WeaponsCat1 = true,              -- no category 1 weapon
        WeaponsCat2 = true,              -- no category 2 weapon
        WeaponBeep = true,               -- no weapon beep
        ExplosiveItems = true,           -- no explosive item
        PaidAmmoAndHealingPoint = true,  -- paid ammo and healing
        NoMap = true,                    -- no map
        CapsuleSingleUse = true,         -- single-use capsules
        Turret = true,                   -- sentry turrets
    },

    -- Language of the mod's texts: "auto" (follows the game), "en" or "fr"
    language = "auto",

    -- TESTS ONLY (false in a release): always draw a map other than the one shown on the card
    testOtherMap = false,

    -- TESTS ONLY (false in a release): act as if the containment cell was not unlocked. The full
    -- random contract starts as a capture, then must be drawn again as something else.
    testNoCapture = false,

    -- Logs (MysteryContract.log next to the mod)
    debugLogs = false,
}
