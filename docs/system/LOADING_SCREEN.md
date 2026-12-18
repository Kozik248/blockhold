# Ekran ładowania świata

**F5 → Nowa Gra**, Restart po porażce i Home na aktywnej wyspie uruchamiają generowanie przez `GameFlowManager` w stanie `LOADING`. Menedżer pauzuje symulację i pokazuje `scenes/loading_screen.tscn`: pełnoekranowe tło, napis „Generowanie Świata...”, animowane kółko i przycisk powrotu do menu. Ekran oraz kółko działają w `PROCESS_MODE_ALWAYS`; ESC nie wznawia niegotowego świata. Panel jest tworzony automatycznie przez menedżer — nie trzeba dodawać go ręcznie do `main.tscn`.

`VoxelWorldManager.begin_world_generation()` uruchamia zadanie `WorkerThreadPool.add_task(job._generate_island_thread, true, "World Generation")`. `scripts/world/voxel_generation_job.gd` jest obiektem `RefCounted`, posiadającym prywatny bufor. Generuje szum, tarasy, ziemię, rudę, kotwice, propozycje drzew, miejsce kryształu, surowe tablice geometrii chunków oraz listę punktów/maskę drzew dla nawigacji. Nie przechowuje referencji do sceny i nie tworzy Node, Mesh ani fizycznych RID-ów. Spójność oblicza przez statyczne `StructuralIntegrityManager.compute_detached()`.

`VoxelWorldManager._process()` sprawdza `is_task_completed()`. Dopiero zakończony task jest odbierany przez `wait_for_task_completion()` i wynik przekazywany do świata. Główny wątek tworzy drzewa w porcjach z budżetem około 2 ms, instaluje najwyżej jeden chunk na klatkę i przez około 2 ms rozbudowuje graf A*. Dane punktów pochodzą z workera; obiekty AStar3D i serwery renderingu/fizyki należą wyłącznie do głównego wątku. Graf oblężenia pozostaje dostępny przez dotychczasowy mechanizm odroczonej budowy na żądanie.

Po ukończeniu wszystkich porcji menedżer ustawia kryształ, czterech cywilów, spawn wroga i kamerę. Sygnał `world_generation_complete` przełącza przepływ na `RUNNING`, ukrywa ekran i zdejmuje pauzę. WorldManager używa `PROCESS_MODE_ALWAYS` tylko podczas ładowania; procesowanie dzieci jest wtedy wyłączone, a poprzednie tryby są przywracane przed rozpoczęciem gry. Zwykła pauza nadal zatrzymuje populację i fizykę.

Powrót do menu lub usunięcie sceny anuluje zadanie kooperacyjnie i zwalnia jego metadane. Worker sprawdza anulowanie pomiędzy warstwami/kolumnami, kandydatami rudy i chunkami. Jego dane nigdy nie trafiają do usuniętej sceny. Powtórny start jest odrzucany do zakończenia bieżącego ładowania.

Synchroniczne `generate_island()` i `_generate_demo()` pozostają API narzędzi i niezależnych scen testowych. Uruchomienie głównej sceny przez SceneTree wybiera przepływ asynchroniczny; odczyt istniejącego zapisu zachowuje osobny przepływ odtwarzania danych.

Weryfikacja: `tests/world_generation_test.gd` sprawdza aktywność animacji w pauzie, prywatność bufora, dokładną zgodność terenu/rudy dla seeda 12345, każdą krawędź grafu względem pełnej przebudowy, realne encje drzew, czterech cywilów i anulowanie. `tests/game_flow_test.gd` sprawdza rzeczywiste kliknięcia Start/Restart, pauzę, porażkę i powrót do menu. `tests/async_chunks_test.gd` obejmuje późniejsze edycje, BFS i odczyt przy trwających zadaniach.

Pierwszy pomiar headless: zlecenie generowania **2,03 ms**, **3874 klatki** podczas ładowania, największa przerwa głównej pętli **21,3 ms**, największa porcja przygotowania sceny **4,45 ms**, anulowanie **102 ms**. To pomiar tej maszyny, nie gwarantowany limit czasu. Łączny czas obliczeń nadal zależy od sprzętu, lecz ekran odświeża się podczas generowania.

Zaliczone zestawy Godot 4.7.2: **48 sprawdzeń przepływu gry**, **101 sprawdzeń asynchronicznych chunków** oraz **21 sprawdzeń renderowanego generowania** (Forward+/D3D12). Renderowany pomiar: zlecenie **2,23 ms**, największa przerwa głównej pętli **28,5 ms**, największa porcja przygotowania sceny **4,54 ms**, anulowanie **98,7 ms**. Sprawdzono również barierę `flush_updates()` dla pustego i połączonego grafu instalowanego z danych workera.

Podgląd: [ekran ładowania](../../output/loading-screen.png).

```text
godot --headless --path . --script res://tests/world_generation_test.gd
godot --headless --path . --script res://tests/game_flow_test.gd
godot --headless --path . --script res://tests/async_chunks_test.gd
godot --path . --audio-driver Dummy --script res://tests/world_generation_test.gd -- --capture
```
