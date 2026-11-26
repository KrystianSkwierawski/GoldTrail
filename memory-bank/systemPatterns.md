# Model i decyzje projektowe

## Jednostka porównania

Trasa ma wynik za **60 minut**, a receptura za **jedną możliwą do wykonania partię**. Przy recepturze gracz widzi również marżę jednostkową i gotówkę potrzebną na zakupy. Te jednostki są częścią informacji wyświetlanej w rankingu. Ryzyko walki lub PvP jest opisem przy trasie. W modelu przychodu uwzględniono losowość łupu i założony udział sprzedaży na AH.

## Tempo i łupy

- Potwory to zapytanie po bazie NPC QuestieDB dla Forever. Zakres obejmuje poziom postaci minus 4 i konfigurowalny bufor +2, +3 albo +4. Dla NPC powstaje trasa do skupiska punktów w danym obszarze. Teren wrogiej frakcji zwiększa opisane ryzyko. Własne pomiary ze starszych tras pozostają dostępne dla tras z odpowiednim poziomem.
- Łup pochodzi z pomiarów Everloot i Efficient Games przez Drop Tables oraz z szacunków Classic. Import zachowuje wyniki z obu źródeł dla różnych par NPC–przedmiot. Przy pokryciu używa szansy EG Link na jedno zabicie. Częstości Everloot z otwartych okien wyświetlają się osobno. Do wyceny w takim przypadku może wejść oznaczony szacunek Classic dla tego przedmiotu. Dla wybranej trasy pokazujemy cenę oraz wkład każdego wycenionego przedmiotu. Brak szansy na jedno zabicie dla całej trasy pozostawia ją bez wyceny godzinowej.
- Pomiar `/szlak tempo` dotyczy konkretnej trasy i ma pierwszeństwo. Przy `/szlak oboz` liczba celów podzielona przez czas pełnego obiegu daje limit dostępności. Ranking wybiera niższą z dwóch wartości — tempo po korekcie za poziom i limit obozu. Przykładowo 4 moby co 10 minut dają najwyżej 24 zabicia na godzinę. Pomiar powinien obejmować szukanie, bieg i czekanie na respawn.
- `measureCamp` oznacza trasę wymagającą obserwacji przed podaniem wyniku godzinowego. Brak pomiaru daje `nil`, a zmierzone zero daje wynik 0 nawet przy brakującej cenie łupu. `campKey` pozwala współdzielić pomiar dostępności między polowaniem i skórowaniem tego samego celu. Własne tempo końcowe jest zapisywane dla każdej metody osobno.
- Wartość przedmiotu na próbę to szansa wypadnięcia × średnia liczba sztuk przy trafieniu × spodziewana cena sprzedaży. Przy skórowaniu sumuje się zwykły łup z zabicia i łup ze skórowania, po czym mnoży sumę przez liczbę oskórowanych zwierząt na godzinę.
- Przy dodawaniu trasy zapisz przy tabeli łupów pochodzenie danych oraz które liczby są założeniami. Dane z Classic Era i obserwacje z Forever mogą się różnić. Dojazd, naprawy i przedmioty spoza wymienionej tabeli pozostają poza rachunkiem.

## Ceny i crafting

- Cenę odkupu podaje klient. Auctionator jest opcjonalnym źródłem notowań AH. Model uwzględnia notowania o znanym wieku do 7 dni włącznie. W trybie rynkowym porównuje odkup z ceną AH po prowizji 5%. Domyślnie 70% wystawionych sztuk znajduje kupca, reszta trafia do NPC. Udział można zmienić przez `/szlak zbyt`. Model pomija utracone depozyty.
- Sprzedaż produktu i zakup składników to osobne obliczenia. Przy zakupie liczą się całe paczki sprzedawane za złoto w nieograniczonej ilości oraz dostępna wycena sztuki na AH. Oferty różnych odwiedzonych kupców mogą wejść do jednego koszyka. Gotówka potrzebna na zakupy obejmuje pełne paczki, a koszt craftu obejmuje zużyte składniki. Materiały już w torbie mają koszt odkupienia.
- Do planu trafiają poznane receptury z odczytanym produktem i składnikami. Limit partii domyślnie wynosi pięć wykonań. Plan uwzględnia zawartość toreb, portfel, minimalny uzysk produktu i odnowienie. Po wykonaniu czas odnowienia jest sprawdzany od razu i ponownie po krótkim opóźnieniu, także po zamknięciu okna profesji. Przy współdzielonym odnowieniu każda receptura wymaga potwierdzenia własnego stanu przez API.
- `SzlakZlotaCharDB` jest zapisem osobnym dla każdej postaci. Zawiera m.in. poznane receptury, oferty kupców, pomiary tras i ustawienia wyceny. Przy zmianie formatu zachowaj możliwość odczytu starszych danych. Przykładem jest wcześniejszy zapis pojedynczej oferty kupca.
