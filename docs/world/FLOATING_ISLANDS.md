# Proceduralne wyspy, drzewa i typy surowców

## Aktualizacja: ruda powierzchniowa

Aktualna wyspa ma 64×48×64 komórki i startuje z czterema cywilami bez
darmowych surowców; pełny opis bieżącego startu znajduje się w [README](../../README.md).
Poniższy opis pierwotnego demonstratora zawiera jego historyczne parametry.

Po wygenerowaniu ziemi i żył głębinowych `generate_island()` wywołuje
`_generate_surface_ore()`. Domyślnie 3% kolumn otrzymuje rudę ID3 zamiast
najwyższego voxela ziemi, a w wolnym miejscu nad nim powstaje drugi voxel
rudy. Złoże pozostaje połączone z wyspą. Sprawdzenie `Integrity.contains()`
oraz `raised.y < SIZE_Y - 1` zachowuje pusty margines tablicy.

Osobny RNG zależny od `last_island_seed` zapewnia powtarzalność i zachowuje
dawny rozkład żył głębinowych. W Inspectorze `Surface Ore Probability = 0.03`
oznacza 3%; wartość 0 wyłącza wyłącznie powierzchniowe złoża.

Drzewa nadal powstają wyłącznie na najwyższym bloku ziemi ID1. Wybór bazy
sprawdza wszystkie pola 3×3: muszą mieć jednakową wysokość, ID1 i nie mieć
drzew. Awaryjny taras usuwa również wystającą rudę i odtwarza ziemię bez
dropów. Aby zobaczyć zmianę, uruchom **F5 → Nowa Gra** lub zresetuj wyspę
przez **Home**. Odczyt starego zapisu zachowuje jego poprzedni teren.

Gotowy demonstrator jest w `scenes/main.tscn`. F5 uruchamia tryb **8** (`preset = 7` w Inspectorze). Tryby 1–7 zachowują wcześniejsze scenariusze.

## Próba w edytorze

1. Uruchom F5. Wyspa ma kryształ, jednego pracownika i trzy startowe kamienie. Pod wyspą nie ma fizycznej podłogi. Fale są początkowo wyłączone; **P** uruchamia je opcjonalnie.
2. Wybierz **Buduj → Funkcjonalne → Pień Cieśli** i kliknij wolną górną powierzchnię obok pracownika. Zbuduje stację za jeden startowy kamień. Zostaw obok niej wolne miejsce na pracownika i fizyczne wyniki produkcji.
3. Wybierz **Kop pojedynczo / Mine** i kliknij **LPM w pień drzewa**. Pracownik znajdzie dostępne sąsiednie pole, odczeka sekundę, usunie drzewo i wypuści dokładnie trzy kłody. Bez magazynu pozostają na ziemi.
4. Wybierz **Zleć produkcję / Order Craft** i kliknij ukończony Pień Cieśli. Pracownik przyniesie jedną kłodę i po dwóch sekundach pracy utworzy dwie fizyczne deski. **Buduj → Magazyn** zużyje jedną z nich na pierwszą płytkę. Od tego momentu luźne surowce trafiają do magazynu przez HAUL, a BUILD i CRAFT pobierają wyłącznie właściwy typ z jego zapasu. Panel rozróżnia kamień, rudę, kłody i deski. Szczegóły: [CRAFTING_SYSTEM.md](../economy/CRAFTING_SYSTEM.md).
5. Kliknięcie terenu narzędziem Mine zleca MINE. Ziemia nie daje surowca; pod nią jest skała, a wewnątrz skały metaliczne złoża rudy. Kamieniołom nadal wyznacza paczkę zleceń; głębsze wydobycie wymaga dostępnego stanowiska lub schodów. Ruda nie zastępuje kamienia ani deski w recepturach budowy.
6. **Home** odtwarza świat. `VoxelWorldManager.island_seed = 0` losuje przy tym nowy seed. Ustaw **12345**, aby odtworzyć sprawdzony przykład: baza `(7,10,8)`, sześć drzew. W próbie produkcji pień postawiono w `(6,11,9)`, na górze ziemi `(6,10,9)`.

Kamera zachowuje dotychczasowe sterowanie: WASD/strzałki, Q/E, MMB i rolka. Jej punkt obrotu i początkowa wysokość są ustawiane na podstawie znalezionej powierzchni bazy.

## Kod i integracja

| Plik | Odpowiedzialność |
|---|---|
| `scripts/world/voxel_world_manager.gd` | Generowanie wyspy, start bazy, fabryka surowców, indeks drzew, raycast i integracja świata. |
| `scripts/world/tree_entity.gd`, `scenes/tree.tscn` | Osobna encja z pniem, koroną i obszarem kliknięcia; jednorazowe ścięcie. |
| `scripts/economy/block_catalog.gd` | Kolory terenu, metaliczna ruda, współdzielone modele i kształty surowców. |
| `scripts/economy/debris_block.gd` | Typ zasobu, fizyka Jolt, osiadanie, HAUL i atomowe podnoszenie. |
| `scripts/ai/task_manager.gd` | CHOP_TREE z rezerwacją konkretnego drzewa i WeakRef. |
| `scripts/ai/worker_ai.gd` | Podejście z boku, sekundowe rąbanie, przerwania i transport właściwego modelu. |
| `scripts/economy/warehouse_inventory.gd` | Fizyczny zapas oraz `count_by_material()` i `material_count(id)`. |
| `scripts/world/voxel_pathfinder.gd` | Osobna maska pni; lokalna aktualizacja grafu po usunięciu drzewa. |
| `scripts/world/structural_integrity_manager.gd` | BFS od kotwic lewitującego rdzenia zamiast od Y=0. |
| `scripts/system/player_controller.gd` | Narzędzie Mine rozpoznaje drzewo przed wyborem voxela. |

```text
Main
├── CameraBase → CameraElevation → Camera3D
├── Ground                    [wyłączony w trybie wyspy]
├── VoxelWorldManager
│   ├── Environment
│   │   └── TreeEntity × N
│   │       ├── Trunk / Crown (MeshInstance3D)
│   │       └── PickArea (Area3D, warstwa 5)
│   ├── Chunk / PendingMesh
│   ├── StructuralIntegrityManager / VoxelPathfinder
│   ├── TaskManager / WarehouseMarker / Blueprints
│   ├── HomeCrystal / WorkerAI / WeaponRack
│   ├── EnemySpawner / Enemies
│   └── Debris → DebrisBlock × N
└── MainHUD / HUD / PlayerController / QuarryMarker
```

W gotowej scenie wszystko jest podłączone. Przy przenoszeniu zmian do innej sceny dodaj dziecko świata `Environment`, zachowaj `scenes/tree.tscn` oraz zaktualizuj wszystkie wymienione skrypty. Drzewa korzystają z warstwy fizyki **5**, czyli bitmaski **16**; raycast Mine sprawdza `2 | 16`, z `collide_with_areas = true`, dzięki czemu mur może zasłonić drzewo.

## Bryła wyspy i warstwy

`generate_island(seed_value)` wypełnia dane 16³. Używa `FastNoiseLite.TYPE_SIMPLEX_SMOOTH`, częstotliwości 0,19 i trzech oktaw. Gęstość jest sumą `1 - normalized_position.length_squared()` oraz szumu 3D o amplitudzie 0,23. Promień poziomy rośnie ku górze od 1,4 do 6,6; asymetryczna skala pionowa daje płytki wierzch i dłuższy, zwężający się spód. Każda z sześciu granicznych warstw chunka pozostaje powietrzem.

Odłączone drobiny szumu są usuwane przed utworzeniem geometrii. Następnie skan kolumn od góry pokrywa je jedną lub dwiema warstwami ziemi. Rdzeń pozostaje skałą. W jej wnętrzu losowane są początki krótkich żył: szansa 4% na początek, 2–5 kroków wzrostu do sąsiadującej skały. Daje to małe klastry, a nie gwarantowane dokładnie 10% rudy w każdym małym chunku. Awaryjnie powstaje jedna żyła, jeśli losowanie nie utworzyło żadnej. Żaden początkowy voxel rudy nie sąsiaduje z powietrzem.

| Dane terenu | ID | Wynik wykopania |
|---|---:|---|
| Powietrze | 0 | — |
| Ziemia | 1 | Brak surowca |
| Skała | 2 | STONE_CHUNK, `material_id = 2` |
| Ruda | 3 | ORE_CHUNK, `material_id = 3` |
| Drzewo — osobna encja | brak ID voxela | 3 × WOOD_LOG, `material_id = 5` |
| Pień Cieśli — produkcja z kłody | konstrukcja ID13 | 2 × WOOD_PLANK, `material_id = 6`, za 1 kłodę |

Enum `DebrisBlock.ResourceType` ma wartości 0/1/2/3; nie należy mylić ich z kluczem transportowym `material_id` 2/3/5/6. ID4 pozostaje zgodne ze starszymi demonstratorami. Kłody i deski są osobnymi ciałami, nie voxelami ID5/ID6 w siatce.

Greedy meshing nadal pomija wewnętrzne ściany. Ziemia ma zieloną górę i gliniane boki. Widoczne ściany rudy trafiają na osobną powierzchnię ArrayMesh z metalicznością 0,72 i chropowatością 0,28. Modele surowców różnią się kształtem: kamienna kostka, bryłka rudy, pozioma ośmiokątna kłoda z jaśniejszymi końcami oraz jasna, płaska deska. Fizyczne obrysy małych surowców mieszczą się w dotychczasowych miejscach magazynowych.

## Lewitacja, baza i drzewa

Wyspa nie może korzystać ze starej reguły „tylko Y=0 podtrzymuje strukturę”. Ma **cztery kotwice w centralnym rdzeniu**: X/Z 7–8, Y=6. Są zwykłymi, zniszczalnymi voxelami. BFS rozpoczyna się od istniejących kotwic, a odcięte od nich konstrukcje i części terenu odpadają. Usunięcie wszystkich kotwic powoduje utratę podparcia całej wyspy. To jawna reguła lewitacji PoC. Stare scenariusze nadal zaczynają BFS od podłoża Y=0.

Najwyższy voxel ziemi w każdej kolumnie ma 5% szansy na drzewo. Rozmieszczenie korzysta z osobnego RNG o seedzie wyprowadzonym z seeda wyspy. Liczba drzew jest losowa. Pnie zajmują wyłącznie maskę nawigacji i obszar kliknięcia; nie zmieniają `voxels`. Oba grafy, zwykły i oblężniczy, respektują drzewa. Wróg na tym etapie nie ścina drzew.

Po rozmieszczeniu drzew świat szuka najbliższego środkowi płaskiego obszaru 3×3 bez pni. Kryształ staje na jego środku, pracownik na sąsiedniej podporze, a kamera powyżej powierzchni. Jeśli szum lub gęsty las nie pozostawiły takiego miejsca, generator przygotowuje wyłącznie mały taras 3×3 i usuwa z niego drzewa bez łupu. Stare podłoże ma wyłączone renderowanie, warstwy, maskę i CollisionShape3D. Gruz poza wyspą spada do Kill-Z = −30; bezpodstawne blueprinty na Y=0 są odrzucane.

`generate_island()` jest funkcją danych, przydatną w testach; pełne odtworzenie uruchamiaj przez Home albo `_generate_demo()`, które czyszczą zadania, zasoby, encje, kotwice i graf przed ustawieniem nowej bazy.

## Rąbanie i logistyka

```gdscript
# Drzewo utworzone przez świat ma już model, indeks i maskę nawigacji.
var tree: TreeEntity = world.spawn_tree(soil_support_cell)
world.request_chop(tree) # Ten sam przepływ co Kop + LPM.

# Rzeczywisty zapas: liczba istniejących ciał stored=true.
var stock: Dictionary = world.get_warehouse().count_by_material()
var wood_count: int = stock.get(5, 0)
```

CHOP_TREE jest deduplikowany po ID instancji, ma właściciela i stan PENDING/RESERVED. WorkerAI szuka stanowiska w sąsiedniej kolumnie, z różnicą wysokości najwyżej jeden blok. Sprawdza osiągalność, zasięg ręki do 2 m i przeszkody w siatce. Sekunda pracy zaczyna się dopiero po dojściu. Zniknięcie drogi, panika lub przezbrojenie przerywają pracę i zwalniają rezerwację.

`TreeEntity.chop()` atomowo oznacza drzewo jako usunięte, usuwa jego maskę i zadanie, tworzy trzy kłody i wywołuje `queue_free()`. Ponowne wywołanie w tej samej klatce niczego nie daje. Wykopanie lub zawalenie podpory usuwa drzewo oraz jego zadanie **bez** kłód. Po ścięciu zwolniona komórka natychmiast wraca do grafu, bez przebudowy całego chunka.

Jolt usypia leżące zasoby; wtedy DebrisBlock zgłasza HAUL, jeśli istnieje magazyn. Bez magazynu kłody pozostają w świecie i mogą zostać później zabrane. ID materiału przechodzi bez zmiany przez `take()` → `carried_material` → `deposit_resource()`. Awaryjny drop również zachowuje typ. Rezerwacja magazynowa nie zamienia zasobu w licznik i nie otwiera jego zajętego pola w A*.

Budowa wymaga określonego materiału: kamienia dla małego/dużego klocka i Pnia Cieśli, deski dla magazynu, schodów i stojaka na broń. Kłody trzeba najpierw przetworzyć w Pniu Cieśli. Ruda pozostaje surowcem do składowania; ten etap nie dodaje hutnictwa ani receptur wieloskładnikowych. Ruch pracownika pozostaje kinematyczny.

## Weryfikacja

Historyczna walidacja etapu wysp przed dodaniem rzemiosła: Godot **4.7.2**, Jolt, **2225 sprawdzeń PASS w 19 zestawach**. Wówczas dodano:

- `tests/floating_island_test.gd` — 252: 16 seedów, marginesy, powtarzalność, warstwy, wewnętrzna ruda, spójność, kotwice, podparcie, baza, kamera, fallback tarasu, maski drzew, raycast, rzeczywisty spadek poza wyspę i reset.
- `tests/tree_logistics_test.gd` — 47: rezerwacje, sekundowe rąbanie, dokładnie trzy kłody, brak podwójnej nagrody, przerwania, utrata podpory, panika i przezbrojenie.
- `tests/resource_types_test.gd` — 38: geometria, materiały, rzeczywiste osiadanie Jolt, HAUL, magazyn, rezerwacje i autonomiczna dostawa drewna.
- Poprzednie 16 zestawów — 1888: meshing, BFS, nawigacja, logistyka, budowanie, walka, kamera i płaskie magazyny. Dwa testy dawnego domyślnego terenu wybierają teraz jawnie płaski scenariusz 7.

```text
godot --headless --path . --script res://tests/floating_island_test.gd
godot --headless --path . --script res://tests/tree_logistics_test.gd
godot --headless --path . --script res://tests/resource_types_test.gd
```

Starsze podglądy wyspy: [wyspa](../../output/floating-island.png), [ścięcie](../../output/island-chopped-logs.png), [dostawa drewna](../../output/island-wood-stockpile.png). Pokazują stan sprzed wprowadzenia receptur.

Aktualna próba Forward+/D3D12 użyła rzeczywistych kliknięć LPM: budowa pnia z kamienia → ścięcie drzewa → produkcja dwóch desek → magazyn za deskę → HAUL. Zakończyła się zapasem dwóch kamieni, dwóch kłód i jednej deski. Podglądy: [wyspa z produkcją](../../output/crafting-island.png), [ukończony magazyn](../../output/crafting-island-stockpile.png). Aktualna walidacja całego projektu: **2591 sprawdzeń PASS w 21 zestawach**, opisana w [CRAFTING_SYSTEM.md](../economy/CRAFTING_SYSTEM.md).

API szumu: [FastNoiseLite — dokumentacja Godot](https://docs.godotengine.org/en/stable/classes/class_fastnoiselite.html).
