# Płaskie magazyny i dynamiczna nawigacja

Zmiana jest podłączona w `scenes/main.tscn`. Magazyn kosztuje **jedną fizyczną deskę**, więc na nowej mapie zacznij od Pnia Cieśli i przetworzenia kłody: [CRAFTING_SYSTEM.md](CRAFTING_SYSTEM.md). Następnie wybierz **Buduj → Magazyn** i postaw projekt obok robotnika. Pusta podstawka jest chodzalna; po dostawie pracownik obsługuje ją z sąsiedniego pola. Pobranie ostatniego surowca ponownie udostępnia skrót. **F5** uruchamia wyspę, a **7** wybiera płaski demonstrator.

## Geometria i współrzędne

`BlockCatalog.STOCKPILE` pozostaje ID10 z obrysem jednej komórki. `STOCKPILE_HEIGHT = 0.15` określa siatkę i objętość płytki od lokalnego y=0 do y=0,15. `VoxelWorldManager` umieszcza ją we wspólnej statycznej siatce i koliderze; dodatkowy węzeł fizyczny nie jest potrzebny. Niezbudowany blueprint nie jest ani podporą, ani aktywnym magazynem.

`VoxelPathfinder.surface_position(cell)` wskazuje stopy `(x+0.5, y+0.15, z+0.5)`. Wielkość kroku i prześwit korzystają z rzeczywistej wysokości, również obok schodów. ID punktu A* nadal jest indeksem komórki płytki.

Małe zasoby mieszczą się w obrysie 0,4×0,4 m; deska ma wysokość 0,12 m. Aktualna wersja układa **cztery sztuki jednego typu w jednej pionowej kolumnie**, od razu zamrożonej w Jolt. Środek pierwszego kamienia leży na `cell.y + 0.35`; kolejne środki różnią się o wysokość modelu plus 0,01 m. Deski i kłody mają odpowiednio niższe stosy. Pełne zasady pojemności i typów: [WAREHOUSE_STACKS.md](WAREHOUSE_STACKS.md). `get_cell_collision_boxes()` i `is_solid_at()` uwzględniają kształt płytki, więc miejsce nad nią nie jest uznawane za pełną kostkę. To samo dotyczy promienia podglądu budowania i sięgania po surowiec.

## Transakcja zapasu → graf

```text
HAUL → VoxelWorldManager.deposit_resource()
       → spawn_debris(stored=true)
       → WarehouseInventory.refresh_now()

BUILD / CRAFT_PLANKS → TaskManager.take_build_resource()
                      → WarehouseInventory.take_reserved(task_id, expected_material)
                      → DebrisBlock.take_stored() + refresh

WarehouseInventory.occupancy_changed(changed_cells)
  → VoxelWorldManager._on_stockpile_occupancy_changed()
  → VoxelPathfinder.set_stockpile_occupancy(get_occupied_cells())
  → lokalne punkty/krawędzie A* → graph_changed
```

`get_occupied_cells()` jest czystym odczytem ostatniego snapshotu. Dzięki temu sygnał grafu nie uruchamia kolejnej transakcji magazynu. Maska dotyczy **istniejących ciał `stored=true`**, zamrożonych po dostawie; samo zarezerwowanie przedmiotu nie otwiera przejścia. Przejście `0→1` usuwa punkt i jego krawędzie. `1→0` przywraca punkt oraz prawidłowe połączenia. Zmiana `1→2` nie przebudowuje grafu.

Własność jest określana osobno dla każdej płytki, w przedziale XZ `[cell, cell+1)`. Sąsiednie magazyny nie liczą tego samego ciała. Przesunięcie A→B aktualizuje obie komórki nawet przy niezmienionej łącznej liczbie zasobów. Awaryjne odświeżanie co 0,25 s wykrywa ruch fizyki, wyjście ze strefy i usunięcie ciała poza API magazynu. Zwykłe odłożenie/pobranie aktualizuje graf synchronicznie. Usunięcie magazynu usuwa jego funkcję i rezerwacje oraz przywraca zasobom możliwość HAUL po osiadaniu.

BUILD i CRAFT_PLANKS korzystają ze wspólnego `reserve(task_id, from_cell, material_id)` / `get_reserved_resource()` / `take_reserved(task_id, expected_material)`. Rezerwacja wskazuje konkretne ciało, zapamiętuje jego typ i nie dopuszcza zastąpienia kłody kamieniem ani deski rudą. `available_count(from_cell, material_id)` liczy wyłącznie pasujące, uśpione, dostępne i niezarezerwowane sztuki. `material_id = 0` zachowuje możliwość odczytu wszystkich typów dla starszych wywołań, ale zadania budowy i produkcji zawsze przekazują dokładny typ.

Magazyn rezerwuje konkretne przechowywane ciała zgodne z kosztami receptury. BUILD i CRAFT_PLANKS mogą też wykorzystać pasujące luźne surowce bez właściciela HAUL, co pozwala uruchomić gospodarkę i nie blokuje budowy kolejnej płytki po zapełnieniu pierwszej. Kuźnia nadal wymaga magazynowej rezerwacji całego kompletu składników. Szczegóły aktualnego planowania: [BALANCE_AND_AUTO_CRAFTING.md](BALANCE_AND_AUTO_CRAFTING.md).

## Ruch i obsługa

`WarehouseInventory.get_access_cell(depot, from_cell, resource, material_id)` wybiera osiągalne sąsiednie pole. `can_access_from()` ponownie sprawdza zasięg ręki do 2 m i brak przeszkód. Bez parametru `resource` sprawdzane jest kolejne wolne miejsce dostawy właściwego typu. Pracownik nie musi wejść na magazyn, aby odłożyć lub odebrać surowiec. Jeśli ktoś właśnie przechodzi przez pustą płytkę, HAUL czeka z odłożeniem.

Zmiana `occupancy_revision` pozwala odróżnić zapas od utraty podpory. Pracownik omija nową przeszkodę, zachowując zadanie i ładunek. Jeśli właśnie wchodził na zablokowaną płytkę, wraca po przebytej części kroku i wybiera objazd. `find_path_from_occupied_start()` pozwala opuścić pole, na które fizyka przesunęła surowiec, bez przywracania tego pola innym jednostkom. Bez dostępnego objazdu nadal obowiązuje anulowanie zadania i bezpieczne upuszczenie ładunku. Graf oblężenia również respektuje zajęte płytki.

Pojedyncza płytka ma limit **4 sztuk jednego typu**. Pracownicy obsługują tylko dostępne miejsca w zasięgu ręki. Dowolny gruz leżący poza magazynem nie jest w tej zmianie przeszkodą A*. Ruch kapsułki pozostaje kinematyczny.

## Weryfikacja

Historyczna walidacja etapu płaskich magazynów: Godot **4.7.2**, **1888 sprawdzeń w 16 zestawach — PASS**. Wówczas dodano:

- `tests/stockpile_navigation_test.gd` — 43: lokalny update, obie nawigacje, geometria, prześwit, schody, wyjście z zajętej komórki.
- `tests/stockpile_integration_test.gd` — 48: zdarzenia zapasu, sąsiednie magazyny, Jolt i autonomiczny cykl magazyn → HAUL → BUILD.
- `tests/stockpile_reroute_test.gd` — 30: zablokowany rozpoczęty krok, zachowanie prędkości i ładunku, kontrola przechodzącej kapsułki, zapytania o kształt oraz zmiana punktu obsługi podczas HAUL i FETCH z ukończeniem dostawy/budowy.

Uruchomienie przykładowego zestawu:

```powershell
godot --headless --path . --script res://tests/stockpile_integration_test.gd --log-file .godot/stockpile-integration.log
```

Podgląd z uruchomionej sceny: [pusta i zajęta płytka](../../output/flat-stockpiles.png).
