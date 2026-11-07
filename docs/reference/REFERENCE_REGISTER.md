# BH-001 — rejestr zakresu i zgodności

Stan rejestru: 2026-10-27; aktualizacja wyłącznie na podstawie odebranego kodu i raportów lokalnych.
Katalog konfiguracji identyfikuje źródła przez SHA-256. Referencja docelowa:
Castle Story **1.1.10a**, zgodnie z PLAN_CASTLE_STORY.md.
To rejestr kontraktów i braków, nie deklaracja zmierzonej zgodności.

Zakres Blockhold 1.0 obejmuje wszystkie poniższe wiersze, w tym sieć i edytor.
Pierwsza wersja grywalna obejmuje BH-000–006; nie otrzymuje statusu pełnej 1.0.
Grab the Gems pozostaje poza 1.0, dopóki nie zostanie osobno określone i dodane
do zakresu. Nie zmienia to obowiązkowych Sandbox, Invasion i Conquest.

Statusy: **częściowo** = istnieje fundament, ale kontrakt odbioru nie jest spełniony;
**brak** = wymagany system nie istnieje; **do weryfikacji** = brak dostatecznego
dowodu zachowania referencji. Właściciel oznacza moduł odpowiedzialny za realizację.
Test odbioru opisuje przyszły scenariusz; nie oznacza, że jest już automatycznym testem PASS.

## Dowody referencji

- **R1**: [oficjalny opis gry](https://store.steampowered.com/app/227860/Castle_Story/),
  sprawdzony 11.10.2026: wyspy, kopanie/budowanie, destrukcja, katapulty/pułapki,
  Sandbox, Invasion, Conquest, kooperacja/PvP, edytor i wymiana map.
- **R2**: [oficjalne komunikaty aktualizacji 1.1](https://store.steampowered.com/news/posts/?appids=227860&enddate=1516389381),
  sprawdzone 11.10.2026: UI, produkcja, nowe kształty, klasy, samouczek i widoczność.
- **R3**: [oficjalne komunikaty](https://steamcommunity.com/app/227860/announcements/),
  ponownie sprawdzone 12.10.2026: artykuły 1.1.9 (17.09.2018), 1.1.10
  (13.12.2018) i hotfix 1.1.10a (21.12.2018). Katalog danych przypisuje tytuł,
  datę, wersję oraz konkretny punkt do każdego wykorzystanego faktu.
  Osobne źródło CS-117 wskazuje komunikat aktualizacji katapult 1.1.7 (05.07.2018).
- **P**: wymaganie projektowe z PLAN_CASTLE_STORY.md; nie jest pomiarem Castle Story.

Nie wykonano obserwacji w działającej referencji. Koszty, czasy, geometria,
HP i reguły szczegółowe wymagają pomiaru. Obecne wartości Blockhold są danymi
prototypu, a nie zatwierdzonymi parametrami 1.1.10a.

## Zamknięta lista funkcjonalna 1.0

| ID / etap | Zachowanie i dane | Dowód | Właściciel | Stan Blockhold | Test odbioru przed implementacją |
|---|---|---|---|---|---|
| REF-01 / M0 | Normalna partia oddzielona od demonstratorów; jawny tryb deweloperski | P | VoxelWorldManager / PlayerController | wdrożone: F3 | Nowa gra działa bez 1–8, P/K, Home i darmowych surowców; skróty debug działają tylko po włączeniu trybu |
| REF-02 / M0 | Komendy z ID, nadawcą, celem, seedem i fakcją; stabilne ID encji | P | GameCommand / EntityRegistry / Faction / SessionRng | częściowo: 42 rodzaje poleceń (format v26), trwałe ID encji/zasobów/budowli/intencji, RNG i walidacja; odtwarzanie/sieć otwarte | Niepoprawny właściciel/cel odrzucany bez kosztu; ID przetrwają zapis i nie zostaną ponownie użyte |
| REF-03 / M1 | Start Sandbox i Invasion z konfiguracji mapy/trybu | R1 | GameSession / ModeRules | wdrożone Sandbox/Invasion z normalnego menu, losowa wyspa albo jawne ziarno1–2147483647, czytelne odrzucenie błędu, zapis/odczyt i powtarzalny restart wybranego terenu; reguły autorskie | Menu uruchamia oba tryby; Sandbox nie spawnuje przeciwników, Invasion startuje zegar przygotowania |
| REF-04 / M1 | Fazy fal, skład, miejsca wejścia, tempo i finał | R1 + P | WaveDirector | wdrożone trzy autorskie fale; jedno wejście i jeden typ wroga | Trzy autorskie fale przechodzą przygotowanie/atak/przerwę/finał; żywy wróg blokuje koniec fali |
| REF-05 / M1 | Zwycięstwo, porażka, statystyki, zegar/fala | P | GameSession / GameFlowManager / HUD | wdrożone wyniki i podstawowe statystyki autorskiego scenariusza | Ostatnia fala daje wynik; śmierć kryształu kończy sesję raz i blokuje dalsze koszty |
| REF-06 / M1–M2 | Zapis stanu partii, RNG, fal i trwałych intencji | P | SaveRepository / TaskIntent | sesja/fale, trwałe intencje i rozkazy, kolejki/polityki produkcji oraz postęp kontaktów pracy zapisane; pełny zakres trybów otwarty | Odczyt w przygotowaniu/ataku/przerwie zachowuje wynik, zegary, skład i nierozstrzygnięte zlecenia |
| REF-07 / M2 | Selekcja klik/prostokąt/Shift, grupy, inspektor i wybór po klasie | R2 + P | PlayerController / HUD | klik/prostokąt/Shift, grupy i wybór obecnej klasy, inspektor HP/stanu/ładunku/sprzętu; pełne klasy otwarte | Selekcja nie obejmuje martwych i innych fakcji; grupa/klasa odtwarza właściwy zbiór |
| REF-08 / M2 | Ruch, stop, obrona, atak, attack-move, powrót do pracy | R2 + P | CombatController / AgentMotor | wdrożone rozkazy, zapis i powrót do pracy dla obecnych ról: domyślnie rycerz/halabardnik, opcjonalny łucznik; pełny katalog ról otwarty | Wskazana grupa broni przejścia, zatrzymuje się i wraca do gospodarki; rozkaz przechodzi zapis |
| REF-09 / M2 | Wyposażenie wybranych jednostek i zwrot fizycznego sprzętu | R2 | Equipment / WorkerBrain | domyślny miecz rycerza, opłacony halabardnik i trzyprzedmiotowy wariant rycerza; opcjonalny łucznik, pełne dostawy/rezerwacja/zwrot/śmierć z oryginalnymi ID; pełne klasy otwarte | Jeden miecz wyposaża jedną wskazaną jednostkę; anulowanie/śmierć/odłożenie nie duplikuje sprzętu |
| REF-10 / M2 | Miejsca grupy, ciasne przejścia, omijanie i oczekiwanie na graf | P | NavigationService / AgentMotor | różne miejsca, brama/schody, oczekiwanie na graf i kooperacja kroków; skala/cała matryca otwarte | Grupa przechodzi bramę/schody; edycja grafu opóźnia rozkaz bez uznania go za trwale niemożliwy |
| REF-11 / M2–M8 | Przyczyny blokad i ich wznowienie | R2 + P | TaskScheduler / HUD | BH-006: konkretne materiały, producent, paleta, podpora, zajęte stanowisko, urobek i wznowienie; drogi z ostatniej próby | Brak drogi/składnika/stacji/pojemności ma osobny komunikat i znika po usunięciu przyczyny |
| REF-12 / M3 | Zasoby/przedmioty/receptury/sprzęt oddzielone od wokseli | P | Resource / Item / Recipe / Equipment | stabilne katalogi i rozszerzenia: domyślnie 25 zasobów i 20 receptur, rycerz/halabardnik i wariant pełnego rycerza; ID/migracje, wieloskładnikowe receptury i zestawy zleceń | Migracja zachowuje bajtowe ID; dodanie receptury nie wymaga nowej gałęzi WorkerAI |
| REF-13 / M3 | Kolejki, liczba partii, produkcja ciągła/limit, anulowanie | R2 | ProductionService | partie, kolejka, pauza/anulowanie, ciągła/cel i zestawy zleceń; kontakty pracy i opłacone ciepło zachowane w odczycie, także dla automatycznych zależności; UI wskazuje sterujące zapotrzebowanie; koszty odbioru powtarzanych składników współdzielone tylko w pojedynczej atomowej próbie | Wieloetapowa produkcja ze zwrotem niewykorzystanych składników i zachowaniem postępu po odczycie |
| REF-14 / M3 | Kamień/metal/włókna/szkło, sprzęt, amunicja, materiały wybuchowe | R1/R2; szczegóły do weryfikacji | Recipe catalog | częściowo: normalne włókna/Krosno, Warsztat, paliwo/Piec i żelazo/szkło, Kowadło, Warsztat mechaniczny i trzy produkty zestawu kusznika; statyczne proporcje receptur zweryfikowane, czasy/obrysy/koszty stacji autorskie; pełna amunicja/materiały wybuchowe otwarte; Laboratorium, odrębny pomarańczowy kryształ oraz osobno opłacone plecak/czepek, bez normalnej klasy alchemika | Każdy wpis ma źródło, recepturę, stację, koszt, czas i sprawdzony bilans wejścia/wyjścia |
| REF-15 / M3 | Kopanie/tunele, ścinanie, zbieranie, sprzątanie; filtry, priorytet i pauza | R1 + P | TaskIntent / TaskScheduler | strefy kopania/tuneli/ścinania/zbierania, filtry, limity ekip, priorytet i pauza z trwałymi intencjami; pełne zachowanie referencji i balans stref otwarte | Strefy zachowują priorytet/pauzę/filtry po odczycie; niedostępny cel nie blokuje innych |
| REF-16 / M3 | Magazyny: typy, pojemność, limity, potrzeby stacji i bezpieczny ładunek | P; parametry do pomiaru | WarehouseInventory | rodzaj/limit 1–4, stan stosu, zachowanie starych sztuk, przekierowanie i zapis; potrzeby stacji dalej rozwijane | Pełny magazyn nie usuwa cargo; filtr/limit wznawia transport po zwolnieniu miejsca |
| REF-17 / M4 | Planowanie obszarów/warstw, ścian, grup, obrót/kopia i undo/redo | R1 + P | ConstructionService / BlueprintProject | obszary/warstwy, grupy i biblioteka, obrót/kopia/przeniesienie oraz undo/redo planowania; rozbudowana matryca zamku nadal otwarta | Edycja grupy i cofnięcie nie zużywają zasobów; zlecenie ma poprawny łączny koszt |
| REF-18 / M4 | Rozbiórka wykonywana przez cywilów i odzysk materiałów | P; odzysk do pomiaru | ConstructionService | praca cywila i jednokrotny rachunek fizycznego zwrotu, oryginalne ID oraz checkpointy; autorskie reguły, odkładanie przy braku miejsca/grafu pozostaje ograniczone | Usunięcie następuje po pracy i raz zwraca określony odzysk; anulowanie nie daje zasobów |
| REF-19 / M4 | Katalog kamiennych/drewnianych kształtów i dekoracji | R1/R2/R3 | BlockCatalog / NavigationService | częściowo: 15 widocznych prefabów oraz profile geometrii/podparcia; pełny zmierzony katalog kształtów/dekoracji referencji otwarty | Każdy kształt ma zmierzony obrys, koszt, obrót, kolizję, dostęp i podparcie |
| REF-20 / M4 | Drzwi/bramy i mosty linowe ze stanem przejścia | P/R3: do weryfikacji | ConstructionService / AgentMotor | bramy z kolizją/zajętością/zapisem oraz normalny most linowy205: autorskie3×1×1, dwie wymagane podpory, pięć fizycznych składników, przejście/odczyt i zawalenie; geometria/koszty referencji do pomiaru | Otwieranie/zamykanie aktualizuje dostęp; destrukcja/odczyt zachowują stan i materiały |
| REF-21 / M4 | Kolejność budowy i dostęp na wysokości | P | ConstructionService / TaskScheduler | częściowo | Wielopiętrowy zamek realizowany bez ręcznego przemieszczania pracowników i bez uwięzienia |
| REF-22 / M4 | Biblioteka projektów: układ, koszt, obrót, podgląd | R3: do przypisania komunikatu | BlueprintProject / SaveRepository | lokalna biblioteka projektów z podglądem/obrotem i zapisem układu; zgodność pełnego katalogu referencji otwarta | Eksport/import projektu i obrót odtwarzają identyczny układ na innej mapie |
| REF-23 / M5 | Knight, Archer, Halberdier, Arbalist, Alchemist, Artificer | R2 | WorkerRole / WorkerEquipment / EquipmentCatalog | częściowo: domyślny cywil/rycerz/halabardnik, dodatkowy pełny rycerz, opcjonalny fizyczny łucznik; manifesty/komendy/Save/Load/zwrot/śmierć; kusznik/alchemik/artificer i pełny balans otwarte | Każda klasa ma sprzęt, rolę, statystyki i własny scenariusz starcia oraz powrotu do pracy |
| REF-24 / M5 | Pociski, LOS, osłony, pancerz, leczenie, amunicja i postawy | R2 + P | WorkerMeleeCombat / CombatRules / UnitDamageProfile | częściowo: wręcz z geometrią/fakcjami, typowane obrażenia i opcjonalna ochrona HP/regeneracja, LOS nowych celów oraz opcjonalny łucznik z opcjonalną pojemnością do 4 osobno opłaconych pocisków/odzyskiem/zapisem; granica protokołu autorska; normalna amunicja i pełne klasy otwarte | Osłona zatrzymuje pocisk; amunicja jest zużywana raz; leczenie/obrażenia przechodzą zapis |
| REF-25 / M5 | HP budowli, odporności, eksplozje, katapulty i pułapki | R1 | CombatRules / ConstructionService | częściowo: usuwanie wokseli przez wroga | Oblężenie zużywa fizyczną amunicję, niszczy właściwe materiały i aktualizuje podpory/dostęp |
| REF-26 / M5 | Różne Corruptrony, Biftron/Warlock, grupy i trudność | R2 + P; parametry 1.1.10a do weryfikacji | EnemyAI / WaveDirector | częściowo: jeden typ | Mieszana fala używa różnych ataków i ról, reaguje na obronę i nie utknie bez komunikatu |
| REF-27 / M6 | Fakcje, energia, populacja, własność i przejmowanie kryształów/shardów | R1 + P | Faction / ModeRules | częściowo: jeden kryształ, przyzwanie za rudę | Utrata/odzyskanie punktu zmienia właściciela i populację zgodnie z regułami trybu |
| REF-28 / M6 | Mgła wojny, eksploracja i widoczność informacji/celów | R2 + P | VisibilityService | brak | Cel poza widocznością nie jest ujawniany UI/AI; stan eksploracji przechodzi zapis |
| REF-29 / M6 | Conquest: obrona, ekspansja, atak i wynik | R1 | ModeRules / EnemyAI | brak | Dwie fakcje mogą utracić i odbić punkt; wynik wynika z kontroli, nie debugowego resetu |
| REF-30 / M7 | Konfigurowalna mapa, archipelagi, kilka startów, biomy | R1/R3 + P | WorldData / WorldGeneration | częściowo: trzy wybierane profile single/archipelago/siege, zapis/Load/restart i starsze sygnatury zachowane;20 pierwszych gospodarek pojedynczej wyspy,20 archipelagu i2 przesmyku na spójnym568; biomy, kilka osad i pełne partie nadal otwarte | Trzy docelowe mapy, w tym archipelag/oblężenie, działają bez zmiany stałych w skryptach |
| REF-31 / M7 | Walidacja startu, zasobów, spawnu i osiągalności | P | WorldGeneration / ModeRules | odczytowe kontakty i plan kopania zachowujący powrót do osady; po20 startów/80 fizycznych ruchów trzech profili,40 pełnych pierwszych gospodarek i jeden naturalny pierwszy rycerz; dalsze partie oraz wszystkie możliwe mapy otwarte | 20 map/seedów pozwala zacząć gospodarkę i obronę; błędna mapa dostaje konkretny powód |
| REF-32 / M7 | Budżety całej partii i opóźnienie poleceń/grafu | P | NavigationService / ChunkRenderer | częściowo: wątki i porcjowanie | Scenariusz 50 pracowników/100 wrogów mierzy p95/p99 oraz czas odzyskania po zawaleniu |
| REF-33 / M8 | Modele/animacje, materiały, roślinność i czytelność RTS | P | HumanoidVisualRig / EquipmentVisuals / UnitVisualFeedback | autorski rig, pozy pracy/walki/wyposażania/śmierci, paski HP i modele posiadanych slotów oraz halabarda; pełne modele klas/biomy/oprawa otwarte | Klasy i cargo rozpoznawalne na docelowym zoomie; kontakt animacji odpowiada działaniu |
| REF-34 / M8 | HUD/minimapa, tooltipy, lokalizacja, skróty i skala UI | R2 + P | MainHUD / WorldMinimap / SettingsManager | minimapa, inspektory jednostek/stojaków, skróty i skala 0.75–1.5, poradnik i zwarty HUD, widoczny opłacony postęp produkcji oraz sterowanie jej właścicielem; eksploracja/mgła/pełna lokalizacja otwarte | Obsługiwane rozdzielczości mieszczą panele; minimapa/inspektor odzwierciedlają widoczność |
| REF-35 / M8 | SFX, głosy, muzyka i ustawienia audio | P | AudioManager / MusicDirector / SettingsManager | przestrzenne proceduralne SFX, oryginalna muzyka menu/osada/fala/wynik i osobne trwałe poziomy miksu; docelowe próbki efektów i głosy otwarte | Praca/materiał/atak mają rozpoznawalny dźwięk; muzyka i miks reagują na stan partii |
| REF-36 / M8 | Samouczek gospodarka → budowa → wyposażenie → obrona | R2 | Tutorial / GameSession | BH-006: pięć rzeczywistych celów, trwały postęp i próba pełnego startu; test z nowym graczem otwarty | Nowy gracz kończy pierwszą partię bez README; kroki zaliczane przez rzeczywiste działania |
| REF-37 / M9 | Host autorytatywny, komendy, snapshoty, synchronizacja | R1 + P | GameCommand / NetworkSession | brak | Dwa komputery z opóźnieniem/utratą pakietów zachowują koszty, właścicieli i wynik |
| REF-38 / M9 | Lobby, kooperacja, PvP, dołączenie/rozłączenie i zapis sesji | R1 + P | NetworkSession / ModeRules | brak | Kooperacyjny Sandbox/Invasion i Conquest PvP kończą się poprawnie po ponownym połączeniu |
| REF-39 / M10 | Edytor terenu/biomów/złóż/kryształów/startów i undo/redo | R1 + P | WorldEditor / WorldData | brak | Nowy archipelag można sprawdzić, eksportować i zagrać na drugim komputerze |
| REF-40 / M10 | Wersjonowane mapy/projekty/treść, import/export i przeglądarka | R1 + P | ContentRepository / Migration | częściowo: lokalna biblioteka projektów v1, import/export pojedynczego JSON, walidacja, unikalne nazwy kopii, zmiana nazwy, duplikowanie i ochrona zewnętrznych zmian/pliku odzyskiwania; mapy, edytor i pełna treść nadal otwarte | Zły plik odrzucony bez uszkodzenia świata; poprawna mapa działa we wskazanych trybach |
| REF-41 / M11 | Sloty/autosave, migracje, błędy dysku i zgodność katalogów | P | SaveRepository / Migration | 3 sloty ręczne z nazwami i sprawdzonymi szczegółami, miniatury320×180 z kamery świata przy ręcznym zapisie, osobny autozapis5min, walidacja/hash/kopia i migracje; zapis bez miniatury nadal obsługiwany; atomowe preferencje z odczytem kontrolnym, rollback slotu/nazwy/autozapisu i widoczna ponowna próba po awarii | Aktualizacja i przerwany zapis zachowują poprzednią poprawną sesję oraz możliwość kontynuacji |
| REF-42 / M11 | Eksport, wersja, licencje zasobów, CI i balans | P | Release / Regression | lokalny runner CPU/GPU/long z timeoutem, wykrywaniem SCRIPT ERROR, hashami źródeł i snapshotami PNG; wspólny mutex pulpitu GPU i dowody zwolnienia po porażce; lokalny Windows637 z wersją0.1.0-dev, licencjami silnika, kontrolą PCK,78CPU/85GPU i12klatkami normalnego startu odebrany; czysty drugi komputer, inne platformy, pełny balans i pełny zakres pozostają otwarte; zmiana źródeł wymusza globalny FAIL i exit2 nawet przy pojedynczych PASS; punkty kontrolne po każdym zestawie, zweryfikowane wznowienie i odrzucenie zmienionych dowodów/duplikatu sterownika | Czysty komputer uruchamia całą partię bez edytora; CI wykrywa crash/błąd skryptu/timeout |

## Parametry do pomiaru

| Zbiór | Wymagany rekord pomiaru |
|---|---|
| Każdy blok/drzwi/most | Wersja, zdjęcie/obrys, rozmiar, obrót, materiał/koszt, HP, odzysk, podparcie, profil przejścia i dostęp pracownika |
| Każdy zasób/przedmiot | Źródło, wielkość dropu, noszenie, stos, zachowanie przy śmierci/pełnym magazynie |
| Każda receptura/stacja | Wejścia/wyjścia, czas, dostawy, kolejność, tryby produkcji, anulowanie/zwrot |
| Każda klasa/wróg | HP, pancerz, regeneracja, ruch, zasięg, obrażenia/typ, kadencja, LOS, sprzęt, amunicja, postawy/atak specjalny |
| Każdy tryb/kryształ | Energia, przyzwanie, limit populacji, przejęcie/własność, fala/przerwa, trudność i warunek wyniku |
| UI/mapa/audio | Gest/klawisz, panel/tooltip, widoczność, minimapa, animacja/dźwięk i zachowanie po odczycie |

Wartość niezmierzona ma status **do pomiaru**; nie wstawiamy wartości z pamięci.
Dowód powinien wskazywać konkretną obserwację lub komunikat, a nie zbiorczy adres.
Pełny katalog wpisów jest nadal otwartą częścią BH-001.

## Szczegółowy katalog i odtwarzalny odczyt prototypu

[Katalog parametrów](../../output/reference-catalog.md), [JSON](../../output/reference-catalog.json)
i [protokół pomiaru](REFERENCE_CATALOG.md) obejmują 44 rekordy: 20 aktualnego
prototypu i 24 wybrane nazwy/funkcje wskazane w oficjalnych komunikatach.
Przechowują pola pomiarowe, własne ID, pochodzenie danych, wersje źródeł,
powiązania dowodów oraz scenariusz akceptacyjny. Rycerz referencji jest
powiązany z prototypem, bez przypisywania jego statystyk do Castle Story.

Eksporter czyta aktywne sceny/katalog i stałe, zamiast kopiować koszty z README.
Wartości historyczne pozostają pod wersją komunikatu; żaden rekord nie ma
zatwierdzonego pomiaru docelowej 1.1.10a. Pełna inwentaryzacja wariantów i
obserwacje gry pozostają otwarte. To nie procent ukończenia ani pełny katalog.

## Trzy powtarzalne mapy kontrolne

| ID | Aktualna konfiguracja | Zastosowanie i test |
|---|---|---|
| MAP-01 | `preset=3`, stała plansza logistyki, bez losowania | Transport/produkcja/rezerwacje/utraty podpór; forge_physics_test i population_physics_test |
| MAP-02 | `preset=4`, stała plansza oblężeniowa, timer wyłączany w fixture | Zamknięty pierścień, przebicie i porażka, panika; threat_poc_test |
| MAP-03 | `preset=7`, `island_seed=12345`, standardowe drzewostany | Start czterech cywilów, dostęp zasobów, budowa i zapis; start_balance_test/floating_island_test |

To mapy kontrolne M0, nie trzy ukończone mapy docelowe M7. Archipelag,
kilka kryształów i pełna partia na każdej z nich pozostają wymaganiami.
Autorski scenariusz Invasion musi mieć własne koszty/czasy oznaczone jako Blockhold,
aż parametry referencji zostaną potwierdzone.

## Profil walidacji

Aktualny host: Windows, Intel Xeon E5-2696 v3 2.30 GHz (rejestr systemowy),
NVIDIA GeForce RTX 3060, Forward+ / D3D12 (log GPU), Godot 4.7.2 / Jolt.
Rozdzielczość i RAM trzeba dołączyć do przyszłego raportu wydajności całej partii.
To inny profil niż GTX 1650 z audytu; wyników nie porównujemy jako pomiarów FPS.
Obecne przebiegi regresji CPU/GPU częściowo wykonywano równolegle; czasy zestawów
służą diagnozie timeoutów, nie ocenie wydajności gry.

Uruchamianie: `tests/run_regression.ps1`, grupy `headless`, `gpu`, `long` lub `all`.
Każdy zestaw otrzymuje osobny profil zapisu; raport zawiera timeout, kod wyjścia,
komunikaty PASS/FAIL, błędy skryptu i ścieżkę logu. Dwa długie benchmarki nie są
częścią szybkiej regresji. Brak błędów nie zastępuje scenariuszy odbioru powyżej.

## Kolejność dalszej pracy

BH-000 domyka regresję. Jawny tryb deweloperski F3 z oznaczeniem w HUD jest
wdrożony. [GameCommand](../system/GAME_COMMANDS.md) obsługuje 29 typów rozkazów,
z zapisem ID pracowników, przeciwników, flag, drzew, stojaków i Kryształu oraz dwóch strumieni RNG sesji.
ID dropów/zapasów przetrwają zmianę reprezentacji i kolejkę puli.
Cargo i dostarczone składniki zachowują ID także przy zwrocie i odczycie.
Wydobycie/rozbiórka przydzielają ID przed wymianą kolidera i zachowują je w puli.
Odzysk oczekujący na fale zawalenia zachowuje ID po zapisie i aktywacji.
Projekty i budowle mają trwałe ID wspólne dla obrysu; ukończenie zachowuje numer,
a odbudowa otrzymuje nowy. Szczegółowy katalog ma schemat, odczyt prototypu
i protokół pomiaru; dalsza inwentaryzacja i obserwacje referencji pozostają
otwarte. [BH-002](../system/GAME_SESSION.md) wprowadza sesję Sandbox/Invasion, zegar i zapis,
z zapisem i zegarem. [BH-003](../combat/WAVE_DIRECTOR.md) dodaje trzy skończone fale,
finał i wynik. [BH-004](../ai/TASK_INTENTS.md) utrwala ręczne intencje i postęp pracy,
z bilansowanym odczytem składników. [BH-005](../ai/UNIT_ORDERS.md) dodaje rozkazy
jednostek, wybrane przezbrojenie i fizyczny powrót wyposażenia. BH-006
wdraża samouczek pierwszej partii i powody blokad. BH-007 i dalsze M3 dodają katalog gospodarki, kolejki, automatyzację, filtry oraz trwałe ID mieczy. Następne pozostają formacje/omijanie, strefy zadań i kolejne zmierzone łańcuchy.
Działająca już selekcja/przydziały/rozbiórka/większy świat mają
być zachowane i rozwijane, nie ponownie implementowane według starego audytu.

## Aktualizacja dowodów — 17.10.2026

Instalacja wskazana przez użytkownika ma Steam build **3418235**. Nie potwierdzono
semantycznego numeru wersji gry; numer Unity i data gałęzi nie rozstrzygają tej kwestii.
[Indeks dowodów](../../output/reference-evidence-index.md) wiąże 14 raportów statycznych
z 67 plikami instalacji, a [regresja czytników](../../output/m0-blueprint-disposal-tests.json)
obejmuje 228 testów. Odczyt CIL/serializacji jest odrębny od obserwacji rozgrywki.
Nie uruchamiano odczytanych delegatów ani kodu gry.

Pojemność odbiornika blueprintu nie potwierdza jeszcze faktycznego kosztu budowy.
Work nie oznacza zmierzonych sekund. Protection zwiększa maksymalne HP, a nie
procent odporności; wdrożony mechanizm wymaga rzeczywiście posiadanego sprzętu.
Domyślne katalogi i bazowy balans prototypu pozostają wcześniejsze.

Bieżąca promocja ochrony HP i widoczności ma oddzielną regresję po zastosowaniu:
[raport](../../output/resume-2026-10-16-reset6-post-candidates.json). Starsze wyniki oraz
przygotowane zmiany należy odróżniać od źródeł faktycznie wdrożonych i sprawdzonych.
Cały plan, pełne M5, Conquest, sieć, edytor i wydanie produkcyjne pozostają otwarte.

### M0 - licznik oczekiwania, 18.10.2026

Osiem metod potwierdza przekazanie żądanej liczby, inicjalizację i porównanie starego licznika z postdekrementacją. Liczba sprawdzeń nie jest pomiarem sekund/klatek; kadencja runtime pozostaje nieznana. Pełna regresja czytników: 239 PASS, bez zmiany 32 fingerprintów. Indeks:15 raportów /67 plików instalacji. [Zakres i ograniczenia](REFERENCE_BEHAVIOR_WAITER.md), [testy](../../output/m0-behavior-waiter-tests.json).

### M0 - bramki zasięgu i staminy, 18.10.2026

Pięć metod potwierdza różnicę między minimum odległości 3D a poziomym przedziałem MinRange/MaxRange, właściwe przeciążenie projekcji XZ i przepływ żądania wydania staminy do ograniczającego settera. To nie dowód udanego strzału, aktywacji klasy ani zużycia amunicji.260 testów czytników PASS,34 fingerprinty bez zmian; indeks16 raportów /67 plików instalacji. [Szczegóły i ograniczenia](REFERENCE_PROJECTILE_PARAMETERS.md), [regresja](../../output/m0-projectile-parameters-tests.json).

### M0 - kolejność rzutów i lokalne rozliczenie amunicji, 18.10.2026

Cztery metody potwierdzają kolejność jednostka/przedmiot/pocisk i lokalne AmmoCountGetter - 1 po wywołaniach tworzenia/Spawn na ścieżce końcowego true TryThrowBullet. Callback rodzica i runtime pozostają niezweryfikowane. Ograniczony dekoder literałów ma10 nowych testów; wszystkie czytniki290 PASS,36 fingerprintów bez zmian. Indeks17 raportów /67 plików. [Zakres](REFERENCE_PROJECTILE_FIRING.md), [testy](../../output/m0-projectile-firing-tests.json).

### M0 - półkroki grawitacji i bramki ruchu pocisku, 18.10.2026

Siedem metod potwierdza pobranie G z Physics.gravity.y, kolejność dwóch zapisów HalfG*delta przez ref, kopię aktualizowanej prędkości, kontrolę kolizji przed Move i osobne ścieżki magic/Rigidbody. Nie przyjęto liczbowej grawitacji ani częstotliwości runtime; rekonstrukcja czasu lotu i samo rozwiązywanie kolizji pozostają otwarte.314 testów PASS,38 fingerprintów bez zmian, indeks18 raportów /67 plików instalacji. [Zakres](REFERENCE_PROJECTILE_MOTION.md), [testy](../../output/m0-projectile-motion-tests.json).

### M0 - nazwane fakty z wiązaniem źródeł, 18.10.2026

Generator łączy235 wpisów dziedzinowych z18 raportów i67 sprawdzonych plików, zachowując JSON Pointer, hash, surowe poddrzewo statyczne i oddzielny pomiar runtime null. Nie jest to liczba unikalnych elementów ani ukończenie planu. Wszystkie czytniki/generatory334 PASS,40 fingerprintów bez zmian. [Katalog i ograniczenia](REFERENCE_FACTS.md), [regresja](../../output/m0-reference-facts-tests.json). Domyślne dane gry i dotychczasowy45-wpisowy katalog prototypu pozostały niezmienione.

### M0 - zapisana domyślna grawitacja projektu, 18.10.2026

PhysicsManager z globalgamemanagers przechowuje m_Gravity=(0,-9.8100004196167,0). To dokładny float32 domyślnych ustawień projektu, nie pomiar runtime ani dowód braku nadpisań przed inicjalizacją pocisku. Nie zmieniono fizyki Blockhold. Wszystkie czytniki/generatory348 PASS,42 fingerprinty bez zmian; indeks19 raportów/68 plików i236 nazwanych wpisów statycznych. [Zakres](REFERENCE_PHYSICS_SETTINGS.md), [testy](../../output/m0-physics-settings-tests.json).


### M5 — pierwszy kontakt odcinka i wspólna kapsuła, 18.10.2026

Wdrożono skończoną geometrię kapsuł w rzeczywistym zaznaczaniu oraz najbliższy logiczny kontakt terenu z t/punktem/kotwicą. Istniejąca automatyczna widoczność korzysta z tego samego przejścia. Cienkie i obrócone słupki/bramy, poprawny najbliższy kontakt i Save/Load:7CPU+6GPU PASS na wspólnych451 źródłach, source_changed=false. Nowe testy:4428 czystych asercji i54/55 natywnych. Pełne224CPU/77GPU trwają osobno; pełnych pocisków, amunicji i M5 jeszcze nie ukończono. [Zakres](../combat/SEGMENT_CONTACTS.md).

### M0 — inicjalizacja i obsługa kontaktu pocisku, 18.10.2026

Dwanaście statycznie zweryfikowanych metod opisuje wybór AttackTemplate, bramki serwera/sojuszników/samego strzelca i rozdzielenie Apply od późniejszego odzysku. ComputeFlightDuration używa pełnego przemieszczenia3D w liczniku, a prędkościXZ w mianowniku; nie zamieniono tego w pomiar czasu.375 testów czytników PASS,44 niezmienione źródła,20 raportów/68 plików/248 nazwanych wpisów. Wersja gry, damage runtime i fizyczna amunicja pozostają otwarte. [Zakres](REFERENCE_PROJECTILE_CONTACT.md), [regresja](../../output/m0-projectile-contact-tests.json).


### M0 — bazowe szablony i przepływ obrażeń pocisku, 18/19.10.2026

Osiem metod potwierdza dziewięć inicjalnych szablonów, zapis referencji ataku, bazowe damage oraz FloorToInt po kolejnych mnożnikach odbiorcy i CombatRules przed ReceiveAttack. Arrow ma początkowe damage20, a Bolt45; to nie jest pomiar utraty HP ani Weapon.Power. Bieżące mnożniki, późniejsze zapisy i końcowy odbiorca pozostają otwarte.398 testów PASS/46 źródeł bez zmian;21 raportów/68 plików/256 nazwanych wpisów. [Zakres](REFERENCE_PROJECTILE_DAMAGE.md), [regresja](../../output/m0-projectile-damage-tests.json). Domyślne dane gry nie zostały zmienione.


### M0 — powiązany callback i stan amunicji, 18/19.10.2026

Cztery metody wiążą opcjonalny callback ProjectileWeapon ze stanem CharacterState poprzez sprawdzony cel ldftn, sygnaturę i RVA. Płaska nazwa anonimowa nie wystarcza. Potwierdzono kolejność wywołania settera sieciowego ammoCount, późniejszego odczytu updateId i przekazania wartości+1. Nie potwierdzono fizycznych strzał, uzupełniania ani semantyki9999999.422 testy czytników PASS/49 niezmienionych źródeł;22 raporty/68 plików/260 nazwanych wpisów. [Zakres](REFERENCE_PROJECTILE_AMMO.md), [regresja](../../output/m0-projectile-ammo-tests.json). Domyślna zawartość gry pozostała wcześniejsza.


### M0 — krokowy raycast i fizykalizacja, 19.10.2026

Sześć metod wiąże konkretne generyczne przeciążenie kolizji z wywołującym je kodem, potwierdza pełne kroki1/(|velocity|+Abs(G)), pojedynczy Raycast na odcinek i brak skracania ostatniego kroku. Wynik odrzucony przez predykat nie jest ponownie szukany w tym samym odcinku. Physicalize włącza kolider/Rigidbody i wyłącza zachowanie pocisku; nie dowodzi to transportowanego zasobu lub odzysku magazynowego. Inicjalizatory Power50/MinRange0.5/MaxRange80 sprzed konstruktora bazowego nie stają się parametrami runtime.446 testów PASS/51 niezmienionych źródeł;23 raporty/68 plików/266 nazwanych wpisów. [Zakres](REFERENCE_PROJECTILE_RESOLUTION.md), [regresja](../../output/m0-projectile-resolution-tests.json). Domyślna gra pozostała wcześniejsza.


### M5/M8 — opłacony pocisk i rzeczywisty cykl odzysku, 19.10.2026

Wdrożono opcjonalnego łucznika2 i autorytatywny lot oryginalnej fizycznej strzały: normalne dostawy, uzbrojenie, Attack, najbliższy kontakt, obrażenia typowane, drop/oczekiwanie puli i ponowne zebranie/uzbrojenie/strzał. Save/Load, śmierć/powrót, pauza i błędne dane zachowują rozłączność ID. Widoczny licznik amunicji i cztery skale prawdziwego selektora przeszły GPU. Domyślna zawartość i balans pozostały wcześniejsze; jednorundowy profil fixture nie jest pomiarem referencji.

Baza301 PASS/451 źródeł; kandydat53 najnowsze profile przy identycznej produkcji i jawnej różnicy jednego rozszerzonego testu; główna integracja10 PASS/464. Każdy surowy raport source_changed=false.306 najnowszych profili głównych miesza451/464 źródła i nie jest pełnym aktualnym przebiegiem308 zestawów. Dwa długie zestawy nieponowione. [Zakres i ograniczenia](../combat/PROJECTILE_LIFECYCLE.md), [akceptacja](../../output/resume-2026-10-18-reset9-acceptance.json). Cały plan, pełne klasy/content, Conquest, sieć i edytor pozostają otwarte.


19.10.2026: wdrożono optymalizację autorskiego wykonawcy i ochronę synchronicznego restore; zakres PROJECTILE_PERFORMANCE.md. Nie wprowadzono nowych parametrów referencji ani zmian domyślnego balansu. M0 nadal446 testów/51 źródeł bez zmian.


### M0 - jawne klucze fabryk produktów, 19.10.2026

Cztery zamknięte metody wiążą162 symbole z parami Factory/Name i sprawdzonym konstruktorem Brix.Core, bez przyjmowania równoważności podobnie nazwanych prefabów.463 testy PASS/53 niezmienione fingerprinty;24 raporty/68 plików instalacji/428 nazwanych wpisów. Rozwiązanie klucza do rzeczywistego prefabu i runtime pozostają otwarte. [Zakres](REFERENCE_FACTORY_KEYS.md). Katalogi normalnej produkcji nie zostały zmienione.

### M3: rzeczywista produkcja włókien, 19.10.2026

Nowa generacja, zbiór dwóch włókien, Krosno200 i oba przepisy 10→1/work10 są dostępne w głównej grze. Geometria, koszt stanowiska i kadencja pozostają autorskie; statyczne fakty nie są pomiarem runtime 1.1.10a. 314 profili kandydata +13 integracji PASS/476 źródeł; eksport prototypu51. [Zakres](../economy/FIBER_PRODUCTION.md). REF-12/M3 i cały plan pozostają otwarte.

### M3: normalny Warsztat,19.10.2026

Warsztat201 oraz fizyczne Bow/Quiver/Cap i ich trzy oddzielne zlecenia są wdrożone. Ilości/work10 statyczne, koszt/geometria/kadencja autorskie; kołczan nie dowodzi amunicji.319 kandydat+13 główna integracja PASS/482 źródła; eksport58. [Zakres](../economy/WORKBENCH_PRODUCTION.md). Pełne M3 i klasy nadal otwarte.

Aktualizacja widoczności zapasów19.10.2026: ograniczone wiersze nowych materiałów i pełne podpowiedzi, 9 profili kandydata+3 głównej integracji PASS/483 źródła. Native88kontroli obejmuje3 rozdzielczości×4 skale, rzeczywiste towary i hover oraz niezmienność ID/intencji. Poprzednie pełne319 wykonano na482 źródłach; nie deklaruje się pełnej aktualnej macierzy322 ani ponowienia2long. [Odbiór](../../output/resume-2026-10-19-reset12-stock-summary-acceptance.json). Cały plan pozostaje otwarty.


Wdrożenie19.10.2026: [piec](../economy/FURNACE_PRODUCTION.md) i [normalny komplet halabardnika](../economy/HALBERDIER_PRODUCTION.md), katalog prototypu output/reference-catalog-reset13.json/.md69rekordów. Proporcje statycznych receptur nie zatwierdzają czasu runtime ani liczby jednostek w obiekcie referencji. Czas2s/jednostkę, koszt/geometria stanowiska, obecność operatora i istniejący profil walki są jawnie autorskie; brak nowej referencyjnej wartości HP/pancerza. Pola pomiarów referencji pozostają niezatwierdzone.


Przyrost20.10.2026: [Kowadło i pełny zestaw rycerza](../economy/ANVIL_PRODUCTION.md), lokalny katalog prototypu output/reference-catalog-reset14-anvil.json/.md78rekordów. Zastosowano statyczne proporcje Sword/Shield/Helmet/Cog jako jawny prototyp; jednostka fizyczna, czas runtime i bonusy obronne referencji nie zostały potwierdzone. Dawna Kuźnia pozostaje kompatybilna.

<!-- accepted-matrix:begin -->

Aktualny odczyt katalogu opisuje611 źródeł i92 rekordy prototypu. [Odbiór katalogu47CPU](../../output/reset29-current611-catalog-acceptance.json), [katalog z bieżącymi hashami](../../output/reference-catalog-reset29-current611.json). Wartości rekordów i fakty historyczne są identyczne z odczytem601; zmieniły się powiązania z aktualnymi źródłami. Osobne poprawki ruchu, UI i zapisu mają własne odbiory. Pełna macierz611 nadal pozostaje w kolejce, a statyczny katalog nie potwierdza kompletnej rozgrywki lub pomiarów referencji.

<!-- accepted-matrix:end -->


Aktualizacja po reorganizacji skryptów: katalog output/reference-catalog-reset26-current601.json/.md odczytano i sprawdzono CPU (47 kontroli). Wszystkie92 rekordy konfiguracji i fakty historyczne są identyczne z poprzednim katalogiem po przepisaniu samych ścieżek skryptów; nowe hashe wiążą obecną strukturę. Nie dodano ani nie zatwierdzono pomiarów referencji. Testy CPU/Python czytników:487 PASS na syntetycznych fixture’ach, bez uruchamiania Castle Story. Pomiary runtime i cały zakres nadal pozostają otwarte.


M0, okno27: zweryfikowano69 statycznych powiązań Accessories→bezpośredni prefab CloneTemplate→LuaDriver i16 połączeń z symbolami wyników receptur oraz niezależnym raportem wyposażenia. To hierarchia serializowana, bez dowodu rejestracji lub klonowania runtime. Indeks26raportów/68plików instalacji,501 testów CPU czytników PASS. Zakres i przykłady w REFERENCE_TEMPLATE_LINKS.md; archiwum output/reset27-reference-template-links-evidence.zip. Katalogi gry i statusy pomiarów pozostają bez zmian.


Okno27 — aktualizacja końcowego zakresu CPU: stara zamrożona295 zakończyła się283 PASS/12 FAIL na wcześniejszym kodzie; jej wyniki są historyczne. Nowa pełna296 na601 źródłach i550 metadanych UID działa pod kontrolerem84084 i weryfikatorem63500, ostatnio106/296, wynik końcowy nieznany. Nie zatrzymano wcześniejszych procesów. Bieżący świeży Trening na601 zakończył się DEFEAT:180 kontroli,1 błąd zwycięstwa,5/6 pokonanych, Kryształ0. Nie zastępuje go historyczne zwycięstwo599. Poprawny replay zwykłego Defend również przegrał; pierwszy replay był nieważny przez rozkaz podczas pauzy. Nowa świeża próba Defend przed warsztatami trwa, bez zmiany parametrów. Osobny kontrolowany przypadek wykazał planowanie marszu przez ciało celu pomimo wolnego obejścia; poprawka pozostaje prywatnym kandydatem do czasu pełnych ukierunkowanych kontroli CPU. Nie jest dowodem przyczyny przegranej. M0 ma162 statyczne powiązania/23 wyniki receptur,514 testów czytników PASS,26 raportów/70 plików. Automatyzacja sprawdza reset co godzinę; nadal tylko CPU. Cały plan, M1 i odbiór GPU pozostają otwarte.


### M0 — identyfikatory instalacji i data hotfixa,26.10.2026

Oficjalny komunikat wydawcy „Hotfix1.1.10a” pochodzi z21grudnia2018; ta data odpowiada dacie publicznej gałęzi podanej przez użytkownika. [Komunikat w oficjalnych wiadomościach Steam](https://steamcommunity.com/app/227860/allnews/), [metadane publicznego API Steam](https://api.steampowered.com/ISteamNews/GetNewsForApp/v2/?appid=227860&count=10&maxlength=200&feeds=steam_community_announcements&format=json).

Odczyt lokalnego appmanifest227860 wykazał buildID3418235. Niezależny luźny plik `version` zawiera `v1.8.8`; nie uznano go za numer gry ani silnika. Zgodność dat i buildID nie są bezpośrednim dowodem przypisania tej instalacji do1.1.10a, więc kwalifikacja wersji i M0 pozostają otwarte. [Pomiar lokalny](../../output/m0-installed-identity-reset29.json), [powiązanie ze źródłem wydawcy](../../output/m0-reference-release-provenance-reset29.json). Narzędzie `tools/read_reference_installation_identity.py` odczytuje wyłącznie wybrane pola, zachowuje hashe i nie eksportuje właściciela konta ani logów rozgrywki.9 nowych testów walidacji/proweniencji PASS; pełne odkrywanie Python549/549 PASS. Nie wykonywano kodu referencji i nie zmieniano jej instalacji.


M0 okno29: indeks obejmuje teraz27 raportów i70 aktualnie zgodnych plików instalacji. Nowy ścisły czytnik `tools/read_reference_character_level.py` potwierdza przypisanie1 do `_characterLevel` w konstruktorze Profession i bezpośredni odczyt tego samego pola przez getter. Nie ustala poziomu żywej postaci, wpływu setterów, zapisu lub konfiguracji trybu; efektywne HP nadal nieznane. [Pomiar i lokalizatory metod](../../output/m0-installed-character-level-reset29.json). Dziesięć nowych kontraktów parsera PASS; pełne559 testów Python PASS. Nie zmieniono statystyk ani katalogów rozgrywki.


M0 okno30: [tabele kategorii narzędzi i klas](REFERENCE_OCCUPATION_MAPS.md) rozróżniają Occupation.Type, Occupation.Job i surowe ID animacji. Zweryfikowano9 pól podklas CategorieOutil,21 wpisów trzech map oraz enumy, bez uruchamiania DLL. CrossbowTool→Archer(2)/Arbalist(4)/animacja3 to różne dziedziny, nie statystyki. Indeks28raportów/70plików zgodny;21nowych kontraktów, pełne592PythonPASS. M0 i runtime klas pozostają otwarte.

Aktualizacja27.10.2026 opiera się na odbiorach output/reset33-blueprint-rename-acceptance.json, output/reset33-blueprint-duplicate-acceptance.json i output/reset33-windows637-release-acceptance.json. Są to przyrosty637, nie pełne ukończenie M10/M11. Kandydat wymiany konfiguracji generowanej mapy nie otrzymuje tu statusu wdrożonego przed odbiorem.


01.11.2026 Nowy dowód statyczny: [VersionTracker i TextAsset](REFERENCE_VERSION_IDENTITY.md). Literalne release1/major1/minor10a odpowiadają1.1.10a, a pełne statyczne złożenie to1.1.10a.98ca. To silniejsze powiązanie niż luźny plikversionv1.8.8.898Python48raportów84źródła,10metod12pól, dwa identyczne odczyty i pełne źródła/ZIP sprawdzone. Aktywny numer w UI nadal nieobserwowany; globalny status runtime/target_game_version_verified pozostaje false. Nie wywnioskowano daty, gałęzi ani jednostek.
