# Budowanie przez przeciąganie

**F5 → Nowa Gra → Kamień → Mały albo Duży Klocek**. Przytrzymaj LPM na
powierzchni lub przy krawędzi konstrukcji, przeciągnij po mapie i puść LPM.
Niebieskie projekty zostają wpisane do świata oraz otrzymują zadania BUILD;
czerwone są pomijane. Zwykłe kliknięcie nadal stawia jeden projekt.

Źródła:
[PlayerController.gd](C:/Users/Kozik-PC/Documents/Godot/blockhold/scripts/player_controller.gd),
[VoxelWorldManager.gd](C:/Users/Kozik-PC/Documents/Godot/blockhold/scripts/voxel_world_manager.gd),
[VoxelBuildLine.gd](C:/Users/Kozik-PC/Documents/Godot/blockhold/scripts/voxel_build_line.gd).

## Linia 3D i obrysy prefabów

```gdscript
var cells: Array[Vector3i] = VoxelBuildLine.get_voxel_line(start, end)
var anchors: Array[Vector3i] = VoxelBuildLine.get_block_line(start, end, dimensions)
```

Pierwsza funkcja to DDA między środkami komórek w trzech osiach. Przejście
przez krawędź/narożnik rozbija na osobne kroki osiowe: kolejne komórki zawsze
dzielą ścianę. Linia ukośna tworzy schodkowy przebieg, który przekazuje
podparcie w sześciokierunkowym BFS. Kierunek przeciwny daje tę samą ścieżkę
w odwrotnej kolejności; porównania są całkowitoliczbowe.

Druga funkcja pracuje na siatce pełnych obrysów. Controller pobiera wymiary
z obróconego `Catalog.footprint()`. Cegła 2×1×1 przesuwa kotwice o dwie
komórki w swojej długiej osi, a po obrocie o 90° zamienia osie X/Z.
Obrysy nie nachodzą na siebie, również przy przeciąganiu w lewo i po skosie.
Niepełny końcowy krok jest skracany do ostatniej pełnej kotwicy.

Interakcja myszą utrzymuje **Y początku przeciągania**. Po pierwszym trafieniu
terenu promień kamery przecina tę poziomą płaszczyznę, więc endpoint działa
także nad pustką i nie przeskakuje na dno przepaści. Końcówka jest ograniczona
do granic X/Z mapy. Helper i API świata obsługują również pionowe linie 3D.

## Podgląd i wejście

`_unhandled_input()` kolejkuje początek i koniec gestu. Raycast początku oraz
zatwierdzenie partii wykonuje `_physics_process()`, zachowując zasady Jolta.
Press i release odebrane przed jednym krokiem fizyki nie gubią kliknięcia.

Podgląd korzysta z wielu oczyszczonych instancji scen prefabów, bez skryptów
gry i kolizji. Rośnie tylko przy wydłużaniu linii; skracanie i następne gesty
ponownie używają węzłów. Obrót R/rolką przelicza cały aktywny plan.
Transformacje i materiały są odświeżane przy zmianie planu. Walidacja reaguje
od razu na zmianę końcówki, obrót lub sygnał blueprintów, a przy nieruchomym
kursorze powtarza się co 0.1 s, wychwytując także ruch jednostek i zniszczenia.

PPM na mapie, zmiana narzędzia/prefabu, pauza, utrata fokusu, przechwycenie
myszy lub reset świata anulują gest. Puszczenie LPM nad panelem UI też anuluje
plan: `_input()` widzi ten release, zanim GUI go przejmie. Początek kliknięty
w UI nigdy nie uruchamia budowy. Podgląd nie tworzy zadań ani nie zapisuje się
w Save/Load; istniejące zatwierdzone blueprinty nadal zapisują się normalnie.

## Wspólna walidacja łańcuchowa

```gdscript
var valid: Array[bool] = world.preview_bulk_blueprints(
    anchors, BlockCatalog.BlockType.LARGE_BLOCK, rotation
)
var accepted: int = world.place_bulk_blueprints(
    anchors, BlockCatalog.BlockType.LARGE_BLOCK, rotation
)
```

`preview_bulk_blueprints()` niczego nie zmienia w świecie. Iteruje od początku
do końca i dodaje wyłącznie zaakceptowane obrysy do tymczasowej mapy zajętości
oraz podparcia. Odrzucony element nie podpiera następnego. Dalsza część może
być poprawna, jeśli ma niezależne podparcie, np. na drugim brzegu.

`place_bulk_blueprints()` ponawia tę samą walidację na aktualnym świecie,
wpisuje zaakceptowane kotwice i obrysy, przebudowuje wizualizację blueprintów
jeden raz i zgłasza po jednym BUILD na blok. W tym projekcie projekty znajdują
się w `blueprints_voxels` oraz `blueprint_states`; `pending_voxels` pozostaje
tablicą zapadających się bloków i nadal blokuje zajęte pola.

**Istotne rozszerzenie podparcia:** dla bloków konstrukcyjnych wystarczy jeden
kontakt od dołu albo z boku. Dzięki temu pierwszy klocek opiera się na wieży,
drugi dotyka pierwszego, a trzeci drugiego. Funkcyjne magazyny, zbrojownie
i stacje robocze nadal wymagają podparcia od dołu.

Osobny BFS właścicieli blueprintów zaczyna się od kontaktów z rzeczywistym
wokselem lub podłożem i propaguje podparcie przez całe obrysy. Usunięcie ostatniej
podpory usuwa cały osierocony łańcuch, również wzajemnie dotykające się cykle.
Fizyczny BFS dla gotowych bloków pozostaje sześciokierunkowy.

`is_build_ready()` akceptuje wyłącznie **rzeczywistą** dolną/boczną podporę.
WorkerAI dostaje komórkę nowego przęsła dotykającą gotowego poprzednika;
może stanąć na poprzednim bloku i zbudować następny. Blueprinty nie stają się
powierzchnią nawigacji, więc przęsła powstają kolejno, z fizycznym dojściem.

## Próba w edytorze

1. Wybierz Mały Klocek i przeciągnij na płaskim terenie. Przed puszczeniem LPM
   nie przybywa zadań; po puszczeniu pojawia się po jednym BUILD na projekt.
2. Wybierz Duży Klocek, obróć R i przeciągnij od brzegu konstrukcji nad pustkę.
   Pierwszy klocek musi dotykać rzeczywistej konstrukcji. Wydobądź kamień:
   cywile powinni budować kolejne przęsła, chodząc po ukończonej części.
3. Przeciągnij przez zajęte pole: kolidujący projekt jest czerwony. Linia za nim
   zostanie przyjęta tylko wtedy, gdy nadal ma poprawne podparcie.
4. Podczas gestu otwórz pauzę albo puść LPM nad katalogiem. Żaden projekt
   z anulowanego gestu nie powinien trafić do świata.
5. Usuń jedyną podporę zaplanowanego mostu: osierocone blueprinty oraz ich
   zadania znikną. Ukończony most przejdzie zwykłą fizyczną procedurę zawalenia.

Testy: `tests/line_building_test.gd` (dane, batch, BFS i autonomiczna budowa),
`tests/line_build_input_test.gd` (rzeczywisty renderer, wejście i kolory),
`tests/overhang_building_test.gd`, `tests/building_tools_test.gd` oraz regresje UI.

Godot 4.7.2 / Jolt: **1868 sprawdzeń PASS** — 801 nowych sprawdzeń danych
i fizycznej budowy, 89 renderowanych sprawdzeń wejścia na Forward+ / D3D12
oraz 978 regresji budowania, nawisu, narzędzi, katalogu i prefabów. Test
autonomii potwierdza cztery dostawy kamienia i cztery ukończone przęsła.
Bez błędów skryptów; w logach pozostaje niezwiązany komunikat certyfikatów
Windows. Rzeczywiste zrzuty: [podgląd](../../output/line-build-preview.png),
[ukończony most](../../output/line-build-bridge.png).
