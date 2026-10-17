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

Aktualnie w głównym kodzie jest 285 zestawów: 213 headless, 70 GPU i 2 długie benchmarki.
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
[Opis](CAMERA_KEYBINDINGS.md), [wyniki](output/m8-camera-keys-acceptance.json).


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
[Opis](UI_SCALE_SETTINGS.md), [wyniki](output/m8-ui-scale-acceptance.json).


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
ich wejścia. [Opis](REFERENCE_HARVEST_WORK.md),
[dane](output/m0-installed-plant-work.json),
[testy](output/m0-reference-work-tests.json).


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
[Pełna tabela i ograniczenia](REFERENCE_DIRECT_CATALOG.md),
[receptury](output/m0-installed-direct-recipes.json),
[zestawy/menu](output/m0-installed-recipe-bundles.json),
[testy](output/m0-reference-catalog-tests.json).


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
[Opis i tabela](REFERENCE_MODE_PRESETS.md),
[dane](output/m0-installed-mode-presets.json),
[testy](output/m0-reference-mode-tests.json).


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
[Opis](REFERENCE_CHARACTER_PREFABS.md),
[dane](output/m0-installed-character-prefabs.json),
[testy](output/m0-reference-character-tests.json).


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
[Opis](REFERENCE_GEAR_PREFABS.md), [dane](output/m0-installed-gear-prefabs.json),
[testy](output/m0-reference-gear-tests.json).


### Pełna regresja CPU/GPU po wznowieniu 15.10.2026

Zakończono 191 zestawów headless i 54 GPU: 245 profili PASS, 0 FAIL.
Oba kompletne przebiegi mają source_changed=false. Profile użytkownika
były izolowane; dwa osobne długie benchmarki nie były uruchamiane ponownie.
Czytniki referencji przeszły niezależnie końcowe 52 testy Python. Work
oczekuje na zdarzenie animacji, a guard 2000 ms nie jest czasem receptury;
raport pozostawia czas null. [Pełna akceptacja](output/resume-2026-10-15-reset2-acceptance.json),
[testy czytników](output/m0-reference-final-tests.json).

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
[Opis](LARGE_RECIPE_INPUTS.md), [wyniki](output/m3-large-inputs-acceptance.json).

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
[Opis](RECIPE_BUNDLES.md), [wyniki](output/m3-bundles-acceptance.json).


### M0 — 23 semantyczne definicje sprzętu i znaczenie Protection

Metadane `Apparence` zawierają jawne MeleeDamage/RangeDamage, Protection,
bonusy staminy i inne ilości. Odczytano 23 definicje bez wykonywania `$type`
lub delegatów. Sword24, Bow36 i Crossbow70 są zapisanymi statystykami,
nie pomiarem końcowych ciosów. Getter walki wręcz stosuje minimum12,
mnożnik reguł i poziomu. Protection trafia do bonusu maksymalnego HP,
nie procentowej redukcji. Pozostawiono efektywne obrażenia/HP runtime null.
Wszystkie czytniki: 68 testów PASS; źródła i lokalizatory w raporcie.
[Opis](REFERENCE_SEMANTIC_STATISTICS.md),
[fakty](output/m0-installed-semantic-statistics.json),
[testy](output/m0-reference-semantics-tests.json).


Rozszerzenie odczytu sprzętu: opcjonalne `--all-equipment` potwierdziło
komponenty tych samych 23 kluczy, również ArtificerShot/ThrowableBomb/
WarlockBlast i narzędzi cywila. Domyślny zakres 8 zachowano. Power,
zasięgi i AmmoCount pozostają polami prefabów; nie zastępują efektywnych
obrażeń ani stanu po wyposażeniu. Końcowa regresja czytników: 70 testów
PASS. [Fakty](output/m0-installed-expanded-gear-prefabs.json),
[testy](output/m0-expanded-gear-tests.json),
[opis](REFERENCE_SEMANTIC_STATISTICS.md).


M0: dodatkowo zweryfikowano warunkową inicjalizację HP z maksimum przy
pustym timestampie obrażeń i korektę bieżącego HP/staminy przy zmianie
maksimum: clamp(current+new_max-old_max,1,new_max). Nie przypisano runtime
zdrowia na podstawie prefabowego HP3. Końcowy komplet czytników: 73 testy
PASS. [Opis](REFERENCE_SEMANTIC_STATISTICS.md),
[testy i hashe](output/m0-health-initialization-tests.json).


### Trzeci reset — pełny punkt kontrolny i modele M8

Zakończono 195 profili CPU i 57 GPU na wspólnym, niezmiennym źródle.
Początkowa CPU miała jeden błąd otwarcia diagnostycznego JSON rejestru;
sprawdzenie dostępu i ponowny profil bez zmiany źródła przeszły. Dokładnej
przyczyny nie ustalono; pierwotny błąd zachowano. Zbiorcza akceptacja:
252 PASS, 0 FAIL. Dwa osobne długie benchmarki nie były powtarzane.
[Pełny punkt kontrolny](output/resume-2026-10-15-reset3-acceptance.json).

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
[Opis](HUMANOID_RIG.md), [wyniki](output/m8-humanoid-acceptance.json).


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
[Opis](AUTOMATIC_TARGETING.md),[wyniki](output/m5-auto-targeting-acceptance.json).


### Końcowa kontrola współdziałania trzeciego okna

Po wszystkich zmianach przeszły dodatkowo dwa profile aktualnego kodu:
42 składniki w fizyce CPU oraz rozwinięty zestaw receptur w GPU, z obecnym
zapisem jednostek i kopertą v25. Oba source_changed=false. Porównanie
377 hashy aktualnych plików jest zgodne z końcową fizyką/integracją i
ostatnim przebiegiem wydzielonego sterowania celami. Źródła wszystkich
73 testów czytników również zgadzają się z zapisanym raportem. Bez nowego
pełnego przebiegu 259 zestawów i bez ponawiania dwóch długich benchmarków.
[Punkt kontrolny okna](output/window3-checkpoint.json),
[integracja](output/window3-final-integration.json).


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
