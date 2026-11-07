# Powtarzalna regresja Blockhold

Uruchom z katalogu projektu w PowerShell, po imporcie zasobów w Godot.
Jeżeli Godot nie jest w PATH, zastąp `godot` pełną ścieżką do programu.

```powershell
./tests/run_regression.ps1 -Godot godot -Group headless
./tests/run_regression.ps1 -Godot godot -Group gpu -Report output/regression-gpu.json
./tests/run_regression.ps1 -Godot godot -Group long -TimeoutSeconds 3600 -Report output/regression-long.json
```

Próba wybranych zestawów:

```powershell
./tests/run_regression.ps1 -Godot godot -Test forge_worker_test.gd,summon_crystal_test.gd,summon_ui_test.gd,threat_poc_test.gd -Report output/regression-targeted.json
```

`-Group all` obejmuje także GPU i długie benchmarki. `-Test` wybiera konkretne
pliki niezależnie od grupy. Zestawy wymagające GPU zawsze uruchamiają renderowanie;
`-Group gpu -Test summon_ui_test.gd` wymusza dodatkową próbę UI na GPU.

Aktualny inwentarz637 obejmuje448 zestawów:314 headless,129 GPU i5 długich. Standardowa macierz bez długich obejmuje443 zestawy. Jest to inwentarz, nie wynik PASS; pełny historyczny628/441 działa osobno. Szczegóły: output/reset33-current637-native-inventory.json.
M5 dodaje `combat_prefab_geometry_*`: opłacone wyposażenie, zwykły marsz,
Atak po ID, rzeczywiste ciosy przez otwartą bramę, cztery obroty, HP po
checkpointcie, przesunięcie świata oraz dokładne przeszkody słupka/belki.
M3 dodaje `economy_dependency_extension*` i `material_balance_*`: rzeczywiste
wejścia z rozszerzonych magazynów, automatyczne zależności, escrow, produkty
w puli, checkpointy i pojedynczą nadwyżkę oraz niezmieniający pracy widok
potrzeb, rezerwacji, zapasu i zamówionych wyników; 720p i 29 rodzajów.
M4 dodaje `required_support_*`: obowiązkowe styki podpór, cztery obroty,
zależności biblioteki, cykle, snapshot wątku, rzeczywistą budowę i marsz,
utratę podłogi po cięciu fundamentu oraz pojedynczy odzysk po Save/Load.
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


### M8 — konfiguracja sześciu klawiszy kamery, po resecie 15.10.2026

Reset potwierdzono: użycie 97% → 0%, nowy primary.resetsAt 1792083072.
Wznowiono ten sam projekt i zachowano wcześniejszą pracę. Opcje pozwalają
zmienić fizyczne litery sześciu kierunków kamery, anulować wybór Esc oraz
przywrócić WASD/QE. Konflikty i zarezerwowane R są odrzucane; strzałki
pozostają alternatywą. Dopiero udany zapis zmienia własne akcje InputMap.
Stare cfg otrzymują wartości domyślne, a błąd zapisu zachowuje sterowanie.

Akceptacja: 8 profili PASS, 0 FAIL. Nowe testy: 44 kontrole CPU / 46 GPU;
menu prawdziwej partii: po 56 CPU/GPU, także pierwszeństwo Esc podczas
przechwytywania klawisza w pauzie. Obraz GPU sprawdzono wizualnie. Pierwotne
niepowodzenia zachowano; testy synchronizują teraz bufor wejścia i używają
logicznych współrzędnych GUI. Katalog: 245 zestawów (190 CPU, 53 GPU, 2 długie).
To regresja etapu; nie ukończono całego planu ani pełnego mapowania skrótów.
[Opis](../ui/CAMERA_KEYBINDINGS.md), [wyniki](../../output/m8-camera-keys-acceptance.json).


### M8 — skala interfejsu i dopasowanie HUD, 15.10.2026

Dodano trwałą skalę 75/100/125/150% w istniejących Opcjach, ze szkicem,
Powrotem, transakcyjnym Zastosuj, zgodnością cfg v1 i ochroną przy błędzie
zapisu. Skala zmienia logiczne płótno, zachowując fizyczny obraz GPU i widok
kamery. Szeroki pasek przechodzi w trzy kolumny, kategorie i poradnik można
przewijać, a katalog oraz minimapa kończą się nad kartami. Poradnik i katalog
w kompaktowym układzie współdzielą miejsce z minimapą. Status skraca tekst,
ale pokazuje jego aktualną całość pod kursorem i blokuje wejście świata.
Podpowiedź kamery uwzględnia skonfigurowane klawisze bez wymogu resize.

Akceptacja: 14 profili PASS, 0 FAIL. Nowa skala: 35 kontroli CPU, 54 GPU,
wszystkie skale w dwóch rozmiarach oraz realna partia i kliknięcie minimapy.
Dodatkowe GPU obejmuje narzędzia, budowanie, zaznaczenie, karty, minimapę i
poradnik; CPU również wcześniejsze opcje i nawigację poradnika. Pierwotne
usterki układu i fixture zachowano w raportach. Ostateczny obraz GPU
sprawdzono wizualnie. Katalog: 247 zestawów (191 CPU, 54 GPU, 2 długie).
Nie oznacza to jeszcze pełnej regresji katalogu ani ukończenia całego planu.
[Opis](../ui/UI_SCALE_SETTINGS.md), [wyniki](../../output/m8-ui-scale-acceptance.json).


### M0 — statyczna ilość włókien i znaczenie Work, 15.10.2026

Podczas pełnej regresji Godota rozwinięto niezależne narzędzia referencyjne
Python. Potwierdzono PlantData typ 1, prognozę 2 i fizyczny spawn 2 RawFiber
z PlantRegistry. Znaczenie qte zweryfikowano w metadanych parametrów fabryki.
Recipe.WorkOn odejmuje 1 jednostkę pracy na wywołanie; Work=10 nie zostało
przeliczone na sekundy. Czasy zbioru, cyklu pracy i odrastania pozostają null.
Główne zasoby i receptury projektu pozostają na wcześniej zweryfikowanym
katalogu; nowe dane nie uzasadniają wymyślania brakującego czasu.

Nowy ścisły czytnik uruchomiono na istniejącej DLL, bez uruchamiania kodu
gry i bez kopiowania jej zasobów. Łącznie 15 testów parserów PASS (6+9),
niezależnie od 247 zestawów Godota. Trwająca pełna regresja ma zamrożone
GDScript, sceny, dane gry i testy Godota; powyższe narzędzia nie zmieniają
ich wejścia. [Opis](../reference/REFERENCE_HARVEST_WORK.md),
[dane](../../output/m0-installed-plant-work.json),
[testy](../../output/m0-reference-work-tests.json).


### M0 — 31 receptur, sześć zestawów i osiem stacji, 15.10.2026

Rozszerzono powtarzalny statyczny odczyt katalogu z dwóch receptur krosna
na 31 jawnych RecipeMaker. Metadane MapRecipes potwierdziły sześć zestawów
jako listy osobnych receptur. Odczyt dosłownych menu Lua potwierdził osiem
stacji i kolejność produktów, bez wykonywania Lua. Koszty i Work/Heat
pozostają w ich oryginalnych jednostkach; czas sekundowy nadal jest null.
Testy parserów: 27 PASS. Wszystkie czytniki sprawdzono na rzeczywistej
instalacji; raporty mają hashe i lokalizatory.

Ujawniono konkretne otwarte różnice demonstratora M3: Planks daje w referencji
3 jednostki, Sword wymaga 2 Iron po rafinacji, a piec używa Heat przy Work=0.
Nie zmieniano znaczenia istniejących zamówień ani zasobów na czas pełnej
regresji. Pełne jednostki, migracja, rafinacja i zestawy wymagają osobnego
wdrożenia. Odczyt danych nie jest ukończeniem całego M0 ani M3.
[Pełna tabela i ograniczenia](../reference/REFERENCE_DIRECT_CATALOG.md),
[receptury](../../output/m0-installed-direct-recipes.json),
[zestawy/menu](../../output/m0-installed-recipe-bundles.json),
[testy](../../output/m0-reference-catalog-tests.json).


### M0 — presety Invasion i Conquest, 15.10.2026

Dodano ścisły odczyt dosłownych sv_Settings i budżetów postaci z dwóch
trybów oraz 18 presetów JSON (8 Invasion, 10 Conquest). Raport rozróżnia
bazę i nadpisania, bez twierdzenia o aktywnym presecie runtime. Normal
Invasion ma waveDuration 600 i bonus 300; Conquest Normal ma interwały
900/300 oraz bonus 0. Koszty najazdu przeciwników różnią się między trybami
(np. Minitron 3 i 1.5); nie utożsamiono ich z HP ani obrażeniami.

Testy wszystkich czytników: 35 PASS. Zweryfikowano odczyt rzeczywistej
instalacji, końcowe przecinki poza napisami, duplikaty, typy i odmowę
interpretacji dynamicznego Lua. Tryby demonstratora nie otrzymały jeszcze
nowych reguł; integracja profili i Conquest pozostaje otwarta.
[Opis i tabela](../reference/REFERENCE_MODE_PRESETS.md),
[dane](../../output/m0-installed-mode-presets.json),
[testy](../../output/m0-reference-mode-tests.json).


### M0 — pięć prefabów postaci, 15.10.2026

Dodano powtarzalny odczyt wartości zapisanych w prefabach Bricktron,
Biftron, Minitron, Corruptron i Magitron: HP/stamina, regeneracja,
parametry locomotion i surowy cooldown profesji. Fabryki i komponenty
mają jednoznaczne lokalizatory, hashe źródeł i weryfikowane rozmiary danych.
Odtworzono schemat z metadanych, bez uruchamiania gry. Wykrytą rozbieżność
wyrównania nagłówka odrzucono; poprawny odczyt musi zgadzać się niezależnie
w czterech polach i konsumować wszystkie bajty komponentu.

Serialized _maxHP: 350 / 2400 / 250 / 500 / 2400. Nie jest to deklaracja
HP po inicjalizacji, ekwipunku i poziomach. Wspólnego _hp=3 nie uznano za
startowe HP, a cooldownu 75/200 za sekundy. Runtime pozostaje do pomiaru.
Wszystkie czytniki referencji: 42 testy PASS, rzeczywisty odczyt pięciu
prefabów PASS. Nie zmieniono statystyk obecnych postaci projektu.
[Opis](../reference/REFERENCE_CHARACTER_PREFABS.md),
[dane](../../output/m0-installed-character-prefabs.json),
[testy](../../output/m0-reference-character-tests.json).


### M0 — osiem szablonów wyposażenia, 15.10.2026

Dodano powtarzalny odczyt miecza, tarczy, hełmu rycerza, łuku, kuszy i
trzech szablonów broni przeciwników. Dopasowano właściwe uchwyty Prop i
zachowano surowe pola zasięgu, siły, amunicji oraz lokalizatory. Nie uznano
Power za obrażenia ani obecności komponentu ProjectileWeapon za aktywny
atak danej klasy. Efektywne obrażenia i dostępność runtime pozostają null.

Wspólny odczyt schematu komponentu sprawdza nagłówek niezależnie i wymaga
pełnej długości danych. Zakończono odczyt rzeczywistej instalacji: osiem
szablonów i powtórnie pięć postaci. Czytniki: 50 testów PASS. Ostateczne
statystyki walki i semantyka fabryk pozostają otwartymi danymi M0/M5.
[Opis](../reference/REFERENCE_GEAR_PREFABS.md), [dane](../../output/m0-installed-gear-prefabs.json),
[testy](../../output/m0-reference-gear-tests.json).


### Pełna regresja CPU/GPU po wznowieniu 15.10.2026

Zakończono 191 zestawów headless i 54 GPU: 245 profili PASS, 0 FAIL.
Oba kompletne przebiegi mają source_changed=false. Profile użytkownika
były izolowane; dwa osobne długie benchmarki nie były uruchamiane ponownie.
Czytniki referencji przeszły niezależnie końcowe 52 testy Python. Work
oczekuje na zdarzenie animacji, a guard 2000 ms nie jest czasem receptury;
raport pozostawia czas null. [Pełna akceptacja](../../output/resume-2026-10-15-reset2-acceptance.json),
[testy czytników](../../output/m0-reference-final-tests.json).

### M3 — receptury do 64 składników i fizyczny odbiór 42 ID

Po spójnym zakończeniu powyższej regresji zwiększono granicę wejść receptur
z 16 do 64, ponieważ rzeczywiste definicje referencji wymagają m.in. 42.
Wynik nadal ma granicę 16; historyczne receptury, koszty budowy i znaczenie
zapisów pozostają zachowane. Fixture używa 40 włókien, deski i rudy;
jego 0.75 s jest syntetyczne, nie zmierzone w referencji.

Cywil fizycznie dostarczył składniki, Save po co najmniej 17 dostawach
zachował wszystkie 42 ID pojedynczo, a Load pozwolił ukończyć i zmagazynować
jeden właściwy produkt bez kopii, ładunku i rezerwacji. Akceptacja celowana:
10 profili PASS, 0 FAIL; 18 kontroli CPU, 19 GPU. Katalog: 249 zestawów
(192 CPU, 55 GPU, 2 długie). Nie jest to ponowna pełna regresja 249 zestawów.
[Opis](../economy/LARGE_RECIPE_INPUTS.md), [wyniki](../../output/m3-large-inputs-acceptance.json).

### Koniec drugiego okna po resecie — 15.10.2026

Końcowy odczyt limitu: wykorzystano 91%, pozostało 9%, primary.resetsAt
1792083072. Osiągnięto warunek zatrzymania poniżej 10%; zakończono wszystkie
podjęte testy i zapisano wyniki. Cały plan pozostaje otwarty. Automatyzacja
kontynuacji po kolejnych resetach pozostaje aktywna; bez nowych czatów,
subagentów, publikacji, push ani nadpisywania zapisów użytkownika.

Następny sensowny zakres M3: zamawianie zestawu jako kilku odrębnych
receptur (sześć zestawów potwierdza REFERENCE_DIRECT_CATALOG.md), ze stabilnymi
intencjami i atomową odmową. Nadal potrzebne są rzeczywiste czasy pracy,
pełne jednostki zasobów i migracja gospodarki; prefabowe liczby M5 nie
zastępują pomiaru statystyk po inicjalizacji, ekwipunku i poziomach.


### M3 — atomowe zestawy ręcznej produkcji, trzeci reset 15.10.2026

Potwierdzono nowe okno: primary.resetsAt 1792103988, dostępność wzrosła
z 3% do 100%. Wdrożono opcjonalne nazwane zestawy katalogu i payload CRAFT
v24. Zestaw rozwija się w osobne TaskIntent v2, ze wspólną walidacją
receptur, kolejki i ID przed zmianą świata. Nie tworzy nowego fizycznego
przedmiotu. Ręczny panel pokazuje zestaw, koszty oraz faktyczną liczbę
zleceń; ciągła/docelowa polityka pozostaje przypisana pojedynczemu produktowi.

Testowy cywil fizycznie zużył 13 włókien i deskę, wykonał dwie odrębne
receptury, a częściowy Save/Load zachował tylko nieukończony komponent.
Wynik: dwie liny i tkanina, bez dodatkowego produktu/kopii. Czasy są
syntetyczne; rzeczywiste zestawy klas nie zostały jeszcze włączone.
Akceptacja celowana: 16 profili PASS, 0 FAIL. Pierwotne błędy założeń
fixture i przewijania zachowano. Katalog: 254 zestawy (195 CPU,57 GPU,
2 długie). Pełna regresja CPU/GPU została uruchomiona osobno.
[Opis](../economy/RECIPE_BUNDLES.md), [wyniki](../../output/m3-bundles-acceptance.json).


### M0 — 23 semantyczne definicje sprzętu i znaczenie Protection

Metadane `Apparence` zawierają jawne MeleeDamage/RangeDamage, Protection,
bonusy staminy i inne ilości. Odczytano 23 definicje bez wykonywania `$type`
lub delegatów. Sword24, Bow36 i Crossbow70 są zapisanymi statystykami,
nie pomiarem końcowych ciosów. Getter walki wręcz stosuje minimum12,
mnożnik reguł i poziomu. Protection trafia do bonusu maksymalnego HP,
nie procentowej redukcji. Pozostawiono efektywne obrażenia/HP runtime null.
Wszystkie czytniki: 68 testów PASS; źródła i lokalizatory w raporcie.
[Opis](../reference/REFERENCE_SEMANTIC_STATISTICS.md),
[fakty](../../output/m0-installed-semantic-statistics.json),
[testy](../../output/m0-reference-semantics-tests.json).


Rozszerzenie odczytu sprzętu: opcjonalne `--all-equipment` potwierdziło
komponenty tych samych 23 kluczy, również ArtificerShot/ThrowableBomb/
WarlockBlast i narzędzi cywila. Domyślny zakres 8 zachowano. Power,
zasięgi i AmmoCount pozostają polami prefabów; nie zastępują efektywnych
obrażeń ani stanu po wyposażeniu. Końcowa regresja czytników: 70 testów
PASS. [Fakty](../../output/m0-installed-expanded-gear-prefabs.json),
[testy](../../output/m0-expanded-gear-tests.json),
[opis](../reference/REFERENCE_SEMANTIC_STATISTICS.md).


M0: dodatkowo zweryfikowano warunkową inicjalizację HP z maksimum przy
pustym timestampie obrażeń i korektę bieżącego HP/staminy przy zmianie
maksimum: clamp(current+new_max-old_max,1,new_max). Nie przypisano runtime
zdrowia na podstawie prefabowego HP3. Końcowy komplet czytników: 73 testy
PASS. [Opis](../reference/REFERENCE_SEMANTIC_STATISTICS.md),
[testy i hashe](../../output/m0-health-initialization-tests.json).


### Trzeci reset — pełny punkt kontrolny i modele M8

Zakończono 195 profili CPU i 57 GPU na wspólnym, niezmiennym źródle.
Początkowa CPU miała jeden błąd otwarcia diagnostycznego JSON rejestru;
sprawdzenie dostępu i ponowny profil bez zmiany źródła przeszły. Dokładnej
przyczyny nie ustalono; pierwotny błąd zachowano. Zbiorcza akceptacja:
252 PASS, 0 FAIL. Dwa osobne długie benchmarki nie były powtarzane.
[Pełny punkt kontrolny](../../output/resume-2026-10-15-reset3-acceptance.json).

Następnie wdrożono autorskie modele cywila, rycerza i przeciwnika z sześcioma
kośćmi, chodzeniem, pracą, noszeniem i niezależnymi pozami. Logika Jolt,
kolizja, zasoby i zapis zachowują znaczenie. Materiały klas są współdzielone,
a lokalny błysk wraca do materiału klasy i nie nadpisuje nowszego przezbrojenia.

Akceptacja zmiany: 12 profili CPU/GPU PASS, 0 FAIL; nowy test 27/28 kontroli,
stare efekty 45 bez osłabiania. Pierwszy izolowany test wykrył obrót
pozostający po abort; poprawiono reset pozy i zachowano logi. Katalog na
tym etapie: 256 zestawów (196 CPU,58 GPU,2 długie). Nie jest to ponowna
pełna regresja 256 profili po zmianie oprawy. Pomiar 128 modeli porównuje
osobno CPU renderera, skrypt i GPU; nie zastępuje pełnej klatki symulacji.
[Opis](../ai/HUMANOID_RIG.md), [wyniki](../../output/m8-humanoid-acceptance.json).


### M5 — wybieranie nowych celów i wydzielenie sterowania celami

Dodano per-unit bool automatic_targeting, grupowe polecenie v25/opcode40
oraz kontrolkę „Nowe cele” w zaznaczeniu. Wyłączenie dotyczy pozyskania
kolejnych wrogów; nie przerywa aktualnego starcia ani jawnego Atak /
Idź i atakuj. Praca cywila i bieżące rozkazy pozostają aktywne, a jego
preferencja działa po uzbrojeniu. To kontrola prototypu, bez twierdzenia
o zmierzonym zachowaniu postaw referencji.

Zapis zachowuje osobne preferencje; brak pola daje wcześniejsze true,
nieprawidłowy typ odrzuca odczyt atomowo. Cała grupa przechodzi sprawdzenie
własności przed zmianą pierwszej jednostki. GUI zachowuje ID zaznaczenia
z chwili gestu i pokazuje mieszane wartości. Sprawdzono pauzę i skalę UI.

Kwalifikacja przeciwnika, wybór celu i pozycje dojścia są teraz w
worker_targeting.gd; WorkerAI zachowuje delegujące punkty wejścia.
Końcowa akceptacja: 18 profili PASS,0 FAIL. Nowe profile:16 kontroli
koperty i zapisu,14 fizyki,10 GUI. Pierwsze pominięte odwołania przy
wydzieleniu spowodowały błąd parsowania; przerwano własny test, poprawiono
i zachowano log. Osiem zależnych profili przeszło po poprawce.
Katalog:259 zestawów (198 CPU,59 GPU,2 długie); nie twierdzimy, że wszystkie
259 wykonano ponownie. Rejestr zgodności odświeżono do obecnych hashy.
[Opis](../combat/AUTOMATIC_TARGETING.md),[wyniki](../../output/m5-auto-targeting-acceptance.json).


### Końcowa kontrola współdziałania trzeciego okna

Po wszystkich zmianach przeszły dodatkowo dwa profile aktualnego kodu:
42 składniki w fizyce CPU oraz rozwinięty zestaw receptur w GPU, z obecnym
zapisem jednostek i kopertą v25. Oba source_changed=false. Porównanie
377 hashy aktualnych plików jest zgodne z końcową fizyką/integracją i
ostatnim przebiegiem wydzielonego sterowania celami. Źródła wszystkich
73 testów czytników również zgadzają się z zapisanym raportem. Bez nowego
pełnego przebiegu 259 zestawów i bez ponawiania dwóch długich benchmarków.
[Punkt kontrolny okna](../../output/window3-checkpoint.json),
[integracja](../../output/window3-final-integration.json).


Koniec trzeciego okna użycia: ostatni odczyt 92% wykorzystane / 8%
pozostałe, primary.resetsAt1792103988. Warunek zatrzymania poniżej10%
został osiągnięty; wszystkie uruchomione testy zakończono i zapisano.
Cały plan pozostaje otwarty. Kontynuacja po kolejnym resecie pozostaje
aktywna; bez nowych czatów, subagentów, publikacji, push i zapisu danych
użytkownika. Stan oraz wyniki: output/window3-checkpoint.json.

`combat_animation_test.gd` / `combat_animation_render_test.gd`: rzeczywiste liczniki walki, brak spekulacyjnych ciosów, broń przy ramieniu, pauza, obrażenia, panika, Save/Load i native Jolt.

`unit_death_animation_test.gd` / wariant renderowany: natychmiastowa śmierć, pojedynczy oryginalny łup, oddzielny model bez ID/kolizji/AI, pauza, Load oraz budżet efektów.

`combat_audio_test.gd`: oddzielny impact i commit wyposażenia, brak przedwczesnej emisji, limity puli, pauza oraz cichy Load; istniejące testy DSP i ustawień nadal obowiązują.

Czytnik cooldownu referencji: 16 nowych kontroli; razem 89 testów Python w output/m0-combat-timing-tests.json.

Czytniki referencji po dodaniu reguł pocisków: 103 testy PASS, źródła/hashe w output/m0-projectile-rules-tests.json.

Czytniki referencji po dodaniu budowli:117 testów PASS; output/m0-structure-reader-tests.json zachowuje hashe20 plików czytników/testów.

Czytniki referencji po zweryfikowaniu damage/regen:133 testy PASS, hashe22 plików w output/m0-damage-rules-tests.json.

Czytniki i indeks M0:150 testów PASS,24 źródła w output/m0-evidence-index-tests.json. Indeks sprawdza aktualne64 pliki instalacji; nie promuje metadanych do obserwacji runtime.

Czwarty reset: pełny wcześniejszy punkt262 profili PASS po niezmienionym
retry diagnostyki (pierwsza CPU200/201, GPU61/61). Raport:
output/resume-2026-10-16-reset4-acceptance.json. Dwa długie profile bez powtórki.
Następnie główny kod z HP, cue wyposażania, izolacją artefaktów i nowym
harnessem:21 profili CPU/GPU PASS,0 FAIL; oba przebiegi source_changed=false.
Nowe profile22/23 kontroli HP i18/19 wyposażania; reference_catalog35.
Framework:7 izolowanych przypadków harnessu i6 eksportera PASS.
Katalog:268 zestawów (203 CPU,63 GPU,2 długie). To nie jest nowa pełna
regresja268 zestawów po końcowym etapie. Weryfikacja150 testów czytników
jest oddzielna. Bieżący snapshot rejestru:output/reference-catalog-reset4.json.

## Weryfikacja okna 16.10.2026

Pełny punkt odniesienia przed końcowymi M3/M4:206 CPU+65 GPU=271 PASS, identyczne398 plików źródeł, bez zmian podczas wykonania; raport `output/resume-2026-10-16-reset5-acceptance.json`. Po kontrolowanym zastosowaniu poprawek:11 CPU+5 GPU=16 PASS na bieżących406 plikach, source_changed=false, hashe zgodne z dyskiem; `output/m3-m4-main-acceptance.json`. To regresja zakresowa nowego kodu, a nie ponowne wykonanie całego powiększonego katalogu.

Katalog obecnie:279 zestawów (209 CPU,68 GPU,2 długie); długich w tym oknie nie powtarzano. Osobno9 kontroli strukturalnej kolejki dużych rachunków i170 testów czytników/indeksu M0,26 aktualnych fingerprintów. Nazwany eksport rejestru ma45 wpisów. Końcowy checkpoint: `output/window5-checkpoint.json`. Oryginalne błędne próby i pełne logi są zachowane.

Reset6: current main catalog285 suites =213 headless +70GPU +2long. Staged main acceptance283PASS/0FAIL after the precise-message repair; main415 source hashes, two snapshots differ only in worker_equipment.gd. Prepared422-source candidate32+2 mode profiles and M11 runner7+4 checks are NOT main acceptance and are excluded. See output/window6-checkpoint.json.

Reset7 current catalog:291 suites =217 CPU+72GPU+2long. Core protection/LOS promotion:32PASS, runner promotion:3PASS, source coherence verified separately. Full current217/72 runs are pending; these numbers are selection counts, not results.

M0 reset7:228 reader/index tests PASS on30 unchanged Python source fingerprints; blueprint lifecycle now checks9 methods including descriptor disposal. Report:output/m0-blueprint-disposal-tests.json. Runtime costs/timing remain unverified.

Reset7 applied: full earlier423-source baseline217CPU+72GPU=289PASS; candidate437-source25CPU+19GPU=44PASS; main437-source14CPU/GPU PASS. All source_changed=false. Current catalog296=220CPU+74GPU+2long. Consolidated294 newest profiles mix280 baseline and14 current profiles; this is NOT a full current437-source regression. Source hashes and evidence:output/reset7-baseline-acceptance.json, output/reset7-combined-candidate-acceptance.json, output/resume-2026-10-17-reset7-post-combined.json. Two long suites were not repeated.

Reset8: coherent earlier main442-source baseline220CPU+74GPU=294PASS. Optional melee-role candidate446:31CPU+17GPU=48PASS, then main8PASS/446. Compact HUD candidate447:10CPU+10GPU=20PASS, then main10PASS/447. Each source_changed=false. Latest298 main profiles mix snapshots; current300-suite catalog222CPU+76GPU+2long was NOT fully rerun after promotions. Two long suites not repeated. Reference readers/builders334PASS/40 fingerprints and235 named installed-static entries are separate from gameplay profiles.


### M5 — pierwszy kontakt odcinka i wspólna kapsuła, 18.10.2026

Wdrożono skończoną geometrię kapsuł w rzeczywistym zaznaczaniu oraz najbliższy logiczny kontakt terenu z t/punktem/kotwicą. Istniejąca automatyczna widoczność korzysta z tego samego przejścia. Cienkie i obrócone słupki/bramy, poprawny najbliższy kontakt i Save/Load:7CPU+6GPU PASS na wspólnych451 źródłach, source_changed=false. Nowe testy:4428 czystych asercji i54/55 natywnych. Pełne224CPU/77GPU trwają osobno; pełnych pocisków, amunicji i M5 jeszcze nie ukończono. [Zakres](../combat/SEGMENT_CONTACTS.md).

### M0 — inicjalizacja i obsługa kontaktu pocisku, 18.10.2026

Dwanaście statycznie zweryfikowanych metod opisuje wybór AttackTemplate, bramki serwera/sojuszników/samego strzelca i rozdzielenie Apply od późniejszego odzysku. ComputeFlightDuration używa pełnego przemieszczenia3D w liczniku, a prędkościXZ w mianowniku; nie zamieniono tego w pomiar czasu.375 testów czytników PASS,44 niezmienione źródła,20 raportów/68 plików/248 nazwanych wpisów. Wersja gry, damage runtime i fizyczna amunicja pozostają otwarte. [Zakres](../reference/REFERENCE_PROJECTILE_CONTACT.md), [regresja](../../output/m0-projectile-contact-tests.json).


### M0 — bazowe szablony i przepływ obrażeń pocisku, 18/19.10.2026

Osiem metod potwierdza dziewięć inicjalnych szablonów, zapis referencji ataku, bazowe damage oraz FloorToInt po kolejnych mnożnikach odbiorcy i CombatRules przed ReceiveAttack. Arrow ma początkowe damage20, a Bolt45; to nie jest pomiar utraty HP ani Weapon.Power. Bieżące mnożniki, późniejsze zapisy i końcowy odbiorca pozostają otwarte.398 testów PASS/46 źródeł bez zmian;21 raportów/68 plików/256 nazwanych wpisów. [Zakres](../reference/REFERENCE_PROJECTILE_DAMAGE.md), [regresja](../../output/m0-projectile-damage-tests.json). Domyślne dane gry nie zostały zmienione.


### M0 — powiązany callback i stan amunicji, 18/19.10.2026

Cztery metody wiążą opcjonalny callback ProjectileWeapon ze stanem CharacterState poprzez sprawdzony cel ldftn, sygnaturę i RVA. Płaska nazwa anonimowa nie wystarcza. Potwierdzono kolejność wywołania settera sieciowego ammoCount, późniejszego odczytu updateId i przekazania wartości+1. Nie potwierdzono fizycznych strzał, uzupełniania ani semantyki9999999.422 testy czytników PASS/49 niezmienionych źródeł;22 raporty/68 plików/260 nazwanych wpisów. [Zakres](../reference/REFERENCE_PROJECTILE_AMMO.md), [regresja](../../output/m0-projectile-ammo-tests.json). Domyślna zawartość gry pozostała wcześniejsza.


### M0 — krokowy raycast i fizykalizacja, 19.10.2026

Sześć metod wiąże konkretne generyczne przeciążenie kolizji z wywołującym je kodem, potwierdza pełne kroki1/(|velocity|+Abs(G)), pojedynczy Raycast na odcinek i brak skracania ostatniego kroku. Wynik odrzucony przez predykat nie jest ponownie szukany w tym samym odcinku. Physicalize włącza kolider/Rigidbody i wyłącza zachowanie pocisku; nie dowodzi to transportowanego zasobu lub odzysku magazynowego. Inicjalizatory Power50/MinRange0.5/MaxRange80 sprzed konstruktora bazowego nie stają się parametrami runtime.446 testów PASS/51 niezmienionych źródeł;23 raporty/68 plików/266 nazwanych wpisów. [Zakres](../reference/REFERENCE_PROJECTILE_RESOLUTION.md), [regresja](../../output/m0-projectile-resolution-tests.json). Domyślna gra pozostała wcześniejsza.


### M5/M8 — opłacony pocisk i rzeczywisty cykl odzysku, 19.10.2026

Wdrożono opcjonalnego łucznika2 i autorytatywny lot oryginalnej fizycznej strzały: normalne dostawy, uzbrojenie, Attack, najbliższy kontakt, obrażenia typowane, drop/oczekiwanie puli i ponowne zebranie/uzbrojenie/strzał. Save/Load, śmierć/powrót, pauza i błędne dane zachowują rozłączność ID. Widoczny licznik amunicji i cztery skale prawdziwego selektora przeszły GPU. Domyślna zawartość i balans pozostały wcześniejsze; jednorundowy profil fixture nie jest pomiarem referencji.

Baza301 PASS/451 źródeł; kandydat53 najnowsze profile przy identycznej produkcji i jawnej różnicy jednego rozszerzonego testu; główna integracja10 PASS/464. Każdy surowy raport source_changed=false.306 najnowszych profili głównych miesza451/464 źródła i nie jest pełnym aktualnym przebiegiem308 zestawów. Dwa długie zestawy nieponowione. [Zakres i ograniczenia](../combat/PROJECTILE_LIFECYCLE.md), [akceptacja](../../output/resume-2026-10-18-reset9-acceptance.json). Cały plan, pełne klasy/content, Conquest, sieć i edytor pozostają otwarte.


Reset9: prywatny benchmark50v100 CPU pozostaje NIEZALICZONY (jedna asercja sumy zdrowia po poprawieniu ID w fixture); brak GPU tej sceny. Główna integracja10 PASS/464 źródeł pozostaje zaakceptowana. Szczegóły: NEXT_PROJECTILE_STAGE.md i output/reset9-projectile-battle-diagnostic.zip.


Reset10 performance:21 profili kandydata (17 CPU/4 GPU) i4 integracji głównej (3 CPU/1 GPU), wszystkie468 źródeł spójne i source_changed=false.2254 porównania kapsuł i11 kontraktów kontekstu. Dwa benchmarki identycznego fixture CPU/GPU również PASS; nie zaliczają ruchomej bitwy. PROJECTILE_PERFORMANCE.md podaje czasy oraz zachowane ograniczenia.

### Włókna i Krosno, 19.10.2026

314 standardowych zestawów kandydata PASS na 476 źródłach; po promocji 13 głównych testów integracji PASS na identycznych źródłach. Dwa długie zestawy nieponowione. Testy fiber_generation (trzy seedy, brak zmiany starego RNG), fiber_production_catalog/physics/render (budowa, 20 rzeczywistych włókien, obie receptury, Save/Load i cztery skale UI), fiber_forestry_pool oraz forestry_single_claim (12 kontroli) obejmują nową zawartość. [Pełny zakres i ograniczenia](../economy/FIBER_PRODUCTION.md), [akceptacja](../../output/resume-2026-10-19-reset11-acceptance.json).

### Warsztat,19.10.2026

319 standardowych zestawów kandydata PASS/482 źródła oraz13 głównej integracji PASS na identycznych źródłach; nie nowa pełna macierz główna ani ponowienie2long. Nowe5 testów workbench_production_catalog/physics/render i workbench_fiber_chain_physics/render sprawdza materiały, opłaconą budowę, trzy produkty, zapis oraz prawdziwy selektor i upstream Krosna. [Zakres](../economy/WORKBENCH_PRODUCTION.md).

Aktualizacja widoczności zapasów19.10.2026: ograniczone wiersze nowych materiałów i pełne podpowiedzi, 9 profili kandydata+3 głównej integracji PASS/483 źródła. Native88kontroli obejmuje3 rozdzielczości×4 skale, rzeczywiste towary i hover oraz niezmienność ID/intencji. Poprzednie pełne319 wykonano na482 źródłach; nie deklaruje się pełnej aktualnej macierzy322 ani ponowienia2long. [Odbiór](../../output/resume-2026-10-19-reset12-stock-summary-acceptance.json). Cały plan pozostaje otwarty.


Reset13 — zwroty: pełna zwykła macierz240CPU/83GPU na486 źródłach oraz5CPU/3GPU głównej integracji PASS. Zbyt krótki pierwotny300s zatrzymał async_chunks/castle_build_physics/castle_build_render; trzy ponowienia900s PASS przy identycznych źródłach. Surowe raporty pozostają prawdziwymi timeoutami, nie zostały przepisane. Nowe refund_placement/refund_recovery_physics/refund_recovery_render; katalog325=240CPU+83GPU+2long, long nieponowione. [Odbiór](../../output/resume-2026-10-19-reset13-refund-acceptance.json).


Reset13 — wspólna integracja pieca i produkcji klasy: końcowe251CPU+86GPU PASS/505 źródeł, wcześniejsze248CPU+85GPU pieca PASS/501, główne20CPU+8GPU PASS/505 i eksport69 z aktualnymi SHA. Katalog339=251CPU+86GPU+2long, long nieponowione. Dodane heat_process/heat_recipe*/heat_dependency_physics i furnace_*/halberdier_production*/halberdier_rack_dependency_physics. Testy normalnych wszystkich nowych modeli zachowują czerwony przypadek214 i zielone21kontroli katalogu, w tym pięć kontroli normalnych i pięć dodatkowych kontroli priorytetu. Odbiór nie nazywa333 z501 źródeł pełnym przebiegiem końcowych505; końcowe337 uruchomiono osobno. [Akceptacja](../../output/resume-2026-10-19-reset13-furnace-class-acceptance.json).


Reset14: poradnik produkcji i dostępność paneli -3CPU+4GPU kandydata oraz2CPU+2GPU głównej gry PASS/505 źródeł. Natywny first_game_help_input_test83kontrole:2 rozdzielczości×4skale, rozdzielenie kontrolek Projekty/poradnik, wykluczenie nakładania rozkazów i statusu, przewijanie i prawdziwe Dalej. Stare raporty czerwone zachowane; błąd skalowanego fixture naprawiono przez viewport-local push_input. Wykrytą regresję zwiniętej pomocy przy minimapie poprawiono przed promocją. [Odbiór](../../output/resume-2026-10-20-reset14-guidance-acceptance.json). Pełnej337 ani2long nie ponawiano.


Reset14 Kowadło:Pełne253CPU/87GPU na509 źródłach zachowano z prawdziwymi porażkami fixture. Poprawiono wyłącznie prefab_catalog_test i block_icon_render_test(11->12 prefabów) material_balance_test(paginacja21 zasobów zamiast założenia jednej strony) i stock_summary_render_test(testowy materiał przeniesiony221->32); ponowienia poprawionych fixture oraz trzy sekwencyjne niezmienione próby filtra PASS; pierwsza porażka wejścia zachowana z niepotwierdzoną przyczyną i ograniczeniem współbieżnych okien GPU.340 najnowszych profili ma identyczne źródła produkcji i jawne cztery różnice testowe; surowe porażki pozostają zachowane. Główne8CPU+5GPU PASS/final509, eksport78; katalog342=253CPU+87GPU+2long, long nieponowione. Native obejmuje91 surowców,7wytopów, pełną fizyczną tożsamość oraz4skale obu selektorów. [Akceptacja](../../output/resume-2026-10-20-reset14-anvil-acceptance.json).


Reset14 postęp produkcji: 12CPU+9GPU bazowego kandydata oraz dodatkowy1GPU zapasów i1CPU katalogu prefabów PASS/513 przy identycznych źródłach produkcji. Dwa późniejsze test-only delta poprawiają licznik prefabów11->12 oraz przenoszą testowy stock_probe221->32, zachowując prawdziwe Cog221.23 najnowsze profile są jawnie powiązane, nie jednym końcowym snapshotem. Główne4CPU+3GPU PASS/513. Geometryczne i natywne kontrole obejmują4skale, odczyt opłaconego ciepła, prawdziwe pauzy/wznowienia właściciela, aktywną/wstrzymaną politykę i widoczny osobny wskaźnik. Surowe wcześniejsze próby zachowano; nie liczy się ich jako bieżące zaliczenia. Katalog345=255CPU+88GPU+2long; pełne343 i2long nieponowione. [Akceptacja](../../output/resume-2026-10-20-reset14-production-progress-acceptance.json).


Runner GPU rezerwuje wspólny mutex pulpitu. Parametr `-GpuLockTimeoutSeconds` ogranicza oczekiwanie osobno od czasu testu. Raport zawiera `gpu_desktop_lock`; CPU nie czeka na mutex. Odbiór obejmuje rzeczywiste wykluczanie dwóch runnerów, CPU podczas zajętej blokady, timeout oczekiwania bez uruchomienia zestawu oraz zwolnienie po celowym timeoutcie testu.4 pozytywne wykonania kandydata i5 głównej integracji PASS/514; celowy czerwony raport zachowano. [Dowody i ograniczenia](GPU_REGRESSION_SERIALIZATION.md).


M3 — rzeczywisty Warsztat mechaniczny i trzy produkty: Warsztat204 kosztuje autorskie2deski+2sztabki. Trzy receptury statyczne work10 tworzą oddzielne kuszę, zasobnik i czapkę; zestaw uruchamia trzy zlecenia. Brak domyślnej klasy i amunicji. Pełne346 kandydata i10 głównych PASS/518, eksport85;2long nieponowione. Zakres, wcześniejsze porażki i ograniczenia: [MACHINE_SHOP_PRODUCTION.md](../economy/MACHINE_SHOP_PRODUCTION.md).


M4/M8 — normalny most linowy i dostępny zwarty katalog: Most205 wymaga3desek+2lin oraz dwóch niezależnie opartych końców. Autorskie3×1×1 i podłoga0.15m. Natywna budowa nad pustką, pięć fizycznych składników, przejścia i odczyty w czterech obrotach oraz zawalenie i dokładny odzysk.20 spójnych profili kandydata i6 głównych PASS/522; naprawiono też rzeczywiste przycięcie kafelka w zwartym katalogu przy skali1.5, eksport86; nie deklaruje się pełnej349. Zakres, wcześniejsze porażki i ograniczenia: [ROPE_BRIDGE_CONTENT.md](../world/ROPE_BRIDGE_CONTENT.md).


M5 — kilka osobno opłaconych pocisków: Opcjonalny katalogv6 obsługuje do4 osobnych ID amunicji. Strzał zużywa jeden oryginalny przedmiot, zachowuje pozostałe i trwały sprzęt. PartialLoad, zwrot/śmierć, cztery realne strzały, widoczny licznik przy4skalach i pełny fizyczny odzysk/przezbrojenie PASS.21 spójnych profili kandydata+6 głównych/525, świeży eksport86. Domyślna zawartość i parametry referencji bez zmian; pełne352 nieponowione. Zakres, wcześniejsze porażki i ograniczenia: [AMMUNITION_CAPACITY.md](../economy/AMMUNITION_CAPACITY.md).


Runner zapisuje globalne `run_passed`: null do zakończenia, następnie true wyłącznie przy zaliczonych zestawach i source_changed=false. Kod2 sygnalizuje zmianę monitorowanych źródeł również wtedy, gdy pojedyncze testy przeszły; kod1 pozostaje porażką testu/uruchomienia. Trzy kontrolowane przypadki i3 główne CPU/GPU PASS. [Kontrakt oraz zachowane negatywne raporty](REGRESSION_SOURCE_COHERENCE.md).


Kompletna partia ponownie wykorzystuje koszt drogi tego samego fizycznego przedmiotu tylko w obrębie bieżącej, synchronicznej próby. Następne wywołanie ponownie sprawdza drogi.20 profili kandydata+8 głównych PASS/525; świeży eksport86. [Zakres](../economy/WAREHOUSE_ROUTE_CACHE.md), [odbiór](../../output/resume-2026-10-21-reset16-route-cache-acceptance.json). Cały plan otwarty.


Normalne Laboratorium206, naturalny pomarańczowy kryształ225 oraz osobno opłacone plecak226 i czepek227.30 spójnych profili kandydata+11 głównych PASS/530, eksport92. Brak normalnej klasy alchemika i działania materiałów wybuchowych. [Zakres](../economy/LABORATORY_PRODUCTION.md), [odbiór](../../output/resume-2026-10-21-reset16-laboratory-acceptance.json). Cały plan otwarty.


Własne nazwy trzech slotów i zweryfikowany podgląd pliku w menu/pauzie, bez zmiany bajtów zapisanej rozgrywki. Kontrole błędu preferencji, kopii i uszkodzenia oraz rzeczywiste kliknięcia/Escape przy4 skalach.10 profili kandydata+10 integracji PASS/532; eksport92. Miniatury i cały plan pozostają otwarte. [Zakres](../system/SAVE_SLOT_DETAILS.md), [odbiór](../../output/resume-2026-10-21-reset17-save-details-acceptance.json).


Poprawiono fixture o dwa rzeczywiste boczne przyczółki, zachowując481 dotychczasowych asercji i dodając8 kontroli podłoża. Sonda489 kontroli i3 główne zestawy PASS/532; kod gry bez zmian. Pełny starszy przebieg z pierwotną porażką pozostaje zachowany. [Zakres](../world/BUILDING_SUPPORT_FIXTURES.md), [odbiór](../../output/resume-2026-10-21-reset17-building-support-acceptance.json). Cały plan otwarty.


Dodano spójny fizyczny test Krosno–Piec–Laboratorium:130 surowców, bez gotowego szkła i tkaniny, opłacone trzy stacje, automatyczne zależności, częściowy odczyt ciepła i dwa końcowe produkty. Kod gry bez zmian. 2 profili kandydata+2 głównych PASS/534; eksport92. [Zakres](../economy/LABORATORY_RAW_CHAIN.md), [odbiór](../../output/resume-2026-10-21-reset17-raw-chain-acceptance.json). Cały plan pozostaje otwarty.


Ręczny zapis z pauzy zapisuje opcjonalną miniaturę320×180 tej samej zamrożonej sceny, bez HUD i menu. Podgląd działa po zwolnieniu świata, w czterech skalach, z ochroną przed zmianą świata i bez zmiany starszego kontraktu zapisu. 13 profili kandydata+13 głównych PASS/537; eksport92. [Zakres](../system/SAVE_PREVIEWS.md), [odbiór](../../output/resume-2026-10-21-reset17-save-preview-acceptance.json). Cały plan pozostaje otwarty.


Menu główne, pauza i porażka dopasowują wysokość i przewijają dłuższą zawartość. Kółko i fokus odsłaniają końcowe działania. Otwarty selektor magazynu nie jest zasłaniany przez rozbudowane karty zbierania. 12 profili kandydata+12 głównych PASS/538; eksport92. [Zakres](../ui/RESPONSIVE_MENUS_AND_INSPECTORS.md), [odbiór](../../output/resume-2026-10-21-reset17-menu-scroll-acceptance.json). Cały plan pozostaje otwarty.


Poprawiono fixture bez zmiany780 dotychczasowych asercji; dodano8 kontroli rzeczywistych kontaktów. Sonda788 i2 główne zestawy PASS/538, kod gry bez zmian. [Zakres](../world/PREFAB_PREVIEW_SUPPORT_FIXTURES.md), [odbiór](../../output/resume-2026-10-21-reset17-prefab-preview-acceptance.json). Cały plan otwarty.


### Spójna regresja538 — okno17

Uruchomiono267CPU i96GPU na jednej zamrożonej kopii538, po zakończeniu starszych grup530/532. Raporty bieżącej kopii: `.godot/coherent-validation-reset17/output/reset17-current538-full-headless.json` i `reset17-current538-full-gpu.json`. Trwające przebiegi nie stanowią odbioru363 PASS; dwa długie benchmarki nie są ponawiane. [Punkt wznowienia](../../output/reset17-live-resume-guide.md).


### M0 — przyszła wersja katalogu wyposażenia,22.10.2026

Wersja6 wyposażenia obsługuje opcjonalną opłaconą amunicję; fixture ról odrzuca teraz przyszłą wersję7. Wszystkie25 asercji zachowane,5 głównych zestawów ról/katalogu/amunicji PASS/538. Kod gry bez zmian. [Odbiór](../../output/resume-2026-10-22-reset18-worker-role-acceptance.json). Cały plan pozostaje otwarty.


### M0/M11 — wznowienie przerwanej regresji,22.10.2026

Dodano per-zestawowe, atomowe punkty kontrolne i kontrolę niezmienności źródeł/dowodów oraz blokadę duplikatów. Rzeczywiste zatrzymanie/wznowienie dwóch testów i sondy zmiany plików PASS. Pełne267CPU+96GPU uruchomione na spójnym538; brak deklaracji pełnego PASS. [Zakres](CHECKPOINTED_REGRESSION.md). Cały plan pozostaje otwarty.


### M0/M7 — wybór ziarna normalnej mapy,22.10.2026

Pole ziarna, czytelna walidacja, zapis/odczyt oraz odtworzenie terenu po prawdziwej porażce i restarcie.10 profili kandydata+10 głównych PASS/542. Generator i format zapisu bez zmian; pełna macierz538 trwa osobno. [Zakres](../world/WORLD_SEED_SELECTION.md), [odbiór](../../output/resume-2026-10-22-reset18-world-seed-acceptance.json). Cały plan otwarty.


### M11 — atomowe preferencje i widoczne wycofanie błędu,22.10.2026

Awaria zapisu preferencji zachowuje poprzedni cel, nazwę i odliczanie autozapisu; kontrolki wracają do utrwalonego stanu, komunikat jest widoczny i znika po udanej próbie.13 profili kandydata+13 głównych PASS/544 po jawnym zachowaniu ziarna542. [Zakres](../system/SAVE_PREFERENCE_TRANSACTIONS.md), [odbiór](../../output/resume-2026-10-22-reset18-preferences-acceptance.json). Pełny plan otwarty.


### M11 — rzeczywisty eksport Windows bez edytora,22.10.2026

Lokalnyexe/PCK/ZIP z544 zaakceptowanych źródeł, audyt320 wpisów pakietu i20CPU+22GPU kontroli rzeczywistego release. Instrumentacja pozostaje w oddzielnym pakiecie; zwykłe menu zapisano w12 klatkach. Dane użytkownika i instalacja silnika zachowane; drugi/czysty komputer i pełny plan otwarte. [Zakres i budowanie](../project/WINDOWS_RELEASE_EXPORT.md), [odbiór](../../output/resume-2026-10-22-reset18-windows-release-acceptance.json).


### M11 —pełna spójna regresja538,22.10.2026

Ukończono267CPU+96GPU:363PASS/0FAIL/source_changed=false. Zweryfikowano hashe1288 plików dowodowych. Trzy komunikaty silnika pochodzą wyłącznie z jawnych testów błędnego JSON, zduplikowanego ID42 i uszkodzonego CFG; sprawdzono stosy oraz asercje zachowania danych. Brak SCRIPT ERROR. To odbiór zamrożonej bazy538; późniejsze ziarno542 i preferencje544 mają własne testy celowane, nie przypisano im tej pełnej macierzy. Dwa długie benchmarki i cały plan pozostają otwarte. [Odbiór](../../output/resume-2026-10-22-reset18-coherent538-full-acceptance.json).


### M7 —odczytowa walidacja naturalnych startów,22.10.2026

Walidator550:20 naturalnych ziaren,80 fizycznych wyjść z poprawnych spawnów i jawne dojście do pierwszych zasobów.18 map ma odsłonięty kamień; dwa zgłaszają plan trzech wykopów, wykonany natywnie przez zwykłego cywila bez dodawania materiałów. Po7 profili kandydata i głównej integracji PASS. Generator zachowany dokładnie; pełne gospodarki/archipelagi/plan otwarte. [Zakres](MAP_START_VALIDATION.md), [odbiór](../../output/resume-2026-10-22-reset18-map-start-validator-acceptance.json).


<!-- reset20-pickup-routes:begin -->

### M2/M3 — drożne trasy odbioru i 20 naturalnych gospodarek, 23.10.2026

Przed rezerwacją luźnego składnika i podczas faktycznego odbioru cywil sprawdza wolne miejsce podnoszenia oraz trasę omijającą bieżące pozycje i rozpoczęte kroki innych cywilów. Test17 kontroli odtworzył dwie czerwone blokady i zaliczył wszystkie po poprawce. Kandydat555:21CPU+6GPU oraz20 rzeczywistych gospodarek/697 kontroli PASS; ten sam kod w głównym projekcie:6CPU+3GPU PASS. Zwykłe Chop/Mine/Blueprint/Craft, prędkość1.5 i czas1, bez dodawania materiałów. Trwały Stop pozostaje rozkazem gracza; test zwalnia go zwykłym Do pracy. [Zakres](../economy/LOOSE_RESOURCE_ACCESS.md), [odbiór](../../output/resume-2026-10-23-reset19-idle-pickup-stand-acceptance.json).

<!-- reset20-pickup-routes:end -->


<!-- reset20-full553:begin -->

### M0/M11 — pełna regresja zamrożonego553, 23.10.2026

273CPU+101GPU:374PASS/0FAIL, source_changed=false. Ponownie sprawdzono553 źródła i960 hashów dowodów w374 częściach. Trzy komunikaty silnika odpowiadają wyłącznie celowym próbom uszkodzonego JSON/CFG i duplikatu ID42; stosy i asercje zachowania danych sprawdzone, brak SCRIPT ERROR. Wynik dotyczy553; późniejszym555/561 nie przypisuje się tej macierzy. [Odbiór](../../output/resume-2026-10-23-reset20-coherent553-full-acceptance.json).

<!-- reset20-full553:end -->


<!-- reset20-map-layouts:begin -->

### M7 — wybierany archipelag pięciu wysp, 23.10.2026

Menu oferuje dotychczasową Jedną wyspę oraz autorski Archipelag -5 wysp. Wybrany profil przechodzi przez generowanie, zweryfikowane szczegóły zapisu, Load i rzeczywisty restart. Starszy zapis bez profilu zachowuje domyślną pojedynczą wyspę.20 dawnych ziaren daje dokładnie te same sygnatury terenu/zasobów/bazy; nowy profil ma20 podpór i pięć oddzielnych mas. Kandydat561:11CPU+6GPU,20 naturalnych startów/80 rzeczywistych ruchów oraz dwie opłacone gospodarki archipelagu PASS. Główna integracja4CPU+4GPU PASS. [Zakres](../world/MAP_LAYOUTS.md), [odbiór](../../output/resume-2026-10-23-reset19-archipelago-acceptance.json). Kilka osad, biomy, pełne partie i cały M7 pozostają otwarte.

<!-- reset20-map-layouts:end -->


<!-- reset21-siege:begin -->

### M7/M2 — mapa przesmyku i wolne miejsce dostawy, 23.10.2026

Trzeci autorski profil `siege.v1` udostępnia dwie wyżyny połączone wąskim przesmykiem, osadę na zachodzie i zwykłe podejście przeciwnika ze wschodu. Wybór, zapis/odczyt i restart zachowują profil.20 naturalnych startów i80 ruchów Jolt przy prędkości1.5/czasie1 PASS;20 rzeczywistych ścieżek przeciwnika przekracza przesmyk. Dwie opłacone pierwsze gospodarki oblężeniowe PASS. Osiem pełnych generacji dwóch wcześniejszych profili zachowało dokładne sygnatury.

Dostawca przed zabraniem składnika preferuje osiągalne, wolne stanowisko pracy; dotychczasowe ustępowanie pozostaje rozwiązaniem zapasowym. Test25 kontroli odtwarza dwie czerwone blokady. Kandydat566:15CPU+6GPU i20 gospodarek pojedynczej wyspy/697 kontroli PASS; integracja główna6CPU+3GPU PASS. Zachowano formatowanie JSON użytkownika przy identycznych danych. [Odbiór](../../output/resume-2026-10-23-reset20-siege-layout-acceptance.json). Pełne20 gospodarek archipelagu nadal otwarte; nie jest to dowód wygranej Invasion ani balansu. Biomy, kilka osad i cały plan pozostają otwarte.

<!-- reset21-siege:end -->


<!-- reset21-status:begin -->

### M8 — zwijane informacje z widocznymi licznikami, 23.10.2026

Normalna rozgrywka domyślnie pokazuje krótszy panel informacji. Przycisk Rozwiń informacje odsłania pełne wskazówki; Zwiń informacje przywraca skrót. Liczniki materiałów, zdrowie kryształu, przeciwnicy i faza pozostają widoczne przy szerokim widoku. Wąski ekran zachowuje podpowiedzi i dotychczasowe dopasowanie. Kliknięcia panelu nie przechodzą do świata.

Kandydat2CPU+8GPU, ręczny przegląd natywnego obrazu oraz integracja główna2CPU+2GPU PASS/566. Rzeczywiste gesty sprawdzono przy czterech skalach UI. [Odbiór](../../output/resume-2026-10-23-reset20-status-panel-acceptance.json). Pełna wcześniejsza macierz374 dotyczy553; nowa macierz386 działa na zamrożonym566 przed tą zmianą UI i ma odrębny zakres.

<!-- reset21-status:end -->


<!-- reset21-release566:begin -->

### M11 — lokalny Windows z trzema mapami i zwijanym panelem, 23.10.2026

Gotowy release566 zawiera Jedną wyspę, Archipelag i Przesmyk oraz zwijany panel informacji. Rzeczywisty exe/PCK zaliczył41 kontroli CPU i45 GPU, w tym generowanie trzech profili, zapis/odczyt oraz restart. Audyt324 wpisów zwykłego PCK wykluczył instrumentację testową. Dwanaście klatek zwykłego uruchomienia zapisano niezależnie; końcowy obraz menu sprawdzono wizualnie.

[Uruchamialny Windows](../../output/builds/windows/reset20-windows566-v1/game/Blockhold.exe), [ZIP](../../output/builds/windows/reset20-windows566-v1/reset20-windows566-v1.zip), [odbiór](../../output/resume-2026-10-23-reset20-windows566-release-acceptance.json). Poprawka walidatora wykopu568 pozostaje osobnym kandydatem i nie należy do tego wydania. Test drugiego komputera, pełne partie i cały plan pozostają otwarte.

<!-- reset21-release566:end -->


<!-- reset21-excavation-return:begin -->

### M7/M11 — powrót z wykopu i40 pierwszych gospodarek, 23.10.2026

Odczytowy plan pierwszego wydobycia kamienia wymaga drogi z sąsiedniego stanowiska do wszystkich cywilów po usunięciu dwóch podpór gleby. Na77777 poprzedni plan usuwał jedyny most do osady. Cztery czerwone drogi odtworzono, a wszystkie10 kontroli przeszło po poprawce. Generator, zasoby, prędkość i zwykłe rozkazy pozostały bez zmian.

Kandydat568:8CPU+3GPU oraz20 pojedynczych wysp i20 archipelagów PASS. Główna integracja3CPU+2GPU PASS. To same pierwsze Cieśle i partie dwóch desek, a nie pełne zwycięstwa Invasion. [Odbiór](../../output/resume-2026-10-23-reset21-excavation-return-acceptance.json). [Pomiary42 gospodarek](../economy/NATURAL_START_ECONOMY.md) dodają dwie próby przesmyku na dokładnie tych samych568 źródłach; mediana czasu sesji:39.02s pojedyncza wyspa,37.95s archipelag,36.13s przesmyk przy zaledwie2 próbach. Walidator udostępnia dowód narzędziom; nie odrzuca ani nie przerabia mapy gracza.

<!-- reset21-excavation-return:end -->


<!-- reset21-anvil-conservation:begin -->

### M0 — rzeczywisty bilans rudy w transporcie, 23.10.2026

Natywna kontrola Kowadła widziała59 rud na paletach, podczas gdy oryginalną sześćdziesiątą niósł cywil do automatycznie zleconego miecza. Odtworzono parę udanej i nieudanej próby na tym samym zamrożonym566; utraty materiału nie było. Test liczy teraz oryginalne niezużyte ID w magazynie, ładunkach i dostarczonych składnikach, pomijając tokeny rezerwacji oraz zużyty wkład. Dokładne wymaganie60 rud/12 paliw i końcowe zużycie91 surowców zachowano.

Rzeczywisty zapis porażki:5 kontroli PASS, kandydat3CPU+1GPU i główna integracja1CPU+1GPU PASS/568. Kod gry bez zmian. [Odbiór](../../output/resume-2026-10-23-reset21-anvil-conservation-acceptance.json), [klasyfikacja i obie próby](../../output/reset21-anvil-transport-classification.json). Starsza niepełna macierz566 zachowuje108CPU PASS i32GPU, w tym tę jedną porażkę fixture; nie otrzymała pełnego PASS.

<!-- reset21-anvil-conservation:end -->


<!-- reset21-version570:begin -->

### M11 — widoczna wersja0.1.0-dev i opis zmian w pakiecie, 23.10.2026

Menu czyta numer rozwojowy z metadanych projektu. Nazwa aplikacji i katalog danych użytkownika pozostały takie same. Kandydat570:4CPU+4GPU, przegląd obrazu i integracja2CPU+2GPU PASS. Rzeczywisty Windows exe/PCK zaliczył42CPU+46GPU; zwykły pakiet324 wpisów nie zawiera instrumentacji, a12 klatek zwykłego uruchomienia potwierdza widoczny numer wersji. ZIP zawiera zweryfikowany opis zmian. Numer aplikacji jest oddzielny od wersji Godota i referencji Castle Story; zasoby PE pozostają oryginalnym szablonem eksportu.

[Uruchom Windows](../../output/builds/windows/reset21-windows570-v1/game/Blockhold.exe), [ZIP0.1.0-dev](../../output/builds/windows/reset21-windows570-v1/reset21-windows570-v1.zip), [opis zmian](../project/CHANGELOG.md), [odbiór](../../output/resume-2026-10-23-reset21-windows570-release-acceptance.json). Pełna macierz389 standardowych zestawów działa osobno na zamrożonym570; nie ma jeszcze pełnego wyniku. Test drugiego komputera i cały plan pozostają otwarte.

<!-- reset21-version570:end -->


<!-- reset21-natural-defender:begin -->

### M11 — pierwszy obrońca z naturalnych surowców, 23.10.2026

Wybrana naturalna mapa siege.v1/12345 ukończyła100 kontroli przy prędkości1.5 i czasie1: drewno i kamień, opłacony Cieśla, dodatkowy kamień i ruda, Kuźnia, stojak, dwie opłacone palety z filtrami, rzeczywisty transport i produkcja miecza. Zwykły rozkaz przezbrojenia przekazał pierwotnemu cywilowi dokładnie opłacony mieczID249. Cztery postacie zachowały100HP; końcowy zapis ma jednego rycerza i trzech cywilów oraz jedną pozostałą kłodę. Komunikat NO_WAREHOUSE został sprawdzony przed legalnym rozwiązaniem blokady przez budowę magazynów.

Pierwsze deski po48.62s, pierwszy rycerz po342.52s czasu sesji w tej jednej próbie Sandbox. To nie pomiar Castle Story, gracza ani gwarancja balansu Invasion. [Odbiór dokładnego568](../../output/resume-2026-10-23-reset21-natural-defender-playtest-acceptance.json), [końcowy bilans i obraz](../../output/reset21-natural-defender-final-ledger-proof.json), [natywny obraz](../../output/reset21-natural-first-defender.png). Osobny pełny playtest Invasion zakończył się naturalną porażką strategii jednego rycerza; opisano go poniżej.

<!-- reset21-natural-defender:end -->


<!-- reset21-natural-invasion:begin -->

### M11 — rzeczywisty wynik naturalnej Invasion, 23.10.2026

Prywatny playtest572 z niezmienionym kodem gry570 wykonał zwykłe wydobycie, produkcję, transport, przezbrojenie i obronę jednym opłaconym rycerzem. Reguły pozostały domyślne:300s przygotowania,60s przerw i fale2/4/6; czas1, prędkość cywili1.5. Pierwszy rycerz powstał po327s sesji. Ta strategia przegrała pierwszą falę po397.18s: pojawiło się2 wrogów,1 pokonano, kryształ stracił100HP.

108 kontroli PASS obejmuje rzeczywisty ekran wyniku, walidację i odczyt końcowego stanu z opłaconym wyposażeniem oraz prawdziwymi pokwitowaniami fal. To udana kontrola przepływu gry zakończonej porażką, a nie zwycięstwo lub ogólny werdykt balansu. [Dane i odbiór playtestu](../../output/resume-2026-10-23-reset21-natural-invasion-playtest-acceptance.json). Pierwszą nieudaną wersję kontroli zegara zachowano; poprawiona sprawdza sumę upływu i pozostałego czasu, bez wymuszania zatrzymania normalnych klatek. Osobna próba większej obrony trzema opłaconymi mieczami pozostaje w toku. Testy572/573 są prywatne; główny projekt i wydanie pozostają570.

<!-- reset21-natural-invasion:end -->

<!-- reset22-guide-and-native-save-start -->
### M0/M8 — przewijanie zapisów i zmierzona ścieżka pierwszego miecza (23.10.2026)

Skorygowano dwa testy zapisów do rzeczywistego obszaru logicznego oraz przewijanego menu. Zachowano prawdziwe kliknięcia, Escape, zmianę nazwy i niezmienione bajty zapisów; 8 GPU kandydata (w tym pięć podklas) i 2 GPU głównego projektu przeszły. Historyczny pełny przebieg570 pozostaje 282 CPU PASS oraz105/107 GPU PASS; nie przepisano go na zielony wynik.

Poradnik pokazuje opłaconą ścieżkę dwóch kłód i dwóch magazynów: cztery deski finansują stojak, magazyn rudy, magazyn desek i miecz. Wyjaśnia faktyczną dostawę składników do magazynów i wydanie obrony przed kolejną rozbudową. Test długiego kroku ujawnił natywny crash pętli układu. Zachowano powtórzenia i odrzuconą próbę zmiany wysokości; sygnał minimum poradnika planuje teraz co najwyżej jedno dodatkowe przeliczenie na najbliższą klatkę. Te same99 natywnych sprawdzeń przeszły, podobnie70 sprawdzeń mapy, 2 CPU kandydata i2 CPU/2 GPU głównego projektu. Natywny obraz kroku magazynów obejrzano.

Odbiory: `output/resume-2026-10-23-reset22-save-scroll-acceptance.json` i `output/resume-2026-10-23-reset22-defender-guide-acceptance.json`. Pełna regresja finalnych źródeł i nowy eksport mają osobne raporty. [Próby obrony](NATURAL_DEFENSE_PLAYTESTS.md) dokumentują rzeczywiste porażki; żadna nie jest deklaracją wygranej ani ukończenia całego planu.
<!-- reset22-guide-and-native-save-end -->

<!-- reset22-local-ci-start -->
### M11 — lokalne polecenie CI CPU i ręczny workflow (23.10.2026)

`tools/run_fast_ci.ps1` wykonał 8 rzeczywistych testów CPU z niezmienionymi źródłami 570. Niezgodna wersja silnika kończy się niezerowym kodem przed startem testów; po celowym wyjątku przywrócono APPDATA/LOCALAPPDATA. Każdy przebieg ma osobny raport i profil. PowerShell przeszedł parsowanie AST. Odbiór: `output/resume-2026-10-23-reset22-fast-ci-local-acceptance.json`.

Przygotowano ręczny workflow GitHub dla osobnego runnera Windows/X64 z etykietą `blockhold`. Nie wysłano zmian ani nie uruchomiono zdalnego joba; konfiguracja runnera i pierwsze zdalne wykonanie pozostają otwarte. [Instrukcja i ograniczenia](CI_FAST.md). To skupiony zestaw 8 CPU, niezależny od pełnej macierzy 389 i naturalnych partii.
<!-- reset22-local-ci-end -->


## Odbiór22: zasoby przy budowie i wczytywaniu (23.10.2026)

Potwierdzono utratę zdobytej kłody221: po wczytaniu była wewnątrz stolarni i spadała do KillZ. Budowa planuje teraz podparte pozycje drobnych luźnych zasobów przed pobraniem kosztu; wczytywanie przenosi głęboko osadzone rekordy na kopii danych. Zachowano ID, materiały i format zapisu. Brak bezpiecznego miejsca blokuje nową budowę przed zapłatą; nie każdy nieprawidłowy dawny zapis jest naprawialny.

Poprawny test z dodatnimi ID: przed zmianą8 kontroli/1FAIL, po zmianie25PASS; GPU26PASS. Kandydat:8CPU+3GPU, main:3CPU+2GPU PASS. [Odbiór573](../../output/resume-2026-10-23-reset22-construction-resource-acceptance.json). Rzeczywisty zapis partii po poprawce dostarczył dwie deski; przypisanie konwersji do jedynej kłody jest wnioskowaniem z obserwacji i receptury. Próba trzech rycerzy nadal kończy się porażką. [Dowód i ograniczenia](../../output/reset22-paid-defender-clearance-replay-proof.json).

[Lokalny pakiet Windows573](../../output/resume-2026-10-23-reset22-windows573-release-acceptance.json):42CPU/46GPU PASS,12 klatek normalnego startu. Pełna regresja391 dla573 jest przygotowana, bez deklaracji PASS. Starsza pełna389 dotyczy zamrożonych570. Cały plan pozostaje otwarty; [punkt wznowienia](../../output/reset22-final-resume-guide.md).


<!-- reset23-occupied-defense:begin -->
### M2/M5 — obrona przy chwilowo zajętym punkcie (23.10.2026)

Rzeczywisty playtest ujawnił, że drugi opłacony rycerz czekał na zajęty punkt obrony i przyjmował ciosy bez walki. Kontrolowany test z dodatnim ID miecza potwierdził przyczynę:14 kontroli/1FAIL, wróg80→80HP. Obrona wybiera teraz widocznego, osiągalnego przeciwnika we własnej dotychczasowej strefie także przed dotarciem do punktu, po bezpiecznym domknięciu kroku. Zachowuje cel obrony, preferencję automatycznych celów i miecz; po zwolnieniu miejsca wraca do tego samego punktu.

Kandydat575:1CPU skupiony,7CPU powiązanych i3GPU PASS; główna integracja4CPU/2GPU PASS. Ten sam fixture uzyskał20CPU/21GPU PASS, wróg80→55HP, a natywny obraz obejrzano. [Odbiór575](../../output/resume-2026-10-23-reset23-defend-occupied-acceptance.json). Katalog odczytano ponownie:92 rekordy bez zmiany faktów, aktualne30 hashy wejściowych.

W próbie na identycznym zdobytym zapisie i strategii pierwsza fala została rzeczywiście odparta, lecz druga zakończyła partię porażką po542.58s. Kontrakt trzech obrońców pozostał niezaliczony; niezależne przebiegi fizyki nie są izolowanym pomiarem wpływu poprawki na czas. [Wynik i ograniczenia](../../output/reset23-paid-guardfix-replay-result.json). Prywatna próba600s przygotowania także przegrała; jej parametr przekraczał limit starego pola zapisu. Nie przeniesiono jej do gry; domyślne przygotowanie nadal300s.

Szybkie CI rozszerzono8→9 o tę fizyczną regresję: wszystkie9 testów na575 PASS, PowerShell AST bez błędów, bez zmiany źródeł podczas przebiegu. [Odbiór lokalnego CI9](../../output/resume-2026-10-23-reset23-fast-ci9-acceptance.json). Pełna regresja391 dotyczy nadal zamrożonych573 i ma osobny wynik; cały plan pozostaje otwarty.
<!-- reset23-occupied-defense:end -->


<!-- reset23-atomic-checkpoint:begin -->
### Kontroler checkpointów: chwilowa blokada raportu Windows

Pełny CPU573 zatrzymał się po114 zapisanych checkpointach i115. zaliczonym pliku części: czytelnik Windows chwilowo blokował atomową podmianę raportu. Zachowano oryginały, a grupa jest wznawiana identycznym kontrolerem, po sprawdzeniu hashy części, bez ponawiania poprawnie ukończonych testów. Nowy kontroler ponawia tylko błędy Windows5/32/33 maksymalnie20 razy; trwała blokada pozostawia poprzedni JSON i kompletny nowy plik tymczasowy.

[Odbiór na rzeczywistej blokadzie Windows](../../output/resume-2026-10-23-reset23-checkpoint-atomic-acceptance.json): stary zapis odrzucony, nowy zakończył się po zwolnieniu czytelnika, a trwała blokada zakończyła się po20 próbach. To test integralności raportowania, bez pomiaru FPS. Tożsamość kontrolera nadal chroni checkpointy: po zmianie skryptu użyj zachowanej identycznej wersji albo nowej nazwy przebiegu; nie zmieniaj hashy raportu ręcznie.
<!-- reset23-atomic-checkpoint:end -->


<!-- reset23-minimum-defender:begin -->
### M1/M7/M8/M11 — minimalna naturalna gospodarka i poradnik, 23.10.2026

Na naturalnej mapie siege.v1/12345 puste stojaki tworzą zwykłe zapotrzebowanie na miecz i jego składniki. Nowy długi test przechodzi od czterech oryginalnych cywilów i pustego terenu do opłaconych warsztatów, stojaka, dwóch filtrowanych palet i rycerza. Automatyczna produkcja zużywa dwie z trzech kłód drzewa; jedna zachowuje oryginalne ID. Odczyt zachowuje cztery ID postaci i dokładny opłacony miecz. Czas1, prędkość1.5, bez przyznawania sprzętu lub edycji terenu poza normalnym wydobyciem.

Główne579 zaliczyło5CPU/3GPU, w tym112 kontroli naturalnego CPU i121 GPU. Pierwszy rycerz powstał po238.23s CPU i280.07s GPU czasu sesji w tych dwóch próbach Sandbox; to próbki jednej mapy i strategii, bez gwarancji czasu dla wszystkich map lub graczy. Natywny kadr45°/−65° pokazuje całego rycerza z wyposażeniem, osadę i liczniki3 cywilów/1 wojskowego po rzeczywistym Save/Load. [Odbiór źródeł579](../../output/resume-2026-10-23-reset23-minimum-defender-acceptance.json), [osobny przegląd końcowego obrazu](../../output/reset23-minimum-defender-main-visual-review.json).

Poradnik wyjaśnia, że pusty stojak automatycznie zamówi miecz; ręczne Zleć produkcję dodaje osobną partię. Nowe ślady, migawki i obrazy mają osobne nazwy dla CPU i GPU. Test CPU `natural_first_defender_test.gd` jest piątym długim zestawem; natywny wariant znajduje się w grupie GPU. Bieżąca standardowa macierz to285CPU+110GPU=395, a pięć długich CPU pozostaje osobno. Pełne395 są przygotowane i czekają na zakończenie zamrożonej391 dla573; nie deklarujemy jeszcze ich PASS. Nieuruchomioną kolejkę historycznych575 zastąpiono aktualnymi579, zachowując jej snapshot i pojedynczy test kontrolera.

Poprawka budżetu obrony usuwała podwójne odliczanie po dotarciu do punktu: kontrolowany test240 ticków/4 sekund fizyki zmienił10 skanów na7 przy budżecie najwyżej9, z tym samym celem i opłaconym mieczem. Skupiony test, pięć powiązanych CPU i natywny test kandydata przeszły; główne5CPU/3GPU obejmują tę regresję. To liczba wywołań AI, bez pomiaru FPS.

Osobna świeża Invasion na domyślnych300s/60s i falach2/4/6 utworzyła pierwszego rycerza po275.62s, a trzy żywe opłacone zestawy po479.02s; zwykła grupowa obrona przydzieliła różne miejsca. Pierwszą falę odparto, drugą przegrano po550.72s, pokonując4 z6 wydanych wrogów.146 kontroli/1FAIL to niezaliczony warunek zwycięstwa, bez błędów GDScript; dane i poprawny odczyt końcowej porażki zachowano. [Wynik z ograniczeniami](../../output/reset23-natural-minimum-invasion-v2-result.json). M1 i cały plan pozostają otwarte; następną strategią może być wcześniejsze wydobycie dodatkowej rudy równolegle z budową. Starsze ręczne warianty z dublowanymi partiami i przestojem drugiego składnika zachowano w `output/reset23-natural-manual-and-demand-history.zip`; nie zostały przepisane na zielone wyniki.

[Rzeczywisty Windows579](../../output/resume-2026-10-23-reset23-windows579-release-acceptance.json) zaliczył42CPU/46GPU i12 klatek normalnego startu. To lokalny pakiet, bez publikacji i testu na drugim komputerze. Katalog odczytano ponownie:30 hashy wejściowych i92 rekordy z niezmienionymi faktami referencji.
<!-- reset23-minimum-defender:end -->


<!-- reset24-escrow-lifetime:begin -->
### M3/M11 — materiały w toku przy zamykaniu sceny, 24.10.2026

Potwierdzono błąd silnika przy wyjściu z całej sceny: korzeń gruzu opuszcza drzewo przed pracownikiem, chociaż świat nadal zgłasza obecność. Zwolnienie jego zadania próbowało wtedy odtworzyć opłacony składnik w odłączonej puli. Wyjście pracownika zachowuje teraz pokwitowanie, gdy korzeń gruzu już odłączono; usunięcie pojedynczego pracownika z żywego świata nadal oddaje dokładnie oryginalny surowiec. Zachowana scena po ponownym dołączeniu zachowuje pokwitowanie i może bezpiecznie oddać materiał raz.

Ten sam kontrolowany test: przed poprawką30 kontroli/2FAIL z rzeczywistym `get_global_transform`; po poprawce30CPU/31GPU bez błędów. Kandydat581:1 skupiony+7 powiązanych CPU/2GPU PASS; główna integracja3CPU/2GPU PASS. Odczyt i zwroty zachowują dodatnie ID i nie poszerzają formatu zapisu. [Odbiór581](../../output/resume-2026-10-24-reset24-escrow-exit-acceptance.json), [osobny przegląd rzeczywistego kadru GPU](../../output/reset24-escrow-main-visual-review.json). Katalog:30 hashy/92 niezmienione rekordy faktów. To poprawka cyklu życia, bez twierdzenia o rozwiązaniu dawnego przestoju transportu.

Historyczna pełna regresja573 zakończyła391/391 PASS: [odbiór](../../output/resume-2026-10-23-reset22-coherent573-full-acceptance.json). Zamrożona579 ma oddzielną trwającą macierz395; nie jest pełnym wynikiem dla581. Cały plan pozostaje otwarty.
<!-- reset24-escrow-lifetime:end -->


<!-- reset24-fetch-and-preparation:begin -->
### M3/M11 — zmiana miejsca odbioru drugiego składnika, 24.10.2026

Potwierdzono niezależny przypadek: po rezerwacji dwóch składników wolne miejsce odbioru deski zajmuje inny cywil z jawnym rozkazem Stop, chociaż przy tej samej palecie pozostaje inne wolne dojście. Pracownik ponawiał dojście do dawnego pola. Przy dotychczasowym rytmie ponawiania co0.5s sprawdza teraz inny punkt odbioru tego samego zarezerwowanego składnika, zachowując właściciela zadania i dostarczoną rudę. Nie przerywa rozkazu Stop drugiej postaci.

Kontrolowane ID rudy7/deski8: przed zmianą15 kontroli/1FAIL; po19CPU/20GPU PASS. Kandydat583:1 skupiony+8 powiązanych CPU/3GPU; main3CPU/2GPU PASS. Zapis zachowuje każde ID raz i bajty wejścia. [Odbiór583](../../output/resume-2026-10-24-reset24-fetch-access-acceptance.json), [osobny przegląd natywnego kadru](../../output/reset24-fetch-main-visual-review.json). To własny dowiedziony kontrakt, bez twierdzenia, że ustalono przyczynę wcześniejszego naturalnego przestoju V4.

### M1/M11 — zapis czasu przygotowania względem autorskiej reguły

Próba prywatnego600s ujawniła niezgodność stałego limitu starego timera zapisu. Sesja falowa celowo odwzorowuje pozostały czas dyrektora w starym polu spawnera. Walidacja używa teraz większej z wartości300 i zaufanej reguły przygotowania wyłącznie po wcześniejszym potwierdzeniu poprawnej sesji falowej. Format bez fal i stary format wersji1 nadal mają limit300; zgodność obu zegarów, skończone wartości i pozostałe warunki nadal są wymagane.

Ta sama prywatna próba600:6 kontroli/1FAIL przed,11PASS po; domyślne300 także11PASS. Pięć powiązanych CPU, główne3CPU/1GPU i rzeczywisty odczyt zasobów PASS. [Odbiór584](../../output/resume-2026-10-24-reset24-preparation-bound-acceptance.json), [przegląd własnego kadru GPU](../../output/reset24-bound-main-visual-review.json). Domyślne300s, przerwy60s, fale2/4/6 i format zapisów pozostają takie same. Prywatne próby balansu600 mają odrębny zakres; nie uznano ich za ukończoną M1.
<!-- reset24-fetch-and-preparation:end -->


<!-- reset24-combat-contact-current:begin -->

### Okno24 — walka grupowa, poradnik i bieżąca regresja588, 24.10.2026

Wybór podejścia wręcz respektuje zajęte miejsca i zapowiedziane cele ruchu sojuszników. Kontrolowana próba z trzema normalnie przezbrojonymi rycerzami wykazała wspólny cel przed poprawką i trzy różne cele po niej. Mocniejszy osobny test588 potwierdza jednoczesny rzeczywisty kontakt trzech kapsuł Jolt, zadawanie obrażeń i zachowanie dokładnych ID mieczy po Save/Load:35 kontroli CPU i37 GPU. Negatywna kontrola na wcześniejszym module wyboru celu ma2 błędy. Dummy1000HP należy wyłącznie do testu; parametry wrogów produkcyjnych pozostały niezmienione. [Odbiór588](../../output/resume-2026-10-24-reset24-group-contact-acceptance.json).

Poradnik prowadzi przez jedną ręczną partię desek i późniejsze automatyczne zapotrzebowanie stojaka. Poprawiono wyłącznie kamery scen weryfikacyjnych, uwzględniając przesunięcie świata; obejrzano cztery natywne obrazy, a końcowy obraz588 pokazuje wszystkie trzy jednostki ponad HUD. Kandydat poradnika2CPU+4GPU i integracja2CPU+4GPU PASS; [odbiór](../../output/resume-2026-10-24-reset24-automatic-guide-acceptance.json). Dawny pusty kadr został jawnie odrzucony, nie stanowi dowodu wizualnego.

Lokalny wrapper CI10 na dokładnych588 źródłach zaliczył10/10 bez zmiany źródeł; [raport](../../output/resume-2026-10-24-reset24-ci10-current588-acceptance.json). Pełna wcześniejsza macierz573 zakończyła283CPU+108GPU PASS. Zamrożona579 nadal działa osobno; bieżące588 ma przygotowane290CPU+114GPU (404 standardowe zestawy), bez deklarowania wyniku przed zakończeniem. Pięć długich zestawów jest osobną grupą. M1, naturalne zwycięstwo, test drugiego komputera i cały plan pozostają otwarte.

<!-- reset24-combat-contact-current:end -->


<!-- reset25-hold-accepted:begin -->

### M2/M5/M8 — autorska postawa Trzymaj pozycję, 24.10.2026

Wybrani wojskowi kończą rozpoczęty bezpieczny krok, potem walczą wyłącznie w obecnym zasięgu, bez planowania pościgu. Dotychczasowe Stop i Broń punktu zachowują swoje działanie. Postawa ma wersjonowane polecenie27/opcode42, trwały zamiarHOLD6, kontrolę własności i ról oraz odczyt dokładnego wyposażenia. Opcjonalny łucznik używa jednej dostarczonej fizycznej strzały i nie uzupełnia jej przy odczycie. Parametry obrażeń, zasięgów, produkcji i domyślne300/60/2,4,6 pozostały bez zmian.

Kandydat592:25 kontroli prawdziwego miecza/ruchu/Load,19 kontroli łuku i42 kontrole GPU z faktycznie zastosowanymi skalami0.75/1/1.25/1.5 oraz rzeczywistymi kliknięciami. Główna integracja6CPU+2GPU PASS bez zmiany źródeł; końcowy obraz UI identyczny bajtowo z obejrzanym kandydatem. Panel zachowuje pięć dawnych działań obok nowego w dwóch liniach. Powiązana gałąź591 ma dodatkowe14CPU/4UI PASS oraz zachowaną pierwotną porażkę helpera kliknięć; nie jest deklarowana pełną regresją592. [Zakres i ograniczenia](../ai/HOLD_POSITION.md), [odbiór](../../output/resume-2026-10-24-reset25-hold-position-acceptance.json).

Pełne395 dla579 zamknięto285CPU+110GPU PASS. Zamrożone588 nadal wykonuje osobną404 i trzy długie próby naturalne; wyników nie przypisuje się592. Postawa jest autorskim rozwiązaniem Blockhold, bez deklaracji zmierzonej zgodności nazwy/zachowania referencji. Naturalne zwycięstwo, cały M1 i cały plan pozostają otwarte.

<!-- reset25-hold-accepted:end -->


<!-- reset25-long588-and-cold-import:begin -->

### M7/M11 — długie naturalne próby588 i zimny eksport592

Na dokładnym zamrożonym588 zakończono trzy długie zestawy:20 pierwszych gospodarek pojedynczej wyspy,20 archipelagu i pierwszy opłacony obrońca, wszystkie PASS bez zmiany źródeł. [Odbiór](../../output/resume-2026-10-24-reset25-frozen588-natural-long-acceptance.json). To zakres CPU588, osobny od pełnej404, późniejszej postawy592 i zwycięstwa Invasion.

Eksport592 z czystego drzewa ujawnił bootstrap importu muzyki. Zachowano nieudany V1; builder rozpoznaje wyłącznie dokładną sygnaturę WAV/autoload, sprawdza wygenerowane remapy i wymaga czystego ponownego importu. Rzeczywisty błędny autoload jest nadal odrzucany bez ponawiania. V2 rzeczywiście zaliczył42CPU+46GPU i12 klatek zwykłego startu, bez zmian runtime między V1/V2. [Odbiór naprawy](../../output/resume-2026-10-24-reset25-cold-import-acceptance.json). Benchmarki wydajności i drugi komputer pozostają osobnym zakresem; cały plan otwarty.

<!-- reset25-long588-and-cold-import:end -->

## Szybkie CPU CI,26 zestawów

`./tools/run_fast_ci.ps1 -Godot "D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe"` zachowuje20 dotychczasowych zestawów i dodaje6 kontraktów biblioteki: format, wymianę, zewnętrzne zmiany, plik odzyskiwania, zmianę nazwy i kopię. Nie uruchamia GPU ani długich partii. Izolowany637 zaliczył26/26, w tym oba wcześniej zgłoszone Hold; [odbiór](../../output/reset33-fast-ci637-acceptance.json). Są to bieżące wyniki637, historyczne błędy użytkownika pozostają w oryginalnym raporcie. Pełna macierz i kandydaci późniejszych zmian pozostają osobnymi wynikami.

Aktualizacja642: szybkie CI ma28 zestawów, zachowuje poprzednie26 i dodaje format presetów map oraz odrzucenie opóźnionego importu po anulowaniu. Rzeczywisty wrapper na izolowanym642 zaliczył28/28, source_changed=false. [Odbiór](../../output/reset34-fast-ci642-acceptance.json). Nadal wyłącznie headless, a pełna macierz i naturalne partie mają oddzielne raporty.

27.10.2026: test historii projektów przewija zwykły ScrollContainer przed kliknięciem Anuluj i Cofnij. Niezmieniony test646 odtworzył16/5; poprawiony17/0 zachowuje wszystkie16 asercji i dodaje widoczność przycisku. Kod produkcyjny bez zmian. Świeży pierwszy obrońca646 GPU129/0; nie ustala przyczyny historycznego zakończenia bez podsumowania. Odbiór: output/reset35-history-scroll-acceptance.json.

CPU CI30: zachowano wcześniejsze28 zestawów i dodano map_preset_reason_test oraz menu_feedback_test. Rzeczywisty wrapper na zamrożonych646 źródłach przeszedł30/30, w tym oba Hold. Sprawdzono hashe testów/wrappera, raporty, logi i archiwum. Odbiór: output/reset35-fast-ci646-acceptance.json. Bez potwierdzenia GPU i pełnej macierzy.

Laboratorium: końcowy limit testu240→480s po dwóch zwykłychLoad; prędkości/zasoby/asercje bez zmian. RED dostarczył28/35 i nadal przenosił następny składnik. GREEN38CPU/50GPU kończy oba produkty, sprawdza36oryginalnychID, zużycie, zapis/odczyt i rozbiórkę. Kod produkcyjny bez zmian; nie jest to pomiar referencji. output/reset35-laboratory-budget-acceptance.json.

Kamieniołom: pasywne oznaczanie7 etapów zachowuje55s watchdog i wszystkie asercje. Świeża próba46/0 w37.92s. Nie ustala to przyczyny historycznego timeoutu; tamten FAIL pozostaje. Odbiór output/reset35-marker-stages-acceptance.json.

CPU CI37: poprzednie30 zestawów zachowane,7 modeli/projektów map i próby edytora dodane. Pełny wrapper37/37 na zamrożonym672 przeszedł; hashe źródeł,UID,testów,wrappera,logi i archiwum zweryfikowane. Oba HoldPASS. output/reset37-fast-ci672-acceptance.json. Nie potwierdza pełnej471 ani GPU.

CPU CI40: wszystkie wcześniejsze37 zestawów zachowano; dodano map_project_catalog_test,map_project_browser_test,terrain_brush_test. Pełny wrapper40/40 na zamrożonym680; hashe źródeł,UID,testów,wrappera,logi iZIP zweryfikowane. output/reset37-fast-ci680-acceptance.json. Nie potwierdza pełnej476 ani GPU.

Okno38: rzeźbienie3D690 odebrane8CPU5GPU,52CPUray,40PNG hashów i21obejrzanych obrazów. Dodawanie tylkoAIR, erase/paint tylko istniejącego terenu, sześcian/kula1/3/5/7, wspólne64Undo/Redo i atomowy limit4096. Kamera obrót/pan/zoom/FOV-aspect-fit, zachowanie ujęcia po przebudowie. Początkowe promienie Jolt poza fazą fizyki odrzucono; kolejka poprawiona przechodziła7CPU5GPU, ale dodatkowyRED wykazał2 błędy dwóch kliknięć przed następną fizyką. Finalnie bezpieczny promień przechodzi dokładną wyświetlaną siatkę, zakończone gesty są synchroniczne, tylko przebudowy siatki łączą się w tle. Wszystkie stare raporty zachowano. output/reset38-spatial-sculpt-acceptance.json; pełny484 kontroler106372 uruchomiony osobno, nie wynik484PASS. MapProjectv1/metadane i gameplay bez migracji.

Okno38 M0/M10: metadata materiałów3biomów: wspólny shader Castle Story/Terrain/Terrain 2 MultiTrans,10deklaracji,15Texture2D-lokatorów2048²/12mipów/DXT5. Main/Normal/Trans scale(1/16,-1/16), pozostałe(1,1), bez wniosku o układzie atlasu lub kolorze. PlayerSettingsbundle1.0/Unity5.6.5f1 nie dowodzą wersji gry1.1.10a.16nowych/721wszystkichPythonPASS, indeks38raportów80źródeł, powtórny odczyt identyczny. output/reset38-python-biome-materials-result.json. Nie kopiowano pikseli/programów shaderów/modeli ani zapisów. Główne690 bez zmiany runtime; pełny484 kontroler106372 trwa. Windows690 niezależnie odebrany139CPU154GPU376PCK12klatek14obrazów, output/reset38-windows690-release-acceptance.json; README wskazuje ten pakiet.


Okno39: zamrożony przestrzenny690 zakończył pełną regresję484/484PASS (338CPU141GPU5long); niezależnie sprawdzono źródła, UID, części raportów, logi, skróty PNG i CRC/SHA archiwum. output/reset39-frozen690-full-verification.json. Poprawka zachowania materiału690 ma odrębny odbiór1CPU1GPU i Windows690v2140CPU155GPU (14 obejrzanych obrazów), output/reset39-windows690-material-return-release-acceptance.json. Nowe przestrzenne znaczniki692:4CPU4GPU,33PNG/8 nowych obejrzanych obrazów, output/reset39-spatial-markers-acceptance.json. Kryształ, cztery starty, drzewa, włókna, kotwy, wejście wrogów i usuwanie na górnej ścianie; wspólna historia i formatv1. Pełne486 oraz eksport692 uruchomiono oddzielnie, wynik jeszcze nieodebrany. M0:3 kompletne przepływy pakowanego UV i poleByte,12 nowych/733 wszystkichPythonPASS,39 raportów80 źródeł; aktywne powiązanie enumu i wygląd biomów nadal nieustalone. Cały plan pozostaje otwarty.


## Window39 current698 reconciliation

Native698 static own object art is accepted4CPU4GPU: orbit-only Models checkbox, seven authored objects/eighteen mesh instances/twelve shared groups; edit modes use pins. No actor scene instantiation, AI or colliders; fitting uses logical marker positions instead of headless renderer readback. Native695 brush feedback is accepted4CPU4GPU: green add/red remove/yellow paint prospective and held cells, release commits once, Escape cancels; render-only feedback never mutates history. These are own Blockhold assets, not reference appearance.

Latest verified standalone Windows remains695 (186CPU203GPU378PCK12normalframes16image content reviews), which includes brush feedback but predates698 object models. Compiled698v1 and diagnosticv2 fail one of200 CPU assertions: expected model top>23.8, observed22.66, despite strict enclosure and all projected corners passing. Under diagnosis; neither package is accepted. Original failures preserved.

Inventory698490 is not490PASS. Full692486 remains separate/running; frozen690484/484 independently verified. M0 now767PythonPASS,41reports80sources; column metadata verified statically, active rendering and reference version unverified. No MapProjectv1 schema change.


M10/M11 okno40:699 naprawia pełny Transform3D skompilowanych modeli bez instancjonowania encji (5CPU4GPU); Windows699 niezależnie odebrany201CPU219GPU380PCK12klatek17obrazów, oryginalna asercja wysokości zachowana.701 dodaje wspólne skróty historii warstwy/3D, ochronę tekstu i anulowanie trzymanego gestu (4CPU4GPU, cztery skale i obrazy). Zamrożony692486/486PASS niezależnie sprawdzony; nowy pełny701493 dopiero trwa. M0 pozostaje767Python/41raportów80źródeł; cały plan otwarty.


Okno40 dalsze M10/M11:705 pobiera materiał z dokładnie wyświetlanej siatki bez zużywania historii (4CPU4GPU, cztery nowe obejrzane obrazy);703 pokazuje konkretne naprawy po dwóch rzeczywistych porażkach mapy i ukrywa HUD/tooltip w ładowaniu (4CPU2GPU,12obrazów8bezpośrednio+4identyczne). Wstępne porażki i pierwsze zielone wyniki z wykrytą wadą wizualną zachowano. Windows705 niezależnie odebrany246CPU268GPU380PCK12klatek21obrazów. Bieżący497 to tylko inwentarz; pełny starszy701493 nadal trwa. M0:797Python/43raporty80źródeł, bez przypisania px do średnicy wokseli lub niepotwierdzonej wersji referencji. Kandydat709 zapisuje jawne reguły próby w odrębnym formaciev2, ale jeszcze nie jest odebrany ani wdrożony do głównego kodu.


### Okno40 — kandydat709, stan częściowy

Opcjonalne reguły próby projektu są zamrożone w output/reset40-map-project-rules-numeric-manifest.json.8 zestawów CPU przeszło;5GPU kończy się kolejno pod wspólną blokadą. Osiem rzeczywistych obrazów nowego selektora w skalach75/100/125/150% obejrzano. Początkowy kandydat miał2PASS6FAIL z powodu numerycznego JSON i typowanego Array.has; wszystkie porażki i wtórne ScriptErrors zachowano. Poprawiona walidacja nadal odrzuca boolean, ułamki, obce profile i nadmiarowe pola. Bez jawnego wyboru pozostaje dokładny formatv1; jawny wybór korzysta z v2. Nie oznacza to ukończenia M10. Eksport reset40-windows709-project-rules-v1 jest osobnym kandydatem; README pozostaje przy odebranym705. Weryfikator przyszłego odbioru: .godot/accept_reset40_map_project_rules.py, uruchomić dopiero po5/5GPU.


### Odbiór709 — reguły próby projektu

Zakończono8CPU5GPU i przegląd8 nowych rzeczywistych obrazów. Źródła709, UID658, części raportów, logi, obrazy oraz ZIP sprawdzono niezależnie; pierwotne1RED i kandydat2PASS6FAIL zachowano z wtórnymi ScriptErrors. Raport output/reset40-map-project-rules-acceptance.json.500 jest tylko inwentarzem347CPU148GPU5długich. Skompilowany709v2 ma271CPU PASS; GPU, normalny start i niezależny odbiór są osobne. README705 pozostaje aktualnym odebranym pakietem. M10 i cały plan nadal otwarte.


### Okna41/42 — generator714 i pełny709

714 tworzy edytowalny projekt z istniejącego ziarna/układu bez zmiany parametrów generatora. Potwierdzenie, praca w tle, anulowanie z zachowaniem Redo, ochrona nowszego szkicu, pełne znaczniki, plik/3D/rzeczywista próba i powrót odebrane7CPU4GPU/16obrazów; output/reset42-generated-project-acceptance.json. Windows714 odebrany290CPU318GPU386PCK12klatek27obrazów. Pełny starszy709 zakończył500/500PASS i ma niezależną weryfikację źródeł/UID/raportów/logów/PNG/ZIP: output/reset42-frozen709-full-verification.json. Nowa pełna714503 (349CPU149GPU5długich) kontroler107540 trwa osobno;503 to jeszcze nie503PASS. M0:811Python44raporty80źródeł,7pełnych przepływów podglądu i10typów pól; lokalna skala i parametr _Radius nie dowodzą śladu w świecie. Wbudowany atlas level20 pozostaje eksploracją. Cały M10 i plan pozostają otwarte.


2026-10-30 window42 M0:852Python PASS,46 accepted metadata reports,82 fingerprinted sources. Report45 reads selected level20 AtlasComponent116 (592bytes,15 terrain rows,12 VisualEntry descriptors,padding2048/8/0); report46 verifies15 complete lookup/cache/callback method flows and22 typed fields. No texture pixels, shader behavior, active runtime atlas or1.1.10a claim. Acceptance output/reset42-python-atlas-lookup-result.json; earlier evidence preserved. Native714503 matrix remains separate and running. Candidate718 original Blockhold surface palettes are not yet accepted/promoted.


2026-10-30 window42 MAIN718 accepted:6CPU3GPU24newactualimages; original prototype upper Dirt palettes Lato/Pustynia/Zima, strict projectv3/sourcev2 and exact default legacy envelopes. Real private save restore/corrupt preflight, frozen file/browser/3D/trial/return, unchanged physics and other colors. Windows718 independently318CPU352GPU388PCK12normalframes33contentimages(20direct13exact-byte714), source/PCK/harness/PNGCRC+decoded scanlines/ZIPCRC+allentrySHA verified. Acceptance output/reset42-biome-caps-acceptance.json and output/reset42-windows718-release-acceptance.json. Full714503 remains separate and running; current718506 inventory only. Camera occlusion found at125/150has separate722 candidate, no main promotion yet. No fullbiome/referencepixel/secondPC/fullparty/M10/wholeplan claim.


2026-10-30 window42 MAIN722 accepted6CPU3GPU34imageintegrity(18direct16exact-byte718): actual authored starter neighborhood frames into largest HUD-free rectangle at75/100/125/150percent, frustum math and manual-target guard. No procedural overview, physics/source/palette/save-isolation changes. output/reset42-authored-view-acceptance.json. Initial mixed-indent parser failure preserved. Windows722v1newfixture lacked Stone and preflight correctly refused start;v2same runtime corrects onlyfixture, acceptance pending. Windows718 independently accepted remains current package. Full714503running, latest722509queued on original714handle+creationtime+terminal report guard. No fullbiome/M10/wholeplan claim.


Window42 quota stop: primary91used/9remaining, nextresume2026-10-30T16:19:24Z. MAIN722 native6CPU3GPU accepted; Windows722v2builder terminal538CPU576GPU but independent acceptance still pending, README718 retained.13changed smoke images viewed/23same718 verified; normal frames/source/PCK/ZIP remain gated. M0 classification873Python47reports82sources independently accepted. Full714503 running; full722509 waits original714handle+creationtime+terminal report. All jobs/results retained; wholeplan remains open.


2026-10-30 Window43 MAIN724 accepted14CPU(includes one natural long)6GPU,6direct actualPNG reviews. Deterministic same-final-fixture oldruntimeRED10/2; finalCPU14/0 GPU15/0. NaturalCPU128/0 GPU125/0 at original bounds/speed/no grants, exact sword244/246 and originalactorIDs preserved. Typed failed observation fixture and initial inferredbool import failure retained. Full714503 independently allPASS; full722508/509 independently verified with originalfailure diagnostics. Full724511 and Windows724 running, no full511/export724/wholeplan claim.


01.11.2026 okno44: pełny724511(354CPU152GPU5długich) niezależnie zweryfikowany, Windows724 odebrany538CPU576GPU390PCK37obrazów13direct24same722; pierwotny ZIP dowodów z powtórzoną identyczną nazwą zachowano, nowy unikalny ZIP i raportv2 są kanoniczne. MAIN726 publikuje ludność i szczegóły HUD po kompletnej transakcji Load również w pauzie/klatce fizyki; RED12/2, GREEN12/0CPU13/0GPU, odbiór8CPU3GPU6obrazów. Pełny726513 i eksportWindows726 trwają. Cały plan, pełne docelowe partie i drugi komputer pozostają otwarte.


01.11.2026 Window44 MAIN7285CPU3GPU6directPNG accepted; samefixtureRED9/3, GREEN9/0CPU10/0GPU,64columns/1ms retained. Inventory515 metadata repaired in canonicalacceptance-v2 with originalwrong726path/duplicate testnames preserved; restored726 byte-identical from priorarchive, real728source/results unchanged. M0898Python48reports84sources accepted: staticselected1.1.10a.98ca, runtimeunobserved. Windows726538CPU576GPU390PCK37images13direct24same724 independently accepted. Full726513 and freshnaturalTraining726CPU still independent running.


02.11.2026 okno44: Windows728 niezależnie odebrany538CPU576GPU390PCK12klatek37obrazów(16direct21same726); źródła/UID/PCK/ZIP/PNG zweryfikowane, cały harness722 zachowany. Początkowe nietrafne przypisanie identyczności normalnej klatki odrzucone przed odbiorem; oryginalny weryfikator zachowano, nowy obraz obejrzano bez zmiany produktu. README wskazuje728. Świeży pełny naturalny Trening726 CPU odebrany195/0 VICTORY3fale6wrogów,kryształ100,time1,900s/90s,oryginalni8pomocników,rzeczywista płatna gospodarka i Save/Load. Pełne726513 i zakolejkowane728515 pozostają osobne i nieukończone. Cały plan otwarty.


02.11.2026 M2/M7: MAIN729 usuwa tworzenie pełnych tablic komórek podczas samego liczenia dokładnej trasy dla formacji. Ten sam AStar, reguły wyjścia z palety i pamięć braku drogi. Odbiór output/reset44-group-scale-acceptance.json:10CPU2GPU2obrazy, nowy test27/0, dwa porównania361/0 z identycznym przypisaniem miejsc dla1/10/50/100/256jednostek. Kontrolowane mediany50:63,663→37,675ms,256:167,770→142,565ms na współdzielonym obciążeniu; bez odbioru FPS/M7, nadal konieczne dalsze ograniczenie kosztu dużych grup. Pierwszy fixture miał błąd argumentów i logi zachowano; brak nowej metody1/1 nie jest dowodem błędnych dawnych tras. Dokument docs/ai/GROUP_ROUTE_PREFLIGHT_COST.md. Inwentarz729516 tylko357CPU154GPU5long; Windows728 i pełne726513/zakolejkowane728515 to wcześniejsze fingerprinty. Cały plan otwarty.


02.11.2026 okno45: pełny zamrożony726513/513(355CPU153GPU5long) i728515/515(356CPU154GPU5long) niezależnie zweryfikowane względem dokładnych inwentarzy, źródeł/UID, każdej części raportu i logów, skrótów obrazów oraz pełnych CRC/SHA archiwów. Raporty output/reset45-frozen726-full-verification.json i output/reset45-frozen728-full-verification.json. Nie oznacza to ponownego obejrzenia każdego historycznego obrazu ani całej partii/całego planu. Główny729 ma późniejszą optymalizację10CPU2GPU. Kandydat porcjowania grup pozostaje osobny i nieodebrany: CPU39/0, lecz fizyka50 jednostek ujawniła blokady ruchu i jest nadal naprawiana.
