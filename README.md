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

**In development — no release yet.** Current step: v0.5.1, multiplayer fix, not tested in the game yet.
Everything up to v0.5.0 works in the game, solo and in multiplayer (host). Diagnostic: `mods/MysteryContractDiag` (read-only, v0.1).

## Design goals

- **Two contracts added** to the contract boards (hangar and shuttle), a mystery one and a full
  random one: the crew chooses on the board.
- **Two draws when the shuttle leaves**, just before the mission loads: the map, then how many
  modifiers (between a minimum and a maximum, 1 to 6 by default), then which ones.
- **Only what the game already has**: its maps and its released modifiers. Unreleased modifiers left
  in the game files are never drawn.
- **No impossible pair**: modifiers the game never puts together are not drawn together.
- **Mystery contract**: objective and danger level shown on the card, to choose the equipment; map
  and modifiers stay "???" until the arrival. **Full random contract**: everything is "???".
- **Host only**, if the tests confirm it. The game's save is never touched.

## Roadmap

1. Read-only diagnostic (done)
2. Random draw applied to an existing contract (done)
3. Mystery card on both boards (done)
4. Hidden map and modifiers, revealed on arrival (done)
5. Mystery contract and full random contract side by side (current step)
6. Multiplayer tests, then GitHub release and Nexus Mods

## How it works (0.5)

- **The cards**: when the host's game makes its list of 20 contracts, the mod adds two more. Each is
  a copy of one of the 20 (objective, danger level and respawns go together), without its modifiers;
  the two are drawn separately. Plan B if the game draws no card for them: the last contracts of
  the list become ours.
- **The draw**: the chosen contract is kept by the game's own game instance, which survives the
  level change; the mission copies it on arrival. When the shuttle leaves the lobby, about 30 s
  before the level change, the mod writes the map, the modifiers and the bounty in it.
- **The secret**: the boards show the mystery contract as "Mystery contract", location "???" without
  its picture, "Modifiers: ???" and a bounty like "3750+" (the modifiers can only raise it). On
  arrival, the shuttle's screen shows the drawn contract as usual.
- **Full random contract**: objective, danger level, respawn tickets and bounty are "???" too, on the boards and in the brief (Tab) of the lobby.
- **Boarding screens**: from the choice of the mystery contract to the arrival, the mod looks once per
  second at the screens in front of the shuttle's seats and hides their destination and location.
- **Capture contracts** need the shuttle's containment cell: while the host has not unlocked it,
  a contract drawn as a capture is drawn again as something else.
- The other contracts are left alone. Host only.
- Never drawn together: no category 1 weapon + no category 2 weapon, low power + unstable power.
- Destruction contracts stay on the HSS Hawking: none has been seen on HGC Stormrock.
- On arrival the mod reads the mission's contract and logs `RESULT` in `MysteryContract.log`.

Settings (`config.lua`): `mysteryContract` and `fullRandomContract` (each card on or off), `minModifiers`, `maxModifiers`, `modifiers` (leave some out of the draw),
`language` ("auto", "en" or "fr"), `testNoCapture` (tests only: as if the cell was locked), `testOtherMap` (tests only: always another map than the one of
the copied contract), `enabled`.

| Modifier | Bounty | Modifier | Bounty |
|---|---|---|---|
| Power activated | +200 | No explosive item | +300 |
| Low power | +300 | Paid ammo and healing | +400 |
| Unstable power | +800 | No map | +500 |
| No category 1 weapon | +500 | Single-use capsules | +400 |
| No category 2 weapon | +500 | Sentry turrets | +500 |
| No weapon beep | +300 | | |

## Known limits

- Multiplayer not tested. A player without the mod should see an ordinary card with a map that means
  nothing: the texts are drawn by each player's own game.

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
mods/MysteryContract/       the mod
tools/                      install.bat (copy), install-dev.bat (link), uninstall.bat, find-mods.bat
.github/workflows/          release.yml: a pushed tag vX.Y.Z builds the release zip
```

## Changelog

_No release yet._ Development versions:

- **0.5.1** — multiplayer: the other players with the mod saw the drawn contract during the flight
  (the draw is made by the host and reaches them at once): "???" now until the arrival, as for the host.
- **0.5.0** — two contracts on the boards, the mystery one and a full random one, instead of the
  `totalMystery` option. `testNoCapture`, to test the draw without the containment cell.
- **0.4.4** — boarding screens: the location is hidden, no longer the word "Location" itself.
- **0.4.3** — the "Boarding" screens in front of the shuttle's seats showed the destination and the
  location of the copied contract: "???" now, until the arrival.
- **0.4.2** — the brief of the lobby (top left of the screen, Tab) showed the place and the bounty of
  the copied contract: "???" now, until the arrival.
- **0.4.1** — crash fix: the delayed work ran on another thread (`ExecuteWithDelay`), in the same Lua
  memory as the hooks; the game closed when both ran at once (v0.4.0, in the lobby). Every timer now
  runs on the game's thread (`ExecuteInGameThreadWithDelay`), one at a time per screen.
- **0.4.0** — `totalMystery` option; the map pictures are darkened instead of removed (the light
  background of the frames showed); no capture without the containment cell.
- **0.3.0** — the boards show "Mystery contract" and "???" (card, contract page, accepted contract,
  map page), in English or French like the game.
- **0.2.0** — one mystery contract added to the boards, the others are ordinary again; objective
  and danger level drawn with the list; the bounty follows the drawn modifiers.
- **0.1.0** — first version: the map, the number of modifiers and the modifiers are drawn when the
  shuttle leaves, written in the chosen contract and checked on arrival. Applies to every contract.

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
