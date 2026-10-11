# Flagi zadań i przydział górników

`Quarry` tworzy trwałą flagę `TaskMarker3D`, zamiast setek luźnych zleceń
MINE. `Mine` nadal ścina kliknięte drzewo; kliknięty woksel tworzy małą,
jednokomórkową flagę kopania. Pozostała ekonomia korzysta z globalnej kolejki.
Pełny `Quarry` zachowuje naturalne schody i ich kolumny podpór przy krawędzi.
Przydział jest ręczny: zaznacz cywilów i kliknij PPM na flagę. Nie ma limitu
górników; nieprzypisani pracownicy obsługują globalną logistykę i rzemiosło.

## Drzewo sceny

```text
Main
├── VoxelWorldManager
│   ├── TaskManager
│   ├── TaskMarkers                       # kontener tworzony przy ładowaniu
│   │   └── TaskMarker3D (Area3D)          # scenes/task_marker.tscn
│   │       ├── Pole + Flag                # środek górnej powierzchni strefy
│   │       ├── WorkerCount (Label3D)      # billboard: Górnicy: N
│   │       ├── CollisionShape3D           # tylko picking flagi, layer 32
│   │       ├── Zone                       # półprzezroczysta objętość
│   │       └── Outline                    # żółta ramka, bez kolizji
│   ├── WorkerAI / Workers
│   └── WarehouseMarker + DebrisPool
├── QuarryMarker / FlagPreview             # podgląd tej samej centralnej flagi
├── PlayerController
└── MainHUD / Root / QuarryPanel / Content
    ├── Width / Slider
    ├── Depth / Slider
    ├── Length / Slider
    ├── Workers / Value                    # Górnicy: N, bez limitu i przycisków
    └── Actions / Cancel + Confirm + Delete
```

Nie trzeba ręcznie dopinać nowych węzłów w `main.tscn`. Świat tworzy
kontener flag, a HUD tworzy panel. Prefab flagi można wizualnie edytować
w edytorze, zachowując nazwy `Pole`, `Flag`, `WorkerCount`, `Zone`, `Outline`
i collider dla pickingu. Podgląd kopiuje wyłącznie model/tekst prefabrykatu;
nie tworzy Area3D ani zlecenia, dopóki nie zatwierdzisz strefy.

`volume_bounds` zachowuje siatkę od kotwicy X/Z i rośnie w dół. Pozycja
wizualnej flagi to `(bounds.get_center().x, bounds.end.y, bounds.get_center().z)`.
Zmiana rozmiaru i przeciągnięcie liczą ją ponownie, bez przesuwania danych
iteratora względem strefy. Label3D nad flagą ma `BILLBOARD_ENABLED`, zgodnie
z [API Label3D](https://docs.godotengine.org/en/stable/classes/class_label3d.html#class-label3d-property-billboard).
Licznik zmienia się przy przypisaniu, zwolnieniu, śmierci i usunięciu jednostki.

## Obsługa

1. Uruchom Nową Grę. Wybierz `Quarry`, kliknij powierzchnię skały/rudy,
   ustaw szerokość X, głębokość Y oraz długość Z i kliknij Zatwierdź.
   Głębokość obejmuje klikniętą warstwę, a strefa rośnie w +X/+Z i w dół.
   Kamieniołom ma minimum 3×3. Maksymalna głębokość wynosi
   `min(anchor.y + 1, 2*(X+Z)-4)`; większy obwód umożliwia głębszy wykop.
2. Wróć do Zaznacz i wybierz ekipę kliknięciem albo prostokątem. PPM na
   model flagi przypisuje wszystkich zaznaczonych cywilów. Napis pokazuje
   `Górnicy: N`. Zajęta jednostka anuluje poprzednie zadanie, zwalnia rezerwacje
   i upuszcza ładunek, po czym natychmiast pobiera podzadanie nowej flagi.
   Rycerze, martwe i spadające jednostki odrzucają przydział.
   PPM na inną flagę przenosi ekipę; PPM na teren zwalnia ją i wydaje ruch.
   Pozostaw część cywilów bez przydziału, aby realizowali budowę i rzemiosło.
   LPM na flagę otwiera panel; suwaki modyfikują jej strefę na żywo.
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
kolejnego wydobycia z zatrzymanym urobkiem. Zwolnienie pracownika lub usunięcie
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
`task_type`, `anchor`, `volume`, `preserve_stairs`. Nie zapisuje aktywnych MINE
ani referencji do pracowników. Po przywróceniu świata, magazynów,
agentów i globalnej kolejki powstają flagi; przydziel ekipę ponownie przez PPM.
Starsze pole `max_workers` jest ignorowane; nowe zapisy już go nie zawierają.
Starszy zapis bez tego pola pozostaje poprawny. Walidator odrzuca niewłaściwe
typy, zerowe objętości i strefy poza buforem przed zniszczeniem obecnego świata.
Starsze definicje bez `preserve_stairs` zachowują dawny tryb bez schodów;
utwórz nowy Quarry, aby zastosować spiralę. Mine 1×1 jawnie wyłącza schody.

## Sprawdzenie demonstratora

Utwórz kopalnię 3×3×3 na zboczu i przypisz PPM dwóch zaznaczonych cywilów.
Obserwuj centralną flagę, napis Górnicy: 2, roszczenia górnej
warstwy, transport kamienia/rudy oraz pobieranie kolejnych celów. W trakcie
marszu przeciągnij flagę na inne zbocze: stary blok pozostanie nietknięty.
W trakcie HAUL przesuń ją ponownie: dostawa skończy się przed nowym MINE.
PPM na teren zwolni ekipę; kolejny PPM na flagę przydzieli ją ponownie.
Na końcu usuń flagę. Zapisz i wczytaj grę podczas wydobycia, aby sprawdzić
odtworzenie stref bez dawnych rezerwacji, i ponownie przypisz cywilów.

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

## Ręczny przydział RTS — aktualna weryfikacja

`tests/task_marker_assignment_test.gd`: **36 sprawdzeń PASS**, w tym flaga
na środku asymetrycznej strefy, przeniesienie/resize, billboard, 70 cywilów
bez limitu, zmiana przydziału, upuszczenie ładunku, śmierć i niezależne HAUL/CRAFT.
`tests/task_marker_input_test.gd`: **48 sprawdzeń PASS** w rendererze,
w tym rzeczywiste PPM, pierwszeństwo flagi przed terenem, otwarty panel,
brak przycisków limitu oraz podgląd flagi bez collidera.

Łącznie w tym etapie **1823 sprawdzenia PASS w 20 zestawach**:
przydział 36, wejście flag 48, lifecycle flag 62, górnicy 45, spirala 94,
budowanie 102, walka 133, kuźnia 40, populacja 27, kryształ 74,
animacje 45, UI 77, katalog 208, logistyka 70, auto-craft 89,
drzewa 48, narzędzia budowy 233, zapis 108, grawitacja 213, RTS 71.

![Centralna flaga z licznikiem i panelem bez limitów](output/task-marker-assignment.png)

Walidacja w Godot 4.7.2 z Jolt: **142 nowe sprawdzenia PASS** — 62 dla
znaczników/zapisu, 45 dla pracowników i rzeczywistych asynchronicznych chunków,
35 dla interfejsu i wejścia na GPU. Dodatkowo **2654 sprawdzenia regresji PASS**
w 19 istniejących zestawach (budowanie liniowe, logistyka, pooling, grawitacja,
prefaby, magazyny, balans startu, Save/Load i game flow).
Łącznie: **2796 sprawdzeń w 22 zestawach**. Podgląd rzeczywistego silnika:
[flaga i panel przydziału](output/task-markers.png).
