# Zbrojownia, klasy i walka — PoC Filaru 5

Aktualizacja narzędzi: F5 otwiera scenariusz 7; ten demonstrator wybierz klawiszem 6. Reset przeniesiono na **Home**. Budowanie obsługuje **Buduj → typ → LPM**, a R obraca projekt. Szczegóły: [BUILD_TOOLS.md](BUILD_TOOLS.md).

Gotowa scena `scenes/main.tscn` uruchamia demonstrator **6**. Jeden zielony cywil stoi obok drewnianej zbrojowni. Po poleceniu przezbrojenia podchodzi do niej, otrzymuje niebiesko-srebrny wygląd, miecz i tarczę, a następnie sam przechwytuje przeciwników. Zachowana jest dotychczasowa pętla MINE → HAUL → BUILD oraz oblężenie kryształu.

## Uruchomienie

1. Otwórz `project.godot` w Godot 4 z Jolt Physics i naciśnij **F5**. Jeśli zmieniałeś tryb, naciśnij **6**.
2. Kliknij **PPM na drewniany stojak** albo naciśnij **F**. Polecenie dotyczy jedynego pracownika demonstratora; nie trzeba go zaznaczać. Klasa zmienia się dopiero po dojściu na pole zbrojowni `(4,0,8)`.
3. Pierwszy wróg pojawi się po **15 s** w `(15,0,15)`. Rycerz wykrywa przeciwników w promieniu **8 m**, wybiera dostępne stanowisko obok celu i podchodzi zwykłą trasą A*. Wróg stojący obok rycerza przerywa bicie muru lub kryształu i odpowiada na ataki.
4. Po pojawieniu się pierwszego wroga naciśnij **P**, aby zatrzymać kolejne spawny i obejrzeć jeden pojedynek. HP obu stron jest widoczne w panelu. Rycerz nie leczy się po zwycięstwie, więc kolejne fale mogą go zabić.
5. Po śmierci wroga zostaje fizyczny klocek. Gdy osiądzie, zgłasza HAUL. Rycerz go nie podniesie: do sprzątania potrzebny jest cywil. **Home** odtwarza mapę, zdrowie i rolę cywilną. **K** usuwa przeciwników testowo, bez nagrody. **5** wybiera samą próbę oblężenia i paniki, **4** budowanie bez wrogów.

**LPM** nadal zleca kopanie, **PPM poza stojakiem** stawia blueprint, a **Shift+LPM** usuwa blok natychmiast. Po przezbrojeniu jedynej jednostki zadania pozostają w kolejce dla przyszłego cywila. Stojak ma pierwszeństwo przed stawianiem blueprintu, ale nie można kliknąć go przez mur.

## Pliki i drzewo sceny

- `scripts/worker_ai.gd`: dotychczasowy robotnik, role, HP, przezbrojenie, przechwytywanie i walka.
- `scripts/enemy_ai.gd`: priorytet pojedynku, obrażenia, śmierć i łup.
- `scripts/weapon_rack.gd`: model stojaka, obszar kliknięcia, sprawdzanie dostępności i wydanie wyposażenia.
- `scripts/combat_rules.gd`: wspólna walidacja kontaktu obu walczących stron.
- `scripts/voxel_world_manager.gd`: polecenia PPM/F, tryb 6, HUD, reset oraz ochrona pola zbrojowni przed zabudową.
- `scripts/enemy_spawner.gd`: rozróżnienie śmierci bojowej i testowego usunięcia.

```text
Main
├── CameraBase → CameraElevation → Camera3D / Sun / WorldEnvironment / Ground
├── VoxelWorldManager
│   ├── VoxelPathfinder
│   ├── StructuralIntegrityManager
│   ├── TaskManager / WarehouseMarker / Blueprints
│   ├── HomeCrystal
│   ├── WeaponRack                 ← weapon_rack.gd
│   │   ├── Base / Frame / Posts / Sword / Shield  [tworzone w kodzie]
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

`CombatRules` jest klasą pomocniczą `RefCounted`; nie dodawaj jej jako węzła. Wszystkie współrzędne jednostek i stojaka oznaczają solidną **podporę pod stopami**, tak jak w dotychczasowym pathfinderze.

## Role i stany pracownika

`Role.CIVILIAN` obsługuje dotychczasową kolejkę oraz FLEEING. `Role.KNIGHT` uruchamia osobną gałąź mózgu: nie odpytuje TaskManager i nie wykonuje skanowania paniki. Zmiana wyglądu używa materiału przypisanego konkretnej instancji, więc nie przemalowuje innych jednostek.

| Stan | Działanie |
|---|---|
| EQUIPPING | Cywil zwalnia zadanie i rezerwację magazynu, upuszcza ładunek, idzie do stojaka. |
| GUARDING | Rycerz stoi i co 0,5 s szuka osiągalnego wroga w promieniu 8 m. |
| INTERCEPTING | Co 0,4 s odświeża stanowisko przy poruszającym się przeciwniku. |
| IN_COMBAT | Stoi i zadaje 25 obrażeń co 1,5 s prawidłowego kontaktu. |
| DEAD | HP wynosi 0; model znika, jednostka nie rusza się ani nie przyjmuje poleceń. |

Po przerwaniu drogi do stojaka jednostka pozostaje cywilem. Ponowne wydanie rozkazu nie leczy i nie przezbraja już gotowego rycerza. Cywil w drodze po wyposażenie nadal może spanikować. Rycerz po utracie celu wraca do GUARDING; nie przełącza się sam na cywila.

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

Martwy WorkerAI pozostaje ukrytym węzłem sceny, aby R mógł bezpiecznie odtworzyć tę samą jednostkę. `is_alive()` wyklucza go ze wszystkich wyborów celu. Nie jest tworzony drugi pracownik ani drugi sygnał śmierci.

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

Nie przypisuj roli KNIGHT bezpośrednio z obsługi kliknięcia. `request_equip()` uruchamia ruch, a `equip()` zatwierdza go wyłącznie po dojściu. `WorkerAI.configure(pathfinder, world)` rejestruje jednostkę w grupie `voxel_workers`; `EnemyAI.configure(...)` analogicznie używa `voxel_enemies`. Dla dodatkowego cywila wykonaj również istniejące `configure_tasks(...)`, `configure_threats(...)`, `reset_to(...)` i włącz `autonomy_enabled`. UI demonstratora nadal wydaje polecenia tylko pierwszemu pracownikowi.

Raycast interakcji używa warstw 2 i 4 (bitmaska `2 | 8`) oraz `collide_with_areas = true`. Warstwa 2 pozwala mu zatrzymać się na murze zasłaniającym stojak. Zbrojownia nie jest fizyczną przeszkodą dla agenta; jej dwie komórki nad podporą są wyłączone z budowania.

To PoC klas i walki: stojak ma nieograniczony zapas wyposażenia, nie ma produkcji broni, animacji ciosów, leczenia, systemu zaznaczania wielu jednostek ani rozdzielania tłumu. Ruch nadal opiera się na grafie, bez grawitacji agentów i kolizji kapsułek z gruzem.

## Weryfikacja

`tests/combat_poc_test.gd` sprawdza przezbrojenie dopiero po dojściu, zwalnianie MINE/HAUL/BUILD i rezerwacji, zachowanie materiału, brak cywilnych zadań i paniki u rycerza, przechwytywanie ruchomego celu, czasy i obrażenia ciosów, przeszkody, priorytet pojedynku nad murem/kryształem, śmierć obu stron, pojedynczy łup, powrót cywila do pracy, reset i faktyczny raycast PPM.

W Godot 4.7.2 z Jolt przechodzi **111 sprawdzeń walki**, w tym koniec rundy oraz cele usunięte z drzewa sceny. Razem z wcześniejszymi 701 sprawdzeniami: **812 PASS**.

Osobna próba renderowanej sceny wysłała rzeczywisty PPM na stojak i P po pierwszym spawnie, bez przyspieszania ataków. Rycerz przechwycił wroga atakującego mur, wygrał z 20 HP, zachował 100 HP kryształu i pozostawił dokładnie jeden fizyczny łup z zadaniem HAUL. Zrzuty: [pojedynek](output/combat-duel.png), [wynik i łup](output/combat-loot.png). Test renderowania używał Compatibility/OpenGL; konfiguracja projektu nadal wskazuje Forward+/D3D12.

```text
godot --headless --path . --script res://tests/combat_poc_test.gd --log-file .godot/combat-tests.log
```
