# Powtarzalna regresja Blockhold

Uruchom z katalogu projektu w PowerShell, po imporcie zasobów w Godot.
Jeżeli Godot nie jest w PATH, zastąp `godot` pełną ścieżką do programu.

```powershell
./tests/run_regression.ps1 -Godot godot -Group headless
./tests/run_regression.ps1 -Godot godot -Group gpu -Report output/regression-gpu.json
./tests/run_regression.ps1 -Godot godot -Group long -TimeoutSeconds 1200 -Report output/regression-long.json
```

Próba wybranych zestawów:

```powershell
./tests/run_regression.ps1 -Godot godot -Test forge_worker_test.gd,summon_crystal_test.gd,summon_ui_test.gd,threat_poc_test.gd -Report output/regression-targeted.json
```

`-Group all` obejmuje także GPU i długie benchmarki. `-Test` wybiera konkretne
pliki niezależnie od grupy. Zestawy wymagające GPU zawsze uruchamiają renderowanie;
`-Group gpu -Test summon_ui_test.gd` wymusza dodatkową próbę UI na GPU.

Aktualnie jest 204 zestawów: 168 headless, 34 GPU i 2 długie benchmarki.
M4 dodaje `multistorey_build_*`: budowę schodów i pięciopoziomowej wieży,
Save/Load w trakcie, zachowanie tożsamości i płatności, rzeczywiste wejście
na górny poziom oraz zejście po zakończeniu, także na GPU.
M4 dodaje `build_shapes_*`: całe warstwy/ściany/obwody, limit generowania,
grupowe undo, rzeczywistą budowę, bezpieczny powrót oraz przyciski i 720p.
M4 dodaje `blueprint_move_*`: nakładanie z własnym źródłem, cztery kierunki,
undo/redo relokacji, refund podczas budowy, ponowna budowa i realne gesty.
M4 dodaje także `blueprint_history_*`: grupowe cofanie/ponawianie, zależne
podpory, ochronę ID, rzeczywiste refundy escrow/ładunku, checkpoint i skróty.
M4 dodaje `blueprint_library_test.gd`, `blueprint_library_physics_test.gd`
i `blueprint_library_input_test.gd`: wersjonowana biblioteka, całe obroty,
atomowe planowanie grupy, rzeczywista budowa i materiały, gesty oraz 720p.
M3 dodaje trzy zestawy `marker_filter_*` (filtry bloków, fizyczne wydobycie,
checkboxy i zapis), trzy `forestry_zone_*` (trwały obszar drzew, transport,
pooling, checkpoint i realny Alt/PPM/LPM) oraz trzy `cleanup_zone_*`
(filtry towarów, wspólne rezerwacje, fizyczna dostawa, pełny magazyn,
popup, zapis i 720p). M2 dodaje `marker_navigation_wait_test.gd`
i `marker_navigation_wait_physics_test.gd`: trzy typy flag, ten sam podrozkaz,
przeliczany graf, rzeczywisty stopień, czas pracy, niesiony materiał, pełne stosy
oraz usunięcie flagi podczas oczekiwania. Próbę fizyki można wykonać także na GPU.

Raport zapisuje SHA256 plików projektu, skryptów, scen, danych i testów z początku
przebiegu. Końcowe `source_changed` i `source_changed_files` wskazują edycje
w trakcie testów; w raporcie nieukończonego przebiegu stan jest `null`.
Nie łącz porównań wydajności z równoległych procesów w jeden benchmark FPS.
M3 dodaje `marker_worker_limit_test.gd`, `marker_worker_limit_physics_test.gd`
i GPU `marker_worker_limit_input_test.gd`: przydziały grupowe, zachowanie
rozpoczętej pracy/ruchów, legacy, plik ZSTD, dwa fizyczne dropy oraz szybkie
kliknięcie strzałki przed krokiem fizyki. Native sprawdzany także na GPU.
M3 dodaje `marker_activity_test.gd`, `marker_activity_physics_test.gd` oraz
GPU `marker_activity_input_test.gd`: własność/replay, zgodność zapisu,
zamrożenie pracy i animacji, oczekujące potwierdzenie, pojedynczy fizyczny drop,
rzeczywiste przyciski oraz układ kart 720p. Fizyka sprawdzana jest także na GPU.
M11 dodaje `save_slots_test.gd` i GPU `save_slots_input_test.gd`: niezależne
pliki, preferencje, timer, błędy zapisu oraz rzeczywiste menu 720p.
M3 dodaje GPU `manual_queue_input_test.gd`: trzy rodzaje intencji, pauza,
usuwanie, priorytet, checkpoint, stronicowanie i brak skutków samego odczytu.
M3 dodaje `intent_priority_test.gd` i `intent_priority_physics_test.gd`:
sortowanie, zakres/zapis, brak przerwania i rzeczywisty wybór dalszego drzewa.
Próba fizyki jest także uruchamiana na GPU; strzałkę pola sprawdza
`chop_area_input_test.gd`, a dziedziczenie — test zależności produkcji.
M3 dodaje `chop_area_test.gd`, `chop_area_physics_test.gd` i GPU
`chop_area_input_test.gd`: obszar, własność, atomowa pojemność, ID,
pauza/odczyt, prawdziwe sześć kłód oraz Alt/drag i panel zleceń.
M2 dodaje `selection_groups_test.gd` i GPU `selection_groups_input_test.gd`:
własność/ID/grupy 1–9, klasy, zapis, prawdziwe Ctrl/Shift, fokus tekstu i 720p.
M2 dodaje `worker_traffic_test.gd`, `worker_traffic_physics_test.gd`,
`worker_traffic_stairs_physics_test.gd` i `worker_traffic_haul_physics_test.gd`:
odstępy, przeciwległy ruch, ustąpienie, Stop, schody/odczyt oraz prawdziwa
dostawa przy zajętym dojściu. Mijanie i schody są też sprawdzane na GPU.
M2 dodaje `group_destinations_test.gd`, `group_destinations_physics_test.gd`,
`group_navigation_wait_test.gd` i `group_navigation_wait_physics_test.gd`:
różne cele, preflight, pojedyncza brama, odczyt marszu, porcjowany graf,
odroczone cele i ich anulowanie. Obie próby fizyki można wykonać na GPU.
M3 dodaje `equipment_catalog_test.gd`, `equipment_identity_test.gd`
i `equipment_identity_physics_test.gd`: definicje, migracja, unikalność,
prawdziwy obieg tego samego miecza i odczyt dropu po śmierci. Próbę obiegu
można wykonać także na GPU. Test pliku sprawdza konkretne ID w stojaku i na rycerzu.
Końcowe próby M3 dodają `production_policy_pause_physics_test.gd`
(pauza rzeczywistej pracy Kuźni, odczyt, wznowienie, wyłączenie i te same ID),
`production_queue_hints_test.gd` (powody oczekiwania bez planowania/rezerwacji)
oraz `economy_rules_file_test.gd` (wspólny plik kolejki, polityki i filtru,
menu pauzy oraz odmowa zastąpienia poprawnego pliku błędnym snapshotem).
M3 dodaje `stockpile_filter_test.gd`, `stockpile_filter_physics_test.gd`
i GPU `stockpile_filter_input_test.gd`: rodzaj/limit, zachowanie towaru,
zajęty checkpoint, starszy zapis, odrzucenie błędnego ID i faktyczne
przekierowanie niesionego zasobu po zmianie filtru.
M3 dodaje `production_policy_test.gd`, `production_policy_physics_test.gd`
i GPU `production_policy_input_test.gd`: cele zapasu, ograniczony tryb ciągły,
zapis częściowej pracy, starszy snapshot, rzeczywiste zużycie i wznowienie,
sterowanie polityką oraz ochrona ID stanowiska.
M3 dodaje `craft_batches_test.gd`, `craft_batches_physics_test.gd` i GPU
`craft_batches_input_test.gd` oraz `production_queue_test.gd`,
`production_queue_physics_test.gd`, `production_dependency_pause_test.gd`
i GPU `production_queue_input_test.gd`. Obejmują partie/ID/koszt, częściową pracę,
checkpoint, pauzę/zwrot/wznowienie/anulowanie, cudze obietnice oraz przyciski
i paginację. Wartości kosztów/czasów istniejących receptur pozostają identyczne.
BH-007 dodaje `economy_catalog_test.gd` (definicje, zgodność, ilości i kopie)
oraz `economy_migration_test.gd` (pięć stosów, dwa oczekujące aliasy,
klucze/ID/rachunki i atomowe odrzucenie wadliwego katalogu).
BH-006 dodaje `first_game_help_test.gd` (stan jednostek, grupy, brak mutacji
i obserwacje poradnika) oraz GPU `first_game_help_input_test.gd`
(prawdziwe przyciski, ochrona wejścia i układ paneli przy 800/720 pikselach).
Kontynuacja BH-006 dodaje `work_diagnostics_test.gd` (konkretne braki i ich
usunięcie), `work_diagnostics_physics_test.gd` (wznowienie produkcji i transportu),
GPU `work_diagnostics_input_test.gd` (długi opis, podpowiedź i odblokowanie),
`tutorial_progress_test.gd` (cele, odczyt, migracja, atomowa walidacja) oraz
`first_party_physics_test.gd` (pełny start z jednym cywilem bez gotowych dóbr).
Ostatni zestaw można także uruchomić na GPU; trwa około trzech minut w arenie
kontrolnej i korzysta z rzeczywistej fizyki, checkpointu oraz rozkazów gracza.
M0 dodaje akceptację trybu deweloperskiego, poleceń/ID, gospodarki przez
GameCommand, edycji flag, ścinania/ID drzew, przezbrojenia/ID stojaków,
ID Kryształu/adresowanego przywołania, RNG sesji oraz ID dropów/zapasów/kolejki puli,
cargo, dostarczonych składników, wydobycia czekającego na kolider oraz odzysku
oczekującego na fale zawalenia, ID projektów/budowli oraz walidację rejestru parametrów.
Testy trybu deweloperskiego, przezbrojenia, ID zasobów, cargo, budowli i pracownika flagi
można też uruchomić na GPU. M1 dodaje `game_session_test.gd`: wybór trybu,
zegary, plik zapisu, automatyczne zagrożenie, porażka i restart; ten sam zestaw
na GPU eksportuje menu oraz HUD Sandbox/Invasion.
`wave_director_test.gd` sprawdza wszystkie fazy, brak wejścia, powtórzone sygnały
i format danych. `invasion_waves_test.gd` przechodzi przez realne encje,
zapis podczas ataku/przerwy, wynik i migrację BH-002; GPU eksportuje oba wyniki.
M2 dodaje `task_intent_test.gd` (kolejka/ID/walidacja/priorytet/limit),
`task_intent_physics_test.gd` (zapis podczas dostawy/produkcji i bilans składników)
oraz `task_intent_actions_test.gd` (częściowe ścinanie/przyzwanie po odczycie).
Próbę produkcji można też uruchomić na GPU. BH-005 dodaje `unit_order_test.gd`
(format/własność/zapis), `unit_order_physics_test.gd` (płatny obieg wyposażenia,
Stop, obrona/atak/atakowanie w drodze i odczyt celu) oraz GPU
`unit_order_input_test.gd` (przyciski/PPM, selekcja, rezerwacja i pauza).
Grupa GPU obejmuje ikony, teren, stosy, budowanie liniowe, spiralę, flagi,
selekcję, karty zadań i rozbiórkę. Przypisanie nowych testów wymagających
renderowania trzeba dopisać do `$gpuTests`; nie uruchamiać ich jako testów headless.

Każdy zestaw ma osobny APPDATA/LOCALAPPDATA w `.godot/regression/<przebieg>/`;
nie używa zapisów gracza. GPU może odświeżyć demonstracyjne obrazy w `output/`,
a testy metryk zapisują własne raporty. Zmiany tych artefaktów należy osobno
przejrzeć. Przebieg BH-000 zachowuje wcześniejsze obrazy demonstracyjne.

Domyślny limit wynosi 900 sekund na zestaw (zapas względem zmierzonych 578 sekund
testu chunków podczas równoległej regresji). Pierwszy przebieg BH-000 z limitem
180 sekund ujawnił, że rozbudowane testy chunków/16 seedów większego świata
wymagają osobnej diagnozy. Limit dotyczy czasu ściennego procesu, nie czasu
symulacji. Zestawy z długim przygotowaniem raportują sekcje/seedy w `engine.log`.
Benchmarki można uruchomić z własnym, jawnym limitem.

PASS wymaga kodu wyjścia 0, znacznika PASS, braku FAIL i błędów skryptu/kompilacji.
Crash, timeout lub brak końcowego znacznika oznacza FAIL. Raport JSON jest
odświeżany po każdym zestawie; zawiera wersję silnika, commit, zmiany katalogu
roboczego, sumę kontrolną testu, czas, kod wyjścia, timeout, renderer i logi.
`engine.log` jest dostępny również podczas trwającego testu. Komunikaty systemowego
magazynu certyfikatów i celowe testy negatywne pozostają w logach; nie wolno ich
mylić z błędami GDScript.

To regresja kontraktów projektu. Czasy testów i syntetyczne metryki nie są FPS
pełnej partii. Długi playtest, eksport i dwa fizyczne komputery pozostają
odrębnymi warunkami odbioru z PLAN_CASTLE_STORY.md.

## BH-000 — przyczyny zmian

| Test | Przyczyna | Zachowany kontrakt |
|---|---|---|
| forge_worker_test | `Worker.new()` tworzył agenta bez kolidera sceny. Zastąpiono go instancją worker.tscn; przerwanie drogi przezbrojenia i marsz następcy używają rzeczywistych klatek fizyki. | Utrata drogi nie zużywa miecza; rezerwacja zostaje zwolniona, drugi cywil dochodzi do stojaka i zużywa jedną sztukę. Wszystkie 75 asercji pozostają. |
| summon_crystal_test | Nowo przywołani cywile byli ręcznie krokowani z aktywnym harmonogramem pollingu zależnym od niepostępującej klatki silnika. Wyłączono automatyczny processing w tym ręcznym fixture. | Dwa przywołane cywile dostają osobne zadania; śmierć kryształu przerywa pracę wszystkich. Autonomiczny przydział i transport nadal sprawdza population_physics_test. |
| summon_ui_test | Pełny gest kolejkuje naciśnięcie i puszczenie, więc fixture oczekuje dwóch zdarzeń. | Przed tickiem nie powstaje zlecenie; po ticku powstaje dokładnie jeden płatny rytuał; późniejsze ticki nie powtarzają gestu. |
| threat_poc_test | Ręczne AI z delta 0.05 s nie odpowiadało krokowi silnika stosowanemu przez move_and_slide. Dojście zastąpiono oczekiwaniem na fizyczny warunek końca z limitem 600 klatek. | Agent dochodzi do kryształu, nadal panikuje przy żywym wrogu, nie przejmuje pracy i nie duplikuje cargo. Dodano sprawdzenie maksymalnego przemieszczenia wynikającego z prędkości i rzeczywistych klatek. |
| rts_camera_test | Po dodaniu generowania w tle test wysyłał F przed gotowością świata; gra prawidłowo blokowała wtedy rozkazy. Fixture używa stałego seeda i czeka na zakończenie ładowania. | Wszystkie 73 asercje kamery i skrótów pozostają, w tym E nie przezbraja i F zachowuje działanie w gotowej partii. |
| settings_ui_test | Restart w większym świecie ma fazę LOADING utrzymującą pauzę; dwa process_frame nie oznaczają gotowości. Fixture czeka na nową scenę i zakończenie generowania, a watchdog dwóch pełnych wysp zwiększono z 45 do 180 sekund. | Restart usuwa starą rundę i panel, zachowuje ustawienia grafiki, tworzy osobny Environment i zwalnia pauzę po gotowości; wszystkie pozostałe kontrole UI/zapisów pozostają. |
| voxel_poc_test | Asercja snu stosu nie przechodziła także po 30 sekundach w próbach diagnostycznych. Wymuszanie snu pojedynczych brył przez DebrisBlock przeszkadzało w naturalnej stabilizacji kontaktujących się elementów. Usunięto ten mechanizm; sen wyznacza Jolt, a Kill-Z i logistyczne zgłaszanie HAUL pozostają. | Zachowano pierwotne 10 sekund i wszystkie 177 asercji: 35 brył, spadanie, kontakt z podłogą, sen wszystkich i przebudzenie impulsem. Dodano diagnozę nieuśpionych brył; test nie ustawia prędkości, sleeping ani freeze. |

Poza poprawkami fixture'ów BH-000 usuwa faktyczny problem usypiania gruzu.
Powtórna walidacja obejmuje fizyczną logistykę, produkcję, populację, zapis,
pule, magazyny i odzyskanie ruchu po zawaleniu. Katalog i koszty pozostają bez zmian.
Status pełnej regresji jest odnotowywany w PLAN_CASTLE_STORY.md wraz z raportem.

Raport etapu i jego logi można zebrać przez:

./tests/consolidate_stage.ps1 -Prefix m4-shapes -Stage 'M4 kształty budowania'

Konsolidator wybiera najnowszy zakończony przebieg dla zestawu i renderera według run_id, zachowując pierwotne błędy. Nie sortuje prób według daty zapisu pliku: starszy timeout może skończyć się po udanej ponownej próbie. Pomija niezakończone przebiegi; archiwum zawiera pełne zamknięte logi.
