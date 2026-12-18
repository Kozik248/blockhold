# Ustawienia grafiki i wyświetlania

System jest już wpięty w projekt. **F5 → Ustawienia** otwiera opcje z menu głównego. W grze użyj **ESC → Ustawienia**. Nie trzeba dopinać sygnałów w Inspectorze.

## Kod i struktura

Pełny, skomentowany kod:

- [SettingsManager.gd](../../scripts/system/settings_manager.gd): Autoload, ConfigFile, walidacja, okno, V-Sync, viewport i globalny atlas cieni.
- [SettingsMenu.gd](../../scripts/ui/settings_menu.gd) oraz [settings_menu.tscn](../../scenes/settings_menu.tscn): współdzielony panel, szkic ustawień i interakcje UI.
- [MainMenu.gd](../../scripts/ui/main_menu.gd) oraz [main_menu.tscn](../../scenes/main_menu.tscn): przycisk Options, ukrywanie menu tytułowego i powrót.
- [GameFlowManager.gd](../../scripts/system/game_flow_manager.gd): przycisk Options w pauzie oraz obsługa ESC i ekranów.
- [IslandLighting.gd](../../scripts/world/island_lighting.gd): zastosowanie SSAO i mgły do środowiska aktualnej wyspy.

```text
/root
├── SettingsManager (Autoload; PROCESS_MODE_ALWAYS)
├── SaveManager (dotychczasowy Autoload)
└── aktualna scena:
    MainMenu (Control)
    ├── Center/Card/Content
    │   ├── Start, Load
    │   ├── Options (Button)
    │   └── Quit, Status
    └── SettingsMenu (instancja settings_menu.tscn)

    lub Main (Node3D)
    ├── WorldEnvironment
    ├── Sun (DirectionalLight3D)
    ├── IslandLighting (rejestruje swoje Environment w SettingsManager)
    ├── VoxelWorldManager, MainHUD, ...
    └── GameFlowManager (CanvasLayer; PROCESS_MODE_ALWAYS)
        ├── PauseMenu/Center/Card/Content
        │   └── Resume, Save, Load, Options, MainMenu
        ├── GameOverScreen
        └── SettingsMenu (ta sama scena, utworzona w kodzie)

SettingsMenu (Control; PROCESS_MODE_ALWAYS; domyślnie ukryty)
├── Dimmer (ColorRect; przechwytuje kliknięcia tła)
└── Card (PanelContainer)
    └── Content (VBoxContainer)
        ├── Title, Subtitle
        ├── Scroll (ScrollContainer; przewija się przy małym oknie)
        │   └── Fields (VBoxContainer)
        │       ├── WindowMode, Resolution, VSync (OptionButton)
        │       ├── AntiAliasing, ShadowQuality (OptionButton)
        │       ├── SSAO, VolumetricFog (CheckButton)
        │       └── nagłówki, etykiety i CapabilityNote
        ├── Status (Label)
        └── Actions (HBoxContainer)
            ├── Apply (Button)
            └── Back (Button)
```

`MainHUD.gd` nie wymaga dodatkowego panelu: przepływem ekranów zarządza istniejący `GameFlowManager` ponad HUD-em. Dzięki temu opcje nie uruchamiają narzędzi gracza w tle.

## Dostępne ustawienia

| Opcja | Wartości | Zastosowanie |
|---|---|---|
| Tryb okna | Exclusive Fullscreen, Borderless, Windowed | `Window.MODE_EXCLUSIVE_FULLSCREEN`, `MODE_FULLSCREEN`, `MODE_WINDOWED` |
| Rozdzielczość | 1280×720, 1280×800, 1600×900, 1920×1080, 2560×1440, 3840×2160 | `Window.size`; dostępna wyłącznie w Windowed |
| V-Sync | wyłączony, włączony, adaptacyjny | `DisplayServer.window_set_vsync_mode()` |
| AA | wyłączone, TAA, MSAA 2×, MSAA 4× | `Viewport.use_taa` albo `Viewport.msaa_3d` |
| Cienie | Low 1024, Medium 2048, High 4096 | `RenderingServer.directional_shadow_atlas_set_size(size, true)` |
| SSAO | włączone / wyłączone | `Environment.ssao_enabled` |
| Mgła wolumetryczna | włączona / wyłączona | `Environment.volumetric_fog_enabled` i widoczność lokalnego `FogVolume` |

Oba tryby pełnoekranowe korzystają z rozdzielczości pulpitu. Borderless oznacza pełne okno bez ramek na bieżącym monitorze. Powrót do Windowed przywraca dekoracje i zapamiętaną rozdzielczość. Zbyt duże okno jest dopasowywane do dostępnego obszaru monitora i wyśrodkowane; wybór z listy pozostaje zapisany na przyszłość. Panel pokazuje komunikat o takim dopasowaniu.

Przed zmianą AA menedżer wyłącza TAA, MSAA i screen-space AA, więc przełączanie nie pozostawia dwóch metod aktywnych równocześnie. Atlas cieni kierunkowych jest globalny; nie ustawiamy jego rozdzielczości na pojedynczym `DirectionalLight3D`.

TAA, SSAO i mgła wolumetryczna wymagają **Forward+**. Panel blokuje niedostępne opcje w innym rendererze, a menedżer zachowuje preferencje w konfiguracji bez włączania nieobsługiwanego efektu. Adaptacyjny V-Sync zależy również od backendu i sterownika; w nieobsługiwanej konfiguracji menedżer stosuje zwykły V-Sync i może wyświetlić komunikat o trybie zastępczym. Te ustawienia nie przełączają renderera projektu.

`IslandLighting` rejestruje lokalny, skopiowany zasób Environment po swoim `_ready()`. Nowa gra, odczyt świata i restart natychmiast otrzymują bieżące preferencje. Reset generatora ponownie dopasowuje mgłę pod wyspą, uwzględniając wybór gracza. W płaskich scenariuszach demonstracyjnych mgła pozostaje wyłączona niezależnie od checkboxa.

## ConfigFile i API

Autoload jest już wpisany w `project.godot`, przed `SaveManager`:

```ini
[autoload]
SettingsManager="*res://scripts/system/settings_manager.gd"
```

Przy przenoszeniu do innego projektu dodaj go w **Project → Project Settings → Globals → Autoload**, pod nazwą `SettingsManager`. Skrypt nie używa `class_name SettingsManager`, aby uniknąć konfliktu z nazwą Singletona. Scena startowa nadal wskazuje `res://scenes/main_menu.tscn`.

Konfiguracja powstaje dopiero po **Zastosuj**, w `user://settings.cfg`. Ma sekcje `[meta]`, `[display]` i `[graphics]` z numerem formatu, trybem okna, rozdzielczością `Vector2i`, V-Sync, AA, jakością cieni oraz dwoma booleanami efektów. Nie należy do `savegame.sav`.

`_ready()` automatycznie wczytuje konfigurację. Brak pliku oznacza domyślne ustawienia: okno 1280×800, V-Sync włączony, AA wyłączone, cienie High, SSAO i mgła włączone w obsługiwanym rendererze. Niepoprawne wartości są zastępowane domyślnymi dla danego pola; uszkodzony plik lub nieznana wersja przywraca bezpieczne ustawienia bez nadpisywania pliku.

Zapis używa pliku tymczasowego w tym samym katalogu i podmiany przez `DirAccess.rename_absolute()`. Błąd zapisu pozostawia poprzedni plik i aktywne ustawienia. Panel zachowuje wtedy szkic i pokazuje błąd. Ustawienia silnika są zmieniane dopiero po udanej podmianie konfiguracji.

```gdscript
var settings := get_node("/root/SettingsManager")
var draft: Dictionary = settings.get_settings() # niezależna kopia
draft["shadow_quality"] = settings.ShadowQuality.MEDIUM
draft["ssao"] = false
var error: Error = settings.apply_settings(draft) # zapis + zastosowanie

# Testy / chwilowa konfiguracja bez zapisu na dysk:
settings.apply_settings(draft, false)

# Nowy kontroler środowiska może podłączyć tę samą integrację:
settings.register_lighting(self)
# Wtedy implementuje apply_graphics_settings(values, capabilities).
```

`get_capabilities()` opisuje możliwości renderera. Sygnał `settings_applied(values)` jest emitowany po zastosowaniu ustawień. `last_error` i `last_apply_notice` służą do komunikatów UI.

## Zachowanie menu i próba w edytorze

1. Uruchom **F5 → Ustawienia**. Zmień grafikę, przewijając formularz do SSAO i mgły. **Powrót** lub **ESC** odrzuca niezastosowany szkic i pokazuje poprzednie menu.
2. Wybierz **Windowed**: rozdzielczość stanie się dostępna. **Zastosuj** zapisuje konfigurację i pozostawia panel otwarty. Sprawdź też oba tryby pełnoekranowe i powrót do okna.
3. Rozpocznij grę, otwórz **ESC → Ustawienia**, wyłącz SSAO i mgłę, zastosuj i wróć. Nadal widzisz pauzę: dopiero **Wznów** albo kolejne ESC uruchamia świat. Ciała Jolt, robotnicy i licznik fali nie działają podczas korzystania z opcji.
4. Uruchom nową mapę lub restart. Sprawdź, że mgła nie włączyła się ponownie. Zamknij i ponownie uruchom grę: zapisane wybory będą odtworzone przez Autoload.

Panel jest modalny i przetwarza zdarzenia również podczas pauzy. Host obsługuje ESC tylko raz: **opcje → pauza**, a dopiero osobne naciśnięcie wykonuje **pauza → gra**. Powtarzane zdarzenia trzymanego ESC są ignorowane. Porażka ma pierwszeństwo nad opcjami i zamyka ich szkic.

## Walidacja

Testy używają osobnych plików w `.godot/`, przywracają konfigurację aktywnego procesu i nie modyfikują `user://settings.cfg` ani zapisu gracza.

W Godot **4.7.2 z Jolt** zakończyło się powodzeniem **189 sprawdzeń headless** oraz **128 sprawdzeń renderowanych Forward+/D3D12** na RTX 3060. Wszystkie zestawy zakończyły się kodem 0, bez błędów skryptów.

| Zestaw | Headless | Forward+/D3D12 | Log |
|---|---:|---:|---|
| SettingsManager | 63 PASS | 71 PASS | `.godot/settings-manager-test.log`, `.godot/settings-manager-render.log` |
| Settings UI | 54 PASS | 57 PASS | `.godot/settings-ui-test.log`, `.godot/settings-ui-render.log` |
| Game Flow | 42 PASS | — | `.godot/settings-flow-final.log` |
| Save/Load UI | 30 PASS | — | `.godot/settings-flow-save-ui-final.log` |

Podglądy sprawdzone wizualnie: [opcje tytułu](../../output/settings-title.png), [efekty zaawansowane](../../output/settings-advanced.png), [opcje podczas pauzy](../../output/settings-paused.png).

- `tests/settings_manager_test.gd`: ConfigFile, niepoprawne dane, brak pliku, nieudany zapis, zachowanie preferencji, AA, atlas cieni i aktualizacja środowiska po zmianie sceny oraz regeneracji.
- `tests/settings_ui_test.gd`: rzeczywiste zdarzenia myszy/ESC, Apply/Back, pauza, zatrzymanie Jolt i zegara fali, restart, porażka, małe okno.
- Regresje: `tests/game_flow_test.gd` oraz `tests/save_load_ui_test.gd`.

Podstawowe uruchomienie, z Godotem dostępnym w PATH:

```powershell
godot --headless --path . --script res://tests/settings_manager_test.gd
godot --headless --path . --script res://tests/settings_ui_test.gd
godot --path . --audio-driver Dummy --script res://tests/settings_ui_test.gd -- --capture
```

Test uszkodzonego ConfigFile celowo wywołuje komunikat parsera konfiguracji; sprawdza powrót do bezpiecznych wartości. Próba renderowana sprawdza też natywne okno i właściwy renderer.

API silnika: [ConfigFile](https://docs.godotengine.org/en/4.7/classes/class_configfile.html), [DisplayServer](https://docs.godotengine.org/en/4.7/classes/class_displayserver.html), [Viewport](https://docs.godotengine.org/en/4.7/classes/class_viewport.html), [atlas cieni kierunkowych](https://docs.godotengine.org/en/4.7/classes/class_renderingserver.html#class-renderingserver-method-directional-shadow-atlas-set-size).
