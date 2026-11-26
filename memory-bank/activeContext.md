# Stan projektu i weryfikacja

## Punkt odniesienia z 25 listopada 2026

Wersja **1.0.1**, WoW Forever, interfejs **16001**. Katalog zawiera 27 tras polowania i 23 trasy zbierania, w tym 6 tras skórowania. Lista craftów powstaje z poznanych receptur danej postaci. Scarlet Spellbinder i Toxic Horror wymagają pomiaru dostępności lub tempa gracza przed wyceną godzinową.

| Miejsce | Zawartość |
| --- | --- |
| `C:\Users\pc\source\repos\SzlakZlota` | Repozytorium robocze, źródła Lua, manifest, instrukcja, testy i memory bank. |
| `C:\Games\World of Warcraft\_forever_\Interface\AddOns\SzlakZlota` | Kopia dodatku uruchamiana przez grę. |

## Aktualizacja kopii w WoW Forever

Właściciel projektu decyduje, kiedy zmiany z repozytorium trafiają do gry. Pliki do katalogu AddOns kopiujemy wyłącznie na jego wyraźną prośbę o instalację lub aktualizację w WoW Forever. Prace nad kodem, testy i commity odbywają się w repozytorium.

Pytanie o aktualność oznacza sprawdzenie wersji w `SzlakZlota.toc` oraz porównanie sum SHA-256 manifestu, wymienionych w nim modułów i `Instrukcja.txt`. Po zleconej aktualizacji tak samo sprawdzamy zgodność kopii z repozytorium.

## Sprawdzone 26 listopada 2026

W repozytorium wersja **1.1.0** dodaje edycję ustawień trasy, wspólny reset do auto oraz mapę z 87 orientacyjnymi punktami dla 27 tras polowania i 6 tras skórowania. Gdy Shortest Path Forever jest aktywny, przycisk mapy przekazuje mu punkty w kolejności przejścia.

Wersja **1.2.0** dodaje trasy z QuestieDB, konfigurowalny bufor poziomu oraz wycenę łupów z pomiarów Forever i danych Classic. Testy regresji z symulowanym API WoW przeszły w Fengari, a testy importerów przeszły w Node.js. Polecenia do powtórzenia z katalogu głównego repozytorium.

```sh
lua tests/regressions.lua
lua tests/profession-cache.lua
node --test tests/*.test.cjs
```

Test obejmuje limit obozu, pierwszeństwo własnego tempa, pusty obóz, wspólny limit polowania i skórowania krokodyli z QuestieDB, migrację starszych pomiarów, sumę łupu i skór, zachowanie starszej oferty kupca i łączenie paczek. Dla craftingu sprawdza m.in. zamknięcie profesji zaraz po wykonaniu, opóźnione odnowienie współdzielone, brak potwierdzenia dostępności i powrót do rankingu po upływie znanego czasu.

Porównanie SHA-256 potwierdziło zgodność wszystkich ośmiu plików instalacji w wersji 1.0.1. Próby wersji 1.1.0 obejmują testy Lua z symulacją zapisu, mapy i API Shortest Path Forever.

## Do sprawdzenia w grze

| Próba | Oczekiwany wynik |
| --- | --- |
| Otwórz wybraną profesję, zeskanuj AH w Auctionatorze i wpisz `/szlak`. | Znane receptury i trasy pasują do postaci. Szczegóły wyjaśniają źródła cen i jednostkę wyniku. |
| Na postaci z dostępem do trasy Scarlet Spellbinder zaznacz ją i wpisz `/szlak oboz 4 10`. | Szczegóły pokazują limit 24 celów/h. Po kilku obiegach można porównać go z własnym wynikiem na tej warstwie. |
| Zapisz tempo na dwóch trasach i kliknij „Auto dla wszystkich”. | Po potwierdzeniu obie trasy wracają do trybu auto. |
| Wybierz trasę potworów i kliknij „Pokaż na mapie”. Powtórz z włączonym Shortest Path Forever i OpenMap. | Mapa pokazuje punkty farmy. Shortest Path Forever prowadzi pomiędzy nimi. Ponowne otwarcie mapy zachowuje pozycję na trasie. |
| Po wykonaniu receptury ze wspólnym czasem odnowienia od razu zamknij profesję i sprawdź ranking. | Pozycje objęte aktywnym odnowieniem wypadają z wyceny. Wpis o niepewnym odnowieniu wskazuje potrzebę ponownego otwarcia profesji. |

Wyniki tych prób warto zapisać z wersją klienta, poziomem i profesją postaci. Przy pomiarze wydajności trasy dopisz czas próby, liczbę celów i zaobserwowaną konkurencję.
