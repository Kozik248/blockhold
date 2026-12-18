# Zbrojownia, klasy i walka — PoC Filaru 5

**F5** otwiera scenariusz **8**, czyli wyspę z gospodarką. Starszy demonstrator zamkniętego muru wybiera klawisz **6**. Reset to **Home**; budowanie obsługuje **Buduj → typ → LPM**, a R obraca projekt. Szczegóły: [BUILD_TOOLS.md](../world/BUILD_TOOLS.md).

Zbrojownia zaczyna **pusta** i wymaga dostawy fizycznego miecza. Jeden miecz pozwala zmienić jednego cywila w rycerza. Produkcję w Kuźni, SUPPLY_RACK i pełny cykl startowy opisuje [FORGE_AND_EQUIPMENT.md](../economy/FORGE_AND_EQUIPMENT.md). Po dojściu do wyposażonego stojaka cywil otrzymuje niebiesko-srebrny wygląd, miecz i tarczę, a następnie sam przechwytuje przeciwników.

## Uruchomienie

1. Otwórz `project.godot` w Godot 4 z Jolt Physics i naciśnij **F5**. Na wyspie fale początkowo są zatrzymane.
2. Zbuduj Pień Cieśli, magazyn, Kuźnię i stojak według instrukcji ekonomii. Zleć miecz za jedną rudę i deskę, a następnie poczekaj na dostawę do stojaka. Model miecza pojawi się na jego froncie.
3. Naciśnij **F**. Polecenie wybiera pierwszego żywego cywila, także przywołanego; nie trzeba go zaznaczać. Rola zmienia się dopiero po dojściu do stanowiska przy zbrojowni i zużyciu jej miecza. Pusty stojak wyświetla „Brak mieczy w zbrojowni!” i nie przerywa pracy cywila.
4. Naciśnij **P**, aby włączyć fale, a po pierwszym przeciwniku ponownie **P**, by zatrzymać kolejne spawny. Rycerz wykrywa dostępnych wrogów w promieniu **8 m** i podchodzi zwykłą trasą A*. Wróg obok rycerza przerywa bicie muru lub kryształu i odpowiada na ataki. HP widać w panelu; zwycięstwo nie leczy rycerza.
5. Po śmierci wroga zostaje fizyczny klocek. Gdy osiądzie, zgłasza HAUL. Rycerz go nie podniesie: do sprzątania potrzebny jest cywil. **Home** odtwarza mapę, zdrowie i rolę cywilną. **K** usuwa przeciwników testowo, bez nagrody. **5** wybiera samą próbę oblężenia i paniki, **4** budowanie bez wrogów.

**LPM** wykonuje narzędzie wybrane na dolnym pasku, a **Shift+LPM** usuwa blok natychmiast. Cywilów można przywoływać za rudę; po utracie ostatniego żywy Kryształ przywraca jednego bez kosztu po 15 sekundach. Szczegóły: [POPULATION_SYSTEM.md](../ai/POPULATION_SYSTEM.md). Scenariusz **6** nadal pokazuje oblężenie zamkniętego muru i ma dawny stojak w `(4,0,8)`, lecz również nie daje darmowego wyposażenia. Nie zawiera startowych drzew ani kłód; pełną gospodarkę testuj na wyspie.

## Pliki i drzewo sceny

- `scripts/ai/worker_ai.gd`: dotychczasowy robotnik, role, HP, przezbrojenie, przechwytywanie i walka.
- `scripts/ai/enemy_ai.gd`: priorytet pojedynku, obrażenia, śmierć i łup.
- `scripts/economy/weapon_rack.gd`: model stojaka, obszar kliknięcia, sprawdzanie dostępności i wydanie wyposażenia.
- `scripts/combat/combat_rules.gd`: wspólna walidacja kontaktu obu walczących stron.
- `scripts/world/voxel_world_manager.gd`: polecenia PPM/F, tryb 6, HUD, reset oraz ochrona pola zbrojowni przed zabudową.
- `scripts/ai/enemy_spawner.gd`: rozróżnienie śmierci bojowej i testowego usunięcia.

```text
Main
├── CameraBase → CameraElevation → Camera3D / Sun / WorldEnvironment / Ground
├── VoxelWorldManager
│   ├── VoxelPathfinder
│   ├── StructuralIntegrityManager
│   ├── TaskManager / WarehouseMarker / Blueprints
│   ├── HomeCrystal
│   ├── WeaponRack                 ← weapon_rack.gd
│   │   ├── Base / Frame / Posts / Sword  [miecz widoczny po dostawie]
│   │   └── PickArea (Area3D, warstwa 4)
│   │       └── CollisionShape3D
│   ├── WorkerAI (CharacterBody3D) ← worker_ai.gd
│   │   ├── MeshInstance3D / CollisionShape3D
│   │   ├── CarriedResource
│   │   └── Sword / Shield        [tworzone przy przezbrojeniu]
│   ├── EnemySpawner
│   ├── Enemies
│   │   └── EnemyAI (CharacterBody3D) × N
│   ├── Chunk / PendingMesh
│   └── Debris
│       └── DebrisBlock (RigidBody3D) × N
└── HUD
    └── Panel/Text/CombatStatus
```

`CombatRules` jest klasą pomocniczą `RefCounted`; nie dodawaj jej jako węzła. Współrzędne jednostek oznaczają solidną **podporę pod stopami**. Zbudowany stojak przechowuje kotwicę budynku i jest obsługiwany z sąsiedniej podpory; dawny stojak scenariusza 6 używa własnej komórki podporowej.

## Role i stany pracownika

`Role.CIVILIAN` obsługuje dotychczasową kolejkę oraz FLEEING. `Role.KNIGHT` uruchamia osobną gałąź mózgu: nie odpytuje TaskManager i nie wykonuje skanowania paniki. Zmiana wyglądu używa materiału przypisanego konkretnej instancji, więc nie przemalowuje innych jednostek.

| Stan | Działanie |
|---|---|
| EQUIPPING | Cywil rezerwuje dostępny miecz, zwalnia zadanie i materiały, upuszcza ładunek, idzie do stojaka. |
| GUARDING | Rycerz stoi i co 0,5 s szuka osiągalnego wroga w promieniu 8 m. |
| INTERCEPTING | Co 0,4 s odświeża stanowisko przy poruszającym się przeciwniku. |
| IN_COMBAT | Stoi i zadaje 25 obrażeń co 1,5 s prawidłowego kontaktu. |
| DEAD | HP wynosi 0; model znika, jednostka nie rusza się ani nie przyjmuje poleceń. |

Po przerwaniu drogi do stojaka jednostka pozostaje cywilem, a rezerwacja miecza zostaje zwolniona bez zużycia. Ponowne wydanie rozkazu nie leczy i nie przezbraja już gotowego rycerza. Cywil w drodze po wyposażenie nadal może spanikować. Rycerz po utracie celu wraca do GUARDING; nie przełącza się sam na cywila.

Rycerz korzysta wyłącznie ze zwykłego `VoxelPathfinder.find_path()`. Nie przenika przez mur, nie kopie go i nie wybiera punktu po przeciwnej stronie przepaści. Najbliższy nieosiągalny przeciwnik nie blokuje wyboru innego, dostępnego. Zmiana celu w połowie kroku zachowuje bieżący odcinek bez teleportacji.

## Reguły pojedynku i przerwania

| Jednostka | HP | Obrażenia | Odstęp ciosów |
|---|---:|---:|---:|
| Rycerz | 100 | 25 | 1,5 s |
| Wróg | 80 | 20 | 1,5 s |

Parametry są eksportowane do Inspectora. Pierwszy cios wymaga odczekania pełnego odstępu; długi tick nie generuje serii zaległych uderzeń. Utrata kontaktu przerywa zamach.

`CombatRules.can_melee()` sprawdza, czy obie jednostki żyją, należą do tego samego świata, mają chodzalne podpory, mieszczą się w odległości 1,6 m i łączy je dozwolony krok. Dodatkowe próbkowanie odcinka na wysokości tułowia odrzuca cios przez solidny voxel. Sąsiedztwo jest czterokierunkowe, z różnicą wysokości najwyżej jeden blok. Ta sama komórka jest dopuszczona, ponieważ ten PoC nie ma unikania kolizji między jednostkami.

Wróg najpierw szuka rycerza w kontakcie, a dopiero potem obsługuje marsz, mur i kryształ. Rozpoczęcie pojedynku zeruje czas ataku oblężniczego. Trafienie przekazuje napastnika przez `take_damage(amount, attacker)`. Po śmierci lub oddaleniu się rycerza wróg ponownie planuje oblężenie; nie wykonuje zaległego ciosu w mur. Utrata kryształu zatrzymuje także walkę wręcz.

Śmierć wroga jest jednorazową transakcją: ustawienie flagi śmierci, zatrzymanie, ukrycie kapsułki, `spawn_debris(2, position)`, sygnał `died`, `queue_free()`. Powtórne obrażenia nie tworzą kolejnego łupu. `despawn()` używany przez K i reset emituje sygnał bez nagrody. Loot korzysta z istniejącego DebrisBlock: fizyka Jolt, osiadanie, zgłoszenie HAUL i atomowe podniesienie. Cywile usuwają martwego wroga ze swojej listy zagrożeń i wracają do pracy, jeśli nie pozostał inny aktywny powód paniki.

Martwy WorkerAI pozostaje ukrytym węzłem sceny, aby Home mógł bezpiecznie odtworzyć tę samą jednostkę. `is_alive()` wyklucza go ze wszystkich wyborów celu. Nie jest tworzony drugi pracownik ani drugi sygnał śmierci.

## Podłączenie w innym projekcie

W gotowej scenie konfiguracja jest wykonana. W istniejącym świecie z poprzedniego PoC dodaj dziecko `WeaponRack` typu Node3D ze skryptem i zachowaj wskazane wyżej nazwy. Jego model oraz Area3D tworzą się w `_ready()`:

```gdscript
# Po wejściu węzłów do drzewa:
$WeaponRack.configure(self)
# Po zbudowaniu siatki i grafu:
$WeaponRack.set_active(true)

# Handler komendy gracza; selected_worker musi być cywilem tego świata:
var accepted: bool = $WeaponRack.request_equip(selected_worker)
```

Nie przypisuj roli KNIGHT bezpośrednio z obsługi kliknięcia. `request_equip()` rezerwuje dostępny miecz i uruchamia ruch; `equip()` zatwierdza zmianę po dojściu i zużywa zarezerwowany ładunek. Aktywowanie stojaka samo nie daje wyposażenia: zamawia SUPPLY_RACK. `WorkerAI.configure(pathfinder, world)` rejestruje jednostkę w grupie `voxel_workers`; `EnemyAI.configure(...)` analogicznie używa `voxel_enemies`. Dla dodatkowego cywila wykonaj również istniejące `configure_tasks(...)`, `configure_threats(...)`, `reset_to(...)` i włącz `autonomy_enabled`; przywołanie przez Kryształ wykonuje pełną inicjalizację automatycznie. Komenda przezbrojenia wybiera pierwszego żywego cywila, również przywołanego.

Raycast interakcji używa warstw 2 i 4 (bitmaska `2 | 8`) oraz `collide_with_areas = true`. Warstwa 2 pozwala mu zatrzymać się na murze zasłaniającym stojak. Dawna zbrojownia scenariusza 6 nie jest fizyczną przeszkodą; jej dwie komórki nad podporą są wyłączone z budowania. Zbudowany stojak ID12 ma pełną kolizję swojego kafelka i jest obsługiwany z boku.

To PoC klas i walki z produkcją broni: stojak mieści jeden fizycznie dostarczony miecz i po jego zużyciu zamawia następny. Nie ma jeszcze animacji ciosów, leczenia, systemu zaznaczania wielu jednostek ani rozdzielania tłumu. Ruch nadal opiera się na grafie, bez grawitacji agentów i kolizji kapsułek z gruzem.

## Weryfikacja

`tests/combat_poc_test.gd` sprawdza przezbrojenie dopiero po dojściu, zwalnianie MINE/HAUL/BUILD i rezerwacji, zachowanie materiału, brak cywilnych zadań i paniki u rycerza, przechwytywanie ruchomego celu, czasy i obrażenia ciosów, przeszkody, priorytet pojedynku nad murem/kryształem, śmierć obu stron, pojedynczy łup, powrót cywila do pracy, reset i faktyczny raycast PPM.

Zestaw walki przechodzi **129 sprawdzeń** w Godot 4.7.2 z Jolt. Przygotowanie przezbrojenia w testach obejmuje dostawę prawdziwego miecza do stojaka. Etap Kuźni zakończył się wynikiem **2998 sprawdzeń PASS w 25 zestawach**; opisuje go [FORGE_AND_EQUIPMENT.md](../economy/FORGE_AND_EQUIPMENT.md). Aktualne testy populacji i ratowania cywilów: [POPULATION_SYSTEM.md](../ai/POPULATION_SYSTEM.md).

Historyczna próba renderowana, sprzed kosztu wyposażenia, wysłała rzeczywisty PPM na stojak i P po pierwszym spawnie, bez przyspieszania ataków. Rycerz przechwycił wroga atakującego mur, wygrał z 20 HP, zachował 100 HP kryształu i pozostawił dokładnie jeden fizyczny łup z zadaniem HAUL. Zrzuty: [pojedynek](../../output/combat-duel.png), [wynik i łup](../../output/combat-loot.png). Ten test używał Compatibility/OpenGL; aktualna próba Kuźni i wyposażenia została wykonana w Forward+/D3D12.

```text
godot --headless --path . --script res://tests/combat_poc_test.gd --log-file .godot/combat-tests.log
```
