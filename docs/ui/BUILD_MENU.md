# Boczny katalog budowy

**F5 → Nowa Gra → Kamień / Drewno / Funkcje → klocek → LPM na mapie**.
Kategorie są po lewej, a na dole pozostały tylko Mine, Quarry, Craft i Summon.
Sam wybór kategorii otwiera katalog. Dopiero wybór klocka uruchamia BUILD.
X zamyka panel, zachowując wybrany klocek; PPM na mapie kończy budowanie.
Przytrzymaj LPM i przeciągnij, aby zaplanować linię. Niebieskie pola zostaną
zatwierdzone po puszczeniu, czerwone pominięte. Podparcie mostów i zasady
anulowania opisuje [LINE_BUILDING.md](../world/LINE_BUILDING.md).

Pełne źródła: [MainHUD.gd](C:/Users/Kozik-PC/Documents/Godot/blockhold/scripts/main_hud.gd),
[PlayerController.gd](C:/Users/Kozik-PC/Documents/Godot/blockhold/scripts/player_controller.gd),
[BlockDefinition.gd](C:/Users/Kozik-PC/Documents/Godot/blockhold/scripts/block_definition.gd),
[BlockCatalog.gd](C:/Users/Kozik-PC/Documents/Godot/blockhold/scripts/block_catalog.gd).

## Drzewo tworzone przez MainHUD

```text
MainHUD (CanvasLayer)
├── BlockIconStudio (SubViewport, własny świat i kamera)
└── Root (Control, pełny ekran, Mouse Filter = Ignore)
    ├── BuildSidebar (HBoxContainer, lewy bok, Grow Horizontal = End)
    │   ├── CategoryBar (PanelContainer)
    │   │   └── Margin / Content (VBoxContainer)
    │   │       ├── Label: BUDUJ
    │   │       ├── Categories (VBoxContainer)
    │   │       │   └── Stone / Wood / Functional (Button)
    │   │       └── Spacer / Hint
    │   └── CatalogPanel (PanelContainer, początkowo ukryty)
    │       └── Margin / Content (VBoxContainer)
    │           ├── Header (HBoxContainer)
    │           │   ├── CategoryTitle (Label)
    │           │   └── Close (Button: X)
    │           ├── BlockCount (Label)
    │           ├── Scroll (ScrollContainer)
    │           │   └── Sections (VBoxContainer)
    │           │       └── Section_* (VBoxContainer, na podkategorię)
    │           │           ├── HBox: Label + HSeparator
    │           │           └── Blocks (GridContainer, 3 kolumny)
    │           │               └── Button dla każdego prefabu
    │           └── Hint (Label)
    ├── BottomBar / Content
    │   ├── Status
    │   └── Tools: Mine / Quarry / Craft / Summon
    └── QuarryPanel
```

QuarryPanel obsługuje teraz trwałe flagi zadań: rozmiar strefy, limit
przydzielonych górników, usuwanie i przeciąganie flagi w świecie. Szczegóły:
[TASK_MARKERS.md](../ai/TASK_MARKERS.md).

Węzły powstają w `_ready()`; podczas gry widać je w drzewie **Remote**.
Nie trzeba ręcznie dodawać kontenerów ani łączyć dodatkowych sygnałów.
Panel stanu `Main/HUD/Panel` znajduje się teraz w prawym górnym rogu.

## Kategorie w Inspectorze

W korzeniu sceny z `BlockDefinition.gd` ustaw pola **Build Menu**:

```gdscript
@export var build_category: String = ""
@export var build_subcategory: String = ""
```

| Kategoria | Podkategoria | Bloki |
| --- | --- | --- |
| Kamień | Podstawowe | Mały Klocek, Duży Klocek |
| Drewno | Komunikacja | Schody |
| Funkcjonalne | Magazynowanie | Magazyn |
| Funkcjonalne | Obrona | Stojak na Broń |
| Funkcjonalne | Rzemiosło | Pień Cieśli, Kuźnia |

Dodaj nową scenę do **Block Scenes** w `scenes/block_catalog.tscn` i uruchom
grę ponownie. Jej kategoria, sekcja, nazwa i koszt pojawią się automatycznie.
Nowa etykieta kategorii tworzy dodatkowy przycisk. Puste pola zachowują zgodność
ze starszymi prefabami: funkcjonalne trafiają do Funkcjonalne / Inne, a
konstrukcje do Kamień lub Drewno według receptury.

Katalog zbiera grupy podczas rejestracji. Osobne studio instancjonuje modele
tylko przy pierwszym zdjęciu prefabu i buforuje wynik. Kategorie nie zmieniają
ID ani zapisu. Renderowanie ikon opisuje [BLOCK_ICONS.md](BLOCK_ICONS.md).

## Kod generowania i integracja

`open_category(category_name)` tworzy nagłówki, separatory i siatki. Główna
pętla korzysta wyłącznie z buforowanego katalogu:

```gdscript
for subcategory: String in Catalog.build_subcategories(category_name):
    # Utwórz sekcję i GridContainer z columns = 3.
    for block_type: Catalog.BlockType in Catalog.build_ids_in_category(category_name, subcategory):
        var data := Catalog.definition(block_type)
        _add_block(grid, str(data.scene_name), Catalog.display_name(block_type), block_type)
```

Przycisk pokazuje ikonę modelu; tooltip zawiera nazwę, koszt i recepturę stacji:

```gdscript
button.pressed.connect(_select_block.bind(block_type))

func _select_block(block_type: Catalog.BlockType) -> void:
    set_selected_block(block_type)
    set_mode(BUILD)
    tool_selected.emit(BUILD)
    block_selected.emit(block_type)
```

Istniejące połączenia w `PlayerController._ready()` pozostają aktywne:

```gdscript
_hud.tool_selected.connect(set_mode)
_hud.block_selected.connect(select_block)
```

`select_block()` wybiera typowany `BlockType` i prefab hologramu. Kliknięcie
mapy trafia do istniejącego `request_blueprint()`. Samo przeglądanie kategorii
nie zmienia narzędzia ani nie kasuje aktywnego kamieniołomu.

## Styl i wejście

Panele mają ciemne tło z alfa 0.96, cienkie obramowanie, zaokrąglone rogi oraz
wewnętrzne marginesy. Złoty akcent wskazuje sekcje i wybór. Ikony mają
przezroczyste tło i centralne wyrównanie. Nadmiar bloków przewija się wewnątrz panelu.

Korzeń ignoruje mysz, a widoczne panele zatrzymują zdarzenia.
`mouse_force_pass_scroll_events = false` i obsługa `gui_input` zatrzymują rolkę
także na końcu listy. `is_pointer_over_ui()` obejmuje pasek oraz katalog;
po X obszar blokujący wejście kurczy się do paska. Zdarzenia nad UI nie
obracają projektu, nie zmieniają kamery i nie tworzą zleceń na mapie.

## Próba w edytorze

1. **Kamień → Mały Klocek → LPM na ziemi**: projekt i zadanie BUILD.
2. **Drewno → Schody**: inny hologram; R obraca o 90°.
3. **Funkcje → Rzemiosło → Kuźnia**: tooltip i status pokazują dwa kamienie.
4. Przewijaj listę i klikaj tło/X: na mapie nie powinny pojawiać się zlecenia.
5. Po X nadal stawiaj wybrany klocek. Mine albo PPM na mapie kończy budowę.
6. Dodaj prefab z własną podkategorią i sprawdź, że pojawia się bez zmian HUD.

Testy: `tests/side_build_menu_test.gd`, `tests/new_ui_test.gd`,
`tests/prefab_preview_test.gd`, `tests/building_tools_test.gd`.
