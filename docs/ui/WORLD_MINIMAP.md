# Minimapa świata

M8, przyrost wdrożenia 15.10.2026. Zwykły HUD pokazuje minimapę w prawym
górnym rogu. LPM przesuwa środek kamery; zachowuje wysokość, obrót, pitch,
zoom i dotychczasowe wygładzanie. Północ wskazuje ujemne Z. Biały krzyż
pokazuje środek orbity kamery, nie dokładny obrys frustum na nierównym terenie.

Mapa odczytuje najwyższy niepusty voxel każdej kolumny oraz rzeczywiste
pozycje żywych jednostek i kryształu. To obrysy wokselowe, nie szczegółowa
projekcja colliderów prefabów. Zieleń oznacza własne jednostki, błękit własnych
rycerzy, czerwień wrogą frakcję, szarość neutralną, złoto kryształ. Własność
ma pierwszeństwo przed klasą. Legendę zawiera tooltip.

Minimapa obecnego pełnego podglądu świata nie wprowadza mgły wojny. Model
widoczności M5 i ograniczanie danych przeciwnika nadal wymagają dalszego
wdrożenia. Nie ogłoszono ukończenia całego M8 ani zgodności całego UI referencji.

world.map_geometry_changed przekazuje opublikowane zmiany geometrii. Reset
lub gotowość świata zleca pełny przebieg. Praca wykorzystuje maksymalnie
64 operacje i miękki budżet 1 ms na klatkę, z przeplataniem zbierania zmian
oraz skanowania. Skan kolumny jest niepodzielną operacją; upload małego obrazu
128 × 128 wykonywany jest po slice. Nie dodano A*, rezerwacji, poleceń ani
zapisu stanu minimapy. Odczyt świata odbudowuje ją z danych autorytatywnych.
Ukryty panel zwija zmiany do jednego pełnego odświeżenia bez przechowywania
setek event batches. Widok kamieniołomu zasłania mapę w tym samym regionie.

Test CPU/GPU wykorzystuje prawdziwe GUI clicks, aktualny materiał, pustą
kolumnę, duplikaty zmian, edycję po wcześniejszym zeskanowaniu kolumny,
kolory własności, pozycje, reset i Save/Load, przesunięty świat, ukrywanie oraz
rozmiary 800 × 600, 1280 × 720 i 1600 × 900. Pozycje UI oceniane są w obszarze
logicznego viewportu canvas_items, który skaluje się do okna. Kliknięcie GUI
musi przejąć event także przy włączonych controls świata.

Obraz GPU pochodzi ze świeżej normalnej gry, z czterema aktualnymi cywilami,
wyspą i kryształem we właściwym miejscu. [Obraz](../../output/world-minimap.png).
Odbiór obejmuje również dotychczasową kamerę, task cards, rozkazy, nawigację,
produkcję, bramę i selekcję. [Raport](../../output/m8-minimap-acceptance.json).