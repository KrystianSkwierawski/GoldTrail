# Stan projektu i weryfikacja

## Punkt odniesienia z 25 listopada 2026

Wersja **1.0.1**, WoW Forever, interfejs **16001**. Katalog zawiera 27 tras polowania i 23 trasy zbierania, w tym 6 tras skórowania. Lista craftów powstaje z poznanych receptur danej postaci. Scarlet Spellbinder i Toxic Horror wymagają pomiaru dostępności lub tempa gracza przed wyceną godzinową.

| Miejsce | Zawartość |
| --- | --- |
| `C:\Users\pc\source\repos\SzlakZlota` | Repozytorium robocze, źródła Lua, manifest, instrukcja, testy i memory bank. |
| `C:\Games\World of Warcraft\_forever_\Interface\AddOns\SzlakZlota` | Kopia uruchamiana przez grę. Przy aktualizacji skopiuj manifest, sześć plików Lua wymienionych w manifeście i instrukcję. |

## Sprawdzone

Testy regresji przeszły w Lua 5.3 z symulowanym API WoW. Do powtórzenia z katalogu głównego repozytorium, w środowisku z interpreterem Lua, uruchom poniższe polecenie.

```sh
lua tests/regressions.lua
```

Test obejmuje limit obozu, pierwszeństwo własnego tempa, pusty obóz, wspólny limit obu tras krokodyli, sumę łupu i skór, zachowanie starszej oferty kupca i łączenie paczek. Dla craftingu sprawdza m.in. zamknięcie profesji zaraz po wykonaniu, odnowienie współdzielone, brak potwierdzenia dostępności i powrót do rankingu po upływie znanego czasu.

Porównanie SHA-256 potwierdziło zgodność wszystkich ośmiu plików instalacji z odpowiadającymi im plikami w repozytorium.

## Do sprawdzenia w grze

| Próba | Oczekiwany wynik |
| --- | --- |
| Otwórz wybraną profesję, zeskanuj AH w Auctionatorze i wpisz `/szlak`. | Znane receptury i trasy pasują do postaci. Szczegóły wyjaśniają źródła cen i jednostkę wyniku. |
| Na postaci z dostępem do trasy Scarlet Spellbinder zaznacz ją i wpisz `/szlak oboz 4 10`. | Szczegóły pokazują limit 24 celów/h. Po kilku obiegach można porównać go z własnym wynikiem na tej warstwie. |
| Po wykonaniu receptury ze wspólnym czasem odnowienia od razu zamknij profesję i sprawdź ranking. | Pozycje objęte aktywnym odnowieniem wypadają z wyceny. Wpis o niepewnym odnowieniu wskazuje potrzebę ponownego otwarcia profesji. |

Wyniki tych prób warto zapisać z wersją klienta, poziomem i profesją postaci. Przy pomiarze wydajności trasy dopisz czas próby, liczbę celów i zaobserwowaną konkurencję.
