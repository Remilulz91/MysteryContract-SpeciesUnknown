# Mystery Contract — Species: Unknown

![Mystery Contract](media/MysteryContract_header_1300x372.png)

**A contract you accept without knowing what awaits you.** Extra contracts on the contract boards:
pick an objective and a danger level, and the map and the modifiers are drawn at random when the
shuttle leaves, secret until you land. Or take the 100% random one. Fifth mod of the series, after
[Allied Defense](https://www.nexusmods.com/speciesunknown/mods/22),
[LightSense](https://www.nexusmods.com/speciesunknown/mods/21),
[Skill Tree](https://github.com/Remilulz91/SkillTree-SpeciesUnknown) and
[Name Swap](https://github.com/Remilulz91/NameSwap-SpeciesUnknown).

> **UE4SS Lua**, no Unreal Engine tooling required.
> Author: **Remilulz_91** — © 2026 Remilulz_91, all rights reserved.
>
> **Download:** [GitHub Releases](https://github.com/Remilulz91/MysteryContract-SpeciesUnknown/releases)
> · [Nexus Mods](https://www.nexusmods.com/speciesunknown/mods/41)

![The contracts](media/MysteryContract_contracts_1920x1080.png)

## The contracts

| | Mystery contract (one per objective) | 100% random contract |
|---|---|---|
| Objective | shown (extraction, elimination, capture, destruction) | ??? |
| Danger level | shown | ??? |
| Respawn tickets | shown | ??? |
| Map | ??? (destruction: always HSS Hawking) | ??? |
| Modifiers (1 to 6 by default) | ??? | ??? |
| Starting bounty | shown | ??? |
| Estimated bounty | ??? (it would give the modifiers away) | ??? |

Up to five extra cards (no. 21 to 25). A mystery contract is missing on a day when the game offers
no contract of that objective; the capture one is locked, like the game's own captures, while the
host has not unlocked the shuttle's containment cell. Everything is revealed when the mission loads. The bounty follows the drawn modifiers, as in the
game. Shown in English or French, like the game.

## Requirements

- Species: Unknown (UE 5.7)
- **RE-UE4SS experimental build** (the stable 3.0.1 release does not support UE 5.7),
  plus the UE5.7 signature file from Nexus ("UE4SS Signatures for Species Unknown").
- Mods are loaded through their `enabled.txt` file — no need to edit `mods.txt`.
- Installing any mod locks public lobbies (game rule since 0.25): solo / private games only.

## Multiplayer

- **The host draws the mission**: only the host needs the mod for it to work. Everyone lands on the
  same map, with the same modifiers and the same bounty (tested with a friend, with and without the mod).
- **To keep the surprise, every player needs the mod.** A player without it sees the copied
  contract on the boards (a map and a type that mean nothing, the draw has not happened yet), then
  the real mission as soon as the shuttle takes off.
- When a friend hosts, the mod must be installed on **their** PC for the extra contracts to appear.

## Install

### From a release (players)

1. Download `MysteryContract-vX.Y.Z.zip` from the
   [Releases page](https://github.com/Remilulz91/MysteryContract-SpeciesUnknown/releases) or Nexus Mods.
2. Extract it into the UE4SS `Mods` folder, e.g.
   `...\Species Unknown\SpeciesUnknown\Binaries\Win64\ue4ss\Mods\`
   so that you get `ue4ss\Mods\MysteryContract\enabled.txt` and `ue4ss\Mods\MysteryContract\Scripts\`.
3. Launch the game. `MysteryContract.log` appears in the mod folder.

### From the sources (development)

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

## How it works

- **The cards**: when the host's game makes its list of 20 contracts, the mod adds up to five. Each
  is a copy of one of the 20 (objective, danger level and respawns go together), without its
  modifiers: a mystery contract is copied from a contract of its own objective, the full random one
  from any contract. Each card is drawn separately. Plan B if the game draws no card for them: the last contracts of
  the list become ours.
- **The draw**: the chosen contract is kept by the game's own game instance, which survives the
  level change; the mission copies it on arrival. When the shuttle leaves the lobby, about 30 s
  before the level change, the mod writes the map, the modifiers and the bounty in it.
- **The secret**: the boards show a mystery contract as "Mystery contract" with its objective, its
  danger level and its respawn tickets; location "???" without its picture, "Modifiers: ???" and
  estimated bounty "???". On arrival, the shuttle's screen shows the drawn contract as usual.
- **Full random contract**: objective and respawn tickets are "???" too, on the boards and in the brief (Tab) of the lobby.
- **Boarding screens**: from the choice of the mystery contract to the arrival, the mod looks once per
  second at the screens in front of the shuttle's seats and hides their destination and location.
- **Capture contracts** need the shuttle's containment cell: while the host has not unlocked it,
  the random capture card is locked by the game, and the full random contract is never a capture.
- The other contracts are left alone. The game's save is never touched.
- Never drawn together: no category 1 weapon + no category 2 weapon, low power + unstable power.
- Destruction contracts stay on the HSS Hawking: the game has none on HGC Stormrock yet. One line to
  change (`DESTRUCTION_MAPS` in `draw.lua`) once it has.
- On arrival the mod reads the mission's contract and logs `RESULT` in `MysteryContract.log`.

Settings (`config.lua`): `randomExtraction`, `randomElimination`, `randomCapture`,
`randomDestruction`, `fullRandomContract` (each card on or off), `minModifiers`, `maxModifiers`, `modifiers` (leave some out of the draw),
`language` ("auto", "en" or "fr"), `enabled`. Tests only (leave them `false`): `testNoCapture` (as if
the cell was locked), `testOtherMap` (always another map than the one of the copied contract).

| Modifier | Bounty | Modifier | Bounty |
|---|---|---|---|
| Power activated | +200 | No explosive item | +300 |
| Low power | +300 | Paid ammo and healing | +400 |
| Unstable power | +800 | No map | +500 |
| No category 1 weapon | +500 | Single-use capsules | +400 |
| No category 2 weapon | +500 | Sentry turrets | +500 |
| No weapon beep | +300 | | |

## Known limitations

- Players without the mod see the copied contract before departure, then the real mission during
  the flight (see Multiplayer).
- The capture protection was tested with `testNoCapture`, not yet with a save where the cell is
  really locked.
- Destruction contracts are never sent to HGC Stormrock (none exists there in the game yet): the
  random destruction's map is "???" but always the HSS Hawking.
- Every game update may rename classes/functions: if the extra contracts are missing, look in
  `MysteryContract.log` for `HOOKS: ... not found` or `NOT CHANGED` lines.

## Project layout

```
mods/MysteryContract/         the mod
media/                        header and presentation images (Nexus, GitHub)
archive/MysteryContractDiag/  read-only diagnostic used to study the game (Ctrl+F1..F5), not shipped
tools/                        install.bat (copy), install-dev.bat (link), uninstall.bat, find-mods.bat
.github/workflows/            release.yml: a pushed tag vX.Y.Z builds the release zip
```

## Changelog

- **1.1.0** — the mystery contract becomes four: one per objective (extraction, elimination,
  capture, destruction). Objective, danger level and respawn tickets shown; map, modifiers and
  estimated bounty secret until you land. The 100% random contract does not change. A card is missing on a day
  when the game offers no contract of its objective. Idea: a friend's suggestion.
- **1.0.0** — first release. Two contracts on the boards (hangar and shuttle): the mystery contract
  (objective and danger level shown, map and modifiers secret) and the 100% random contract
  (everything secret). Map and 1 to 6 modifiers drawn when the shuttle leaves, bounty updated,
  everything revealed on arrival, including for the other players who have the mod. No capture
  without the containment cell. Tested in solo and in multiplayer (host + friend, with and without
  the mod) without crash. The test-only scan of the lobby screens (`SCAN` log lines) is removed.

Development versions:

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
