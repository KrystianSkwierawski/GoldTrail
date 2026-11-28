local _, A = ...

local desolaceWind = "These elementals are scattered through Desolace. Count this species over full loops on your layer, including time spent searching and waiting."
A.mobCampMeasurements = {
    [7132] = "The loop covers two pools. Other players can clear both before you return.",
    [4494] = "The target spawns at one tower. After clearing the area, wait for Scarlet Spellbinders to respawn.",
    [11576] = desolaceWind, -- Whirlwind Ripper
    [11577] = desolaceWind, -- Whirlwind Stormwalker
    [11578] = desolaceWind, -- Whirlwind Shredder
    [9377] = "Swirling Vortex locations are spread across the Shimmering Flats. Time several complete loops to establish their availability on your layer.",
}

-- Pace estimates assume a quiet hour and include running the loop and looting.
-- AHledger (ahledger.com/wow-forever/npcs/) and Forever Drop Rate
-- (foreverdroprate.com) use player observations as of November 24, 2026.
-- ItemTree provides Classic Era reference data and Forever observations.
-- Mining pace counts each successful gather, including repeat gathers from the same vein.
-- Other routes count each kill, herb gathered, or animal skinned.
local wetlandCrocoliskLoot = {
    { id = 3667, chance = 0.594, qty = 1 }, -- Tender Crocolisk Meat
    { id = 770, chance = 0.551, qty = 1 }, -- Pointy Crocolisk Tooth
}
local plaguebatLoot = {
    { id = 11395, chance = 0.28, qty = 1 }, -- Bat Ear
    { id = 11402, chance = 0.27, qty = 1 }, -- Sleek Bat Pelt
    { id = 11403, chance = 0.27, qty = 1 }, -- Large Bat Fang
}

A.routes = {
    {
        id = "northshire-young-wolf", name = "Wolf Fangs and Pelts in Northshire", kind = "mob", targetId = 299,
        min = 1, mobLow = 1, mobHigh = 1, faction = "Alliance", pace = 48,
        place = "Elwynn Forest · Northshire Valley",
        action = "Loop through the trees and clearings along the road west of Northshire Abbey. Kill Young Wolves and sell their fangs, claws, and pelts back at the abbey.",
        requirements = "Access to Northshire. Suitable from level 1 without a profession.",
        risk = "Stay clear of the kobold camp and the fields across the river.",
        outputs = {
            { id = 7073, chance = 0.379, qty = 1 }, -- Broken Fang
            { id = 7074, chance = 0.378, qty = 1 }, -- Chipped Claw
            { id = 4865, chance = 0.37, qty = 1 }, -- Ruined Pelt
        },
        source = "Classic Era drop rates (Keldurn, NPC 299). Vendor trash observed in Forever (ItemTree). Estimated pace.",
    },
    {
        id = "coldridge-young-wolf", name = "Coldridge Valley Wolves", kind = "mob", targetId = 705,
        min = 1, mobLow = 1, mobHigh = 1, faction = "Alliance", pace = 47,
        place = "Dun Morogh · Coldridge Valley",
        action = "Head through the trees from Anvilmar toward the center of the valley. Circle the clearing, kill Ragged Young Wolves, and return to the Anvilmar vendor.",
        requirements = "Access to Coldridge Valley. Pick off individual wolves in the snow.",
        risk = "Avoid the trogg cave and troll camps at the outer edges of the valley.",
        outputs = {
            { id = 7073, chance = 0.39, qty = 1 }, -- Broken Fang
            { id = 7074, chance = 0.38, qty = 1 }, -- Chipped Claw
            { id = 4865, chance = 0.38, qty = 1 }, -- Ruined Pelt
        },
        source = "Vendor trash confirmed in Forever (ItemTree). Classic Era drop-rate model. Estimated pace.",
    },
    {
        id = "shadowglen-thistle-boar", name = "Boars Around Aldrassil", kind = "mob", targetId = 1984,
        min = 1, mobLow = 1, mobHigh = 2, faction = "Alliance", pace = 46,
        place = "Teldrassil · Shadowglen",
        action = "Circle the clearing around Aldrassil and kill Young Thistle Boars along the treeline. Return along the outer edge of the clearing.",
        requirements = "Access to Shadowglen. Collect tusks and ruined pelts to sell to a vendor.",
        risk = "At level 1, stay in the open grove. The woods farther in contain spiders and grell camps.",
        outputs = {
            { id = 7098, chance = 0.48, qty = 1 }, -- Splintered Tusk
            { id = 4865, chance = 0.49, qty = 1 }, -- Ruined Pelt
        },
        source = "Vendor trash confirmed in Forever (ItemTree). Classic Era drop-rate model. Estimated pace.",
    },
    {
        id = "trials-mottled-boar", name = "Boar Tusks in the Valley of Trials", kind = "mob", targetId = 3098,
        min = 1, mobLow = 1, mobHigh = 2, faction = "Horde", pace = 48,
        place = "Durotar · Valley of Trials",
        action = "Head out of The Den and loop through the open ground between the road and the valley walls. Kill Mottled Boars and return to the vendor by The Den.",
        requirements = "Access to the Valley of Trials. Suitable for level 1 characters without a profession.",
        risk = "Start with boars in the open and avoid the Burning Blade cave.",
        outputs = {
            { id = 7098, chance = 0.489, qty = 1 }, -- Splintered Tusk
            { id = 4865, chance = 0.486, qty = 1 }, -- Ruined Pelt
        },
        source = "Vendor trash confirmed in Forever (ItemTree). Classic Era drop-rate model. Estimated pace.",
    },
    {
        id = "red-cloud-plainstrider", name = "Feathers on Red Cloud Mesa", kind = "mob", targetId = 2955,
        min = 1, mobLow = 1, mobHigh = 2, faction = "Horde", pace = 46,
        place = "Mulgore · Red Cloud Mesa, fields beyond Camp Narache",
        action = "From Camp Narache, make a short loop through the meadow between the tents and the northbound road. Kill regular Plainstriders and sell their feathers and eggshells.",
        requirements = "Access to Red Cloud Mesa. A basic weapon is enough.",
        risk = "Avoid the fences and Bristleback guards in the southeast of the mesa.",
        outputs = {
            { id = 7096, chance = 0.486, qty = 1 }, -- Plucked Feather
            { id = 4757, chance = 0.485, qty = 1 }, -- Cracked Egg Shells
            { id = 7097, chance = 0.171, qty = 1 }, -- Leg Meat
        },
        source = "Loot confirmed in Forever (ItemTree). Classic Era drop-rate model. Estimated pace.",
    },
    {
        id = "deathknell-scavenger", name = "Fangs and Claws in Deathknell", kind = "mob", targetId = 1508,
        min = 1, mobLow = 1, mobHigh = 1, faction = "Horde", pace = 46,
        place = "Tirisfal Glades · Deathknell, clearing below the crypt",
        action = "Follow the road down from the crypt to the clearing. Circle the roadside trees and kill Young Scavengers. Sell the loot at a vendor in Deathknell.",
        requirements = "Access to Deathknell. Collect gray fangs, claws, and pelts to sell.",
        risk = "Pick off young targets near the road. Stronger bats and spiders roam the far side of the valley.",
        outputs = {
            { id = 7074, chance = 0.39, qty = 1 }, -- Chipped Claw
            { id = 4865, chance = 0.38, qty = 1 }, -- Ruined Pelt
            { id = 7073, chance = 0.38, qty = 1 }, -- Broken Fang
        },
        source = "Vendor trash confirmed in Forever (ItemTree). Classic Era drop-rate model. Estimated pace.",
    },
    {
        id = "elwynn-wolf", name = "Wolf Meat Near Goldshire", kind = "mob", targetId = 525,
        min = 5, mobLow = 5, mobHigh = 6, faction = "Alliance", pace = 65,
        place = "Elwynn Forest · woods west of Goldshire",
        action = "Take the westbound road out of Goldshire and turn into the woods between the road and Stonefield Farm. Loop through the clearings from the western treeline (29, 73) to the approach to Mirror Lake (37, 63), killing Mangy Wolves.",
        requirements = "Start with isolated wolves along the treeline.",
        risk = "Wolves roam between the trees. Give the gnoll camps near the river a wide berth.",
        outputs = {
            { id = 2672, chance = 0.771, qty = 1 }, -- Stringy Wolf Meat
            { id = 3300, chance = 0.299, qty = 1 }, -- Rabbit's Foot
            { id = 3299, chance = 0.156, qty = 1 }, -- Fractured Canine
        },
        source = "Classic Era locations and drop rates (ItemTree). Loot confirmed in Forever (ItemTree). Estimated pace.",
    },
    {
        id = "durotar-crab", name = "Crabs on the Durotar Coast", kind = "mob", targetId = 3107,
        min = 7, mobLow = 7, mobHigh = 8, faction = "Horde", pace = 65,
        place = "Durotar · coast east of Sen'jin Village",
        action = "Hunt Surf Crawlers on the east coast between the crossing to the Echo Isles and the beach north of the village. Return along the waterline.",
        requirements = "Access to the coast. Sell gray drops to a vendor.",
        risk = "Stay on the mainland. Trolls occupy the Echo Isles, and swimming into open water causes fatigue.",
        outputs = {
            { id = 4873, chance = 0.54, qty = 1 }, -- Dry Hardened Barnacle
            { id = 4874, chance = 0.22, qty = 1 }, -- Clean Fishbones
        },
        source = "Loot confirmed in Forever (ItemTree). Classic Era drop rates (ItemTree). Estimated pace.",
    },
    {
        id = "tirisfal-bat", name = "Bat Wings in Tirisfal", kind = "mob", targetId = 1554,
        min = 8, mobLow = 8, mobHigh = 9, faction = "Horde", pace = 65,
        place = "Tirisfal Glades · Balnir Farmstead and the south side of the road to The Bulwark",
        action = "Circle the fields of Balnir Farmstead, then look for Vampiric Duskbats along the eastbound path. Turn back before The Bulwark.",
        requirements = "Save wings for the auction house. Sell fangs, claws, and fur to a vendor.",
        risk = "Turn back before entering the Western Plaguelands, where enemies are higher level.",
        outputs = {
            { id = 12223, chance = 0.402, qty = 1 }, -- Meaty Bat Wing
            { id = 7073, chance = 0.207, qty = 1 }, -- Broken Fang
            { id = 7074, chance = 0.205, qty = 1 }, -- Chipped Claw
            { id = 6296, chance = 0.183, qty = 1 }, -- Patch of Bat Hair
        },
        source = "Classic Era locations and drop rates (ItemTree). Loot confirmed in Forever (ItemTree). Estimated pace.",
    },
    {
        id = "elwynn-bandit", name = "Linen Cloth Near Goldshire", kind = "mob", targetId = 116, windowLoot = true,
        min = 8, mobLow = 8, mobHigh = 9, faction = "Alliance", pace = 58,
        place = "Elwynn Forest · Fargodeep Mine and the farms south of Goldshire",
        action = "Look for Defias Bandits in the fields between Stonefield Farm and Maclure Vineyards. Follow the edges of the fields and return past the mine entrance.",
        requirements = "Collect Linen Cloth from Defias Bandits.",
        risk = "Bandits in camp can join the fight. Pull them one at a time to the edge of the field.",
        outputs = {
            { id = 2589, chance = 0.318, qty = 1.5 }, -- Linen Cloth
        },
        source = "Forever observations from opened loot windows (AHledger, NPC 116). Assumes 1–2 items per drop. Estimated pace.",
    },
    {
        id = "westfall-harvester", name = "Golem Isospring from Harvest Watchers", kind = "mob", targetId = 114, windowLoot = true,
        min = 14, mobLow = 14, mobHigh = 15, faction = "Alliance", pace = 62,
        place = "Westfall · Furlbrow's Pumpkin Farm and The Molsen Farm fields",
        action = "Look for Harvest Watchers in the fields of Furlbrow's Pumpkin Farm. If the fields are busy, cross to the farms west of the main road and circle the crops at The Molsen Farm.",
        requirements = "Requires no profession. Golem Isospring is a component of a Forever Engineering recipe.",
        risk = "Enemies roam between the crop rows. Foe Reaper 4000 can appear near The Molsen Farm.",
        outputs = {
            { id = 255007, chance = 0.315, qty = 1 }, -- Golem Isospring
            { id = 814, chance = 0.315, qty = 1 }, -- Flask of Oil
            { id = 4361, chance = 0.043, qty = 1 }, -- Copper Tube
            { id = 4359, chance = 0.033, qty = 1 }, -- Handful of Copper Bolts
        },
        source = "Forever Drop Rate observations (NPC 114, 92 looted mobs). Loot confirmed by ItemTree PlayerSources. Estimated pace.",
    },
    {
        id = "westfall-linen", name = "Linen Cloth from Defias Pillagers in Moonbrook", kind = "mob", targetId = 589, windowLoot = true,
        min = 15, mobLow = 14, mobHigh = 15, faction = "Alliance", pace = 52,
        place = "Westfall · Moonbrook and the western farms",
        action = "Follow the road from Sentinel Hill to Moonbrook. Circle the outskirts and kill Defias Pillagers outside. If the village is busy, try the fields to the north.",
        requirements = "Bring a spell interrupt or pull casters around a corner.",
        risk = "Fireball hits hard at this level. Fighting indoors can pull several bandits at once.",
        outputs = {
            { id = 2589, chance = 0.3, qty = 2 }, -- Linen Cloth
        },
        source = "Forever Drop Rate observations (NPC 589, 10 looted mobs). Stack size assumed. Estimated pace.",
    },
    {
        id = "barrens-harpy", name = "Light Feather and Wool Cloth from Harpies", kind = "mob", targetId = 3278,
        min = 16, mobLow = 16, mobHigh = 17, faction = "Horde", pace = 62,
        place = "The Barrens · The Dry Hills",
        action = "Head northwest from The Crossroads to The Dry Hills. Circle the camp along the slopes and pull Witchwing Slayers from the outer positions.",
        requirements = "Save Light Feather and Wool Cloth for the auction house.",
        risk = "Harpies stand in groups. Moving deeper into the camp can pull Witchwing Windcallers.",
        outputs = {
            { id = 17056, perLootWindow = true, chance = 0.273, qty = 1 }, -- Light Feather
            { id = 2592, perLootWindow = true, chance = 0.174, qty = 1 }, -- Wool Cloth
            { id = 2589, perLootWindow = true, chance = 0.149, qty = 1 }, -- Linen Cloth
            { id = 5115, chance = 0.226, qty = 1 }, -- Broken Wishbone
        },
        source = "Feathers and cloth use Forever observations (AHledger, NPC 3278) and assume one item per drop. Broken Wishbone uses Classic Era data (ItemTree). Estimated pace.",
    },
    {
        id = "duskwood-wool", name = "Wool Cloth at Raven Hill Cemetery", kind = "mob", targetId = 531, windowLoot = true,
        min = 24, mobLow = 24, mobHigh = 25, faction = "Alliance", pace = 62,
        place = "Duskwood · Raven Hill Cemetery",
        action = "Circle the clearing past the outer graves and ruins of Raven Hill Cemetery. Kill Skeletal Fiends above ground.",
        requirements = "Save Wool Cloth and Silk Cloth. The whole route can be run above ground.",
        risk = "Undead cluster in the crypts and between gravestones. Watch for roaming elites.",
        outputs = {
            { id = 2592, chance = 0.221, qty = 1 }, -- Wool Cloth
            { id = 4306, chance = 0.038, qty = 1 }, -- Silk Cloth
            { id = 2589, chance = 0.027, qty = 1 }, -- Linen Cloth
        },
        source = "Forever observations (AHledger, NPC 531). Assumes one item per drop. Estimated pace.",
    },
    {
        id = "wetlands-crocolisk", name = "Crocolisk Meat in the Wetlands", kind = "mob", targetId = 1400,
        min = 23, mobLow = 23, mobHigh = 24, pace = 57,
        place = "Wetlands · northern floodplains",
        action = "Head north from the main road into the floodplains. Look for Wetlands Crocolisks on the banks from the central marsh to the bend below Dun Modr, then return along the water.",
        requirements = "Save Tender Crocolisk Meat for the auction house. Sell Pointy Crocolisk Tooth to a vendor.",
        risk = "Crocolisks blend into the water. Horde players should avoid Menethil Harbor and its guards.",
        outputs = wetlandCrocoliskLoot,
        source = "Loot confirmed in Forever (ItemTree). Classic Era drop-rate model (ItemTree). Estimated pace.",
    },
    {
        id = "alterac-silk", name = "Silk Cloth from Crushridge Ogres", kind = "mob", targetId = 2252, windowLoot = true,
        min = 34, mobLow = 34, mobHigh = 35, pace = 62,
        place = "Alterac Mountains · southern outskirts of the Ruins of Alterac",
        action = "Approach from Hillsbrad Foothills and circle the south and east sides of the ruins. Kill regular Crushridge Ogres outside the walls.",
        requirements = "Collect Silk Cloth and Wool Cloth without a profession.",
        risk = "Stronger ogres guard the entrances. Pull targets one at a time onto the slope.",
        outputs = {
            { id = 4306, chance = 0.264, qty = 1 }, -- Silk Cloth
            { id = 2592, chance = 0.045, qty = 1 }, -- Wool Cloth
        },
        source = "Forever observations (AHledger, NPC 2252). Assumes one piece of cloth per drop. Estimated pace.",
    },
    {
        id = "stranglethorn-basilisk", name = "Basilisk Spines on the Savage Coast", kind = "mob", targetId = 689, windowLoot = true,
        min = 34, mobLow = 33, mobHigh = 35, pace = 58,
        place = "Stranglethorn Vale · Savage Coast, ruins of Zul'Kunda",
        action = "Hunt Crystal Spine Basilisks along the shore from the north edge of Zul'Kunda toward the open beach. Return along the same stretch of coast.",
        requirements = "Save Large Fang. Check vendor values for spines and claws.",
        risk = "Petrify limits movement. Stay on the beach and steer clear of trolls in the ruins and guards at Grom'gol.",
        outputs = {
            { id = 1701, chance = 0.295, qty = 1 }, -- Curved Basilisk Claw
            { id = 1702, chance = 0.282, qty = 1 }, -- Intact Basilisk Spine
            { id = 1703, chance = 0.154, qty = 1 }, -- Crystal Basilisk Spine
            { id = 5637, chance = 0.038, qty = 1 }, -- Large Fang
        },
        source = "Forever Drop Rate observations (NPC 689, 78 looted mobs). Estimated pace.",
    },
    {
        id = "badlands-earth", name = "Elemental Earth in the Badlands", kind = "mob", targetId = 92,
        min = 39, mobLow = 39, mobHigh = 40, pace = 57,
        place = "Badlands · southern foothills west of Agmond's End",
        action = "Search the slopes east of Camp Cagg between the southern ogre camps and Agmond's End. Hunt Rock Elementals. Turn back where the valley wall bends north.",
        requirements = "Collect Elemental Earth, Deeprock Salt, Solid Stone, and gray fragments.",
        risk = "Lesser and Greater Rock Elementals have separate loot tables. Avoid ogres and Kargath guards.",
        outputs = {
            { id = 7067, perLootWindow = true, chance = 0.131, qty = 1 }, -- Elemental Earth
            { id = 8150, perLootWindow = true, chance = 0.115, qty = 1 }, -- Deeprock Salt
            { id = 7912, perLootWindow = true, chance = 0.277, qty = 1 }, -- Solid Stone
            { id = 4784, chance = 0.568, qty = 1 }, -- Lifeless Stone
            { id = 4553, chance = 0.399, qty = 1 }, -- Jagged Piece of Stone
        },
        source = "Materials use Forever observations (AHledger, NPC 92) and assume one item per drop. Vendor trash uses Classic Era data (ItemTree). Estimated pace.",
    },
    {
        id = "badlands-flame-sac", name = "Small Flame Sacs in Lethlor Ravine", kind = "mob", targetId = 2725,
        min = 41, mobLow = 41, mobHigh = 43, pace = 49,
        place = "Badlands · Lethlor Ravine",
        action = "Follow the floor of the eastern ravine from its north entrance to the bend south. Kill and loot Scalding Whelps along the way.",
        requirements = "Sell Small Flame Sac on the auction house.",
        risk = "Adult dragons can be elite. Avoid them and position fights so area spells do not pull nearby whelps.",
        outputs = {
            { id = 4402, chance = 0.129, qty = 1 }, -- Small Flame Sac
        },
        source = "Classic Era drop-rate model (ItemTree, NPC 2725). Estimated pace.",
    },
    {
        id = "tanaris-eggs", name = "Giant Eggs from Fire Rocs", kind = "mob", targetId = 5429,
        min = 43, mobLow = 43, mobHigh = 45, pace = 54,
        place = "Tanaris · desert southwest of Gadgetzan",
        action = "Ride west from Gadgetzan along the edge of the desert, then curve south above The Gaping Chasm. Look for Fire Rocs on open ground before the ogre camps.",
        requirements = "Save Giant Egg and Buzzard Wing. Check vendor values for Hollow Wing Bone and Razor-sharp Beak.",
        risk = "Fire Rocs roam across a wide area. Watch for hyenas and scorpions while chasing them.",
        outputs = {
            { id = 12207, chance = 0.36, qty = 1 }, -- Giant Egg
            { id = 3404, chance = 0.431, qty = 1 }, -- Buzzard Wing
            { id = 11418, chance = 0.221, qty = 1 }, -- Hollow Wing Bone
            { id = 5829, chance = 0.231, qty = 1 }, -- Razor-sharp Beak
        },
        source = "Classic Era drop-rate model (ItemTree). Eggs, wings, and bones also observed in Forever. Estimated pace.",
    },
    {
        id = "tanaris-mageweave", name = "Mageweave Cloth at Dunemaul Compound", kind = "mob", targetId = 5474, windowLoot = true,
        min = 47, mobLow = 47, mobHigh = 48, pace = 58,
        place = "Tanaris · Dunemaul Compound",
        action = "Approach from the desert and loop around the outer tents. Pull Dunemaul Brutes at the edge of the camp onto open ground.",
        requirements = "Farm Mageweave Cloth without a profession. Collect coins and other loot as you go.",
        risk = "Ogres cluster between the huts. Fighting in the center of camp can cut off your escape.",
        outputs = {
            { id = 4338, chance = 0.356, qty = 1 }, -- Mageweave Cloth
        },
        source = "Forever observations (AHledger, NPC 5474). Assumes one piece of cloth per drop. Estimated pace.",
    },
    {
        id = "felwood-ooze", name = "Vendor Trash from Felwood Oozes", kind = "mob", targetId = 7086,
        min = 49, mobLow = 49, mobHigh = 50, pace = 60,
        place = "Felwood · pools south of Jaedenar",
        action = "Follow the main trail north from Emerald Sanctuary. Search the green pools south of Jaedenar and kill Cursed Oozes above ground.",
        requirements = "Leave room in your bags for gray items. Open Scum Covered Bags and value their contents separately.",
        risk = "Stay outside the Jaedenar caves. Demons and cultists near the passage can join the fight.",
        outputs = {
            { id = 3673, chance = 0.42, qty = 1 }, -- Broken Arrow
            { id = 3674, chance = 0.42, qty = 1 }, -- Decomposed Boot
            { id = 3670, chance = 0.42, qty = 1 }, -- Large Slimy Bone
            { id = 7296, chance = 0.41, qty = 1 }, -- Extinguished Torch
            { id = 20763, chance = 0.24, qty = 1 }, -- Broken Weapon
        },
        source = "Classic Era vendor-trash model (ItemTree). Bag contents are excluded from the estimate. Estimated pace.",
    },
    {
        id = "felwood-water", name = "Essence of Water in Irontree Woods", kind = "mob", targetId = 7132,
        measureCamp = A.mobCampMeasurements[7132],
        min = 53, mobLow = 53, mobHigh = 54, pace = 55,
        place = "Felwood · Irontree Woods",
        action = "Circle the green pools in northern Felwood near (49, 24) and (50, 27). Move between the banks and kill Toxic Horrors when they spawn in the water.",
        requirements = "The estimate relies mainly on Essence of Water and Globe of Water. Heavy competition slows the route.",
        risk = "Bears and treants roam away from the banks. Avoid the crowded centers of the pools.",
        outputs = {
            { id = 7080, chance = 0.072, qty = 1 }, -- Essence of Water
            { id = 7079, chance = 0.095, qty = 1 }, -- Globe of Water
            { id = 7070, chance = 0.065, qty = 1 }, -- Elemental Water
            { id = 4791, chance = 0.486, qty = 1 }, -- Enchanted Water
        },
        source = "Classic Era drop-rate model (ItemTree, NPC 7132). Assumes one item per drop. Estimated pace.",
    },
    {
        id = "ungoro-fire", name = "Elemental Fire at Fire Plume Ridge", kind = "mob", targetId = 6521,
        min = 54, mobLow = 54, mobHigh = 55, pace = 56,
        place = "Un'Goro Crater · Fire Plume Ridge",
        action = "Climb the central volcano from its base and loop around the outer ledges. Kill Living Blazes on both slopes. Return to your starting point around the far side of the cone.",
        requirements = "Bring an attack or spell outside the Fire school.",
        risk = "Watch for lava and steep drops. Avoid the elite Blazerunner on the slope.",
        outputs = {
            { id = 7078, chance = 0.031, qty = 1 }, -- Essence of Fire
            { id = 7068, chance = 0.067, qty = 1 }, -- Elemental Fire
            { id = 7077, chance = 0.067, qty = 1 }, -- Heart of Fire
            { id = 4787, chance = 0.423, qty = 1 }, -- Burning Pitch
        },
        source = "Classic Era drop-rate model (ItemTree, NPC 6521). Estimated pace.",
    },
    {
        id = "epl-bats", name = "Vendor Trash from Plaguebats", kind = "mob", targetId = 8600,
        min = 54, mobLow = 53, mobHigh = 55, pace = 61,
        place = "Eastern Plaguelands · southern edge east of the Thondroril River crossing",
        action = "Take the road east from the bridge, then arc along the southern edge of the zone. Kill Plaguebats between the crossing and Corin's Crossing.",
        requirements = "Leave free bag space. Sell Bat Ear, Sleek Bat Pelt, and Large Bat Fang to a vendor.",
        risk = "Watch nearby bats and stay clear of Fear pulls. Monstrous Plaguebats and Noxious Plaguebats are separate targets.",
        outputs = plaguebatLoot,
        source = "Classic Era route and vendor-trash model (ItemTree). Estimated pace.",
    },
    {
        id = "silithus-air", name = "Essence of Air in Crystal Vale", kind = "mob", targetId = 11744,
        min = 56, mobLow = 55, mobHigh = 57, pace = 57,
        place = "Silithus · Crystal Vale",
        action = "Ride northwest from Cenarion Hold. Loop along the base of the rocks in Crystal Vale and kill Dust Stormers.",
        requirements = "Bring a way to heal quickly after combat and leave room for three elemental materials.",
        risk = "The open route is exposed to PvP. Avoid the Twilight camp and other elementals that can join the fight.",
        outputs = {
            { id = 7082, chance = 0.072, qty = 1 }, -- Essence of Air
            { id = 7069, chance = 0.114, qty = 1 }, -- Elemental Air
            { id = 7081, chance = 0.108, qty = 1 }, -- Breath of Wind
        },
        source = "Classic Era drop-rate model (ItemTree, NPC 11744). Estimated pace.",
    },
    {
        id = "wpl-crusader", name = "Runecloth and a Chance at the Crusader Formula", kind = "mob", targetId = 4494,
        measureCamp = A.mobCampMeasurements[4494],
        min = 58, mobLow = 57, mobHigh = 58, pace = 32,
        place = "Western Plaguelands · tower on the road to Hearthglen",
        action = "Approach from the south along the road to Hearthglen. Look for Scarlet Spellbinders by the tower and on the approach. Return to the foot of the hill after clearing the area.",
        requirements = "A spell interrupt helps. Runecloth is the main drop for the route. In Classic Era, this mob could also drop the Crusader formula.",
        risk = "Hearthglen has elites, and spawn points are limited. Fighting inside the tower can pull several enemies and leave no clear escape.",
        outputs = {
            { id = 14047, chance = 0.346, qty = 2 }, -- Runecloth
        },
        source = "The original Runecloth estimate uses Classic Era data (MetaForge, NPC 4494) and assumes two pieces per drop. The Crusader formula's availability in Forever needs verification.",
    },
    {
        id = "elwynn-copper", name = "Copper at Fargodeep Mine", kind = "gather",
        min = 7, mobLow = 5, mobHigh = 7, faction = "Alliance", skill = 186, rank = 1, pace = 30,
        place = "Elwynn Forest · Fargodeep Mine, Stonefield Farm",
        action = "Head south from Goldshire to Fargodeep Mine. Check the rocky strip above Stonefield Farm and the mine entrance. Return along the rocks east of the farm.",
        requirements = "Mining 1, a Mining Pick, and Find Minerals. Mine Copper Veins.",
        risk = "Kobolds in the tunnel can pull nearby groups. At low levels, stick to the outdoor part of the loop.",
        outputs = {
            { id = 2770, chance = 0.993, qty = 1 }, -- Copper Ore
            { id = 2835, chance = 0.494, qty = 1.54 }, -- Rough Stone
            { id = 249391, chance = 0.012, qty = 1 }, -- Pyrite
        },
        source = "Forever Drop Rate (Copper Vein, 901 successful gathers). Pyrite is a rare bonus. Estimated pace.",
    },
    {
        id = "durotar-copper", name = "Copper in Drygulch Ravine", kind = "gather",
        min = 8, mobLow = 7, mobHigh = 11, faction = "Horde", skill = 186, rank = 1, pace = 32,
        place = "Durotar · Drygulch Ravine and the slopes west of Razor Hill",
        action = "Leave Razor Hill heading north and check the rock walls of Drygulch Ravine. Head south along the slopes west of the road and return to Razor Hill.",
        requirements = "Mining 1, a Mining Pick, and Find Minerals. Look for Copper Veins along the rock faces.",
        risk = "Watch for harpies in the ravine and scorpions by the rocks. Mine the outer slopes if needed.",
        outputs = {
            { id = 2770, chance = 0.993, qty = 1 }, -- Copper Ore
            { id = 2835, chance = 0.494, qty = 1.54 }, -- Rough Stone
            { id = 249391, chance = 0.012, qty = 1 }, -- Pyrite
        },
        source = "Forever Drop Rate (Copper Vein, 901 successful gathers). Pyrite is a rare bonus. Estimated pace.",
    },
    {
        id = "elwynn-peacebloom", name = "Peacebloom in the Southern Fields", kind = "gather",
        min = 5, faction = "Alliance", skill = 182, rank = 1, pace = 26,
        place = "Elwynn Forest · Stonefield Farm and Maclure Vineyards",
        action = "Head south from Goldshire. Follow the field borders at both farms and check the ground between the road and the river. Gather Peacebloom in the open.",
        requirements = "Herbalism 1 and Find Herbs. Gather any Silverleaf you find if you want both herbs.",
        risk = "Stay on this side of the river to avoid Duskwood. Steer clear of Defias camps and groups in the fields.",
        outputs = {
            { id = 2447, chance = 1, qty = 1.5 }, -- Peacebloom
        },
        source = "Classic Era locations (ItemTree). Assumes 1–2 Peacebloom per successful gather. Estimated pace.",
    },
    {
        id = "tirisfal-silverleaf", name = "Silverleaf at the Tirisfal Treeline", kind = "gather",
        min = 6, faction = "Horde", skill = 182, rank = 1, pace = 25,
        place = "Tirisfal Glades · woods between Brill and Cold Hearth Manor",
        action = "Go west from Brill along the trees. Circle the outskirts of the woods around Cold Hearth Manor and return along the road.",
        requirements = "Herbalism 1 and Find Herbs. The estimate covers Silverleaf.",
        risk = "Avoid groups of undead right by the buildings. Gathering there takes longer.",
        outputs = {
            { id = 765, chance = 1, qty = 1.5 }, -- Silverleaf
        },
        source = "Classic Era locations (ItemTree). Assumes 1–2 Silverleaf per successful gather. Estimated pace.",
    },
    {
        id = "elwynn-boar-skin", name = "Light Leather from Boars Near Goldshire", kind = "gather", targetId = 113,
        killLoot = {
            { id = 769, chance = 0.758, qty = 1 }, -- Chunk of Boar Meat
            { id = 3171, chance = 0.273, qty = 1 }, -- Broken Boar Tusk
            { id = 771, chance = 0.181, qty = 1 }, -- Chipped Boar Tusk
        },
        min = 5, mobLow = 5, mobHigh = 6, faction = "Alliance", skill = 393, rank = 1, pace = 54,
        place = "Elwynn Forest · Stonefield Farm and the fields along the river",
        action = "Circle the southern edge of Stonefield Farm and follow the river toward Maclure Vineyards. Kill, loot, and skin Stonetusk Boars.",
        requirements = "Skinning 1 and a Skinning Knife. Loot everything from each corpse before skinning.",
        risk = "Stay on the Elwynn side of the river. The far bank is in Duskwood.",
        outputs = {
            { id = 2318, chance = 0.393, qty = 1 }, -- Light Leather
            { id = 2934, chance = 0.607, qty = 1 }, -- Ruined Leather Scraps
        },
        source = "Skinning loot confirmed in Forever (ItemTree). Classic Era drop rates (ItemTree). Estimated pace.",
    },
    {
        id = "barrens-strider-skin", name = "Light Leather from Greater Plainstriders", kind = "gather", targetId = 3244,
        killLoot = {
            { id = 5469, chance = 0.415, qty = 1 }, -- Strider Meat
            { id = 4775, chance = 0.104, qty = 1 }, -- Cracked Bill
            { id = 5114, chance = 0.105, qty = 1 }, -- Severed Talon
        },
        min = 11, mobLow = 11, mobHigh = 12, faction = "Horde", skill = 393, rank = 20, pace = 55,
        place = "The Barrens · plains on both sides of the road north of The Crossroads",
        action = "Head north from The Crossroads. Circle the plain between the road and the rocks to the west, then return through the fields to the east. Skin Greater Plainstriders.",
        requirements = "Skinning 20 and a Skinning Knife. Pristine Leather can also drop in Forever.",
        risk = "Lions roam the open plains. Watch for patrols near the road.",
        outputs = {
            { id = 2318, chance = 0.601, qty = 1 }, -- Light Leather
            { id = 2934, chance = 0.348, qty = 1 }, -- Ruined Leather Scraps
            { id = 783, chance = 0.051, qty = 1 }, -- Light Hide
        },
        source = "Classic Era drop rates (ItemTree). Pristine Leather is confirmed in Forever and excluded from the estimate because its drop rate is uncertain. Estimated pace.",
    },
    {
        id = "barrens-briarthorn", name = "Briarthorn and Swiftthistle in The Barrens", kind = "gather",
        min = 16, faction = "Horde", skill = 182, rank = 70, pace = 25,
        place = "The Barrens · The Stagnant Oasis and the slopes to the south",
        action = "Ride from The Crossroads to The Stagnant Oasis. Circle the water, check the rock bases and brush on the slopes south of the oasis, then loop west.",
        requirements = "Herbalism 70 and Find Herbs. Gathering Briarthorn can also yield Swiftthistle and Frilled Lichen.",
        risk = "Avoid the Kolkar camps by the water. Enemies in the Southern Barrens are higher level.",
        outputs = {
            { id = 2450, chance = 1, qty = 1.95 }, -- Briarthorn
            { id = 2452, chance = 0.279, qty = 1.67 }, -- Swiftthistle
            { id = 249399, chance = 0.186, qty = 1 }, -- Frilled Lichen
        },
        source = "Forever Drop Rate (Briarthorn, 43 gathers across several zones). Small sample, especially for Frilled Lichen. Estimated pace.",
    },
    {
        id = "westfall-briarthorn", name = "Briarthorn in the Westfall Fields", kind = "gather",
        min = 16, faction = "Alliance", skill = 182, rank = 70, pace = 23,
        place = "Westfall · The Molsen Farm, Moonbrook, and The Dagger Hills",
        action = "From The Molsen Farm, follow the brush west of the road. Pass along the outskirts of Moonbrook to the slopes of The Dagger Hills, then return along the western field borders.",
        requirements = "Herbalism 70 and Find Herbs. The estimate includes bonus drops from Briarthorn.",
        risk = "Avoid central Moonbrook. Defias Pillagers attack from range, and you may encounter higher-level enemies farther south.",
        outputs = {
            { id = 2450, chance = 1, qty = 1.95 }, -- Briarthorn
            { id = 2452, chance = 0.279, qty = 1.67 }, -- Swiftthistle
            { id = 249399, chance = 0.186, qty = 1 }, -- Frilled Lichen
        },
        source = "Forever Drop Rate (Briarthorn, 43 gathers across several zones). Small sample, especially for Frilled Lichen. Estimated pace.",
    },
    {
        id = "wetlands-tin", name = "Tin Near Thelgen Rock", kind = "gather",
        min = 23, faction = "Alliance", skill = 186, rank = 65, pace = 27,
        place = "Wetlands · Thelgen Rock and the foothills",
        action = "Approach Thelgen Rock from the road between Greenwarden's Grove and Dun Algaz. Check the exposed rock around the entrance. If it is safe, check the first chamber and return along the foothills.",
        requirements = "Mining 65, a Mining Pick, and Find Minerals. Mine Tin Veins.",
        risk = "Groups of spiders occupy the cave. Stick to the outdoor loop if the enemies are higher level.",
        outputs = {
            { id = 2771, chance = 1, qty = 1 }, -- Tin Ore
            { id = 2836, chance = 0.407, qty = 1.46 }, -- Coarse Stone
            { id = 249391, chance = 0.037, qty = 1 }, -- Pyrite
        },
        source = "Forever Drop Rate (Tin Vein, 519 successful gathers across several zones). Estimated pace.",
    },
    {
        id = "silverpine-tin", name = "Tin on the Outskirts of Silverpine", kind = "gather",
        min = 19, faction = "Horde", skill = 186, rank = 65, pace = 27,
        place = "Silverpine Forest · Deep Elem Mine and Beren's Peril",
        action = "Go from The Sepulcher to Deep Elem Mine. Check the walls near the entrance, then follow the rocky eastern slope south toward Beren's Peril. Return west of the road.",
        requirements = "Mining 65, a Mining Pick, and Find Minerals. Mine Copper Veins too if you find them.",
        risk = "Enemies crowd the tunnels. Watch for elite Sons of Arugal in the forest.",
        outputs = {
            { id = 2771, chance = 1, qty = 1 }, -- Tin Ore
            { id = 2836, chance = 0.407, qty = 1.46 }, -- Coarse Stone
            { id = 249391, chance = 0.037, qty = 1 }, -- Pyrite
        },
        source = "Forever Drop Rate (Tin Vein, 519 successful gathers across several zones). Estimated pace.",
    },
    {
        id = "wetlands-crocolisk-skin", name = "Light and Medium Leather from Crocolisks", kind = "gather", targetId = 1400,
        campKey = "wetlands-crocolisk", killLoot = wetlandCrocoliskLoot,
        min = 24, mobLow = 23, mobHigh = 24, skill = 393, rank = 120, pace = 47,
        place = "Wetlands · northern river bends below Dun Modr",
        action = "Circle the shallows between the main road and the river. Kill and skin Wetlands Crocolisks along the bank, then return along the opposite bank.",
        requirements = "Skinning 120 and a Skinning Knife. Also collect Tender Crocolisk Meat and teeth.",
        risk = "Crocolisks are easy to miss in the water. Horde players should avoid Menethil Harbor.",
        outputs = {
            { id = 2319, chance = 0.507, qty = 1 }, -- Medium Leather
            { id = 2318, chance = 0.419, qty = 1 }, -- Light Leather
            { id = 4232, chance = 0.049, qty = 1 }, -- Medium Hide
            { id = 783, chance = 0.024, qty = 1 }, -- Light Hide
        },
        source = "Regular loot observed in Forever. Regular and skinning drop rates use a Classic Era model (ItemTree). The pace includes killing, looting, and skinning.",
    },
    {
        id = "needles-iron", name = "Iron Along the Walls of Thousand Needles", kind = "gather",
        min = 30, skill = 186, rank = 125, pace = 30,
        place = "Thousand Needles · The Screeching Canyon, Splithoof Crag",
        action = "Follow the canyon wall east from The Screeching Canyon toward Splithoof Crag. Return along the opposite wall. Check the cliff faces and cave entrances.",
        requirements = "Mining 125, a Mining Pick, and Find Minerals. Mine Iron Deposits.",
        risk = "Enemies group up near cave entrances. Alliance players should avoid Freewind Post and The Great Lift.",
        outputs = {
            { id = 2772, chance = 0.996, qty = 1 }, -- Iron Ore
            { id = 2838, chance = 0.410, qty = 1.99 }, -- Heavy Stone
            { id = 249391, chance = 0.018, qty = 1 }, -- Pyrite
        },
        source = "Forever Drop Rate (Iron Deposit, 680 successful gathers across several zones). Estimated pace.",
    },
    {
        id = "riverglades-iron", name = "Iron on the Riverglades Slopes", kind = "gather",
        min = 36, skill = 186, rank = 125, pace = 29,
        place = "Riverglades · high ground between Sunnyglade and Rog'mar",
        action = "Check the rocks between Sunnyglade (52, 51) and the slope west of Rog'mar (57, 45). Return along the exposed ridge west of both points.",
        requirements = "Access to Riverglades, Mining 125, a Mining Pick, and Find Minerals.",
        risk = "Avoid buildings and guards in enemy faction settlements. Approach deposits from the open slope.",
        outputs = {
            { id = 2772, chance = 0.996, qty = 1 }, -- Iron Ore
            { id = 2838, chance = 0.410, qty = 1.99 }, -- Heavy Stone
            { id = 249391, chance = 0.018, qty = 1 }, -- Pyrite
        },
        source = "Locations and loot from Forever Drop Rate (Iron Deposit). Drop rates span several zones. Estimated pace.",
    },
    {
        id = "stranglethorn-tiger-skin", name = "Medium Leather from Young Tigers", kind = "gather", targetId = 681,
        killLoot = {
            { id = 12202, chance = 0.586, qty = 1 }, -- Tiger Meat
            { id = 1686, chance = 0.395, qty = 1 }, -- Bristly Whisker
            { id = 1687, chance = 0.110, qty = 1 }, -- Retractable Claw
        },
        min = 31, mobLow = 29, mobHigh = 31, skill = 393, rank = 155, pace = 53,
        place = "Stranglethorn Vale · woods around Nesingwary's Expedition",
        action = "From the hunters' camp, cross the clearings to the north and west, then return along the southern treeline. Kill and skin Young Stranglethorn Tigers.",
        requirements = "Skinning 155 and a Skinning Knife. Collect Tiger Meat along with the leather.",
        risk = "Panthers can sneak up on you. The camp and roads can get busy on PvP servers.",
        outputs = {
            { id = 2319, chance = 0.728, qty = 1 }, -- Medium Leather
            { id = 4234, chance = 0.201, qty = 1 }, -- Heavy Leather
            { id = 4232, chance = 0.050, qty = 1 }, -- Medium Hide
            { id = 4235, chance = 0.020, qty = 1 }, -- Heavy Hide
        },
        source = "Regular and skinning drop rates use a Classic Era model (ItemTree). Assumes one item per regular drop. Estimated pace.",
    },
    {
        id = "arathi-goldthorn", name = "Goldthorn on the Arathi Slopes", kind = "gather",
        min = 34, skill = 182, rank = 170, pace = 23,
        place = "Arathi Highlands · eastern ridge north of Hammerfall",
        action = "Head from the Circle of East Binding to the rocky escarpment. Follow the eastern slopes north and return along the ridge. Check the bases of the rocks.",
        requirements = "Herbalism 170 and Find Herbs. The estimate covers Goldthorn.",
        risk = "Alliance players should avoid Hammerfall's gates. Elementals attack around the Circle of East Binding.",
        outputs = {
            { id = 3821, chance = 1, qty = 1.5 }, -- Goldthorn
        },
        source = "Classic Era locations (ItemTree). Assumes 1–2 Goldthorn per successful gather. Estimated pace.",
    },
    {
        id = "swamp-jaguar-skin", name = "Heavy Leather from Swamp Jaguars", kind = "gather", targetId = 767,
        killLoot = {
            { id = 1688, chance = 0.639, qty = 1 }, -- Long Soft Tail
            { id = 1686, chance = 0.178, qty = 1 }, -- Bristly Whisker
        },
        min = 37, mobLow = 36, mobHigh = 37, skill = 393, rank = 185, pace = 53,
        place = "Swamp of Sorrows · woods and causeways west of Stonard",
        action = "Follow the western edge of the swamp and circle the dry patches north of the road. Skin Swamp Jaguars and turn back before Stonard.",
        requirements = "Skinning 185 and a Skinning Knife. Regular loot includes Long Soft Tail.",
        risk = "Jaguars are stealthy. Alliance players should avoid Stonard and use the western causeways.",
        outputs = {
            { id = 4234, chance = 0.767, qty = 1 }, -- Heavy Leather
            { id = 4304, chance = 0.203, qty = 1 }, -- Thick Leather
            { id = 4235, chance = 0.030, qty = 1 }, -- Heavy Hide
        },
        source = "Regular and skinning drop rates use a Classic Era model (ItemTree). Assumes one item per regular drop. Estimated pace.",
    },
    {
        id = "badlands-mithril", name = "Mithril on the Edges of the Badlands", kind = "gather",
        min = 42, skill = 186, rank = 175, pace = 30,
        place = "Badlands · rocks between Camp Cagg and the southwest corner",
        action = "Check the exposed rocks above Camp Cagg. Ride south along the western foothills, then east along the southern slope. Turn back before the narrow passage between the ogre camps.",
        requirements = "Mining 175, a Mining Pick, and Find Minerals. The estimate covers Mithril Deposits.",
        risk = "Watch for ogres near the camp, rock elementals in the southwest, and Horde guards near Kargath.",
        outputs = {
            { id = 3858, chance = 1, qty = 1 }, -- Mithril Ore
            { id = 7912, chance = 0.40, qty = 2 }, -- Solid Stone
        },
        source = "Classic Era Mithril Deposit model (ItemTree), calculated per successful gather. Estimated pace.",
    },
    {
        id = "feralas-sungrass", name = "Sungrass in the Feralas Clearings", kind = "gather",
        min = 44, skill = 182, rank = 230, pace = 23,
        place = "Feralas · clearings between The High Wilderness and the Ruins of Isildien",
        action = "South of the main road, loop around the clearings between the central valley and the outskirts of the ruins. Look for Sungrass in the grass.",
        requirements = "Herbalism 230 and Find Herbs. A mount helps between clearings.",
        risk = "Ogres occupy the center of the ruins. Alliance players should avoid Camp Mojache, and Horde players should avoid Feathermoon guards.",
        outputs = {
            { id = 8838, chance = 1, qty = 1.5 }, -- Sungrass
        },
        source = "Classic Era locations (ItemTree). Assumes 1–2 Sungrass per successful gather. Estimated pace.",
    },
    {
        id = "felwood-gromsblood", name = "Gromsblood on the Outskirts of Jaedenar", kind = "gather",
        min = 50, skill = 182, rank = 250, pace = 19,
        place = "Felwood · Jaedenar to the Ruins of Constellas",
        action = "Check the outer slopes of Jaedenar, then head down the western slopes toward the Ruins of Constellas. Look for Gromsblood near areas corrupted by demons.",
        requirements = "Herbalism 250 and Find Herbs. Gather on open ground.",
        risk = "Demons and cultists cluster in the ruins. The caves offer a long retreat.",
        outputs = {
            { id = 8846, chance = 1, qty = 1.5 }, -- Gromsblood
        },
        source = "Classic Era locations (ItemTree). Assumes 1–2 Gromsblood per successful gather. Estimated pace.",
    },
    {
        id = "ungoro-dreamfoil", name = "Dreamfoil in Western Un'Goro", kind = "gather",
        min = 52, skill = 182, rank = 270, pace = 24,
        place = "Un'Goro Crater · western clearings, Golakka Hot Springs, and the area south of Fire Plume Ridge",
        action = "From Golakka Hot Springs, arc through the western clearings. Cross the edge of the crater south of Fire Plume Ridge, then return over open ground by the lake.",
        requirements = "Herbalism 270 and Find Herbs. Look for Dreamfoil in clearings and at the edge of the brush.",
        risk = "Elite Devilsaurs patrol the area. It is easy to pull elementals on the volcano slopes.",
        outputs = {
            { id = 13463, chance = 1, qty = 1.5 }, -- Dreamfoil
        },
        source = "Classic Era locations (ItemTree). Assumes 1–2 Dreamfoil per successful gather. Estimated pace.",
    },
    {
        id = "winterspring-thorium", name = "Thorium and Arcane Crystals Near Everlook", kind = "gather",
        min = 57, skill = 186, rank = 275, pace = 27,
        place = "Winterspring · Ice Thistle Hills and the slopes south of Everlook",
        action = "From Everlook, check the slopes around Ice Thistle Hills. Follow the rocky edge south and turn back near the entrance to Frostwhisper Gorge. Look for Rich Thorium Veins.",
        requirements = "Mining 275, a Mining Pick, and Find Minerals. Short sessions may yield no Arcane Crystals.",
        risk = "Stay near the edge of Frostwhisper Gorge. Elite giants live inside.",
        outputs = {
            { id = 10620, chance = 1, qty = 1 }, -- Thorium Ore
            { id = 12365, chance = 0.40, qty = 2 }, -- Dense Stone
            { id = 12363, chance = 0.029, qty = 1 }, -- Arcane Crystal
        },
        source = "Classic Era Rich Thorium Vein model (ItemTree), calculated per successful gather. Estimated pace.",
    },
    {
        id = "winterspring-icecap", name = "Icecap in the Clearings Near Everlook", kind = "gather",
        min = 55, skill = 182, rank = 290, pace = 24,
        place = "Winterspring · snowy clearings from Everlook toward Mazthoril",
        action = "Ride west out of Everlook, bend southeast through the clearings below the road, then turn back toward Everlook at the foot of the slopes. Look for Icecap in the open snow.",
        requirements = "Herbalism 290 and Find Herbs. Loop around if others are gathering nearby.",
        risk = "Avoid the Mazthoril cave and its elite dragons. Stay above Frostwhisper Gorge.",
        outputs = {
            { id = 13467, chance = 1, qty = 1.5 }, -- Icecap
        },
        source = "Classic Era locations (ItemTree). Assumes 1–2 Icecap per successful gather. Estimated pace.",
    },
    {
        id = "epl-bat-skin", name = "Rugged Leather from Plaguebats", kind = "gather", targetId = 8600,
        campKey = "epl-bats", killLoot = plaguebatLoot,
        min = 55, mobLow = 53, mobHigh = 55, skill = 393, rank = 275, pace = 52,
        place = "Eastern Plaguelands · southern edge east of the Thondroril River crossing",
        action = "Cross the bridge and veer south of the road. Kill, loot, and skin Plaguebats along the hills. Return along the main road.",
        requirements = "Skinning 275 and a Skinning Knife. Regular loot also includes gray items to sell to a vendor.",
        risk = "Fear can send you into nearby groups. Watch for stronger varieties of bats.",
        outputs = {
            { id = 8170, chance = 0.497, qty = 1 }, -- Rugged Leather
            { id = 4304, chance = 0.431, qty = 1 }, -- Thick Leather
            { id = 8171, chance = 0.042, qty = 1 }, -- Rugged Hide
            { id = 8169, chance = 0.029, qty = 1 }, -- Thick Hide
        },
        source = "Regular and skinning drop rates use a Classic Era model (ItemTree). The pace includes killing, looting, and skinning.",
    },
}

A.skinningRoutes = {}
for _, route in ipairs(A.routes) do
    if route.killLoot then A.skinningRoutes[route.targetId] = route end
end
