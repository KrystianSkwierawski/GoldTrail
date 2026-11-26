# Gold Trail memory bank

Gold Trail helps WoW Forever players find ways to earn gold that suit their characters. The ranking shows available activities, expected earnings, and the assumptions that drive each estimate. Each entry identifies the target or recipe, requirements, location, method, and risks.

| What you need | Where to look |
| --- | --- |
| How the ranking estimates rates, values loot, and plans purchases | [Model and design decisions](systemPatterns.md) |
| Release history, verification commands, and in-game checks | [Project status and verification](activeContext.md) |
| Where to check WoW Forever data and when to refer to Classic | [Game knowledge base](#game-knowledge-base) |
| How to install Gold Trail, open the ranking, and use commands | [Player instructions](../Instructions.txt) |

## Game knowledge base

| What you need | Source |
| --- | --- |
| IDs and descriptions for items, NPCs, zones, quests, and recipes | Start with [Wowhead's WoW Forever database](https://www.wowhead.com/forever/database). Check the game version when following a link from comments or search results. |
| Changes to mechanics, recipes, and loot | Check [Blizzard's WoW Forever hotfixes](https://worldofwarcraft.blizzard.com/en-us/news/24315281/wow-forever-hotfixes-november-25-2026) and the behavior of the current client. |
| Mob levels and locations for routes | [MobCatalog.lua](../src/MobCatalog.lua) reads QuestieDB data for Forever. Verify target locations and availability in-game. |
| Forever drop chances and stack sizes | [MobLoot.lua](../src/MobLoot.lua) records observations from [Efficient Games](https://efficient.games) via [Drop Tables](https://github.com/valcheffnet/DropTables) and [Everloot](https://everloot.app). EG Link reports per-kill chances, while Everloot reports proportions of opened loot windows. |
| Recipes available to a character, vendor prices, and auction prices | Use data read in Forever. The client reports available recipes and Auctionator supplies auction house quotes. |
| Gaps in Forever data | Compare with [Wowhead's Classic Era database](https://www.wowhead.com/classic/database). [MobClassicLoot.lua](../src/MobClassicLoot.lua) contains loot estimates from [VMaNGOS for Classic 1.12](https://github.com/vmangos/core/releases/tag/db_latest). |

Resolve discrepancies using current Forever client data or the relevant Blizzard hotfix. Label each Classic record as an estimate or a lead to verify in Forever. Check the NPC or item ID and zone when comparing records. Limit searches to Forever, Classic Era, and Classic 1.12 reference data.

Record the game version, a link to the specific record, and the date checked. For loot observations, also record sample size and unit, such as kills or opened loot windows. If a source has no matching record, leave the data missing.

### How the ranking gets its data

The ranking reads the game client, Auctionator, and QuestieDB when it recalculates. It joins loot observations by NPC ID and item ID. It uses Forever observations per kill when available and can fall back to labeled Classic estimates. Wowhead serves as a reference for checking individual records.

The WoW client loads external loot tables from addon files at login and on `/reload`. The external sync tool downloads Forever observations from Everloot and Drop Tables. With `--watch`, it runs every hour. If the download fails, the previous valid file remains in place. See the [player instructions](../Instructions.txt) for commands.

## Code map

| File | Responsibility |
| --- | --- |
| `GoldTrail.toc` | Client interface version, addon version, dependencies, per-character SavedVariables, and load order. |
| `src/Routes.lua` | Target catalog, routes, requirements, loot tables, data sources, and rate assumptions. |
| `src/Character.lua` | Character profile, professions and ranks, known recipes, reagents, and cooldowns. |
| `src/Market.lua` | Vendor sell prices, Auctionator quotes, saved vendor offers, and the cost of the material basket. |
| `src/Ranking.lua` | Selection of available methods, calculations, and explanation of each result. |
| `src/Window.lua` | Ranking window, selected entry details, sale mode, and minimap button. |
| `src/Main.lua` | SavedVariables initialization, game events, ranking refresh, and `/goldtrail`. |

Record calculation changes and their rationale in the model. After verifying a release, update the date, test coverage, and open checks in the project status. Keep player instructions in `Instructions.txt`.
