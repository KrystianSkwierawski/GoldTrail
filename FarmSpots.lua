local _, A = ...

-- Orientacyjne dojścia i punkty obiegu dopasowane do opisów w Routes.lua.
-- Rozmieszczenie populacji sprawdzono w danych NPC QuestieDB 1.1.4 (Forever).
-- Identyfikatory map pochodzą z tabeli Forever uiMapIdToAreaId w QuestieDB.
-- Punkty są zaokrąglone do pełnych procentów i opisują obszar farmy.
local function spot(map, ...)
    local points = {}
    for _, coordinate in ipairs({...}) do
        points[#points + 1] = {x = coordinate[1] / 100, y = coordinate[2] / 100}
    end
    return {map = map, points = points}
end

A.farmSpots = {
    ["northshire-young-wolf"] = spot(1429, {46, 45}, {46, 42}, {47, 39}),
    ["coldridge-young-wolf"] = spot(1426, {29, 74}, {27, 72}),
    ["shadowglen-thistle-boar"] = spot(1438, {56, 42}, {59, 45}, {62, 43}),
    ["trials-mottled-boar"] = spot(1411, {44, 71}, {46, 67}, {44, 64}),
    ["red-cloud-plainstrider"] = spot(1412, {47, 83}, {46, 80}, {48, 78}),
    ["deathknell-scavenger"] = spot(1420, {31, 62}, {30, 65}),
    ["elwynn-wolf"] = spot(1429, {37, 63}, {35, 67}, {29, 73}),
    ["durotar-crab"] = spot(1411, {62, 81}, {63, 76}, {64, 72}),
    ["tirisfal-bat"] = spot(1420, {75, 48}, {80, 46}, {84, 44}),
    ["elwynn-bandit"] = spot(1429, {46, 75}, {48, 81}, {50, 83}),
    ["westfall-harvester"] = spot(1436, {51, 23}, {50, 21}),
    ["westfall-linen"] = spot(1436, {45, 67}, {44, 69}, {42, 70}),
    ["barrens-harpy"] = spot(1413, {39, 17}, {38, 15}, {39, 12}),
    ["duskwood-wool"] = spot(1431, {22, 42}, {23, 44}, {21, 46}),
    ["wetlands-crocolisk"] = spot(1437, {43, 33}, {39, 30}, {34, 29}),
    ["alterac-silk"] = spot(1416, {53, 48}, {54, 44}, {55, 41}),
    ["stranglethorn-basilisk"] = spot(1434, {27, 19}, {25, 18}, {23, 17}),
    ["badlands-earth"] = spot(1418, {40, 76}, {43, 78}, {44, 82}),
    ["badlands-flame-sac"] = spot(1418, {82, 31}, {82, 35}, {82, 39}),
    ["tanaris-eggs"] = spot(1446, {44, 40}, {48, 45}, {49, 53}),
    ["tanaris-mageweave"] = spot(1446, {40, 51}, {43, 54}, {41, 57}),
    ["felwood-ooze"] = spot(1448, {40, 72}, {41, 71}, {41, 67}),
    ["felwood-water"] = spot(1448, {50, 27}, {49, 24}),
    ["ungoro-fire"] = spot(1449, {46, 56}, {45, 49}, {48, 46}),
    ["epl-bats"] = spot(1423, {14, 66}, {23, 60}, {36, 64}),
    ["silithus-air"] = spot(1451, {22, 28}, {19, 26}, {20, 22}),
    ["wpl-crusader"] = spot(1422, {55, 35}),
    ["elwynn-boar-skin"] = spot(1429, {32, 86}, {36, 89}, {41, 88}),
    ["barrens-strider-skin"] = spot(1413, {49, 30}, {49, 25}, {53, 28}),
    ["stranglethorn-tiger-skin"] = spot(1434, {34, 11}, {32, 10}, {35, 13}),
    ["swamp-jaguar-skin"] = spot(1435, {25, 41}, {33, 43}, {40, 39}),
}

-- The zone-wide NPC entries use the same loop as the corresponding skinning routes.
A.sharedFarmCamps = {
    ["mob-113-12"] = "elwynn-boar-skin",
    ["mob-681-33"] = "stranglethorn-tiger-skin",
    ["mob-767-8"] = "swamp-jaguar-skin",
    ["mob-1400-11"] = "wetlands-crocolisk",
    ["mob-3244-17"] = "barrens-strider-skin",
    ["mob-8600-139"] = "epl-bats",
}
