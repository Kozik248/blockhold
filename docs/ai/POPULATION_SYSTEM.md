# Przywoływanie pracowników i awaryjne odtworzenie populacji

Kryształ Bazy przywołuje nowych cywilów. Zwykłe przywołanie kosztuje **1 rudę** i wymaga **3 sekund pracy cywila przy Krysztale**. Jeśli wszyscy cywile zginą lub zostaną rycerzami, żywy Kryształ po **15 sekundach** tworzy jednego awaryjnego cywila bez kosztu.

## Uruchomienie

1. Uruchom projekt przez **F5**. Domyślna wyspa ma pracownika i aktywny Kryształ; fale przeciwników są zatrzymane.
2. Wydobądź rudę. Może leżeć na ziemi albo być odłożona w magazynie. Musi osiąść i nie być zarezerwowana przez inne zadanie.
3. Na dolnym pasku wybierz **Przyzwij Pracownika / Summon**, a następnie kliknij **LPM bezpośrednio na model Kryształu**. Kliknięcie jego podłoża nie zamawia jednostki; mur lub inne obiekty mogą zasłaniać Kryształ.
4. Cywil rezerwuje konkretną rudę, podnosi ją, przynosi do Kryształu i pracuje przez trzy sekundy. Dopiero zakończenie rytuału zużywa rudę i tworzy nową kapsułkę.
5. Nowy cywil automatycznie pobiera zadania z istniejącej kolejki. Można od razu zaznaczyć więcej bloków do wydobycia albo kontynuować produkcję i budowę.

Każde zamierzone kliknięcie zamawia kolejną jednostkę. Zamówienia przy Krysztale są wykonywane kolejno. Brak rudy pozostawia zadanie oczekujące; nie przyznaje darmowej jednostki. Podczas przerwania drogi, paniki lub śmierci niewykorzystana rezerwacja jest zwalniana, a niesiona ruda wraca na ziemię.

## Awaryjne przyzwanie

Kryształ liczy żywych cywilów należących do jego świata. Rycerze, jednostki martwe, usuwane i pracownicy innych scen nie podtrzymują tej liczby. Przy zerowej liczbie cywilów rusza odliczanie. Pojawienie się cywila resetuje je.

Po piętnastu sekundach Kryształ emituje komunikat **„Awaryjne przyzwanie cywila!”** i tworzy jedną jednostkę. Oczekujące płatne zadanie nie blokuje ratunku: bez cywila nie mogłoby się wykonać. Nowy pracownik może następnie podjąć ten rytuał i zapłacić za kolejną jednostkę w zwykły sposób. Obecność choć jednego cywila zatrzymuje dalsze darmowe przywołania.

Awaryjne przyzwanie nie działa po zniszczeniu ani wyłączeniu Kryształu. Nowa kapsułka potrzebuje wolnego, dostępnego miejsca obok niego; nie powstaje wewnątrz ściany ani innej jednostki. Jeśli otoczenie jest całkowicie zablokowane, trzeba odsłonić miejsce na przyzwanie. **Home** usuwa wszystkie przywołane jednostki i zadania, czyści licznik awaryjny oraz odtwarza początkowego pracownika.

## Kod i podłączenie

| Plik | Odpowiedzialność |
|---|---|
| `scripts/home_crystal.gd` | Scena pracownika, wybór miejsca, finalizacja rytuału, odliczanie awaryjne i komunikaty. |
| `scenes/worker.tscn` | Wielokrotnie używana scena kapsułki WorkerAI. |
| `scripts/worker_ai.gd` | Pobranie rudy, dojście do Kryształu, praca przez 3 sekundy i przerwania. |
| `scripts/task_manager.gd` | SUMMON_WORKER, rezerwacja rudy z magazynu lub ziemi i własność zadania. |
| `scripts/voxel_world_manager.gd` | Wspólna inicjalizacja, lista jednostek, HUD, reset i zakończenie rozgrywki dla całej populacji. |
| `scripts/main_hud.gd`, `scripts/player_controller.gd` | Piąty przycisk, wybór Kryształu raycastem i zlecenie przez kolejkę wejścia fizyki. |

Gotowa scena jest podłączona. Nowy pracownik otrzymuje `configure(pathfinder, world)`, `configure_tasks(task_manager, warehouse_cell)` i `configure_threats(crystal)`, następnie `reset_to(spawn_cell)` oraz włączoną autonomię. `voxel_workers` pozostaje wspólną grupą jednostek, filtrowaną po właścicielu świata i życiu.

UI pokazuje liczbę cywilów i rycerzy. Bez osobnego systemu zaznaczania **F** wybiera pierwszego żywego cywila, również przywołanego; wcześniejsza śmierć lub przezbrojenie początkowej jednostki nie blokuje komendy. Zasady wyposażenia stojaka nadal wymagają fizycznego miecza: [FORGE_AND_EQUIPMENT.md](../economy/FORGE_AND_EQUIPMENT.md).

W integracji wywołuj `world.request_summon()` dla zwykłego zlecenia. `HomeCrystal.spawn_worker()` jest niskopoziomową funkcją tworzenia jednostki, używaną również przez awaryjny mechanizm; nie jest obsługą płatnego kliknięcia i sama nie pobiera rudy.

## Walidacja

W Godot 4.7.2 z Jolt przeszło **3170 sprawdzeń w 29 zestawach**: 3008 sprawdzeń dotychczasowych mechanik i UI oraz 162 w czterech nowych zestawach populacji:

| Zestaw | Sprawdzenia | Zakres |
|---|---:|---|
| `tests/summon_crystal_test.gd` | 74 | Konfiguracja jednostki, 15 sekund po śmierci lub przezbrojeniu, reset timera, blokada miejsca, niewłaściwa scena, wycofanie przyzwania i licznik HUD. |
| `tests/summon_jobs_test.gd` | 49 | Dokładny koszt rudy, rezerwacje magazynu i ziemi, trzysekundowa praca, przerwania, zwroty i unieważnienie starych zadań. |
| `tests/summon_ui_test.gd` | 12 | Przycisk, LPM na sam Kryształ, zasłonięcie modelu, kolejka wejścia i osobne zamówienia przy kolejnych kliknięciach. |
| `tests/population_physics_test.gd` | 27 | Rzeczywista fizyka Jolt: MINE → HAUL → przyzwanie, praca dwóch cywilów, ich śmierć, bezpłatny ratunek i wykonanie oczekującego płatnego rytuału. |

Test fizyczny nie wymusza uśpienia gruzu ani wpisów w magazynie. Jego wariant renderowany sprawdził również rzeczywisty przycisk i kliknięcie modelu w scenie: [płatne przyzwanie](../../output/population-paid.png), [awaryjny cywil](../../output/population-emergency.png).

Każdy zestaw można uruchomić z katalogu projektu, wskazując lokalny plik wykonywalny Godota:

```powershell
& 'F:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' --headless --path . --script res://tests/summon_crystal_test.gd
```

Do sprawdzenia renderowanej demonstracji użyj `--path . --script res://tests/population_physics_test.gd -- --capture`, bez `--headless`.
