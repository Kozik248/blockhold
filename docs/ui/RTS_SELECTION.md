# Zaznaczanie jednostek i bezpośredni ruch RTS

Domyślne narzędzie zmieniło się z kopania na **Zaznacz / Select**.
W gotowej scenie wszystko tworzy się automatycznie; nie trzeba dopisywać
węzłów ani akcji do Input Map. Jawne **Kop / Ścinaj / Mine** zachowuje dostęp
do pojedynczych flag wydobycia i rąbania drzew. Pozostałe narzędzia i menu
budowania działają jak wcześniej.
PPM na flagę przypisuje zaznaczonych cywilów do jej podzadań; szczegóły
centralnej flagi, licznika i nieograniczonej ekipy: [TASK_MARKERS.md](../ai/TASK_MARKERS.md).

## Struktura sceny

```text
Main
├── PlayerController
│   └── SelectionLayer (CanvasLayer, layer = 4)
│       └── SelectionMarquee (Control, mouse_filter = IGNORE)
├── MainHUD (CanvasLayer, layer = 5)
├── GameFlowManager (CanvasLayer, layer = 20)
└── VoxelWorldManager
    ├── WorkerAI / dynamiczni pracownicy
    │   ├── MeshInstance3D
    │   ├── CollisionShape3D
    │   ├── VisualFeedback
    │   └── SelectionIndicator
    │       └── Ring (MeshInstance3D, bez kolizji)
    └── ...
```

## Prostokąt 2D

`scripts/ui/selection_marquee.gd` rysuje zielone wypełnienie o alfa 0.18 i obrys
o szerokości 2 px. `Rect2(start, finish - start).abs()` normalizuje wszystkie
kierunki przeciągania. Prostokąt pojawia się po przekroczeniu progu 6 px;
mniejszy gest jest pojedynczym kliknięciem. Nakładka ignoruje wejście i leży
pod panelami HUD.

PlayerController zapisuje LPM i puszczenie jako intencje w kolejce fizyki,
a ruch kursora aktualizuje nakładkę. Dzięki temu szybki klik, którego oba
zdarzenia przyjdą przed jednym tickiem, nie ginie. Kliknięcie flagi ma własny
gest edycji/przesuwania, a BUILD ma własny podgląd przeciągania.

Puszczenie LPM chowa prostokąt. Puszczenie nad GUI albo poza viewportem,
utrata fokusu, pauza, orbitowanie kamery i zmiana narzędzia anulują gest,
zachowując poprzednie zaznaczenie. Reset/odczyt świata usuwa również zaznaczone
jednostki z listy.

## Wybór jednostek

Publiczne API kontrolera:

```gdscript
set_selected_workers(workers: Array[WorkerAI])
clear_selection()
select_workers_in_rect(rectangle: Rect2)
```

`selected_workers` zawiera wyłącznie żywych, widocznych pracowników własnego
świata; rycerze również należą do populacji. Zaznaczanie prostokątem projektuje
logiczny środek kapsułki (`worker.to_global(Vector3(0, 0.85, 0))`) przez
`Camera3D.unproject_position`. Odrzuca jednostki za kamerą oraz poza frustum
i viewportem. Punkt nie podskakuje wraz z animacją modelu. Test prostokąta
nie wymaga raycastów dla poszczególnych jednostek; podobnie jak klasyczny
wybór RTS, może objąć jednostkę częściowo zasłoniętą terenem.

Pojedynczy klik zastępuje zaznaczenie najbliższym pracownikiem przeciętym
promieniem myszy. Część cylindryczna kapsułki i dwie końcówki sferyczne są
sprawdzane analitycznie w lokalnej przestrzeni CollisionShape3D. Jednostki
zachowują `collision_layer = 0`, więc nie trzeba dodawać obszarów fizycznych
do ich wybierania. Jeden raycast świata przy kliknięciu sprawdza, czy przed
jednostką nie stoi skała, drzewo, kryształ lub gruz. Zwykły klik w puste
miejsce odznacza grupę.

`WorkerAI.set_selected(bool)` włącza żółty pierścień przy stopach. Osobny
rodzic pierścienia wyłącza go z bobbingu i pochylenia pracy. Nie ma kolidera
ani wpływu na A*. Śmierć od razu usuwa zaznaczenie; usunięte instancje są
bezpiecznie odfiltrowywane przed typowanym wywołaniem WorkerAI.

## Rozkaz PPM i DIRECT_MOVE

```gdscript
worker.command_direct_move(target_cell: Vector3i) -> bool
```

W trybie SELECT PPM na teren pobiera komórkę podparcia i wywołuje tę funkcję
dla wszystkich zaznaczonych jednostek. Każda dostaje ten sam punkt docelowy.
Po dotarciu mogą stać na tym samym kafelku; ten etap nie dodaje formacji ani
wzajemnych kolizji agentów.

Rozkaz:

1. Anuluje zadanie i zwalnia jego rezerwacje, przydział do flagi oraz rezerwację
   miecza w zbrojowni. Niesiony materiał wraca do fizycznej puli gruzu.
2. Czyści panikę, cel walki oraz animację pracy i ustawia `State.DIRECT_MOVE`.
3. Używa istniejącego `move_to()` i CharacterBody3D. Zachowuje rozpoczęty krok,
   więc ponowny rozkaz w trakcie ruchu nie teleportuje postaci.
4. Wstrzymuje autonomiczną kolejkę, ucieczkę i przechwytywanie wrogów na czas
   marszu. Obrażenia, grawitacja i Kill-Z pozostają aktywne.
5. Po dojściu ustawia IDLE przed sygnałem `destination_reached`. Cywil później
   wraca do odpytywania zadań, a rycerz do pilnowania i walki.

Zniszczenie trasy anuluje ruch. Utrata podłoża uruchamia FALLING. Martwa lub
już spadająca jednostka odrzuca rozkaz. Jeśli cel istnieje, ale ścieżka do
niego jest niedostępna, pracownik przerywa wcześniejsze zadanie i wraca do
IDLE; nie przechodzi przez ściany.

PPM bez zaznaczenia nie tworzy blueprintu. Dawny handler świata pomija PPM,
gdy istnieje PlayerController, aby jedno zdarzenie miało jednego właściciela.
PPM podczas BUILD/QUARRY/CRAFT/SUMMON/MINE kończy narzędzie i wraca do SELECT.
Jeżeli kliknięto flagę i jest zaznaczona ekipa, ten sam PPM od razu ją przydziela;
PPM na teren w tych trybach tylko kończy narzędzie. Kolejny PPM może wydać ruch.

Zaznaczenie i pełny rozkaz RTS są stanem tymczasowym i nie trafiają do zapisu.
Save/Load nadal zachowuje rozpoczęty fizyczny krok, zgodnie z istniejącym
mechanizmem odtwarzania ruchu, a następnie jednostka wraca do autonomii.

## Próba w edytorze

1. F5 → Nowa Gra. Domyślnie aktywne jest Zaznacz.
2. Przeciągnij LPM po terenie wokół kilku pracowników. Pojawi się zielony
   prostokąt, a po puszczeniu pozostaną żółte pierścienie.
3. Kliknij LPM jednego pracownika: pierścienie pozostałych znikną.
4. Zaznacz grupę i kliknij PPM na chodzalny teren. Jednostki ruszą przez A*.
5. Postaw flagę przez Kop / Ścinaj albo Kamieniołom. Wróć do Zaznacz,
   wybierz cywilów i kliknij PPM na flagę: rozpoczną wydobycie.
   PPM na teren przerwie pracę i upuści niesiony surowiec.
6. Podczas przeciągania naciśnij ESC albo puść LPM na dolnym pasku. Gest
   zostanie anulowany, a zaznaczenie pozostanie bez zmian.
7. Dla próby spadania usuń podporę przez Shift+LPM podczas marszu.

![Zaznaczona grupa i prostokąt w rzeczywistym rendererze](../../output/rts-selection.png)

## Weryfikacja

```text
godot --headless --path . --script res://tests/rts_selection_test.gd
godot --path . --audio-driver Dummy --script res://tests/rts_selection_input_test.gd -- --capture
```

**105 nowych sprawdzeń PASS**: 71 integracji/projekcji/fizyki Jolt oraz 34
rzeczywistych zdarzeń myszy w rendererze. Obejmują zaznaczanie grupowe i
pojedyncze, zasłonięcie terenem, obce/martwe/usunięte jednostki, Save/Load,
przerwanie logistyki i przezbrajania, upuszczanie materiału, zachowanie
fizycznego kroku, utratę trasy, spadanie oraz anulowanie gestu przez GUI,
pauzę i fokus.

**1172 sprawdzenia regresji PASS**: UI 77, boczny katalog 208, budowanie 102,
logistyka 70, drzewa 48, walka 132, górnicy przy fladze 45, zapis/odczyt 108,
grawitacja 213, audio 54, wejście budowania liniowego 81, wejście flag 34.

API silnika: [Camera3D](https://docs.godotengine.org/en/stable/classes/class_camera3d.html).
