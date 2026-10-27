# Menu, pauza i porażka

Projekt jest już połączony. **F5 → Nowa Gra** otwiera proceduralną wyspę. **ESC** otwiera pauzę, a kolejne ESC lub **Wznów** ją zamyka. Zniszczenie żywego Kryształu pokazuje ekran porażki; **Spróbuj Ponownie** tworzy nową scenę gry. Z obu paneli można wrócić do menu głównego.

## Pełne źródła

| Plik | Odpowiedzialność |
| --- | --- |
| [scenes/main_menu.tscn](scenes/main_menu.tscn) | Oddzielna scena tytułowa: BLOCKHOLD, Start, Quit. |
| [scripts/main_menu.gd](scripts/main_menu.gd) | Start przez `change_scene_to_file()`, wyjście, obsługa błędu ładowania. |
| [scripts/home_crystal.gd](scripts/home_crystal.gd) | HP i jednokrotny sygnał `crystal_destroyed`; zachowana logika przyzwań. |
| [scripts/game_flow_manager.gd](scripts/game_flow_manager.gd) | Stany RUNNING / PAUSED / GAME_OVER / TRANSITIONING i oba panele. |
| [scripts/game_menu_theme.gd](scripts/game_menu_theme.gd) | Wspólny wygląd przycisków, kart i napisów. |
| [scenes/main.tscn](scenes/main.tscn) | Węzeł GameFlowManager obok świata i istniejącego HUD-u. |
| [scripts/player_controller.gd](scripts/player_controller.gd) | Czyszczenie oczekujących kliknięć; ESC obsługuje przepływ gry. |
| [scripts/voxel_world_manager.gd](scripts/voxel_world_manager.gd) | Blokada zleceń podczas pauzy i zachowanie przyjętych transakcji świata. |
| [scripts/rts_camera_controller.gd](scripts/rts_camera_controller.gd) | Zakończenie orbity i oddanie kursora przy pauzie. |

## Drzewo scen

```text
MainMenu (Control, Always; main_menu.gd)
├── Background (ColorRect)
└── Center/Card/Content
    ├── Title: BLOCKHOLD
    ├── Subtitle / Spacer
    ├── Start
    ├── Quit
    └── Status (ukryty komunikat błędu)

Main (Node3D; main.tscn)
├── VoxelWorldManager
│   ├── HomeCrystal → crystal_destroyed
│   ├── WorkerAI / Workers
│   ├── EnemySpawner / Enemies
│   └── ...dotychczasowe systemy
├── CameraBase
├── PlayerController
├── HUD / MainHUD
└── GameFlowManager (CanvasLayer, Always, layer=20)
    ├── PauseMenu (Control, Always, początkowo ukryty)
    │   └── Center/Card/Content
    │       ├── Title: PAUZA
    │       ├── Caption / Error
    │       ├── Resume
    │       └── MainMenu
    └── GameOverScreen (Control, Always, początkowo ukryty)
        └── Center/Card/Content
            ├── Title: PORAŻKA
            ├── Caption: Twój rdzeń został zniszczony
            ├── Error
            ├── Restart
            └── MainMenu
```

Panele pauzy i porażki powstają w `_ready()` menedżera, więc podczas działania zobaczysz je w drzewie **Remote**. Nie trzeba dodawać ich ręcznie ani podłączać przycisków w edytorze. Menu główne jest zapisane jako osobna scena i można je edytować normalnie.

## Podłączenie w edytorze

1. Otwórz projekt. W **Project → Project Settings → Application → Run → Main Scene** ustaw `res://scenes/main_menu.tscn`. W tym projekcie ustawienie już zapisano. F5 uruchamia menu; F6 przy otwartym `main.tscn` pozwala uruchomić samą grę.
2. W `main.tscn` wybierz **GameFlowManager**. Skrypt: `res://scripts/game_flow_manager.gd`; **World Path**: `../VoxelWorldManager`; **Game Scene**: `res://scenes/main.tscn`; **Menu Scene**: `res://scenes/main_menu.tscn`.
3. **Process → Mode = Always** jest ustawione dla menedżera i obu paneli. Przyciski dziedziczą ten tryb. Świat, kamera, AI i fizyka zachowują tryb podlegający pauzie; nie ustawiaj Always na korzeniu całej gry.
4. Menedżer sam pobiera Kryształ przez `get_home_crystal()` i podłącza `crystal_destroyed`. Nie dodawaj drugiego połączenia tego sygnału ani autoloada. Jedna aktualna scena gry ma jeden menedżer.
5. ESC korzysta z wbudowanej akcji **ui_cancel**. W aktywnej grze ESC pauzuje także przy wybranym Build, Craft i Summon. **PPM** nadal kończy używanie narzędzia. Wznowienie zachowuje wybrane narzędzie.

## Bezpieczna pauza i śmierć Kryształu

`GameFlowManager` zmienia `get_tree().paused`, zamiast zmieniać skalę czasu. Pauza zatrzymuje Jolt, marsz, kopanie, produkcję, przyzwania, ratunek populacji, fale, animacje pracy i czas życia efektów. Panele i ich obsługa ESC pozostają aktywne dzięki **Always**. [Dokumentacja Godota](https://docs.godotengine.org/en/stable/tutorials/scripting/pausing_games.html).

Przy otwieraniu panelu czyszczone są niewykonane kliknięcia gracza. Zarezerwowane zadania, niesione materiały i przyjęte już usunięcia wokseli zostają zachowane: wznowienie kontynuuje symulację. Orbita kamery kończy się i kursor jest widoczny. Pełnoekranowy panel blokuje klikanie elementów gry pod nim.

`HomeCrystal.take_damage()` ogranicza HP do zera i przy śmierci emituje kolejno `destroyed` oraz `crystal_destroyed`. Pierwszy sygnał zachowuje dotychczasowe sprzątanie zadań i zatrzymanie gospodarki. Drugi otwiera Game Over. Powtórne obrażenia nie emitują śmierci ponownie. Porażka ma pierwszeństwo nad zwykłą pauzą, a ESC nie wznowi przegranej rundy. Zniszczenie podpory Kryształu również wywołuje porażkę.

Przed zmianą sceny menedżer przywraca `paused=false`, blokuje ponowne kliknięcie i używa `change_scene_to_file()`. Restart odtwarza cały `main.tscn`, więc nie przenosi starej populacji, gruzu, rezerwacji ani paneli. Jeżeli ładowanie zwróci błąd, poprzedni panel ponownie działa i pokazuje komunikat. [API SceneTree](https://docs.godotengine.org/en/stable/classes/class_scenetree.html).

## Demonstracja

1. **F5 → Nowa Gra**. Zleć kopanie lub przyzywanie, poczekaj na ruch pracownika i wciśnij **ESC**. Świat i licznik fali stoją; **Wznów** lub ESC kontynuuje.
2. Otwórz pauzę ponownie, wybierz **Menu Główne**, a następnie **Nowa Gra**. Nowa runda działa bez odziedziczonej pauzy.
3. W grze naciśnij **5**, aby wybrać demonstrator oblężenia. Pozwól przeciwnikom dojść do Kryształu. Po utracie wszystkich HP pokaże się **PORAŻKA**. Szybsza próba: **Shift+LPM** na solidną podporę bezpośrednio pod Kryształem.
4. Na ekranie porażki sprawdź ESC: gra pozostaje zatrzymana. **Spróbuj Ponownie** ładuje nową wyspę z żywym Kryształem i początkowym cywilem. **Menu Główne** wraca do tytułu.
5. **Wyjdź** w menu zamyka uruchomioną grę. Enter/Spacja uruchamiają przycisk z fokusem; Start, Resume i Restart otrzymują fokus przy pokazaniu swojego ekranu.

## Weryfikacja

**793 sprawdzenia PASS w 10 zestawach**, w Godot 4.7.2 z Jolt. Obejmują nowy przepływ gry, kamerę, UI, budowanie, oblężenie, walkę, przyzwania, fizykę populacji i efekty wizualne. Nowy zestaw ma **42 sprawdzenia**; renderowany wariant ma dodatkowo trzy eksporty ekranów.

`tests/game_flow_test.gd` sprawdza rzeczywiste zmiany scen, zdarzenia ESC i kliknięcia przycisków. Wykorzystuje ruch pracownika, spadający surowiec Jolt, Tween pracy, efekt wokselowy i licznik spawnera, aby sprawdzić ich zatrzymanie oraz wznowienie. Porażkę wywołuje prawdziwy tick ataku EnemyAI. Sprawdza też śmierć podczas pauzy, odporność na powtórny sygnał, nową populację po restarcie i działanie menu przy mniejszym oknie.

```text
godot --headless --path . --script res://tests/game_flow_test.gd
godot --path . --script res://tests/game_flow_test.gd -- --capture
```

Podglądy: [menu główne](../../output/flow-title.png), [pauza](../../output/flow-pause.png), [porażka](../../output/flow-defeat.png).
