# Kryształ, oblężenie i panika — PoC Filaru 5

Aktualizacja narzędzi: F5 otwiera scenariusz 7; ten demonstrator wybierz klawiszem 5. Reset przeniesiono na **Home**. Budowanie obsługuje **Buduj → typ → LPM**, a R obraca projekt. Szczegóły: [BUILD_TOOLS.md](../world/BUILD_TOOLS.md).

Klawisz **5** wybiera demonstrator oblężenia: platformę 16×16, kryształ w `(8,0,8)`, zamknięty mur na trzech poziomach i pracownika wewnątrz. Domyślny tryb **6** dodaje [zbrojownię i walkę](COMBAT_SYSTEM.md). Pierwszy wróg pojawia się po 15 sekundach na podporze `(15,0,15)`. Współrzędne jednostek nadal oznaczają **blok pod stopami**, a nie zajmowane przez kapsułkę powietrze.

## Drzewo sceny

```text
Main
├── CameraBase → CameraElevation → Camera3D / WorldEnvironment / Sun / Ground
├── VoxelWorldManager
│   ├── HomeCrystal (Node3D, home_crystal.gd)
│   │   └── model kryształu i złota podstawa tworzone w _ready()
│   ├── EnemySpawner (Node, enemy_spawner.gd)
│   ├── Enemies (Node3D)
│   │   └── EnemyAI (CharacterBody3D, instancje scenes/enemy.tscn)
│   │       ├── MeshInstance3D (czerwona CapsuleMesh)
│   │       └── CollisionShape3D (CapsuleShape3D)
│   ├── VoxelPathfinder (graf pracowników + osobny graf oblężniczy)
│   ├── WorkerAI (dotychczasowe stany + FLEEING)
│   ├── TaskManager / WarehouseMarker / Blueprints
│   ├── StructuralIntegrityManager / Chunk / PendingMesh / Debris
└── HUD (stan pracownika, zadania, HP kryształu, licznik wrogów i czas fali)
```

## Graf oblężniczy

Pełna implementacja znajduje się w `scripts/world/voxel_pathfinder.gd`. `find_siege_path(from_cell, target_cell)` używa osobnego `AStar3D`. Punktem może być każda rzeczywista solidna podpora, także taka, której przestrzeń ciała i głowy jest zabudowana. Sąsiedzi pozostają kardynalni z różnicą wysokości najwyżej 1. Brakujący most nie staje się trasą przez powietrze.

Zamiast jednej wagi punktu używamy `_compute_cost()` na krawędzi: **długość kroku + 20 za każdy unikalny blok przeszkadzający w danym kroku**. `siege_blockers(a,b)` sprawdza dwie komórki nad obiema podporami i dodatkowy prześwit schodka. Sama podpora nie jest celem rozbijania. Heurystyka pozostaje euklidesowa i pomija koszt kopania, więc nie zawyża oszacowania. [Dokumentacja AStar3D](https://docs.godotengine.org/en/stable/classes/class_astar3d.html) opisuje nadpisywanie kosztu i heurystyki.

Graf wybiera najtańszą trasę według tego modelu: przy podobnej odległości mniej przeszkód wygrywa, a rozsądnie krótki otwarty objazd może wygrać z burzeniem. To oszacowanie kosztu na krawędziach; nie jest globalnym algorytmem minimalizacji liczby różnych voxeli do usunięcia. Ten sam blok może obciążać dwie sąsiednie krawędzie. Po każdym zniszczeniu i zmianie mapy wróg planuje ponownie, ponieważ BFS może strącić także pozostałą część konstrukcji.

Zwykły graf pracownika zachowuje lokalne aktualizacje. Osobny graf oblężniczy jest budowany leniwie raz na `graph_revision` i współdzielony przez wrogów. Kolejne zapytania bez zmiany mapy korzystają z tego samego grafu. W PoC obejmuje to pełne 16³; wielochunkowy świat wymaga później lokalnego odświeżania również grafu oblężniczego.

## Wróg i kryształ

`EnemyAI` ma trzy stany:

| Stan | Zachowanie |
|---|---|
| MOVING_TO_CRYSTAL | Przechodzi do kolejnego środka podpory dopiero, gdy zwykłe `can_step()` potwierdzi wolny ruch. |
| ATTACKING_WALL | Stoi przed przeszkodą, sprawdza zasięg 2 m i linię dostępu, atakuje przez 2 s, a następnie kolejkuje `request_remove_voxel()`. |
| ATTACKING_CRYSTAL | Po dotarciu na pole kryształu zadaje 10 obrażeń co 1 s. |

Żądanie zniszczenia nie oznacza jeszcze wolnego przejścia: wróg czeka, aż świat faktycznie usunie voxel, wykona BFS i opublikuje nowy graf. Rozbita ściana korzysta z dotychczasowej fizyki i tworzenia surowców. Odległa ściana nie może zostać zaatakowana przez bliższą przeszkodę.

Zmiana mapy podczas ruchu nie teleportuje przeciwnika. Jeśli aktywny krok nadal jest bezpieczny, kończy go i wyznacza dalszą trasę. Jeśli straci podporę, zatrzymuje się dokładnie w bieżącym miejscu. Odtworzenie podpory pozwala dokończyć ten sam krok. Ten etap zachowuje kinematyczny ruch pracownika i wroga: jednostki nie spadają jeszcze pod wpływem grawitacji ani nie omijają fizycznego gruzu.

`HomeCrystal` ma 100 HP, sygnały `health_changed` i `destroyed`. Utrata HP do zera kończy próbę, zatrzymuje pojawianie się przeciwników i pracę robotnika. Również usunięcie jego fundamentu powoduje porażkę, aby nie pozostawiać nietykalnego celu w powietrzu. Model kryształu nie ma kolizji; pole celu jest wspólnym punktem dojścia, a blueprinty nie mogą zajmować jego dwóch komórek nad podporą.

`EnemySpawner` tworzy jednego przeciwnika co 15 s, do limitu 8 żywych wrogów. Zabudowany lub usunięty spawn nie tworzy jednostki w ścianie ani nie przenosi jej w inne miejsce. Wróg ma obecnie 80 HP i publiczne `take_damage(amount, attacker = null)` oraz `is_alive()`. Walka z sąsiednim rycerzem przerywa oblężenie; szczegóły opisuje [COMBAT_SYSTEM.md](COMBAT_SYSTEM.md).

## Panika pracownika

`WorkerAI.configure_threats(crystal)` włącza punkt schronienia. Co 0,5 s pracownik sprawdza żywych wrogów należących do tego samego świata. Odległość **mniejsza niż 4 m** przerywa MINE, HAUL albo BUILD, zwalnia rezerwacje, a posiadany materiał tworzy dokładnie jeden fizyczny drop.

Stan FLEEING korzysta ze zwykłego `move_to(crystal.cell)`. Robotnik nie burzy muru, żeby uciec: przy odciętej drodze pozostaje w panice i ponawia próbę. Nie rezerwuje wtedy nowych zadań. Sygnał zmiany grafu może zatrzymać jego ruch, ale nie przywraca zwykłej pracy.

Zapamiętane zagrożenia są słabymi referencjami. Panika trwa do śmierci lub usunięcia wszystkich zauważonych wrogów, także gdy pracownik zdążył oddalić się poza promień. Po zniknięciu zagrożenia wraca do IDLE i odpytywania kolejki. Reset czyści pamięć paniki, stare jednostki, rezerwacje i ładunek.

## Testowanie i montaż w edytorze

W `scenes/main.tscn` wszystko jest już podłączone. Po F5:

1. Naciśnij **5** i niczego nie zmieniaj. Po 15 s czerwona kapsułka ruszy z obrzeża do zamkniętego muru, wybije przejście i dotrze do kryształu. Pracownik wewnątrz zareaguje paniką. HP celu jest widoczne w HUD.
2. **P** zatrzymuje/wznawia kolejne spawny; istniejący wrogowie nadal działają. **K** usuwa aktualnych wrogów, co pozwala sprawdzić wyjście z paniki. Aby spokojnie przebudowywać obronę, użyj P, a potem K.
3. Do próby własnej budowy użyj **Shift+LPM** albo zwykłego MINE, aby wykonać dwublokowe przejście w istniejącym murze. Pracownik musi mieć drogę do magazynu `(2,0,2)`. **LPM** zleca kopanie, **PPM** planuje brakujące klocki od dołu. Surowce z rozbiórki można przenieść do magazynu i zużyć na nowy mur. Wyższe warstwy wymagają dostępnego stanowiska obok: zaplanuj także schodki lub podest roboczy, tak jak w demonstratorze budowania. Nie usuwaj platformy pod kryształem.
4. Jednopoziomowy murek jest schodkiem; dwa poziomy już blokują zwykły krok. Demonstrator ma trzy poziomy, aby pokazać wybijanie przejścia z miejscem na głowę. Zamknięty obwód przykładu to `x=6..10, z=6..10`, z blokami na brzegu na `y=1..3`; kryształ pozostaje w środku.
5. Naciśnij P, aby wznowić fale i obserwować wyłom w przebudowanej obronie. Shift+LPM może też przerwać aktywny krok na moście — wróg nie przejdzie nad luką.
6. **Home** rozpoczyna próbę od nowa. **4** otwiera wcześniejszy demonstrator logistyki i budowania bez zagrożeń. **1–3** zachowują wcześniejsze testy.

Przy montażu w innej scenie dodaj dzieci świata `HomeCrystal`, `EnemySpawner`, `Enemies`, podepnij odpowiednie skrypty i zachowaj `scenes/enemy.tscn`. Wywołaj kolejno:

```gdscript
crystal.configure(world)
spawner.configure(world, pathfinder, crystal, enemies_root)
worker.configure_threats(crystal)
# Po zbudowaniu danych i pathfinder.rebuild(voxels):
crystal.reset_crystal(true)
spawner.reset_spawner(true)
```

Po transakcji usuwania voxelów wywołaj `crystal.notify_world_changed()`. Spawner korzysta z istniejącego, chodzalnego pola na obrzeżu. Ustawienia czasu ataku, obrażeń, HP, szybkości, interwału i limitu jednostek są eksportowane do Inspectora. Domyślne maski kapsułek to 0; w tym PoC graf jest źródłem reguł ruchu.

## Sprawdzenie działania

- `tests/siege_pathfinder_test.gd`: 64 sprawdzenia tras, kosztów, prześwitów, granic i pamięci grafu.
- `tests/threat_poc_test.gd`: 48 sprawdzeń spawnu, dwusekundowego burzenia, faktycznego przejścia przez mur, obrażeń/utraty kryształu, paniki z niesionym materiałem i rezerwacją magazynu, powrotu do pracy oraz resetu.
- Poprzednie zestawy: 589 sprawdzeń. Łącznie **701** zakończonych sukcesem w Godot 4.7.2 z Jolt.

Uruchamianie: `godot --headless --path . --script res://tests/threat_poc_test.gd --log-file .godot/threat-tests.log`. Osobny test z renderowaniem sprawdza prawdziwy interwał spawnera, atak muru, uszkodzenie kryształu, FLEEING oraz rzeczywiste klawisze P/K. Zrzuty znajdują się w `output/threat-fortress.png`, `threat-wall-attack.png`, `threat-breach.png` i `threat-safe.png`.
