# Magazyny: stosy do czterech sztuk

Aktualizacja wydajności: zapas korzysta teraz z `StoredResource` (Node3D)
i jednego wspólnego kolidera na stos; dostawa zwraca RigidBody do puli.
Reguły pojemności, typu, wysokości i rezerwacji pozostają. Poniższe odwołania
do zamrożonych ciał opisują wcześniejszą implementację.
Aktualne API: [EXTREME_OPTIMIZATION.md](../testing/EXTREME_OPTIMIZATION.md).

Każda **wybudowana** płytka Magazynu ma maksymalnie cztery fizyczne surowce jednego typu. Pusta płytka przyjmuje dowolny typ. Pierwszy przedmiot ustala typ stosu; zabranie ostatniego przywraca `stored_type = -1`. Rezerwacja materiału do budowy, rzemiosła lub przywołania nadal zajmuje miejsce, aż pracownik faktycznie podniesie przedmiot.

Pełne źródła:

- [WarehouseInventory](../../scripts/economy/warehouse_inventory.gd): rejestry stosów, walidacja typu i pojemności, wysokości, rezerwacje oraz kompaktowanie.
- [WorkerAI](../../scripts/ai/worker_ai.gd): wybór osiągalnej, pasującej palety i zmiana celu po zajęciu ostatniego miejsca przez innego cywila.
- [VoxelWorldManager](../../scripts/world/voxel_world_manager.gd): atomowa dostawa i ochrona stosu przed przecięciem przez nową konstrukcję.
- [DebrisBlock](../../scripts/economy/debris_block.gd): zamrażanie magazynowe i przywracanie fizyki.
- [TaskManager](../../scripts/ai/task_manager.gd): zachowanie bilansu produktu przewożonego przez HAUL, także po wyczyszczeniu zadania źródłowego.

## Dane i API

`WarehouseInventory.MAX_STACK_SIZE = 4`. Publiczny słownik `stacks` zawiera wpis dla każdej gotowej, istniejącej palety, również pustej:

```gdscript
# Kluczem jest Vector3i palety, nie pozycja podejścia pracownika.
stacks[cell] = {
    "stored_type": -1, # DebrisBlock.ResourceType; -1 oznacza pusty stos.
    "current_count": 0,
    "items": []       # Referencje do ciał, od dołu do góry.
}
```

`stored_type` jest enumem kategorii surowca. Koszty i rezerwacje nadal sprawdzają dokładny `BlockCatalog` material ID. Liczniki pochodzą z rzeczywistych ciał `stored=true`; skasowanie lub podniesienie ciała nie pozostawia wirtualnej sztuki zapasu.

```gdscript
var inventory := world.get_warehouse()
var stack: Dictionary = inventory.get_stack(cell) # Kopia rekordu do odczytu.
var allowed: bool = inventory.can_accept(cell, material_id)
var position: Vector3 = inventory.next_drop_position(cell, material_id)
var access: Vector3i = inventory.get_access_cell(cell, worker.current_cell, null, material_id)

# Preferuj tę transakcję zamiast samodzielnego spawnu ciała stored=true.
# null oznacza odmowę; materiał nadal należy do wywołującego.
var deposited: DebrisBlock = world.deposit_resource(material_id, cell)
```

`next_drop_position()` zwraca **globalną pozycję środka** przyszłego ciała albo `Vector3.INF`, jeśli miejsce jest niezgodne, pełne lub zablokowane fizycznie. Bez preferowanej palety wybiera pasującą dostępną płytkę. Jawnie podana płytka nie jest zastępowana inną w samej transakcji; WorkerAI wybiera nowy cel i rzeczywiście do niego idzie.

Przy ręcznym wpinaniu istniejącego ciała `register_stored(body, cell)` ponownie sprawdza pojemność, ustawia jego transformację oraz zamraża je przed zmianą grafu. Odmowa przywraca fizykę ciała. API nie rezerwuje miejsc na czas marszu: równoczesne dostawy rozstrzyga końcowa walidacja.

## Wysokość i fizyka

Wszystkie sztuki są wycentrowane w X/Z. Ich środek ma lokalną wysokość:

```gdscript
y = cell.y + BlockCatalog.STOCKPILE_HEIGHT \
    + item_height * 0.5 + stack_index * (item_height + STACK_GAP)
```

`item_height` pochodzi z kanonicznego kolidera danego surowca: kamień/ruda 0,40 m, kłoda 0,24 m, deska/miecz 0,12 m. `STACK_GAP = 0.01` m oddziela warstwy. Pełnowymiarowy gruz po składowaniu przyjmuje standardowy model surowca. Orientacja jest wyrównana do świata wokselowego.

`store_on_stockpile()` ustawia `freeze_mode = FREEZE_MODE_STATIC`, `freeze = true`, `sleeping = true` oraz zerowe prędkości. Kolider zostaje aktywny, więc stos blokuje kapsułki fizycznie. Samo `sleeping` nie wystarczyłoby przy uderzeniu innego ciała. Po zabraniu dolnej lub środkowej sztuki pozostałe referencje są przestawiane w dół, bez pustych poziomów i bez symulacji przewracania.

Po zniszczeniu płytki lub wyjściu zasobu poza jej strefę `release_from_stockpile()` wyłącza freeze i sleep. Zasób spada, a nowe HAUL zgłasza dopiero po ponownym ustabilizowaniu. Przedmioty odrzucone z powodu limitu lub niepasującego typu pozostają fizycznymi surowcami.

## Dostawa, nawigacja i budowanie

HAUL wybiera osiągalną paletę z wolnym miejscem i właściwym typem. Pracownik obsługuje stos z sąsiedniego pola, z kontrolą rzeczywistego zasięgu i przeszkód. Jeśli cel zapełni się podczas marszu, pracownik zachowuje ładunek i szuka innej palety. Gdy żadna nie jest dostępna, upuszcza dokładnie jeden fizyczny przedmiot; nic nie znika ani się nie powiela.

Maska A* zmienia się wyłącznie przy przejściu **0 → 1** lub **1 → 0**. Dodanie drugiej, trzeciej lub czwartej sztuki, rezerwacje oraz pobranie części stosu nie przebudowują grafu. Ostatnie pobranie odblokowuje przejście synchronicznie, przed odroczonym usunięciem węzła.

Można zaplanować blueprint nad zapasem, ale rozpoczęcie i zatwierdzenie budowy czeka, jeżeli rzeczywista geometria nowego klocka przecina zamrożone surowce. Gdy kolidujące sztuki zostaną pobrane, projekt staje się gotowy. Zwykły luźny gruz zachowuje wcześniejsze zachowanie.

## Próba w edytorze

1. Uruchom **F5 → Nowa Gra**. Wybuduj Pień Cieśli i zaplanuj kilka magazynów na powierzchni terenu; produkcja desek uruchomi się automatycznie.
2. Zleć wydobycie przynajmniej pięciu kamieni i ścięcie drzew. Obserwuj osobne stosy: kamień i drewno nie dzielą jednej płytki, a piąty kamień trafia na kolejną.
3. Zostaw początkowo tylko jedną paletę: po czterech sztukach dalszy HAUL czeka na miejsce. Jeśli cywil już niesie surowiec, a ostatnie miejsce zajmie inny, wybiera nową paletę lub bezpiecznie go upuszcza.
4. Zleć budowę zużywającą cztery kamienie. Stos zmniejsza się bez luk; po ostatniej sztuce pole staje się przechodnie i może przyjąć np. kłody.
5. Użyj **Shift+LPM** na zajętej palecie. Oryginalne zasoby odzyskują grawitację i HAUL po ustabilizowaniu. Wybudowanie nowej palety pozwala ponownie je zebrać.

Nie trzeba przepinać scen ani zmieniać ustawień Jolt. Gotowy projekt używa nowej logiki automatycznie.

## Walidacja

Nowy [warehouse_stack_test.gd](../../tests/warehouse_stack_test.gd) wykonuje **264 sprawdzenia**: wszystkie pięć kategorii, limit czterech, dokładne wysokości, fizyczne referencje, pobranie środka stosu z ważnymi rezerwacjami pozostałych sztuk, zmiany A*, odrzucenie nadmiaru, zniszczenie palety, wyścig dostaw i budowa nad zapasem. Test z prawdziwą fizyką Jolt uderza spadającym gruzem w stos czterech kłód i potwierdza zachowanie pozycji.

Regresje gospodarki, budowania, Forge, populacji i nawigacji oraz nowe testy: **2633 sprawdzenia PASS w 24 zestawach headless**. Dodatkowy [test renderowania](../../tests/warehouse_stack_render_test.gd) wykonał **22 sprawdzenia PASS** w Forward+/D3D12 i wyeksportował rzeczywisty obraz gry:

![Pięć magazynów, każdy z czterema surowcami jednego typu](../../output/warehouse-stacks.png)
