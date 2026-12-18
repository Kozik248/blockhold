# Typy bloków i zgodność zapisu

Jedynym źródłem nazw identyfikatorów jest `BlockCatalog.BlockType` w
`scripts/economy/block_catalog.gd`. Wartości zachowują dotychczasowy format danych;
refaktoryzacja nie zmienia numeracji istniejących prefabów ani zapisów gry.

| Nazwa enuma | Bajt | Zastosowanie |
| --- | ---: | --- |
| `AIR` | 0 | Powietrze, pusta komórka; brak niesionego materiału |
| `DIRT` | 1 | Ziemia |
| `STONE` | 2 | Skała i mały klocek budowlany |
| `ORE` | 3 | Ruda |
| `GOLD` | 4 | Historyczny złoty blok podpory w demonstratorach |
| `WOOD_LOG` | 5 | Materiał fizycznej kłody |
| `WOOD_PLANK` | 6 | Materiał deski |
| `SWORD` | 7 | Materiał miecza |
| — | 8 | Zarezerwowany; nie używać |
| `LARGE_BLOCK` | 9 | Duży klocek zajmujący kilka komórek |
| `STOCKPILE` | 10 | Płytka magazynu |
| `STAIRS` | 11 | Schody |
| `WEAPON_RACK` | 12 | Zbrojownia |
| `CHOPPING_BLOCK` | 13 | Pień cieśli |
| `FORGE` | 14 | Kuźnia |
| `CUSTOM` | 15 | Pierwszy dostępny identyfikator własnego prefabu |

Drzewa są osobnymi `TreeEntity`, dlatego nie ma identyfikatorów
`TREE_TRUNK` ani `TREE_LEAVES`. Nie należy przypisywać ich do historycznych
wartości 4 i 5.

## Typowanie kodu

Parametry identyfikujące bloki oraz materiały korzystają z
`BlockCatalog.BlockType`. Przykład:

```gdscript
var selected_block: BlockCatalog.BlockType = BlockCatalog.BlockType.FORGE
world.request_blueprint(cell, selected_block, rotation)

if world.get_voxel_material(cell) == BlockCatalog.BlockType.AIR:
    # Pusta komórka.
    pass
```

Katalog ma typowane słowniki indeksowane przez `BlockType`. Generator,
mesher, integralność strukturalna, nawigacja, zadania, interfejs i logistyka
odwołują się do nazw enuma. Liczby określające rozmiar świata, rotację,
indeks tablicy, czas, liczbę przedmiotów czy stan maski BFS pozostają liczbami;
nie identyfikują bloków.

Projekt ustawia `debug/gdscript/warnings/int_as_enum_without_cast = 2`:
niejawne przekazanie liczby całkowitej do parametru enuma jest błędem skryptu.
W kodzie gry wybieraj nazwaną wartość `BlockType`; jawne `as BlockType`
stosuj przy odczycie zwalidowanego bajtu, danych zapisu lub własnego ID prefabu.
Numery zapisane w `.tscn` pozostają liczbami zgodnie z formatem scen Godota.

### Dwa różne enumy surowców

Edytowalne receptury `BlockDefinition.build_cost` i `craft_inputs` nadal
korzystają z `DebrisBlock.ResourceType`. To osobna przestrzeń identyfikatorów:

| `ResourceType` w recepturze | Wartość | `BlockType` materiału w świecie |
| --- | ---: | --- |
| `STONE_CHUNK` | 0 | `STONE` (2) |
| `ORE_CHUNK` | 1 | `ORE` (3) |
| `WOOD_LOG` | 2 | `WOOD_LOG` (5) |
| `WOOD_PLANK` | 3 | `WOOD_PLANK` (6) |
| `SWORD` | 4 | `SWORD` (7) |

Przykładowo koszt kuźni pozostaje
`{DebrisBlock.ResourceType.STONE_CHUNK: 2}`. Katalog przelicza te klucze
na `BlockType` dla wewnętrznych kosztów i rezerwacji logistyki. Nie wolno
zamieniać klucza receptury 0 na `BlockType.AIR`.

## Własne sceny bloków

Własne prefaby mogą zachować unikalne identyfikatory 15–255, np. istniejący
prefab 42. Enum GDScript jest typowanym identyfikatorem całkowitoliczbowym;
nie zamyka rejestru na zestaw nazwanych wartości. Przy granicy danych użyj
rzutowania `42 as BlockCatalog.BlockType`, a następnie zarejestruj scenę
w katalogu. Można też dopisać czytelną nazwę do enuma z tą samą wartością.
Istniejących ID nie renumeruj. Katalog nadal odrzuca kolizje ID i nieprawidłowe
definicje, a walidator zapisu wymaga zarejestrowanych prefabów.

## PackedByteArray i Save/Load

`voxels`, `pending_voxels` i `blueprints_voxels` pozostają `PackedByteArray`.
Wartość enuma zapisuje się do nich jako ten sam bajt 0–255:

```gdscript
voxels[StructuralIntegrityManager.index_of(cell)] = BlockCatalog.BlockType.ORE
var material: BlockCatalog.BlockType = int(voxels[index]) as BlockCatalog.BlockType
```

Nie powstaje tablica obiektów ani dodatkowy koszt pamięci na woksel.
Objętość 64 × 48 × 64 nadal zajmuje 196 608 bajtów na jedną tablicę.
Format kompresji ZSTD, klucze danych zapisu i `SaveManager.FORMAT_VERSION`
pozostają bez zmian. Odczyt danych rzutuje liczby na enum po walidacji;
stare zapisy zachowują znaczenie swoich identyfikatorów.

## Miejsca zmienione w projekcie

- `scripts/economy/block_catalog.gd`, `scripts/economy/block_definition.gd`: enum, typowane
  klucze rejestru i kosztów, typowane API prefabów, konwersja receptur.
- `scripts/world/voxel_world_manager.gd`: generowanie ziemi, skały i rudy;
  demonstratory, blueprinty, budowanie, kolizje, odzysk materiałów i odczyt zapisu.
- `scripts/world/voxel_chunk_mesher.gd`, `scripts/world/structural_integrity_manager.gd`:
  identyfikatory siatek, wykrywanie powietrza i BFS. Maski `visited` pozostają
  osobnymi danymi 0/1.
- `scripts/world/voxel_pathfinder.gd`, `scripts/ai/agent_locomotion.gd`,
  `scripts/combat/combat_rules.gd`: podłoże, prześwit, przeszkody, profile schodów
  i magazynów oraz widoczność podczas walki.
- `scripts/ai/task_manager.gd`, `scripts/economy/warehouse_inventory.gd`,
  `scripts/ai/worker_ai.gd`, `scripts/ai/enemy_ai.gd`: wymagania materiałowe,
  rezerwacje, auto-crafting, ładunki i loot.
- `scripts/economy/debris_block.gd`, `scripts/economy/debris_pool.gd`,
  `scripts/economy/stored_resource.gd`, `scripts/world/tree_entity.gd`,
  `scripts/economy/weapon_rack.gd`, `scripts/world/home_crystal.gd`: fizyczne surowce,
  stosy, miecze, drewno i przywoływanie.
- `scripts/ui/main_hud.gd`, `scripts/system/player_controller.gd`: typowane wybieranie
  bloku, sygnały i podgląd budowy.
- `scripts/system/save_state_validator.gd`: sprawdzanie tych samych ID i rzutowanie
  danych odczytu. `project.godot`: błąd przy niejawnej konwersji liczby na enum.
- Testy tych systemów używają nazw enuma. Test `tests/block_type_enum_test.gd`
  celowo sprawdza dotychczasowe wartości liczbowe jako kontrakt zgodności.

Przykładowe fragmenty rzeczywistej zmiany w `VoxelWorldManager`:

```diff
-voxels.fill(0)
+voxels.fill(Blocks.BlockType.AIR)

-voxels[Integrity.index_of(cell)] = 3
+voxels[Integrity.index_of(cell)] = Blocks.BlockType.ORE

-if get_voxel_material(top) != 1 or rng.randf() >= surface_ore_probability:
+if get_voxel_material(top) != Blocks.BlockType.DIRT or rng.randf() >= surface_ore_probability:

-func can_place_blueprint(cell: Vector3i, block_id: int = 2, rotation: int = 0) -> bool:
+func can_place_blueprint(cell: Vector3i, block_type: Blocks.BlockType = Blocks.BlockType.STONE, rotation: int = 0) -> bool:

-func _sample(data: PackedByteArray, p: Vector3i) -> int:
+func _sample(data: PackedByteArray, p: Vector3i) -> Blocks.BlockType:
```

Tablice płatności i transportu zachowują `Array[int]` na granicy istniejącego
formatu danych. Każdy element identyfikuje materiał nazwą `BlockType`; odczyt
elementu do parametru enuma używa jawnego rzutowania. `commit_build()` zachowuje
parametr płatności `Variant`, ponieważ obsługuje zarówno jeden materiał, jak
i tablicę wielu składników; typ budowanego bloku pochodzi z blueprintu.
