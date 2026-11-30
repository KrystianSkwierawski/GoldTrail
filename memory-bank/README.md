# Gold Trail memory bank

Gold Trail helps WoW Forever players find ways to earn gold that suit their characters. The ranking shows available activities, expected earnings, and the assumptions that drive each estimate. Each entry identifies the target or recipe, requirements, location, method, and risks.

| What you need | Where to look |
| --- | --- |
| Public project overview, screenshot, installation, and developer quick start | [Project README](../README.md) |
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
| Forever drops, money and sightings | [MobLoot.lua](../src/MobLoot.lua) imports EG Link solo counts and eligible native Drop Tables solo counts. Everloot supplies frequencies per opened window. The [Drop Tables data dictionary](https://github.com/valcheffnet/DropTables/blob/main/data/README.md) documents map cells, group size, coin and attribution. |
| Hotfixes affecting loot | The importer reads the [per-NPC reset dates](https://github.com/valcheffnet/DropTables/blob/main/data/loot-resets.json) in the same revision as the solo counts. Check [Blizzard's hotfix log](https://news.blizzard.com/en-us/article/24315281) for additional changes. |
| Population and respawns | [MobClassicLoot.lua](../src/MobClassicLoot.lua) includes outdoor Classic 1.12 population and timer references. A timed Forever loop measures how many targets the player can claim on the current layer. |
| Recipes available to a character, vendor prices, and auction prices | Use data read in Forever. The client reports available recipes and Auctionator supplies auction house quotes. |
| Auction house supply and estimated demand | [Auction House market data](https://auctionhouse.tk.gg/data/) compares Blizzard's hourly snapshots for one Forever market. The game client supplies partial search results and the character's loaded sale invoices separately. |
| Unlearned recipes and where to learn them | [SkillUp Forever's public recipe API](https://github.com/cjber/skillup-forever) gives the broader Forever catalog. [EG Link trainer observations](https://github.com/JIVESCORP/eg-link-output-wowf/tree/62b0bbc6786fb719ace03c57b39f3255e908f06f/data/wowf) supply named trainer offers. Recipe-item sources carried forward from Classic are labelled in the details. |
| Gaps in Forever data | Compare with [Wowhead's Classic Era database](https://www.wowhead.com/classic/database). [MobClassicLoot.lua](../src/MobClassicLoot.lua) contains loot estimates from [VMaNGOS for Classic 1.12](https://github.com/vmangos/core/releases/tag/db_latest). |

Resolve discrepancies using current Forever client data or the relevant Blizzard hotfix. Label each Classic record as an estimate or a lead to verify in Forever. Check the NPC or item ID and zone when comparing records. Limit searches to Forever, Classic Era, and Classic 1.12 reference data.

Record the game version, a link to the specific record, and the date checked. For loot observations, also record sample size and unit, such as kills or opened loot windows. If a source has no matching record, leave the data missing.

### How the ranking gets its data

The ranking matches the client, Auctionator and QuestieDB to the snapshot by NPC ID, item ID and zone map. The mob list distinguishes its conservative one-hour score from average proceeds. Wowhead provides a reference for checking individual records.

The WoW client loads external loot tables from addon files at login and on `/reload`. The external sync tool downloads Forever observations from Everloot and Drop Tables. With `--watch`, it runs every hour. If the download fails, the previous valid file remains in place. See the [player instructions](../Instructions.txt) for commands.

## Code map

| File | Responsibility |
| --- | --- |
| `GoldTrail.toc` | Client interface version, addon version, dependencies, per-character SavedVariables, and load order. |
| `src/Routes.lua` | Target catalog, routes, requirements, loot tables, data sources, and rate assumptions. |
| `src/MobEvidence.lua` | Joins per-kill loot, opened-window observations, coin and historical references. |
| `src/MobLocations.lua`, `src/MobCatalog.lua` | Matches sightings to local positions, checks supply and builds outdoor routes for the character. |
| `src/Character.lua` | Character profile, professions and ranks, known recipes, reagents, and cooldowns. |
| `src/RecipeCatalog.lua`, `src/RecipeSources.lua`, `src/RecipeCatalogMetadata.lua` | Recipe lookup, observed trainer offers, learning sources, seasonal exclusions and specialization requirements. |
| `src/Market.lua` | Vendor sell prices, Auctionator quotes, saved vendor offers, and the cost of the material basket. |
| `src/AuctionEvidence.lua` | Auction listings, estimated market sales and personal sale invoices shown in crafting details. |
| `src/Ranking.lua` | Selection of available methods, calculations, and explanation of each result. |
| `src/Window.lua` | Ranking window, selected entry details, sale mode, and minimap button. |
| `src/Main.lua` | SavedVariables initialization, game events, ranking refresh, and `/goldtrail`. |

Record calculation changes and their rationale in the model. After verifying a release, update the date, test coverage, and open checks in the project status. Keep player instructions in `Instructions.txt`.

The English project README was added for players discovering the addon and for developers evaluating the project. Revisit it when a change affects installation, integrations, player-facing behavior, architecture, or test commands. Check that the version and screenshot still represent the addon when updating it for a release.
