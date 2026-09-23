# Blockhold: PoC wokseli, destrukcji i nawigacji pracownika

Gotowy projekt dla Godot 4.4+ z wbudowanym Jolt. Zweryfikowano w lokalnym Godot 4.7.2. Wystarcza zwykły edytor; wersja .NET nie jest wymagana.

## Uruchomienie

1. Otwórz `project.godot` w Godot.
2. Sprawdź **Project Settings > Physics > 3D > Physics Engine = Jolt Physics**. Projekt już zawiera to ustawienie. Po zmianie silnika zapisz i zrestartuj edytor.
3. Otwórz `scenes/main.tscn` i naciśnij **F6**, albo **F5**, ponieważ scena jest już ustawiona jako główna.
4. Domyślnie uruchamiają się **schody z pracownikiem**. **PPM** na górną powierzchnię złotego bloku na końcu podestu wysyła kapsułkę do celu. **LPM** na pomarańczowy stopień przed nią przerywa trasę i natychmiast anuluje ruch. **R** resetuje układ.
5. **1** wybiera wieżę, **2** pełny chunk 16×16×16, **3** schody. **Spacja** usuwa podstawę wieży. W drzewie **Remote → VoxelWorldManager/Debris** można obserwować powstawanie 34 ciał (24+10) i ich uśpienie. Generowanie lootów nie należy do tego PoC.

## Architektura

```text
Main (Node3D)
├── WorldEnvironment
├── Sun (DirectionalLight3D)
├── Camera3D
├── Ground (StaticBody3D, warstwa 1)
│   ├── MeshInstance3D
│   └── CollisionShape3D (BoxShape3D)
├── VoxelWorldManager (Node3D, voxel_world_manager.gd)
│   ├── StructuralIntegrityManager (Node, structural_integrity_manager.gd)
│   ├── VoxelPathfinder (Node, voxel_pathfinder.gd)
│   ├── WorkerAI (CharacterBody3D, worker_ai.gd; origin = stopy)
│   │   ├── MeshInstance3D (CapsuleMesh)
│   │   └── CollisionShape3D (CapsuleShape3D)
│   ├── Chunk (Node3D)
│   │   ├── MeshInstance3D (ArrayMesh)
│   │   └── StaticBody3D (warstwa 2)
│   │       └── CollisionShape3D (ConcavePolygonShape3D)
│   ├── PendingMesh (MeshInstance3D, bez kolizji)
│   └── Debris (Node3D)
│       └── DebrisBlock (RigidBody3D, debris_block.gd, warstwa 3) × N
│           ├── MeshInstance3D (współdzielony BoxMesh)
│           └── CollisionShape3D (współdzielony BoxShape3D)
└── HUD (CanvasLayer)
```

Statyczny voxel nie ma własnego węzła. Jest bajtem w `PackedByteArray` (4096 komórek), indeksowanym `x + 16 * (z + 16 * y)`. ID zgodnie z GDD: powietrze 0, ziemia 1, skała 2, ruda żelaza 3, kryształ 4. Na potrzeby testu złota podpora wykorzystuje ID 4. Komórka `(x,y,z)` zajmuje przestrzeń od `(x,y,z)` do `(x+1,y+1,z+1)`, jej środek to `Vector3(cell) + Vector3.ONE * 0.5`.

**Greedy meshing:** skanujemy granice warstw wzdłuż trzech osi. Ściana powstaje wyłącznie między bryłą i powietrzem. Łączymy prostokąty o tym samym ID i kierunku normalnej. Pełny jednorodny chunk ma 6 quadów / 12 trójkątów; voxele wewnętrzne nie dostają żadnej geometrii. Granice dwóch różnych, ale nieprzezroczystych materiałów również są pomijane. Zamknięta pusta komora ma własne ściany; ten mesher nie wykonuje dodatkowego wyszukiwania widoczności z kamery.

**BFS:** początek to wszystkie zajęte komórki y=0, które w tej scenie dotykają stałego podłoża. Przejście używa sześciu sąsiadów, również w dół i w bok. Bloki nieodwiedzone tracą podparcie. Kontakt po krawędzi lub narożniku nie przenosi podparcia. Koszt O(V+E), pamięć O(V), brak rekurencji i przesuwania kolejki przy każdym odczycie. To model połączeń; nie liczy wytrzymałości materiałów, ugięcia ani momentów sił. Nawis połączony z dowolną podporą pozostaje stabilny.

**Transakcja zawalenia:** wejście gracza trafia do kolejki, realizowanej w `_physics_process`. Najpierw usuwamy bloki w danych, uruchamiamy jeden BFS, przenosimy odłączone voxele do bufora oczekującego i jednokrotnie zastępujemy statyczny mesh oraz jego kolider. Potem tworzymy fizyczne klocki, maksymalnie 24 co 0,05 s, od dołu. Kolejne kliknięcie podczas zawalenia jest poprawnie obsługiwane. `PendingMesh` utrzymuje widoczność jeszcze nieaktywowanych bloków; nie ma kolizji ani roli podpory. To świadome uproszczenie kaskady w PoC.

**Fizyka:** dokładny środek i orientacja voxela są przeliczane przez `global_transform`; `top_level=true` uniezależnia gruz od późniejszych transformacji rodzica. Fizyczne klocki są sześcianami 1 m i mają masę 2 kg. Jolt może je automatycznie uśpić; dodatkowo kod ustawia `state.sleeping=true` po 0,5 s kontaktu i małej prędkości liniowej oraz kątowej. Nie ustawiamy `freeze`: gruz może zostać obudzony przez inne ciało. Gruz pod globalnym y=-30 jest usuwany (Kill-Z). `IsKinematic` z GDD to termin z innego silnika, a nie właściwość Godota.

## Połączenie ręczne w edytorze

Scena w repozytorium jest kompletna. Przy odtwarzaniu jej w innym projekcie zachowaj powyższe nazwy węzłów, bo skrypty korzystają ze ścieżek `$Chunk/...`, `$PendingMesh`, `$Debris`, `$StructuralIntegrityManager`.

- Podłącz `voxel_world_manager.gd` do `VoxelWorldManager`, a `structural_integrity_manager.gd` do jego dziecka `StructuralIntegrityManager`. Trzeci skrypt jest instancjonowany w kodzie; nie trzeba przygotowywać osobnej sceny gruzu.
- Dzieci menedżera świata pozostaw z transformacjami jednostkowymi. Menedżer w gotowej scenie ma pozycję `(-8,0,-8)`, skalę `(1,1,1)`; podłoże ma rozmiar `(40,1,40)` i środek `(0,-0.5,0)`, więc jego górna powierzchnia jest na y=0. Nie skaluj rodziców fizyki. Obrót wokół Y jest możliwy, jeśli cały fundament nadal pokrywa podłoże.
- `Ground`: collision layer 1, mask 3. `Chunk/StaticBody3D`: layer 2, mask 3. W Inspectorze liczby te oznaczają przyciski warstw; zapisane bitmaski to odpowiednio `1/4` i `2/4`. Gruz ustawia layer 3 i mask 1+2+3 w kodzie.
- Static mesh i static collision pozostaw puste: powstaną po uruchomieniu. `PendingMesh` musi pozostać bez kolidera.
- Dodaj aktywną kamerę, światło i środowisko. Input Map nie wymaga konfiguracji: demonstrator obsługuje zdarzenia klawiatury i myszy bezpośrednio.

## Nawigacja i WorkerAI (Filar 2)

`VoxelPathfinder` przechowuje `AStar3D` i własny snapshot danych. Punkt grafu oznacza **solidny blok pod stopami**, a nie powietrze zajmowane przez kapsułkę. Jest chodzalny, gdy dwie komórki nad nim są puste. Pozycja stóp to `(x+0.5,y+1,z+0.5)`. ID punktu jest identyczne z indeksem voxela i pozostaje stabilne po zmianach. W tym jednym chunku przestrzeń poza granicą jest powietrzem dla kontroli prześwitu; podparcie musi być wewnątrz siatki.

Połączenia są dwukierunkowe, tylko w czterech kierunkach XZ, z różnicą wysokości -1, 0 albo +1. Przekątne, skok przez lukę i różnica dwóch poziomów nie są dozwolone. Przy schodku sprawdzamy dodatkowo trzecie pole nad **niższą** podporą: kapsułka najpierw podnosi się, a potem przechodzi nad stopniem. Dzięki temu nie przenika przez schodek ani niski sufit, mimo że oba końce krawędzi mogłyby osobno spełniać podstawowy warunek chodzalności. AStar korzysta z domyślnych odległości euklidesowych, bez ścieżek częściowych i bez wybierania najbliższego punktu przez ścianę.

`rebuild(voxels)` wykonujemy tylko przy generowaniu/resetowaniu mapy. `update_cells(voxels, changed_cells)` kopiuje wyłącznie zmienione bajty, a dla każdej zmiany `(x,y,z)` sprawdza najwyżej cztery podpory w tej samej kolumnie: y, y-1, y-2 i y-3. Ostatnia zależność dotyczy prześwitu schodka. Po aktualizacji punktów odtwarzamy tylko ich incydentne krawędzie, również do niezmienionych sąsiadów. Powtarzające się komórki są scalane. Statystyka `last_update_cell_count` pokazuje liczbę kandydatów. Duże zawalenie z natury aktualizuje większy obszar.

Świat przekazuje **wszystkie** faktycznie usunięte komórki: te wykopane i odłączone przez BFS. `PendingMesh` i fizyczny gruz nie są podłożem nawigacyjnym. Po zakończeniu całej aktualizacji pathfinder emituje jeden `graph_changed`. Pracownik sprawdza pozostałe punkty **oraz krawędzie** swojej trasy, włącznie z aktualnie wykonywanym krokiem. Utrata trasy zeruje prędkość i anuluje ruch w miejscu; odległa zmiana nie przerywa poprawnej trasy. Priorytet fizycznego przetwarzania pracownika to 10, a świata 0, więc zmiany mapy są zatwierdzane przed kolejnym krokiem agenta.

Przy ręcznym montażu:

1. Dodaj `VoxelPathfinder` i `WorkerAI` jako dzieci `VoxelWorldManager`, z nazwami jak w drzewie i odpowiednimi skryptami.
2. Kapsułka: wysokość 1.7 m, promień 0.28 m. Mesh i shape ustaw lokalnie na `(0,0.85,0)`, dzięki czemu origin pracownika oznacza stopy.
3. Wywołaj `worker.configure(pathfinder, self)` w `_ready()` świata, a po wypełnieniu danych `pathfinder.rebuild(voxels)` i `worker.reset_to(Vector3i(2,0,8))`.
4. Po usunięciu bloków i BFS wywołaj `pathfinder.update_cells(voxels, changed_cells)`. Lista musi uwzględniać też wszystkie oderwane bloki, przed uruchomieniem ich fal fizyki.
5. PPM trafiający w statyczny blok przekazuje jego koordynaty do `worker.move_to(cell)`. LPM nadal wykopuje. Gotowy `VoxelWorldManager` zawiera te zmiany oraz obsługę resetu i wyboru demonstratora.

Test ręczny: **F5 → PPM na złoty blok → LPM na pomarańczowy stopień, zanim pracownik do niego dojdzie**. W HUD pojawi się „Droga przerwana — ruch anulowany”. Po R ponów marsz bez niszczenia, a następnie kliknij PPM na początkowy blok: kapsułka zejdzie po schodach. Zmiana celu w połowie kroku zachowuje bieżący odcinek i przelicza dalszy od następnego środka; nie teleportuje. Nowy niedostępny cel nie zastępuje poprzedniego polecenia.

To świadomie **kinematyczny demonstrator nawigacji**: pozycja przesuwa się z prędkością stałą `move_toward`, bez `move_and_slide`, grawitacji i kolizji z dynamicznym gruzem. Węzeł CharacterBody3D jest gotowy do późniejszego kontrolera fizycznego; warstwy/maski na razie wynoszą 0. Jeśli podłoże zniknie dokładnie pod pracownikiem, zatrzyma się w bieżącej pozycji. Jeśli zniknie aktywna krawędź w połowie kroku, nie będzie sam teleportował się na inny fragment grafu; demonstrator można odtworzyć klawiszem R. Siatka, jej prześwity i kontrola trasy są źródłem prawdy dla tego etapu.

Aktualizacja grafu i zapytania A* działają synchronicznie na głównym wątku: dla jednego chunka i pojedynczego pracownika lokalna zmiana nie uzasadnia współdzielenia mutowalnego AStar3D z wątkiem roboczym. Wielochunkowy świat i wielu agentów wymagają osobnych snapshotów/wersji grafu i planowania budżetu zapytań.

## Testy i zakres

Automatyczne testy można uruchomić przez `godot --headless --path . --script res://tests/voxel_poc_test.gd --log-file .godot/poc-tests.log` po pierwszym imporcie projektu w edytorze. **175 sprawdzeń zakończyło się sukcesem w Godot 4.7.2 z Jolt.** Testują BFS (w tym most na dwóch podporach, połączenie biegnące w dół i kontakt po przekątnej), greedy meshing, granice materiałów, kolejność trójkątów, transakcję statyczne/dynamiczne, fale 24+10, dokładne położenie po obrocie/przesunięciu świata, kontakt z podłożem, uśpienie i ponowne obudzenie gruzu. Podglądy w `output/` pokazują scenę przed zniszczeniem i trzy sekundy po nim.

Testy nawigacji: `godot --headless --path . --script res://tests/navigation_poc_test.gd --log-file .godot/navigation-tests.log`. **247 sprawdzeń przeszło w Godot 4.7.2**: reguły ruchu, krawędź pod sufitem, odsłonięte niższe podparcie, 36 losowych paczek zmian porównanych z pełną przebudową, chodzenie w obu kierunkach, zmiana celu bez teleportacji, przerwania i integracja z zawaleniem. Poprzednie 175 sprawdzeń meshingu/BFS/Jolt nadal przechodzi. Dodatkowo zweryfikowano pełny przepływ zdarzeń myszy w wyrenderowanej scenie: PPM → raycast → ruch → LPM → lokalna aktualizacja → anulowanie. Zrzuty `output/navigation-start.png`, `navigation-walking.png` i `navigation-interrupted.png` pokazują przebieg.

Ten etap obejmuje **jeden chunk**, demonstrator destrukcji, sześcienny gruz, dynamiczny A* i nawigację jednego pracownika. RLE/delta-save, streaming, blueprinty, kolejka zadań/rezerwacje, wydobywanie przez AI, obrażenia oraz nieregularne modele gruzu pozostają na kolejne iteracje. Fale ograniczają koszt jednorazowego tworzenia ciał, ale nie ustanawiają limitu wszystkich aktywnych ciał. Zawalenie wszystkich 4096 bloków nadal wymaga budżetu fizyki, poolingu lub łączenia gruzu na etapie produkcyjnym.

Dalsza architektura: `WorldManager` zarządza słownikiem chunków, a obecny bufor/mesher przenosimy do `VoxelChunk`. Próbkowanie ścian musi odczytywać sąsiadujące chunki; po edycji na granicy oznaczamy oba jako brudne. Spójność musi przechodzić przez granice chunków. `y=0` lokalnego chunka **nie jest** uniwersalnym fundamentem: dla latających wysp należy zdefiniować jawne kotwice lub stabilny rdzeń wyspy. Tylko tablice robocze i wyniki meshingu/BFS mogą trafić na wątki robocze; zmiany sceny i fizyki wracają na wątek główny z kontrolą wersji danych.

Dokumentacja API: [ArrayMesh](https://docs.godotengine.org/en/stable/classes/class_arraymesh.html), [RigidBody3D](https://docs.godotengine.org/en/stable/classes/class_rigidbody3d.html), [Jolt Physics](https://docs.godotengine.org/en/stable/tutorials/physics/using_jolt_physics.html), [AStar3D](https://docs.godotengine.org/en/stable/classes/class_astar3d.html).
