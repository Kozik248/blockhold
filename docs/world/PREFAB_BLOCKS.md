# Bloki edytowane jako sceny Godota

Każdy budowalny typ ma scenę w `res://scenes/blocks/`. Nazwa, koszt, obrys, materiały i receptura są odczytywane z niej podczas uruchamiania gry. Menu **Buduj** pobiera listę z katalogu, więc dodanie poprawnej sceny nie wymaga dopisywania przycisku ani ID w `MainHUD`.

Źródła: [BlockDefinition.gd](C:/Users/Kozik-PC/Documents/Godot/blockhold/scripts/block_definition.gd), [BlockCatalog.gd](C:/Users/Kozik-PC/Documents/Godot/blockhold/scripts/block_catalog.gd), [katalog scen](C:/Users/Kozik-PC/Documents/Godot/blockhold/scenes/block_catalog.tscn), [VoxelWorldManager.gd](C:/Users/Kozik-PC/Documents/Godot/blockhold/scripts/voxel_world_manager.gd), [PlayerController.gd](C:/Users/Kozik-PC/Documents/Godot/blockhold/scripts/player_controller.gd).

## Pierwsza edycja: Kuźnia

1. Otwórz `res://scenes/blocks/forge.tscn`. Korzeń `Forge` ma skrypt `BlockDefinition.gd`; wybierz go, aby zobaczyć eksportowane pola w Inspectorze.
2. Zmień **Block Name** lub **Build Cost**, a wygląd edytuj przez `MeshInstance3D` i `Detail1`–`Detail9`: pozycję, rozmiar ich `BoxMesh` oraz materiały. Przy edycji kopii sceny użyj **Make Unique** dla współdzielonych zasobów, jeśli oryginał ma zachować wygląd.
3. Zostaw transformację korzenia jednostkową: pozycja i rotacja `0`, skala `1`. Przesuwaj dzieci. W gotowej Kuźni obrys zajmuje `[0,1]` na każdej osi; wizualne części i fizyczne kształty muszą mieścić się w zarezerwowanych komórkach. Dzieci `Node3D` nie mogą mieć `Top Level`.
4. Zapisz scenę, zatrzymaj uruchomioną grę i uruchom ją ponownie. Katalog i geometria chunków korzystają z danych zebranych podczas ładowania; edycja sceny nie odświeża już działającej sesji.
5. **F5 → Nowa Gra → Funkcje po lewej → Rzemiosło → Kuźnia**. Sprawdź nowy wygląd ducha, obróć go klawiszem **R** i zleć budowę. Ukończony budynek ma tę samą scenę oraz działające kolizje.

Istniejąca Kuźnia zachowuje ID `14`, koszt dwóch kamieni i recepturę miecza:

```gdscript
block_id = 14
is_functional_entity = true
build_cost = {0: 2}
greedy_cube = false
nav_obstacle = true
craft_inputs = {1: 1, 3: 1}
craft_output = 4
craft_output_count = 1
craft_seconds = 2.0
```

## Obrys i rzeczywista kolizja

Minimalne drzewo budynku funkcyjnego:

```text
Forge (Node3D + BlockDefinition.gd)
├── StaticBody3D
│   ├── CollisionShape3D     # BoxShape3D, disabled=true, metadata footprint=true
│   └── PhysicalCollision0   # BoxShape3D, disabled=false
├── MeshInstance3D
└── Detail1                 # dodatkowe MeshInstance3D / zagnieżdżone modele
```

Wymagane są dokładne nazwy **CollisionShape3D** i **MeshInstance3D**; mogą znajdować się głębiej w drzewie. Pierwszy kształt określa obrys zajętości i nie uczestniczy w fizyce. Dla jednej komórki ustaw jego `BoxShape3D.size = Vector3.ONE` i pozycję `(0.5,0.5,0.5)`. W Inspectorze dodaj mu metadane typu bool: **footprint = true**, a **Disabled** zaznacz.

Włączone kształty, np. `PhysicalCollision0`, również muszą być dziećmi `StaticBody3D` i używać `BoxShape3D`. Opisują rzeczywistą kolizję; budynek funkcyjny wymaga przynajmniej jednego. Katalog odczytuje ich transformacje wraz z transformacjami rodziców. Obrys i kolidery muszą być wyrównane do osi. Minimum obrysu musi mieć całkowite współrzędne, a rozmiar jest zaokrąglany w górę do liczby komórek. Obrys może mieć przesunięte minimum; katalog normalizuje scenę do minimalnego narożnika pola budowy.

Na `StaticBody3D` zachowaj warstwy z gotowych scen: `collision_layer = 2` (warstwa 2: Static voxels), `collision_mask = 15` (warstwy 1–4). Po ukończeniu funkcjonalnego budynku świat instancjonuje go pod `VoxelWorldManager/FunctionalEntities`. Placeholder w `voxels` zachowuje zajętość dla nawigacji i BFS; chunk nie tworzy drugiego modelu ani kolidera tego budynku.

## Koszty: enum surowca i ID materiału to różne liczby

Klucze `build_cost` i `craft_inputs` oraz pole `craft_output` używają **DebrisBlock.ResourceType**:

| Klucz w definicji | Typ | Wewnętrzny material_id |
|---:|---|---:|
| 0 | STONE_CHUNK | 2 |
| 1 | ORE_CHUNK | 3 |
| 2 | WOOD_LOG | 5 |
| 3 | WOOD_PLANK | 6 |
| 4 | SWORD | 7 |

Przykłady: `{0: 2}` to dwa kamienie, `{3: 1}` to jedna deska. `{2: 1}` oznacza kłodę, a nie kamień ID2. Ilości muszą być liczbami całkowitymi `1..16`; koszt budowy nie może być pusty. Katalog zamienia enumy na `material_id` używane przez istniejący transport i rezerwacje.

Bez rzemiosła pozostaw `craft_inputs = {}`, `craft_output = -1`, `craft_output_count = 0`. Dla stacji ustaw komplet wejść, wyjście `0..4`, liczbę produktów `1..16` i dodatni czas pracy, co najmniej `0.1 s`. Gotowa Kuźnia wymaga rudy i deski, a Pień Cieśli jednej kłody.

## Dodanie nowego typu

1. Skopiuj `forge.tscn` do np. `forge_variant.tscn`, albo przygotuj drzewo opisane wyżej.
2. Nadaj nowy **Block ID**, np. `15`, i własny **Block Name**. Dla nowego typu używaj wolnego ID `15..255`; ID musi być unikalne w katalogu. Istniejące `2,9,10,11,12,13,14` identyfikują już obecne bloki, a `1,3..8` są zarezerwowane dla terenu i surowców.
3. Dla kuźni zostaw **Is Functional Entity = true**, **Greedy Cube = false**, **Nav Obstacle = true**. Dostosuj koszt i model. Jeśli zachowasz recepturę oryginalnej Kuźni, kopia będzie stacją produkcji mieczy.
4. Otwórz `res://scenes/block_catalog.tscn`, zaznacz `BlockRegistry` i powiększ tablicę **Block Scenes**. Przeciągnij nową scenę z FileSystem do wolnego elementu. Zapisz katalog.
5. W **Project Settings → Globals → Autoload** istnieje już `BlockRegistry` wskazujący tę scenę, przed `SaveManager`. Nie dodawaj kolejnego singletona o nazwie `BlockCatalog`, bo to nazwa klasy skryptu.
6. W polach **Build Menu → Build Category / Build Subcategory** wpisz np. `Funkcjonalne` / `Rzemiosło`. Uruchom ponownie grę. Nowy typ pojawi się w tej kategorii i sekcji; puste pola korzystają z wartości domyślnych. Szczegóły: [BUILD_MENU.md](../ui/BUILD_MENU.md). Komunikaty `BlockCatalog` w Output wskazują błędną scenę, zduplikowany ID lub niespójny obrys.

Katalog nie skanuje automatycznie folderu: sceny dodaje się do eksportowanej tablicy. Domyślna lista obejmuje Mały Klocek, Duży Klocek, Schody, Magazyn, Stojak na Broń, Pień Cieśli i Kuźnię.

## Rendering i zachowania

**Pod kursorem** używana jest instancja wybranej sceny, tworzona dopiero przy zmianie typu. Zachowuje transformacje wszystkich podmodeli, a nadpisania materiałów nadają niebieski lub czerwony hologram. Przed wejściem do SceneTree usuwa się skrypty, połączenia sygnałów i grupy oraz wyłącza fizykę, timery, animacje, cząsteczki, audio i światła. Materiały sceny źródłowej pozostają nienaruszone. **Postawione projekty** są grupowane w `MultiMesh` według typu i korzystają z geometrii odczytanej z prefabów; każdy projekt nie tworzy całego drzewa węzłów.

**Strukturalny pełny prostopadłościan** z `greedy_cube = true` trafia do istniejącego greedy meshingu. Flaga wymaga pełnej bryły zgodnej z obrysem i kolizją oraz jednolitego, prostego materiału bez tekstury, emisji i metaliczności, z `roughness = 0.9`. Pozostałe konstrukcje, np. schody lub ozdobne cegły, ustawiają `greedy_cube = false`: katalog wypieka ich modele do tablic, a wątek meshera łączy powtarzane powierzchnie według `(block_id, material)` w chunku. Ukończone konstrukcje nie zachowują osobnych scen ani skryptów zachowania. Funkcjonalne budynki zachowują rzeczywiste instancje scen.

Własny skrypt korzenia budynku może dziedziczyć po `BlockDefinition.gd`. Świat przed dodaniem do drzewa ustawia metadane `world`, `cell`, `block_id`, `rotation`, a opcjonalnie wywołuje:

```gdscript
func configure_block(world: VoxelWorldManager, cell: Vector3i, rotation: int) -> void:
    # Zapamiętaj zależności; węzeł nie jest jeszcze w SceneTree.
    pass
```

W `configure_block()` zapamiętaj zależności i pole; funkcja jest wywoływana **przed `add_child()`**. Operacje wymagające rodzica, `get_tree()` lub globalnych współrzędnych rozpocznij w `_ready()`, pomijając wykonanie w edytorze przez `Engine.is_editor_hint()`. Nie rejestruj zadań i nie twórz encji w `_init()`: katalog i podgląd muszą tymczasowo instancjonować scenę poza drzewem, więc konstruktor również się wtedy wykonuje. Skrypty dzieci mogą odczytać metadane z korzenia, który jest ustawiany przed ich `_ready()`.

## Nawigacja i zgodność zapisów

Obrys określa zarezerwowane komórki i podparcie, nie tworzy dowolnego NavMesha. Istniejący profil Schodów ID11 wymaga dwóch stopni o wysokości `0.5/1 m` w jednej komórce, a Magazyn ID10 płytki kolizyjnej wysokości `0.15 m`. Katalog odrzuca zmianę tych profili. Nowy ID i dowolny wizualny kształt nie dodają automatycznie nowej reguły chodzenia po rampie lub obsługi magazynu; wymaga to rozszerzenia właściwego systemu. `nav_obstacle = true` blokuje zarezerwowane pola. Dla pełnego konstrukcyjnego prostopadłościanu, po którym mają chodzić pracownicy, ustaw tę flagę na `false`; dla nietypowej częściowej kolizji pozostaw `true`, dopóki nie dodasz odpowiedniego profilu nawigacji.

ID2 Małego Klocka jest współdzielony z naturalną skałą: zmiana jego prostej, jednolitej palety wpływa również na wygląd skalnych wokseli. Zmiany obrysu i kosztu budowanego Małego Klocka nie zmieniają jednostkowej kolizji ani wydobycia naturalnej skały. Dla niezależnego nowego budulca wybierz wolny ID od `15`.

Zachowuj ID i obrysy typów obecnych w istniejących zapisach. Nowe zapisy przechowują też `footprint_dimensions` konstrukcji i projektów: zmiana rozmiaru w katalogu powoduje odrzucenie odczytu przed zmianą bieżącego świata. Starsze zapisy bez tego pola nadal przechodzą dotychczasową walidację zajętości; nie zastępuje ona migracji definicji, szczególnie dla ID2 współdzielonego z sąsiadującą skałą. Niekompatybilną zmianę obrysu wprowadź jako nowy ID. Usunięcie definicji wymaganej przez zapis również uniemożliwia jego odczyt.

Zbudowane funkcjonalne sceny są odtwarzane po wczytaniu. Dowolny dodatkowy stan własnego skryptu, np. licznik lub prywatny timer, nie jest automatycznie serializowany — trzeba świadomie rozszerzyć zapis/odczyt.

## Sprawdzenie refaktoryzacji

W lokalnym Godot 4.7.2 z Jolt: **3054 sprawdzenia PASS w 22 zestawach**, dodatkowo **261 PASS w renderowanym zestawie Forward+/D3D12**. Zestawy obejmują katalog, izolację materiałów i hologramów, własne receptury, wielopolowe obrysy, nawisy, granice chunków, rzeczywiste kolizje, logistykę i zapis/odczyt. Jest to walidacja zachowania i geometrii, nie pomiar FPS.

Najważniejsze nowe testy: [prefab_catalog_test.gd](C:/Users/Kozik-PC/Documents/Godot/blockhold/tests/prefab_catalog_test.gd), [prefab_preview_test.gd](C:/Users/Kozik-PC/Documents/Godot/blockhold/tests/prefab_preview_test.gd), [prefab_world_test.gd](C:/Users/Kozik-PC/Documents/Godot/blockhold/tests/prefab_world_test.gd). Uruchom przykładowo `godot --headless --path . --script res://tests/prefab_world_test.gd`; zamień `godot` na ścieżkę swojej wersji konsolowej silnika. Podgląd renderowany uruchamia się przez `--script res://tests/prefab_preview_test.gd -- --render-preview`, bez `--headless`.
