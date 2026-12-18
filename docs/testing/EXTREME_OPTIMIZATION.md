# Pula surowców, kolizje RID i porcjowanie nawigacji

Zmiany są wdrożone w projekcie, zweryfikowanym w Godot 4.7.2 z Jolt.
Nie wymagają nowego Autoloada ani ręcznego podłączania scen. Świat tworzy
`DebrisPool` podczas ładowania. Dotychczasowe wywołania `spawn_debris()`
w kopaniu, rąbaniu, walce, rzemiośle i upuszczaniu ładunku korzystają z puli.

## Kod i drzewo sceny

- [DebrisPool](../../scripts/economy/debris_pool.gd): prewarm, stała liczba ciał, kolejka
  nadmiarowych dropów i limity aktywacji.
- [DebrisBlock](../../scripts/economy/debris_block.gd): pełny reset instancji i bezpieczny
  zwrot ciała, zamiast `queue_free()` podczas rozgrywki.
- [StoredResource](../../scripts/economy/stored_resource.gd) i
  [WarehouseInventory](../../scripts/economy/warehouse_inventory.gd): lekkie modele zapasu,
  wspólny kolider stosu i odświeżanie po rzeczywistej zmianie.
- [VoxelWorldManager](../../scripts/world/voxel_world_manager.gd): integracja puli,
  zapis oczekujących dropów i statyczne kolidery chunków przez RID.
- [VoxelChunkMesher](../../scripts/world/voxel_chunk_mesher.gd): tablice renderowania
  i kolizji liczone przez zadanie `WorkerThreadPool`.
- [VoxelPathfinder](../../scripts/world/voxel_pathfinder.gd): aktualizacje grafów w porcjach.
- [TaskManager](../../scripts/ai/task_manager.gd) i [WorkerAI](../../scripts/ai/worker_ai.gd):
  rezerwacje konkretnych generacji surowców i zachowanie ładunku.

```text
VoxelWorldManager
├── DebrisPool
│   └── InactiveBodies
│       └── DebrisBlock × wolna część stałej puli
├── Debris
│   ├── DebrisBlock × aktywny gruz (ciała przeniesione z puli)
│   └── StoredResource × zapas magazynów (Node3D + MeshInstance3D)
├── WarehouseMarker
│   └── wspólny StaticBody3D + BoxShape3D na zajęty stos
├── Chunk
│   └── RenderChunk_x_y_z (Node3D + MeshInstance3D)
│       # statyczne ciało i kształt istnieją w PhysicsServer3D jako RID
├── VoxelPathfinder
└── TaskManager
```

### Pula: brak alokacji fizycznego gruzu podczas gry

`VoxelWorldManager → Debris Pool Capacity` domyślnie wynosi **300**.
Tylko `DebrisPool.configure()` tworzy ciała podczas ładowania. Współdzielone
meshe i kształty wszystkich materiałów są wtedy również przygotowywane.
Zapasowe ciała są ukryte, wyłączone, zamrożone, uśpione i odłączone od
przestrzeni fizyki przez `body_set_space(rid, RID())`. Samo `sleeping=true`
albo wyłączenie `_physics_process()` pozostawiałoby ciało w serwerze.

```gdscript
# Istniejące publiczne API świata; wynik może być null, jeśli drop czeka.
world.spawn_debris(material_id, world_position)

# Odpowiadające API puli:
pool.request_spawn(material_id, world_position, full_size)
pool.release(body, body.pool_generation)
```

Limit to **8 aktywacji na krok fizyki**. Mimo nazwy
`activations_per_frame` budżet opiera się na `Engine.get_physics_frames()`;
wielokrotne klatki renderowania pomiędzy dwoma krokami nie zwiększają limitu.
Zgłoszenie małego dropu może od razu użyć wolnego ciała. Nadmiar trafia do
FIFO, a `_process()` aktywuje kolejne partie. Brak wolnych ciał nie rozszerza
puli i nie usuwa surowca: drop czeka jako dane na zwrot instancji.
Duże zawalenie pojawia się więc w kilku krokach. Oczekujące dropy są
uwzględniane w zapisie i w bilansie produktów Auto-Craftingu.

Aktywacja resetuje typ, rozmiar, mesh, kolizję, transformację, prędkości,
siły, masę, damping, flagi snu, warstwy, maski, kontakty i rezerwacje.
`pool_generation` chroni przed starą rezerwacją HAUL/BUILD/CRAFT albo
opóźnionym Kill-Z dotyczącym wcześniejszego użycia tego samego obiektu.
Podniesienie/zużycie zwraca ciało do puli. Usuwanie całego świata przy zmianie
sceny nadal normalnie zwalnia jego dzieci.

### Magazyn: model zapasu zamiast czterech zamrożonych RigidBody

Po odłożeniu przedmiotu ciało wraca do puli, a `StoredResource` zachowuje
material ID, pozycję i referencję potrzebną do rezerwacji. To zwykły `Node3D`
z modelem, bez własnego RID fizyki. Każdy zajęty stos ma jeden wspólny
statyczny kolider. Pobieranie ze stosu zużywa rekord; przy rozbiciu palety
rekordy zamieniają się z powrotem w dropy z puli na swoich pozycjach.

Limit czterech sztuk, jeden typ na płytkę, dokładne koszty receptur oraz
blokowanie nawigacji przy pierwszej sztuce pozostają. Kafel otwiera się po
zabraniu ostatniej. Referencje magazynu mają teraz typ `Node3D`, a nie
`RigidBody3D`; kod integracyjny powinien korzystać z API zapasu. Lista
`Debris.get_children()` zawiera zarówno luźne ciała, jak i modele zapasu.
Inwentaryzacja ma flagę dirty i nie przelicza wszystkich stosów przy każdym
odpytywaniu pracownika.

## Aktualizacja kolizji przez PhysicsServer3D

`_apply_chunk_result()` nadal sprawdza epokę świata i rewizję chunka,
odrzucając nieaktualne wyniki. Następnie `_apply_chunk_geometry()` buduje
ArrayMesh i podmienia kolizję na głównym wątku. W czasie rozgrywki wgrywamy
najwyżej jeden wynik na krok fizyki, nawet przy kilku klatkach renderowania
bez V-Sync pomiędzy synchronizacjami serwera. Renderowane chunki wyspy nie mają już
węzłów `StaticBody3D/CollisionShape3D`; świat posiada i zwalnia ich RID.
Historyczny płaski demonstrator zachowuje wcześniejszy kolider sceny.

Fragment podmiany kształtu z pełnej implementacji:

```gdscript
var previous: RID = record.shape_rid
var next := PhysicsServer3D.concave_polygon_shape_create()
PhysicsServer3D.shape_set_data(next, {
    "faces": generated.faces,
    "backface_collision": false,
})
if previous.is_valid():
    PhysicsServer3D.body_set_shape(record.body_rid, 0, next)
else:
    PhysicsServer3D.body_add_shape(record.body_rid, next)
record.shape_rid = next
if previous.is_valid():
    PhysicsServer3D.free_rid(previous)
```

Ciało ma jawnie ustawiony tryb STATIC, przestrzeń świata, transformację,
warstwy i maski. `body_attach_object_instance_id()` przypina węzeł chunka,
więc trafienie raycastu nadal identyfikuje go jako `collider`. Puste faces
usuwają kształt; identyczne faces ponownie używają dotychczasowego RID.
Zamknięcie/reset świata osobno zwalnia RID ciała i kształtu. Przy włączonej
osobnej nitce fizyki bezpośrednie zapytania przestrzeni wykonywane są
w callbacku fizyki, jak w istniejącym PlayerController.

**Podmiana RID nie usuwa kosztu BVH Jolta.** Omija warstwę węzłów i zasobu
Shape3D; serwer nadal buduje strukturę kolizji. `shape_set_data()` może
zakończyć się szybko, a ciężka praca wystąpić przy późniejszej synchronizacji.
Dlatego `last_collision_upload_usec` mierzy tylko zgłoszenie aktualizacji.
Tablice geometrii liczy worker; tworzenie RID, wgrywanie kształtu i ArrayMesh
pozostają na main thread/serwerze. Nie używamy `create_trimesh_shape()`
w ścieżce aktualizacji chunków wyspy.

Dodatkowo mesher wykonuje osobny greedy pass dla kolizji, w którym ziemia,
skała i ruda są tą samą pełną kostką. Granice ich kolorów nie dzielą wtedy
płaskiego kolidera. Rendering zachowuje wszystkie materiały; schody,
palety i stojaki zachowują swoje kształty, a Pień i Kuźnia pełną kolizję
kostki. Dla wyspy seed 93177 liczba trójkątów spadła **8228 → 7838**
(4,74%), z dokładnie tą samą powierzchnią i kierunkami ścian. Jednolita
bryła z szachownicą materiałów otrzymuje 12 trójkątów kolizji. Ten dodatkowy
pass zwiększa pracę workera; redukcja trójkątów nie jest pomiarem FPS ani
gwarancją konkretnego skrócenia BVH.

## Nawigacja: bezpieczne porcjowanie zmian

W Inspectorze `VoxelPathfinder`:

| Ustawienie | Domyślnie |
| --- | ---: |
| Synchronous Update Limit | 96 |
| Navigation Operations Per Frame | 128 |
| Navigation Time Budget Usec | 1500 |

Małe zmiany pozostają natychmiastowe. Duże fale kopiują migawkę bajtów
świata i odkładają listę zmienionych pól. Rozwinięcie zakresu, deduplikacja,
aktualizacja punktów i połączeń zwykłego grafu oraz grafu oblężenia odbywają
się w `_process()` w ograniczonych porcjach. Budżet czasu jest miękki:
pojedyncza operacja i planowanie systemu mogą go przekroczyć.

`graph_changed` od razu przerywa ruch na unieważnionej trasie. Publiczne
zapytania odmawiają użycia częściowo aktualizowanego grafu, a po ukończeniu
emitowany jest `updates_completed`. W tym czasie jednostki mogą chwilowo
czekać na nową ścieżkę. Bezpieczeństwo przerwań i zwrot zadań/ładunków
korzystają z dotychczasowej maszyny stanów. Pierwszy graf oblężenia dla
scenariuszy z wrogami przygotowywany jest podczas ładowania.

`flush_updates()` jest synchroniczną barierą wyłącznie dla ładowania i
testów, podobnie jak `world.flush_chunk_updates()`. Nie należy wywoływać
ich z AI podczas gry. Samo wyszukiwanie trasy A* nadal jest synchroniczne;
odpytywanie agentów pozostaje rozłożone na istniejące fazy AI.

## Pomiary i próba w edytorze

Izolowany benchmark: [kod](../../tests/extreme_performance_test.gd),
[pełne pomiary](../../output/extreme-performance-metrics.json). Godot 4.7.2,
Jolt, osobny wątek fizyki, 60 kroków/s, headless. To pomiary operacji,
nie wynik FPS całej gry. Zestaw ma 17 sprawdzeń poprawności.

| Obciążenie | Dotychczasowy koszt | Po zmianie |
| --- | ---: | ---: |
| Alokacja 120 ciał na raz | 10,07 ms | zgłoszenie dropów + pierwsze 8 aktywacji: 1,10 ms |
| Kolejne porcje aktywacji | jedna duża fala | maks. 1,30 ms na porcję 8 ciał |
| 2048 edycji nawigacji | synchronicznie 52,95 ms | zgłoszenie 0,017 ms; maks. porcja 2,34 ms |
| Wysłanie kolidera 24 576 trójkątów | zasób: 0,062–0,071 ms | RID: 0,018–0,029 ms |

Prewarm 300 ciał trwał 24,90 ms podczas ładowania. Wszystkie 120 dropów
aktywowano po 14 dalszych krokach, w ok. 235 ms. Duża zmiana nawigacji
wymagała 209 klatek renderowania: w headless 1,43 s; przy 60 FPS byłoby
to co najmniej ok. 3,48 s. To świadomy kompromis między krótkimi porcjami
a czasem dostępności nowego grafu; zwiększenie budżetu zmniejsza opóźnienie.

Stress test identycznego kolidera nadal wykazał piki fizyki **18–26 ms**
zarówno dla zasobu, jak i RID. Nie jest to dowód przyspieszenia BVH.
Monitor `Performance.TIME_PHYSICS_PROCESS` publikuje poprzednie sekundowe
maksimum; benchmark oddziela etapy przerwami i mierzy również bezpośrednie
czasy wywołań oraz rzeczywiste zapytanie Jolta w callbacku fizyki.

1. Uruchom **F5 → Nowa Gra**. Kopanie/rąbanie nadal daje fizyczne surowce.
2. Wydobądź kamień, zbuduj Pień i magazyn. Odłożony stos zachowuje wygląd,
   ale nie zajmuje ciał puli; pobranie do rzemiosła nie tworzy nowego ciała.
3. Wybierz demonstrator wieży klawiszem **1**, następnie **Spacja**.
   Powstaje 35 surowców, aktywowanych w porcjach, zamiast 35 nowych ciał naraz.
4. Obserwuj `DebrisPool.active_count()`, `available_count()` i
   `pending_count()` oraz profiler. Przy pełnej puli nowe dropy pozostają
   oczekujące, dopóki HAUL/zużycie zwolni ciała.
5. Zapisz i wczytaj podczas spadania lub oczekiwania dropów. Bilans luźnych,
   magazynowych i oczekujących surowców zostaje zachowany; zadania są odbudowane.

Walidacja całego etapu: **2100 sprawdzeń PASS w 26 zestawach headless**
oraz **54 renderowane PASS** (serwer kolizji i stosy w Forward+/D3D12).
Liczone są pojedyncze zestawy, bez powtórnych uruchomień tego samego testu.
Obejmuje to pulę i jej przepełnienie, ochronę generacji rezerwacji, zachowanie
surowców podczas zawalenia, logistykę i rzemiosło, Save/Load, przerywanie
ruchu, oba grafy nawigacji, geometrię i rzeczywiste raycasty Jolta.
Dedykowane nowe testy: [pula](../../tests/debris_pool_test.gd),
[porcjowanie A*](../../tests/navigation_slicing_test.gd),
[RID chunków](../../tests/server_chunk_test.gd),
[mesher](../../tests/voxel_chunk_mesher_test.gd).
Dodatkowe sprawdzenia [aktualizacji asynchronicznych](../../tests/async_chunks_test.gd)
potwierdzają limit jednego wgrania na krok fizyki przy wielokrotnym
odpytywaniu ukończonych zadań pomiędzy synchronizacjami.

Źródła silnika: [PhysicsServer3D](https://docs.godotengine.org/en/4.7/classes/class_physicsserver3d.html),
[Jolt concave](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/shapes/jolt_concave_polygon_shape_3d.cpp),
[budowanie MeshShape/BVH](https://github.com/godotengine/godot/blob/4.7.2-stable/thirdparty/jolt_physics/Jolt/Physics/Collision/Shape/MeshShape.cpp).
