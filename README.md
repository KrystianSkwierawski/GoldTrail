# Gold Trail

Gold Trail helps WoW Forever players decide where to farm and what to craft. The addon estimates **earnings for one hour** of hunting or gathering and **profit for one crafting batch**, using your character's level, professions, materials, and prices. Select a result to see which drops or purchases account for the gold.

**Version 1.5.0** targets WoW Forever interface `16001`.

![Tailoring ranking with Woolen Reagent Bag selected. The detail panel shows estimated profit, required skill, and where to buy materials.](docs/screenshots/crafting-ranking.png)

*With the prices and sell-through setting shown, a batch of five Woolen Reagent Bags has an estimated profit of 9g 34s 30c.*

## Install and open the addon

Gold Trail runs directly in the game. All companion addons are optional.

1. Download `GoldTrail-1.5.0.zip` under **Assets** on the [1.5.0 release page](https://github.com/KrystianSkwierawski/GoldTrail/releases/tag/1.5.0), or [build a ZIP from your checkout](#build-a-release-zip). Extract it into `_forever_/Interface/AddOns/` under your World of Warcraft installation. The manifest should end up at `_forever_/Interface/AddOns/GoldTrail/GoldTrail.toc`.
2. Enable **Gold Trail** under **AddOns** at character selection. Log in and enter `/gt` or `/goldtrail`, or click the coin on the minimap.
3. Open each crafting profession window to load your recipes and cooldowns. Visit a reagent vendor to record their prices and pack sizes. If you use **Auctionator**, run a **Full Scan** at the auction house. Gold Trail uses auction quotes up to seven days old.

## Build a release ZIP

From the repository root, run the script with Windows PowerShell:

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\tools\build-release.ps1
```

The execution policy option applies only to this PowerShell process.

The script reads the version and addon file list from `GoldTrail.toc` and writes `dist/GoldTrail-<version>.zip`. The archive contains a single `GoldTrail/` folder with the manifest, game files, player guide, and MIT license. Extract it into `_forever_/Interface/AddOns/` using the same steps as the release download.

## Reading the ranking

- In **Mobs**, the hourly average includes rare drops. A separate score favors drops you can reasonably expect to see more than once during the hour. Start with the built-in routes, or enable **QuestieDB for Forever** to find camps in your level range. For camps with uncertain spawns, record a timed loop to get an hourly estimate.
- **Gathering** matches mining, herbalism, and skinning routes to your level and profession skill. Skinning includes both the creature's regular loot and its hide. On hunting and skinning routes, **Show on Map** marks the stops. **Shortest Path Forever** can guide you between them.
- In **Crafting**, choose a profession or use **My professions** to show the ones your character has trained. **Skill requirements met** includes unlearned recipes when your rank and specialization qualify. Use **Any skill requirements** to include recipes with an unconfirmed requirement. **SkillUp Forever** adds recipes outside your profession book. The shopping list combines vendor packs and auction purchases, and values materials already in your bags at replacement cost.

### Adjust estimates for your character

| In game | Effect |
| --- | --- |
| Select a mob route and enter `/gt camp 4 10` | Four targets per ten-minute loop cap the automatic pace at 24 kills per hour. Count time spent running and waiting. If you previously set a personal rate, `/gt rate auto` restores the camp cap. |
| `/gt batch 3` | Plan up to three crafts per batch. The default is five. Available gold and recipe cooldowns can lower the count. |
| `/gt sellthrough 50` | Assume half the units listed at auction sell. Market mode defaults to 70%, deducts a 5% auction cut on sales, and values unsold units at the vendor price. Click **Sales: Market** to switch to vendor-only sales. |

For the full command list, upgrades from SzlakZlota, and optional imports of auction supply and estimated sales for your market, see the [player guide](Instructions.txt).

## How the ranking is calculated

- **Mob farming.** Gold Trail estimates the value of a kill from coin, drop chances, quantities, and expected sale prices, then multiplies it by expected kills per hour. The pace accounts for your level and the camp's spawn and respawn estimates or your own timed loop. The recommendation score gives more weight to repeatable drops.
- **Gathering.** Your level and profession skill determine which routes fit. The hourly estimate combines the expected pace with the value of the resources. Skinning also counts the creature's regular loot.
- **Crafting.** Gold Trail compares the expected proceeds from a batch with the cost of replacing its materials. It uses vendor offers and Auctionator quotes when available. Profession rank, specialization, learned recipes, cooldowns, and available gold determine what you can craft and how many. The addon also shows potential profit for unlearned recipes.

The addon ships with snapshots derived from WoW Forever loot observations, with labeled Classic 1.12 estimates where needed. Optional integrations add NPC positions from QuestieDB for Forever and recipe data from SkillUp Forever. The game supplies character and vendor data. The [game knowledge base](memory-bank/README.md#game-knowledge-base) lists the sources, including Wowhead as a reference for checking individual records.

## Architecture

The game runs the addon in Lua. The manifest sets the module load order, and WoW passes each module the same addon table. Node.js tools prepare data outside the client. WoW reads those snapshots at login or on `/reload`. The in-game **Refresh** button recalculates with the data already loaded.

| Responsibility | Where to look |
| --- | --- |
| Import Forever loot observations and trainer records. Keep drops per kill distinct from drops per opened loot window, and label Classic 1.12 references used to fill gaps. | [Import tools](tools/) · [Mob evidence](src/MobEvidence.lua) |
| Handle game events and read the character's professions. WoW persists recipes, vendor offers, settings, and route measurements per character in `GoldTrailCharDB`. | [Manifest](GoldTrail.toc) · [Events](src/Main.lua) · [Character](src/Character.lua) |
| Price loot and materials, then combine those values with a farming pace or batch size. The mob score uses the lower bound of a 95% Wilson interval for observed drops per kill. | [Market](src/Market.lua) · [Ranking](src/Ranking.lua) |
| Display results in native WoW frames and place numbered pins on the world map using an XML template. | [Ranking window](src/Window.lua) · [Map](src/FarmMap.lua) · [Pin template](src/FarmMap.xml) |

The [model notes](memory-bank/systemPatterns.md) explain the scoring and pricing rules. The [game knowledge base](memory-bank/README.md#game-knowledge-base) records the sources used to check them.

## Run the tests

From the repository root in PowerShell, use **Node.js 22.13+** for the importer tests, which use the built-in SQLite module, and **Lua 5.3** for the addon tests. You can substitute the Fengari CLI (`fengari`) for `lua`.

```powershell
node --test tests/*.test.cjs
if ($LASTEXITCODE -ne 0) { throw "Importer tests failed" }

foreach ($suite in Get-ChildItem tests -Filter '*.lua') {
    lua $suite.FullName
    if ($LASTEXITCODE -ne 0) { throw "Test failed in $($suite.Name)" }
}
```

The Lua suites exercise ranking, crafting, and UI behavior with simulated WoW APIs. The Node.js tests exercise the data importers with fixtures. Clipboard behavior and auction and mailbox events still need verification in the live client. [In-game checks](memory-bank/activeContext.md#in-game-checks)

## License

Gold Trail is distributed under the [MIT License](LICENSE).
