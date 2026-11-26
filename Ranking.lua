local _, A = ...
local fmt, floor = string.format, math.floor
local unpack = unpack or table.unpack

function A.ProfileText(profile)
    local names = {}
    for _, skill in pairs(profile.skills) do
        names[#names + 1] = fmt("%s %d/%d", skill.name, skill.rank, skill.max or skill.rank)
    end
    table.sort(names)
    return fmt("Poziom %d  •  %s", profile.level, #names > 0 and table.concat(names, "  ·  ") or "Brak odczytanych profesji")
end

local function saleAssumptions()
    if A.charDB.vendorOnly then return "Sprzedaż u kupca po cenie odkupu za sztukę." end
    return fmt("Model sprzedaży: %d%% sztuk wystawionych na AH znajduje nabywcę przy prowizji 5%%. Resztę oddajesz kupcowi. To założenie, które możesz zmienić: /szlak zbyt 70. Depozyty utracone przy nieudanych aukcjach pominięto.", A.charDB.sellThrough)
end

local function prices(q)
    return "AH " .. A.AuctionText(q) .. "  ·  odkup u kupca " .. A.Money(q.sell)
end

local function paceText(rate)
    return (fmt("%.2f", rate):gsub("0+$", ""):gsub("%.$", ""):gsub("%.", ","))
end

local function routePace(route, profile, row, details)
    local personal, supply = A.FarmSettings(row)
    local campKey = row.campKey
    if route.measureCamp then details[#details + 1] = route.measureCamp end
    local cap
    if supply then
        cap = supply.count * 60 / supply.minutes
        details[#details + 1] = fmt("Podczas Twojego obiegu (%s min) liczba dostępnych celów wyniosła %d. Limit obozu to %s/h. Powtórz pomiar po zmianie warstwy lub konkurencji.", paceText(supply.minutes), supply.count, paceText(cap))
    end
    local unit = route.killLoot and "zabitych i oskórowanych zwierząt" or (campKey and "zabitych mobów" or "udanych zbiorów")
    if personal ~= nil then
        details[#details + 1] = fmt("Twój pomiar: %s %s na godzinę, razem z bieganiem i czekaniem. /szlak tempo auto przywraca obliczenia.", paceText(personal), unit)
        return personal
    end
    if route.measureCamp and not cap then
        details[#details + 1] = "Zmierz pełny obieg razem z czekaniem na odrodzenie. Przykład: 4 dostępne cele co 10 min wpisz jako /szlak oboz 4 10. Możesz też podać rzeczywiste zabójstwa na godzinę przez /szlak tempo."
        return nil
    end
    local diff = (route.paceMobLevel or route.mobHigh or route.min) - profile.level
    local factor = 1
    local combat = route.kind == "mob" or route.killLoot
    if diff >= 4 and combat then factor = 0.45 elseif diff >= 3 then factor = 0.60
    elseif diff == 2 and combat then factor = 0.70 elseif diff >= 1 then factor = 0.80
    elseif diff <= -5 and route.kind == "mob" and cap then factor = 1.15 end
    local rate = math.max(1, floor(route.pace * factor + 0.5))
    if cap then rate = math.min(rate, cap) end
    details[#details + 1] = fmt("Szacowane tempo: %s %s/h (bazowo %d, korekta za poziom ×%.2f).", paceText(rate), unit, route.pace, factor)
    if campKey and not cap then
        details[#details + 1] = "Szacunek zakłada wolną trasę. Aby uwzględnić szukanie i odrodzenia, zmierz dostępne cele w pełnym cyklu, np. /szlak oboz 4 10. Własne tempo końcowe podasz przez /szlak tempo."
    end
    return rate
end

local function lootValue(outputs, rate, quotes, details)
    local expected, vendor, priced, observedValue, observedPriced = 0, 0, 0, 0, 0
    local conditional = 0
    local lines = details and {}
    for _, output in ipairs(outputs) do
        if output.perLootWindow then conditional = conditional + 1 end
        if lines or not output.perLootWindow then
            local q = A.Quote(quotes, output.id)
            local value, channel = A.Sale(q)
            local contribution
            if not output.perLootWindow then
                local perAction = output.chance * output.qty
                if value ~= nil then
                    contribution = perAction * value
                    expected = expected + contribution
                    priced = priced + 1
                    if output.observed then
                        observedValue = observedValue + contribution
                        observedPriced = observedPriced + 1
                    end
                end
                vendor = vendor + perAction * (q.sell or 0)
            end
            if lines then
                lines[#lines + 1] = {output = output, quote = q, channel = channel, contribution = contribution}
            end
        end
    end
    if lines then
        table.sort(lines, function(a, b)
            local left, right = a.contribution or -1, b.contribution or -1
            if left ~= right then return left > right end
            return a.output.id < b.output.id
        end)
        for _, line in ipairs(lines) do
            local output, q = line.output, line.quote
            local hourly = rate and not output.perLootWindow and fmt(" → %.1f szt./h", rate * output.chance * output.qty) or ""
            local contribution = line.contribution and (" Wkład na próbę: " .. A.Money(line.contribution) .. ".") or ""
            local scope = output.perLootWindow and " w otwartych oknach łupu" or ""
            details[#details + 1] = fmt("%s — szansa %.2f%%%s, %.2f szt. przy trafieniu%s. %s. Sprzedaż: %s.%s",
                q.name, 100 * output.chance, scope, output.qty, hourly, prices(q), line.channel, contribution)
            if output.perLootWindow then
                details[#details + 1] = "Obserwację pominięto w wycenie. Brak przelicznika na jedno zabicie."
            end
            if output.sample and output.sample > 0 then
                local chance, sample = output.chance, output.sample
                local zSquared = 1.96^2
                local denominator = 1 + zSquared / sample
                local center = (chance + zSquared / (2 * sample)) / denominator
                local margin = 1.96 * math.sqrt((chance * (1 - chance) + zSquared / (4 * sample)) / sample) / denominator
                local unit = output.sampleUnit == "killed" and "zabić" or "okien łupu"
                details[#details + 1] = fmt("Próba: %d %s. Przedział ufności 95%%: %.1f–%.1f%%.", sample, unit,
                    100 * math.max(0, center - margin), 100 * math.min(1, center + margin))
            end
            if output.source then details[#details + 1] = output.source end
            if not output.perLootWindow and rate and rate >= 1 and output.chance < 0.1 then
                local attempts = floor(rate)
                details[#details + 1] = fmt("Po %d niezależnych próbach szansa, że ani razu nie wypadnie %s, wynosi ok. %.0f%%.", attempts, q.name, 100 * (1 - output.chance)^attempts)
            end
        end
    end
    return expected, vendor, priced, observedValue, observedPriced, conditional
end

local function routeRow(route, profile, quotes, includeDetails, estimates)
    local skill = profile.skills[route.skill]
    local combat = route.kind == "mob" or route.killLoot
    local buffer = combat and (A.charDB.mobBuffer or 4) or 0
    if profile.level + buffer < route.min
        or (route.skill and (not skill or (skill.effectiveRank or skill.rank) < route.rank)) then return end
    local required = combat and "Tempo zależy od różnicy poziomów" or fmt("Postać od poz. %d", route.min)
    if route.skill then required = required .. fmt(" · %s %d (masz %d)", skill.name, route.rank, skill.effectiveRank or skill.rank) end
    if route.mobLow and route.mobHigh then required = required .. fmt(" · przeciwnicy %d–%d", route.mobLow, route.mobHigh) end
    local campKey = combat and (route.campKey or route.id) or nil
    local row = {id = route.id, kind = route.kind, name = route.name, subtitle = route.place, campKey = campKey, spot = route.spot}
    if route.territory and route.territory ~= "Contested" and route.territory ~= profile.faction and profile.faction then
        row.subtitle = row.subtitle .. " · teren drugiej frakcji"
    end
    local risk = route.risk
    if route.faction and route.faction ~= profile.faction then
        risk = risk .. " Uważaj na strażników i wrogie osady po drodze."
    end
    if combat and not route.npcId and route.mobHigh and route.mobHigh > profile.level then
        risk = risk .. " Cel może mieć wyższy poziom od postaci."
    end
    local d = {route.action, "Gdzie: " .. route.place, "Wymagania: " .. required .. ". " .. route.requirements,
        "Ryzyko: " .. risk}
    local rate = routePace(route, profile, row, d)
    local killValue, killVendor, killPriced, killCount = 0, 0, 0, 0
    if route.killLoot then
        d[#d + 1] = "Łup po zabiciu"
        killCount = #route.killLoot
        killValue, killVendor, killPriced = lootValue(route.killLoot, rate, quotes, includeDetails and d)
        d[#d + 1] = "Łup ze skórowania"
    end
    local estimate = estimates and estimates[route.outputs]
    if not estimate then
        estimate = {lootValue(route.outputs, rate, quotes, includeDetails and d)}
        if estimates then estimates[route.outputs] = estimate end
    end
    local value, vendor, priced, observedValue, observedPriced, conditional = unpack(estimate)
    local count = #route.outputs - conditional
    local complete = priced + killPriced == count + killCount
    if rate == 0 then
        row.value = 0
        d[#d + 1] = "Przy zerowym tempie szacowany zarobek wynosi 0c na godzinę."
    elseif route.lootUnknown then
        row.label = "Brak danych o łupie"
    elseif count + killCount == 0 then
        row.label = "Brak szansy na jedno zabicie"
    elseif rate == nil then
        row.label = "Zmierz dostępność mobów"
        if complete or priced > 0 then
            d[#d + 1] = "Wartość wycenionego łupu na próbę: " .. A.Money(value + killValue) .. "."
        end
    elseif complete or (route.npcId and priced > 0) then
        row.value = rate * (value + killValue)
        row.partial = not complete
        d[#d + 1] = "Wartość łupów za 60 min: " .. A.Money(row.value) .. ". U kupca: " .. A.Money(rate * (vendor + killVendor)) .. ". Dojazd i naprawy są poza kalkulacją."
        if combat then d[#d + 1] = "Wartość wycenionego łupu na próbę: " .. A.Money(value + killValue) .. "." end
        if observedPriced > 0 then
            d[#d + 1] = "Przedmioty z pomiarów Forever wnoszą do wyniku " .. A.Money(rate * observedValue) .. " / 60 min."
        end
        if not complete then
            d[#d + 1] = fmt("Częściowa wycena: jest cena dla %d z %d pozycji łupu.", priced, count)
        end
    else
        row.label = "Brak danych o łupie"
    end
    if includeDetails then
        d[#d + 1] = "Podstawa szacunku: " .. route.source
        d[#d + 1] = saleAssumptions()
        row.details = d
    else
        row.loadDetails = function() return routeRow(route, profile, quotes, true).details end
    end
    return row
end

local function bagCount(id, inventory)
    if inventory[id] == nil then
        local getCount = C_Item and C_Item.GetItemCount or GetItemCount
        inventory[id] = getCount and getCount(id, false, false, false) or 0
    end
    return inventory[id]
end

local function shoppingCost(inputs, batch, details)
    local outlay, cost = 0, 0
    for _, input in ipairs(inputs) do
        local spend, consumed, source = A.ShoppingLine(input.quote, input.qty * batch, input.have, details ~= nil)
        cost = cost + consumed
        outlay = outlay + spend
        if details then
            details[#details + 1] = fmt("%s ×%d na wykonanie · w torbach %d · %s.", input.quote.name, input.qty, input.have, source)
        end
    end
    return math.ceil(outlay), cost / batch
end

local function affordableBatch(items, limit, purse)
    if shoppingCost(items, limit) <= purse then return limit end
    local low, high = 0, limit - 1
    while low < high do
        local mid = math.ceil((low + high) / 2)
        if shoppingCost(items, mid) <= purse then low = mid else high = mid - 1 end
    end
    return low
end

local function craftRow(r, profile, quotes, inventory, purse, now)
    local skill = profile.skills[r.skill]
    if not skill then return end
    local out = A.Quote(quotes, r.output)
    local proceeds, channel = A.Sale(out)
    local row = {id = "craft-" .. r.id, kind = "craft", name = r.name, subtitle = skill.name}
    local d = {fmt("Wytwórz %s w oknie %s. Uzysk z wykonania przyjęty w wycenie: %s szt.", r.name, skill.name, r.quantity),
        fmt("Wymagania: znana receptura · %s %d/%d. %s", skill.name, skill.rank, skill.max or skill.rank, r.requirements or ""),
        "Produkt: " .. out.name .. ". " .. prices(out) .. ". Sprzedaż: " .. channel .. "."}
    row.details = d
    local unknown, items = {}, {}
    for _, input in ipairs(r.inputs) do
        local q = A.Quote(quotes, input.id)
        local price, source = A.Purchase(q)
        local have = bagCount(input.id, inventory)
        items[#items + 1] = {qty = input.qty, have = have, quote = q}
        if not price then unknown[#unknown + 1] = q.name .. " (" .. source .. ")" end
    end
    local batch = A.charDB.batch
    if r.cooldownUntil and r.cooldownUntil > now then
        row.label = "Czas odnowienia"
        d[#d + 1] = fmt("Receptura będzie dostępna za ok. %d min. Otwórz ponownie profesję, aby sprawdzić odnowienie.", math.ceil((r.cooldownUntil - now) / 60))
    elseif r.cooldownNeedsCheck then
        row.label = "Sprawdź odnowienie"
        d[#d + 1] = "Po ostatnim wykonaniu gra nie podała czasu odnowienia. Otwórz tę profesję, aby ponownie sprawdzić dostępność receptury."
    elseif #unknown > 0 then
        row.label = "Brak ceny materiału"
        d[#d + 1] = "Do wyceny brakuje ceny zakupu: " .. table.concat(unknown, ", ") .. ". Zeskanuj AH lub odwiedź kupca oferującego materiał."
    elseif proceeds == nil then
        row.label = "Brak danych produktu"
    else
        if r.hasCooldown or r.cooldownUnknown then
            batch = 1
            d[#d + 1] = r.cooldownUnknown and "Brak danych o czasie odnowienia. Plan obejmuje jedno wykonanie." or "Receptura z czasem odnowienia. Plan obejmuje jedno wykonanie."
        end
        batch = affordableBatch(items, batch, purse)
        local cash, cost = shoppingCost(items, math.max(1, batch), d)
        local margin = proceeds * r.quantity - cost
        d[#d + 1] = fmt("Jedno wykonanie: wpływ %s, materiały %s, marża %s. Materiały z toreb też mają wartość — liczymy koszt ich odkupienia.", A.Money(proceeds * r.quantity), A.Money(cost), A.Money(margin))
        if batch == 0 then
            row.label = "Za mało złota"
            d[#d + 1] = fmt("Pierwsze wykonanie wymaga zakupów za %s. Przy sobie masz %s.", A.Money(cash), A.Money(purse))
        else
            row.value = batch * margin
            d[#d + 1] = fmt("Plan: %d wykonań w jednej partii. Zakupy za %s po uwzględnieniu toreb, wynik całej partii %s. Limit partii ustawisz np. /szlak partia 5.", batch, A.Money(cash), A.Money(row.value))
        end
    end
    if row.label and row.label ~= "Za mało złota" then
        for _, item in ipairs(items) do
            d[#d + 1] = fmt("%s ×%d na wykonanie · w torbach %d.", item.quote.name, item.qty, item.have)
        end
    end
    d[#d + 1] = "Ryzyko: sprawdź dostępność i wielkość stosów na AH. Zakupy zakładają możliwość kupienia potrzebnej liczby sztuk po cenie notowania. Ranking zestawia jedną partię z godziną farmienia. Złoto z aukcji może wpłynąć później."
    d[#d + 1] = saleAssumptions()
    return row
end

function A.Rank()
    local profile = A.GetProfile()
    local rows, quotes, inventory, estimates = {}, {}, {}, {}
    local mobs, mobStatus = A.GetMobRoutes(profile, A.charDB.mobBuffer or 4)
    local sharedCamps = {}
    for _, route in ipairs(mobs or {}) do
        local row = routeRow(route, profile, quotes, false, estimates)
        if row then
            rows[#rows + 1] = row
            if route.campKey then sharedCamps[route.campKey] = true end
        end
    end
    for _, route in ipairs(A.routes) do
        local measured
        if mobs and route.kind == "mob" and route.mobHigh >= profile.level - 4 then
            local campKey = route.campKey or route.id
            local pace, camp = A.FarmSettings({id = route.id, campKey = campKey})
            measured = pace ~= nil or (camp ~= nil and not sharedCamps[campKey])
        end
        if route.kind ~= "mob" or not mobs or measured then
            local row = routeRow(route, profile, quotes, true)
            if row then
                if measured then row.subtitle = row.subtitle .. " · własny pomiar" end
                rows[#rows + 1] = row
            end
        end
    end
    local recipes = A.GetRecipes(profile)
    local purse, now = GetMoney(), GetServerTime()
    for _, recipe in ipairs(recipes) do
        local row = craftRow(recipe, profile, quotes, inventory, purse, now)
        if row then rows[#rows + 1] = row end
    end
    table.sort(rows, function(a, b)
        if a.value ~= b.value then
            if a.value == nil then return false end
            if b.value == nil then return true end
            return a.value > b.value
        end
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
    local ah = A.AuctionAPI()
    local market = ah and ah.GetAuctionPriceByItemID and "AH: notowania do 7 dni" or "AH: włącz Auctionator i wykonaj skan"
    return profile, rows, fmt("%s  ·  %d receptur  ·  Otwórz okno każdej profesji, aby wczytać receptury.\n%s", market, #recipes, mobStatus or "")
end
