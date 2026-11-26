# Model and design decisions

## Comparison units

Each route shows a result for **60 minutes**. Each recipe shows a result for **one feasible batch**, alongside the profit per craft and gold needed for purchases. The ranking displays these units with the results. Route descriptions indicate combat or PvP risk. Expected proceeds account for random drops and the assumed auction house sell-through rate.

## Farming rate and loot

- Mob search queries the QuestieDB NPC database for Forever. Its range starts four levels below the character and ends two, three, or four levels above, depending on the selected limit. A route targets a cluster of NPC spawns in one area. Routes in opposing faction territory carry a warning. Matching routes can still use personal measurements taken on older routes.
- Loot comes from Everloot and Efficient Games observations via Drop Tables, plus Classic estimates. The import keeps records from both Forever sources for distinct NPC and item pairs. When the same pair appears in both sources, it uses the EG Link per-kill chance. Everloot frequencies based on opened loot windows appear separately, and a labeled Classic estimate can price that item per kill. Selected route details show each priced item's sale price and contribution. A route without any per-kill drop chances has no hourly estimate.
- A measured `/goldtrail rate` applies to the selected route and takes precedence. With `/goldtrail camp`, target count divided by full loop time gives an availability cap. The ranking uses the lower of the level-adjusted rate and the camp cap. Four mobs every ten minutes cap the estimate at 24 kills per hour. Measurements include searching, running, and waiting for respawns.
- `measureCamp` marks a route that needs a measurement before getting an hourly result. Missing measurements yield `nil`. A measured zero yields 0 even when loot prices are missing. `campKey` lets hunting and skinning a target share an availability measurement. Each method keeps a separate measured rate.
- Item value per attempt is drop chance × average quantity per successful drop × expected sale price. Skinning adds the value of regular mob loot to the value of skinning drops and multiplies the sum by the number of animals skinned per hour.
- When adding a route, record each loot table's data source and rate assumptions. Classic Era data and Forever observations can differ. The estimate covers the listed items and excludes travel and repairs.

## Pricing and crafting

- The game client supplies vendor sell prices. Auctionator is an optional source of auction house quotes. The model includes quotes of known age up to seven days old. Market mode compares the vendor price with the auction price after a 5% cut. By default, 70% of units listed sell at auction and the rest go to vendors. Change the rate with `/goldtrail sellthrough`. The estimate excludes lost deposits.
- Selling crafted items and buying reagents are separate calculations. Purchase planning considers full bundles from unlimited vendor stock sold for gold, and auctioned units with a price quote. A single basket can include offers from several visited vendors. Required cash covers full bundles, while crafting cost reflects the materials consumed. Materials in bags are valued at replacement cost.
- Crafting plans use known recipes with available output and reagent data. The default cap is five crafts per batch. The plan uses bag contents, available gold, minimum item yield, and cooldowns. After a craft, the addon checks its cooldown immediately and again after a short delay, including after the player closes the profession window. Each recipe on a shared cooldown requires an independent confirmation from the game API.
- `GoldTrailCharDB` stores recipes, vendor offers, route measurements, and estimate settings for each character. Preserve compatibility with older data layouts, including the original single-offer vendor format. The player instructions describe how to carry this data over when upgrading from the previous addon folder.
