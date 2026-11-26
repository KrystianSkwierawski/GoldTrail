local _, A = ...

A.mobCampMeasurements = {
    [7132] = "Pętla obejmuje dwa rozlewiska. Inni gracze mogą wyczyścić oba przed Twoim powrotem.",
    [4494] = "Cel pojawia się przy jednej wieży. Po wyczyszczeniu tego miejsca kolejne zabójstwa zależą od odrodzenia Scarlet Spellbinder.",
}

-- Tempo to szacunek na spokojną godzinę razem z obiegiem trasy i zbieraniem łupu.
-- Pomiary AHledger (ahledger.com/wow-forever/npcs/) i Forever Drop Rate
-- (foreverdroprate.com) pochodzą z obserwacji graczy, stan na 24.11.2026.
-- ItemTree dostarcza punktów odniesienia z Classic Era oraz obserwacji z Forever.
-- Wydajność kopania jest liczona za udane wydobycie, także za kolejne użycia tej samej żyły.
-- W pozostałych metodach jednostką jest cel, zebrana roślina lub oskórowane zwierzę.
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
        id = "northshire-young-wolf", name = "Kły i skóry wilków w Northshire", kind = "mob",
        min = 1, mobLow = 1, mobHigh = 1, faction = "Alliance", pace = 48,
        place = "Elwynn Forest · Northshire Valley",
        action = "Obchodź drzewa i polany przy drodze po zachodniej stronie Northshire Abbey. Zabijaj Young Wolf i sprzedawaj zdobyte kły, pazury i skóry po powrocie do opactwa.",
        requirements = "Dostęp do Northshire. Nadaje się od początku gry bez profesji.",
        risk = "Nie zapuszczaj się do obozu koboldów i na pola po drugiej stronie rzeki.",
        outputs = {
            { id = 7073, chance = 0.379, qty = 1 }, -- Broken Fang
            { id = 7074, chance = 0.378, qty = 1 }, -- Chipped Claw
            { id = 4865, chance = 0.37, qty = 1 }, -- Ruined Pelt
        },
        source = "Szanse Classic Era (Keldurn, NPC 299). Szare łupy odnotowane w Forever (ItemTree). Tempo szacunkowe.",
    },
    {
        id = "coldridge-young-wolf", name = "Wilki na śniegu w Coldridge Valley", kind = "mob",
        min = 1, mobLow = 1, mobHigh = 1, faction = "Alliance", pace = 47,
        place = "Dun Morogh · Coldridge Valley",
        action = "Od Anvilmar przejdź między drzewami w stronę środka doliny. Okrąż polanę, zabijaj Ragged Young Wolf i wracaj do handlarza w Anvilmar.",
        requirements = "Dostęp do Coldridge Valley. Zabijaj pojedyncze cele na śniegu.",
        risk = "Omijaj jaskinię troggów i obozy trolli na zewnętrznych krańcach doliny.",
        outputs = {
            { id = 7073, chance = 0.39, qty = 1 }, -- Broken Fang
            { id = 7074, chance = 0.38, qty = 1 }, -- Chipped Claw
            { id = 4865, chance = 0.38, qty = 1 }, -- Ruined Pelt
        },
        source = "Szare łupy potwierdzone w Forever (ItemTree). Szanse z modelu Classic Era. Tempo szacunkowe.",
    },
    {
        id = "shadowglen-thistle-boar", name = "Dziki wokół drzewa w Shadowglen", kind = "mob",
        min = 1, mobLow = 1, mobHigh = 2, faction = "Alliance", pace = 46,
        place = "Teldrassil · Shadowglen",
        action = "Obejdź polanę dookoła drzewa Aldrassil i zabijaj Young Thistle Boar na leśnych skrajach. Zawracaj po zewnętrznym łuku wokół polany.",
        requirements = "Dostęp do Shadowglen. Zbieraj kły i zniszczone skóry dla handlarza.",
        risk = "Na pierwszym poziomie zostań w otwartym gaju. W głębi lasu znajdują się pająki i obozy grelli.",
        outputs = {
            { id = 7098, chance = 0.48, qty = 1 }, -- Splintered Tusk
            { id = 4865, chance = 0.49, qty = 1 }, -- Ruined Pelt
        },
        source = "Szare łupy potwierdzone w Forever (ItemTree). Szanse z modelu Classic Era. Tempo szacunkowe.",
    },
    {
        id = "trials-mottled-boar", name = "Kły dzików w Valley of Trials", kind = "mob",
        min = 1, mobLow = 1, mobHigh = 2, faction = "Horde", pace = 48,
        place = "Durotar · Valley of Trials",
        action = "Z The Den wyjdź na otwarty teren i zatocz pętlę między drogą a skałami doliny. Zabijaj Mottled Boar i wracaj do handlarza przy The Den.",
        requirements = "Dostęp do Valley of Trials. Farma bez profesji dla postaci na pierwszym poziomie.",
        risk = "W pierwszej kolejności bierz dziki na otwartym terenie i omiń jaskinię Burning Blade.",
        outputs = {
            { id = 7098, chance = 0.489, qty = 1 }, -- Splintered Tusk
            { id = 4865, chance = 0.486, qty = 1 }, -- Ruined Pelt
        },
        source = "Szare łupy potwierdzone w Forever (ItemTree). Szanse z modelu Classic Era. Tempo szacunkowe.",
    },
    {
        id = "red-cloud-plainstrider", name = "Pióra na Red Cloud Mesa", kind = "mob",
        min = 1, mobLow = 1, mobHigh = 2, faction = "Horde", pace = 46,
        place = "Mulgore · Red Cloud Mesa, pola za Camp Narache",
        action = "Od Camp Narache zrób krótki obieg otwartej łąki między namiotami a drogą na północ. Zabijaj zwykłe Plainstrider i sprzedawaj pióra oraz skorupki.",
        requirements = "Dostęp do Red Cloud Mesa. Wystarczy podstawowa broń.",
        risk = "Omiń ogrodzenia i wartowników Bristleback w południowo-wschodniej części płaskowyżu.",
        outputs = {
            { id = 7096, chance = 0.486, qty = 1 }, -- Plucked Feather
            { id = 4757, chance = 0.485, qty = 1 }, -- Cracked Egg Shells
            { id = 7097, chance = 0.171, qty = 1 }, -- Leg Meat
        },
        source = "Łup potwierdzony w Forever (ItemTree). Szanse z modelu Classic Era. Tempo szacunkowe.",
    },
    {
        id = "deathknell-scavenger", name = "Kły i pazury z Deathknell", kind = "mob",
        min = 1, mobLow = 1, mobHigh = 1, faction = "Horde", pace = 46,
        place = "Tirisfal Glades · Deathknell, polana poniżej krypty",
        action = "Zejdź drogą spod krypty na polanę. Zatocz obieg wzdłuż drzew przy drodze i zabijaj Young Scavenger. Łup odnieś do handlarza w Deathknell.",
        requirements = "Dostęp do Deathknell. Do handlu zbieraj szare kły, pazury i skóry.",
        risk = "Wybieraj młode cele przy drodze. Po drugiej stronie doliny są silniejsze nietoperze i pająki.",
        outputs = {
            { id = 7074, chance = 0.39, qty = 1 }, -- Chipped Claw
            { id = 4865, chance = 0.38, qty = 1 }, -- Ruined Pelt
            { id = 7073, chance = 0.38, qty = 1 }, -- Broken Fang
        },
        source = "Szare łupy potwierdzone w Forever (ItemTree). Szanse z modelu Classic Era. Tempo szacunkowe.",
    },
    {
        id = "elwynn-wolf", name = "Mięso wilków pod Goldshire", kind = "mob",
        min = 5, mobLow = 5, mobHigh = 6, faction = "Alliance", pace = 65,
        place = "Elwynn Forest · las na zachód od Goldshire",
        action = "Z Goldshire idź zachodnią drogą i odbij w las między nią a Stonefield Farm. Obejdź polany między zachodnim skrajem lasu (29, 73) a podejściem pod Mirror Lake (37, 63). Zabijaj Mangy Wolf.",
        requirements = "Najłatwiej zaczynać od pojedynczych wilków na skraju lasu.",
        risk = "Wilki chodzą między drzewami. Obchodź obozy gnolli bliżej rzeki.",
        outputs = {
            { id = 2672, chance = 0.771, qty = 1 }, -- Stringy Wolf Meat
            { id = 3300, chance = 0.299, qty = 1 }, -- Rabbit's Foot
            { id = 3299, chance = 0.156, qty = 1 }, -- Fractured Canine
        },
        source = "Miejsca i szanse Classic Era (ItemTree). Łupy potwierdzone w Forever (ItemTree). Tempo szacunkowe.",
    },
    {
        id = "durotar-crab", name = "Kraby na wybrzeżu Durotaru", kind = "mob",
        min = 7, mobLow = 7, mobHigh = 8, faction = "Horde", pace = 65,
        place = "Durotar · wybrzeże na wschód od Sen'jin Village",
        action = "Obchodź Surf Crawler na wschodnim brzegu od przeprawy na Echo Isles do plaży na północ od osady. Zawracaj wzdłuż linii wody.",
        requirements = "Wystarczy dostęp do wybrzeża. Szare łupy sprzedaj u handlarza.",
        risk = "Trzymaj się stałego lądu. Na Echo Isles są trolle, a na otwartej wodzie pojawia się zmęczenie.",
        outputs = {
            { id = 4873, chance = 0.54, qty = 1 }, -- Dry Hardened Barnacle
            { id = 4874, chance = 0.22, qty = 1 }, -- Clean Fishbones
        },
        source = "Łup potwierdzony w Forever (ItemTree). Szanse z Classic Era (ItemTree). Tempo szacunkowe.",
    },
    {
        id = "tirisfal-bat", name = "Skrzydła nietoperzy w Tirisfal", kind = "mob",
        min = 8, mobLow = 8, mobHigh = 9, faction = "Horde", pace = 65,
        place = "Tirisfal Glades · Balnir Farmstead i południowa strona drogi do The Bulwark",
        action = "Obejdź pola Balnir Farmstead, a potem szukaj Vampiric Duskbat wzdłuż ścieżki biegnącej na wschód. Zawróć przed The Bulwark.",
        requirements = "Skrzydła nadają się na aukcję. Kły, pazury i sierść mają wartość u handlarza.",
        risk = "Nie przekraczaj przejścia do Western Plaguelands. Spotkasz tam przeciwników wysokiego poziomu.",
        outputs = {
            { id = 12223, chance = 0.402, qty = 1 }, -- Meaty Bat Wing
            { id = 7073, chance = 0.207, qty = 1 }, -- Broken Fang
            { id = 7074, chance = 0.205, qty = 1 }, -- Chipped Claw
            { id = 6296, chance = 0.183, qty = 1 }, -- Patch of Bat Hair
        },
        source = "Miejsca i szanse Classic Era (ItemTree). Łupy potwierdzone w Forever (ItemTree). Tempo szacunkowe.",
    },
    {
        id = "elwynn-bandit", name = "Linen Cloth pod Goldshire", kind = "mob",
        min = 8, mobLow = 8, mobHigh = 9, faction = "Alliance", pace = 58,
        place = "Elwynn Forest · Fargodeep Mine i zagrody na południe od Goldshire",
        action = "Szukaj Defias Bandit na polach między Stonefield Farm a Maclure Vineyards. Przejdź brzegiem pól i wróć obok wejścia do kopalni.",
        requirements = "Na trasie zbieraj Linen Cloth z Defias Bandit.",
        risk = "Bandyci w obozie mogą dołączyć do walki. Wywabiaj ich pojedynczo na skraj pola.",
        outputs = {
            { id = 2589, chance = 0.318, qty = 1.5 }, -- Linen Cloth
        },
        source = "Pomiary otwarcia łupu w Forever (AHledger, NPC 116). Wielkość stosu to model 1–2 sztuk. Tempo szacunkowe.",
    },
    {
        id = "westfall-harvester", name = "Golem Isospring z Harvest Watcher", kind = "mob",
        min = 14, mobLow = 14, mobHigh = 15, faction = "Alliance", pace = 62,
        place = "Westfall · Furlbrow's Pumpkin Farm i pola The Molsen Farm",
        action = "Sprawdź Harvest Watcher na polach Furlbrow's Pumpkin Farm. Jeśli pola są zajęte, przejdź do gospodarstw po zachodniej stronie głównej drogi i obchodź uprawy The Molsen Farm.",
        requirements = "Farma bez profesji. Golem Isospring to część receptury inżynierskiej Forever.",
        risk = "Na polach wrogowie chodzą między rzędami upraw. W pobliżu The Molsen Farm można spotkać Foe Reaper 4000.",
        outputs = {
            { id = 255007, chance = 0.315, qty = 1 }, -- Golem Isospring
            { id = 814, chance = 0.315, qty = 1 }, -- Flask of Oil
            { id = 4361, chance = 0.043, qty = 1 }, -- Copper Tube
            { id = 4359, chance = 0.033, qty = 1 }, -- Handful of Copper Bolts
        },
        source = "Pomiar Forever Drop Rate (NPC 114, 92 ograbione cele). Łupy potwierdzone w ItemTree PlayerSources. Tempo szacunkowe.",
    },
    {
        id = "westfall-linen", name = "Len z Defias Pillager w Moonbrook", kind = "mob",
        min = 15, mobLow = 14, mobHigh = 15, faction = "Alliance", pace = 52,
        place = "Westfall · Moonbrook, zachodnie gospodarstwa",
        action = "Z Sentinel Hill zejdź drogą do Moonbrook. Obchodź skraj osady i zabijaj Defias Pillager na zewnątrz, a przy konkurencji sprawdź pola na północ od osady.",
        requirements = "Warto mieć przerwanie czaru albo plan, jak odciągnąć maga za róg.",
        risk = "Fireball zadaje duże obrażenia na tym poziomie. W budynkach łatwo ściągnąć kilku bandytów naraz.",
        outputs = {
            { id = 2589, chance = 0.3, qty = 2 }, -- Linen Cloth
        },
        source = "Pomiar Forever Drop Rate (NPC 589, tylko 10 ograbionych celów). Wielkość stosu przyjęta w modelu. Tempo szacunkowe.",
    },
    {
        id = "barrens-harpy", name = "Light Feather i wełna z harpii", kind = "mob",
        min = 16, mobLow = 16, mobHigh = 17, faction = "Horde", pace = 62,
        place = "The Barrens · The Dry Hills",
        action = "Z The Crossroads idź na północny zachód do The Dry Hills. Okrąż obóz po stokach i zabijaj Witchwing Slayer od zewnętrznych stanowisk.",
        requirements = "Warto odkładać Light Feather i Wool Cloth na aukcję.",
        risk = "Harpie stoją w grupach. Zbliżając się do środka obozu, można ściągnąć także Witchwing Windcaller.",
        outputs = {
            { id = 17056, chance = 0.273, qty = 1 }, -- Light Feather
            { id = 2592, chance = 0.174, qty = 1 }, -- Wool Cloth
            { id = 2589, chance = 0.149, qty = 1 }, -- Linen Cloth
            { id = 5115, chance = 0.226, qty = 1 }, -- Broken Wishbone
        },
        source = "Pióra i tkaniny: obserwacje Forever (AHledger, NPC 3278). Przyjęto jedną sztukę na trafienie. Broken Wishbone: Classic Era (ItemTree). Tempo szacunkowe.",
    },
    {
        id = "duskwood-wool", name = "Wełna z cmentarza Raven Hill", kind = "mob",
        min = 24, mobLow = 24, mobHigh = 25, faction = "Alliance", pace = 62,
        place = "Duskwood · Raven Hill Cemetery",
        action = "Obejdź zewnętrzne groby i ruiny Raven Hill Cemetery wokół polany. Zabijaj Skeletal Fiend na powierzchni.",
        requirements = "Odkładaj Wool Cloth i Silk Cloth. Trasę da się wykonać na powierzchni.",
        risk = "W kryptach i między nagrobkami stoją ciasne grupy nieumarłych. Omijaj elitarnych wędrowców.",
        outputs = {
            { id = 2592, chance = 0.221, qty = 1 }, -- Wool Cloth
            { id = 4306, chance = 0.038, qty = 1 }, -- Silk Cloth
            { id = 2589, chance = 0.027, qty = 1 }, -- Linen Cloth
        },
        source = "Obserwacje Forever (AHledger, NPC 531). Model liczy jedną sztukę na trafienie. Tempo szacunkowe.",
    },
    {
        id = "wetlands-crocolisk", name = "Mięso krokodyli z Wetlands", kind = "mob",
        min = 23, mobLow = 23, mobHigh = 24, pace = 57,
        place = "Wetlands · północne rozlewiska rzeki",
        action = "Od głównej drogi idź w północne rozlewiska. Szukaj Wetlands Crocolisk na brzegach między środkowym bagnem a zakolem poniżej Dun Modr i zawracaj wzdłuż wody.",
        requirements = "Na aukcję odkładaj Tender Crocolisk Meat. Pointy Crocolisk Tooth sprzedaj handlarzowi.",
        risk = "Krokodyle dobrze wtapiają się w wodę. Dla Hordy omijaj Menethil Harbor i jego straże.",
        outputs = wetlandCrocoliskLoot,
        source = "Łupy potwierdzone w Forever (ItemTree). Szanse z modelu Classic Era (ItemTree). Tempo szacunkowe.",
    },
    {
        id = "alterac-silk", name = "Jedwab z Crushridge Ogre", kind = "mob",
        min = 34, mobLow = 34, mobHigh = 35, pace = 62,
        place = "Alterac Mountains · południowe skraje Ruins of Alterac",
        action = "Podejdź od Hillsbrad Foothills i obchodź ruiny od południa oraz wschodu. Zabijaj zwykłe Crushridge Ogre na zewnątrz murów.",
        requirements = "Jedwab i wełnę zbierzesz bez profesji.",
        risk = "Silniejsze ogry pilnują wejść do ruin. Wyciągaj pojedyncze cele na zbocze.",
        outputs = {
            { id = 4306, chance = 0.264, qty = 1 }, -- Silk Cloth
            { id = 2592, chance = 0.045, qty = 1 }, -- Wool Cloth
        },
        source = "Obserwacje Forever (AHledger, NPC 2252). Model liczy jedną sztukę tkaniny na trafienie. Tempo szacunkowe.",
    },
    {
        id = "stranglethorn-basilisk", name = "Kolce bazyliszków na Savage Coast", kind = "mob",
        min = 34, mobLow = 33, mobHigh = 35, pace = 58,
        place = "Stranglethorn Vale · Savage Coast, ruiny Zul'Kunda",
        action = "Szukaj Crystal Spine Basilisk na brzegu od północnego skraju Zul'Kunda w kierunku otwartej plaży. Wracaj tą samą stroną wybrzeża.",
        requirements = "Odkładaj Large Fang. Kolce i pazury sprawdź u handlarza.",
        risk = "Petryfikacja ogranicza ruch. Trzymaj się plaży i omijaj trolle w ruinach oraz straże Grom'gol.",
        outputs = {
            { id = 1701, chance = 0.295, qty = 1 }, -- Curved Basilisk Claw
            { id = 1702, chance = 0.282, qty = 1 }, -- Intact Basilisk Spine
            { id = 1703, chance = 0.154, qty = 1 }, -- Crystal Basilisk Spine
            { id = 5637, chance = 0.038, qty = 1 }, -- Large Fang
        },
        source = "Pomiar Forever Drop Rate (NPC 689, 78 ograbionych celów). Tempo szacunkowe.",
    },
    {
        id = "badlands-earth", name = "Elemental Earth w Badlands", kind = "mob",
        min = 39, mobLow = 39, mobHigh = 40, pace = 57,
        place = "Badlands · południowe podnóże, na zachód od Agmond's End",
        action = "Przeszukuj pas zbocza na wschód od Camp Cagg, między południowymi obozami ogrów a Agmond's End. Licz tylko Rock Elemental. Zawróć, kiedy ściana doliny skręca na północ.",
        requirements = "Zbieraj Elemental Earth, Deeprock Salt, Solid Stone i szare odłamki.",
        risk = "Lesser Rock Elemental i Greater Rock Elemental mają osobne łupy. Omijaj ogry i straże Kargath.",
        outputs = {
            { id = 7067, chance = 0.131, qty = 1 }, -- Elemental Earth
            { id = 8150, chance = 0.115, qty = 1 }, -- Deeprock Salt
            { id = 7912, chance = 0.277, qty = 1 }, -- Solid Stone
            { id = 4784, chance = 0.568, qty = 1 }, -- Lifeless Stone
            { id = 4553, chance = 0.399, qty = 1 }, -- Jagged Piece of Stone
        },
        source = "Materiały: obserwacje Forever (AHledger, NPC 92), przyjęto jedną sztukę na trafienie. Szare łupy: Classic Era (ItemTree). Tempo szacunkowe.",
    },
    {
        id = "badlands-flame-sac", name = "Small Flame Sac w Lethlor Ravine", kind = "mob",
        min = 41, mobLow = 41, mobHigh = 43, pace = 49,
        place = "Badlands · Lethlor Ravine",
        action = "Okrążaj dno wschodniego wąwozu Lethlor Ravine od północnego wejścia do zakrętu na południe. Zbieraj łup ze Scalding Whelp.",
        requirements = "Small Flame Sac możesz sprzedać na aukcji.",
        risk = "Dorosłe smoki mogą być elitarne. Unikaj ich i ustawiaj walkę tak, by czary obszarowe nie ściągnęły sąsiednich piskląt.",
        outputs = {
            { id = 4402, chance = 0.129, qty = 1 }, -- Small Flame Sac
        },
        source = "Szansa z modelu Classic Era (ItemTree, NPC 2725). Tempo szacunkowe.",
    },
    {
        id = "tanaris-eggs", name = "Giant Egg z Fire Roc", kind = "mob",
        min = 43, mobLow = 43, mobHigh = 45, pace = 54,
        place = "Tanaris · pustynia na południowy zachód od Gadgetzan",
        action = "Od Gadgetzan jedź na zachód wzdłuż skraju pustyni, potem zatocz łuk na południe nad The Gaping Chasm. Szukaj Fire Roc na otwartej przestrzeni przed obozami ogrów.",
        requirements = "Odkładaj Giant Egg i Buzzard Wing. Hollow Wing Bone i Razor-sharp Beak sprawdź u handlarza.",
        risk = "Fire Roc krążą szeroko po pustyni. Przy pogoni uważaj na hieny i skorpiony.",
        outputs = {
            { id = 12207, chance = 0.36, qty = 1 }, -- Giant Egg
            { id = 3404, chance = 0.431, qty = 1 }, -- Buzzard Wing
            { id = 11418, chance = 0.221, qty = 1 }, -- Hollow Wing Bone
            { id = 5829, chance = 0.231, qty = 1 }, -- Razor-sharp Beak
        },
        source = "Szanse z modelu Classic Era (ItemTree). Jaja, skrzydła i kości odnotowano też w Forever. Tempo szacunkowe.",
    },
    {
        id = "tanaris-mageweave", name = "Mageweave Cloth w Dunemaul Compound", kind = "mob",
        min = 47, mobLow = 47, mobHigh = 48, pace = 58,
        place = "Tanaris · Dunemaul Compound",
        action = "Podejdź od strony pustyni i zrób pętlę po zewnętrznych namiotach. Zabijaj Dunemaul Brute na obrzeżu obozu i odciągaj je na otwartą przestrzeń.",
        requirements = "Farma Mageweave Cloth bez profesji. Zbieraj też monety i resztę łupu.",
        risk = "Między chatami stoją grupy ogrów. Walka w środku obozu ogranicza drogę odwrotu.",
        outputs = {
            { id = 4338, chance = 0.356, qty = 1 }, -- Mageweave Cloth
        },
        source = "Obserwacje Forever (AHledger, NPC 5474). Model liczy jedną sztukę tkaniny na trafienie. Tempo szacunkowe.",
    },
    {
        id = "felwood-ooze", name = "Szary łup ze szlamów w Felwood", kind = "mob",
        min = 49, mobLow = 49, mobHigh = 50, pace = 60,
        place = "Felwood · rozlewiska na południe od Jaedenar",
        action = "Idź od Emerald Sanctuary głównym szlakiem na północ. Przeszukaj zielone rozlewiska na południe od Jaedenar i zabijaj Cursed Ooze na powierzchni.",
        requirements = "Zostaw miejsce w torbach na szare przedmioty. Otwórz Scum Covered Bag i wyceń osobno jego zawartość.",
        risk = "Nie wchodź do jaskiń Jaedenar. Na przejściu mogą dołączyć demony i kultyści.",
        outputs = {
            { id = 3673, chance = 0.42, qty = 1 }, -- Broken Arrow
            { id = 3674, chance = 0.42, qty = 1 }, -- Decomposed Boot
            { id = 3670, chance = 0.42, qty = 1 }, -- Large Slimy Bone
            { id = 7296, chance = 0.41, qty = 1 }, -- Extinguished Torch
            { id = 20763, chance = 0.24, qty = 1 }, -- Broken Weapon
        },
        source = "Szare łupy według modelu Classic Era (ItemTree). Zawartość worków poza wyceną. Tempo szacunkowe.",
    },
    {
        id = "felwood-water", name = "Essence of Water w Irontree Woods", kind = "mob",
        measureCamp = A.mobCampMeasurements[7132],
        min = 53, mobLow = 53, mobHigh = 54, pace = 55,
        place = "Felwood · Irontree Woods",
        action = "W północnym Felwood obchodź zielone rozlewiska w rejonie (49, 24) i (50, 27). Przechodź między brzegami i zabijaj Toxic Horror, kiedy pojawiają się w wodzie.",
        requirements = "Wycena opiera się głównie na Essence of Water i Globe of Water. Przy dużej konkurencji tempo spada.",
        risk = "Poza brzegiem: niedźwiedzie i drzewce. Omijaj tłoczny środek rozlewiska.",
        outputs = {
            { id = 7080, chance = 0.072, qty = 1 }, -- Essence of Water
            { id = 7079, chance = 0.095, qty = 1 }, -- Globe of Water
            { id = 7070, chance = 0.065, qty = 1 }, -- Elemental Water
            { id = 4791, chance = 0.486, qty = 1 }, -- Enchanted Water
        },
        source = "Szanse z modelu Classic Era (ItemTree, NPC 7132). Przyjęto jedną sztukę na trafienie. Tempo szacunkowe.",
    },
    {
        id = "ungoro-fire", name = "Żywioł ognia w Fire Plume Ridge", kind = "mob",
        min = 54, mobLow = 54, mobHigh = 55, pace = 56,
        place = "Un'Goro Crater · Fire Plume Ridge",
        action = "Wejdź podnóżem na centralny wulkan i obchodź zewnętrzne półki. Zabijaj Living Blaze na obu stronach zbocza. Wróć do miejsca wejścia po przeciwnej stronie stożka.",
        requirements = "Weź atak lub czar spoza szkoły ognia.",
        risk = "Lawa i strome uskoki. Na zboczu omijaj elitarnego Blazerunnera.",
        outputs = {
            { id = 7078, chance = 0.031, qty = 1 }, -- Essence of Fire
            { id = 7068, chance = 0.067, qty = 1 }, -- Elemental Fire
            { id = 7077, chance = 0.067, qty = 1 }, -- Heart of Fire
            { id = 4787, chance = 0.423, qty = 1 }, -- Burning Pitch
        },
        source = "Szanse z modelu Classic Era (ItemTree, NPC 6521). Tempo szacunkowe.",
    },
    {
        id = "epl-bats", name = "Szary łup z Plaguebat", kind = "mob",
        min = 54, mobLow = 53, mobHigh = 55, pace = 61,
        place = "Eastern Plaguelands · południowy skraj na wschód od przeprawy w Thondroril River",
        action = "Od mostu idź drogą na wschód, a potem zatocz łuk wzdłuż południowej krawędzi. Zabijaj Plaguebat między przeprawą a Corin's Crossing.",
        requirements = "Wystarczą wolne torby. Bat Ear, Sleek Bat Pelt i Large Bat Fang sprzedasz u handlarza.",
        risk = "Pilnuj stada i uważaj na Fear. Monstrous Plaguebat i Noxious Plaguebat to inne cele.",
        outputs = plaguebatLoot,
        source = "Trasa i szare łupy według modelu Classic Era (ItemTree). Tempo szacunkowe.",
    },
    {
        id = "silithus-air", name = "Essence of Air w Crystal Vale", kind = "mob",
        min = 56, mobLow = 55, mobHigh = 57, pace = 57,
        place = "Silithus · Crystal Vale",
        action = "Od Cenarion Hold jedź na północny zachód. Między skałami Crystal Vale zrób pętlę wzdłuż podnóża i zabijaj Dust Stormer.",
        requirements = "Warto mieć szybkie leczenie po walce i miejsce na trzy materiały żywiołów.",
        risk = "Trasa jest otwarta na PvP. Omijaj obóz Twilight i inne żywiołaki, które mogą dołączyć do walki.",
        outputs = {
            { id = 7082, chance = 0.072, qty = 1 }, -- Essence of Air
            { id = 7069, chance = 0.114, qty = 1 }, -- Elemental Air
            { id = 7081, chance = 0.108, qty = 1 }, -- Breath of Wind
        },
        source = "Szanse z modelu Classic Era (ItemTree, NPC 11744). Tempo szacunkowe.",
    },
    {
        id = "wpl-crusader", name = "Runecloth i szansa na formułę Crusader", kind = "mob",
        measureCamp = A.mobCampMeasurements[4494],
        min = 58, mobLow = 57, mobHigh = 58, pace = 32,
        place = "Western Plaguelands · wieża na drodze do Hearthglen",
        action = "Podejdź od południa drogą ku Hearthglen. Sprawdź Scarlet Spellbinder przy wieży i na dostępnym podejściu. Po wyczyszczeniu wróć pod wzgórze.",
        requirements = "Przydaje się przerwanie czaru. Runecloth jest podstawą obiegu. W Classic Era z tego celu wypadała też formuła Crusader.",
        risk = "Elity w Hearthglen i mało miejsc odrodzenia. W wieży łatwo ściągnąć kilku przeciwników bez drogi ucieczki.",
        outputs = {
            { id = 14047, chance = 0.346, qty = 2 }, -- Runecloth
        },
        source = "Runecloth: model Classic Era (MetaForge, NPC 4494), założono 2 sztuki na trafienie. Formuła poza wyceną ze względu na niepewność dostępności. Tempo szacunkowe.",
    },
    {
        id = "elwynn-copper", name = "Miedź w Fargodeep Mine", kind = "gather",
        min = 7, mobLow = 5, mobHigh = 7, faction = "Alliance", skill = 186, rank = 1, pace = 30,
        place = "Elwynn Forest · Fargodeep Mine, Stonefield Farm",
        action = "Od Goldshire idź na południe pod Fargodeep Mine. Sprawdź skalny pas nad Stonefield Farm i wejście do kopalni. Wracaj wzdłuż skał po wschodniej stronie farmy.",
        requirements = "Mining 1, Mining Pick i śledzenie Find Minerals. Wydobywaj Copper Vein.",
        risk = "Koboldy w tunelu łatwo ściągają kolejne grupy. Przy niskim poziomie trzymaj się odkrytej części pętli.",
        outputs = {
            { id = 2770, chance = 0.993, qty = 1 }, -- Copper Ore
            { id = 2835, chance = 0.494, qty = 1.54 }, -- Rough Stone
            { id = 249391, chance = 0.012, qty = 1 }, -- Pyrite
        },
        source = "Forever Drop Rate (Copper Vein, 901 wydobyć). Pyrite to rzadki bonus. Tempo szacunkowe.",
    },
    {
        id = "durotar-copper", name = "Miedź w Drygulch Ravine", kind = "gather",
        min = 8, mobLow = 7, mobHigh = 11, faction = "Horde", skill = 186, rank = 1, pace = 32,
        place = "Durotar · Drygulch Ravine i zachodnie stoki Razor Hill",
        action = "Wyjdź z Razor Hill na północ i sprawdź skalne ściany Drygulch Ravine. Zejdź na południe wzdłuż zboczy od zachodniej strony drogi i zawróć pod Razor Hill.",
        requirements = "Mining 1, Mining Pick i Find Minerals. Szukaj Copper Vein na skałach.",
        risk = "Harpie w wąwozie i skorpiony przy skałach. W razie potrzeby kop na zewnętrznych stokach.",
        outputs = {
            { id = 2770, chance = 0.993, qty = 1 }, -- Copper Ore
            { id = 2835, chance = 0.494, qty = 1.54 }, -- Rough Stone
            { id = 249391, chance = 0.012, qty = 1 }, -- Pyrite
        },
        source = "Forever Drop Rate (Copper Vein, 901 wydobyć). Pyrite to rzadki bonus. Tempo szacunkowe.",
    },
    {
        id = "elwynn-peacebloom", name = "Peacebloom na południowych polach", kind = "gather",
        min = 5, faction = "Alliance", skill = 182, rank = 1, pace = 26,
        place = "Elwynn Forest · Stonefield Farm i Maclure Vineyards",
        action = "Z Goldshire idź na południe. Obejdź miedze obu gospodarstw i zaglądaj między drogę a brzeg rzeki. Zbieraj Peacebloom na otwartym terenie.",
        requirements = "Herbalism 1 i Find Herbs. Zbieraj również napotkany Silverleaf, jeśli chcesz wykorzystać oba zioła.",
        risk = "Nie przecinaj rzeki do Duskwood. Na polach omijaj obozy i grupy Defias.",
        outputs = {
            { id = 2447, chance = 1, qty = 1.5 }, -- Peacebloom
        },
        source = "Punkty Classic Era (ItemTree). Model 1–2 Peacebloom z udanego zbioru. Tempo szacunkowe.",
    },
    {
        id = "tirisfal-silverleaf", name = "Silverleaf na skraju lasu w Tirisfal", kind = "gather",
        min = 6, faction = "Horde", skill = 182, rank = 1, pace = 25,
        place = "Tirisfal Glades · las między Brill a Cold Hearth Manor",
        action = "Z Brill przejdź wzdłuż drzew na zachód. Zrób pętlę po skrajach lasu wokół Cold Hearth Manor, potem wróć od strony drogi.",
        requirements = "Herbalism 1 i Find Herbs. Wycena dotyczy Silverleaf.",
        risk = "Omijaj skupiska nieumarłych przy samych budynkach. Na ich terenie rośliny zbiera się wolniej.",
        outputs = {
            { id = 765, chance = 1, qty = 1.5 }, -- Silverleaf
        },
        source = "Punkty Classic Era (ItemTree). Model 1–2 Silverleaf z udanego zbioru. Tempo szacunkowe.",
    },
    {
        id = "elwynn-boar-skin", name = "Lekka skóra z dzików pod Goldshire", kind = "gather",
        killLoot = {
            { id = 769, chance = 0.758, qty = 1 }, -- Chunk of Boar Meat
            { id = 3171, chance = 0.273, qty = 1 }, -- Broken Boar Tusk
            { id = 771, chance = 0.181, qty = 1 }, -- Chipped Boar Tusk
        },
        min = 5, mobLow = 5, mobHigh = 6, faction = "Alliance", skill = 393, rank = 1, pace = 54,
        place = "Elwynn Forest · Stonefield Farm i pas pól nad rzeką",
        action = "Obejdź południowy skraj Stonefield Farm i przejdź wzdłuż rzeki ku Maclure Vineyards. Zabijaj, ograbiaj i skóruj Stonetusk Boar.",
        requirements = "Skinning 1 i Skinning Knife. Ograb całe ciało przed skórowaniem.",
        risk = "Trzymaj się elwynnskiego brzegu rzeki. Po drugiej stronie jest Duskwood.",
        outputs = {
            { id = 2318, chance = 0.393, qty = 1 }, -- Light Leather
            { id = 2934, chance = 0.607, qty = 1 }, -- Ruined Leather Scraps
        },
        source = "Skóry potwierdzone w Forever (ItemTree). Szanse z Classic Era (ItemTree). Tempo szacunkowe.",
    },
    {
        id = "barrens-strider-skin", name = "Light Leather z Greater Plainstrider", kind = "gather",
        killLoot = {
            { id = 5469, chance = 0.415, qty = 1 }, -- Strider Meat
            { id = 4775, chance = 0.104, qty = 1 }, -- Cracked Bill
            { id = 5114, chance = 0.105, qty = 1 }, -- Severed Talon
        },
        min = 11, mobLow = 11, mobHigh = 12, faction = "Horde", skill = 393, rank = 20, pace = 55,
        place = "The Barrens · równina po obu stronach drogi na północ od The Crossroads",
        action = "Z The Crossroads idź na północ. Okrąż równinę między drogą a skałami po zachodniej stronie i wracaj polami od wschodu. Skóruj Greater Plainstrider.",
        requirements = "Skinning 20 i Skinning Knife. W Forever może trafić się dodatkowo Pristine Leather.",
        risk = "Na otwartej równinie krążą lwy. Przy drodze omijaj patrolujących przeciwników.",
        outputs = {
            { id = 2318, chance = 0.601, qty = 1 }, -- Light Leather
            { id = 2934, chance = 0.348, qty = 1 }, -- Ruined Leather Scraps
            { id = 783, chance = 0.051, qty = 1 }, -- Light Hide
        },
        source = "Szanse z Classic Era (ItemTree). Pristine Leather potwierdzone w Forever, poza wyceną z powodu niepewnej szansy. Tempo szacunkowe.",
    },
    {
        id = "barrens-briarthorn", name = "Briarthorn i Swiftthistle w Barrens", kind = "gather",
        min = 16, faction = "Horde", skill = 182, rank = 70, pace = 25,
        place = "The Barrens · The Stagnant Oasis i zbocza na południu",
        action = "Z The Crossroads jedź do The Stagnant Oasis. Objedź wodę, sprawdź podstawy skał i zarośla wzdłuż zboczy na południe od oazy, potem zatocz pętlę na zachód.",
        requirements = "Herbalism 70 i Find Herbs. Swiftthistle i Frilled Lichen mogą wypaść przy zbieraniu Briarthorn.",
        risk = "Przy wodzie omijaj obozowiska Kolkarów. W Southern Barrens przeciwnicy mają wyższy poziom.",
        outputs = {
            { id = 2450, chance = 1, qty = 1.95 }, -- Briarthorn
            { id = 2452, chance = 0.279, qty = 1.67 }, -- Swiftthistle
            { id = 249399, chance = 0.186, qty = 1 }, -- Frilled Lichen
        },
        source = "Forever Drop Rate (Briarthorn, 43 zbiory z wielu stref). Mała próba, zwłaszcza dla porostu. Tempo szacunkowe.",
    },
    {
        id = "westfall-briarthorn", name = "Briarthorn na polach Westfall", kind = "gather",
        min = 16, faction = "Alliance", skill = 182, rank = 70, pace = 23,
        place = "Westfall · The Molsen Farm, Moonbrook i The Dagger Hills",
        action = "Od The Molsen Farm trzymaj się zarośli po zachodniej stronie drogi. Przejdź skrajem Moonbrook na skarpy The Dagger Hills i wróć wzdłuż zachodnich miedz.",
        requirements = "Herbalism 70 i Find Herbs. Wycena obejmuje dodatkowy łup przy Briarthorn.",
        risk = "Nie przechodź środkiem Moonbrook. Defias Pillager atakuje z daleka, a na południu mogą trafić się wyższe poziomy.",
        outputs = {
            { id = 2450, chance = 1, qty = 1.95 }, -- Briarthorn
            { id = 2452, chance = 0.279, qty = 1.67 }, -- Swiftthistle
            { id = 249399, chance = 0.186, qty = 1 }, -- Frilled Lichen
        },
        source = "Forever Drop Rate (Briarthorn, 43 zbiory z wielu stref). Mała próba, zwłaszcza dla porostu. Tempo szacunkowe.",
    },
    {
        id = "wetlands-tin", name = "Cyna koło Thelgen Rock", kind = "gather",
        min = 23, faction = "Alliance", skill = 186, rank = 65, pace = 27,
        place = "Wetlands · Thelgen Rock i podnóże wzgórz",
        action = "Z drogi między Greenwarden's Grove a Dun Algaz podejdź do Thelgen Rock. Sprawdź odkryte ściany skalne wokół wejścia. Gdy teren bezpieczny, zajrzyj do pierwszej komory i wróć podnóżem gór.",
        requirements = "Mining 65, Mining Pick i Find Minerals. Wydobywaj Tin Vein.",
        risk = "W grocie są grupy pająków. Przy przeciwnikach wyższego poziomu trzymaj się odkrytej części pętli.",
        outputs = {
            { id = 2771, chance = 1, qty = 1 }, -- Tin Ore
            { id = 2836, chance = 0.407, qty = 1.46 }, -- Coarse Stone
            { id = 249391, chance = 0.037, qty = 1 }, -- Pyrite
        },
        source = "Forever Drop Rate (Tin Vein, 519 wydobyć z wielu stref). Tempo szacunkowe.",
    },
    {
        id = "silverpine-tin", name = "Cyna na obrzeżach Silverpine", kind = "gather",
        min = 19, faction = "Horde", skill = 186, rank = 65, pace = 27,
        place = "Silverpine Forest · Deep Elem Mine i Beren's Peril",
        action = "Z The Sepulcher przejdź do Deep Elem Mine. Przejrzyj ściany przy wejściu, potem kieruj się skalnym wschodnim zboczem na południe ku Beren's Peril. Wróć zachodnią stroną drogi.",
        requirements = "Mining 65, Mining Pick i Find Minerals. Copper Vein możesz wykopać przy okazji.",
        risk = "W tunelach przeciwnicy stoją gęsto. W lesie omijaj elitarne Son of Arugal.",
        outputs = {
            { id = 2771, chance = 1, qty = 1 }, -- Tin Ore
            { id = 2836, chance = 0.407, qty = 1.46 }, -- Coarse Stone
            { id = 249391, chance = 0.037, qty = 1 }, -- Pyrite
        },
        source = "Forever Drop Rate (Tin Vein, 519 wydobyć z wielu stref). Tempo szacunkowe.",
    },
    {
        id = "wetlands-crocolisk-skin", name = "Light i Medium Leather z krokodyli", kind = "gather",
        campKey = "wetlands-crocolisk", killLoot = wetlandCrocoliskLoot,
        min = 24, mobLow = 23, mobHigh = 24, skill = 393, rank = 120, pace = 47,
        place = "Wetlands · północne zakola wody poniżej Dun Modr",
        action = "Okrąż płytkie rozlewiska pomiędzy główną drogą a rzeką. Zabijaj i skóruj Wetlands Crocolisk na brzegu. Wracaj drugim brzegiem.",
        requirements = "Skinning 120 i Skinning Knife. Dodatkowo zbieraj Tender Crocolisk Meat i zęby.",
        risk = "W wodzie łatwo przeoczyć następnego krokodyla. Horda omija Menethil Harbor.",
        outputs = {
            { id = 2319, chance = 0.507, qty = 1 }, -- Medium Leather
            { id = 2318, chance = 0.419, qty = 1 }, -- Light Leather
            { id = 4232, chance = 0.049, qty = 1 }, -- Medium Hide
            { id = 783, chance = 0.024, qty = 1 }, -- Light Hide
        },
        source = "Zwykły łup odnotowano w Forever. Szanse zwykłego łupu i skór z modelu Classic Era (ItemTree). Tempo obejmuje zabicie, ograbienie i oskórowanie.",
    },
    {
        id = "needles-iron", name = "Żelazo przy ścianach Thousand Needles", kind = "gather",
        min = 30, skill = 186, rank = 125, pace = 30,
        place = "Thousand Needles · The Screeching Canyon, Splithoof Crag",
        action = "Na dnie kanionu jedź pod ścianą od The Screeching Canyon na wschód ku Splithoof Crag. Zawracaj wzdłuż przeciwległej ściany. Sprawdzaj urwiska i wejścia do grot.",
        requirements = "Mining 125, Mining Pick i Find Minerals. Wydobywaj Iron Deposit.",
        risk = "Przeciwnicy przy wejściach do grot stoją grupami. Przymierze powinno ominąć Freewind Post i The Great Lift.",
        outputs = {
            { id = 2772, chance = 0.996, qty = 1 }, -- Iron Ore
            { id = 2838, chance = 0.410, qty = 1.99 }, -- Heavy Stone
            { id = 249391, chance = 0.018, qty = 1 }, -- Pyrite
        },
        source = "Forever Drop Rate (Iron Deposit, 680 wydobyć z wielu stref). Tempo szacunkowe.",
    },
    {
        id = "riverglades-iron", name = "Żelazo na stokach Riverglades", kind = "gather",
        min = 36, skill = 186, rank = 125, pace = 29,
        place = "Riverglades · wyżyny między Sunnyglade a Rog'mar",
        action = "Sprawdź skały między Sunnyglade (52, 51) a stokiem po zachodniej stronie Rog'mar (57, 45). Poprowadź nawrót wzdłuż odkrytej krawędzi na zachód od obu punktów.",
        requirements = "Dostęp do Riverglades, Mining 125, Mining Pick i Find Minerals.",
        risk = "Omijaj zabudowania i straże w osadach drugiej frakcji. Podchodź do złóż od strony otwartej skarpy.",
        outputs = {
            { id = 2772, chance = 0.996, qty = 1 }, -- Iron Ore
            { id = 2838, chance = 0.410, qty = 1.99 }, -- Heavy Stone
            { id = 249391, chance = 0.018, qty = 1 }, -- Pyrite
        },
        source = "Lokalizacje i łup z Forever Drop Rate (Iron Deposit). Szanse z wielu stref, tempo szacunkowe.",
    },
    {
        id = "stranglethorn-tiger-skin", name = "Medium Leather z młodych tygrysów", kind = "gather",
        killLoot = {
            { id = 12202, chance = 0.586, qty = 1 }, -- Tiger Meat
            { id = 1686, chance = 0.395, qty = 1 }, -- Bristly Whisker
            { id = 1687, chance = 0.110, qty = 1 }, -- Retractable Claw
        },
        min = 31, mobLow = 29, mobHigh = 31, skill = 393, rank = 155, pace = 53,
        place = "Stranglethorn Vale · las wokół Nesingwary's Expedition",
        action = "Od obozu łowców przejdź polanami na północ i zachód, a potem wróć przez południowy brzeg lasu. Zabijaj i skóruj Young Stranglethorn Tiger.",
        requirements = "Skinning 155 i Skinning Knife. Tiger Meat możesz zbierać razem ze skórą.",
        risk = "Pantery podchodzą znienacka. Na serwerach PvP okolice obozu i drogi bywają ruchliwe.",
        outputs = {
            { id = 2319, chance = 0.728, qty = 1 }, -- Medium Leather
            { id = 4234, chance = 0.201, qty = 1 }, -- Heavy Leather
            { id = 4232, chance = 0.050, qty = 1 }, -- Medium Hide
            { id = 4235, chance = 0.020, qty = 1 }, -- Heavy Hide
        },
        source = "Szanse zwykłego łupu i skór z modelu Classic Era (ItemTree). Zwykły łup liczony po jednej sztuce przy trafieniu. Tempo szacunkowe.",
    },
    {
        id = "arathi-goldthorn", name = "Goldthorn na zboczach Arathi", kind = "gather",
        min = 34, skill = 182, rank = 170, pace = 23,
        place = "Arathi Highlands · wschodni grzbiet, na północ od Hammerfall",
        action = "Od Circle of East Binding kieruj się pod skalną krawędź. Obchodź wschodnie stoki ku północy i wróć wzdłuż grzbietu. Sprawdzaj podstawy skał.",
        requirements = "Herbalism 170 i Find Herbs. Model dotyczy zbierania Goldthorn.",
        risk = "Przymierze omija bramy Hammerfall. W obszarze Circle of East Binding atakują żywiołaki.",
        outputs = {
            { id = 3821, chance = 1, qty = 1.5 }, -- Goldthorn
        },
        source = "Punkty Classic Era (ItemTree). Model 1–2 Goldthorn z udanego zbioru. Tempo szacunkowe.",
    },
    {
        id = "swamp-jaguar-skin", name = "Heavy Leather ze Swamp Jaguar", kind = "gather",
        killLoot = {
            { id = 1688, chance = 0.639, qty = 1 }, -- Long Soft Tail
            { id = 1686, chance = 0.178, qty = 1 }, -- Bristly Whisker
        },
        min = 37, mobLow = 36, mobHigh = 37, skill = 393, rank = 185, pace = 53,
        place = "Swamp of Sorrows · las i groble na zachód od Stonard",
        action = "Idź zachodnim skrajem bagna i obejdź lądowe wysepki po północnej stronie drogi. Skóruj Swamp Jaguar, zawracając przed zabudowaniami Stonard.",
        requirements = "Skinning 185 i Skinning Knife. Zwykły łup obejmuje m.in. Long Soft Tail.",
        risk = "Jaguary są skryte. Sojusz omija Stonard i kieruje się groblami po zachodniej stronie.",
        outputs = {
            { id = 4234, chance = 0.767, qty = 1 }, -- Heavy Leather
            { id = 4304, chance = 0.203, qty = 1 }, -- Thick Leather
            { id = 4235, chance = 0.030, qty = 1 }, -- Heavy Hide
        },
        source = "Szanse zwykłego łupu i skór z modelu Classic Era (ItemTree). Zwykły łup liczony po jednej sztuce przy trafieniu. Tempo szacunkowe.",
    },
    {
        id = "badlands-mithril", name = "Mithril na obrzeżach Badlands", kind = "gather",
        min = 42, skill = 186, rank = 175, pace = 30,
        place = "Badlands · skały między Camp Cagg i południowo-zachodnim narożnikiem",
        action = "Sprawdź odsłonięte skały nad Camp Cagg. Jedź zachodnim podnóżem na południe, potem wzdłuż południowego zbocza na wschód. Zawróć przed ciasnym przejściem między obozami ogrów.",
        requirements = "Mining 175, Mining Pick i Find Minerals. Liczone jest wydobycie z Mithril Deposit.",
        risk = "Ogry blisko obozu, żywiołaki skalne na południowym zachodzie i straże Hordy przy Kargath.",
        outputs = {
            { id = 3858, chance = 1, qty = 1 }, -- Mithril Ore
            { id = 7912, chance = 0.40, qty = 2 }, -- Solid Stone
        },
        source = "Model Classic Era dla Mithril Deposit (ItemTree), przeliczony na jedno wydobycie. Tempo szacunkowe.",
    },
    {
        id = "feralas-sungrass", name = "Sungrass na polanach Feralas", kind = "gather",
        min = 44, skill = 182, rank = 230, pace = 23,
        place = "Feralas · polany między The High Wilderness a Ruins of Isildien",
        action = "Na południe od głównej drogi przejedź pętlę skrajem polan między środkową doliną a zewnętrzną częścią ruin. Szukaj Sungrass w trawie.",
        requirements = "Herbalism 230 i Find Herbs. Wierzchowiec pomaga na przejazdach między polanami.",
        risk = "Centrum ruin zajmują ogry. Przymierze omija Camp Mojache, a Horda straże Feathermoon.",
        outputs = {
            { id = 8838, chance = 1, qty = 1.5 }, -- Sungrass
        },
        source = "Punkty Classic Era (ItemTree). Model 1–2 Sungrass z udanego zbioru. Tempo szacunkowe.",
    },
    {
        id = "felwood-gromsblood", name = "Gromsblood na skraju Jaedenar", kind = "gather",
        min = 50, skill = 182, rank = 250, pace = 19,
        place = "Felwood · od Jaedenar do Ruins of Constellas",
        action = "Sprawdzaj zewnętrzne skarpy Jaedenar, potem zjedź wzdłuż zachodnich zboczy w stronę Ruins of Constellas. Szukaj Gromsblood przy miejscach skażonych przez demony.",
        requirements = "Herbalism 250 i Find Herbs. Zbieraj na otwartej powierzchni.",
        risk = "Demony i kultyści stoją w grupach w ruinach. W jaskiniach droga odwrotu jest długa.",
        outputs = {
            { id = 8846, chance = 1, qty = 1.5 }, -- Gromsblood
        },
        source = "Punkty Classic Era (ItemTree). Model 1–2 Gromsblood z udanego zbioru. Tempo szacunkowe.",
    },
    {
        id = "ungoro-dreamfoil", name = "Dreamfoil wokół zachodu Un'Goro", kind = "gather",
        min = 52, skill = 182, rank = 270, pace = 24,
        place = "Un'Goro Crater · zachodnie polany, Golakka Hot Springs i południe od Fire Plume Ridge",
        action = "Z Golakka Hot Springs przejdź łukiem po zachodnich polanach. Przetnij skraj krateru na południe od Fire Plume Ridge, potem wróć otwartym terenem nad jeziorem.",
        requirements = "Herbalism 270 i Find Herbs. Zbieraj Dreamfoil na polanach i skrajach zarośli.",
        risk = "Patrolują elitarne Devilsaur. Na zboczach wulkanu łatwo ściągnąć żywiołaki.",
        outputs = {
            { id = 13463, chance = 1, qty = 1.5 }, -- Dreamfoil
        },
        source = "Punkty Classic Era (ItemTree). Model 1–2 Dreamfoil z udanego zbioru. Tempo szacunkowe.",
    },
    {
        id = "winterspring-thorium", name = "Thorium i Arcane Crystal przy Everlook", kind = "gather",
        min = 57, skill = 186, rank = 275, pace = 27,
        place = "Winterspring · Ice Thistle Hills i zbocza na południe od Everlook",
        action = "Z Everlook sprawdź skarpy Ice Thistle Hills. Kontynuuj wzdłuż skalnego brzegu, a na południu zawróć pod wejściem do Frostwhisper Gorge. Szukaj Rich Thorium Vein.",
        requirements = "Mining 275, Mining Pick i Find Minerals. Na krótkiej sesji kryształ może w ogóle się nie pojawić.",
        risk = "Zostań na skraju Frostwhisper Gorge. Żyją tam elitarne olbrzymy.",
        outputs = {
            { id = 10620, chance = 1, qty = 1 }, -- Thorium Ore
            { id = 12365, chance = 0.40, qty = 2 }, -- Dense Stone
            { id = 12363, chance = 0.029, qty = 1 }, -- Arcane Crystal
        },
        source = "Model Classic Era dla Rich Thorium Vein (ItemTree), przeliczony na jedno wydobycie. Tempo szacunkowe.",
    },
    {
        id = "winterspring-icecap", name = "Icecap na polanach pod Everlook", kind = "gather",
        min = 55, skill = 182, rank = 290, pace = 24,
        place = "Winterspring · śnieżne polany od Everlook ku Mazthoril",
        action = "Wyjedź z Everlook na zachód, zakręć na południowy wschód poprzez polany pod drogą i zawróć spod stoków w kierunku Everlook. Sprawdzaj Icecap na otwartym śniegu.",
        requirements = "Herbalism 290 i Find Herbs. Objeżdżaj dookoła, jeśli w sąsiedztwie zbierają inni.",
        risk = "Nie wchodź do jaskini Mazthoril, gdzie są elitarne smoki. Nie zjeżdżaj do Frostwhisper Gorge.",
        outputs = {
            { id = 13467, chance = 1, qty = 1.5 }, -- Icecap
        },
        source = "Punkty Classic Era (ItemTree). Model 1–2 Icecap z udanego zbioru. Tempo szacunkowe.",
    },
    {
        id = "epl-bat-skin", name = "Rugged Leather z Plaguebat", kind = "gather",
        campKey = "epl-bats", killLoot = plaguebatLoot,
        min = 55, mobLow = 53, mobHigh = 55, skill = 393, rank = 275, pace = 52,
        place = "Eastern Plaguelands · południowy skraj na wschód od przeprawy w Thondroril River",
        action = "Po przejściu mostu odbij na południe od drogi. Zabijaj, ograbiaj i skóruj Plaguebat wzdłuż wzgórz. Wracaj po stronie głównego traktu.",
        requirements = "Skinning 275 i Skinning Knife. Z łupu podstawowego dostaniesz też przedmioty dla handlarza.",
        risk = "Fear może wciągnąć cię w sąsiadujące grupy. Omijaj silniejsze odmiany nietoperzy.",
        outputs = {
            { id = 8170, chance = 0.497, qty = 1 }, -- Rugged Leather
            { id = 4304, chance = 0.431, qty = 1 }, -- Thick Leather
            { id = 8171, chance = 0.042, qty = 1 }, -- Rugged Hide
            { id = 8169, chance = 0.029, qty = 1 }, -- Thick Hide
        },
        source = "Szanse zwykłego łupu i skór z modelu Classic Era (ItemTree). Tempo obejmuje zabicie, ograbienie i oskórowanie.",
    },
}
