# Czterech cywilów i automatyczna produkcja

**F5 → Nowa Gra** uruchamia wyspę z dokładnie **4 cywilami i 0 gotowych surowców**. Kamień i rudę trzeba wydobyć, a drewno uzyskać z drzew. Budowa brakujących desek sama zleca produkcję na ukończonym Pniu Cieśli. Istniejące stany WorkerAI wykonują te zadania tak samo jak ręczne zlecenia.

## Pełne pliki

- [VoxelWorldManager.gd](../../scripts/world/voxel_world_manager.gd): populacja początkowa, brak debugowego lootu na wyspie, rejestracja i usuwanie stacji, publikacja fizycznych produktów.
- [HomeCrystal.gd](../../scripts/world/home_crystal.gd): `spawn_initial_workers(4)`, wspólna bezpieczna inicjalizacja jednostek.
- [TaskManager.gd](../../scripts/ai/task_manager.gd): zależności receptur, bilans zapasu i produkcji, rejestr `active_workstations`, rezerwacje materiałów.
- [WorkerAI.gd](../../scripts/ai/worker_ai.gd): dotychczasowa sekwencja pobrania, dostawy i pracy obsługuje także zadania wygenerowane automatycznie. Nie wymaga kolejnej maszyny stanów.

Nie trzeba dodawać węzłów ani przepinać scen w edytorze. `HomeCrystal.worker_scene` korzysta z istniejącej sceny `scenes/worker.tscn`. Dodatkowe jednostki trafiają do `VoxelWorldManager/Workers`; pierwsza pozostaje w istniejącym `WorkerAI`.

## Start i reset

Generator nadal znajduje płaskie, wolne od drzew pole 3×3. Pierwszy cywil staje po lewej stronie Kryształu. Następne jednostki korzystają z `HomeCrystal._spawn_cell()`: wyszukiwanie sąsiednich pól sprawdza drogę, miejsce na kapsułkę, inne jednostki, projekty i fizyczny gruz. Po każdym spawnie zajętość jest sprawdzana ponownie.

```gdscript
# VoxelWorldManager: po zbudowaniu grafu i ustawieniu bazy.
const STARTING_CIVILIANS := 4

# W gałęzi preset == 7, po reset_crystal(true):
var starting_population := _crystal.spawn_initial_workers(STARTING_CIVILIANS)
assert(starting_population == STARTING_CIVILIANS)
```

```gdscript
# HomeCrystal.gd
func spawn_initial_workers(total: int = 4) -> int:
    if not _usable():
        return civilian_count()
    while civilian_count() < total:
        if spawn_worker() == null:
            break
    return civilian_count()
```

`spawn_worker()` używa istniejącego `initialize_worker()`: przekazuje świat, nawigację, TaskManager, Kryształ i sygnały HUD. `Home` oraz ponowne uruchomienie gry kasują poprzednie dodatkowe jednostki i przywracają czterech zdrowych cywilów. Usunięto trzy darmowe kamienie z początkowej wyspy.

Historyczne scenariusze diagnostyczne 1–7 zachowują swoje jawne zestawy testowe. Nowa Gra i scenariusz 8, czyli `preset == 7`, używają nowych zasad gospodarki.

## Zależności zadań

`get_next_task()` najpierw odrzuca nieaktualne cele, a potem wywołuje `_resolve_crafting_dependencies()`. Oryginalne BUILD pozostaje `PENDING`, dopóki nie istnieje fizyczny, dostępny materiał jego konkretnej receptury.

| Brakujący produkt | Ukończona stacja | Składniki | Wynik jednej partii |
| --- | --- | --- | --- |
| WOOD_PLANK | Pień Cieśli | 1 WOOD_LOG | 2 WOOD_PLANK |
| SWORD | Kuźnia | 1 ORE_CHUNK + 1 WOOD_PLANK | 1 SWORD |

Planner działa także dla zaopatrzenia Zbrojowni oraz wejść już zleconego rzemiosła. Pusty stojak może więc uruchomić łańcuch **deska → miecz → SUPPLY_RACK**, jeżeli są stacje, magazyn i surowce bazowe. Kuźnia nadal pobiera pełen komplet z fizycznego zapasu magazynowego, dwoma kursami. Deski mogą być dostarczone do magazynu przez HAUL.

Każda receptura jest planowana na kopii bilansu. Brak choć jednego nieprzetwarzalnego składnika odrzuca całą nową gałąź. Rąbanie i kopanie pozostają rozkazami gracza; auto-crafting nie tworzy surowców ani stacji z niczego. Rekurencja ma stos przodków chroniący przed cyklem receptur.

## Współdzielenie partii i ochrona przed duplikatami

Bilans obejmuje wolny zapas, pasujące luźne surowce, produkty istniejących ręcznych i automatycznych zleceń oraz produkty w locie lub podczas HAUL. Składniki już oczekujących partii są odejmowane **przed** planowaniem następnych budów. W ten sposób nieosiągalna stacja nie pozwala ponownie obiecać tej samej niezarezerwowanej kłody.

- Dwa projekty wymagające po jednej desce współdzielą jedną partię.
- Pięć takich projektów zamawia trzy partie, jeżeli są trzy dostępne kłody.
- Rezerwacja lub przerwanie istniejącego CRAFT zachowuje jego ID i obietnicę wyniku.
- Fizyczne deski liczą się także przed uśpieniem Jolt, podczas transportu i układania zapasu na palecie.
- Limit wynosi 32 nowe partie na jedno odpytanie; dalszy rzeczywisty popyt jest rozwiązywany w następnych odpytaniach.

Automatyczne zadania mają `automatic = true` oraz `dependency_of`; inicjujące zadanie zapisuje ich ID w `dependencies`. Ilości współdzielonych produktów ustala wspólny bilans, więc nie powstaje osobna receptura dla każdego projektu. Po usunięciu samego projektu już zamówiona, nadal poprawna partia może się dokończyć i pozostawić przydatny zapas.

Rezerwacje nadal dotyczą konkretnych ciał. BUILD oraz produkcja desek preferują zapas magazynu, a następnie mogą pobrać pasujący uśpiony materiał z ziemi. Nie przejmują przedmiotu zarezerwowanego przez HAUL. Dzięki temu produkt może trafić prosto z Pnia Cieśli do budowy bez obowiązkowej dodatkowej dostawy na paletę.

`complete_craft()` zużywa wejścia, tworzy wszystkie fizyczne wyniki i dopiero potem zamyka zadanie oraz emituje `tasks_changed`. Synchroniczny callback kolejki widzi już produkty i nie zamawia następnej partii w luce między zakończeniem CRAFT a spawnem.

## Rejestr ukończonych stacji

`TaskManager.active_workstations` to słownik `Vector3i → ID bloku`. Zawiera wyłącznie fizyczne Pnie Cieśli i Kuźnie.

```gdscript
# Na końcu _register_block(), wywoływanego przez commit_build():
if block_id in [Blocks.CHOPPING_BLOCK, Blocks.FORGE]:
    _tasks.register_workstation(anchor)

# Po usunięciu danych fizycznej konstrukcji, także podczas zawalenia:
_tasks.unregister_workstation(anchor)
```

Reset ponownie buduje rejestr przez `rebuild_workstations()`. Każde odpytanie weryfikuje jego wpisy. Zniszczenie stacji anuluje jej receptury i zwalnia rezerwacje; dostarczone materiały są zwracane zgodnie z dotychczasowym systemem przerwań. BUILD pozostaje do ponowienia. Odtworzenie stacji w tej samej komórce dostaje nowy rekord konstrukcji i nowe zadania, bez odziedziczenia starych pokwitowań.

## Szybka próba w grze

1. Uruchom F5 i wybierz **Nowa Gra**. Przy Krysztale jest czterech cywilów, a HUD pokazuje zerowe zapasy.
2. Narzędziem **Kop / Kamieniołom** zleć wydobycie fragmentu skały. Ziemia nie daje kamienia; odsłoń warstwę skalną.
3. Zleć ścięcie drzewa przez **Kop → LPM na drzewie**. Powstaną trzy fizyczne kłody.
4. W **Buduj → Funkcjonalne** zaplanuj **Pień Cieśli**. Kosztuje jeden wydobyty kamień.
5. Zaplanuj **Magazyn** i **Schody**, każdy za jedną deskę. Po ukończeniu Pnia pracownicy sami wytworzą jedną partię dwóch desek, a następnie użyją ich do obu budów. Nie klikaj narzędzia produkcji.
6. Usuń Pień podczas dostawy lub pracy, aby sprawdzić zwrot materiałów i oczekującą budowę. Zbuduj nowy Pień: zależność może zostać ponowiona.

## Walidacja

**1661 sprawdzeń PASS w 21 zestawach**, uruchomionych w Godot 4.7.2 z Jolt. Nowe zestawy mają 104 sprawdzenia startu i 89 sprawdzeń auto-craftingu; pozostałe pokrywają budowę, logistykę, rzemiosło, Kuźnię, populację, menu i wyspę.

Nowe testy: `tests/start_balance_test.gd` oraz `tests/auto_crafting_test.gd`.

```text
godot --headless --path . --script res://tests/start_balance_test.gd
godot --headless --path . --script res://tests/auto_crafting_test.gd
```

Test startu sprawdza rzeczywistą scenę wyspy, reset, gęsty las i rejestr stacji po commit/mining/collapse. Test zależności obejmuje współdzielenie partii, wielokrotne odpytania czterech właścicieli, ręczne receptury, niedostępne stacje, transport, uśpienie, callback zakończenia, ponowną budowę stacji i zagnieżdżoną produkcję miecza.

Test z rzeczywistą fizyką Jolt uruchamia czterech agentów bez luźnego lub magazynowego zapasu: **MINE + CHOP → budowa Pnia → automatyczne CRAFT → Magazyn + Schody → HAUL**. Z jednego kamienia i trzech kłód powstają obie budowle i Pień; pozostają dokładnie dwie kłody w magazynie. Test nie wymusza uśpienia fizycznych wyników ani ręcznie nie zleca produkcji.
