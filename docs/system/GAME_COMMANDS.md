# M0 — polecenia RTS i tożsamość encji

Ruch, przydział do flagi, rozkazy gospodarki, ścinanie, przezbrojenie oraz edycja flag przechodzą przez `GameCommand`.
PlayerController nadal kolejkuje gesty i wykonuje raycasty w kroku fizyki.
Po ustaleniu celu tworzy kopertę danych i przekazuje ją do
`VoxelWorldManager.execute_game_command`. Dopiero ta granica wywołuje istniejący
motor ruchu lub cykl pracy WorkerAI.

## Kontrakt polecenia

Koperta zawiera wersję, kolejny numer, kontekst świata, epokę resetu/odczytu,
nadawcę, rodzaj, ID wykonawców oraz cel: komórkę albo ID i rewizję flagi.
Wersja 2 dodaje ściśle walidowany payload; wersja 1 pozostaje obsługiwana dla RTS.
Wersja 3 dodaje STOP, DEFEND, ATTACK, ATTACK_MOVE i RETURN_WORK. Wersja 2 nadal
obsługuje wcześniejsze 16 rodzajów, lecz nie może deklarować nowych typów.
Wersja 4 dodaje `CRAFT.payload.batches` (1–20), wersja 5 —
`SET_INTENT_ACTIVE` i `CANCEL_INTENT` dla trwałego ID intencji. Puste CRAFT
wersji 2/3/4/5 nadal zamawia jedną partię. [Partie i kolejka](../economy/PRODUCTION_QUEUE.md).
Wersja 6 dodaje `SET_PRODUCTION_POLICY` dla gotowego stanowiska: tryb, cel zapasu
i aktywność. ID i rewizja konstrukcji uniemożliwiają sterowanie podmienioną stacją.
Wersja 7 dodaje `SET_STOCKPILE_FILTER` z kluczem rodzaju i limitem 1–4, z tą samą
ochroną ID/rewizji palety. [Filtry i zapis](../economy/STOCKPILE_FILTERS.md).
Wersja 8 rozdziela miejsca grupy dla MOVE/DEFEND/ATTACK_MOVE i przyjmuje
opcjonalny `spread: bool`. Starsze wersje zachowują wspólny cel; v8 także
utrwala oczekiwanie na chwilowo niepełny graf. [Cele i odczyt](../ai/GROUP_MOVEMENT.md).
Wersja 9 dodaje CHOP_AREA: prostokąt X/Z obecnych drzew, do 256 nowych
intencji, z atomową kontrolą pojemności. [Ścinanie obszaru](../world/CHOP_AREA.md).
Wersja 10 dodaje SET_INTENT_PRIORITY z zakresem −10 do 10. Zmiana dotyczy
trwałego ID i nie przerywa bieżącego właściciela ani pracy.
Wersja 11 dodaje `SET_MARKER_ACTIVE`: ID flagi, jej rewizja geometrii oraz
`active: bool`. Wstrzymuje wydobycie bez zwalniania ekipy; starsze koperty
nie mogą deklarować tego rodzaju. [Pauza kopalni](../ai/TASK_MARKERS.md).
Wersja 12 dodaje `SET_MARKER_LIMIT`: ID i rewizja flagi oraz `limit: int`
0–4096 (0 bez limitu). ASSIGN_MARKER kontroluje miejsca dla nowych członków
przed przerwaniem poprzednich zadań i oczekujących ruchów całej grupy.
Obniżenie limitu zachowuje dotychczasową ekipę i pracę.
Nie zawiera Node, WeakRef ani współrzędnych ekranu. Lista wykonawców jest
kopiowana podczas tworzenia, podobnie jak payload i lista pól budowy.
Obsługiwane rodzaje to MOVE, ASSIGN_MARKER, MINE, BLUEPRINT, BUILD_LINE,
CRAFT, SUMMON, DECONSTRUCT, QUARRY, MARKER_BEGIN, MARKER_MOVE, MARKER_RESIZE,
MARKER_DELETE, MARKER_FINISH, CHOP, REARM oraz pięć nowych rozkazów jednostek
opisanych w [UNIT_ORDERS.md](../ai/UNIT_ORDERS.md). Rozkazy gospodarki i edycji flag mają pustą listę
wykonawców: cywilów dobiera istniejący TaskManager. REARM wskazuje jednego
konkretnego cywila i ID stojaka. Przyciskowe gesty nadal
czekają na fizykę; nie wykonują pracy w obsłudze wejścia.

Wykonawca sprawdza format, zaufanego nadawcę lokalnego, kontekst i epokę,
powtórzenia numeru, dostępność świata, własność całej ekipy i cel. Błędna
własność jednej jednostki odrzuca całą grupę przed przerwaniem którejkolwiek
pracy. Cel ruchu musi być wewnątrz siatki i chodzalny. Flaga musi istnieć,
należeć do nadawcy i mieć rewizję wskazaną w poleceniu.

Kopanie, produkcja i rozbiórka sprawdzają również trwałe ID oraz generację
konstrukcji w docelowej komórce. Ponowne postawienie obiektu w tym samym miejscu unieważnia
stary rozkaz. Teren bez rekordu konstrukcji ma ID i rewizję 0; pusty cel kopania,
nieukończona stacja i rozbiórka naturalnego terenu są odrzucane.

Receptury, koszty i rezerwacje pozostają w istniejących API gospodarki.
BLUEPRINT stawia pojedynczy projekt, BUILD_LINE zachowuje pomijanie niedozwolonych
kandydatów, a QUARRY zwraca ID utworzonej flagi do zaznaczenia w UI. Każdy
wykonany numer jest oznaczony przed wywołaniem API, więc jego ponowienie nie
doda flagi, rytuału, projektu ani zadania rozbiórki.

Po poprawnej walidacji grupa zachowuje dotychczasowe indywidualne wyniki
wyznaczania trasy. Niedostępna droga jednej jednostki nie cofa ruchu pozostałych.
Wynik to liczba przyjętych rozkazów oraz przyczyna odrzucenia. Ponowne wykonanie
tego samego lub starszego numeru po wykonanym poleceniu jest odrzucane; numery
odnoszą się do uporządkowanego lokalnego strumienia gracza.

Kontekst jest losowym tokenem 128-bitowym, niezależnym od RNG mapy. Polecenie
z innego świata nie działa nawet przy takich samych ID. Reset i odczyt zmieniają
epokę. Nierozwiązane gesty oraz strumień poleceń nie są częścią checkpointu.

## ID i fakcje

EntityRegistry nadaje dodatnie, rosnące ID pracownikom, przeciwnikom, flagom,
drzewom, stojakom i Kryształowi.
ID jest niezależne od Godot Object InstanceID. Rejestr przechowuje słabe uchwyty;
usuniętej encji nie można rozwiązać, a jej numer nie trafia ponownie do puli.
Reset zachowuje licznik i odrzuca stare uchwyty. Encja otrzymuje ID przy
konfiguracji, a ponowne wyszukanie po resecie rejestru przydziela nową tożsamość.

Faction ma trwałe wartości: NEUTRAL=0, PLAYER=1, HOSTILE=2. Cywil i rycerz
pozostają rolami tej samej fakcji. Zaznaczanie RTS dopuszcza żywe jednostki gracza
z bieżącego świata. Nadawcy nie uwierzytelnia samo pole w kopercie: obecny adapter
lokalny dostarcza osobno zaufaną fakcję PLAYER. Obsługa zdalnych nadawców wymaga
przyszłego adaptera hosta.

## Zapis i zgodność

Snapshot świata dodaje `entity_identity` (wersja rozszerzenia i `next_id`) oraz
`entity_id`/`faction_id` w rekordach workers, enemies, task_markers, trees, racks
oraz pojedynczym rekordzie crystal. Cały zestaw
jest walidowany przed usuwaniem świata: ID muszą być dodatnie i unikalne także
między typami; licznik musi przekraczać wszystkie zapisane ID. Nieznana fakcja
lub uszkodzony nagłówek odrzuca odczyt.

Odczyt zachowuje ID mimo wymiany obiektów Godot. Licznik nie cofa się poniżej
historii zapisanej w snapshotcie ani historii bieżącego rejestru. Starszy zapis,
bez nagłówka i pól tożsamości, otrzymuje nowe ID oraz domyślne fakcje. Migracja
siatki 64×48×64 nadal działa. Format kontenera SaveManager pozostaje w wersji 1;
rozszerzenie danych jest opcjonalne dla starszych checkpointów. Wersja 2
tożsamości dodaje drzewa; wcześniejsza wersja 1 zachowuje ID aktorów i flag,
a drzewom przydziela nowe ID oraz fakcję NEUTRAL. Wersja 3 dodaje stojaki:
wersje 1/2 zachowują wcześniejsze ID, a stojakom nadają nowe oraz fakcję PLAYER.
Jawna fakcja stojaka z wersji 3 jest odtwarzana; starszy zapis nie dziedziczy
fakcji stojaka pozostałej w ponownie użytym węźle sceny. Wersja 4 dodaje Kryształ:
starsze zapisy nadają mu nowe ID i fakcję PLAYER; v4 przywraca jawne ID i fakcję.
Wersja 5 utrwala ID konkretnego wyposażenia w stojaku i na pracowniku razem
z kluczem definicji. Dawny miecz w stojaku/na żywym rycerzu otrzymuje świeży
numer przy migracji; kolejne odczyty zachowują go. [Model i obieg](../economy/EQUIPMENT_IDENTITY.md).

## ID dropów i zapasów

Każdy drop otrzymuje `resource_id` ze wspólnego licznika EntityRegistry już
przy zamówieniu w DebrisPool. Oczekujące żądanie zachowuje ten numer, mimo że
nie ma jeszcze ciała. Ponowna aktywacja tego samego RigidBody dla innego dropu
otrzymuje nowe ID; zdezaktywowane i pobrane obiekty nie rozwiązują starego ID.
`resolve_resource` wyszukuje bieżący DebrisBlock lub StoredResource; dla
oczekującego dropu zwraca null do czasu aktywacji. Nie jest używane w ticku AI.

Przyjęcie fizycznego gruzu do magazynu przenosi ID na StoredResource, a
wypuszczenie zapasu przenosi je do żądania puli i następnego ciała. Najpierw
wycofywana jest poprzednia reprezentacja. Aktywne, magazynowane i oczekujące
rekordy zapisują ID. Walidacja sprawdza ich zakres i unikalność także względem
aktorów, flag, drzew, stojaków i Kryształu przed skasowaniem obecnego świata.

`resource_id` jest opcjonalnym polem rekordów debris przy nagłówku tożsamości;
rozszerzenie powstało przy nagłówku v4 i pozostaje w v5. Starsze rekordy bez pola dostają nowe ID przy
odczycie.

Odłączenie konstrukcji nadaje ID również składnikom czekającym na fale
zawalenia. `_pending_resource_ids` przechowuje listę numerów na komórkę obok
`_pending_salvage`. Kuźnia ma dwa ID dla dwóch kamieni; dodatkowa komórka
obrysu dużego klocka ma pustą listę. ID istnieją przed zamówieniem ciała z puli.
Fala wycofuje przekazany rekord i przesyła te same numery do puli, zachowując
dotychczasowe położenie i pełny albo standardowy rozmiar bryły.

Snapshot dodaje opcjonalny słownik `pending_resource_ids` przy nagłówku v4.
Walidacja sprawdza powiązanie z pokwitowaniem odzysku, długość listy, typ,
zakres i globalną unikalność ID przed usunięciem świata. Starszy zapis bez
numerów otrzymuje je przy odczycie; uzupełnienie brakujących wpisów zachowuje
już istniejące ID. Powtórny snapshot nie zmienia numerów. Reset czyści kolejkę
tożsamości razem z danymi zawalenia.

Wydobycie i rozbiórka nadają ID każdej należnej sztuce już w `_remove_block`.
Rekord `_deferred_mined` zachowuje je podczas przebudowy kolidera; checkpoint
zapisuje ten sam numer w debris, a gotowy świat przekazuje go do kolejki puli.
Dotyczy to również kilku składników odzyskiwanych z jednego obiektu i dropów
górnika przy fladze. Przed aktywacją kolejka oczekiwania jest wycofywana, aby
callback nie mógł zapisać równocześnie starego rekordu i nowej reprezentacji.

Bariera `flush_chunk_updates` odbiera zakończony wynik BFS bez ponownego
pytania WorkerThreadPool o już zwolnione ID zadania. Zwykły polling i blokująca
bariera korzystają ze wspólnego odbioru wyniku; normalna klatka nadal sprawdza
gotowość bez blokowania.

## ID projektów i budowli

Każdy projekt otrzymuje `construction_id` ze wspólnego licznika EntityRegistry
przy utworzeniu. Wszystkie komórki obrysu wskazują tę samą kotwicę i ten sam
numer. Nieudana płatność zachowuje ID projektu, a udany commit przekazuje je
ukończonej konstrukcji. Konstrukcje tworzone bezpośrednio przez demonstrator
także otrzymują ID. Naturalny teren nie ma rekordu budowli i zwraca 0.

`get_construction_id(cell, blueprint)` wyszukuje ID przez właściciela obrysu.
`resolve_construction(id)` zwraca niezależny snapshot rekordu z kotwicą i etapem,
albo pusty słownik po usunięciu obiektu. To rekord danych bez osobnego Node;
lookup nie jest używany w ticku AI. Węzeł funkcjonalny stojaka ma własne entity_id,
odrębne od construction_id jego prefabrykowanej konstrukcji.

Zapis dodaje opcjonalne `construction_id` w block_states i blueprint_states
przy nagłówku tożsamości v4. Kontrola typu, zakresu i globalnej unikalności
obejmuje także aktorów, dropy, cargo i odzysk oczekujący na zawalenie, zanim
zostanie skasowany bieżący świat. Odczyt zachowuje numery; wcześniejsze rekordy
bez pola dostają nowe ID. Fixture'y zapisów bez nagłówka usuwają nowe pole,
aby nadal przedstawiały rzeczywisty wcześniejszy format.

Anulowanie projektu, usunięcie budowli i odłączenie jej przez zawalenie kończą
tożsamość konstrukcji. Odbudowa w tym samym miejscu dostaje nowy numer.
Odzyskane materiały mają własne resource_id. MINE, CRAFT i DECONSTRUCT adresują
construction_id oraz lokalną generację celu. Reset/odczyt nadal unieważnia
stare polecenia przez kontekst i epokę. Własność/przejęcie budowli wymaga
przyszłych reguł trybu gry; ten przyrost dotyczy tożsamości obiektów.

## ID cargo i dostarczonych składników

WorkerAI przechowuje `carried_resource_id` obok materiału. HAUL i pobranie
składnika do budowy/produkcji odczytują ID przed wycofaniem reprezentacji.
Dostawa magazynowa przekazuje ten numer do StoredResource. Odrzucona dostawa
zachowuje materiał i ID; abort, upadek lub śmierć przekazują je do żądania puli,
także bez wolnego budżetu aktywacji. Powtórny abort pustego cargo nie tworzy
kolejnego dropu. Wyzerowanie materiału automatycznie zeruje ID ładunku.

Snapshot pracownika dodaje opcjonalne `carried_resource_id` tylko przy cargo.
Walidacja sprawdza typ, zakres, obecność materiału i globalną unikalność względem
innych ładunków, dropów i encji przed usunięciem świata. Odczyt zachowuje ID;
starszy zapis cargo bez pola dostaje nowy numer. Rezerwacje i kolejka pracy
nadal nie są odtwarzane: odzyskany ładunek wraca do zwykłej logistyki.

TaskManager zapisuje ID pobranego składnika w pokwitowaniu. Dostawa z jawnym ID
musi wskazywać tę samą sztukę. Dostarczone składniki mają równoległą listę
`delivered_resource_ids`; anulowanie przenosi ich ID na fizyczne zwroty.
Checkpoint zapisuje escrow jako dropy z tymi samymi ID, ponieważ nie wznawia
zadania. Powtarzany snapshot zachowuje numery. Zatwierdzenie receptury kończy
tożsamość zużytych składników; nowe produkty otrzymują własne ID. Starsze
wywołanie dostawy bez argumentu ID korzysta z pokwitowania pobrania.

`resolve_resource` nadal wskazuje tylko fizyczny drop lub wpis magazynu.
Cargo i escrow przechowują ID w swoich właścicielach i nie mają osobnego węzła
zasobu. ID wyposażenia w stojaku/na jednostce pozostają częścią przyszłego
systemu przedmiotów.

## Kryształ i przywołanie

SUMMON wskazuje ID Kryształu oraz jego `lifecycle_id`. Świat sprawdza, czy jest
to aktualny, żywy Kryształ bieżącej sceny, należący do nadawcy, w dokładnie tym
cyklu życia. Reset samego Kryształu unieważnia stary rozkaz nawet przy zachowaniu
węzła i ID; odczyt/reset świata dodatkowo zmienia epokę poleceń. Zapis zachowuje
tożsamość, a cykl życia pozostaje lokalnym tokenem aktualizowanym przy odczycie.

Adapter narzędzia wciąż wykonuje fizyczny raycast Kryształu i dopiero potem
tworzy adresowane polecenie. Zlecenie korzysta z dotychczasowego rytuału:
1 ruda, 3 sekundy pracy cywila. Powtórzenie numeru nie dubluje zadania.
Mechanizm awaryjnego przywołania nie został zmieniony. Przy odczycie starszych
formatów ponownie użyty węzeł Kryształu nie dziedziczy jego poprzedniej fakcji.

## Przezbrojenie

REARM ma dokładnie jedno ID pracownika oraz ID stojaka. Przed rozpoczęciem
pracy świat sprawdza własność, żywą jednostkę, dostępność stojaka i jego fakcję.
Dla budowanego stojaka sprawdza również generację konstrukcji, nawet jeśli
podczas wymiany cegły system prefabów zachował ten sam węzeł. Obcy właściciel,
martwy/usunięty cel lub stary kontekst nie zmieniają pracy ani zapasu.

F zachowuje dotychczasowy wybór pierwszego żywego autonomicznego cywila,
z ograniczeniem do PLAYER. Wskazany stojak albo dostępny stojak z mieczem
jest następnie przekazywany do granicy poleceń. Rozkaz deleguje do istniejących
`request_equip`/`request_rearm`: cywil rezerwuje dostarczony miecz, fizycznie
dochodzi do stojaka i zużywa go dopiero przy zmianie roli. Powtórzenie numeru
nie restartuje rezerwacji, drugi cywil nie może obiecać tego samego miecza,
a przerwanie pozostawia wyposażenie do ponownego przydzielenia. Komunikaty
pustego i niedostępnego stojaka są zachowane.

## Ścinanie

CHOP wskazuje ID drzewa, nie jego komórkę ani uchwyt Godot. Przed dodaniem
pracy świat sprawdza, czy drzewo nadal istnieje, ma podporę, należy do tego
świata i ma fakcję NEUTRAL lub PLAYER. Obca fakcja, usunięte drzewo oraz
powtórzony numer są odrzucane. Kolejne drzewo w tym samym miejscu ma inne ID.

Polecenie tworzy dotychczasowe zadanie CHOP; nie ścina od razu i nie tworzy
dodatkowej ścieżki produkcji. Ukończenie pracy nadal atomowo usuwa drzewo,
zwalnia roszczenia i daje dokładnie trzy fizyczne kłody. Utrata podpory nadal
usuwa drzewo bez łupu. Rejestr sprawdza usunięcie celu podczas rozwiązywania
ID; zbiorcze sprzątanie słabych uchwytów wykonuje co 64 nowe rejestracje,
żeby kolejne drzewa lasu nie wymagały pełnego skanowania rejestru przy każdym
utworzeniu lub powtarzanym wyszukaniu ID.

## Pozostały zakres M0

ID zasobów oraz budowli
pozostają do wydzielenia. Własność fakcji nie zastępuje jeszcze reguł walki ani
relacji dyplomatycznych. Rezerwacje wewnętrznej logistyki nadal używają uchwytów
lokalnych i są odbudowywane po odczycie.

Rozkazy gospodarki obsługują obecną partię jednego gracza: wszystkie jego
konstrukcje i Kryształ są wspólne dla PLAYER. Własność osobnych baz/budowli
różnych fakcji wymaga rozszerzenia rekordów i reguł, zanim powstanie multiplayer.

## Edycja flag

Przesuwanie, suwaki rozmiaru i usuwanie w PlayerController przechodzą przez
polecenia z ID, fakcją i rewizją flagi. Obca flaga nie trafia do edytowalnego
panelu. Przestarzała rewizja, nieistniejący cel i powtórzony numer są odrzucane.
Istniejące reguły normalizacji obszaru, schodów i zwalniania przydziałów pozostają.

MARKER_BEGIN zapisuje kotwicę, rozmiar i rewizję gestu w świecie. MARKER_MOVE
i MARKER_RESIZE aktualizują jego stan. MARKER_FINISH z `restore=false`
zatwierdza obszar, a z `restore=true` przywraca początek gestu. Jeżeli inny
system zmienił rewizję poza tym gestem, anulowanie zachowuje jego nowszą zmianę
i zwalnia blokadę kończenia kopalni; wynik ma przyczynę `conflict`.

Rollback istniejącego gestu jest jedynym wyjątkiem od blokowania poleceń przy
pauzie/ładowaniu. Nadal wymaga bieżącego kontekstu, ID, fakcji i rewizji;
bez aktywnego gestu zwraca `gesture` i niczego nie zmienia. Dzięki temu pauza,
utrata fokusu i rozpoczęcie ładowania zachowują dotychczasowe anulowanie
przeciągania, bez dopuszczenia nowych ruchów lub pracy podczas pauzy.

Snapshot gestu jest przejściowy: reset/odczyt oraz usunięcie flagi go kasują.
Usunięcie także poza adapterem poleceń nie pozostawia martwego wpisu.

## RNG sesji

SessionRng przechowuje seed i dwa niezależne strumienie: wybór nowych losowych
map oraz losowania rozgrywki dostępne przez `simulation_random_int`.
Obecne AI nie korzysta jeszcze z drugiego strumienia. Losowania globalne,
kosmetyczne i token kontekstu poleceń nie przesuwają stanu tych strumieni.
Początkowy seed sesji pochodzi ze stałego `island_seed`, jeśli został ustawiony
przed startem sceny; inaczej powstaje niezależnie z Crypto.

Generowanie synchroniczne i w tle rozwiązuje seed 0 w głównym wątku przez
strumień map, zanim przekaże zlecenie generatorowi. Podanie stałego seeda
zachowuje jego wartość i nie zużywa losowania. Generator terenu i drzew nadal
korzysta z dotychczasowych lokalnych RNG, dzięki czemu reguły stałych map się
nie zmieniają. Reset mapy zachowuje stan sesji i wybiera kolejny losowy seed.

Snapshot dodaje opcjonalny `session_rng`: wersję, seed i oba stany generatorów.
Błędny stan jest odrzucany przed skasowaniem świata. Po odczycie kolejny wynik
jest kontynuacją zapisanej sekwencji. Dla starszego zapisu bez tego rozszerzenia
strumienie są inicjalizowane z `last_island_seed` (lub 1, gdy seed jest zerowy).
Adapter odtwarzania/sieci pozostaje do wdrożenia. Zmiana nie ustanawia
deterministycznej fizyki ani kompletnego systemu multiplayer.

Test akceptacyjny: `tests/game_command_test.gd`; regresja:
[CPU](../../output/m0-command-regression.json), [GPU](../../output/m0-command-gpu.json).
Po zaostrzeniu kontroli formatu powtórzono polecenia, migrację i odzyskiwanie:
[końcowa próba](../../output/m0-command-targeted.json).
[Archiwum raportów i logów](../../output/m0-command-logs.zip) zachowuje 14 przebiegów
11 unikalnych zestawów (598 asercji PASS), w tym wcześniejszy wariant dedykowanej
próby z 26 asercjami oraz finalny z 31. Nie wykonano pełnej regresji projektu
ani benchmarków wydajności.

Testy kolejnego przyrostu: `economy_command_test.gd` i `session_rng_test.gd`.
Raporty: [CPU](../../output/m0-economy-regression.json), [GPU](../../output/m0-economy-gpu.json).
Po inicjalizacji RNG także dla świata poza drzewem powtórzono dwa dedykowane
zestawy: [końcowa próba](../../output/m0-economy-targeted.json).
[Archiwum logów](../../output/m0-economy-logs.zip) obejmuje 17 przebiegów
15 unikalnych zestawów (1734 asercje PASS). Pełnej regresji i benchmarków
nie powtarzano.

Edycja flag: `tests/marker_command_test.gd` oraz
[CPU](../../output/m0-marker-regression.json), [GPU](../../output/m0-marker-gpu.json),
[archiwum prób i logów](../../output/m0-marker-logs.zip).

Ścinanie i ID drzew: `tests/chop_command_test.gd`,
[CPU](../../output/m0-chop-regression.json), [GPU](../../output/m0-chop-gpu.json),
[archiwum prób i logów](../../output/m0-chop-logs.zip).

Przezbrojenie i ID stojaków: `tests/rearm_command_test.gd`,
[CPU](../../output/m0-rearm-regression.json), [GPU](../../output/m0-rearm-gpu.json),
[końcowa akceptacja](../../output/m0-rearm-targeted.json),
[archiwum prób i logów](../../output/m0-rearm-logs.zip).

ID Kryształu i adresowane SUMMON: `tests/crystal_identity_test.gd`,
[CPU](../../output/m0-crystal-regression.json), [GPU](../../output/m0-crystal-gpu.json),
[archiwum prób i logów](../../output/m0-crystal-logs.zip).

ID dropów i zapasów: `tests/resource_identity_test.gd`,
[akceptacja](../../output/m0-resource-targeted.json), [CPU](../../output/m0-resource-regression.json),
[GPU](../../output/m0-resource-gpu.json), [raporty i logi](../../output/m0-resource-logs.zip).

ID cargo i escrow: `tests/cargo_identity_test.gd`,
[akceptacja](../../output/m0-cargo-targeted.json), [CPU](../../output/m0-cargo-regression.json),
[GPU](../../output/m0-cargo-gpu.json), [raporty i logi](../../output/m0-cargo-logs.zip).

ID wydobycia czekającego na kolider: `tests/deferred_resource_identity_test.gd`,
[akceptacja](../../output/m0-deferred-targeted.json), [CPU](../../output/m0-deferred-regression.json),
[końcowy pracownik CPU](../../output/m0-deferred-marker-cpu.json), [GPU](../../output/m0-deferred-gpu.json),
[końcowe zestawienie](../../output/m0-deferred-verified.json), [raporty i logi](../../output/m0-deferred-logs.zip).
Pierwszy raport CPU zachowuje nieudaną próbę fixture pracownika; końcowy
dedykowany przebieg po przygotowaniu koliderów przed startem aktora jest PASS.

ID odzysku oczekującego na fale: `tests/collapse_resource_identity_test.gd`,
[akceptacja](../../output/m0-collapse-targeted.json), [CPU](../../output/m0-collapse-regression.json),
[GPU](../../output/m0-collapse-gpu.json), [raporty i logi](../../output/m0-collapse-logs.zip).

ID projektów i budowli: `tests/construction_identity_test.gd`,
[akceptacja](../../output/m0-construction-targeted.json), [CPU](../../output/m0-construction-regression.json),
[GPU](../../output/m0-construction-gpu.json), [raporty i logi](../../output/m0-construction-logs.zip).

## Rozszerzenia stref pracy — wersje 13–15

SET_MARKER_FILTER (v13) adresuje własną flagę przez ID i rewizję oraz maskę
0–15 dla ziemi/kamienia/rudy/innych bloków. Rozpoczęta praca kończy się;
filtr wybiera nowe cele. FORESTRY_AREA (v14) tworzy trwałą poziomą strefę drzew
z dwoma końcami prostokąta. CLEANUP_AREA (v15) tworzy taki obszar dla luźnych
zasobów, z pięcioma bitami filtru 0–31. Starsze koperty nie obsługują nowych
operacji ani rozszerzonej maski. Kopalnia nadal odrzuca bity poza 0–15.

Tworzenie ogólnej strefy sprawdza granice świata, pojemność flag i możliwość
nadania ID przed zmianą. Polecenia flag zachowują kontrolę pauzy, własności,
rewizji i powtórzeń. Pauza/limit zachowują przypisane ekipy; puste strefy
ścinania i zbierania pozostają. Filtr nie usuwa ani nie tworzy zasobów.
Przydział pracownika i rezerwacja konkretnego pnia/ciała nadal należą do
symulacji. Otwieranie Edytuj jest lokalną zmianą inspektora.

[Reguły i odbiór](../ai/TASK_MARKERS.md),
[filtry](../../output/m3-marker-filter-acceptance.json),
[ścinanie](../../output/m3-forestry-acceptance.json),
[zbieranie](../../output/m3-cleanup-acceptance.json).

TUNNEL_AREA (v16) przyjmuje end i height >= 2. Dolny początek wyznacza podłogę, a wysokość górną kotwicę. Preflight sprawdza cały obszar; stare koperty nie przyjmują tej operacji. [Reguły tuneli](../world/TUNNELS.md).

BUILD_DESIGN (v17) przyjmuje entries: cell (względne Vector3i), block (ID
definicji), rotation (0–3). Do 512 prefabów / 4096 komórek. Cel i rewizja
koperty są zerowe, a cell koperty jest miejscem ustawienia. Preflight sprawdza
całe obrysy i zakorzenienie podpór przed atomowym utworzeniem grupy. Stare
wersje nie przyjmują operacji; replay nie duplikuje planów. Koszt jest
rezerwowany przez zwykłe zadania BUILD, nie przez samą kopertę.
[Biblioteka i odbiór](../world/BLUEPRINT_LIBRARY.md).

CANCEL_BLUEPRINTS / UNDO_PLANNING / REDO_PLANNING (v18) zmieniają sesyjne planowanie. Anulowanie adresuje listę dokładnych ID konstrukcji; cofanie/ponawianie mają puste payload. Preflight chroni zastępcze i ukończone prefaby oraz zależne podpory. [Reguły i odbiór](../world/BLUEPRINT_HISTORY.md).

MOVE_BLUEPRINTS (v19) ma cell miejsca docelowego, targets z dokładnymi ID planów i rotation 0–3. Typy i obrysy pochodzą ze źródeł świata. Walidacja usuwa źródła tylko w wirtualnym podglądzie, a commit wymienia cały układ i odtwarza zadania z nowymi ID. [Przenoszenie i odbiór](../world/BLUEPRINT_MOVE.md).

SET_MARKER_STAFFING (v20, 38) ustawia docelową automatyczną ekipę count 0–4096 oraz priority −10–10. Adresuje własną flagę przez target_id i target_revision; cell=ZERO, actors=[] i dokładnie dwa pola payload. Wyższy priorytet dotyczy nowych wolnych cywilów; nie przerywa bieżącej pracy. [Reguły i odbiór](../ai/MARKER_STAFFING.md).

SET_GATE_OPEN (v21, 39) adresuje ukończoną bramę przez cell, konstrukcyjne target_id i target_revision. Payload ma dokładnie open: bool, actors=[]. Odtwarzanie rozkazu podlega deduplikacji i epoch; occupied odrzuca kolizję przy zamykaniu. [Profile i odbiór](../world/GATES.md).

Warstwy, ściany i obwody korzystają z istniejącego BUILD_DESIGN: wyznaczają ograniczoną siatkę całych prefabów i zatwierdzają pełną grupę. Nie dodano nowej koperty. [Reguły kształtów](../world/BUILD_SHAPES.md).
