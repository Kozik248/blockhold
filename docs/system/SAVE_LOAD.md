# Zapis i odczyt Blockhold

Aktualizacja: format zapisu zachowuje również dropy oczekujące na wolne
ciało puli. `stored=true` odtwarza lekki model zapasu zamiast RigidBody.
Schemat materiałów i indeksy zawartości magazynów pozostają zgodne.
Szczegóły: [EXTREME_OPTIMIZATION.md](../testing/EXTREME_OPTIMIZATION.md).

System jest już podłączony w projekcie. `SaveManager` działa jako Autoload,
natomiast `GameFlowManager` obsługuje przyciski w konkretnej scenie gry.
Plik zapisu ma ścieżkę `user://savegame.sav`.

## Próba w edytorze

1. Otwórz `project.godot` i uruchom **F5 → Nowa Gra**.
2. Zleć wydobycie, postaw projekty i zbuduj magazyn. Możesz zapisać również
   podczas transportu, produkcji albo zawalania się konstrukcji.
3. Naciśnij **ESC → Zapisz Grę (Save)**. Symulacja pozostaje zatrzymana.
4. Wybierz **Wznów**, zmień świat, następnie **ESC → Wczytaj Grę (Load)**.
   Odtworzony świat pozostaje w pauzie; wybierz **Wznów**.
5. Przejdź do **Menu Główne → Wczytaj Grę (Load)**. Ten przycisk jest aktywny
   tylko wtedy, gdy istnieje plik zapisu lub jego kopia odzyskiwania.
   Scena `main.tscn` odtwarza dane przed uruchomieniem generatora i pracowników.

**Nowa Gra** uruchamia nową wyspę i czyści oczekujący odczyt; nie kasuje pliku
zapisu. W edytorze można otworzyć katalog `user://` przez
**Project → Open User Data Folder**. Autoload jest już zadeklarowany
w `project.godot`: `SaveManager = res://scripts/system/save_manager.gd`.

Podglądy aktualnego UI: [menu bez zapisu](../../output/save-load-title-empty.png),
[menu z zapisem](../../output/save-load-title-save.png),
[odczyt w pauzie](../../output/save-load-pause.png).

## Kod i odpowiedzialności

| Plik | Odpowiedzialność |
| --- | --- |
| [save_manager.gd](../../scripts/system/save_manager.gd) | Transakcje zapisu/odczytu, ZSTD, wersja formatu, suma SHA-256, plik tymczasowy i kopia poprzedniego zapisu. |
| [save_state_validator.gd](../../scripts/system/save_state_validator.gd) | Walidacja całej migawki przed usunięciem obecnego świata. |
| [voxel_world_manager.gd](../../scripts/world/voxel_world_manager.gd) | `serialize()` składa dane świata; `deserialize(data) -> Error` odtwarza je w ustalonej kolejności. |
| [game_flow_manager.gd](../../scripts/system/game_flow_manager.gd) | Przyciski Save/Load, komunikaty, zachowanie pauzy i pierwszeństwo porażki. |
| [main_menu.gd](../../scripts/ui/main_menu.gd), [main_menu.tscn](../../scenes/main_menu.tscn) | Przycisk Load i przejście do sceny gry z uprzednio sprawdzonym zapisem. |
| [main_hud.gd](../../scripts/ui/main_hud.gd) | Wyświetlenie `SaveManager.status_changed`. |
| [task_manager.gd](../../scripts/ai/task_manager.gd) | Rejestr stacji, zwrot składników dostarczonych do niedokończonej receptury, odbudowanie zadań z istniejącego świata. |
| [warehouse_inventory.gd](../../scripts/economy/warehouse_inventory.gd) | Stosy o właściwym typie i pojemności, referencje do nowych ciał oraz blokada nawigacji. |

`WorkerAI`, `EnemyAI`, `DebrisBlock`, `TreeEntity`, `HomeCrystal`,
`EnemySpawner` i `WeaponRack` mają własne funkcje `serialize()` oraz
`deserialize(data)`. Dane zawierają wartości Godota: liczby, słowniki,
tablice, wektory, transformacje i `PackedByteArray`. Nie zawierają węzłów,
zasobów, `WeakRef` ani identyfikatorów instancji ze starej sceny.

Przykład użycia z kodu, z referencją do aktualnego świata:

```gdscript
var world := $VoxelWorldManager
var error: Error = SaveManager.save_game(world)
if error != OK:
	print(SaveManager.last_message)

# Odczyt do istniejącej sceny; poprzedni stan pauzy zostanie zachowany.
error = SaveManager.load_game(world)

# Z menu głównego: walidacja, zmiana sceny, aplikacja w World._ready().
error = SaveManager.request_load_game("res://scenes/main.tscn")
```

## Co znajduje się w zapisie

Migawka ma postać `{"version": 1, "world": {...}}`.

- Świat: wymiary **64×48×64**, transformacja, scenariusz, seed zadany
  i faktycznie wylosowany, pole bazy oraz pełne bufory wokseli.
  `block_states` zachowuje obrót, właścicieli wielopolowych bloków i ich
  rzeczywiste koszty; `blueprint_states` zachowuje projekty i obroty.
- Integralność: kotwice lewitującej wyspy, tryb podparcia, pozostały czas
  do kolejnej porcji gruzu, kolejka zaakceptowanych usunięć i materiały
  odzyskiwane z zawalających się konstrukcji.
- Jednostki: dokładne transformacje i pozycje, pole, rola, HP, ustawienie
  autonomii oraz niesiony materiał. Wrogowie zachowują HP i pozycję.
  Checkpoint rozpoczętego kroku pozwala skończyć ten krok bez teleportacji.
- Środowisko: wszystkie żywe drzewa, ich pola i transformacje.
- Gruz: materiał, typ surowca, kształt pełnego wokselu lub małego zasobu,
  transformacja, prędkości, uśpienie oraz przynależność do magazynu.
- Magazyny: pole, typ, liczba i uporządkowane indeksy elementów w tablicy
  gruzu. Zbrojownie zachowują liczbę dostarczonych mieczy.
- Baza: HP i aktywność Kryształu, upływ awaryjnego przyzwania,
  ustawienia spawnera i czas do następnego przeciwnika. Kamera zachowuje
  pozycję, obrót i przybliżenie.

W tym projekcie **`pending_voxels` oznacza gruz oczekujący na aktywację
fizyki**, a **`blueprints_voxels` oznacza duchy budowy**. Oba bufory są
zapisane osobno. Ich zamiana tworzyłaby fałszywe zadania BUILD.

`WarehouseInventory.serialize(debris_indices)` przyjmuje mapę indeksów
ciał zbudowaną przez `VoxelWorldManager.serialize()`. Odczyt używa
`deserialize(records, bodies)` z tablicą już utworzonych ciał. Dzięki temu
nowe instancje otrzymują właściwe miejsca w stosie bez starych referencji.

## Kolejność odtwarzania

1. `SaveManager` sprawdza wersję, długość, sumę SHA-256 i cały schemat
   danych. Niepoprawny zapis zostaje odrzucony przed zmianą bieżącej gry.
2. Przy zatrzymanej symulacji świat usuwa dotychczasowe przypisania i encje.
   Ten reset nie tworzy łupów ani zwrotów surowców ze starego świata.
3. Przywraca bufory, właścicieli obiektów, kotwice i kolejkę zawalenia.
   Wykonuje pełny BFS, usuwa projekty bez podparcia i przebudowuje meshe
   oraz kolidery. Seed jest zachowany; generator nie zastępuje zapisanych
   wokseli nową wyspą.
4. Przebudowuje graf `VoxelPathfinder`, przywraca drzewa i ich maskę
   przeszkód, stan Kryształu i zbrojowni.
5. Tworzy gruz, przywraca jego prędkości i zamraża ciała w magazynach.
   Odtwarza stosy oraz maskę zajętych palet. Jeśli BFS usunął podparcie
   palety, jej zapas odzyskuje fizykę zamiast pozostać zawieszony.
6. Tworzy pracowników i wrogów. Każdy otrzymuje aktualne referencje
   przez `configure()`, `configure_tasks()` i `configure_threats()`.
   Ładunek pracownika jest od razu widoczny. Przywraca zegar spawnera.
7. Odbudowuje stacje z ukończonych bloków, BUILD z projektów, HAUL
   z luźnych surowców i SUPPLY_RACK z pustych zbrojowni. Odświeża HUD
   i kamerę, a martwy aktywny Kryształ uruchamia ekran porażki.

Cywil zaczyna od **IDLE**, rycerz od **GUARDING**. Rozpoczęty krok stanowi
wyłącznie checkpoint ruchu: nie przywraca zadania ani jego pełnej ścieżki.
Po jego zakończeniu zachowany ładunek trafia do wolnego pasującego magazynu.
Gdy nie ma drogi lub miejsca, pracownik odkłada go jako fizyczny surowiec
i udostępnia logistyce.

## Zadania i zachowanie surowców

**Aktywna kolejka TaskManager nie jest zapisywana.** Stare rezerwacje,
cele walki, timery pracy i powiązania agent–zadanie są usuwane. Automatyczne
zależności produkcji powstają ponownie z zapotrzebowania istniejących
projektów i zbrojowni.

Ręczne zlecenia MINE, CHOP, CRAFT i SUMMON trzeba ponowić po odczycie,
jeśli nie zostały zakończone. To konsekwencja odbudowy kolejki ze stanu
świata. Projekty budowy pozostają, więc nie wymagają ponownego kliknięcia.

Składnik już dostarczony do nieukończonej receptury nie ma w scenie ciała.
`TaskManager.serialize()` dodaje jego dane do migawki jako luźny surowiec
przy miejscu dostawy. **Sam zapis nie zmienia działającej gry.** Po odczycie
HAUL odzyskuje ten składnik. Materiał nadal niesiony zostaje przy pracowniku;
materiał tylko zarezerwowany pozostaje oryginalnym przedmiotem w magazynie.
Zakończone receptury nie zwracają zużytych składników. Zachowuje to bilans
także przy zapisie między dwoma kursami do Kuźni lub podczas wieloskładnikowej
budowy.

## Format pliku i zachowanie przy błędzie

Zapis używa binarnego `var_to_bytes()` oraz
[`FileAccess.open_compressed(..., COMPRESSION_ZSTD)`](https://docs.godotengine.org/en/4.5/classes/class_fileaccess.html#class-fileaccess-method-open-compressed).
W skompresowanym kontenerze znajduje się nagłówek BHSV, wersja, długość,
32-bajtowa suma SHA-256 i payload. Odczyt `bytes_to_var()` nie odtwarza obiektów.
Format wersji 1 nie posiada migracji do innych wymiarów świata lub ID katalogu;
niezgodna wersja zostaje odrzucona.

Nowa migawka trafia najpierw do `.tmp` i zostaje ponownie odczytana
oraz zweryfikowana. Poprzedni zapis jest przenoszony do `.bak`, następnie
plik tymczasowy zastępuje główny. Gdy główny plik nie istnieje po przerwaniu
tej operacji, odczyt korzysta z poprzedniej kopii. Uszkodzony istniejący
plik jest zgłaszany jako błąd; nie zostaje cicho zastąpiony starszą rozgrywką.

Zapis i odczyt są synchroniczne na głównym wątku, przy zatrzymanej symulacji.
Podczas operacji może wystąpić krótka przerwa w wyświetlaniu. Odczyt w menu
pauzy zachowuje pauzę; odczyt ze sceny tytułowej rozpoczyna grę po pełnym
odtworzeniu. Porażka zawsze ma pierwszeństwo nad wznowieniem.

## Walidacja

Zweryfikowano w lokalnym Godot **4.7.2 + Jolt**: **1028 sprawdzeń PASS
w 12 zestawach**, bez błędów skryptów, oraz **33 sprawdzenia renderowane**
w Forward+/D3D12. Renderowane testy klikają rzeczywiste przyciski i wykonują
przejście menu → odczyt → pauza.

| Zestaw | PASS | Zakres |
| --- | ---: | --- |
| `save_load_test.gd` | 108 | Kompresja, pełny stan, refundy Kuźni, zawalenie, uszkodzone dane, wyspa, rzeczywista fizyka stosu. |
| `save_entities_test.gd` | 34 | Ruch w połowie kroku, ładunek, role i HP, typy gruzu, zegary, drzewa, miecz w stojaku. |
| `save_load_ui_test.gd` | 30 | Main Menu, Save/Load w pauzie, błędny plik, odczyt porażki. |
| `save_recovery_test.gd` | 29 | Brak cywilów, awaryjny timer, zaakceptowane usunięcie, kopia zapisu, błąd zapisu oraz autonomiczne CRAFT → BUILD → HAUL po odczycie. |
| Regresje: Kuźnia, auto-craft, stosy, nawisy, walka, populacja, zmiana palety, flow | 827 | Zachowanie istniejących mechanik po integracji. |

Przykład uruchomienia zestawu:

```text
Godot --headless --path . --script res://tests/save_load_test.gd
```

Testy zapisują własne pliki w `res://.godot/`, po zakończeniu je usuwają
i nie zastępują właściwego `user://savegame.sav`.

Pomiar testowej wyspy z seedem **93177**, czterema cywilami i wyłączonym
spawnowaniem drzew, po dodaniu złóż powierzchniowych:
**593 228 bajtów payloadu → 13 619 bajtów pliku**,
czyli około **97,7% mniej**. Payload zawiera trzy bufory po 196 608 bajtów
oraz pozostały stan; rozmiar zmienia się wraz z liczbą encji i konstrukcji.
