# Aktualizacje chunków i AI bez blokowania kroku fizyki

Aktualizacja: [EXTREME_OPTIMIZATION.md](EXTREME_OPTIMIZATION.md) opisuje
obecną pulę gruzu, magazynowe modele bez RigidBody, kolidery RID i
porcjowanie dużych zmian A*. Poniższe pomiary dotyczą wcześniejszego etapu.

Zmiany są już w projekcie. Godot 4.7.2, wbudowany Jolt, świat 64×48×64,
geometria i statyczne kolidery w chunkach 16³. W Inspectorze świata pozostaw:
`Threaded Chunk Updates = On`, `Max Chunk Jobs = 2`,
`Chunk Uploads Per Frame = 1`. Obie klasy agentów mają `AI Tick Interval = 12`.

## Geometria: niezmienna kopia → WorkerThreadPool → main thread

Pełny kod: [świat](../../scripts/world/voxel_world_manager.gd),
[zadanie geometrii](../../scripts/world/voxel_chunk_job.gd),
[czysty greedy mesher](../../scripts/world/voxel_chunk_mesher.gd).

`_rebuild_static(changed_cells)` aktualizuje tylko dotknięte chunki i ich
sąsiadów na granicach. Każda edycja zwiększa rewizję. Kolejne zmiany tego
samego chunka scalają się w jedno oczekujące zlecenie. Fragment dispatchera:

```gdscript
var job := ChunkJob.new()
job.data = voxels.duplicate() # Kopia bajtów; nie żywy bufor świata.
job.rotations = _snapshot_rotations(false)
job.special_arrays = _snapshot_special_arrays() # Niemutowalne tablice, bez Mesh.
var region := _chunk_region(key)
job.region_from = region.from
job.region_to = region.to
var task_id := WorkerThreadPool.add_task(job.run, false, "Voxel geometry")
_chunk_jobs[key] = {"id": task_id, "job": job, "epoch": _chunk_epoch,
    "revision": _chunk_revisions[key]}
```

`VoxelChunkJob.run()` wywołuje `VoxelChunkMesher.build()` i publikuje wynik
pod mutexem. Mesher oblicza wyłącznie tablice powierzchni ArrayMesh i trójkąty
kolizji `PackedVector3Array`. Nie czyta węzłów, zasobów Mesh ani serwerów.
W `_process()` odbieramy tylko zakończone zadania:

```gdscript
if not WorkerThreadPool.is_task_completed(record.id):
    continue
WorkerThreadPool.wait_for_task_completion(record.id)
# Wait sprząta już zakończony task; nie czekamy tu na obliczenia.
record.result = record.job.take_result()
_chunk_uploads[key] = record
_apply_chunk_result.call_deferred(key, record.epoch, record.revision)
```

Przed przekazaniem do `_chunk_uploads` i ponownie w `_apply_chunk_result`
porównujemy rewizję oraz epokę świata. Stare wyniki są odrzucane, także po
odczycie/resetowaniu sceny. Maksymalnie jeden gotowy chunk na klatkę przechodzi
przez main thread. Ten fragment działa **wyłącznie na głównym wątku**:

```gdscript
var mesh := ArrayMesh.new()
for surface: Dictionary in generated.surfaces:
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface.arrays)
    mesh.surface_set_material(mesh.get_surface_count() - 1,
        Blocks.terrain_material(surface.material))
record.mesh.mesh = mesh
if generated.faces.is_empty():
    record.shape.shape = null
else:
    var shape := ConcavePolygonShape3D.new()
    shape.set_faces(generated.faces)
    record.shape.shape = shape
```

Produkcja nie korzysta już z `create_trimesh_shape()`. `set_faces()` i
przekazanie kolidera do Jolt nadal kosztują czas na main thread — ograniczamy
ten koszt rozmiarem 16³ i budżetem jednego chunka. Puste chunki nie tworzą ciał.

Pierwsze generowanie, reset i pełny odczyt ustanawiają synchroniczną barierę
przed uruchomieniem jednostek. Wielowątkowe są lokalne aktualizacje podczas
rozgrywki. `flush_chunk_updates()` jest blokującym pomocnikiem dla testów i
narzędzi; nie należy wołać go z normalnego ticka gry.

## BFS również poza głównym wątkiem

Profil rzeczywistej wyspy wykazał około 47 ms w samym pełnym BFS. Dlatego
`StructuralIntegrityManager.compute_detached()` jest czystą statyczną funkcją,
a [VoxelIntegrityJob](../../scripts/world/voxel_integrity_job.gd) otrzymuje własne kopie
196 608 bajtów oraz kotwic i ustawienia podłoża. Najwyżej jedno zadanie BFS
działa obok najwyżej dwóch zadań geometrii.

Usunięty blok znika z autorytatywnej siatki i A* w tym samym ticku, co
natychmiast emituje interrupt. Po ukończeniu BFS `matches_snapshot()` porównuje
cały bufor i podpory z aktualnym światem. Budowanie lub kolejne wykopanie
podczas skanu unieważnia wynik; świat zleca nowy skan aktualnych danych.
Zatwierdzenie odłączeń, logistyka, usuwanie osieroconych blueprintów/drzew i
lokalna aktualizacja nawigacji odbywają się na głównym wątku.

Odłączona konstrukcja może czekać kilka klatek na wynik BFS. Gruz oraz
wydobyty surowiec materializują się dopiero po gotowym BFS i wymianie
statycznych koliderów; podgląd wizualny nie blokuje ich spawnu. Materiał
oczekujący na tę barierę trafia do zapisu jako pojedynczy luźny surowiec.
Nie zapisujemy zadań wątków. Odczyt synchronicznie naprawia spójność i kolidery.

Każdy task, także wynik sprzed resetu, ma zakończenie przez
`wait_for_task_completion()`. Normalne klatki sprzątają tylko zakończone
zadania; zamknięcie sceny czeka na pozostałe czyste joby bez callbacków do sceny.

## AI: własna faza każdej jednostki

Pełny kod: [WorkerAI](../../scripts/ai/worker_ai.gd), [EnemyAI](../../scripts/ai/enemy_ai.gd),
[wspólny harmonogram](../../scripts/ai/ai_polling_schedule.gd). Fragment użyty w obu AI:

```gdscript
const PollingSchedule = preload("res://scripts/ai/ai_polling_schedule.gd")
@export_range(1, 60, 1) var ai_tick_interval := 12
var _ai_poll_slot := PollingSchedule.claim_slot()

func _heavy_poll_ready() -> bool:
    return PollingSchedule.should_poll(self, _ai_poll_slot, ai_tick_interval)
```

Wspólny licznik przydziela kolejnym pracownikom i wrogom kolejne fazy.
Warunek przy rzeczywistych tickach to:

```gdscript
Engine.get_physics_frames() % ai_tick_interval == _ai_poll_slot % ai_tick_interval
```

Wszyscy agenci nie odpytują świata jednocześnie na klatce `% 12 == 0`.
Przy 60 Hz faza daje okno 0,2 s. Cooldowny sensoryczne/pracy nadal mierzą czas
przez `delta`; bramka opóźnia kosztowne zapytanie, nie cały `_physics_process`.
Przykład z EnemyAI:

```gdscript
if _at_anchor and (_graph_dirty or (_path.is_empty() and _retry_time <= 0.0)) \
        and _heavy_poll_ready():
    _replan()
```

Rozłożone są cykliczne skany jednostek, odpytywanie zadań, ponawianie ucieczki
i przechwytywania oraz replany wrogów. Wybór celu rycerza zachowuje już
wyliczone dojście; nie liczy ponownie tej samej ścieżki. Test widoczności muru
ma cache zależny od rewizji grafu, komórki trasy i położenia wroga. AI nie
wykonuje fizycznych raycastów co tick. Raycasty gracza służą wyborowi celu.

Ruch, animacja, czas pracy, ciosy i walidacja aktualnego kroku działają co tick.
Sygnał zmiany grafu i przyjęcie obrażeń reagują natychmiast. Jednorazowe A*
przy komendzie i zmianie etapu logistyki pozostają na main thread. AStar3D
nigdy nie jest współdzielony z wątkiem meshera. Dla ręcznie krokowanych,
zatrzymanych agentów harmonogram ma tryb testowy, bez czekania na nieruchomy
licznik `Engine.get_physics_frames()`.

## Dokładne Project Settings

Włącz **Advanced Settings**, otwórz **Project → Project Settings**. Wszystkie
wartości poniżej są już zapisane w `project.godot`. To ustawienia startowe dla
tego projektu; po zmianach uruchom grę ponownie.

| Kategoria | Właściwość | Wartość |
|---|---|---|
| Physics → Common | Physics Ticks Per Second | 60 |
| Physics → Common | Max Physics Steps Per Frame | 3 |
| Physics → 3D | Physics Engine | Jolt Physics |
| Physics → 3D | Run On Separate Thread | Off |
| Physics → Jolt Physics 3D → Simulation | Allow Sleep | On |
| Physics → Jolt Physics 3D → Simulation | Sleep Time Threshold | 0.5 s |
| Physics → Jolt Physics 3D → Simulation | Sleep Velocity Threshold | 0.03 m/s |
| Physics → Jolt Physics 3D → Simulation | Body Pair Contact Cache Enabled | On |
| Physics → Jolt Physics 3D → Simulation | Generate All Kinematic Contacts | Off |

Limitem 3 zastępujemy domyślne 8 kroków fizyki na klatkę. Ogranicza to
nadrabianie po długiej klatce; poniżej 20 FPS przy 60 Hz symulacja zacznie
zwalniać. Limit 2 jest bardziej agresywny i zaczyna zwalniać poniżej 30 FPS.
Ten limit nie zmniejsza kosztu pojedynczego kroku.

Wbudowany Jolt opisuje `Run On Separate Thread` jako eksperymentalne.
WorkerThreadPool do tablic go nie wymaga. Ustawienia
`physics/3d/time_before_sleep` i `physics/3d/solver/solver_iterations` dotyczą
GodotPhysics, nie Jolt; nie używamy ich do strojenia tej gry.

[DebrisBlock](../../scripts/economy/debris_block.gd) ma `can_sleep=true`. Wolny zwykły
surowiec startuje bez CCD; pełnowymiarowy gruz po zawaleniu zachowuje CCD.
Mały surowiec włącza CCD automatycznie, kiedy prędkość przekroczy 3 m/s, żeby
kłody, cienkie deski i miecze nie przelatywały przez podłoże po dłuższym
upadku. Stos magazynu jest `freeze=true`, `sleeping=true`, CCD wyłączone.
Nie wymuszamy uśpienia ciał w locie. Pozostają proste kształty brył; trimesh
służy wyłącznie statycznemu terenowi.

## Pomiary i sprawdzenie w edytorze

Benchmark CPU/headless, 7 próbek, cztery chunki powierzchni, 5262 trójkąty:

| Etap | Mediana | Największa próbka |
|---|---:|---:|
| Poprzednio: cztery meshe + create_trimesh na main thread | 73.403 ms | 92.195 ms |
| Nowy benchmark: snapshot + zlecenie czterech zadań | 0.035 ms | 0.061 ms |
| Obliczenia wątku, pojedynczy chunk | 41.383 ms | 49.889 ms |
| Main thread: wgranie pojedynczego gotowego chunka | 0.706 ms | 1.524 ms |
| Łączne wgranie czterech chunków | 3.250 ms | 5.637 ms |
| Całkowite oczekiwanie na cztery chunki | 63.023 ms | 77.493 ms |

Benchmark uruchamia cztery zadania razem, produkcja ogranicza je do dwóch.
Mierzymy przeniesienie kosztu poza main thread; nie jest to obietnica wzrostu
FPS ani skrócenia całego oczekiwania. Dane i liczby trójkątów obu wariantów
są takie same. Zestaw AI: 12 przeciwników przez 133 ticki wykonało 133 skany
grupy zamiast 1596 — 12 razy mniej skanów, nie 12 razy mniejszy Physics Time.

Rzeczywista wyspa `seed=93177`, usunięcie jednej powierzchniowej rudy,
pomiar CPU/headless tej samej funkcji `_physics_process`: **50.207 ms przed
przeniesieniem BFS → 0.575 ms po zmianie**. W nowym pomiarze kolejkowanie BFS
zajęło 0.057 ms, lokalna nawigacja 0.180 ms i kolejkowanie chunków 0.063 ms.
BFS w tle trwał 70.223 ms, a zatwierdzenie jego pustej listy odłączeń 0.007 ms.
To koszt obsługi tego usunięcia w skrypcie świata, nie całego solvera Jolt
ani gwarancja dla dowolnej mapy. Opóźnienie gotowej kolizji nadal istnieje.

Ten sam scenariusz Forward+/D3D12 na RTX 3060: **46.807 → 0.466 ms** skryptu
świata. Wątek BFS trwał 95.445 ms; jego zatwierdzenie 0.004 ms. To kolejne
potwierdzenie, że przeniesiony koszt nie blokuje już tego ticka, a nie pomiar
całkowitego FPS gry.

1. Uruchom **F5 → Nowa Gra**, włącz **Debugger → Profiler**, obserwuj Physics
   Time oraz czas skryptów. **Shift+LPM** usuwa blok natychmiast. Wypróbuj też
   budowę przez kilku cywilów i serię usunięć na granicy chunków.
2. W Remote Inspector `VoxelWorldManager` obserwuj `last_chunk_enqueue_usec`,
   `last_chunk_upload_usec`, `last_chunk_worker_usec`, `last_integrity_usec`,
   `last_integrity_worker_usec`, `last_integrity_apply_usec` i
   `last_navigation_update_usec` (mikrosekundy). `max_observed_chunk_jobs`
   nie przekracza 2; `chunk_discarded_results` i
   `integrity_discarded_results` mogą rosnąć przy szybkich edycjach.
3. Sprawdź przerwanie marszu po usunięciu mostu, zapis podczas aktualizacji,
   odczyt oraz Home/reset. Surowiec czeka na gotowy kolider i pojawia się raz.
4. Porównanie z wariantem synchronicznym: wyłącz `Threaded Chunk Updates`.
   Ta opcja zachowuje tę samą geometrię i reguły BFS.

Testy: `voxel_chunk_mesher_test.gd`, `voxel_integrity_job_test.gd`,
`async_chunks_test.gd`, `ai_polling_test.gd`, `chunk_performance_test.gd` oraz
zestawy regresji nawigacji, magazynów, budowy, walki i zapisu/odczytu.

Walidacja tej iteracji: **2045 sprawdzeń PASS w 18 zestawach**, dodatkowo
**92 sprawdzenia renderowane** oraz 7 zgodnych próbek benchmarku. Bez błędów
skryptów. Zestaw asynchroniczny obejmuje wielokrotne edycje granicy chunków,
odrzucenie starego BFS po odbudowie podpory, zmianie kotwic/podłoża, zapis
kuźni przed ukończeniem BFS z dokładnym odzyskiem jej dwóch kamieni, odczyt
podczas pracy wątków, reset, zamknięcie sceny i adaptacyjne CCD.

Pozostający koszt: masowe zawalenie zatwierdza listę odłączeń i aktualizuje
graf w jednej transakcji main thread. Jedno pobranie HAUL może też sprawdzać
wiele dojść do magazynów. Start/reset/load pozostają synchroniczne. Dla tych
przypadków nadal trzeba oceniać profil; nie deklarujemy całkowitego usunięcia
wszystkich pików.

Dokumentacja silnika: [WorkerThreadPool](https://docs.godotengine.org/en/4.7/classes/class_workerthreadpool.html),
[thread-safe APIs](https://docs.godotengine.org/en/4.7/tutorials/performance/thread_safe_apis.html),
[ProjectSettings](https://docs.godotengine.org/en/4.7/classes/class_projectsettings.html),
[Jolt](https://docs.godotengine.org/en/stable/tutorials/physics/using_jolt_physics.html).
