# Duża wyspa i oświetlenie

Aktualny świat ma **128×64×128** komórek (**1 048 576 bajtów na bufor**), z maksymalnie **256 chunkami 16³**. `StructuralIntegrityManager` pozostaje jedynym źródłem wymiarów; stride Z wynosi 128, a stride Y 16 384.

`VoxelWorldManager.generate_island()` używa Simplex Smooth z trzema oktawami i frequency `2.0 / 128 = 0.015625`. Górna połowa ma wysokość `center.y + SIZE_Y * 0.22 * sqrt(falloff + noise * 0.23)`, następnie `snappedf(height, 4.0)`: falloff i szum są tarasowane razem, więc półki pozostają płaskie, a klify mają po cztery bloki. Dolna połowa zachowuje poprzednią elipsoidę z szumem 3D oraz zwężający się szpic. Wszystkie sześć zewnętrznych warstw pozostaje powietrzem.

Drzewa powstają na 4% pól ziemi; większa powierzchnia zwiększa ich łączną liczbę, pozostawiając miejsce na budowanie. Żyły głębinowe mają 3,5% szansy początku i 3–7 kroków wzrostu. Odkrywki mają 2% szansy początku, jeden wystający blok i do trzech dodatkowych sąsiadujących pól ziemi. Oddzielny RNG odkrywek zachowuje niezależność żył głębinowych. Miejsce HomeCrystal jest nadal wybierane jako płaskie 3×3 bez rudy i drzew najbliżej środka, z cache dachów i zachowanym awaryjnym tarasem. Limit zoomu jest dostosowany do widoku całej większej wyspy.

Pomiar headless sprzed wydzielenia generowania do workera, Godot 4.7.2 dla seeda **12345**: **186 673 pełne voxele**, **28 357 bloków rudy**, **355 drzew**, **114 niepustych chunków**, zasięg **112×45×109**, **9148 punktów nawigacji**. Generowanie sceny trwało około **26,5 s**; zlecenie pojedynczego kopania około **9 ms**, z aktualizacją dwóch chunków. Czas zlecenia nie obejmuje ukończenia pracy asynchronicznej. Testy płaskowyżów sprawdzają duże płaskie pola 7×7, kilkuklockowe klify i naturalne miejsce bazy dla 16 seedów.

Aktualny podgląd: [płaskowyże](../../output/large-island-overview.png), [baza](../../output/large-island-detail.png), [zwężający się spód](../../output/large-island-underside.png). Renderowany zestaw Forward+/D3D12 przeszedł 34 sprawdzenia. [large-world-metrics.json](../../output/large-world-metrics.json) zawiera ostatni pomiar renderowany (generowanie około 29,2 s).

Walidacja bieżącej mapy: **881 sprawdzeń headless PASS** w zestawach `large_world` (31), `floating_island` (326, w tym 16 seedów i awaryjna baza w gęstym lesie), `large_navigation` (138), `async_chunks` (101), `save_load` (108) i `voxel_poc` (177), oraz **34 sprawdzenia renderowane PASS**. Profil asynchronicznego kopania na wyspie seeda 93177: physics tick około **0,76 ms**, BFS w WorkerThreadPool około **224 ms**. Nowa Gra korzysta teraz z generowania asynchronicznego i ekranu ładowania; zobacz [LOADING_SCREEN.md](../system/LOADING_SCREEN.md).

Poniższy opis zachowuje historyczne dane etapu **64×48×64**; pliki podglądów i metryk są aktualizowane przez testy dla bieżącej mapy.

**F5 → Nowa Gra** uruchamia teraz świat **64×48×64** z proceduralnym niebem, SSAO, ACES, miękkimi cieniami i lokalną mgłą pod wyspą. Ustawienia zapisano w projekcie. Kamera zaczyna ponad bazą i pokazuje większy obszar; rolka przybliża, WASD przesuwa widok, MMB obraca.

## Wymiary i indeksowanie

Pełny kod: [StructuralIntegrityManager](../../scripts/world/structural_integrity_manager.gd).

```gdscript
const SIZE_X := 64
const SIZE_Y := 48
const SIZE_Z := 64
const DIMENSIONS := Vector3i(SIZE_X, SIZE_Y, SIZE_Z)
const VOLUME := SIZE_X * SIZE_Y * SIZE_Z

static func index_of(p: Vector3i) -> int:
    return p.x + SIZE_X * (p.z + SIZE_Z * p.y)
```

Tablica ma **196 608 bajtów**, czyli 48 razy więcej komórek niż 16³. Kolejne Z przesuwa indeks o 64, a kolejne Y o 4096. `cell_of(id)` jest wspólnym dekoderem dla obu grafów A* i świata. `contains()` sprawdza niezależnie wszystkie trzy osie. Zmiana wymiarów wymaga ponownego uruchomienia świata.

BFS nadal rozpoczyna się od wszystkich podpór/kotwic i sprawdza sześciu sąsiadów. Używa kolejki `PackedInt32Array` i mapy odwiedzin w bajtach, aby nie tworzyć setek tysięcy wektorów i tablic sąsiadów. Blueprinty są sprawdzane w rosnącej kolejności indeksów, czyli od dołu do góry.

## Generator i zasoby

Pełny kod: [VoxelWorldManager](../../scripts/world/voxel_world_manager.gd), funkcja `generate_island()`.

| Parametr | Ustawienie dla 64×48×64 |
| --- | --- |
| Środek bryły | `(32, 24, 32)` |
| FastNoiseLite | Simplex Smooth, 3 oktawy, frequency `3.04 / 64 = 0.0475` |
| Promień X/Z | od 5,76 do 26,88, zależnie od wysokości |
| Zasięg pionowy | 10,56 powyżej środka, 21,12 poniżej |
| Wpływ szumu 3D | 0,23 |
| Warstwa ziemi | 1–2 górne bloki w każdej kolumnie |
| Drzewa | 5% pól ziemi, osobne TreeEntity |
| Żyły rudy | krótkie losowe odnogi wewnątrz skały, około 10% rdzenia |

Normalizowana elipsoida ma promień rosnący od spodu do środka. Szum 3D zmienia plateau, boki i dolny szpic. Zewnętrzne warstwy każdej osi pozostają powietrzem: X/Z=0 i 63, Y=0 i 47. Usuwane są odizolowane fragmenty szumu. Wyspa ma cztery jawne kotwice lewitacji w rdzeniu.

Drzewa skalują się z powierzchnią, ruda z objętością skały. Dla seeda **12345** test uzyskał **34 922 solidne voxele, 3895 bloków rudy i 110 drzew**. Bryła obejmuje 57×31×54 komórki. Baza, taras awaryjny i kamera korzystają z nowych wymiarów. Spawn wroga jest wybierany jednym BFS po gotowym grafie, zamiast tysięcy zapytań A*.

## Chunki renderowania i fizyki

Jedna tablica przechowuje cały świat. Geometria i statyczne kolidery wyspy są podzielone na maksymalnie **48 chunków 16³**. Puste chunki nie dostają węzłów. Dla seeda 12345 powstało 38 niepustych chunków.

```text
Main
├── WorldEnvironment
├── Sun (DirectionalLight3D)
├── IslandLighting
│   └── VoidFog (FogVolume, tworzony w kodzie)
├── CameraBase / CameraElevation / Camera3D
├── VoxelWorldManager
│   ├── Chunk
│   │   ├── MeshInstance3D / StaticBody3D (starsze demonstratory)
│   │   └── RenderChunk_x_y_z × N (wyspa)
│   │       ├── MeshInstance3D (ArrayMesh)
│   │       └── StaticBody3D / CollisionShape3D (trimesh)
│   ├── Environment / TreeEntity × N
│   ├── VoxelPathfinder
│   └── ...dotychczasowe systemy
└── ...HUD i GameFlowManager
```

`_build_mesh()` przyjmuje dodatkowe granice regionu. Każdy chunk czyta sąsiednie voxele z globalnej tablicy i emituje tylko własne ściany. Granice chunków nie generują niewidocznych ścian ani duplikatów. Maska greedy ma niezależną szerokość i wysokość dla każdej osi.

Wykopanie lub budowa odświeża zmienione chunki oraz niezbędnych sąsiadów na granicach. Kolidery są wymieniane przed dodaniem gruzu. Wielokrotne zmiany w jednej transakcji współdzielą zbiór brudnych chunków. Starsze demonstratory zachowują układ 16×16 i używają mesha obejmującego rzeczywisty obszar zajętych bloków.

Oba grafy nawigacji aktualizują lokalnie zmienione punkty. `EnemyAI` unika budowy cięższego grafu oblężenia, jeśli zwykła droga jest matematycznie wystarczająco krótka: koszt nie przekracza odległości w linii prostej plus minimalnego kosztu jednego kopania. Mur lub kosztowny objazd nadal uruchamia ważony graf, zachowujący tunelowanie.

## Ustawienia oświetlenia w edytorze

Pełne źródła: [main.tscn](../../scenes/main.tscn), [IslandLighting](../../scripts/world/island_lighting.gd), [shader mgły](../../scripts/world/void_fog.gdshader). Projekt używa **Forward+**, zgodnego z zastosowanymi efektami. [Dokumentacja Environment](https://docs.godotengine.org/en/stable/classes/class_environment.html).

1. Wybierz **WorldEnvironment → Environment**. **Background → Mode = Sky**; Sky zawiera `ProceduralSkyMaterial` z błękitną górą i jaśniejszym horyzontem.
2. **Tonemap → Mode = ACES**. **SSAO → Enabled = On**, Radius **1,4**, Intensity **1,15**, Power **1,35**, Detail **0,5**. Promień jest dostosowany do klocka wielkości jednego metra.
3. Wybierz **Sun**. **Shadow → Enabled = On**, Blur **1,15**, **Light → Angular Distance = 0,65°**. Energia **1,15**, ciepły kolor. Cienie kierunkowe mają cztery kaskady, mieszane granice i Max Distance **160 m**. Kąt słońca zmiękcza cienie PCSS. [Light3D](https://docs.godotengine.org/en/stable/classes/class_light3d.html).
4. W Environment **Volumetric Fog → Enabled = On**, globalna Density **0**. `IslandLighting` tworzy lokalny **FogVolume**, aktualizowany po `world_reset`: rozmiar **96×48×96**, lokalny zakres Y od **−24 do 24**. Starsze presety wyłączają mgłę.
5. W **IslandLighting** zmienisz Void Fog Density (**0,025**), Fog Top Fraction (**0,5**) i Fog Horizontal Span (**1,5**). Shader wygasza gęstość przy górnej i bocznych granicach, a niewielka emisja rozjaśnia cień w mgle. Plateau ponad Y=24 pozostaje czytelne. [FogVolume](https://docs.godotengine.org/en/stable/classes/class_fogvolume.html), [shadery mgły](https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/fog_shader.html).

Paleta katalogu jest zapisana jako sRGB. Materiały z kolorami wierzchołków mają `vertex_color_is_srgb = true`, aby zachować zieleń oraz brązy pod ACES. [BaseMaterial3D](https://docs.godotengine.org/en/stable/classes/class_basematerial3d.html#class-basematerial3d-property-vertex-color-is-srgb).

## Weryfikacja i rzeczywisty koszt

**2517 sprawdzeń PASS w 17 zestawach**, plus **50 sprawdzeń w dwóch renderowanych zestawach**. Testy porównują wszystkie indeksy, marginesy 16 seedów, BFS, pełne i regionalne meshe, trzy granice chunków naraz, kopanie na granicy, raycasty, Jolt, blueprinty, ruch i oblężenie. Zachowane są sprawdzenia katalogu, populacji, kamery i przepływu menu. Renderowane testy Forward+/D3D12 na RTX 3060 sprawdziły shader mgły i rzeczywistą paletę mesha.

Podglądy: [wyspa](../../output/large-island-overview.png), [baza i cienie](../../output/large-island-detail.png), [mgła i dolny szpic](../../output/art-underside.png).

[large-world-metrics.json](../../output/large-world-metrics.json) zapisuje ostatni pomiar seeda. Końcowy headless: generowanie sceny około **4,73 s**, pojedyncze kopanie około **138 ms**, odświeżając **2 chunki**. Wariant GPU: około **4,8 s** i **190 ms**. Wcześniejszy pomiar headless dał około **115 ms** dla tej edycji. Przed chunkingiem pierwsza próba przebudowy całej geometrii kosztowała około **8 s** na blok. Wyniki dotyczą tej maszyny i uruchomionych testów.

Zwykły graf wyspy powstaje w około **118 ms**. Lokalna edycja i synchronizacja grafu oblężenia kosztowała około **0,42 ms**, trudne zapytanie około **19 ms**. Pierwsza pełna budowa tego grafu nadal jest synchroniczna i wymagała około **1,13 s**. Globalny BFS pozostaje liniowy względem świata; chunking mesha nie zmienia algorytmu. Streaming nieskończonej mapy oraz płynne zawalenie całej 35-tysięcznej bryły na osobne ciała pozostają dalszym etapem. Gruz nadal powstaje w falach.

```text
godot --headless --path . --script res://tests/large_world_test.gd
godot --headless --path . --script res://tests/large_navigation_test.gd
godot --path . --audio-driver Dummy --script res://tests/art_render_test.gd
godot --path . --audio-driver Dummy --script res://tests/large_world_test.gd -- --capture
```
