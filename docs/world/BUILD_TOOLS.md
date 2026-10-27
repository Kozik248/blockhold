# Narzędzia budowy i kamieniołomu

Uruchom **F5 → Nowa Gra**. Domyślny scenariusz **8** zawiera latającą wyspę, drzewa, czterech cywilów i zero darmowych surowców. Wydobądź kamień, a następnie wybierz **Funkcje po lewej → Rzemiosło → Pień Cieśli** i postaw projekt. Zetnij drzewo; deski pozwolą zbudować magazyn i schody. Aktualny katalog boczny i jego konfiguracja: [BUILD_MENU.md](../ui/BUILD_MENU.md). Receptury: [CRAFTING_SYSTEM.md](../economy/CRAFTING_SYSTEM.md). Klawisz **7** wybiera starszy płaski demonstrator.

## Drzewo sceny

```text
Main (Node3D)
├── CameraBase                         rts_camera_controller.gd
│   └── CameraElevation
│       └── Camera3D
├── VoxelWorldManager                  voxel_world_manager.gd
│   ├── TaskManager                    task_manager.gd
│   ├── WarehouseMarker                warehouse_inventory.gd; usługa zapasu
│   ├── WorkerAI                       worker_ai.gd
│   ├── VoxelPathfinder                voxel_pathfinder.gd
│   ├── StructuralIntegrityManager
│   ├── Blueprints (MultiMeshInstance3D)
│   │   └── Type9 / Type10 / Type11 / Type12 / Type13  grupy projektów
│   ├── BuildPreview (MeshInstance3D)   podgląd pod kursorem
│   ├── BuiltWeaponRack_*              logika ukończonych stojaków
│   ├── Chunk / PendingMesh / Debris
│   └── pozostałe systemy walki i jednostek
├── HUD (CanvasLayer)                  zwięzły panel stanu
├── MainHUD (CanvasLayer)              main_hud.gd
│   └── Root (Control, MouseFilter Ignore)
│       ├── BuildSidebar (HBoxContainer, lewy bok)
│       │   ├── CategoryBar: Kamień / Drewno / Funkcje
│       │   └── CatalogPanel (domyślnie ukryty)
│       │       └── Margin / Content
│       │           ├── Header: CategoryTitle / Close
│       │           ├── Scroll / Sections
│       │           │   └── podkategorie: Label + HSeparator + GridContainer
│       │           └── Hint
│       ├── BottomBar
│       │   └── Content
│       │       ├── Status
│       │       └── Tools
│       │           ├── Mine
│       │           ├── Quarry
│       │           ├── Craft
│       │           └── Summon
│       └── QuarryPanel
│           └── Content
│               ├── Width / Depth / Length: Slider i wartość
│               └── Actions: Cancel / Confirm
├── QuarryMarker (Node3D)              quarry_marker.gd
│   └── Volume (MeshInstance3D)        żółty, przezroczysty box bez kolizji
└── PlayerController (Node)            player_controller.gd
```

Węzły paneli, grupy projektów i podglądy powstają w `_ready()` lub podczas aktualizacji. Scena zapisuje trzy nowe korzenie wraz ze skryptami. Przy przenoszeniu do innej sceny zachowaj ich nazwy; `PlayerController` powinien być za `VoxelWorldManager`, `MainHUD` i `QuarryMarker`, aby połączenia sygnałów trafiły w gotowe węzły. Ścieżki są eksportowane w Inspectorze. InputMapa nie jest potrzebna.

## Sterowanie i menu

| Narzędzie / wejście | Działanie |
|---|---|
| Kop pojedynczo → LPM | Zlecenie MINE dla bloku albo CHOP_TREE dla drzewa |
| Kamieniołom → LPM | Ustawienie początku żółtego obszaru i otwarcie panelu |
| Suwaki szerokości, długości, głębokości | Natychmiastowa zmiana podglądu; całkowite rozmiary w blokach |
| Zatwierdź · Start Mining | Dodanie nowych zleceń MINE, zamknięcie panelu i ukrycie znacznika |
| Kategoria po lewej → typ → LPM na mapie | Jeden projekt wybranego obiektu, bez natychmiastowej budowy |
| Zleć produkcję → LPM na ukończony Pień Cieśli | Jedna partia CRAFT_PLANKS: 1 kłoda → 2 deski |
| R lub rolka w trybie Buduj | Obrót następnego projektu o 90° |
| X w katalogu | Zamknięcie katalogu, zachowanie wybranego klocka |
| PPM na mapie | Anulowanie podglądu i powrót do kopania pojedynczego |
| Esc | Menu pauzy |
| F albo PPM na ukończony stojak w trybie Mine | Wysłanie cywila po wyposażenie |
| Shift + LPM | Dotychczasowe awaryjne usunięcie bloku, do testów |
| Home | Reset scenariusza; R jest przeznaczone na obrót |
| 1–8 | Scenariusze demonstracyjne; 7 = płaski teren, 8 = wyspa |

WASD/strzałki, Q/E i MMB nadal sterują kamerą. W trybie budowy zwykła rolka nad światem obraca projekt; **Shift lub Ctrl + rolka** nadal zmienia wysokość kamery. Po wyjściu z budowy zwykła rolka ponownie obsługuje zoom. Zdarzenia GUI nie przechodzą do świata. Zmiana trybu, reset oraz utrata fokusu czyszczą zaległe kliknięcia.

`MainHUD` emituje sygnały `tool_selected`, `block_selected`, `quarry_size_changed`, `quarry_confirmed`, `quarry_cancelled`. `PlayerController` przechowuje aktywny tryb i wybór bloku, a raycasty i realizację kliknięć wykonuje w `_physics_process()`. Rolka budowy jest przejmowana w `_input()` przed obsługą kamery w `_unhandled_input()`.

## Typy bloków i rotacja

| ID | Typ | Obrys | Koszt | Funkcja po budowie |
|---|---|---|---|---|
| 2 | Mały klocek | 1×1×1 | 1 kamień | Konstrukcja |
| 9 | Duży klocek / cegła | 2×1×1, po obrocie 1×1×2 | 1 kamień | Jeden obiekt zajmujący dwa pola |
| 10 | Magazyn | 1×0,15×1; jedna komórka | 1 deska | Pusta płytka chodzalna, zapas blokuje przejście |
| 11 | Schody | 1×1×1, dwa stopnie | 1 deska | Kierunkowe przejście między poziomami |
| 12 | Stojak na broń | 1×1×1 | 1 deska | Punkt przezbrojenia cywila |
| 13 | Pień Cieśli | kolizja pełnej komórki 1×1×1 | 1 kamień | Przetwarzanie kłód na deski; obsługa z boku |

`BlockCatalog` jest wspólnym źródłem obrysów, siatek i transformacji. Rotacja `0..3` oznacza ćwierćobroty wokół +Y. Obrót 0 schodów wznosi się ku lokalnemu −Z. Kotwica zawsze oznacza minimalne X/Y/Z zajmowanego obszaru, również po obrocie cegły.

Zastosowano **słowniki strukturalne**, zamiast pakowania rotacji do bajtu:

```gdscript
# W VoxelWorldManager: klucz jest lokalną komórką kotwicy.
block_states[Vector3i(6, 5, 8)] = {
    "id": 10,       # Magazyn
    "rotation": 1,  # 90°
    "material": 6,  # Deska zużyta przy budowie magazynu
}
```

`blueprint_states` przechowuje typ i obrót planów. Tablice `voxels` i `blueprints_voxels` pozostają buforami ID/zajętości dla istniejącego BFS, meshera i nawigacji; słowniki `_block_owners` / `_blueprint_owners` mapują każdą zajętą komórkę na kotwicę obiektu. Dzięki temu kliknięcie dowolnej połowy cegły identyfikuje cały obiekt. Nie należy zmieniać samych bajtów dla nowych konstrukcji — trzeba użyć API świata, aby metadane, graf, kolizja i funkcje budynków pozostały spójne.

Duży Klocek obsługuje także nawisy: **jedna dolna komórka z podporą wystarcza dla całego obrysu (ANY)**. Cały obrys nadal musi być wolny. Do planowania wystarcza solid albo zaakceptowany blueprint pod spodem; rozpoczęcie budowy wymaga rzeczywistej podpory i dojścia do podpartego końca. Usunięcie ostatniej podpory kasuje cały projekt, a BFS ukończonej bryły przekazuje podparcie poziomo. Kod i instrukcja: [OVERHANGS_AND_BRIDGES.md](OVERHANGS_AND_BRIDGES.md).

Przykładowe wywołania:

```gdscript
world.request_blueprint(Vector3i(6, 5, 8), BlockCatalog.STOCKPILE, 1)
world.request_blueprint(Vector3i(8, 5, 8), BlockCatalog.STAIRS, 2)
var state: Dictionary = world.get_block_state(Vector3i(6, 5, 8))
var new_tasks: int = world.request_quarry(Vector3i(9, 4, 9), Vector3i(3, 3, 3))
```

`can_place_blueprint()` sprawdza cały obrys, podparcie, inne projekty, oczekujący gruz i jednostki. `place_blueprint()` tworzy jeden BUILD na obiekt. `commit_build()` jest wywoływane przez pracownika po pobraniu surowca i sekundzie pracy, sprawdza jego zgodność z `BlockCatalog.build_material(id)`, zapisuje ID/obrót i aktualizuje mesh, kolizję, nawigację oraz funkcje budynków. Nie pobiera materiału drugi raz. Wywołanie `place_blueprint(cell)` bez typu oznacza mały klocek i wymaga kamienia. Ruda ani kłoda nie zastępują wymaganej deski.

Schody mają rzeczywistą kolizję stopni. Graf i trajektorie jednostek uwzględniają kierunek wejścia, obrót i kolejne stopnie; boczna ściana nie staje się wejściem tylko dlatego, że należy do tego samego voxela.

## Magazyn i zasoby

Blueprint ID10 nie jest magazynem. Dopiero ukończony blok rejestruje komórkę w `WarehouseInventory`. Pracownik wybiera dostępny magazyn i obsługuje go z sąsiedniego pola; zburzenie magazynu usuwa jego funkcję i zwalnia zapas/rezerwacje. Obsługiwanych jest wiele magazynów. Płytka ma wysokość 15 cm. Pierwszy fizyczny zasób usuwa jej punkt z A*, a pobranie ostatniego go przywraca. Szczegóły połączenia sygnałów i zmian tras: [FLAT_STOCKPILES.md](../economy/FLAT_STOCKPILES.md).

Pierwszy magazyn powstaje z deski wyprodukowanej w Pniu Cieśli. Dopóki nie istnieje żaden aktywny magazyn, BUILD i CRAFT mogą rezerwować pasujące, uśpione surowce leżące luzem. Dzięki temu kamień pozwala zbudować pień, kłoda daje deski, a deska uruchamia składowanie. Po zbudowaniu magazynu oba typy zadań pobierają materiał wyłącznie z fizycznego zapasu `stored=true`; luźny materiał musi najpierw przejść HAUL. Rezerwacja konkretnego ciała wyklucza równoczesne pobranie przez drugiego pracownika. Przerwanie pracy upuszcza istniejący ładunek.

Receptury wymagają **jednej jednostki konkretnego typu na obiekt**, również na dużą cegłę. Usunięcie całej cegły zwraca jedną jednostkę kamienia, bez podwajania zasobów za dwa zajęte pola. Scenariusze 4–6 zachowują gotowy magazyn do testowania wcześniejszych systemów; scenariusze 7–8 wymagają jego budowy.

## Kamieniołom

Znacznik zaczyna od 3×3×3, o ile pozwalają granice. Kotwica jest górną komórką o najmniejszym X/Z. Obszar rośnie w +X, +Z i **w dół**, wliczając warstwę klikniętej komórki:

```text
x: anchor.x … anchor.x + width − 1
y: anchor.y … anchor.y − depth + 1
z: anchor.z … anchor.z + length − 1
```

Środek boxa wynosi `anchor + (width/2, 1-depth/2, length/2)`, a skala `(width, depth, length)`. Suwaki są ograniczane do rzeczywistej przestrzeni chunka; podgląd odpowiada zatwierdzanemu obszarowi. Dopiero zatwierdzenie tworzy zadania. Puste komórki są pomijane, a istniejące MINE nie są dublowane. Polecenie jest partią zleceń, nie natychmiastowym usunięciem terenu: pracownik nadal potrzebuje dojścia i wykonuje pracę blok po bloku.

Pozostaje obecna mapa 16³, reguły nośności i ruchu prototypu. Narzędzie nie buduje automatycznie ramp ani dojść do niedostępnych warstw. Zapis słowników obsługuje ID/rotację w działającym świecie; ten etap nie dodaje osobnego systemu zapisywania gry na dysk.

## Weryfikacja

Nowe testy: `block_catalog_test.gd`, `stair_navigation_test.gd`, `functional_logistics_test.gd`, `new_ui_test.gd`, `building_tools_test.gd` w katalogu `tests`. Uruchomienie przykładowo: `godot --headless --path . --script res://tests/building_tools_test.gd`. Istniejące testy budowania/logistyki korzystają już z LPM i trybów PlayerController; testy walki zachowują polecenie PPM na stojak.

Historyczna walidacja etapu płaskich magazynów w Godot 4.7.2: **1888 sprawdzeń w 16 zestawach**, w tym 121 kontroli zajętości i zmiany tras magazynowych. Testy obejmują rzeczywiste osiadanie przez Jolt i autonomiczny cykl budowy magazynu → HAUL → pobranie do BUILD. Testy receptur i produkcji opisuje [CRAFTING_SYSTEM.md](../economy/CRAFTING_SYSTEM.md).

Podglądy: [panel budowania](../../output/build-tools.png), [panel kamieniołomu](../../output/quarry-tools.png).
