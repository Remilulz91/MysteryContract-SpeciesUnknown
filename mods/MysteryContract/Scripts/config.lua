-- MysteryContract - configuration
-- Edit then restart the game. Every value has a default in core.lua.

return {
    enabled = true,          -- false: the mod does nothing, contracts are the game's own

    -- How many modifiers are drawn (every number has the same chance). 9 at most: the game has
    -- 11 modifiers and two pairs of them cannot be drawn together.
    minModifiers = 1,
    maxModifiers = 6,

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

    -- TESTS ONLY (false in a release): always draw a map other than the contract's own, to see
    -- for sure whether the game follows the draw
    testOtherMap = true,

    -- Logs (MysteryContract.log next to the mod)
    debugLogs = false,
}
