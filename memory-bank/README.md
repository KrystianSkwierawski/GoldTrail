# Szlak Złota · memory bank

Szlak Złota pomaga graczowi WoW Forever wybrać sposób zarabiania dostępny dla jego postaci. Ranking odpowiada na trzy pytania. Co mogę teraz zrobić? Ile mogę na tym zarobić? Które założenie najbardziej wpływa na wynik? W szczegółach gracz dostaje nazwę celu lub receptury, wymagania, miejsce, instrukcję i ryzyko.

| Czego szukasz | Gdzie zajrzeć |
| --- | --- |
| Jak ranking liczy tempo, wycenia łup i dobiera zakupy | [Model i decyzje projektowe](systemPatterns.md) |
| Co działa w bieżącej wersji, jak odtworzyć testy i co sprawdzić w grze | [Stan projektu i weryfikacja](activeContext.md) |
| Jak zainstalować dodatek, otworzyć ranking i używać poleceń | `Instrukcja.txt` w głównym katalogu projektu |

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
