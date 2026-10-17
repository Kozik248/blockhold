# BH-001 — rejestr zakresu i zgodności

Stan rejestru: 17 października 2026; aktualizacja na podstawie kodu i raportów lokalnych.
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
| REF-03 / M1 | Start Sandbox i Invasion z konfiguracji mapy/trybu | R1 | GameSession / ModeRules | wdrożone tryby na proceduralnej wyspie; parametry autorskie | Menu uruchamia oba tryby; Sandbox nie spawnuje przeciwników, Invasion startuje zegar przygotowania |
| REF-04 / M1 | Fazy fal, skład, miejsca wejścia, tempo i finał | R1 + P | WaveDirector | wdrożone trzy autorskie fale; jedno wejście i jeden typ wroga | Trzy autorskie fale przechodzą przygotowanie/atak/przerwę/finał; żywy wróg blokuje koniec fali |
| REF-05 / M1 | Zwycięstwo, porażka, statystyki, zegar/fala | P | GameSession / GameFlowManager / HUD | wdrożone wyniki i podstawowe statystyki autorskiego scenariusza | Ostatnia fala daje wynik; śmierć kryształu kończy sesję raz i blokuje dalsze koszty |
| REF-06 / M1–M2 | Zapis stanu partii, RNG, fal i trwałych intencji | P | SaveRepository / TaskIntent | sesja/fale, trwałe intencje i rozkazy, kolejki/polityki produkcji oraz postęp kontaktów pracy zapisane; pełny zakres trybów otwarty | Odczyt w przygotowaniu/ataku/przerwie zachowuje wynik, zegary, skład i nierozstrzygnięte zlecenia |
| REF-07 / M2 | Selekcja klik/prostokąt/Shift, grupy, inspektor i wybór po klasie | R2 + P | PlayerController / HUD | klik/prostokąt/Shift, grupy i wybór obecnej klasy, inspektor HP/stanu/ładunku/sprzętu; pełne klasy otwarte | Selekcja nie obejmuje martwych i innych fakcji; grupa/klasa odtwarza właściwy zbiór |
| REF-08 / M2 | Ruch, stop, obrona, atak, attack-move, powrót do pracy | R2 + P | CombatController / AgentMotor | wdrożone dla cywila/rycerza, z zapisem; parametry autorskie | Wskazana grupa broni przejścia, zatrzymuje się i wraca do gospodarki; rozkaz przechodzi zapis |
| REF-09 / M2 | Wyposażenie wybranych jednostek i zwrot fizycznego sprzętu | R2 | Equipment / WorkerBrain | fizyczne zestawy rycerza do ośmiu slotów, dostawy i rezerwacja całego zestawu, zwrot oryginalnych ID; pozostałe klasy otwarte | Jeden miecz wyposaża jedną wskazaną jednostkę; anulowanie/śmierć/odłożenie nie duplikuje sprzętu |
| REF-10 / M2 | Miejsca grupy, ciasne przejścia, omijanie i oczekiwanie na graf | P | NavigationService / AgentMotor | różne miejsca, brama/schody, oczekiwanie na graf i kooperacja kroków; skala/cała matryca otwarte | Grupa przechodzi bramę/schody; edycja grafu opóźnia rozkaz bez uznania go za trwale niemożliwy |
| REF-11 / M2–M8 | Przyczyny blokad i ich wznowienie | R2 + P | TaskScheduler / HUD | BH-006: konkretne materiały, producent, paleta, podpora, zajęte stanowisko, urobek i wznowienie; drogi z ostatniej próby | Brak drogi/składnika/stacji/pojemności ma osobny komunikat i znika po usunięciu przyczyny |
| REF-12 / M3 | Zasoby/przedmioty/receptury/sprzęt oddzielone od wokseli | P | Resource / Item / Recipe / Equipment | stabilne katalogi i rozszerzenia danych; domyślnie pięć zasobów/dwie receptury/rycerz; wieloskładnikowe receptury i zestawy sprzętu dostępne dla rozszerzeń | Migracja zachowuje bajtowe ID; dodanie receptury nie wymaga nowej gałęzi WorkerAI |
| REF-13 / M3 | Kolejki, liczba partii, produkcja ciągła/limit, anulowanie | R2 | ProductionService | partie, kolejka, pauza/anulowanie, ciągła/cel i zestawy zleceń; opcjonalne work_units liczą kontakty z zapisem, nie sekundy referencji | Wieloetapowa produkcja ze zwrotem niewykorzystanych składników i zachowaniem postępu po odczycie |
| REF-14 / M3 | Kamień/metal/włókna/szkło, sprzęt, amunicja, materiały wybuchowe | R1/R2; szczegóły do weryfikacji | Recipe catalog | brak pełnego katalogu | Każdy wpis ma źródło, recepturę, stację, koszt, czas i sprawdzony bilans wejścia/wyjścia |
| REF-15 / M3 | Kopanie/tunele, ścinanie, zbieranie, sprzątanie; filtry, priorytet i pauza | R1 + P | TaskIntent / TaskScheduler | flagi kopania, limity/przydziały oraz obszar obecnych drzew z trwałymi intencjami; ogólne strefy otwarte | Strefy zachowują priorytet/pauzę/filtry po odczycie; niedostępny cel nie blokuje innych |
| REF-16 / M3 | Magazyny: typy, pojemność, limity, potrzeby stacji i bezpieczny ładunek | P; parametry do pomiaru | WarehouseInventory | rodzaj/limit 1–4, stan stosu, zachowanie starych sztuk, przekierowanie i zapis; potrzeby stacji dalej rozwijane | Pełny magazyn nie usuwa cargo; filtr/limit wznawia transport po zwolnieniu miejsca |
| REF-17 / M4 | Planowanie obszarów/warstw, ścian, grup, obrót/kopia i undo/redo | R1 + P | ConstructionService / BlueprintProject | obszary/warstwy, grupy i biblioteka, obrót/kopia/przeniesienie oraz undo/redo planowania; rozbudowana matryca zamku nadal otwarta | Edycja grupy i cofnięcie nie zużywają zasobów; zlecenie ma poprawny łączny koszt |
| REF-18 / M4 | Rozbiórka wykonywana przez cywilów i odzysk materiałów | P; odzysk do pomiaru | ConstructionService | częściowo: rozbiórka już istnieje | Usunięcie następuje po pracy i raz zwraca określony odzysk; anulowanie nie daje zasobów |
| REF-19 / M4 | Katalog kamiennych/drewnianych kształtów i dekoracji | R1/R2/R3 | BlockCatalog / NavigationService | rozszerzony katalog oraz profile geometrii/podparcia; pełny zmierzony katalog referencji otwarty | Każdy kształt ma zmierzony obrys, koszt, obrót, kolizję, dostęp i podparcie |
| REF-20 / M4 | Drzwi/bramy i mosty linowe ze stanem przejścia | P/R3: do weryfikacji | ConstructionService / AgentMotor | otwierane/zamykane bramy z kolizją, zajętością i zapisem; mosty linowe otwarte | Otwieranie/zamykanie aktualizuje dostęp; destrukcja/odczyt zachowują stan i materiały |
| REF-21 / M4 | Kolejność budowy i dostęp na wysokości | P | ConstructionService / TaskScheduler | częściowo | Wielopiętrowy zamek realizowany bez ręcznego przemieszczania pracowników i bez uwięzienia |
| REF-22 / M4 | Biblioteka projektów: układ, koszt, obrót, podgląd | R3: do przypisania komunikatu | BlueprintProject / SaveRepository | lokalna biblioteka projektów z podglądem/obrotem i zapisem układu; zgodność pełnego katalogu referencji otwarta | Eksport/import projektu i obrót odtwarzają identyczny układ na innej mapie |
| REF-23 / M5 | Knight, Archer, Halberdier, Arbalist, Alchemist, Artificer | R2 | CombatController / Equipment | częściowo: Knight | Każda klasa ma sprzęt, rolę, statystyki i własny scenariusz starcia oraz powrotu do pracy |
| REF-24 / M5 | Pociski, LOS, osłony, pancerz, leczenie, amunicja i postawy | R2 + P | CombatRules / VisibilityService | ułamkowe HP, typy obrażeń/odporności, opcjonalna regeneracja i bonus maks. HP fizycznego sprzętu; LOS nowych celów automatycznych wdrożony, główna regresja po wdrożeniu trwa; pociski/amunicja otwarte | Osłona zatrzymuje pocisk; amunicja jest zużywana raz; leczenie/obrażenia przechodzą zapis |
| REF-25 / M5 | HP budowli, odporności, eksplozje, katapulty i pułapki | R1 | CombatRules / ConstructionService | częściowo: usuwanie wokseli przez wroga | Oblężenie zużywa fizyczną amunicję, niszczy właściwe materiały i aktualizuje podpory/dostęp |
| REF-26 / M5 | Różne Corruptrony, Biftron/Warlock, grupy i trudność | R2 + P; parametry 1.1.10a do weryfikacji | EnemyAI / WaveDirector | częściowo: jeden typ | Mieszana fala używa różnych ataków i ról, reaguje na obronę i nie utknie bez komunikatu |
| REF-27 / M6 | Fakcje, energia, populacja, własność i przejmowanie kryształów/shardów | R1 + P | Faction / ModeRules | częściowo: jeden kryształ, przyzwanie za rudę | Utrata/odzyskanie punktu zmienia właściciela i populację zgodnie z regułami trybu |
| REF-28 / M6 | Mgła wojny, eksploracja i widoczność informacji/celów | R2 + P | VisibilityService | brak | Cel poza widocznością nie jest ujawniany UI/AI; stan eksploracji przechodzi zapis |
| REF-29 / M6 | Conquest: obrona, ekspansja, atak i wynik | R1 | ModeRules / EnemyAI | brak | Dwie fakcje mogą utracić i odbić punkt; wynik wynika z kontroli, nie debugowego resetu |
| REF-30 / M7 | Konfigurowalna mapa, archipelagi, kilka startów, biomy | R1/R3 + P | WorldData / WorldGeneration | częściowo: 128×64×128, jedna wyspa | Trzy docelowe mapy, w tym archipelag/oblężenie, działają bez zmiany stałych w skryptach |
| REF-31 / M7 | Walidacja startu, zasobów, spawnu i osiągalności | P | WorldGeneration / ModeRules | częściowo: testy seedów | 20 map/seedów pozwala zacząć gospodarkę i obronę; błędna mapa dostaje konkretny powód |
| REF-32 / M7 | Budżety całej partii i opóźnienie poleceń/grafu | P | NavigationService / ChunkRenderer | częściowo: wątki i porcjowanie | Scenariusz 50 pracowników/100 wrogów mierzy p95/p99 oraz czas odzyskania po zawaleniu |
| REF-33 / M8 | Modele/animacje, materiały, roślinność i czytelność RTS | P | UnitVisualFeedback / IslandLighting | autorski rig humanoida, pozy pracy/walki, animacja wyposażania i śmierci, paski HP; pełne modele klas/biomy/oprawa otwarte | Klasy i cargo rozpoznawalne na docelowym zoomie; kontakt animacji odpowiada działaniu |
| REF-34 / M8 | HUD/minimapa, tooltipy, lokalizacja, skróty i skala UI | R2 + P | MainHUD / Settings | minimapa, inspektor jednostek, skróty kamery i skala UI 0,75–1,5; eksploracja/mgła i pełna lokalizacja otwarte | Obsługiwane rozdzielczości mieszczą panele; minimapa/inspektor odzwierciedlają widoczność |
| REF-35 / M8 | SFX, głosy, muzyka i ustawienia audio | P | AudioManager | proceduralne przestrzenne SFX, ograniczone pule i trwałe ustawienia miksu; właściwe próbki/głosy/muzyka otwarte | Praca/materiał/atak mają rozpoznawalny dźwięk; muzyka i miks reagują na stan partii |
| REF-36 / M8 | Samouczek gospodarka → budowa → wyposażenie → obrona | R2 | Tutorial / GameSession | BH-006: pięć rzeczywistych celów, trwały postęp i próba pełnego startu; test z nowym graczem otwarty | Nowy gracz kończy pierwszą partię bez README; kroki zaliczane przez rzeczywiste działania |
| REF-37 / M9 | Host autorytatywny, komendy, snapshoty, synchronizacja | R1 + P | GameCommand / NetworkSession | brak | Dwa komputery z opóźnieniem/utratą pakietów zachowują koszty, właścicieli i wynik |
| REF-38 / M9 | Lobby, kooperacja, PvP, dołączenie/rozłączenie i zapis sesji | R1 + P | NetworkSession / ModeRules | brak | Kooperacyjny Sandbox/Invasion i Conquest PvP kończą się poprawnie po ponownym połączeniu |
| REF-39 / M10 | Edytor terenu/biomów/złóż/kryształów/startów i undo/redo | R1 + P | WorldEditor / WorldData | brak | Nowy archipelag można sprawdzić, eksportować i zagrać na drugim komputerze |
| REF-40 / M10 | Wersjonowane mapy/projekty/treść, import/export i przeglądarka | R1 + P | ContentRepository / Migration | brak | Zły plik odrzucony bez uszkodzenia świata; poprawna mapa działa we wskazanych trybach |
| REF-41 / M11 | Sloty/autosave, migracje, błędy dysku i zgodność katalogów | P | SaveRepository / Migration | częściowo: 3 sloty ręczne, oddzielny autozapis 5 min, walidacja i migracja świata | Aktualizacja i przerwany zapis zachowują poprzednią poprawną sesję oraz możliwość kontynuacji |
| REF-42 / M11 | Eksport, wersja, licencje zasobów, CI i balans | P | Release / Regression | lokalny runner CPU/GPU, timeout/SCRIPT ERROR i hashe źródeł; zachowanie PNG przygotowane osobno; eksport/CI/licencje i balans otwarte | Czysty komputer uruchamia całą partię bez edytora; CI wykrywa crash/błąd skryptu/timeout |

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

[Katalog parametrów](output/reference-catalog.md), [JSON](output/reference-catalog.json)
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
wdrożony. [GameCommand](GAME_COMMANDS.md) obsługuje 29 typów rozkazów,
z zapisem ID pracowników, przeciwników, flag, drzew, stojaków i Kryształu oraz dwóch strumieni RNG sesji.
ID dropów/zapasów przetrwają zmianę reprezentacji i kolejkę puli.
Cargo i dostarczone składniki zachowują ID także przy zwrocie i odczycie.
Wydobycie/rozbiórka przydzielają ID przed wymianą kolidera i zachowują je w puli.
Odzysk oczekujący na fale zawalenia zachowuje ID po zapisie i aktywacji.
Projekty i budowle mają trwałe ID wspólne dla obrysu; ukończenie zachowuje numer,
a odbudowa otrzymuje nowy. Szczegółowy katalog ma schemat, odczyt prototypu
i protokół pomiaru; dalsza inwentaryzacja i obserwacje referencji pozostają
otwarte. [BH-002](GAME_SESSION.md) wprowadza sesję Sandbox/Invasion, zegar i zapis,
z zapisem i zegarem. [BH-003](WAVE_DIRECTOR.md) dodaje trzy skończone fale,
finał i wynik. [BH-004](TASK_INTENTS.md) utrwala ręczne intencje i postęp pracy,
z bilansowanym odczytem składników. [BH-005](UNIT_ORDERS.md) dodaje rozkazy
jednostek, wybrane przezbrojenie i fizyczny powrót wyposażenia. BH-006
wdraża samouczek pierwszej partii i powody blokad. BH-007 i dalsze M3 dodają katalog gospodarki, kolejki, automatyzację, filtry oraz trwałe ID mieczy. Następne pozostają formacje/omijanie, strefy zadań i kolejne zmierzone łańcuchy.
Działająca już selekcja/przydziały/rozbiórka/większy świat mają
być zachowane i rozwijane, nie ponownie implementowane według starego audytu.

## Aktualizacja dowodów — 17.10.2026

Instalacja wskazana przez użytkownika ma Steam build **3418235**. Nie potwierdzono
semantycznego numeru wersji gry; numer Unity i data gałęzi nie rozstrzygają tej kwestii.
[Indeks dowodów](output/reference-evidence-index.md) wiąże 14 raportów statycznych
z 67 plikami instalacji, a [regresja czytników](output/m0-blueprint-disposal-tests.json)
obejmuje 228 testów. Odczyt CIL/serializacji jest odrębny od obserwacji rozgrywki.
Nie uruchamiano odczytanych delegatów ani kodu gry.

Pojemność odbiornika blueprintu nie potwierdza jeszcze faktycznego kosztu budowy.
Work nie oznacza zmierzonych sekund. Protection zwiększa maksymalne HP, a nie
procent odporności; wdrożony mechanizm wymaga rzeczywiście posiadanego sprzętu.
Domyślne katalogi i bazowy balans prototypu pozostają wcześniejsze.

Bieżąca promocja ochrony HP i widoczności ma oddzielną regresję po zastosowaniu:
[raport](output/resume-2026-10-16-reset6-post-candidates.json). Starsze wyniki oraz
przygotowane zmiany należy odróżniać od źródeł faktycznie wdrożonych i sprawdzonych.
Cały plan, pełne M5, Conquest, sieć, edytor i wydanie produkcyjne pozostają otwarte.
