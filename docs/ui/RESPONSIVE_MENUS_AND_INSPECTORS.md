# Dostęp do menu i selektorów

Karty menu głównego, pauzy i porażki mieszczą się w rzeczywistym widocznym obszarze. Dłuższa zawartość przewija się pionowo, a fokus ujawnia właściwy przycisk. Tytuł dopasowuje rozmiar w węższej przestrzeni. Dotychczasowe ścieżki węzłów i akcje Save/Load/Settings pozostają zachowane. Nie dodano przewijania poziomego ani nowych reguł gry.

Native sprawdza trzy żądane rozdzielczości1280×720,1920×1080 i minimalne640×480 przy czterech skalach. Faktyczny rozmiar jest mierzony po zastosowaniu ograniczeń pulpitu;1920×1080 nie oznacza nieistniejącego większego monitora. Prawdziwe zdarzenia kółka odsłaniają Exit, kliknięcie Settings i Escape działają, a przycisk powrotu z pauzy faktycznie otwiera menu i usuwa pauzę. Zachowano pomiary12 kombinacji oraz obraz GPU. Początkowy generator testu wysyłał wyłącznie naciśnięcie kółka, zatrzymując późniejsze zdarzenia GUI. Kontrolowane warianty potwierdziły, że potrzebne jest parowane zwolnienie, a pierwotne współrzędne były poprawne. Kod wejścia gry nie był pod ten błąd zmieniany.

Pełny starszy przebieg GPU i jedno niezmienione odtworzenie wykazały niedziałający Apply w rozszerzonym selektorze magazynu. Obraz pokazał, że karta zbierania z27 filtrami przykrywa przycisk. Kontrolowana sonda zmieniła jedynie kolejność rodzeństwa panelu, zachowując28 oryginalnych asercji i stare tempo kliknięć; wszystkie przeszły. Produkcyjny open_for podnosi teraz selektor ponad karty tak samo, jak istniejący selektor receptur. Zmiana nie dotyczy receptur, dostępu do magazynu, limitów ani semantyki komend.

Oryginalne błędy pełnych regresji pozostają w raportach. Bieżący odbiór punktowy nie zamienia dwóch starszych, różnych snapshotów w jeden zielony pełny przebieg. Cały HUD, M8 i cały plan pozostają otwarte.

Odbiór:12 profili kandydata i12 głównych PASS/538 źródeł, świeży eksport92. Nie ponawiano całej bieżącej macierzy ani2long. Pełne M3/M11 i cały plan pozostają otwarte.

[Odbiór](../../output/resume-2026-10-21-reset17-menu-scroll-acceptance.json).
