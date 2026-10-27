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
[Podgląd naturalnych schodów](../../output/quarry-spiral.png).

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

![Centralna flaga z licznikiem i panelem bez limitów](../../output/task-marker-assignment.png)

Walidacja w Godot 4.7.2 z Jolt: **142 nowe sprawdzenia PASS** — 62 dla
znaczników/zapisu, 45 dla pracowników i rzeczywistych asynchronicznych chunków,
35 dla interfejsu i wejścia na GPU. Dodatkowo **2654 sprawdzenia regresji PASS**
w 19 istniejących zestawach (budowanie liniowe, logistyka, pooling, grawitacja,
prefaby, magazyny, balans startu, Save/Load i game flow).
Łącznie: **2796 sprawdzeń w 22 zestawach**. Podgląd rzeczywistego silnika:
[flaga i panel przydziału](../../output/task-markers.png).

## Pauza i wznowienie kopalni — M3

Każda karta Kopalnia ma przycisk **Pauza/Wznów**. Wstrzymanie nie zwalnia
przypisanej ekipy, nie zmienia strefy ani rewizji jej geometrii. Pracownik może
dokończyć dojście do stanowiska oraz dostawę już wydobytego towaru; nie otrzyma
nowego celu wydobycia. Przy trwającym kopaniu zachowuje rezerwację i osiągnięty
czas, zatrzymując naliczanie pracy, animację oraz dźwięk uderzeń. Wznowienie
kontynuuje tę samą pracę. Pauza całej gry blokuje również przyciski flagi.

Jeżeli ukończona praca oczekuje na fizyczne usunięcie bloku przez świat, pauza
zachowuje potwierdzenie w kolejce. Nie usuwa bloku ani nie przydziela ID dropu.
Wznowienie wykonuje je raz; zmiana strefy lub usunięcie flagi nadal unieważnia
stary cel. Wydobyte wcześniej przedmioty pozostają fizycznymi zasobami.

`task_markers[].work_enabled` zapisuje aktywność. Niepoprawny typ odrzuca plik
przed wymianą świata; brak pola w starszym zapisie oznacza aktywną flagę.
Dotychczasowa zasada odczytu pozostaje: ekipa wymaga ponownego ręcznego
przydziału. Rezerwacje i częściowy czas automatycznych podzadań kopalni nie
są checkpointem. Zachowanie częściowego czasu przy pauzie dotyczy bieżącej
sesji; po odczycie pozostały blok otrzymuje nowe podzadanie.

GameCommand v11 używa `SET_MARKER_ACTIVE`, ID i rewizji istniejącej własnej
flagi oraz booleana `active`. Callback przycisku jedynie kolejkuje polecenie;
zmianę wykonuje krok fizyki. Poradnik i diagnoza pracy rozpoznają pauzę.

Dowody: `marker_activity_test.gd`, `marker_activity_physics_test.gd`,
`marker_activity_input_test.gd`, [ekran 720p](../../output/marker-activity.png).

## Limit nowych przydziałów ekipy — M3

Pole **Limit** na karcie Kopalnia ustala liczbę miejsc: **0 = bez limitu**,
1–4096 = ograniczenie nowych przydziałów. Domyślny brak limitu zachowuje
wcześniejsze duże ekipy. Rycerze oraz jednostki spadające nie są nowymi
kandydatami na górników; ponownie wskazany członek tej samej flagi nie
zużywa następnego miejsca ani nie restartuje bieżącego podzadania.

**Obniżenie zachowuje obecną ekipę.** Jeśli liczba górników przekracza nowy
limit, nadal pracują, a kolejny cywil zostanie przyjęty dopiero po zwolnieniu
miejsca. Nie ma teleportowania, przerywania wydobycia ani porzucania ładunku
wyłącznie w wyniku zmiany limitu. Pauza kopalni jest osobną kontrolką.

PPM z całą grupą wymaga miejsca na wszystkich nowych członków. Brak pojemności
odrzuca przydział przed przerwaniem poprzednich flag, pracy oraz oczekujących
rozkazów ruchu. Interfejs prosi o mniejsze zaznaczenie lub większy limit.
Ten sam warunek obowiązuje bezpośredni przydział przez WorkerAI i TaskManager.

`worker_limit` jest opcjonalnym polem definicji flagi w checkpointcie; musi
być liczbą całkowitą 0–4096. Brak pola oznacza brak limitu. Dawne `max_workers`
pozostaje ignorowanym polem starszego formatu. Odczyt zachowuje nowy limit,
a ekipa jak wcześniej wymaga ponownego ręcznego przypisania.
GameCommand v12 dodaje `SET_MARKER_LIMIT` z ID i rewizją flagi.

Kontrolki tylko kolejkują polecenia do fizyki. Puszczenie myszy nad HUD usuwa
niedokończone gesty świata, zachowując jawne polecenia kontrolek, w tym zmianę
limitu i priorytetu. Pauza gry oraz utrata fokusu nadal anulują całą kolejkę.

Testy `marker_worker_limit_test.gd`, `marker_worker_limit_physics_test.gd`
i `marker_worker_limit_input_test.gd` sprawdzają przydział grupowy, odmowę
bez przerwania pracy/ruchu, obniżenie, dwa fizyczne surowce, plik ZSTD,
stare zapisy oraz szybkie strzałki i rzeczywisty PPM na GPU.
[Ekran limitu w 720p](../../output/marker-worker-limit.png).

Anulowane przez pauzę polecenie zmiany limitu nie zostawia pozornej wartości
w nieaktywnym edytorze: odświeżenie karty pokazuje rzeczywisty limit flagi.
Odrzucone polecenie również przywraca rzeczywistą wartość.

## Filtry nowych celów kopalni — M3

Karta flagi ma pola **Ziemia / Kamień / Ruda / Inne**. Domyślnie wszystkie
są włączone. Inne obejmuje konstrukcje i pozostałe ID bloków. Filtr wybiera
nowe cele: rozpoczęte wydobycie oraz transport kończą się bez anulowania.
Pominięta bryła pozostaje barierą górnej warstwy; filtr nie pozwala kopać
pod nienaruszoną podporą. Diagnoza cywila wyjaśnia taką blokadę.

Wyłączenie wszystkich pól zatrzymuje nowe wydobycie, zachowując flagę i ekipę.
Nie oznacza ukończenia strefy. Pauza kopalni nadal zatrzymuje czas pracy,
a pauza gry odrzuca edycję. Przeniesienie/resize nadal anulują stare cele.

GameCommand v13 dodaje SET_MARKER_FILTER z maską 0–15, ID i rewizją własnej
flagi. Opcjonalne `material_filter` w zapisie jest walidowane przed teardown;
starsze pliki domyślnie włączają wszystkie materiały. Przydziały po odczycie
pozostają ręczne. Kontrolki wysyłają polecenia do kroku fizyki.

Testy `marker_filter_test.gd`, `marker_filter_physics_test.gd` oraz
`marker_filter_input_test.gd` sprawdzają wybór warstw, rozpoczętą pracę,
dokładne fizyczne dropy, plik ZSTD i rzeczywiste kliknięcia w 720p.
[Karta filtrów](../../output/marker-filter.png),
[raport](../../output/m3-marker-filter-acceptance.json).

## Trwała strefa ścinania — M3

Wybierz Kop/Ścinaj i zaznacz **Trwała strefa**, następnie przeciągnij LPM
z Alt po podłożu. Powstaje jedna flaga **Ścinanie**. Zaznacz cywilów i kliknij
PPM na jej model, aby przydzielić drwali. Bez tej kontrolki Alt nadal zleca
jednorazową partię aktualnych drzew. Strefa obejmuje szerokość i długość,
niezależnie od wysokości pni. Wybiera dostępne neutralne/własne drzewa według
stabilnego ID i współdzieli rezerwacje z ręcznym ścinaniem oraz innymi flagami.

Drwal wykonuje CHOP_TREE, a następnie transportuje wszystkie trzy fizyczne
kłody przed następnym drzewem. Pełny magazyn zachowuje pozostawiony towar
i ekipę. Przy braku magazynu kłody zostają dostępne zwykłej gospodarce.
Pauza flagi zatrzymuje czas, animację i dźwięk ścinania, zachowując cel.
Limit nowych przydziałów działa tak samo jak dla kopalni.

Pusta strefa **pozostaje**, aby objąć drzewo, które pojawi się w niej później.
Nie dodaje ani nie odradza drzew. Przeniesienie/resize anulują stare CHOP_TREE,
a usunięcie, śmierć lub Do pracy zwalniają rezerwacje. Przy pełnej puli fizyki
kłody czekają na aktywację; późny callback nie przywraca usuniętej flagi.
Checkpoint zachowuje obszar, rodzaj, pauzę i limit. Ponowny przydział ekipy
po odczycie pozostaje ręczny; częściowy czas ścinania nie jest checkpointem.

Przycisk **Edytuj** na karcie otwiera obszar również przy zasłoniętej fladze.
Model wybiera wolne podłoże blisko środka; gęsty las może nadal zasłaniać model.
Głębokość edytora jest stała i wyłączona, etykiety rozpoznają drwali.
Filtry ziemi/kamienia/rudy dotyczą wyłącznie kopalni.
GameCommand v14 dodaje FORESTRY_AREA; typ flagi 1 ma obszar o wysokości 1
i wyłączoną ochronę schodów. Błędna definicja jest odrzucana przed teardown.

Dowody: `forestry_zone_test.gd`, `forestry_zone_physics_test.gd`,
`forestry_zone_input_test.gd`, [ekran 720p](../../output/forestry-zone.png),
[odbiór](../../output/m3-forestry-acceptance.json).

## Trwała strefa zbierania luźnych surowców — M3

Kop/Ścinaj → Trwała strefa → **Luźne surowce**, następnie Alt+przeciągnięcie
LPM po terenie. Flaga **Zbieranie** rezerwuje fizyczne towary w poziomym obszarze,
nie kopie bloków ani nie ścina pni. Zaznacz cywilów i przydziel PPM na flagę.
Jej karta ma Pauza, Limit, Edytuj oraz Kamień/Ruda/Kłody/Deski/Miecze.
Domyślnie pięć typów jest włączonych; wyłączenie wszystkich zachowuje strefę.

Zbieracz przenosi jeden dostępny, ustabilizowany zasób do ukończonego magazynu.
Nie zabiera przedmiotów już niesionych, zapisanych w stosie, zarezerwowanych
przez budowę, zwykły HAUL ani inną flagę. Dwa ciała w tej samej komórce mają
osobne ID i mogą trafić do dwóch zbieraczy. Powtórzone żądanie nie rezerwuje
kolejnego ciała przed dostawą. Filtr obejmuje nowe cele; rozpoczęta dostawa
kończy się także po pauzie lub zmianie filtru.

Brak magazynu lub miejsca na zgodny materiał zatrzymuje nowe pobrania.
Nowa paleta wznawia pracę automatycznie. Zasoby zachowują ID w przejściach
ciało → ładunek → StoredResource. Pusta flaga pozostaje dla przyszłych dropów.
Usunięcie/zmiana obszaru zwalniają niezabrane towary; standardowy cykl
przerwań nadal zachowuje rzeczywisty niesiony materiał.

GameCommand v15 dodaje CLEANUP_AREA oraz maskę zasobów 0–31 dla typu flagi 2.
Starsze kopalnie nadal mają maskę 0–15, a ścinanie nie używa filtrów terenu.
Starsze wersje poleceń nie akceptują rozszerzonej maski. Save/Load zapisuje
obszar, typ, filtr, pauzę i limit. Brak maski typu 2 oznacza wszystkie towary.
Bieżące rezerwacje HAUL nie są checkpointem; po odczycie przydziel ekipę
ponownie ręcznie, a nowe rezerwacje powstaną automatycznie.

Dowody: `cleanup_zone_test.gd`, `cleanup_zone_physics_test.gd`,
`cleanup_zone_input_test.gd`, [ekran 720p](../../output/cleanup-zone.png),
[odbiór](../../output/m3-cleanup-acceptance.json).

## Oczekiwanie na przeliczenie przejść — M2

Niekompletny graf nawigacji zatrzymuje planowanie nowych podzadań flagi,
zachowując przydział. Rozpoczęty marsz do kopania, drzewa lub towaru zachowuje
konkretną rezerwację. Ruch zatrzymuje się na fizycznym podłożu bez teleportu;
kontrolowany półkrok na stopniu najpierw kończy bezpieczny odcinek.
Następny segment czeka na spójne przejścia. Bieżące wydobycie/ścinanie
zachowują czas pracy, a animacja i dźwięki ustają.

Po zakończeniu przebudowy najbliższy rozłożony tick AI planuje dojście do tego
samego celu. Niesiony ładunek zachowuje ID i typ. Jeśli stosy zapełniły się
w czasie oczekiwania, cywil nadal trzyma materiał; zwolnienie miejsca lub nowy
magazyn wznawia dostawę. Diagnoza rozróżnia przeliczanie przejść i pełne stosy.
Rzeczywista utrata podpory, usunięcie celu, Stop, śmierć i zmiana strefy nadal
stosują zwykłe przerwania i nie są wznawiane przez późny sygnał grafu.

Dotyczy bieżącej sesji i czterech typów flag. Save/Load nadal wymaga ręcznego
przydziału ich ekip; bufor oczekiwania nie rozszerza checkpointu rezerwacji.
Dowody: `marker_navigation_wait_test.gd`, `marker_navigation_wait_physics_test.gd`
oraz [odbiór](../../output/m2-marker-navigation-acceptance.json).

## Tunele — M3

Czwarty typ flagi drąży od dostępnego frontu na poziomie podłogi. Podłoga i strop poza objętością pozostają. Wysokość minimum 2; filtry jak kopalnia. [Sterowanie, zapis i odbiór](../world/TUNNELS.md).

## Automatyczne uzupełnianie ekip (14.10.2026)

Karty wszystkich czterech typów mają Auto i Priorytet. Domyślnie Auto=0
zachowuje ręczne ekipy. Jawny dodatni cel rekrutuje wolnych cywilów po
przejrzeniu globalnej kolejki. Polityka przechodzi Save/Load i może odtworzyć
automatyczną ekipę; wcześniejsze opisy ręcznego ponownego przydziału dotyczą
flagi z Auto=0. Ręczne członkostwo nadal nie jest checkpointem.
[Pełne reguły, bezpieczeństwo dostaw i odbiór](MARKER_STAFFING.md).

## Ręczne ekipy w checkpointach (14.10.2026)

Nowszy checkpoint zachowuje intencję ręcznego przydziału przez stabilne
ID pracowników. Dotychczasowe opisy konieczności ponownego PPM po Load
dotyczą starszych plików bez manual_workers. Nowy zapis zachowuje także
ekipę ponad obniżony limit; roszczenia, ścieżki i podzadania są odtwarzane.
[Reguły zapisu, dostaw i odbiór](MARKER_CREW_CHECKPOINT.md).
