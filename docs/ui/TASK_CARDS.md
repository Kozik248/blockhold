# Karty zadań i żółte kropki pracowników

Pasek jest tworzony automatycznie przez `MainHUD`, nad narzędziami. Nie trzeba
zmieniać `main.tscn` ani dodawać Autoloada. Każda aktywna flaga ma własną
kartę **Kopalnia**, także gdy nie ma jeszcze przypisanych pracowników.

```text
MainHUD (CanvasLayer)
├── Root (Control)
│   ├── TaskList (PanelContainer)
│   │   └── Scroll (ScrollContainer, przewijanie poziome)
│   │       └── TaskListContainer (HBoxContainer)
│   │           ├── GeneralTaskCard: Budowanie / Logistyka
│   │           ├── IdleTaskCard: Bezczynni [opcjonalna]
│   │           └── MarkerCard_<id>: Kopalnia [jedna na flagę]
│   │               └── Content (VBoxContainer)
│   │                   ├── Title (Label)
│   │                   └── DotsContainer (HBoxContainer)
│   │                       └── WorkerDot<n> (ColorRect, 8×8 px)
│   ├── BottomBar
│   └── BuildSidebar / QuarryPanel
└── TaskCardPollTimer (Timer, 0,5 s)
```

## Karta i koszt odświeżania

`scenes/task_card.tscn` ma ciemne tło, złotą ramkę i skrypt
`scripts/ui/task_card.gd`. Publiczne API:

```gdscript
card.set_task_name("Kopalnia")
card.update_dots(5)
var count := card.get_dot_count()
```

`update_dots()` tworzy albo usuwa wyłącznie różnicę liczby kropek. Jeśli
liczba się nie zmienia, zachowuje istniejące węzły. Nie ma limitu 64 ani
ukrywania nadmiarowych pracowników; szeroka karta mieści się w przewijanym
pasku. Zmniejszanie najpierw odłącza kropki, następnie używa `queue_free()`.

## Zdarzenia flag

`TaskManager` jest wspólnym źródłem zdarzeń dla HUD:

```gdscript
signal marker_created(marker: TaskMarker3D)
signal marker_destroyed(marker: TaskMarker3D)
signal workers_assigned_changed(marker_id: int, count: int)
```

Istniejący `TaskMarker3D.allocation_changed` jest przekazywany przez menedżera.
Licznik nie jest drugą listą pracowników; cache w menedżerze tylko pomija
powtórne emisje tej samej wartości. `get_assigned_worker_count()` usuwa
nieaktualne referencje przed początkowym odczytem.

HUD tworzy jedną kartę na `get_instance_id()` flagi i natychmiast aktualizuje
kropki po PPM, przeniesieniu ekipy, zwolnieniu albo śmierci. Usunięcie lub
wyczerpanie kopalni usuwa odpowiadającą kartę. Reset obejmuje także flagi
oczekujące na `queue_free()`, aby nie zostawiać starych kart ani cache.

Jeżeli flaga istniała przed połączeniem sygnałów, HUD inicjalizuje pasek
przez `TaskManager.get_markers()`. `world_reset` uzgadnia aktualne identyfikatory.
Powtórne skonfigurowanie tego samego świata zachowuje istniejące karty;
zmiana świata odłącza stare sygnały i usuwa jego karty.

## Budowanie / Logistyka oraz Bezczynni

Timer co 0,5 s odczytuje `VoxelWorldManager.get_workers()`. Uwzględnia
wyłącznie żywych cywilów własnego świata, bez przypisania do flagi:

- `state != IDLE` → **Budowanie / Logistyka**;
- `state == IDLE` → **Bezczynni**.

Zgodnie z przyjętą definicją karta aktywności obejmuje także `DIRECT_MOVE`,
`FLEEING` i `FALLING`. Rycerze są pomijani. Górnik niosący własny urobek
pozostaje na karcie kopalni i nie jest liczony ponownie jako logistyka.

Timer dziedziczy tryb przetwarzania HUD, więc zatrzymuje się podczas pauzy.
Nie wykonuje raycastów ani wyszukiwania A*. Karta Bezczynni jest opcjonalna:
wyłącz `show_idle_task_card` w Inspectorze MainHUD przed uruchomieniem sceny.

## Edytor, sterowanie i zapis

Domyślny `task_world_path` w MainHUD to `../VoxelWorldManager`.
Inny świat można wskazać w Inspectorze albo przez
`hud.configure_task_tracking(world)`. Jawne wiązanie ma pierwszeństwo przed
odroczoną automatyczną inicjalizacją.

Rolka nad paskiem przesuwa karty poziomo, również na granicach paska
pozostając przechwycona przez UI. Nie obraca blueprintu i nie przybliża
kamery. Można również przeciągać suwak poziomy. Karty i kropki nie mają
kolizji ani wpływu na zaznaczanie jednostek w świecie. Pasek jest uwzględniony
w `is_pointer_over_ui()`, także podczas puszczania prostokąta zaznaczenia.
Podstawą układu jest [ScrollContainer](https://docs.godotengine.org/en/stable/classes/class_scrollcontainer.html).

Karty nie są zapisywane. Save/Load odtwarza je z żywych flag i jednostek.
Podobnie jak wcześniej, ręczne przydziały ekip nie trafiają do zapisu:
po wczytaniu kopalnia ma zero kropek do następnego przydziału PPM.

## Próba

1. F5 → Nowa Gra. Karta Bezczynni pokazuje startowych cywilów.
2. Postaw kopalnię, wróć do Zaznacz, wybierz ekipę i kliknij PPM na flagę.
   Na karcie Kopalnia od razu pojawi się odpowiednia liczba żółtych kropek.
3. Przypisz ekipę do drugiej flagi. Kropki przechodzą między kartami.
4. Zleć wolnemu cywilowi rąbanie, budowę albo transport. Po odświeżeniu
   przejdzie z Bezczynni do Budowanie / Logistyka.
5. Usuń lub wyczerp kopalnię. Jej karta znika, stałe karty pozostają.
6. Utwórz więcej flag i przewiń pasek rolką. Kamera pozostaje nieruchoma.
7. Zapisz i wczytaj świat: pasek odbuduje się bez starych identyfikatorów.

![Pasek kart i żółte kropki pracowników](../../output/task-cards.png)

## Weryfikacja

```text
godot --headless --path . --script res://tests/task_cards_test.gd
godot --path . --audio-driver Dummy --script res://tests/task_cards_input_test.gd -- --capture
```

**82 nowe sprawdzenia PASS**: 62 lifecycle/komponent/pauza/zapis oraz 20
rzeczywistych zdarzeń GUI i renderowania. Obejmują 70 kropek bez limitu,
zachowanie istniejących węzłów przy niezmienionej wartości, zmianę ekipy,
śmierć, wyczerpanie, odroczone usuwanie podczas resetu, liczniki cywilów,
filtrowanie obcego świata i rycerzy, timer, bootstrap oraz Save/Load.

**534 sprawdzenia regresji PASS**: UI 77, katalog 208, zapis 108,
znaczniki 62, wejście RTS 33 i wejście flag 46. Łącznie 616 sprawdzeń
w 8 zestawach. Zrzut z rendererem pokazuje 5 kropek kopalni, 1 logistyki
i 2 bezczynnych.
