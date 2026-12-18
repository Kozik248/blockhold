# Receptury budowy i Pień Cieśli

Projekt zawiera ścisłe koszty blueprintów oraz zadanie `CRAFT_PLANKS`: **jedna kłoda daje dwie fizyczne deski po dwóch sekundach pracy**. Gotowa scena `scenes/main.tscn` ma podłączone narzędzie produkcji, stację i logistykę. Nie wymaga dodatkowego montażu w edytorze.

Aktualne rozszerzenie to **Kuźnia za dwa kamienie** oraz receptura **ruda + deska → miecz**. To samo narzędzie Order Craft rozpoznaje rodzaj ukończonej stacji. Produkcję z dwóch składników i obowiązkową dostawę miecza do zbrojowni opisuje [FORGE_AND_EQUIPMENT.md](FORGE_AND_EQUIPMENT.md); poniżej pozostaje instrukcja produkcji desek.

## Uruchomienie pełnego cyklu

1. Uruchom **F5**. Domyślnie powstaje wyspa, pracownik, kryształ i trzy luźne kamienie. Fale przeciwników są początkowo zatrzymane.
2. W dolnym pasku wybierz **Buduj → Funkcjonalne → Pień Cieśli**, następnie **LPM** na wolnej powierzchni obok pracownika. Stacja kosztuje jeden kamień. Zostaw dojście z boku oraz wolny sąsiedni kafelek na deski.
3. Wybierz **Kop pojedynczo / Mine** i kliknij pień dostępnego drzewa. Po sekundzie rąbania powstaną trzy kłody.
4. Wybierz czwarty przycisk **Zleć produkcję / Order Craft**, następnie kliknij **ukończony** Pień Cieśli. Każde kliknięcie zamawia jedną partię. Pracownik podniesie kłodę, podejdzie do stacji i po dwóch sekundach wypuści dwie deski. Sam blueprint nie przyjmuje zamówień produkcji.
5. Wybierz **Buduj → Magazyn**. Jedna deska zostanie zużyta na płytkę. Luźne surowce po osiadaniu dostają HAUL i trafiają do nowego magazynu.
6. Kolejne zamówienie przy pniu pobierze kłodę z magazynu. Deski również trafią do niego przez HAUL; można je zużyć na schody, dalsze magazyny i stojak na broń.

**Home** losuje nową wyspę, o ile `island_seed = 0`. Ustawienie `island_seed = 12345` daje powtarzalny przykład. Klawisz **7** wybiera wcześniejszy płaski teren; ma trzy kamienie i jedną startową kłodę zamiast drzew. **8** wraca do wyspy. **Shift+LPM** usuwa blok natychmiast, co pozwala sprawdzić przerwanie pracy po zniszczeniu pnia albo dojścia.

## Koszty i typy materiałów

`BlockCatalog.BUILD_COSTS` jest źródłem receptur dla kolejki, pracownika, finalizacji budowy oraz opisów w panelu.

| Obiekt | ID konstrukcji | Koszt jednej sztuki |
|---|---:|---|
| Mały klocek | 2 | 1 × STONE_CHUNK, materiał 2 |
| Duży klocek / cegła | 9 | 1 × STONE_CHUNK, materiał 2 |
| Magazyn | 10 | 1 × WOOD_PLANK, materiał 6 |
| Schody | 11 | 1 × WOOD_PLANK, materiał 6 |
| Stojak na broń | 12 | 1 × WOOD_PLANK, materiał 6 |
| Pień Cieśli | 13 | 1 × STONE_CHUNK, materiał 2 |
| Kuźnia | 14 | 2 × STONE_CHUNK, materiał 2 |

Kłoda ma `material_id = 5`, deska `material_id = 6`, ruda `material_id = 3`, a miecz `material_id = 7`. `DebrisBlock.ResourceType` to osobny enum: STONE_CHUNK=0, ORE_CHUNK=1, WOOD_LOG=2, WOOD_PLANK=3, SWORD=4. Nie przekazuj wartości tego enuma zamiast `material_id` do magazynu lub `spawn_debris()`.

Deska ma jasny kolor, płaski model i kształt kolizji 0,38×0,12×0,38 m. Typ przechodzi bez zmiany przez fizyczny drop, rezerwację, podniesienie, model przy pracowniku, awaryjne upuszczenie i składowanie. Usunięcie zbudowanego obiektu odzyskuje materiał zapisany podczas budowy; duża cegła zwraca jedną sztukę, mimo zajmowania dwóch komórek.

## Start bez magazynu

Pierwszy magazyn wymaga deski, więc przed jego powstaniem istnieje jawny wyjątek logistyczny: **gdy nie ma żadnego aktywnego magazynu**, BUILD i CRAFT_PLANKS mogą rezerwować pasujące, uśpione surowce leżące luzem. Obowiązuje ten sam ścisły typ i wyłączna rezerwacja konkretnego ciała. Pozwala to wykonać cykl kamień → pień → kłoda → deski → magazyn.

Gdy istnieje choć jeden aktywny magazyn, oba zadania korzystają wyłącznie z pasującego zapasu `stored=true`. Luźna kłoda obok magazynu musi najpierw przejść HAUL. Brak odpowiedniego materiału pozostawia zlecenie PENDING; kamień, ruda i kłoda nie zastępują deski. Zburzenie wszystkich magazynów ponownie otwiera możliwość odbudowy z luźnych surowców.

CRAFT_SWORD zawsze wymaga magazynu. SUPPLY_RACK może pobrać wolny miecz także z ziemi, ale nie przejmuje ciała zarezerwowanego przez innego pracownika do HAUL.

## Podział odpowiedzialności

| Plik | Zmiana |
|---|---|
| `scripts/economy/block_catalog.gd` | WOOD_PLANK, CHOPPING_BLOCK, słownik kosztów, nazwy, modele i kształty. |
| `scripts/economy/debris_block.gd` | Typ deski; wspólne osiadanie Jolt, podnoszenie i zgłaszanie HAUL. |
| `scripts/ai/task_manager.gd` | CRAFT_PLANKS, wymagany materiał, rezerwacja wejścia oraz wyłączność stacji. |
| `scripts/economy/warehouse_inventory.gd` | Filtrowanie zapasu po typie, kontrola typu przed podniesieniem, własność konkretnych ciał. |
| `scripts/ai/worker_ai.gd` | Pobranie wejścia, podejście z boku, dwusekundowa praca i obsługa przerwań. |
| `scripts/world/voxel_world_manager.gd` | Walidacja receptury budowy i stacji, atomowa finalizacja produkcji, bezpieczne miejsca wyników. |
| `scripts/world/voxel_pathfinder.gd` | Pień jest solidną przeszkodą; jego wierzch nie jest stanowiskiem chodzalnym. |
| `scripts/ui/main_hud.gd` | Czwarty przycisk narzędzia, Pień Cieśli w Funkcjonalnych i widoczne koszty. |
| `scripts/system/player_controller.gd` | Tryb CRAFT i LPM na gotową stację; kliknięcia wykonywane w kroku fizyki. |

Pień jest konstrukcją ID13 we wspólnej statycznej siatce, bez osobnego węzła `ChoppingBlock`. Jego model przedstawia pień z siekierą, natomiast kolizja zajmuje pełną komórkę 1×1×1. Pracownik wybiera chodzalną podporę w sąsiedniej kolumnie XZ, najwyżej o jeden poziom niżej niż komórka stacji, i sprawdza zasięg ręki oraz przeszkody. Nie wchodzi na wierzch pnia. Duch stacji nie blokuje ruchu i nie umożliwia produkcji.

## Rezerwacje i maszyna stanów

```text
IDLE
  → rezerwacja zadania i konkretnego pasującego zasobu
  → FETCHING_RESOURCE: dojście, podniesienie jednej kłody
  → MOVING_TO_TASK: transport do sąsiedniego stanowiska przy pniu
  → WORKING: 2 sekundy ciągłego dostępu
  → complete_craft(): zużycie kłody i dwa fizyczne wyniki
  → IDLE

Deski → osiadanie Jolt → HAUL → magazyn → BUILD
```

Każde kliknięcie tworzy oddzielne zlecenie CRAFT_PLANKS. Jeden pień może mieć wiele oczekujących partii, lecz tylko jedną RESERVED, również podczas pobierania materiału. Kolejka może przydzielać inne dostępne zadania, jeśli danej partii brakuje kłody lub stacja jest zajęta. Rycerze nadal pomijają zadania gospodarcze.

BUILD, oba typy CRAFT i SUPPLY_RACK współdzielą `get_build_resource()`, `take_build_resource()` oraz `is_build_resource_loose()`. `required_material` określa dokładny typ bieżącego wejścia, a `resource_withdrawn` odróżnia rezerwację od już niesionego materiału. Własność zadania i zasobu jest kontrolowana przed podniesieniem. Receptury wieloskładnikowe rezerwują cały komplet przez `reserve_batch()` i zapisują dostawy między kolejnymi kursami.

`complete_craft()` ponownie sprawdza gotową stację, właściciela zadania, stan WORKING, upływ dwóch sekund, zasięg oraz niesioną kłodę. Najpierw znajduje dwa wolne miejsca obok stacji z rzeczywistym podparciem, poza blokami, postaciami i istniejącym gruzem. Dopiero potem zeruje ładunek, zamyka zadanie i tworzy dwie deski. Operacja nie zawiera `await`; ponowne wywołanie nie tworzy kolejnego wyniku. Deski początkowo mają `stored=false`, więc muszą osiąść i zostać dostarczone przez HAUL.

## API

```gdscript
var cost: Dictionary = BlockCatalog.build_cost(BlockCatalog.STAIRS) # {6: 1}
var material: int = BlockCatalog.build_material(BlockCatalog.STAIRS) # 6
var warehouse: WarehouseInventory = world.get_warehouse()
var available_logs: int = warehouse.available_count(worker.current_cell, BlockCatalog.WOOD_LOG)

# Komenda gracza: jednorazowa partia; kolejka poczeka na wejście.
var accepted: bool = world.request_craft(station_cell)

# Niskopoziomowe API zapasu, używane przez TaskManager:
var reserved: bool = warehouse.reserve(task_id, worker.current_cell, BlockCatalog.WOOD_LOG)
var resource: Node3D = warehouse.get_reserved_resource(task_id)
# Po dojściu do punktu obsługi: oddaje materiał albo 0 przy braku poprawnej rezerwacji.
var picked_material: int = warehouse.take_reserved(task_id, BlockCatalog.WOOD_LOG)
```

W zwykłej rozgrywce nie rezerwuj materiału drugi raz poza TaskManagerem. `reserve()` zapamiętuje także oczekiwany typ konkretnego ciała; zmiana typu, obudzenie, usunięcie lub opuszczenie strefy magazynu unieważnia odbiór. Parametr `material_id = 0` w niskopoziomowych zapytaniach zachowuje zgodność z dawnymi odczytami wszystkich typów; BUILD i CRAFT zawsze używają dokładnej wartości.

`commit_build(cell, payment, worker = null)` odrzuca niewłaściwy typ lub ilość materiału przed zmianą świata. Koszt jednej sztuki można przekazać jako ID, a Kuźnia wymaga `[2, 2]`. WorkerAI przekazuje wykonawcę, aby sprawdzić również pokwitowania pobrania i dostawy. Po sekundzie pracy finalizacja zapisuje konstrukcję i pełny koszt, usuwa blueprint oraz aktualizuje mesh, kolizję, A* i funkcje obiektu. Wywołanie bez pracownika służy inicjalizacji/testom i samo nie pobiera zapasu. `place_blueprint(cell)` bez typu oznacza mały klocek za kamień.

## Przerwania i ograniczenia

- Utrata drogi, panika lub przezbrojenie zwalnia rezerwację. Niesiona kłoda albo materiał budowlany zostaje upuszczony dokładnie raz. Istniejące zlecenie wraca do PENDING; po ponownym dojściu czas pracy zaczyna się od początku.
- Wykopanie pnia lub utrata jego podpory usuwa związane zamówienia produkcji. Pracownik oddaje rezerwację albo upuszcza pobraną kłodę. Nowy pień postawiony w tej samej komórce wymaga nowych zamówień.
- Brak miejsca na dwie deski nie zużywa kłody i nie tworzy częściowej partii. Pracownik przerywa próbę, upuszcza wejście i zwalnia stację.
- Zmiana zajętości magazynu nadal aktualizuje A*; pracownik próbuje objazdu, a jeśli go nie ma, zachowuje materiał przez awaryjny drop.
- Kuźnia kosztuje dwa kamienie, pozostałe obecne konstrukcje jedną sztukę wymaganego materiału. Produkcja obejmuje 1 kłodę → 2 deski oraz 1 rudę + 1 deskę → 1 miecz; zamówienia CRAFT nie odnawiają się automatycznie. Nie ma osobnego etapu wytapiania sztabek.
- Ruch kapsułki pozostaje kinematyczny. Fizyczny zapas blokuje płytkę magazynu, ale luźny gruz poza magazynami nie jest dynamiczną przeszkodą A*.

## Weryfikacja

Historyczna walidacja etapu Pnia Cieśli w Godot **4.7.2** z Jolt: **2591 sprawdzeń PASS w 21 zestawach**, bez błędów skryptów. Zestawy `tests/craft_inventory_test.gd` i `tests/crafting_poc_test.gd` sprawdzają dobór typu, rezerwacje wielu pracowników, wyłączność stacji, start bez magazynu, transport, dwusekundową pracę, dokładnie dwa wyniki, przerwania i brak duplikacji. Testy budowania używają materiałów zgodnych z recepturami.

```powershell
godot --headless --path . --script res://tests/craft_inventory_test.gd
godot --headless --path . --script res://tests/crafting_poc_test.gd
```

Renderowany test **Forward+/D3D12** użył rzeczywistych kliknięć LPM w pełnym cyklu: kamień → Pień Cieśli → CHOP (3 kłody) → CRAFT (2 deski) → magazyn za deskę → HAUL. Końcowy dostępny zapas wyniósł **2 kamienie, 2 kłody i 1 deskę**. Podglądy: [produkcja na wyspie](../../output/crafting-island.png), [ukończony magazyn](../../output/crafting-island-stockpile.png).
