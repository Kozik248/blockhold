# Monumentalne wyspy z płaskowyżami

Zmiana jest wdrożona w istniejącym projekcie. F5 → **Nowa Gra** uruchamia nowy generator. Nie trzeba dodawać węzłów ani przepinać sceny.

## Wymiary i indeksy

`scripts/world/structural_integrity_manager.gd` jest wspólnym źródłem wymiarów dla świata, BFS, meshera, nawigacji i zapisu:

```gdscript
const SIZE_X := 128
const SIZE_Y := 64
const SIZE_Z := 128
const DIMENSIONS := Vector3i(SIZE_X, SIZE_Y, SIZE_Z)
const VOLUME := SIZE_X * SIZE_Y * SIZE_Z

static func index_of(p: Vector3i) -> int:
    return p.x + SIZE_X * (p.z + SIZE_Z * p.y)
```

Siatka ma **1 048 576 komórek**, a jeden `PackedByteArray` zajmuje **1 MiB**. Układ chunków 16³ wynosi **8×4×8 = 256 regionów**. Puste regiony nie otrzymują własnego modelu ani ciała fizycznego.

BFS zachowuje sześciokierunkowe sąsiedztwo oraz jawne kotwice lewitacji w rdzeniu. Kolejka ID w `PackedInt32Array` zajmuje 4 MiB; bufor odwiedzin 1 MiB. Maksymalny indeks 1 048 575 mieści się w tym typie. Podczas rozgrywki dotychczasowe zadania BFS i meshingu nadal pracują na niezmiennych migawkach danych w `WorkerThreadPool`.

## Tarasowanie powierzchni

`VoxelWorldManager.generate_island(seed_value)` próbkuje szerokie pola szumu raz na kolumnę X/Z, a następnie wypełnia jej przedział solidnych wokseli. Unika próbkowania gęstości w każdej z miliona komórek, zachowując pełną trójwymiarową bryłę do kopania i destrukcji.

Domyślna częstotliwość górnego szumu wynosi `1.4 / 128 = 0.0109375`, z dwoma oktawami. Matematyka górnej warstwy:

```gdscript
var rim_falloff := smoothstep(0.65, 1.0, radial)
var raw_height := SIZE_Y * 0.66 \
    + height_noise.get_noise_2d(x, z) * SIZE_Y * 0.15 \
    - rim_falloff * SIZE_Y * 0.14
var top_y := clampi(roundi(raw_height / step) * step, step, SIZE_Y - 4)
```

Zaokrąglenie następuje **po zastosowaniu falloffu**. Sąsiadujące kolumny utrzymują dokładnie tę samą wysokość aż do przekroczenia progu następnego tarasu. Powstaje wtedy pionowy klif o wysokości 4 bloków, zamiast drobnych, jednostkowych nierówności.

Promień wyspy wynosi domyślnie 43% wymiarów X/Z. Niewielki osobny szum urozmaica obrys, a znormalizowana odległość radialna określa zwężający się spód. Wszystkie sześć granicznych warstw pozostaje powietrzem. Kotwice znajdują się w centralnym rdzeniu; odłączone fragmenty obrzeża są usuwane przed dekorowaniem.

Parametry w Inspectorze `VoxelWorldManager → Island terraces`:

| Parametr | Domyślnie | Efekt |
|---|---:|---|
| `Terrace Height` | 4 | Wysokość skoku między poziomami; zakres 2–8 |
| `Terrace Noise Scale` | 1.4 | Mniejsza wartość daje szersze formacje |
| `Island Radius Fraction` | 0.43 | Rozłożystość przy zachowaniu pustych brzegów |
| `Island Seed` | 0 | Losowa mapa; dodatni seed daje powtarzalny teren |

Zmiana tych ustawień wpływa na następną generację, nie przebudowuje istniejących budynków. [Dokumentacja FastNoiseLite](https://docs.godotengine.org/en/stable/classes/class_fastnoiselite.html) opisuje parametry źródła szumu.

## Surowce, drzewa i baza

Górne 1–2 warstwy nadal są ziemią, rdzeń skałą. Osobne trójwymiarowe pole szumu tworzy skorelowane złoża rudy wewnątrz skały. Rudy powierzchniowe mają zachowaną szansę 3% na kolumnę i wypukły blok ponad ziemią. Czterokrotnie większa powierzchnia oznacza proporcjonalnie więcej rzutów na złoża.

Szansa na drzewo wzrosła z 5% do 6,5% kwalifikujących się kolumn ziemi. Drzewa nadal są encjami poza siatką; nigdy nie wyrastają na rudzie. Kryształ wybiera płaskie 3×3 ziemi bez drzew i złoża. Start obejmuje czterech cywilów i zero darmowych surowców.

Miejsce bazy jest szukane od środka w kolejnych obwodach. Wyszukiwanie kończy się przy pierwszym obwodzie zawierającym odpowiednie pole, zamiast sprawdzać wszystkie kolumny wyspy i dziewięciu sąsiadów każdej z nich.

Kamera startuje dalej od bazy, ma maksymalny zoom 256, a zasięg cieni kierunkowych wynosi 320. Lokalna mgła dostosowuje się do nowych wymiarów i sięga pod wyspę. Opcje grafiki nadal kontrolują SSAO i mgłę.

## Ładowanie bez jednej długiej blokady

Początkowe wypełnienie tablicy pozostaje synchroniczne; pomiary kilku seedów dały około 2 sekund samego generatora. Przy uruchomieniu sceny i resecie monumentalnej wyspy meshing oraz przygotowanie tablic kolizji wszystkich chunków trafiają już do istniejącej kolejki `WorkerThreadPool`.

Na ekranie widać postęp przygotowania 256 regionów. Symulacja jednostek, logistyki i kryształu jest wstrzymana lokalnymi trybami przetwarzania. Drzewo sceny nadal działa: renderuje ekran ładowania i przesyła wyniki. Geometria i RID-y kolizji są wgrywane na głównym wątku, najwyżej jeden wynik na krok fizyki. Koszt budowania BVH Jolta nadal istnieje, ale jego wgrywanie jest rozłożone w czasie.

Po ostatnim wgraniu system czeka jeszcze na dwie granice synchronizacji fizyki, przywraca tryby przetwarzania i emituje `world_ready`. Publiczne `is_world_loading()` umożliwia narzędziom i testom oczekiwanie na ten moment. ESC oraz rozkazy świata są blokowane podczas ładowania, aby pauza nie zatrzymała kolejki w połowie inicjalizacji.

Pełny graf oblężniczy milionowej mapy nie jest budowany synchronicznie przy starcie; powstaje na żądanie z zachowaniem dotychczasowego budżetu aktualizacji. Zwykły graf powierzchni jest gotowy przed uruchomieniem AI. Historyczne, małe scenariusze oblężenia zachowują swój cache.

Jawny `flush_chunk_updates()` pozostaje blokującą barierą dla narzędzi i testów. Odczyt zapisu zachowuje synchroniczną odbudowę kolizji, żeby nie rozszerzać tej zmiany na transakcję Save/Load. Nie należy wywoływać tej bariery w zwykłym kroku rozgrywki. Reguły użycia wątków odpowiadają [dokumentacji WorkerThreadPool](https://docs.godotengine.org/en/stable/classes/class_workerthreadpool.html) i [bezpiecznych API](https://docs.godotengine.org/en/stable/tutorials/performance/thread_safe_apis.html).

## Zapis i odczyt

Nowe zapisy używają tej samej kompresji ZSTD i niezmienionych bajtowych ID. `SaveStateValidator.normalize_world()` rozpoznaje wcześniejsze **64×48×64**, sprawdza dokument w jego oryginalnych granicach i przelicza indeksy wszystkich trzech tablic: `voxels`, `pending_voxels`, `blueprints_voxels`.

Pozycje, rotacje, drzewa, zdrowie, stosy, receptury, przenoszone materiały, flagi i timery są zachowane. Nowa część siatki pozostaje powietrzem. Odczyt starego zapisu **nie generuje większej wyspy wokół istniejącej bazy**; aby zobaczyć monumentalny teren, rozpocznij nową grę. Odczyt sam nie nadpisuje starego pliku.

## Próba w edytorze

1. Otwórz `scenes/main.tscn`, wybierz `VoxelWorldManager` i preset **Floating island**. Jest już ustawiony w scenie.
2. Ustaw seed `12345`, `Terrace Height = 4`, `Terrace Noise Scale = 1.4`, `Island Radius Fraction = 0.43`.
3. Uruchom F5 → **Nowa Gra**. Obejrzyj wyspę z daleka, a potem przybliż bazę rolką myszy.
4. Postaw linię dużych klocków na rozległym płaskowyżu. Granice tarasów są celowo strome: zwykły agent wchodzi o jeden blok, więc różnicę czterech bloków pokonuje po zbudowanych schodach.
5. Oznacz kamieniołom lub zetnij drzewo, żeby sprawdzić zachowaną gospodarkę bez darmowego zapasu. Wyburz podporę dobudowanego mostu, aby sprawdzić BFS i kolizje chunków.
6. Wczytaj dawny zapis: stare struktury powinny znaleźć się na identycznych współrzędnych.

## Walidacja

Nowe testy znajdują się w `tests/monumental_island_test.gd`, `tests/legacy_world_migration_test.gd` i `tests/monumental_loading_test.gd`. Sprawdzają powtarzalność kilku seedów, sześć pustych marginesów, materiały, ciągłość kolumn, BFS, szerokie płaskie obszary, wysokość klifów, bezpieczny start jednostek, kolizje Jolta, rzeczywistą migrację skompresowanego zapisu oraz reset i usunięcie sceny w trakcie ładowania.

Zweryfikowano **335 sprawdzeń pełnego zestawu monumentalnej wyspy**, **52 migracji** i **28 cyklu ładowania**, łącznie **415**. Po przyspieszeniu wyboru bazy ponowiono 260 sprawdzeń sceny; dodatkowy przebieg na rzeczywistym GPU przeszedł 266. Regresje obejmują m.in. meshing, BFS w tle, dużą nawigację, Save/Load, dekonstrukcję, kolizje przez RID i obsługę drzew. Ostatni zestaw dużego świata przeszedł 31 sprawdzeń, a poprawiony test integracji drzew i powierzchni 48.

Pomiary lokalne w Godot 4.7.2, seed 12345:

| Właściwość | Wynik |
|---|---:|
| Największe połączone plateau, cztery testowane seedy | 2468–4647 komórek |
| Wysokość sąsiednich klifów | 4 bloki |
| Drzewa / kolumny rudy powierzchniowej | 594 / 288 |
| Niepuste chunki / trójkąty kolizji | 120 / 24 806 |
| Zwykłe punkty A* | 9057 |
| Sam generator, cztery seedy | 2,04–2,56 s |
| Pierwsza blokada głównego wątku, test bez renderowania | 4,44 s |
| Gotowość całej sceny, test bez renderowania | 20,84 s |
| Przygotowanie sceny na GPU RTX 3060 / D3D12 | 24,34 s |

Po pierwszej blokadzie działa ekran postępu. Są to pomiary tej maszyny, a nie gwarancja czasu na innych komputerach. W przebiegu GPU pierwsze przygotowanie shaderów i niedostępny katalog ich cache spowodowały jedną dłuższą klatkę podczas ładowania; kolejka chunków nie usuwa kosztu kompilacji shaderów.

Rzeczywiste podglądy sceny: [wyspa z góry](../../output/monumental-island-overview.png) i [zwężający się spód](../../output/monumental-island-underside.png).

Pomiary i obrazy z uruchomionej sceny są zapisywane w `output/monumental-island-metrics.json` oraz `output/monumental-island-*.png`. Testy istniejących mechanik aktualizują granice oraz wielkości tablic bez zmiany ich intencji.

Plik pomiarów oznacza wcześniejszy pełny przebieg czterech seedów jako `terrain_metrics_measured_in_prior_full_run`; dane samego terenu nie zmieniły się podczas optymalizacji wyszukiwania bazy. Czasy startu odnoszą się do ponowionego, zoptymalizowanego przebiegu sceny. Osobne pomiary renderowania są w `output/monumental-island-gpu-metrics.json`.
