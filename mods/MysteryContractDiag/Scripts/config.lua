-- MysteryContractDiag - configuration (v0.1)
-- READ-ONLY diagnostic: nothing in the game is modified.
--
-- Goal: find what the MysteryContract mod needs before writing it:
--   1. the fields of a contract (map, objective, one field per modifier) and the released modifiers;
--   2. the contract boards (main one in the hangar, second one in the shuttle): do they share one
--      list, and how is a card put on the screen;
--   3. where the chosen contract is copied, and when, until the shuttle leaves.

return {
    -- Keys (UE4SS Key enum) + modifier ("CONTROL", "SHIFT", "ALT" or nil).
    -- Free ones: AlliedDefense uses Ctrl+F6..F11, LightSense Alt+F10/F11, SkillTreeDiag Alt+F1..F12,
    -- NameSwapDiag Shift+F3..F9.
    modifier = "CONTROL",
    keys = {
        data   = "F1",  -- contract fields, enums, modifier tables, functions (short freeze: normal)
        boards = "F2",  -- every contract the game holds + the boards' widgets
        marker = "F3",  -- numbered marker in the log (to tag your in-game actions)
        watch  = "F4",  -- watcher ON/OFF: logs every change of every contract (safe during the launch)
        hooks  = "F5",  -- function spy ON/OFF: which functions run, in which order (see README)
    },

    contractStruct = "ContractStruct",

    -- Objects that may hold contracts: every property of type ContractStruct (or a list of them)
    -- is found by its type, whatever its name
    holders = { "BP_ContractManagerTerminal_C", "BP_MyGameInstance_C", "BP_MyGameState_C",
                "BP_LobbyGameMode_C", "BP_PlayerShip_C" },

    -- Function library: never has an instance, found by its path
    libraryPath = "/Game/Blueprints/Mission/BP_Mission_FunctionLibrairy.BP_Mission_FunctionLibrairy_C",

    -- Data tables and enums dumped in full (lowercase Lua patterns)
    tablePatterns = { "modif", "contract", "bounty" },
    enumPatterns  = { "contract", "mission", "modif", "map", "difficult" },
    maxRows       = 80,

    -- Widgets dumped by the boards scan
    widgetPatterns = { "contract", "missionstart" },
    treeMaxDepth   = 30,
    treeMaxLines   = 500,   -- per dumped widget

    -- Functions marked with "**" in the dumps
    words = { "contract", "launch", "travel", "generat", "select", "choose", "modif", "mission" },

    -- Watcher (do not go below 500 ms: faster loops crashed AlliedDefense)
    watchMs        = 500,
    refreshSeconds = 5,     -- the holders are searched again this often

    -- Function spy: only the functions whose name matches, few of them on purpose
    -- (LightSenseDiag crashed when leaving a mission with 120 hooks)
    hookPatterns = { "contract", "launch", "travel" },
    hookExclude  = { "^executeubergraph", "tick", "^userconstructionscript$", "^get", "sound", "anim",
                     "combinedbounty" },
    maxHooks     = 40,
    hookDedupSeconds = 1.0,
    hookMaxLines = 60,      -- lines per function, then it is only counted
}
