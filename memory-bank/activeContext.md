# Project status and verification

## Gold Trail 1.3.0

The addon is named Gold Trail, with a `GoldTrail` folder, `GoldTrail.toc` manifest, and `GoldTrailCharDB` per-character SavedVariables. The ranking, diagnostics, commands, source comments, and documentation are in English. See the [player instructions](../Instructions.txt) for the upgrade procedure and the `/goldtrail` commands.

| Location | Contents |
| --- | --- |
| `C:\Users\pc\source\repos\GoldTrail` | Working repository, Lua sources under `src`, manifest, player instructions, tests, and memory bank. |
| `C:\Games\World of Warcraft\_forever_\Interface\AddOns\GoldTrail` | Addon copy loaded by the game. |

On November 26, 2026, both Lua regression suites passed in Fengari and all seven Node.js tests passed. The earlier 1.3.0 installation matched all 14 files before the move to `src`. It preserved the existing character's save and backup under their new filenames, with translated cached requirement labels.

The installed copy still reports version 1.3.0 and loads its 12 source files from the addon root. All 12 match the corresponding repository files under `src` by SHA-256. The installed `GoldTrail.toc` and `Instructions.txt` differ from their repository versions. In-client behavior remains unverified.

## Updating the copy in WoW Forever

The project owner decides when repository changes go into the game. Copy files into the AddOns directory only after an explicit request to install or update the addon in WoW Forever. Code changes, tests, and commits belong in the repository.

To check whether the installed copy is current, read the version in `GoldTrail.toc` and compare SHA-256 hashes for the manifest, its listed modules, and `Instructions.txt`. Use the same comparison after a requested update.

## Historical baseline from November 25, 2026

Version **1.0.1** targeted WoW Forever interface **16001**. Its catalog contained 27 hunting routes and 23 gathering routes, including six skinning routes. The crafting list came from each character's known recipes. Scarlet Spellbinder and Toxic Horror required a camp or personal rate measurement before showing hourly results. SHA-256 comparison confirmed that all eight installed files matched the 1.0.1 source files.

## Historical verification from November 26, 2026

Version **1.1.0** added editable route settings, a reset to automatic estimates across routes, and a map with 87 approximate stops across 27 hunting and six skinning routes. With Shortest Path Forever active, the map button passed the stops to it in travel order. Lua tests simulated SavedVariables, map behavior, and the Shortest Path Forever API.

Version **1.2.0** added QuestieDB routes, a configurable upper mob level limit, and loot estimates using Forever observations and Classic data. For that version, Lua regression tests with simulated WoW APIs passed in Fengari and importer tests passed in Node.js. Run the tests from the repository root.

```sh
lua tests/regressions.lua
lua tests/profession-cache.lua
node --test tests/*.test.cjs
```

Coverage includes the camp cap, custom rate precedence, an empty camp, a shared cap for hunting and skinning QuestieDB crocolisks, migration of older measurements, combined regular and skinning loot, older vendor offers, and bundle combinations. Crafting coverage includes closing the profession window immediately after crafting, delayed shared cooldowns, missing availability confirmations, and resuming estimates after a known cooldown expires.

## In-game checks

| Check | Expected result |
| --- | --- |
| Open a crafting profession, scan the auction house in Auctionator, and enter `/goldtrail`. | Known recipes and routes match the character. Each entry explains its price sources and comparison unit. |
| On a character eligible for the Scarlet Spellbinder route, select it and enter `/goldtrail camp 4 10`. | Details show a cap of 24 targets per hour. Compare it with a measured rate after several runs on the current layer. |
| Save custom rates for two routes and click “Reset all routes.” | After confirmation, both routes return to automatic estimates. |
| Select a mob route and click “Show on Map.” Repeat with Shortest Path Forever and OpenMap enabled. | The map shows farming stops. Shortest Path Forever guides you between them. Reopening the map preserves route progress. |
| Craft a recipe with a shared cooldown, close the profession window immediately, and check the ranking. | The ranking withholds estimates for recipes on cooldown. A recipe with an unconfirmed cooldown prompts you to reopen its profession window. |

Record the client version, character level, and profession with test results. For route performance observations, include elapsed time, target count, and competition.
