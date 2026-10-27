# Ikony prefabów z SubViewport

**F5 → Nowa Gra → Kamień / Drewno / Funkcje**. Kafelki katalogu pokazują teraz
renderowane modele. Nazwa, koszt i receptura stacji pozostają w tooltipie.
Kliknięcie ikony wybiera ten sam `BlockType` oraz hologram budowy co wcześniej.
Nie trzeba przygotowywać plików obrazów ani ręcznie podłączać studia.

Pełne źródła:
[IconStudio.gd](C:/Users/Kozik-PC/Documents/Godot/blockhold/scripts/icon_studio.gd),
[block_icon_studio.tscn](C:/Users/Kozik-PC/Documents/Godot/blockhold/scenes/block_icon_studio.tscn),
[MainHUD.gd](C:/Users/Kozik-PC/Documents/Godot/blockhold/scripts/main_hud.gd).

## Studio i ustawienia

`MainHUD._ready()` instancjonuje jedno studio jako bezpośrednie dziecko.
SubViewport nie jest widocznym panelem UI i nie wymaga `SubViewportContainer`.

```text
MainHUD (CanvasLayer)
├── BlockIconStudio (SubViewport, skrypt BlockIconStudio)
│   ├── Camera3D (Orthogonal, własne Environment)
│   ├── KeyLight (DirectionalLight3D, cienie)
│   └── BlockContainer (Node3D, kopie modeli)
└── Root (Control)
    └── BuildSidebar / CatalogPanel / … / Blocks / Button
```

| Ustawienie | Wartość |
| --- | --- |
| Size | 256 × 256 |
| Transparent BG | On |
| Own World 3D | On, osobny World3D |
| MSAA 3D | 4× |
| Render Target Update Mode | Always podczas zdjęcia, Disabled po zakończeniu |
| Process Mode | Always, również podczas pauzy |
| Kamera | Orthogonal, widok izometryczny z kierunku (1, 1, 1) |
| Environment kamery | Ambient Color, energia 0.55, ACES |
| KeyLight | Energia 1, Shadow Enabled, Angular Distance 2° |

Kamera dopasowuje pozycję, zakres i rozmiar do narożników AABB wszystkich
widocznych modeli, uwzględniając transformacje zagnieżdżonych węzłów. Margines
`FRAME_PADDING = 1.2` zapobiega obcinaniu długich cegieł i płaskich palet.
Kierunek widoku zmienisz w `VIEW_DIRECTION`, a światło w scenie studia.

## Asynchroniczne zdjęcie i pamięć podręczna

```gdscript
var scene: PackedScene = Catalog.get_scene(block_type)
var texture: Texture2D = await _icon_studio.generate_icon(scene)
if texture != null:
    button.text = ""
    button.icon = texture
    button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
    button.expand_icon = true
```

Studio obsługuje kolejne modele po kolei, także gdy kilku odbiorców wywoła API
równocześnie. Po dwóch sygnałach `RenderingServer.frame_post_draw` pobiera
`get_texture().get_image()` i tworzy osobną `ImageTexture`. Poprzednie ikony
nie zmieniają się przy następnym zdjęciu. Wynik jest buforowany według
`PackedScene`; ponowne otwarcie kategorii korzysta z tych samych tekstur.
`invalidate_cache()` unieważnia też zapis do cache przez starsze zdjęcia.

`open_category()` nadal tworzy całą siatkę synchronicznie. Osobna funkcja
`_populate_icons()` oczekuje na tekstury. Numer generacji kategorii, rewizja
katalogu oraz `WeakRef` przycisku chronią przed przypisaniem obrazu do
zastąpionego kafelka. X odwołuje oczekujące przypisania. Usunięcie studia
kończy oczekujące żądania wynikiem `null`, zanim węzeł zostanie zwolniony.

Kafelki zachowują rozmiar minimalny 96 × 84 i ograniczenie ikony do 80 px.
Tooltip zawiera nazwę i dokładny koszt; dla stacji także recepturę. Sygnały
`tool_selected` i `block_selected` pozostają połączone z `PlayerController`.

## Prefaby i niezawodność

Do studia trafiają wyłącznie kopie widocznych `MeshInstance3D` z materiałami
oryginalnego prefabu. Tymczasowa instancja źródłowa nie wchodzi do SceneTree:
jej `_ready()`, timery, grupy gry i kolizje nie uruchamiają się. Nie zmieniamy
materiałów współdzielonych ze światem ani nie nakładamy materiału hologramu.
Osobny świat i środowisko kamery zapewniają stałe oświetlenie niezależnie od
wyspy oraz ustawień jej mgły. Studio nie renderuje po opróżnieniu kolejki.

Nowy prefab dodany do `BlockRegistry → Block Scenes` otrzymuje ikonę
automatycznie. Edytuj jego statyczne modele w scenie, zapisz i uruchom grę
ponownie. Przy programowym przeładowaniu rejestru HUD unieważnia cache zgodnie
z `Catalog.registry_revision`.

Tryb `--headless` korzysta z renderera pozornego i nie może wykonać zdjęcia:
API zwraca wtedy `null` bez oczekiwania na klatkę. Tak samo działa przy
wyłączonej pętli renderowania. Test obrazów trzeba uruchomić z rzeczywistym
rendererem; OpenGL Compatibility nie jest uznawany za tryb headless.

## Weryfikacja

Godot 4.7.2, Forward+ / D3D12: **189 sprawdzeń GPU i 539 sprawdzeń regresji,
łącznie 728 PASS**. Bez błędów skryptów i renderowania studia. Log silnika
zawiera niezwiązany z ikonami komunikat odczytu magazynu certyfikatów Windows.
Rzeczywiste podglądy: [Funkcjonalne](../../output/block-icons-functional.png),
[Kamień](../../output/block-icons-stone.png).

`tests/block_icon_render_test.gd` jest testem z rzeczywistym GPU: sprawdza
przezroczystość, różne modele, kadr, trwałość tekstur, równoczesne żądania,
cache i bezpieczne zamknięcie HUD podczas renderowania. Trzy testy regresji
menu, narzędzi i prefabów sprawdzają tooltipy oraz dotychczasowe interakcje.

W edytorze otwórz kolejno trzy kategorie, szybko przełączaj je przed pojawieniem
się ikon i zamknij X. Wróć do wcześniejszej kategorii: ikony powinny pojawić
się z cache. Wybierz Duży Klocek albo Schody i postaw projekt LPM na mapie.
