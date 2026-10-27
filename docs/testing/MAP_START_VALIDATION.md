# Walidacja naturalnego startu

MapStartValidator.inspect_start(world) wykonuje odczytową kontrolę gotowego grafu: oczekiwana liczba cywilów, unikalne i podparte komórki, wspólna składowa nawigacji, kontakty pracy przy drewnie/włóknach oraz pierwszy kamień. Niedokończony graf jest zgłaszany jako WORLD_BUSY. Ocenę należy wykonać po generacji; nie jest walidatorem zwycięstwa ani pełnej gospodarki.

Wynik rozróżnia stone_access=direct od excavation_required. Seed424242 i76543 mają legalny start z kamieniem pod glebą. Sam brak odsłoniętej skały nie dowodzi pułapki. Plan stone_excavation_plan wskazuje trzy konkretne komórki: dwie sąsiednie warstwy gleby i kamień pod drugą, kopany ze wciąż podpartej niższej podłogi pierwszej kolumny. Plan omija komórki spawnu i otoczenie rdzenia. Nie zmienia świata, nie tworzy surowców ani hipotetycznego grafu; wykonanie podlega zwykłym rozkazom, aktualnym rezerwacjom i ponownej kontroli pracy. Brak takiego ograniczonego dowodu zgłasza NO_STONE_ACCESS; to nie dowód, że bardziej złożone kopanie jest niemożliwe.

Pierwszy kandydat ujawnił dwie błędne przesłanki testu: kamień nie musi być od razu odsłonięty, a zmiana wokseli poprzedza odroczone pojawienie się urobku. Zachowano pełne porażki. Rzeczywisty cywil zdobył kamień na obu seedach trzema Mine/Assign bez poprawiania generatora. Drzewo znikające podczas oczekiwania jest obserwowane przez WeakRef. Diagnostyka verbose ustaliła też dwie referencje muzyki pozostające przy natychmiastowym zamknięciu silnika; nowy fixture kończy miks przed zamknięciem sceny.

Kandydat i główny projekt550: po4CPU+3GPU PASS przy source_changed=false. Każdy przebieg CPU obejmuje20 naturalnych map,80 fizycznych wyjść ze spawnów, domyślną prędkość1.5 i time_scale=1. W18 mapach jest bezpośredni kontakt kamienia; w dwóch plan trzech wykopów. Natywnie seed2 daje rzeczywiste3 kłody o odrębnych ID i kamień, a obie mapy z zakopanym kamieniem odtwarzają cały plan. Żaden z tych testów nie wstrzykuje budynków, surowców ani płaskiego terenu. Oddzielne unit fixture sprawdzają błędy i nie są dowodem naturalnych map.

API jest dostępne dla narzędzi i przyszłego edytora; normalny generator i menu pozostają bez automatycznego odrzucania/restartu map. Wszystkie istniejące źródła działania gry544 są identyczne; doszły walidator i testy. Pełna spójna macierz363 pozostaje osobnym odbiorem538. Gotowy eksport Windows544 nadal istnieje jako osobny, wcześniejszy pakiet. Pełne M7,20 ukończonych gospodarek, archipelagi i cały plan pozostają otwarte.

[Odbiór i hashe](../../output/resume-2026-10-22-reset18-map-start-validator-acceptance.json). Testy: map_start_validator_test.gd, natural_startup_physics_test.gd, natural_start_render_test.gd oraz natural_buried_stone_render_test.gd przez tests/run_regression.ps1.


<!-- reset21-excavation-return:begin -->

### M7/M11 — powrót z wykopu i40 pierwszych gospodarek, 23.10.2026

Odczytowy plan pierwszego wydobycia kamienia wymaga drogi z sąsiedniego stanowiska do wszystkich cywilów po usunięciu dwóch podpór gleby. Na77777 poprzedni plan usuwał jedyny most do osady. Cztery czerwone drogi odtworzono, a wszystkie10 kontroli przeszło po poprawce. Generator, zasoby, prędkość i zwykłe rozkazy pozostały bez zmian.

Kandydat568:8CPU+3GPU oraz20 pojedynczych wysp i20 archipelagów PASS. Główna integracja3CPU+2GPU PASS. To same pierwsze Cieśle i partie dwóch desek, a nie pełne zwycięstwa Invasion. [Odbiór](../../output/resume-2026-10-23-reset21-excavation-return-acceptance.json). [Pomiary42 gospodarek](../economy/NATURAL_START_ECONOMY.md) dodają dwie próby przesmyku na dokładnie tych samych568 źródłach; mediana czasu sesji:39.02s pojedyncza wyspa,37.95s archipelag,36.13s przesmyk przy zaledwie2 próbach. Walidator udostępnia dowód narzędziom; nie odrzuca ani nie przerabia mapy gracza.

<!-- reset21-excavation-return:end -->
