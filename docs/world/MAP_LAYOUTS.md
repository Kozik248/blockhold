# Wybór układu mapy

Nowa gra udostępnia Jedną wyspę (`single.v1`, domyślny profil), Archipelag -5 wysp (`archipelago.v1`) i Przesmyk -obrona przejścia (`siege.v1`). Puste ziarno losuje mapę, jawne odtwarza teren w obrębie profilu. Archipelag ma wyspę centralną z osadą oraz cztery boczne, oddzielone pustką. Parametry kształtu są autorskie; nie są pomiarami Castle Story.

Wybór działa w Sandbox i Invasion, zapisie/odczycie, szczegółach slotu oraz prawdziwym restarcie po porażce. Nieznany lub niełańcuchowy profil zapisu zostaje odrzucony przed zniszczeniem działającego świata. Starszy zapis bez pola zachowuje `single.v1`. Normalne fale wybierają osiągalny fragment głównej wyspy.

Dwadzieścia dawnych ziaren zachowało dokładne sygnatury wokseli, kotwic, bazy, drzew i włókien oraz liczby brył i pól nawigacji. Nowy profil ma pięć dużych oddzielnych mas,20 rzeczywistych podpór i nie zostawia odłączonego terenu. Cztery pełne generacje sprawdzają zasoby i geometrię.20 rzeczywistych startów wykonuje80 ruchów czterech cywilów przy prędkości1.5 i czasie1, bez poprawiania terenu. Dwie gospodarki na12345/424242 zużywają wydobyty kamień i ścięte drewno, budują Cieślę i produkują po dwie deski; brak gotowych materiałów w fixture.

Spójny561:11CPU+6GPU kandydata oraz4CPU+4GPU integracji głównej PASS. Natywne gesty wyboru mapy sprawdzono w czterech skalach UI, a minimapę na rzeczywistych pięciu wyspach. [Odbiór](../../output/resume-2026-10-23-reset19-archipelago-acceptance.json). Pełna374 regresja dotyczy oddzielnego starszego553.20 pełnych gospodarek archipelagu, balans, biomy, kilka osad i całe partie pozostają otwarte. Lokalny release566 zawiera wszystkie trzy profile; jego zakres opisano w [WINDOWS_RELEASE_EXPORT.md](../project/WINDOWS_RELEASE_EXPORT.md).


### M7/M2 — mapa przesmyku i wolne miejsce dostawy, 23.10.2026

Trzeci autorski profil `siege.v1` udostępnia dwie wyżyny połączone wąskim przesmykiem, osadę na zachodzie i zwykłe podejście przeciwnika ze wschodu. Wybór, zapis/odczyt i restart zachowują profil.20 naturalnych startów i80 ruchów Jolt przy prędkości1.5/czasie1 PASS;20 rzeczywistych ścieżek przeciwnika przekracza przesmyk. Dwie opłacone pierwsze gospodarki oblężeniowe PASS. Osiem pełnych generacji dwóch wcześniejszych profili zachowało dokładne sygnatury.

Dostawca przed zabraniem składnika preferuje osiągalne, wolne stanowisko pracy; dotychczasowe ustępowanie pozostaje rozwiązaniem zapasowym. Test25 kontroli odtwarza dwie czerwone blokady. Kandydat566:15CPU+6GPU i20 gospodarek pojedynczej wyspy/697 kontroli PASS; integracja główna6CPU+3GPU PASS. Zachowano formatowanie JSON użytkownika przy identycznych danych. [Odbiór](../../output/resume-2026-10-23-reset20-siege-layout-acceptance.json). Pełne20 gospodarek archipelagu nadal otwarte; nie jest to dowód wygranej Invasion ani balansu. Biomy, kilka osad i cały plan pozostają otwarte.


<!-- reset21-excavation-return:begin -->

### M7/M11 — powrót z wykopu i40 pierwszych gospodarek, 23.10.2026

Odczytowy plan pierwszego wydobycia kamienia wymaga drogi z sąsiedniego stanowiska do wszystkich cywilów po usunięciu dwóch podpór gleby. Na77777 poprzedni plan usuwał jedyny most do osady. Cztery czerwone drogi odtworzono, a wszystkie10 kontroli przeszło po poprawce. Generator, zasoby, prędkość i zwykłe rozkazy pozostały bez zmian.

Kandydat568:8CPU+3GPU oraz20 pojedynczych wysp i20 archipelagów PASS. Główna integracja3CPU+2GPU PASS. To same pierwsze Cieśle i partie dwóch desek, a nie pełne zwycięstwa Invasion. [Odbiór](../../output/resume-2026-10-23-reset21-excavation-return-acceptance.json). [Pomiary42 gospodarek](../economy/NATURAL_START_ECONOMY.md) dodają dwie próby przesmyku na dokładnie tych samych568 źródłach; mediana czasu sesji:39.02s pojedyncza wyspa,37.95s archipelag,36.13s przesmyk przy zaledwie2 próbach. Walidator udostępnia dowód narzędziom; nie odrzuca ani nie przerabia mapy gracza.

<!-- reset21-excavation-return:end -->
