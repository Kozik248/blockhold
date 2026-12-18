# Grawitacja agentów, spadanie i Kill-Z

`WorkerAI` i `EnemyAI` są ciałami `CharacterBody3D`. Początek każdego węzła oznacza stopy; kapsułka i model pozostają przesunięte lokalnie o `0.85 m`. Ruch jednostki musi przechodzić przez serwer fizyki również wtedy, gdy nie ma aktywnego zadania ani ścieżki. Animacja chodu nadal przesuwa wyłącznie model.

Wspólny silnik ruchu znajduje się w [scripts/ai/agent_locomotion.gd](../../scripts/ai/agent_locomotion.gd). Zmienione maszyny stanów znajdują się w [scripts/ai/worker_ai.gd](../../scripts/ai/worker_ai.gd) i [scripts/ai/enemy_ai.gd](../../scripts/ai/enemy_ai.gd). Sceny `worker.tscn`, `enemy.tscn` i kapsułka startowa w `main.tscn` otrzymują te same ustawienia kolizji; `configure()` ustawia je również u jednostek utworzonych później.

## Ruch i schodki

- `tick_idle()` utrzymuje kontakt z podłożem i integruje grawitację także w stanach pracy, oczekiwania i walki.
- `tick_falling()` zeruje ruch poziomy, zachowując narastającą prędkość pionową.
- `advance_waypoints()` zamienia kierunek do punktu A* na `velocity` i wykonuje `move_and_slide()`. Dojście do końca odcinka wymaga kontaktu fizycznego z podłogą.
- `support_cell()` sprawdza aktualne woksele i rzeczywiste górne powierzchnie boxów kolizji. Stan przebudowy A* nie zastępuje tej informacji.
- `allows_air_transition()` pozwala wykonać tylko istniejący, krótki odcinek między sąsiednimi podporami o dozwolonej wysokości. Jest to mechanizm wejścia na stopień: kontroluje prędkość Y podczas zaplanowanego manewru. Usunięcie podpory albo anulowanie odcinka wyłącza ten wyjątek.

Kapsułka nie porusza się już przez przypisywanie `global_position` w pętli marszu. Jawne ustawienie pozycji pozostaje w spawnie, resecie i odczycie zapisu. Przejścia na stopień nadal korzystają z kolizji kapsułki, więc sufit lub ściana fizycznie zatrzymują ruch.

Gdy inny cywil zajmie magazyn w trakcie rozpoczętego kroku, pracownik może cofnąć wyłącznie już przebyty fragment odcinka. Ten krótki manewr też korzysta z fizyki; nie wraca przez bezpośrednie ustawienie pozycji. W nowym checkpointcie `return_support` przechowuje dawną podporę docelową, dzięki czemu jej usunięcie również przerywa cofanie. Starszy zapis bez tego pola zachowuje możliwość cofnięcia do istniejącej podpory źródłowej.

Agent używa `collision_mask = 3`, czyli warstw podłoża i statycznych bloków. Nie koliduje z luźnym gruzem ani pozostałymi agentami. `floor_snap_length = 0.08` pomaga utrzymać kontakt, a `safe_margin = 0.001` zostawia niewielki margines kolizji. Nowego stanu `FALLING` nie należy dodawać do grupy stanów chodu lub pracy.

## Zachowanie po utracie podparcia

1. Cywil zwalnia zadanie i rezerwacje. Niesiony surowiec wraca jako fizyczny gruz, zachowując swój typ. Rycerz przerywa przechwytywanie lub walkę, a wróg przerywa oblężenie.
2. Stan `FALLING` blokuje planowanie, pracę i ruch w X/Z. Prędkość pionowa narasta pod wpływem grawitacji. Zmiana grafu w trakcie spadania nie rozpoczyna zadania i nie zeruje prędkości Y.
3. Lądowanie usuwa starą trasę. `current_cell` zostaje wyznaczone z faktycznej pozycji stóp i istniejącej geometrii pod nimi. Cywil podejmuje ponownie pracę, rycerz wraca do obrony, a wróg wyznacza nową trasę do Kryształu.
4. Po przekroczeniu `kill_z`, domyślnie `-30.0` w globalnej osi Y, jednostka umiera. Wróg nie pozostawia łupu w pustce. Śmierć cywila aktualizuje populację i może uruchomić istniejące awaryjne przyzwanie przez żywy Kryształ.

Sprawdzanie wolnego miejsca na przyzwanie uwzględnia zarówno fizyczny `DebrisBlock`, jak i lekki `StoredResource` w magazynie. Zapełnione magazyny nie przerywają przez błędne rzutowanie procedury ratowania populacji; Kryształ nadal szuka prawidłowego, niezajętego pola.

## Dlaczego `current_cell` oznacza podporę

Komórka A* opisuje blok pod stopami, a nie komórkę tułowia. Na zwykłym bloku Y=5 stopy są na Y=6; na płytce magazynu Y=5 stopy są na Y=5.15. Schody mają osobne niskie i wysokie stopnie. Dlatego sam wzór `floor(position.y) - 1` nie wystarcza dla wszystkich modeli.

Odzyskiwanie pozycji używa lokalnych współrzędnych świata oraz powierzchni prawdziwego bloku. Nie wybiera odległego punktu A* po drugiej stronie ściany i nie teleportuje postaci na wcześniejsze piętro. Podczas spadania ostatnia prawidłowa komórka pozostaje identyfikatorem checkpointu; nie jest potwierdzeniem podparcia.

Przy asynchronicznej przebudowie chunka kolider może przez krótki czas reprezentować wcześniejszą rewizję. Samo `is_on_floor()` nie wystarcza wówczas do zakończenia spadania: odtworzona podpora musi nadal istnieć w aktualnych wokselach i geometrii. Również tymczasowo niedostępny graf A* nie jest dowodem, że zniknęła fizyczna podłoga.

## Kolizje i API Godota

`velocity` ma jednostkę metrów na sekundę. `move_and_slide()` sam wykorzystuje krok fizyki; nie należy mnożyć całej prędkości przez `delta`. `is_on_floor()` opisuje wynik ostatniego wywołania ruchu, więc świeżo utworzony agent potrzebuje pierwszego kroku kontaktu z podłożem. [Dokumentacja CharacterBody3D](https://docs.godotengine.org/en/stable/classes/class_characterbody3d.html).

Grawitacja jest integrowana w czasie, a sprawdzanie przejścia kapsułki może korzystać z `test_move()`. Ta metoda sprawdza kolizję dla podanej transformacji bez przesuwania węzła. [Dokumentacja PhysicsBody3D](https://docs.godotengine.org/en/stable/classes/class_physicsbody3d.html).

Domyślna siła wynosi `9.8 m/s²`, a kierunek to `(0, -1, 0)`. Parametry są dostępne w **Project Settings → Physics → 3D → Default Gravity / Default Gravity Vector**. [Dokumentacja ProjectSettings](https://docs.godotengine.org/en/stable/classes/class_projectsettings.html#class-projectsettings-property-physics-3d-default-gravity).

## Próba ręczna

1. Uruchom `scenes/main.tscn` klawiszem **F6**. **3** wybiera wcześniejszy demonstrator schodków; sprawdź marsz na wyższy i niższy podest. Zwykła zmiana piętra o jedną kratkę nie może anulować rozkazu.
2. Włącz wyspę przez **8** lub **Nowa Gra**. Zbuduj pojedynczy wysoki słup z podestem. Schody dostępu postaw oddzielnie od niego, z krótkim łącznikiem wyłącznie przy szczycie: schody i ich podpory nie mogą dotykać boków słupa na niższych piętrach.
3. Cywila możesz skierować na podest przez zlecenie **Mine → LPM** na sąsiednim klocku; miejsce pracy powinno być osiągalne wyłącznie z tego podestu. Poczekaj, aż pracownik rzeczywiście stanie na słupie.
4. Najpierw usuń górny łącznik przez **Shift+LPM**, pozostawiając podstawę słupa. Pracownik pozostaje podparty, ale schody nie mogą już podtrzymać go poziomo. Następnie usuń klocek u podstawy słupa. BFS odłączy jego górną część, a jednostka powinna przerwać czynność, upuścić ładunek i spadać pionowo.
5. Pozostaw niższą półkę pod miejscem próby. Po wylądowaniu obserwuj nową komórkę w **Remote → WorkerAI → current_cell**. Agent powinien odtąd wykonywać zadania z tego piętra.
6. Powtórz próbę na balkonie nad pustką, bez półki ani naturalnego terenu pod spadającą kapsułką. Po zejściu poniżej Y=-30 kapsułka znika. Usuń w ten sposób wszystkich cywilów; żywy Kryształ powinien po czasie awaryjnym przywołać nowego.
7. Wykonaj zapis podczas spadania, wczytaj go i wznów symulację. Postać powinna kontynuować spadanie, zamiast wrócić na zniszczony blok.

BFS sprawdza sześć kierunków. Samo wykopanie podstawy nie zawali słupa, jeśli nadal łączy się on ze stabilnymi schodami, mostem lub sąsiednią ścianą. Do powtarzalnej próby bez budowania dostępu służy opisany niżej test automatyczny: inicjalizuje pracownika bezpośrednio na gotowym słupie.

W wariantach płaskich istnieje techniczne podłoże pod mapą. Próbę Kill-Z wykonuj na latającej wyspie, która nie posiada tej podłogi.

## Zapis i odczyt

Jednostki zapisują dodatkowo `falling: bool` oraz `velocity: Vector3`. Walidator akceptuje również wcześniejsze zapisy bez tych pól. Odczyt nie odtwarza aktywnych zadań, zachowuje jednak fizyczną pozycję i prędkość spadającej kapsułki. Niesiony materiał znaleziony u jednostki odtworzonej w stanie `FALLING` zostaje upuszczony przy pierwszym kroku fizyki.

## Test automatyczny

Nowy zestaw [tests/agent_gravity_test.gd](../../tests/agent_gravity_test.gd) przechodzi **213 sprawdzeń** z rzeczywistymi klatkami fizyki Jolta. Testuje przerwanie pracy po BFS, zrzut ładunku, lądowanie niżej, schodki, Kill-Z, ratunek populacji, aktualizacje chunków w tle oraz zapis w trakcie spadania. Pierwsza próba umieszcza skonfigurowaną kapsułkę na podporze `(5, 6, 5)`, usuwa podstawę `(5, 1, 5)` i sprawdza lądowanie na `(5, 0, 5)`. Nie ma dodatkowego mostu ani schodów, które mogłyby podtrzymać słup. Uruchomienie z terminala edytora:

```text
godot --headless --path . --script res://tests/agent_gravity_test.gd
```

Zaktualizowany [tests/navigation_poc_test.gd](../../tests/navigation_poc_test.gd) zachowuje testy topologii grafu, a ruch sprawdza teraz za pomocą gotowej kapsułki, koliderów świata i prawdziwych ticków. Przechodzi **253 sprawdzenia**, w tym marsz po kolejnych piętrach w obróconym i przesuniętym świecie, zmianę rozkazu w trakcie kroku i natychmiastowe przerwanie trasy po usunięciu przyszłej podpory.

```text
godot --headless --path . --script res://tests/navigation_poc_test.gd
```

Końcowa walidacja tego etapu: **952 sprawdzenia PASS w 10 zestawach** — grawitacja 213, nawigacja 253, walka 132, odpytywanie AI 77, zmiana trasy przy magazynie 39, zapis jednostek 34, Save/Load 108, odzyskiwanie zapisu 29, Kuźnia 40 i populacja 27. Import projektu nie wykazał błędów parsowania ani skryptów.
