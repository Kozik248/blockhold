# Kamera RTS — Dual Gimbal

Kompletny kontroler: `scripts/rts_camera_controller.gd` (`RTSCameraController`). Jest już podłączony do `scenes/main.tscn`; uruchom F5. SettingsManager tworzy akcje InputMap kamery na podstawie preferencji gracza. Projekt używa Godot 4.7.2; `screen_relative` wymaga Godot 4.3 lub nowszego.

## Architektura

```text
Main (Node3D)
└── CameraBase (Node3D)                 ← rts_camera_controller.gd
    └── CameraElevation (Node3D)        ← lokalny obrót X (pitch)
        └── Camera3D                   ← lokalne Z (długość ramienia)
```

`CameraBase` przenosi środek orbity w światowych osiach XZ/Y i obraca go wokół Y (yaw). `CameraElevation` ma zerową pozycję, obrót tylko X oraz skalę 1. Kamera ma zerowy obrót, pozycję `(0, 0, dystans)` i patrzy w stronę lokalnego −Z, czyli środka orbity. Dodatnia długość ramienia i ujemny pitch umieszczają kamerę ponad bazą. Bez `look_at()` podczas sterowania i bez łączenia yaw z pitch w jednym węźle.

## Podłączenie w edytorze

1. Dodaj do Main `Node3D` o nazwie **CameraBase** i podłącz `rts_camera_controller.gd`.
2. Dodaj dziecko `Node3D` **CameraElevation**, następnie jego dziecko **Camera3D**. Nazwy muszą być dokładnie takie, jak powyżej.
3. Ustaw skalę każdego węzła na `(1,1,1)`. Bazę ustaw na środku oglądanego obszaru, np. `(0,1,0)`, z obrotem Y = `40°`. Ramię ustaw na `(0,0,0)` z obrotem X = `−57,5°`. Kamera: pozycja `(0,0,34)`, obrót `(0,0,0)`.
4. Włącz **Current** w Camera3D i ustaw **Projection = Perspective**, **FOV = 50**, **Near = 0,1**, **Far = 1000**. Wyłącz lub usuń poprzednią kamerę. Kontroler także wymusza perspektywę, ponieważ przesuwanie kamery ortograficznej w Z nie zmienia skali obrazu.
5. Uruchom scenę. Prędkości, czułość, limity oraz cztery współczynniki wygładzania są dostępne w Inspectorze głównego węzła.

Kontroler zachowuje pozycję startową i ustawia `top_level`, aby ruch rodzica nie przekrzywiał osi świata. Nie dodawaj innych skryptów sterujących transformacją tych trzech węzłów.

## Sterowanie

| Wejście | Działanie |
|---|---|
| W/S lub ↑/↓ | Przód/tył względem aktualnego widoku, wyłącznie w XZ |
| A/D lub ←/→ | Lewo/prawo względem aktualnego widoku |
| Q / E | Opuszczanie / podnoszenie środka orbity |
| Shift **lub** Ctrl + rolka ↑/↓ | Podnoszenie/opuszczanie bazy o 4 jednostki na skok |
| MMB + ruch myszy | Obrót yaw/pitch; kursor przechwycony na czas obrotu |
| Rolka ↑/↓ bez modyfikatora | Przybliżenie/oddalenie o 3 jednostki na skok |
| Esc podczas obrotu | Zakończenie obrotu i przywrócenie kursora |

Q/E i zmodyfikowana rolka zmieniają wysokość bazy, więc nie zmieniają kąta patrzenia ani długości ramienia. Wysokość oraz XZ są nieograniczone: można swobodnie przechodzić pod poziom gruntu. Domyślne limity pitch to `−85°…−10°`, zoomu `4…120`. Kamera nie ma kolizji i nie śledzi wysokości terenu; nie ukrywa też sufitów ani ścian kopalni.

## Płynność i integracja

Wejście zmienia wartości docelowe. Każda klatka interpoluje aktualną pozycję, wysokość, yaw, pitch i dystans z wagą `1 − exp(−szybkość × delta)`. Daje to wykładnicze dochodzenie do celu bez przekroczenia go przy długiej klatce. Wyższy współczynnik oznacza szybszą reakcję; niższy — większą bezwładność. Domyślnie ruch/wysokość = 10, obrót = 14, zoom = 12. Prędkości klawiatury są w jednostkach/sekundę; ruch myszy jest w pikselach i nie jest mnożony przez `delta`.

Kierunek ruchu oblicza wyłącznie **aktualny yaw**, dlatego W działa względem obrazu również w trakcie wygładzania obrotu. Normalizacja wejścia zapobiega szybszemu ruchowi po przekątnej. Ciągłe kąty yaw z jednoczesnym przesunięciem aktualnej i docelowej wartości o pełne obroty eliminują skoki przy ±180° i zachowują wielokrotne obroty.

Początek obrotu i rolka są obsługiwane przez `_unhandled_input`, więc UI może je przejąć. Aktywny obrót odbiera ruch i puszczenie MMB przez `_input`, aby GUI nie zostawiło kursora w trybie przechwycenia. Klawiatura nie porusza kamerą przy fokusie na kontrolkach UI, nieaktywnej kamerze lub nieaktywnym oknie. `controls_enabled = false` blokuje sterowanie i zwalnia MMB; istniejąca interpolacja może dokończyć ruch. Pauza drzewa zatrzymuje również interpolację.

Do zmiany widoku z kodu użyj `set_view(pozycja_bazy_w_świecie, yaw_stopnie, pitch_stopnie, dystans)`. Domyślnie przejście jest płynne. Piąty argument `true` ustawia widok natychmiast (np. inicjalizacja lub teleport). Wywołuj po `_ready()` kontrolera. Nie przesuwaj bezpośrednio Camera3D, bo kontroler przywróci swoją długość ramienia.

W Main przebudowa demonstratora ustawia cele przez `set_view()`. Przezbrojenie przeniesiono z **E na F**, a wybieranie obiektów korzysta z aktywnej kamery i jej zasięgu `far`, również powyżej dawnego limitu 200 jednostek. LPM/PPM oraz Shift+LPM zachowują swoje funkcje.

## Weryfikacja

Testy zachowania kontrolera: `godot --headless --path . --script res://tests/rts_camera_test.gd`. Obejmują ruch przy obróconej kamerze, brak ruchu pionowego od pitch, wysokość poniżej gruntu, niezależność wysokości od zoomu, modyfikatory rolki, limity, granicę ±180°, wielokrotne obroty oraz wygładzanie przy 30/60/144 FPS. Dotychczasowe testy budowania, logistyki i walki sprawdzają także wybieranie obiektów nową kamerą.

Wynik w Godot 4.7.2: **351 sprawdzeń PASS** — kamera 73, budowanie 99, logistyka 68, walka 111. Dodatkowo sprawdzono wyrenderowaną scenę Main w Forward+ / D3D12 i czytelność podpowiedzi sterowania.

Zmiana sześciu klawiszy kamery w Opcjach: [opis i testy](CAMERA_KEYBINDINGS.md).
