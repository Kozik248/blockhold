# Flagi zadań i przydział górników

`Quarry` tworzy trwałą flagę `TaskMarker3D`, zamiast setek luźnych zleceń
MINE. `Mine` nadal ścina kliknięte drzewo; kliknięty woksel tworzy małą,
jednokomórkową flagę kopania. Pozostała ekonomia korzysta z globalnej kolejki.
Pełny `Quarry` zachowuje naturalne schody i ich kolumny podpór przy krawędzi.

## Drzewo sceny

```text
Main
├── VoxelWorldManager
│   ├── TaskManager
│   ├── TaskMarkers                       # kontener tworzony przy ładowaniu
│   │   └── TaskMarker3D (Area3D)          # scenes/task_marker.tscn
│   │       ├── Pole + Flag                # model flagi
│   │       ├── CollisionShape3D           # tylko picking flagi, layer 32
│   │       ├── Zone                       # półprzezroczysta objętość
│   │       └── Outline                    # żółta ramka, bez kolizji
│   ├── WorkerAI / Workers
│   └── WarehouseMarker + DebrisPool
├── QuarryMarker                           # stary, tymczasowy podgląd nowej strefy
├── PlayerController
└── MainHUD / Root / QuarryPanel / Content
    ├── Width / Slider
    ├── Depth / Slider
    ├── Length / Slider
    ├── Workers / Minus + Value + Plus
    └── Actions / Cancel + Confirm + Delete
```

Nie trzeba ręcznie dopinać nowych węzłów w `main.tscn`. Świat tworzy
kontener flag, a HUD tworzy panel. Prefab flagi można wizualnie edytować
w edytorze, zachowując nazwy `Zone`, `Outline` i collider dla pickingu.

## Obsługa

1. Uruchom Nową Grę. Wybierz `Quarry`, kliknij powierzchnię skały/rudy,
   ustaw szerokość X, głębokość Y oraz długość Z i kliknij Zatwierdź.
   Głębokość obejmuje klikniętą warstwę, a strefa rośnie w +X/+Z i w dół.
   Kamieniołom ma minimum 3×3. Maksymalna głębokość wynosi
   `min(anchor.y + 1, 2*(X+Z)-4)`; większy obwód umożliwia głębszy wykop.
2. Kliknij istniejącą flagę. Suwaki modyfikują jej strefę na żywo.
   Przyciski −/+ ustawiają liczbę slotów; napis pokazuje `przydzieleni / limit`.
   Limit 0 zwalnia wszystkich górników. Wolni cywile dołączają automatycznie;
   rycerze, martwe jednostki i zajęci pracownicy nie są przydzielani.
   Pozostaw część cywilów bez przydziału, aby realizowali budowę i rzemiosło.
3. Przytrzymaj LPM na samej fladze i przeciągnij po terenie. Po przekroczeniu
   6 pikseli flaga i jej żółta strefa przenoszą się między komórkami.
   Puszczenie LPM zatwierdza pozycję. PPM, utrata fokusu, pauza lub puszczenie
   nad interfejsem anulują gest i przywracają poprzednią pozycję/rozmiar.
   Przejście przez pustą strefę podczas przeciągania nie usuwa flagi.
   Przy krawędzi mapy kotwica przesuwa się tak, aby zmieścić minimum 3×3.
   Większa objętość może być przycinana; odsunięcie jej od krawędzi podczas
   tego samego gestu przywraca pierwotny rozmiar.
4. `Usuń Zadanie` usuwa strefę i przydziały, bez kasowania terenu.
   `Zamknij` tylko zamyka panel. Możesz utworzyć i edytować wiele flag.

## Kolejność pracy i transport

`TaskMarker3D.get_next_subtask(worker_id, excluded_cells)` skanuje od
najwyższego Y. Niższa warstwa czeka, dopóki w wyższej fizycznie istnieją
bloki lub roszczenia. Samo zarezerwowanie ostatniego górnego bloku nie
odblokowuje kopania pod nim. Wielopolowa cegła ma jedno roszczenie oparte
na jej kotwicy; także nakładające się strefy nie przydzielą jej dwa razy.
Bloki schodów są pomijane przed sprawdzaniem bariery najwyższej warstwy.

## Naturalna spirala schodów

`TaskMarker3D.is_stair_block(cell)` nadaje komórkom prostokątnego obwodu
unikatowy indeks zgodnie z ruchem wskazówek zegara, począwszy od narożnika
przy kotwicy. Głębokość to `d = anchor.y - cell.y` — górna warstwa ma d=0,
a `volume_bounds.end.y` jest granicą wyłączną, nie indeksem najwyższego bloku.

Chroniona jest komórka o indeksie obwodu `i <= d`: równość oznacza stopień,
nierówność jego podporę pod wyższym stopniem. Sprawdzenie ma koszt O(1)
i nie potrzebuje pętli po wcześniejszych stopniach. Przykład 3×3:

```text
Indeks obwodu / głębokość szczytu kolumny:
0 1 2
7 · 3
6 5 4
```

Każdy kolejny stopień jest o jedną komórkę obok i o jeden blok niżej.
Pod nim pozostaje pełna kolumna terenu. Dla 3×3 jest 8 stopni, więc możliwe
jest 8 warstw wykopu, wliczając powierzchnię. Drugi obieg przecinałby podpory
pierwszego: dlatego UI i logika ograniczają głębokość do obwodu, zamiast
stosować modulo i pozwalać kopać poniżej dostępnej drogi wyjścia.

Iterator i sprawdzenie zakończenia używają tej samej ochrony całego obrysu
prefabu. Jeśli część dużej cegły jest podporą, pozostaje cała cegła.
Aktywne, nakładające się flagi respektują swoje schody wzajemnie; ochrona
jest ponownie sprawdzana przed usunięciem wokseli, po zmianie strefy.
Flaga kończy się po wykopaniu wszystkich niechronionych celów i odłożeniu
urobku — pozostawione schody nie podtrzymują jej w nieskończoność.

To zachowanie istniejącego terenu. Wybieraj pełne zbocze/płaską bryłę:
algorytm nie odtwarza brakujących podpór w naturalnych lukach powietrza.
Po zakończeniu/usunięciu flagi schody pozostają zwykłymi wokselami;
kolejne zlecenie może je usunąć.

Górnik wykonuje `MINE → oczekiwanie na własny gruz → HAUL → następny MINE`.
Świat zachowuje powiązanie z pracownikiem, gdy drop czeka na kolider chunka
lub wolny obiekt w puli. Callback aktywacji rezerwuje materiał przed tickiem
innego pracownika. Urobek można podnieść dopiero po ustabilizowaniu fizyki.
Wieloskładnikowy zwrot po wykopaniu stacji jest transportowany w kilku kursach.

Brak zbudowanego magazynu jest wyjątkiem dla początku gry: kamień pozostaje
dostępny na ziemi dla budowniczych pierwszych stacji, a górnik kontynuuje
kopanie. Istniejący, ale pełny magazyn wstrzymuje cykl; nie pozwala rozpocząć
kolejnego wydobycia z zatrzymanym urobkiem. Zmniejszenie limitu lub usunięcie
flagi zwalnia również niepodniesione materiały do zwykłego HAUL.

Przesunięcie i resize zwiększają `revision`, natychmiast anulują stare MINE
i zerują trasę/animację pracy. Nowa ścieżka powstaje w następnym ticku AI,
z zachowaniem staggering, zamiast wielu A* przy każdym zdarzeniu myszy.
Już niesiony surowiec jest najpierw dostarczany do magazynu. Panika, spadanie,
śmierć i przezbrojenie zwalniają przydział przez istniejące przerwania.

Strefa znika po usunięciu wszystkich jej niechronionych bloków i zamknięciu roszczeń oraz
dostaw. Nieosiągalny teren nie jest mylony z ukończonym zadaniem — flaga
pozostaje na mapie i można ją przenieść, zmienić albo usunąć. Sama kolejność
top-down nie zastępuje BFS: globalne zawalenie nadal może odłączyć teren.

## Save/Load

`VoxelWorldManager.serialize()` zapisuje `task_markers` jako definicje:
`task_type`, `anchor`, `volume`, `max_workers`, `preserve_stairs`. Nie zapisuje aktywnych MINE,
slotów ani referencji do pracowników. Po przywróceniu świata, magazynów,
agentów i globalnej kolejki powstają flagi; cywile ponownie dołączają z IDLE.
Starszy zapis bez tego pola pozostaje poprawny. Walidator odrzuca niewłaściwe
typy, zerowe objętości i strefy poza buforem przed zniszczeniem obecnego świata.
Starsze definicje bez `preserve_stairs` zachowują dawny tryb bez schodów;
utwórz nowy Quarry, aby zastosować spiralę. Mine 1×1 jawnie wyłącza schody.

## Sprawdzenie demonstratora

Utwórz kopalnię 3×3×3 na zboczu i ustaw limit 2. Obserwuj roszczenia górnej
warstwy, transport kamienia/rudy oraz pobieranie kolejnych celów. W trakcie
marszu przeciągnij flagę na inne zbocze: stary blok pozostanie nietknięty.
W trakcie HAUL przesuń ją ponownie: dostawa skończy się przed nowym MINE.
Ustaw limit 0, następnie 1; na końcu usuń flagę. Zapisz i wczytaj grę podczas
wydobycia, aby sprawdzić odtworzenie intencji bez dawnych rezerwacji.

Testy: `tests/task_marker_test.gd`, `tests/task_marker_worker_test.gd`,
`tests/task_marker_input_test.gd`. Dwa pierwsze działają headless; test wejścia
korzysta z rzeczywistego viewportu i grafiki, więc uruchamiaj go bez `--headless`.

Testy spirali: `tests/quarry_spiral_test.gd` (matematyka, zachowanie podpór,
iterator, zapis oraz rzeczywiste wejście/zejście pracownika z fizyką Jolt)
i `tests/quarry_spiral_render_test.gd` (podgląd w silniku, bez `--headless`).
Etap schodów: **100 nowych sprawdzeń PASS** (94 logiki/fizyki i 6 GPU),
ponadto **2070 sprawdzeń regresji PASS** w 11 istniejących zestawach.
Pełny autonomiczny wykop 3×3×4 pozostawił 10 chronionych bloków, usunął
26 pozostałych i umożliwił wyjście pracownika. Fizyczny marsz w obu kierunkach
sprawdzono także dla wykopów 3×3×8 oraz 5×5×12.
[Podgląd naturalnych schodów](output/quarry-spiral.png).

Walidacja w Godot 4.7.2 z Jolt: **142 nowe sprawdzenia PASS** — 62 dla
znaczników/zapisu, 45 dla pracowników i rzeczywistych asynchronicznych chunków,
35 dla interfejsu i wejścia na GPU. Dodatkowo **2654 sprawdzenia regresji PASS**
w 19 istniejących zestawach (budowanie liniowe, logistyka, pooling, grawitacja,
prefaby, magazyny, balans startu, Save/Load i game flow).
Łącznie: **2796 sprawdzeń w 22 zestawach**. Podgląd rzeczywistego silnika:
[flaga i panel przydziału](output/task-markers.png).
