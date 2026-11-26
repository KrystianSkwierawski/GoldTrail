# Szlak Złota · memory bank

Szlak Złota pomaga graczowi WoW Forever wybrać sposób zarabiania dostępny dla jego postaci. Ranking odpowiada na trzy pytania. Co mogę teraz zrobić? Ile mogę na tym zarobić? Które założenie najbardziej wpływa na wynik? W szczegółach gracz dostaje nazwę celu lub receptury, wymagania, miejsce, instrukcję i ryzyko.

| Czego szukasz | Gdzie zajrzeć |
| --- | --- |
| Jak ranking liczy tempo, wycenia łup i dobiera zakupy | [Model i decyzje projektowe](systemPatterns.md) |
| Co działa w bieżącej wersji, jak odtworzyć testy i co sprawdzić w grze | [Stan projektu i weryfikacja](activeContext.md) |
| Gdzie sprawdzać dane WoW Forever i kiedy sięgać po Classic | [Baza wiedzy o grze](#baza-wiedzy-o-grze) |
| Jak zainstalować dodatek, otworzyć ranking i używać poleceń | `Instrukcja.txt` w głównym katalogu projektu |

## Baza wiedzy o grze

| Czego szukasz | Źródło |
| --- | --- |
| Identyfikatory i opisy przedmiotów, NPC, stref, zadań oraz receptur | Zacznij od [Wowhead WoW Forever](https://www.wowhead.com/forever/database). Sprawdź wersję również po otwarciu linku z komentarza lub wyników wyszukiwania. |
| Aktualne zmiany mechaniki, receptur i łupów | Sprawdź [hotfixy Blizzard dla WoW Forever](https://worldofwarcraft.blizzard.com/en-us/news/24315281/wow-forever-hotfixes-november-25-2026) oraz zachowanie w aktualnym kliencie. |
| Poziomy i położenie mobów do tras | Dodatek czyta dane z QuestieDB dla Forever przez [MobCatalog.lua](../MobCatalog.lua). Położenie i dostępność celu można potwierdzić w grze. |
| Szansa łupu i wielkość stosu w Forever | Zobacz obserwacje [Efficient Games](https://efficient.games) z [Drop Tables](https://github.com/valcheffnet/DropTables) oraz [Everloot](https://everloot.app) w [MobLoot.lua](../MobLoot.lua). Szanse EG Link na zabicie i udziały Everloot w otwartych oknach łupu mają różne mianowniki. |
| Przepis dostępny dla postaci, cena u NPC i cena na AH | Korzystaj z danych odczytanych w Forever. Dostępne receptury pochodzą z klienta, a notowania AH z Auctionatora. |
| Brak danych w Forever | Użyj [Wowhead Classic Era](https://www.wowhead.com/classic/database) do porównania. [MobClassicLoot.lua](../MobClassicLoot.lua) zawiera szacunki łupu z [VMaNGOS dla Classic 1.12](https://github.com/vmangos/core/releases/tag/db_latest). |

Przy rozbieżności pierwszeństwo ma aktualny odczyt w Forever lub dotyczący go hotfix Blizzard. Rekordy z Classic opisuj jako szacunek lub wskazówkę do potwierdzenia w Forever. Przy porównaniu sprawdź identyfikator NPC lub przedmiotu oraz strefę. Wyszukiwanie ogranicz do Forever, Classic Era i referencyjnych danych Classic 1.12.

Przy zapisywaniu nowej informacji dopisz wersję gry, link do konkretnego rekordu i datę sprawdzenia. Dla pomiaru łupu zapisz także liczebność próby i jednostkę, np. liczbę zabitych mobów lub otwartych okien łupu. Sam brak wyniku w bazie zostaw jako brak danych.

### Jak ranking pobiera dane

Ranking korzysta z klienta gry, Auctionatora i QuestieDB podczas przeliczania. Dane o łupie łączy według identyfikatorów NPC i przedmiotu. Do wyceny używa pomiaru Forever na zabicie, jeśli jest dostępny. W pozostałych przypadkach może użyć oznaczonego szacunku Classic. Wowhead służy do sprawdzania rekordów podczas pracy nad danymi.

Klient WoW wczytuje zewnętrzne tabele łupu z plików dodatku przy logowaniu lub `/reload`. Zewnętrzny synchronizator pobiera pomiary Forever z Everloot i Drop Tables, a opcja `--watch` ponawia próbę co godzinę. W razie błędu pobierania pozostaje ostatni poprawny plik. Polecenia są w `Instrukcja.txt`.

## Mapa kodu

| Plik | Odpowiedzialność |
| --- | --- |
| `SzlakZlota.toc` | Wersja klienta, wersja dodatku, zależności, zapis per postać i kolejność ładowania. |
| `Routes.lua` | Katalog celów, trasy, wymagania, tabele łupów, pochodzenie danych i założenia tempa. |
| `Character.lua` | Profil postaci, profesje i rangi, odczyt poznanych receptur, składników i odnowień. |
| `Market.lua` | Odkup u NPC, notowania Auctionatora, zapamiętane oferty kupców i koszt koszyka materiałów. |
| `Ranking.lua` | Wybór dostępnych metod, obliczenia i tekst wyjaśniający wynik każdego wiersza. |
| `Window.lua` | Okno rankingu, szczegóły wybranej pozycji, przełącznik sprzedaży i przycisk przy minimapie. |
| `Main.lua` | Inicjalizacja zapisu, zdarzenia klienta, ponowne przeliczanie rankingu i obsługa `/szlak`. |

Zmianę sposobu liczenia wraz z uzasadnieniem zapisz w modelu. Po sprawdzeniu kolejnej wersji odśwież datę, zakres testów i otwarte pytania w stanie projektu. Instrukcje przeznaczone dla gracza utrzymuj w `Instrukcja.txt`.
