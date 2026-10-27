# Kuźnia, miecze i zaopatrzenie zbrojowni

Pełna pętla działa w gotowej scenie `scenes/main.tscn`: **ruda + deska → Kuźnia → fizyczny miecz → zbrojownia → rycerz**. Stojaki rozpoczynają puste; jeden dostarczony miecz pozwala przezbroić jednego cywila. Dodatkowy montaż w edytorze nie jest potrzebny.

## Próba na wyspie

1. Uruchom **F5**. Z trzech początkowych kamieni zbuduj **Buduj → Funkcjonalne → Pień Cieśli** za jeden kamień. Zostaw dwa kamienie na Kuźnię.
2. Wybierz **Mine / Kop pojedynczo**, kliknij drzewo, a następnie **Zleć produkcję / Order Craft → LPM na ukończony pień**. Dwie partie dadzą cztery deski.
3. Zbuduj **Magazyn** za deskę. Poczekaj na dostarczenie pozostałych desek i kamieni przez HAUL. Zapas musi osiąść; leżące obok magazynu przedmioty nie są jego zapasem.
4. Wybierz **Buduj → Funkcjonalne → Kuźnia**. Pracownik zarezerwuje dwa kamienie, wykona dwa kursy i po sekundzie pracy ukończy stację. Zostaw wolne dojście z boku i miejsce na wynik produkcji.
5. Wydobądź dostępną rudę, rozpoznawalną po metalicznym kolorze. W wyspie złoża znajdują się w skalnym wnętrzu, więc może być potrzebne usunięcie ziemi i skał. Zachowaj drogę do miejsca wydobycia i magazynu.
6. Zbuduj **Stojak na broń** za jedną deskę. Jest pusty i sam dodaje zlecenie SUPPLY_RACK; bez miecza zlecenie czeka.
7. Gdy magazyn ma przynajmniej **jedną rudę i jedną wolną deskę**, użyj **Order Craft → LPM na ukończoną Kuźnię**. Pracownik przyniesie rudę, potem deskę, popracuje dwie sekundy i utworzy jeden miecz.
8. Po osiadaniu miecz może trafić przez HAUL do magazynu albo bezpośrednio przez SUPPLY_RACK do stojaka. Poczekaj, aż na stojaku pojawi się miecz, i naciśnij **F**. Dopiero po dojściu pracownik zostanie rycerzem, zużywając ładunek.

**F na pustym stojaku** wyświetla `Brak mieczy w zbrojowni!` i pozostawia bieżącą pracę cywila bez zmian. **P** włącza/wyłącza kolejne fale, **K** usuwa aktualnych przeciwników bez łupu, **Home** resetuje mapę.

PoC zaczyna z jednym pracownikiem. Dodatkowych cywilów można przywoływać za rudę narzędziem **Przyzwij Pracownika / Summon** przy Krysztale. Jeśli ostatni cywil zostanie rycerzem lub zginie, żywy Kryształ po 15 sekundach przywoła awaryjnego cywila bez kosztu. Rycerze nadal nie wykonują zadań gospodarczych; nie ma przycisku powrotu do klasy cywilnej. Szczegóły: [POPULATION_SYSTEM.md](../ai/POPULATION_SYSTEM.md).

## Materiały i koszty

| Element | ID / enum | Koszt lub wynik |
|---|---|---|
| Kuźnia | `BlockCatalog.FORGE = 14` | 2 × STONE_CHUNK, materiał 2 |
| Miecz | `BlockCatalog.SWORD = 7` | Fizyczny zasób wyposażenia |
| Typ Debris | `ResourceType.SWORD = 4` | Enum jest oddzielny od `material_id = 7` |
| Produkcja miecza | `TaskType.CRAFT_SWORD` | 1 ruda (3) + 1 deska (6) → 1 miecz (7), 2 s |
| Produkcja desek | `TaskType.CRAFT_PLANKS` | 1 kłoda (5) → 2 deski (6), 2 s |
| Stojak | `BlockCatalog.WEAPON_RACK = 12` | 1 deska na budowę; pojemność 1 miecz |

Panel budowania oferuje siedem obiektów. Kuźnia i Pień Cieśli mają pełną kolizję jednej komórki; ich wierzchy są wyłączone z nawigacji. Pracownik obsługuje je z dostępnej sąsiedniej kolumny. Duchy stacji nie przyjmują produkcji.

## Rezerwacja i dwa kursy

`TaskManager` przed przydzieleniem CRAFT_SWORD atomowo rezerwuje **oba konkretne ciała** w magazynie. Brak choć jednego składnika pozostawia zadanie PENDING i nie blokuje dostępnych materiałów dla innych zadań. Zarezerwowany składnik nie może trafić do innego pracownika ani do innej receptury.

```text
IDLE → rezerwacja [ORE_CHUNK, WOOD_PLANK]
  → FETCHING_RESOURCE: pobranie rudy
  → MOVING_TO_TASK: dostarczenie rudy do Kuźni
  → FETCHING_RESOURCE: pobranie deski
  → MOVING_TO_TASK: dostarczenie deski do Kuźni
  → WORKING: 2 sekundy
  → complete_craft(): 1 fizyczny SWORD → IDLE
```

Dostarczony pierwszy składnik przechodzi do depozytu danego zadania: nie pozostaje jednocześnie w magazynie i w rękach. Stacja pozostaje zarezerwowana podczas obu kursów. Budowa Kuźni używa tej samej obsługi ilości: `[2, 2]`, dwa kursy i jedna sekunda końcowej pracy.

CRAFT_SWORD wymaga zapasu `stored=true`. Wyjątek startowy dla luźnych materiałów dotyczy BUILD i CRAFT_PLANKS, gdy nie istnieje magazyn. SUPPLY_RACK może użyć również luźnego miecza przy działającym magazynie, ale respektuje cudzą rezerwację HAUL.

## Zbrojownia i przezbrojenie

Pusty aktywny stojak utrzymuje dokładnie jedno SUPPLY_RACK, rozpoznawane po instancji stojaka. Dostawa jest zatwierdzana dopiero po rzeczywistym odbiorze miecza i dojściu do stanowiska obsługi. `accept_delivery(worker, task_id)` usuwa niesiony miecz, ustawia `charges = 1` i zamyka zadanie.

Polecenie przezbrojenia rezerwuje ładunek dla konkretnego cywila. Dwóch pracowników nie może zużyć tego samego miecza. Koszt jest pobierany dopiero w stanie EQUIPPING, po prawidłowym dojściu; wtedy rola zmienia się na KNIGHT, stojak staje się pusty i natychmiast zamawia następną dostawę. Anulowanie drogi zwalnia rezerwację wyposażenia.

Zbudowany stojak jest obsługiwany z boku. Starszy obiekt demonstratora walki jest obsługiwany na swojej komórce podporowej. Oba warianty zaczynają bez wyposażenia.

## Przerwania i zachowanie materiału

- Utrata drogi, panika lub poprawne polecenie przezbrojenia zwalnia niewykorzystane rezerwacje. Niesiony przedmiot upada przy pracowniku; wcześniej dostarczone składniki wracają jako fizyczne zasoby przy miejscu dostawy.
- Zniszczenie stacji usuwa jej zadania i oddaje dostarczone składniki. Nowy budynek w tej samej komórce nie dziedziczy starego zamówienia.
- Brak miejsca na wynik nie zużywa składników. Przerwana produkcja zaczyna pełne dwie sekundy od nowa.
- Zatwierdzenie receptury jest jednokrotne; ponowne wywołanie zakończenia nie tworzy drugiego miecza.
- Rozbiórka Kuźni oddaje dwa kamienie. Zniszczenie pełnego stojaka oddaje deskę konstrukcyjną oraz jeden miecz; pustego — samą deskę.
- Reset świata kasuje zadania, depozyty i wyposażenie bez tworzenia przedmiotów ze starej mapy.

## Pliki i API

| Plik | Odpowiedzialność |
|---|---|
| `scripts/block_catalog.gd` | Koszty ilościowe, siedem obiektów, modele Kuźni i miecza, receptury. |
| `scripts/debris_block.gd` | SWORD jako fizyczny, podnoszony i transportowany zasób. |
| `scripts/warehouse_inventory.gd` | Atomowe `reserve_batch()` i własność poszczególnych ciał. |
| `scripts/task_manager.gd` | CRAFT_SWORD, SUPPLY_RACK, składniki, depozyt i zwroty. |
| `scripts/worker_ai.gd` | Powtarzane kursy po składniki, praca i przezbrojenie za miecz. |
| `scripts/weapon_rack.gd` | Ładunek, odbiór dostawy, rezerwacja wyposażenia i uzupełnianie. |
| `scripts/voxel_world_manager.gd` | Finalizacja budowy i receptur, wynik fizyczny, odzysk i reset. |
| `scripts/main_hud.gd`, `scripts/player_controller.gd` | Kuźnia w Funkcjonalnych, koszt, komenda produkcji i F. |

```gdscript
BlockCatalog.build_cost(BlockCatalog.FORGE)       # {2: 2}
BlockCatalog.build_materials(BlockCatalog.FORGE)  # [2, 2]
BlockCatalog.craft_inputs(BlockCatalog.FORGE)     # [3, 6]
world.request_craft(forge_cell)                   # Zadanie czeka na oba składniki.
rack.request_equip(worker)                        # False dla pustego stojaka.
```

`commit_build(cell, payment, worker = null)` przyjmuje pojedyncze ID dla dawnych kosztów jednej sztuki albo tablicę ID. Kuźnia wymaga pełnego `[2, 2]`; `2` nie wystarcza. Ścieżka WorkerAI przekazuje również wykonawcę i sprawdza własność pobranych/dostarczonych składników. Niskopoziomowe wywołanie bez pracownika służy inicjalizacji/testom i nie pobiera zapasu samo. Metadane konstrukcji zapisują wszystkie zużyte `materials`, aby rozbiórka zachowała ilości.

Nie ustawiaj `charges`, roli KNIGHT ani materiałów depozytu z obsługi kliknięcia. Publiczne polecenia przechodzą przez rezerwację, fizyczny odbiór i walidację dojścia. Szczegóły desek: [CRAFTING_SYSTEM.md](CRAFTING_SYSTEM.md); zasady walki: [COMBAT_SYSTEM.md](../combat/COMBAT_SYSTEM.md).

## Walidacja

Walidacja etapu Kuźni w Godot **4.7.2**, Jolt: **2998 sprawdzeń PASS w 25 zestawach**, bez błędów skryptów. Cztery zestawy dodane na tym etapie obejmują:

| Test | Sprawdzenia | Zakres |
|---|---:|---|
| `forge_inventory_test.gd` | 88 | Rezerwacja całej receptury, brak częściowych blokad, zwroty, zmiana stacji i ponowne wejście do kolejki przez sygnały. |
| `forge_worker_test.gd` | 75 | Dwa rzeczywiste kursy pracownika, przerwania, dostawa miecza, współdzielenie stojaka i koszt przezbrojenia. |
| `forge_world_test.gd` | 31 | Pełna kolizja Kuźni, ścisła płatność, odzysk dwóch kamieni, zniszczenie i reset wyposażenia. |
| `forge_physics_test.gd` | 40 | Cała gospodarka pod rzeczywistą fizyką: spadające kamienie → pień → drzewo → deski → Kuźnia → wydobycie rudy → miecz → stojak → rycerz. |

Test fizyczny nie zamraża surowców, nie wymusza ich uśpienia ani nie dopisuje zapasu do magazynu. Przedmioty transportuje AI. Uruchamia się cztery razy szybciej przy zachowaniu kroku symulacji 1/60 sekundy. Można go uruchomić z katalogu projektu:

```powershell
& 'F:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' --headless --path . --script res://tests/forge_physics_test.gd --log-file .godot/forge-physics.log
```

Osobna próba renderowana **Forward+/D3D12** przeszła ten sam łańcuch, używając prawdziwego przycisku **Order Craft**, raycastu LPM na Kuźnię oraz klawisza **F**. Wynik: [miecz dostarczony do stojaka](../../output/forge-ready.png), [rycerz po przezbrojeniu](../../output/forge-knight.png).

Próba wykryła również problem odbierania płaskich przedmiotów z palety położonej niżej od sąsiedniego terenu. Pracownik może teraz sięgnąć nad krawędzią i opuścić rękę, nadal z limitem zasięgu oraz kontrolą obu odcinków względem geometrii. Regresja w `stockpile_integration_test.gd` sprawdza cztery niskie sloty i odmowę sięgania przez solidny strop.
