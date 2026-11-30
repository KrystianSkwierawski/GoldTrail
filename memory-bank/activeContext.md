# Project status and verification

## Gold Trail 1.5.0

The November 28, 2026 repository update ranks learned and unlearned recipes. A probe using the installed SkillUp Forever 1.15.0 dataset found 2,327 candidates across 13 skills before checking item binding and prices. Trainer locations and observed skill requirements come from 387 recipe spells in the pinned EG Link WoW Forever snapshot. Data from [Efficient Games](https://efficient.games), licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), condensed and indexed by recipe spell. [Pinned input builds](https://github.com/JIVESCORP/eg-link-output-wowf/tree/62b0bbc6786fb719ace03c57b39f3255e908f06f/data/wowf).

Mooncloth requires Tailoring 230, two Felcloth, and a moonwell. The catalog uses a 95-hour cooldown from the Forever client data. Qia sells Pattern: Mooncloth in Everlook, Winterspring. [WoW Forever recipe](https://www.wowhead.com/forever/spell=18560/mooncloth) and [pattern](https://www.wowhead.com/forever/item=14526/pattern-mooncloth).

The Lua regression simulates opening Tailoring, learning Mooncloth with incomplete schematic data, meeting the station requirement, and returning from an active cooldown. The catalog test covers faction-specific trainers, unlearned recipes, and source fallbacks. Live prices, client requirements, and the ranking UI remain unverified.

The November 29 follow-up adds crafting filters, a selectable URL field, and AH supply and demand details. Seven Lua suites and 16 Node tests passed. A live import for EU PvP Alliance loaded 7,235 items in a temporary addon copy. In-game clipboard behavior, layout, and the delivery of auction and mailbox events remain to be checked.

On November 30, the installed SkillUp Forever 1.15.6 data yielded the same 2,055 recipe candidates with and without ItemTree Professions 1.3.0, before item binding and price checks. Both runs identified 118 recipes with a specialization requirement and three with an unconfirmed specialization. Seven Lua suites and 19 Node tests passed, including delayed item data, trainer and source updates, and competing auction imports. Live delivery of those events still needs an in-game check.

## Gold Trail 1.4.0

The repository release checked on November 27, 2026 separates a practical one-hour recommendation score from mean loot value. The Forever snapshot contains 1,743 NPCs with loot or spatial records, including 1,060 with per-kill item observations. Of 4,496 solo NPC–item rates, 587 meet the sample and source-agreement requirements before prices and pace. There are 542 additional opened-window rows. The Classic 1.12 reference contains 285,170 NPC–item pairs and 6,457 outdoor population records.

The four elemental routes reported by the player require a measured loop. The current Forever snapshot has spatial evidence for Whirlwind Stormwalker and Whirlwind Ripper. Swirling Vortex has one recorded kill and zero opened corpses. Whirlwind Shredder has no qualifying Forever record in this import. None supplies a sustained kill rate. The checked-in verification exercises all four route IDs with the packaged data. [Pinned Forever inputs](https://github.com/valcheffnet/DropTables/tree/ff0b214a4b1ce19e5f73f771ee4ee7deee68d292/data)

The November 28 regression run passed four Lua suites in Fengari and eleven Node.js tests on Windows. Coverage includes shared hunting and skinning loot, camp supply outside the hunting level range, rejecting an incompatible installed loot schema and restarting a synchronizer after forced termination. A separate offline level-35 Horde probe using positions from the installed QuestieDB 1.1.4 and simulated prices evaluated 696 mob routes on classic-world zone maps. All four reported species withheld the hourly result. Live AH prices, current layer populations and in-client display remain unverified. This release was prepared in the repository.

## Gold Trail 1.3.0 history

The addon is named Gold Trail, with a `GoldTrail` folder, `GoldTrail.toc` manifest, and `GoldTrailCharDB` per-character SavedVariables. The ranking, diagnostics, commands, source comments, and documentation are in English. See the [player instructions](../Instructions.txt) for the upgrade procedure and the `/goldtrail` commands.

| Location | Contents |
| --- | --- |
| `C:\Users\pc\source\repos\GoldTrail` | Working repository, Lua sources under `src`, manifest, player instructions, tests, and memory bank. |
| `C:\Games\World of Warcraft\_forever_\Interface\AddOns\GoldTrail` | Addon copy loaded by the game. |

On November 26, 2026, both Lua regression suites passed in Fengari and all seven Node.js tests passed. The earlier 1.3.0 installation matched all 14 files before the move to `src`. It preserved the existing character's save and backup under their new filenames, with translated cached requirement labels.

At the November 26 comparison, the installed copy reported version 1.3.0 and loaded 12 source files from the addon root. All 12 matched the corresponding repository files under `src` by SHA-256 at that time. The installed `GoldTrail.toc` and `Instructions.txt` differed from their repository versions.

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
lua tests/recommendations.lua
lua tests/mob-research.lua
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
| With SkillUp Forever enabled, select an unlearned recipe and Mooncloth in Crafting. | The selected row shows potential profit, red unmet requirements and a learning source when available. Mooncloth displays one craft per 95 hours, Tailoring 230, the moonwell and Qia in Everlook. |
| Combine Crafting filters and select an entry. Choose a Wowhead link and press Ctrl+C. | The list starts on page one with matching recipes. The clipboard contains the selected address. |
| Import a snapshot for the character's auction house. After reloading, select a listed recipe output and check the same item in the AH and mailbox. | Details show the selected market and snapshot age, estimated 24-hour sales, and separate local observations when available. |

Record the client version, character level, and profession with test results. For route performance observations, include elapsed time, target count, and competition.
