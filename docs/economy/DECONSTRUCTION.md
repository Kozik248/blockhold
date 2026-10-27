# Cztery kierunki budowania i rozbiórka

Zmiany są już podłączone do sceny gry. Nie trzeba dodawać Autoloada ani
ręcznie łączyć sygnałów w edytorze.

## Rotacja

`BlockCatalog.normalize_rotation()` normalizuje dowolną liczbę ćwierćobrotów
do `0..3`. W trybie BUILD **R** i rolka nad światem cyklicznie zmieniają
kierunek; obrót wstecz przechodzi z `0` do `3`. Rolka nad interfejsem pozostaje
obsługą panelu. Kierunek jest zachowany także w przeciąganej linii projektów.

| Kierunek | Kąt wokół +Y | Komórka po obrocie |
| --- | --- | --- |
| 0 | 0° | `(x, y, z)` |
| 1 | 90° | `(z, y, -x)` |
| 2 | 180° | `(-x, y, -z)` |
| 3 | 270° | `(-z, y, x)` |

`footprint()` obraca całkowitoliczbowe współrzędne i odejmuje minimum
obróconego obrysu. Kotwica pozostaje więc dolnym narożnikiem zajmowanego
obszaru, a żadna część obrysu nie znika przez zaokrąglenie sinusa/cosinusa.
`placement_transform()` stosuje ten sam obrót do modelu i przesuwa go na
podstawie ośmiu narożników geometrycznych. Uwzględnia szerokość komórki,
której sama rotacja indeksów nie obejmuje.

Podgląd, blueprint, prefab funkcyjny, siatka chunku i kolizje używają tego
samego kierunku. Schody mają cztery różne orientacje wysokiej krawędzi.
Symetryczna cegła 2×1×1 ma tylko dwa różne obrysy, mimo czterech orientacji.
Konwencja dodatniego Y odpowiada [macierzom Basis Godota](https://docs.godotengine.org/en/stable/classes/class_basis.html).

## Nowe narzędzie

W lewej kolumnie **BUDUJ**, pod kategoriami, znajduje się przycisk
**Rozbierz / Deconstruct**. Wybierz go i kliknij **LPM** na gotowej konstrukcji.
PPM kończy narzędzie i wraca do zaznaczania.

Kliknięcie dowolnej komórki wielopolowego bloku wskazuje całą konstrukcję.
Jej model otrzymuje czerwony, przezroczysty podgląd bez kolizji. Ponowne
kliknięcie nie tworzy dodatkowego zadania ani dodatkowego zwrotu materiałów.
Nakładka znika po wykonaniu, zniszczeniu celu, wyczyszczeniu zadań lub
zmianie świata.

Narzędzie odrzuca powietrze, ziemię, rudę, naturalną skałę i niewykonane
blueprinty. Mały klocek i naturalna skała współdzielą ID `STONE`, dlatego
warunek opiera się na właścicielu ukończonego prefabu w `_block_owners`,
a nie na samym identyfikatorze wokseli. Do naturalnego terenu nadal służy
**Kop / Ścinaj** lub **Kamieniołom**.

## Zadanie i zwrot materiałów

`TaskManager.TaskType.DECONSTRUCT` i `PlayerController.Mode.DECONSTRUCT`
są dopisane na końcu enumów. Dotychczasowe wartości pozostają zgodne.

`add_deconstruct_task(cell)` zwraca ID zadania albo `-1`. Normalizuje cel
do kotwicy i zapisuje token konkretnej ukończonej konstrukcji. Każde
`_register_block()` nadaje nowy token. Zniszczenie i ponowne postawienie
identycznego klocka na tym samym miejscu nie pozwala staremu zadaniu
rozebrać nowej konstrukcji.

Cywil bez przydziału do flagi bierze zadanie ze zwykłej kolejki, znajduje
dostępne pole przy całym obrysie, podchodzi i pracuje przez **2 sekundy**.
Korzysta z istniejącego pochylania modelu i rytmicznego dźwięku pracy.
Nie staje wewnątrz usuwanego obrysu ani na samych rozbieranych schodach
lub płytce magazynu. Przerwanie zwalnia rezerwację do `PENDING`; zniszczony
lub zastąpiony cel usuwa nieaktualne zadanie. Rycerze zachowują swój tryb
bojowy, a górnicy przypisani do flag nadal realizują cykl swojej kopalni.

Po zakończeniu Worker wywołuje:

```gdscript
_world.request_deconstruct_voxel(target_cell, expected_token)
```

Zwrot odbywa się w świecie, w tej samej transakcji co usunięcie. Worker nie
spawnuje dodatkowego łupu. `_remove_block()` odczytuje zachowaną listę
opłaconych materiałów z `block_states` i zwraca ją dokładnie raz:

- Duży klocek: **1× STONE_CHUNK**, niezależnie od liczby komórek.
- Magazyn i schody: **1× WOOD_PLANK**.
- Kuźnia: **2× STONE_CHUNK**.

Użycie faktycznie zapłaconego kosztu zachowuje bilans także po edycji kosztów
prefabu i po odczycie gry. Dropy korzystają z `DebrisPool` i czekają na
gotowe kolidery chunków. Po ustabilizowaniu fizyki dołączają do istniejącego
HAUL, gdy dostępny jest magazyn. Zapas rozbieranego magazynu jest uwalniany
przez dotychczasowy system logistyki, niezależnie od zwrotu kosztu płytki.

## BFS i bezpieczeństwo aktualizacji

```text
Worker: WORKING przez 2 s
  → request_deconstruct_voxel(kotwica, token)
  → kolejka świata, ponowna kontrola tokenu
  → _remove_block(): cały obrys + jeden zwrot
  → _begin_collapse(): istniejący BFS w sześciu kierunkach
  → _notify_grid_changed(): zadania, blueprinty, A*, środowisko
  → aktualizacja siatek/kolizji + fizyczny gruz z puli
```

Rozbiórka nie omija integralności strukturalnej. Wyspa korzysta z istniejącego
zadania BFS w `WorkerThreadPool`; późniejsze edycje unieważniają stary
snapshot. Odłączone konstrukcje przechodzą przez dotychczasowe porcjowanie
zawalenia i fizykę Jolt.

Podczas prób czterech schodów naprawiono także łączenie powierzchni w
`VoxelChunkMesher._append_authored_surface()`. Akumulator kopiuje każdy
PackedArray przed dopisywaniem danych kolejnej instancji. UV, kolory i
styczne prefabów pozostają niezmienne przy powtarzanych przebudowach
i równoległej generacji chunków.

## Save/Load

Sama kolejka DECONSTRUCT, tak jak inne globalne zadania, nie jest zapisywana.
Wczytanie zachowuje ukończone bloki, rotacje i opłacone koszty; czerwone
nakładki nie są encjami zapisu. Aby kontynuować niewykonaną rozbiórkę,
zaznacz ją ponownie.

Jeżeli Worker już zakończył pracę i świat przyjął usunięcie, ale nie wykonał
jeszcze kroku fizyki, zaakceptowana kotwica trafia do istniejącego pola
`queued_removals`. Odczyt wykona ją raz ze zwrotem materiałów. Format zapisu
nie wymaga nowej wersji ani zapisywania runtime'owych tokenów.

## Próba w edytorze

1. Uruchom **F5 → Nowa Gra**. Możesz użyć **7** dla płaskiego demonstratora.
2. Wybierz **Drewno → Schody** i naciskaj R cztery razy. Sprawdź kierunek
   podglądu; rolka w dół powinna obracać w przeciwną stronę.
3. Zbuduj kilka schodów, duży klocek, magazyn lub kuźnię. Zostaw przynajmniej
   jednego cywila nieprzydzielonego do flagi.
4. Wybierz **Rozbierz** i kliknij gotowy blok. Zobacz czerwoną nakładkę,
   podejście cywila, dwie sekundy pracy i fizyczny zwrot materiałów.
5. Kliknij ziemię albo naturalną skałę: nie powstanie zadanie rozbiórki.
6. Zbuduj wieżę lub most na jednej podporze i zleć rozbiórkę podpory.
   Górne części muszą się zawalić, a stojące na nich jednostki spaść.

Automatyczne próby obejmują matematykę, rzeczywiste kolizje Jolta,
autonomiczną pracę, bilans materiałów, BFS, przerwania, zapis oraz wejście UI:

```text
godot --headless --path . --script res://tests/deconstruction_test.gd
godot --path . --audio-driver Dummy --script res://tests/deconstruct_input_test.gd -- --capture
```

Walidacja w Godot 4.7.2: **168 nowych sprawdzeń PASS** (134 backend/Jolt,
34 rzeczywiste zdarzenia GUI/renderowanie) oraz **3135 sprawdzeń regresji
PASS** w 14 dotychczasowych zestawach. Regresje obejmują katalog 698, UI 79,
menu boczne 212, podglądy prefabów 266, budowanie liniowe 801, pracę przy
fladze 45, crafting 142, mesher 89, aktualizacje asynchroniczne 101, zapis
108, karty zadań 62, budowanie 233, nawisy 206 i świat prefabów 93.
Łącznie **3303 sprawdzenia w 16 zestawach**, bez błędów skryptów i formatu
siatek. Import nowych zasobów również zakończony bez błędów skryptów.

![Rozbiórka i cztery kierunki schodów](../../output/deconstruction.png)
