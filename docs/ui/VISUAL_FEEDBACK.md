# Kurz, budowa i animacje jednostek

Efekty są podłączone do istniejącej sceny. **F5** uruchamia wyspę z animowanymi cywilami. Kosmetyczne animacje działają na modelach; logiczna pozycja pracownika, jego kolizja, koszty receptur i graf A* zachowują dotychczasowe działanie.

## Sprawdzenie w edytorze

1. Uruchom **F5**, wybierz **Kop pojedynczo / Mine** i zaznacz LPM dostępny blok lub drzewo. Podczas dojścia kapsułka podskakuje, a niesiony surowiec porusza się razem z nią. Podczas WORKING model pochyla się rytmicznie.
2. Wykopany blok emituje kurz i drobne odłamki w kolorze materiału. Ziemia również emituje kurz, mimo że nie daje surowca. Zaznaczenie zadania kopania nie uruchamia efektu: pył pojawia się dopiero podczas rzeczywistego usunięcia.
3. Wybierz **Buduj**, zaplanuj podparty klocek i pozwól cywilowi dostarczyć wymagany materiał. Zakończeniu budowy towarzyszy złoty błysk i krótka emisja nad nową powierzchnią. Płaskie magazyny mają efekt dopasowany do wysokości palety.
4. **1 → Spacja** uruchamia demonstrator zawalenia wieży. Kurz powstaje w kolejnych falach zamiany bloków na fizyczny gruz. **4** pozwala szybko sprawdzić kopanie i transport na płaskiej mapie; **3** pokazuje chodzenie po schodach po wskazaniu celu PPM.
5. Przywołani przez Kryształ pracownicy korzystają z tych samych animacji. Rytuał SUMMON_WORKER również uruchamia pochylenie WORKING.
6. Przy gotowym rycerzu i aktywnym przeciwniku trafienia powodują krótki czerwony błysk oraz małą emisję przy trafionej kapsułce. Materiał jest lokalny dla jednostki; inni przeciwnicy nie zmieniają koloru. Wyposażenie stojaka nadal wymaga miecza.

Nie trzeba dodawać efektów ręcznie do `main.tscn`. Menedżer tworzy kontener `Effects`, a jednostki tworzą pomocniczy węzeł `VisualFeedback`.

## Pliki i architektura

| Plik | Odpowiedzialność |
|---|---|
| `scenes/voxel_dust.tscn`, `scripts/voxel_dust.gd` | Dwa emitery GPUParticles3D: miękkie billboardy kurzu i sześcienne odłamki. Tryby BREAK, BUILD i HIT. |
| `scripts/voxel_world_manager.gd` | Efekt po rzeczywistym usunięciu, przy fizycznej fali zawalenia i po udanym `commit_build()`. Limit emisji oraz sprzątanie po resecie. |
| `scripts/unit_visual_feedback.gd` | Zapamiętuje pozycje spoczynkowe modeli, dodaje bobbing, pochyla model z wyposażeniem i animuje kolor trafienia. |
| `scripts/worker_ai.gd` | Przekazuje rzeczywisty ruch i zmiany stanu WORKING; zatrzymuje animację po przerwaniu, zakończeniu, śmierci i resecie. |
| `scripts/enemy_ai.gd` | Uruchamia lokalny błysk i cząsteczki przy otrzymaniu obrażeń. |

```text
VoxelWorldManager
├── Chunk / PendingMesh / Blueprints
├── Debris                    # fizyczne, zbierane materiały
├── Effects                   # automatyczny kontener kosmetyki
│   └── VoxelDust
│       ├── Dust              # GPUParticles3D, one_shot
│       ├── Shards            # GPUParticles3D, one_shot
│       └── BuildFlash        # tylko po zakończeniu budowy
└── WorkerAI / Workers/WorkerAI
    ├── MeshInstance3D
    ├── CollisionShape3D
    ├── CarriedResource / Sword / Shield
    └── VisualFeedback
```

Emisje mają `one_shot = true` i `explosiveness = 1.0`. Efekt kończy się przez `finished → queue_free()`; dodatkowe odliczanie fizyki usuwa go również podczas testów headless. Mesh i materiały rysujące cząsteczki są współdzielone, a ustawienia konkretnej emisji pozostają lokalne. Zachowanie jednorazowego emitera opisuje [dokumentacja GPUParticles3D](https://docs.godotengine.org/en/stable/classes/class_gpuparticles3d.html).

Chód używa czasu `delta` i sinusoidy, więc respektuje pauzę i tempo symulacji. W spoczynku zeruje **offset animacji**. Bazowe lokalne Y modelu kapsułki pozostaje **0.85 m**; ustawienie go na zero umieściłoby połowę kapsułki pod ziemią. WORKING tworzy jeden zapętlony Tween z cyklem 0.5 s; opuszczenie stanu zabija pętlę i natychmiast przywraca transformację spoczynkową.

## Regulacja efektów

W Inspectorze `WorkerAI`, w grupie **Visual feedback**:

| Parametr | Domyślnie |
|---|---:|
| `walk_bob_height` | 0.065 m |
| `walk_steps_per_second` | 2.4 |
| `work_tilt_degrees` | 12° |
| `work_cycle_seconds` | 0.5 s |

W `VoxelWorldManager` można wyłączyć `visual_feedback_enabled`, ustawić `max_feedback_effects` (domyślnie 64) i `feedback_effects_per_tick` (24). Nadmiar emisji podczas ogromnego zawalenia jest pomijany. Bloki nadal są usuwane, a wszystkie fizyczne surowce powstają zgodnie z dotychczasową logiką; limit dotyczy wyłącznie wyglądu.

## Walidacja

W tym etapie przeszło **1109 sprawdzeń w 11 zestawach**: 45 nowych sprawdzeń sprzężenia wizualnego oraz 1064 w ponownie uruchomionych zestawach destrukcji, nawigacji, budowy, drzew, rzemiosła, Kuźni, walki i populacji. Test populacji obejmuje rzeczywistą fizykę Jolt.

Wariant renderowany nowego zestawu przeszedł **51 sprawdzeń** w Forward+/D3D12 na RTX 3060, w tym zapis sześciu obejrzanych klatek: [kopanie](../../output/juice-mine.png), [zawalenie](../../output/juice-collapse.png), [budowa](../../output/juice-build.png), [chód z surowcem](../../output/juice-walk.png), [praca](../../output/juice-work.png), [trafienie](../../output/juice-hit.png). Sześć dodatkowych sprawdzeń dotyczy eksportu podglądów; nie są osobnymi testami mechanik.

```powershell
& 'F:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' --headless --path . --script res://tests/visual_feedback_test.gd
# Podglądy GPU:
& 'F:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' --path . --audio-driver Dummy --script res://tests/visual_feedback_test.gd -- --capture
```

