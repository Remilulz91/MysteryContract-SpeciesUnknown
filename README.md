# Mystery Contract — Species: Unknown

**A contract you accept without knowing what awaits you.** The map, the number of modifiers and the
modifiers themselves are drawn at random when the shuttle leaves. Fifth mod of the series, after
[Allied Defense](https://www.nexusmods.com/speciesunknown/mods/22),
[LightSense](https://www.nexusmods.com/speciesunknown/mods/21),
[Skill Tree](https://github.com/Remilulz91/SkillTree-SpeciesUnknown) and
[Name Swap](https://github.com/Remilulz91/NameSwap-SpeciesUnknown).

> **UE4SS Lua**, no Unreal Engine tooling required.
> Author: **Remilulz_91** — © 2026 Remilulz_91, all rights reserved.

## Status

**In development — no release yet.** Current step: read-only diagnostic (`mods/MysteryContractDiag`,
v0.1), not run in the game yet. The mod itself is not written.

## Design goals

- **One mystery contract** on the contract boards (hangar and shuttle).
- **Two draws when the shuttle leaves**, just before the mission loads: the map, then how many
  modifiers (between a minimum and a maximum, 1 to 6 by default), then which ones.
- **Only what the game already has**: its maps and its released modifiers. Unreleased modifiers left
  in the game files are never drawn.
- **No impossible pair**: modifiers the game never puts together are not drawn together.
- **Objective and danger level shown** on the card, to choose the equipment; map and modifiers stay
  "???" until the arrival.
- **Host only**, if the tests confirm it. The game's save is never touched.

## Roadmap

1. Read-only diagnostic (current step)
2. Random draw applied to an existing contract
3. Mystery card on both boards
4. Hidden map and modifiers, revealed on arrival
5. Multiplayer tests, then GitHub release and Nexus Mods

## Requirements

- Species: Unknown (UE 5.7)
- **RE-UE4SS experimental build** (the stable 3.0.1 release does not support UE 5.7),
  plus the UE5.7 signature file from Nexus ("UE4SS Signatures for Species Unknown").
- Mods are loaded through their `enabled.txt` file — no need to edit `mods.txt`.
- Installing any mod locks public lobbies (game rule since 0.25): solo / private games only.

## Install from the sources (development)

```bat
tools\install-dev.bat    :: links the mods into ue4ss\Mods (edits are live, logs land in the project)
tools\install.bat        :: copies them instead
tools\uninstall.bat
```

If the game folder is not found automatically:

```bat
set SU_MODS_DIR=D:\SteamLibrary\steamapps\common\Species Unknown\SpeciesUnknown\Binaries\Win64\ue4ss\Mods
tools\install-dev.bat
```

## Diagnostic (MysteryContractDiag)

The log is written next to the mod: `ue4ss\Mods\MysteryContractDiag\MysteryContractDiag_<date>.log`
(the project folder with install-dev).

| Keys | Action |
|---|---|
| Ctrl+F1 | Data scan: contract fields, enums, modifier tables, functions (short freeze) |
| Ctrl+F2 | Boards scan: every contract the game holds, boards and widgets (short freeze) |
| Ctrl+F3 | Marker in the log |
| Ctrl+F4 | Watcher ON/OFF: every change of every contract, up to the mission |
| Ctrl+F5 | Function spy ON/OFF: contract and launch functions, in order |

**Test 1 (solo, host, no function spy)**

1. In the lobby, open the main board, then Ctrl+F1 and Ctrl+F2.
2. At the shuttle's board: Ctrl+F2.
3. Ctrl+F4 (watcher ON), choose a contract, Ctrl+F3, then leave with the shuttle.
4. Once the mission has loaded: Ctrl+F2, then Ctrl+F4 (watcher OFF).

**Test 2 (after a game restart)**: same as step 3 with Ctrl+F5 before choosing the contract, and
Ctrl+F5 again as soon as the mission has loaded. Hooks kept during a level change may close the game:
the log is written line by line, nothing is lost.

## Project layout

```
mods/MysteryContractDiag/   read-only diagnostic (moved to archive/ once the mod works)
mods/MysteryContract/       the mod (not written yet)
tools/                      install.bat (copy), install-dev.bat (link), uninstall.bat, find-mods.bat
.github/workflows/          release.yml: a pushed tag vX.Y.Z builds the release zip
```

## Changelog

_No release yet._

## Copyright and license

© 2026 **Remilulz_91** ([@Remilulz91](https://github.com/Remilulz91)). **All rights reserved.**

This project (code, configuration, documentation and release files) is the property of its author.
No open-source license is granted. You may download the releases and use the mod for your own games,
but you may **not**, without the author's prior written permission:

- copy, modify, redistribute or re-upload this project or any part of it (on Nexus, GitHub,
  Thunderstore, Discord or anywhere else), including in modpacks;
- claim it as your own, remove or change the author credit, or publish a "fork" / derivative mod;
- sell it or use it for any commercial purpose.

**Want to help?** Contributions, bug reports and ideas are welcome: contact the author first
(GitHub issue or [@Remilulz91](https://github.com/Remilulz91)). Any accepted contribution becomes
part of this project and is published only through this repository.
