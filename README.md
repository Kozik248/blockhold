# Blockhold: duże latające wyspy, logistyka i obrona

**Plan pełnej gry:** [PLAN_CASTLE_STORY.md](docs/project/PLAN_CASTLE_STORY.md) opisuje różnice względem Castle Story, kolejność etapów i warunki odbioru. Audyt historyczny z 11.10.2026 obejmował 68 z 70 zestawów: 64 PASS i 4 FAIL; [raport audytu](output/audit-2026-10-11.json). Aktualna realizacja BH-000 i walidacja większego świata są opisane w sekcji 12 planu. [Uruchamianie regresji](docs/testing/REGRESSION.md), [rejestr zgodności BH-001](docs/reference/REFERENCE_REGISTER.md).

**Lokalna wersja Windows:** [Blockhold.exe](output/builds/windows/reset34-windows642-current-v1/game/Blockhold.exe) i [ZIP](output/builds/windows/reset34-windows642-current-v1/reset34-windows642-current-v1.zip). Wydanie0.1.0-dev obejmuje wymianę map z ziarna i układu oraz bezpieczną edycję bibliotek projektów. Pakiet przeszedł84CPU/91GPU, ma sprawdzone informacje o zmianach i pochodzeniu audio; [zakres](docs/project/WINDOWS_RELEASE_EXPORT.md), [raport](output/reset34-windows642-release-acceptance.json). Historyczna pełna628/441 ma440PASS i1FAIL naturalnego przezbrojenia; diagnoza trwa. Cały plan pozostaje otwarty.

Projekt zweryfikowano w lokalnym Godot 4.7.2 z Jolt. Konfiguracja nowej sceny używa API tej wersji. Wystarcza zwykły edytor; wersja .NET nie jest wymagana.

**Minimapa:** obok panelu informacji pokazuje teren, jednostki i kryształ.
LPM przesuwa kamerę bez zmiany zoomu i zaznaczenia.
[Obsługa i zakres](docs/ui/WORLD_MINIMAP.md).

**Dźwięk i muzyka:** ustawienia mają oddzielne poziomy główny, efektów świata
oraz muzyki. Autorski soundtrack reaguje na menu, budowę, aktywną falę i wynik;
muzyka ścisza się podczas pauzy. Zastosuj zachowuje preferencje dla kolejnych sesji.
[Ustawienia audio](docs/ui/AUDIO_SETTINGS.md), [muzyka i zakres](docs/ui/MUSIC_DIRECTOR.md).

**Stojaki i sprzęt:** LPM na własnym stojaku pokazuje wymagania i dostarczone
przedmioty. Pusty, niezarezerwowany stojak pozwala wybrać dostępny zestaw z katalogu;
PPM z zaznaczoną jednostką zachowuje przezbrojenie. Własne zestawy pokazują faktycznie
posiadane sloty. Domyślny katalog nadal zawiera rycerza z mieczem.
[Inspektor](docs/ui/RACK_LOADOUT_INSPECTOR.md), [modele slotów](docs/economy/EQUIPMENT_SLOT_VISUALS.md).

**Sandbox / Invasion:** menu pozwala wybrać spokojną budowę albo obronę kryształu.
Sandbox blokuje przeciwników; Invasion daje 5 minut przygotowania i trzy fale
po 2, 4 i 6 wrogów, z przerwami po 60 sekund. Wszystkie fale trzeba rozstrzygnąć,
aby zobaczyć zwycięstwo i statystyki. HUD pokazuje fazę i czas partii; zapis
zachowuje wrogów, postęp fal i wynik, a restart zachowuje tryb.
[Reguły i zapis sesji](docs/system/GAME_SESSION.md), [fale i wynik](docs/combat/WAVE_DIRECTOR.md).

**Trwałe zlecenia:** odczyt zachowuje ręczne ścinanie, produkcję, przyzwanie
i rozbiórkę, wraz z celem i częściowym czasem pracy. Składniki i ładunki zachowują
swoje ID; intencja rezerwuje je na nowo bez dawnego właściciela.
[Format i próby z fizyką](docs/ai/TASK_INTENTS.md).

**Sterowanie wybraną ekipą:** Stop, obrona punktu, atak PPM na wroga,
atakowanie w drodze, uzbrojenie wybranych cywilów i Do pracy z odłożeniem
mieczy. Rozkazy i pełny cel ruchu przetrwają zapis.
[Panel, reguły i akceptacja](docs/ai/UNIT_ORDERS.md).
Grupa zajmuje różne dostępne miejsca przy celu; ruch i rozkazy punktowe
czekają na przebudowę nawigacji i samodzielnie się wznawiają. Oczekiwanie
oraz indywidualne cele przechodzą zapis. [Przejścia i zakres](docs/ai/GROUP_MOVEMENT.md).
Pracownicy zachowują odstępy, szukają obejścia i omijają zajęte miejsca pracy.
Bezczynny cywil może ustąpić, a rozkaz Stop pozostaje wiążący.
[Próby mijania, schodów i transportu](docs/ai/WORKER_TRAFFIC.md).
Cywile/Rycerze zaznaczają własną klasę; Ctrl + 1–9 zapisuje grupy,
1–9 je wywołuje, Shift dodaje. Grupy przechodzą zapis po ID.
[Przyciski i skróty](docs/ui/SELECTION_GROUPS.md).

**Ścinanie obszaru:** Kop / Ścinaj → Alt + przeciągnij LPM zleca obecne drzewa
z prostokąta. Zlecenia drzew dają pauzę, wznowienie i usunięcie; cele przechodzą
zapis. [Gest, bilans i zakres M3](docs/world/CHOP_AREA.md).

**Trwałe strefy pracy:** Kop/Ścinaj → Trwała strefa → Drzewa lub Luźne surowce,
następnie Alt+przeciągnij LPM. Przydziel ekipę PPM na flagę. Karty mają pauzę,
limit i Edytuj; kopalnie filtrują bloki, zbieranie filtruje jedenaście rodzajów towarów.
Ścinanie i zbieranie pozostają także po wyczerpaniu obecnych celów. Zapis
zachowuje obszary i ustawienia; po odczycie przydziel ekipę ponownie.
Przeliczanie przejść zachowuje żywy przydział, rezerwację i niesiony materiał,
a praca wznawia się automatycznie. [Reguły i dowody](docs/ai/TASK_MARKERS.md).

**Pomoc pierwszej partii:** poradnik obok katalogu prowadzi od surowców do
obrony. Jego tytuł zwija podpowiedzi. Zaznaczenie jednostki pokazuje powód
oczekiwania i sposób powrotu do pracy; różne stany grupy są też w podpowiedzi
po najechaniu. Cele zalicza rzeczywista praca; zapis zachowuje cele, krok i
zamknięcie poradnika. Magazyn wymaga deski z Pnia Cieśli; flaga kopania wymaga
przydzielenia cywila. [Zakres i walidacja BH-006](docs/ui/FIRST_GAME_HELP.md).

**Katalog gospodarki:** jedenaście zasobów i siedem przepisów są zdefiniowane
osobno od wokseli. Zapis zachowuje zarówno rodzaj przedmiotu, jak i ID konkretnej
sztuki; starsze zapisy przyjmują metadane bez zmiany kosztów i zasobów.
[Format i migracja BH-007](docs/economy/ECONOMY_CATALOG.md).

**Włókna i Krosno:** nowe światy zawierają rośliny dające dwie fizyczne sztuki włókien. Krosno za dwie deski produkuje linę lub tkaninę: 10 włókien i 10 jednostek pracy na produkt. Zapis zachowuje rośliny, towary i postęp. [Obsługa, pochodzenie i testy](docs/economy/FIBER_PRODUCTION.md).

**Warsztat:** fizycznie produkuje łuk, kołczan i czapkę osobno lub jako trzy zlecenia zestawu. Zapis zachowuje postęp i ID; Krosno może dostarczyć półprodukty przez normalne zależności. [Obsługa i ograniczenia](docs/economy/WORKBENCH_PRODUCTION.md).

**Wyposażenie:** osobna definicja rycerza oraz ID miecza zachowywane w dostawie,
stojaku, uzbrojeniu, powrocie do pracy i po śmierci. Stare zapisy otrzymują ID
sprzętu przy odczycie. [Reguły i migracja](docs/economy/EQUIPMENT_IDENTITY.md).

**Kolejka produkcji:** wybierz 1–20 partii i kliknij stanowisko. Przycisk Kolejka
pozwala wstrzymać, wznowić lub usunąć konkretną partię z zachowaniem/zwrotem
materiałów. [Sterowanie i zapis](docs/economy/PRODUCTION_QUEUE.md).
Ten sam selektor uruchamia produkcję ciągłą lub do zapasu 1–100. Zakładka
Automatyzacja pozwala zarządzać polityką; zapis zachowuje tryb, cel i postęp.
Podpowiedzi wierszy wyjaśniają braki, pauzę i zapas pokryty zamówieniem.

**Magazyny:** boczny przycisk otwiera wybór palety, rodzaju surowca i limitu
dostaw 1–4. Zmiana reguły zachowuje obecne towary i przekierowuje kuriera.
Panel pokazuje zawartość stosu osobno od obowiązujących zasad nowych dostaw.
[Zasady i odczyt](docs/economy/STOCKPILE_FILTERS.md).

**Monumentalne płaskowyże**: świat ma teraz **128×64×128**, czyli **1 048 576 komórek**, i 256 regionów chunków 16³. Powierzchnia szumu jest zaokrąglana do poziomów co 4 bloki, tworząc szerokie tarasy i strome klify; spód wyspy nadal zwęża się ku dołowi. Początkowe chunki są przygotowywane w tle z paskiem postępu i bezpiecznym wstrzymaniem agentów do gotowości kolizji. Zwiększono liczebność drzew i złóż, zakres kamery oraz cieni. Stare zapisy 64×48×64 są migrowane bez przesuwania encji. **415 nowych sprawdzeń PASS**, regresje oraz render GPU. Matematyka, parametry i pomiary: [MONUMENTAL_ISLANDS.md](docs/world/MONUMENTAL_ISLANDS.md). [Podgląd](output/monumental-island-overview.png).

**Cztery kierunki i rozbiórka**: R/rolka obraca budowany prefab przez 0°, 90°, 180° i 270°. Przycisk **Rozbierz** w bocznym panelu zleca cywilowi dwie sekundy pracy przy całej ukończonej konstrukcji, podświetla ją na czerwono i zwraca zapłacone materiały dokładnie raz. Naturalny teren i blueprinty są wykluczone. Usunięcie podpory uruchamia istniejący BFS i zawalenie, a token celu chroni zastępcze budynki. **168 nowych sprawdzeń + 3135 regresji PASS**. Instrukcja, API i próba: [DECONSTRUCTION.md](docs/economy/DECONSTRUCTION.md). [Podgląd](output/deconstruction.png).

**Budowanie liniowe**: przytrzymaj LPM, przeciągnij i puść, aby zlecić linię blueprintów. Prefaby uwzględniają obrys i obrót, niebieskie/czerwone podglądy pokazują wspólną walidację, a konstrukcje przekazują podparcie boczne przez zakorzeniony łańcuch. Pracownicy budują most od gotowego przęsła. Pauza, utrata fokusu i puszczenie nad UI anulują gest. **1868 sprawdzeń PASS, w tym 89 na rzeczywistym GPU oraz autonomiczna budowa czterech przęseł.** Kod i próba w edytorze: [LINE_BUILDING.md](docs/world/LINE_BUILDING.md). Podglądy: [przeciąganie](output/line-build-preview.png), [most](output/line-build-bridge.png).

**Ikony modeli w katalogu budowy**: osobny `BlockIconStudio` renderuje prefaby w przezroczystym SubViewport 256×256 z kamerą izometryczną i cieniami. HUD pobiera tekstury asynchronicznie, buforuje je i odrzuca przypisania do zamkniętych kategorii. Nazwy, koszty i receptury są w tooltipach. **728 sprawdzeń PASS, w tym 189 z rzeczywistym GPU**. Kod, ustawienia i próba w edytorze: [BLOCK_ICONS.md](docs/ui/BLOCK_ICONS.md). Podglądy: [funkcjonalne](output/block-icons-functional.png), [kamień](output/block-icons-stone.png).

**Boczny katalog budowy**: po lewej wybierz Kamień, Drewno lub Funkcje, a następnie klocek z przewijanej siatki podkategorii. Na dole są Zaznacz, Mine, Quarry, Craft i Summon. Kategorie i sekcje edytujesz w prefabach; UI i instrukcja: [BUILD_MENU.md](docs/ui/BUILD_MENU.md).

**Karty zadań i żółte kropki**: nad narzędziami jest przewijany poziomo pasek. Każda kopalnia ma kartę z aktualizowaną przez sygnały liczbą przypisanych cywilów. Stałe karty Budowanie / Logistyka i Bezczynni odświeżają się co 0,5 s. Karty usuniętych/wyczerpanych flag znikają, a Save/Load odtwarza pasek ze świata. Rolka przewija karty bez poruszania kamerą. **82 nowe sprawdzenia + 534 sprawdzenia regresji PASS**. Instrukcja: [TASK_CARDS.md](docs/ui/TASK_CARDS.md). [Podgląd](output/task-cards.png).

**Flagi zadań**: Quarry tworzy trwałą, przesuwaną kopalnię z flagą na środku górnej powierzchni i napisem „Górnicy: N”. Zaznacz ekipę i kliknij PPM na flagę, aby ją przydzielić — liczba górników jest nieograniczona. LPM otwiera panel rozmiaru lub przeciąga flagę. Górnicy kopią od góry, odnoszą własny urobek i wracają po następny cel; pozostali cywile realizują logistykę i rzemiosło. Nowy Save/Load zachowuje strefy oraz ręczne ekipy; bieżące ścieżki i rezerwacje odtwarzają się. Instrukcja i wyjątek startu bez magazynu: [TASK_MARKERS.md](docs/ai/TASK_MARKERS.md).

**Naturalne schody kamieniołomu**: nowe Quarry zachowuje spiralę stopni i pełne kolumny pod nimi. Minimum wynosi 3×3, a głębokość jest ograniczona do obwodu `2*(X+Z)-4` (8 warstw dla 3×3). Chronione bloki nie blokują iteratora ani zakończenia zadania; Mine nadal obsługuje pojedynczy klocek. **100 nowych sprawdzeń PASS + 2070 regresji PASS**, w tym autonomiczny wykop i fizyczne wyjście pracownika na powierzchnię. Matematyka i przykład: [TASK_MARKERS.md](docs/ai/TASK_MARKERS.md). [Podgląd](output/quarry-spiral.png).

**Audio przestrzenne**: Autoload `AudioManager` ma 32 odtwarzacze 3D, losowanie tonu 0.9–1.1, limit zawalenia 3/50 ms oraz limit łączny 8/50 ms. Kopanie/rąbanie brzmią w rytmie Tweenu pracy, budowanie po zatwierdzeniu, a zawalenie przy uwolnieniu gruzu. Szyny WorldSFX/Master mają limitery, pauza zatrzymuje głosy, a odczyt czyści stare efekty. Cztery placeholdery PCM powstają przy starcie; własne mono `.ogg/.wav` można przypisać w `audio_manager.tscn`. Instrukcja i test rzeczywistego miksu/panoramy: [SPATIAL_AUDIO.md](docs/ui/SPATIAL_AUDIO.md).

**Sterowanie RTS**: domyślne Zaznacz wybiera jednostkę kliknięciem lub grupę zielonym prostokątem. Żółte pierścienie pokazują własnych zaznaczonych cywilów i rycerzy. PPM wydaje DIRECT_MOVE, zwalnia zadanie i flagę, upuszcza ładunek oraz korzysta z istniejącego fizycznego ruchu A*. Jawne Kop / Ścinaj zachowuje wydobycie i drzewa. **105 nowych sprawdzeń PASS + 1172 regresje PASS**, w tym rzeczywiste zdarzenia myszy. Instrukcja: [RTS_SELECTION.md](docs/ui/RTS_SELECTION.md). [Podgląd](output/rts-selection.png).

**Identyfikatory bloków mają typ `BlockCatalog.BlockType`**. Generator, budowanie, nawigacja i logistyka używają nazw enuma; niejawne przekazanie `int` do enumowego API jest błędem kompilacji. Wartości ID i bajty istniejących zapisów pozostają zgodne, również dla własnych prefabów. Mapa ID, receptury surowców i zmienione API: [BLOCK_TYPES.md](docs/world/BLOCK_TYPES.md).

**Agenci podlegają grawitacji**: marsz, oczekiwanie, praca i walka używają `CharacterBody3D.move_and_slide()`. Utrata podpory przerywa zadanie i upuszcza ładunek; stan `FALLING` blokuje ruch poziomy. Po lądowaniu jednostka odzyskuje komórkę z rzeczywistej geometrii, a zejście poniżej Y=-30 powoduje śmierć i aktualizuje populację. Zapis zachowuje spadanie oraz prędkość. Kod i próba ze zniszczeniem słupa: [AGENT_GRAVITY.md](docs/project/AGENT_GRAVITY.md).

**Bloki są teraz edytowalnymi scenami `.tscn`**: katalog pobiera ich nazwy, koszty, obrysy, modele i receptury z `BlockDefinition`, a nowe sceny dodane do `BlockRegistry → Block Scenes` automatycznie pojawiają się w menu. Podgląd używa sceny źródłowej, konstrukcje zachowują greedy meshing lub grupowane powierzchnie chunków, a budynki funkcyjne własne węzły i kolizje. Instrukcja edycji Kuźni i dodania pierwszego prefabu: [PREFAB_BLOCKS.md](docs/world/PREFAB_BLOCKS.md). [Podgląd](output/prefab-preview.png).

Nowy etap optymalizacji dodaje **pulę 300 ciał gruzu**, najwyżej **8 aktywacji na krok fizyki**, lekkie modele zapasu z jednym koliderem na stos oraz **aktualizacje nawigacji w porcjach**. Chunki wyspy wymieniają kształty bezpośrednio przez `PhysicsServer3D`, pomijając węzły kolizji i ponowne wgrywanie identycznej geometrii. Osobny greedy pass łączy kolizje różnych materiałów. Pula zachowuje oczekujące dropy także w zapisie. **RID nie usuwa kosztu budowania BVH Jolta**. Kod, konkretne pomiary i instrukcja: [EXTREME_OPTIMIZATION.md](docs/testing/EXTREME_OPTIMIZATION.md).

Walidacja etapu puli/RID/nawigacji: **2100 sprawdzeń PASS w 26 zestawach**, dodatkowo **54 renderowane PASS**. Izolowane pomiary: alokacja 120 ciał **10,07 ms → zgłoszenie dropów + pierwsze 8 aktywacji 1,10 ms**; 2048 edycji grafu **52,95 ms → porcje do 2,34 ms** w zmierzonym przebiegu. Wgrywanie geometrii również ma limit jednego wyniku na krok fizyki, niezależnie od V-Sync. Duże fale mają opóźnienie aktywacji/ukończenia grafu, opisane w instrukcji.

Nowy **panel ustawień grafiki** jest dostępny przez **F5 → Ustawienia** oraz **ESC → Ustawienia**. Obsługuje tryby ekranu, rozdzielczość okna, V-Sync, TAA/MSAA, jakość cieni, SSAO i mgłę. **Zastosuj** zapisuje preferencje w `user://settings.cfg`; **Powrót** odrzuca szkic. Opcje otwarte z pauzy utrzymują zatrzymanie świata, a restart i regeneracja wyspy zachowują wybór efektów. Walidacja: **189 sprawdzeń headless i 128 renderowanych PASS**. Pełny kod, drzewo sceny i instrukcja: [GRAPHICS_SETTINGS.md](docs/ui/GRAPHICS_SETTINGS.md). [Podgląd panelu](output/settings-advanced.png).

Aktualizacje chunków 16³ i pełny BFS podczas rozgrywki korzystają teraz z **WorkerThreadPool**. Wątki liczą wyłącznie tablice; main thread wgrywa najwyżej jeden gotowy mesh/kolider na klatkę. Rewizje chronią przed starymi wynikami, a fizyczny gruz czeka na wymianę koliderów. AI rozkłada skany i cykliczne replany na 12 faz, Jolt usypia nieruchome surowce, a nadrabianie fizyki jest ograniczone do 3 kroków na klatkę. Walidacja: **2045 sprawdzeń PASS w 18 zestawach i 92 renderowane**. Obsługa pojedynczego usunięcia na testowej wyspie: **50,2 → 0,58 ms** skryptu świata na main thread. Kod, ustawienia, zakres pomiaru i pozostałe koszty: [PERFORMANCE_AND_THREADS.md](docs/testing/PERFORMANCE_AND_THREADS.md).

Aktualizacja początku gry dodaje **rudę powierzchniową**: domyślnie 3% kolumn ziemi otrzymuje dwublokowe, wystające złoże ID3. W Inspectorze `VoxelWorldManager → Surface Ore Probability` można zmienić szansę; 0 wyłącza tylko złoża powierzchniowe. Żyły głębinowe pozostają. Drzewa omijają rudę, a baza wymaga czystego pola 3×3 ziemi. **F5 → Nowa Gra** lub **Home** tworzy nowy teren; istniejący zapis zachowuje swój zapisany układ wokseli.

Najnowszy etap dodaje **zapis i odczyt świata z kompresją ZSTD**: woksele, projekty, jednostki i ich ładunki, drzewa, fizyczny gruz, stosy magazynowe, miecze w zbrojowniach oraz zegary bazy. **ESC → Save / Load** obsługuje pauzę, a menu główne wczytuje sprawdzony zapis przed startem generatora. Kolejka zadań powstaje ponownie ze świata; składniki niedokończonych receptur zostają zachowane. Walidacja: **1028 sprawdzeń PASS w 12 zestawach** i 33 renderowane. Testowa wyspa po dodaniu rudy powierzchniowej: **593 228 → 13 619 bajtów**. Architektura, API i instrukcja: [SAVE_LOAD.md](docs/system/SAVE_LOAD.md). [Podgląd pauzy](output/save-load-pause.png).

Poprzedni etap wprowadza **magazyny do 4 sztuk jednego typu na płytkę**. Surowce tworzą wycentrowany stos, zamrożony w Jolt; po pobraniu pozostałe sztuki zsuwają się bez luk. Pracownicy wybierają właściwą wolną paletę i zmieniają cel, gdy inny cywil zajmie ostatni slot. Dopiero ostatnia sztuka odblokowuje nawigację i resetuje typ. Walidacja: **2633 sprawdzenia PASS w 24 zestawach**, dodatkowo 22 renderowane. Instrukcja i pełne API: [WAREHOUSE_STACKS.md](docs/economy/WAREHOUSE_STACKS.md). [Podgląd pięciu typów stosów](output/warehouse-stacks.png).

Poprzedni etap pozwala budować **nawisy i mosty z Dużego Klocka 2×1×1**. Wystarcza jedna podparta dolna komórka, a pracownik podchodzi do dostępnego podpartego końca. Planowanie, finalizacja i usuwanie projektów stosują tę samą regułę ANY; fizyczny BFS zachowuje połączenia poziome. Walidacja: **1380 sprawdzeń PASS w 9 zestawach**. Kod i próba w edytorze: [OVERHANGS_AND_BRIDGES.md](docs/world/OVERHANGS_AND_BRIDGES.md).

Poprzedni etap zmienia start na **4 cywilów i 0 darmowych surowców** oraz dodaje **automatyczną produkcję brakujących desek i mieczy**. Projekty współdzielą partie, a rejestr gotowych stacji reaguje na budowę i zniszczenie. Walidacja: **1661 sprawdzeń PASS w 21 zestawach**. Instrukcja, API i test całej gospodarki z czterema agentami: [BALANCE_AND_AUTO_CRAFTING.md](docs/economy/BALANCE_AND_AUTO_CRAFTING.md).

Poprzedni etap powiększa wyspę do **64×48×64** i dodaje **SSAO, ACES, miękkie cienie, proceduralne niebo oraz mgłę pod wyspą**. Globalna siatka ma 196 608 bajtów; geometria i kolidery są podzielone na chunki 16³, odświeżane lokalnie. **2517 sprawdzeń PASS w 17 zestawach** oraz 50 sprawdzeń renderowanych. Pełne źródła, parametry i rzeczywiste pomiary: [BIG_WORLD_ART_PASS.md](docs/world/BIG_WORLD_ART_PASS.md). Podglądy: [wyspa](output/large-island-overview.png), [baza](output/large-island-detail.png), [mgła pod wyspą](output/art-underside.png).

Poprzedni etap dodaje **menu główne, pauzę pod ESC i ekran porażki po zniszczeniu Kryształu**. F5 uruchamia tytuł; **Nowa Gra** ładuje wyspę. **Wznów** kontynuuje symulację, **Spróbuj Ponownie** odtwarza cały świat, a **Menu Główne** bezpiecznie usuwa pauzę przed zmianą sceny. Pełne źródła, architektura i instrukcja edytora: [GAME_FLOW.md](docs/system/GAME_FLOW.md). Walidacja: **793 sprawdzenia PASS w 10 zestawach** oraz 45 sprawdzeń renderowanego zestawu Forward+/D3D12. Podglądy: [tytuł](output/flow-title.png), [pauza](output/flow-pause.png), [porażka](output/flow-defeat.png).

Poprzedni etap dodaje **kurz i odłamki przy niszczeniu, błysk ukończonej budowy, animację chodu i pracy oraz błysk trafienia**. Efekty działają również u przywołanych cywilów. Instrukcja, parametry i podglądy: [VISUAL_FEEDBACK.md](docs/ui/VISUAL_FEEDBACK.md). Walidacja etapu: **1109 sprawdzeń PASS w 11 zestawach** oraz 51 sprawdzeń renderowanego zestawu Forward+/D3D12.

**Przywoływanie pracowników i zabezpieczenie gospodarki**: narzędzie **Przyzwij Pracownika / Summon → LPM na Kryształ** zamawia nowego cywila za 1 rudę i 3 sekundy pracy. Jednostka od razu korzysta ze wspólnej kolejki. Przy zerowej liczbie cywilów żywy Kryształ po 15 sekundach przywołuje jednego bez kosztu. Instrukcja i API: [POPULATION_SYSTEM.md](docs/ai/POPULATION_SYSTEM.md).

Walidacja etapu populacji: **3170 sprawdzeń PASS w 29 zestawach**. Test z fizyką Jolt potwierdził wydobycie i dostawę rudy, przyzwanie, wspólną pracę dwóch cywilów oraz uratowanie gospodarki po ich śmierci. Renderowany test potwierdził przycisk Summon, bezpośredni LPM na Kryształ i komunikat awaryjny: [dwóch cywilów](output/population-paid.png), [awaryjne przyzwanie](output/population-emergency.png).

Walidacja etapu Kuźni: **2998 sprawdzeń PASS w 25 zestawach**. Test z rzeczywistą fizyką Jolt obejmuje całą drogę od luźnych kamieni, drzewa i rudy do wyposażonego rycerza. Renderowany test Forward+/D3D12 potwierdził przycisk Order Craft, LPM na Kuźnię i przezbrojenie klawiszem F. Podglądy: [dostarczony miecz](output/forge-ready.png), [rycerz](output/forge-knight.png).

**Kuźnia i zaopatrzenie zbrojowni**: 1 ruda + 1 deska → 1 fizyczny miecz po dwóch sekundach pracy. Kuźnia kosztuje dwa kamienie; pracownik rezerwuje komplet i dostarcza składniki osobnymi kursami. Pusty stojak zamawia transport miecza przez SUPPLY_RACK, a przezbrojenie zużywa jeden dostarczony miecz. Instrukcja, API i wyjątki: [FORGE_AND_EQUIPMENT.md](docs/economy/FORGE_AND_EQUIPMENT.md). Produkcję desek nadal obsługuje [Pień Cieśli](docs/economy/CRAFTING_SYSTEM.md).

**F5 → Nowa Gra** uruchamia scenariusz **8**: proceduralną wyspę z ziemią, skałą, rudą, drzewami i bazą. Startują czterej cywile bez gotowych surowców. Cykl startowy: **wydobycie kamienia + ścięcie drzewa → Pień Cieśli → projekty magazynu/schodów → automatyczne deski → budowa → Kuźnia + ruda → stojak → automatyczny miecz i dostawa → F**. BUILD i CRAFT_PLANKS preferują pasujący zapas magazynu, a następnie korzystają z dostępnych luźnych surowców. CRAFT_SWORD wymaga zapasu `stored=true`, dostarczanego przez HAUL. **Home** losuje nową wyspę; stały `island_seed` pozwala powtórzyć mapę. Generator opisuje [FLOATING_ISLANDS.md](docs/world/FLOATING_ISLANDS.md), a zależności produkcji [BALANCE_AND_AUTO_CRAFTING.md](docs/economy/BALANCE_AND_AUTO_CRAFTING.md).

Poprzedni scenariusz **7** zachowuje płaski teren o pięciu warstwach, trzy kamienie i jedną kłodę do uruchomienia produkcji. Dolny pasek wybiera Mine / Quarry / Build / Order Craft / Summon; LPM wykonuje wybrane narzędzie. W Build **R lub rolka** obraca projekt. Magazyn działa dopiero po zbudowaniu. Jest płytką wysokości 15 cm: pustą można przejść, a fizyczny zapas blokuje jej pole w A*. Pobieranie ostatniego zasobu natychmiast otwiera przejście; patrz [FLAT_STOCKPILES.md](docs/economy/FLAT_STOCKPILES.md). Architektura narzędzi: [BUILD_TOOLS.md](docs/world/BUILD_TOOLS.md).

Walidacja poprzedniego etapu Pnia Cieśli: **2591 sprawdzeń PASS w 21 zestawach** w Godot 4.7.2 z Jolt, bez błędów skryptów. Renderowany test Forward+/D3D12 sprawdził rzeczywisty LPM i cały cykl: pień z kamienia → CHOP → CRAFT → magazyn za deskę → HAUL. Końcowy zapas: 2 kamienie, 2 kłody, 1 deska. Podglądy: [produkcja](output/crafting-island.png), [magazyn](output/crafting-island-stockpile.png). Historyczna walidacja etapu wysp obejmowała 2225 sprawdzeń w 19 zestawach.

Poprzedni etap, **Filar 5: zbrojownia, rycerz i walka wręcz**, jest dostępny pod **6** z zamkniętym murem i zbrojownią. Również ten stojak zaczyna pusty: **PPM na stojak lub F** przezbraja dopiero po dostawie miecza. Pusty zgłasza „Brak mieczy w zbrojowni!”. Pełne źródła, reguły pojedynku i instrukcja: [COMBAT_SYSTEM.md](docs/combat/COMBAT_SYSTEM.md). **5** wybiera wcześniejszy demonstrator [oblężenia i paniki](docs/combat/THREAT_SYSTEM.md). P zatrzymuje kolejne spawny, K usuwa aktualnych wrogów bez łupu, Home resetuje próbę.

Historyczna walidacja etapu narzędzi: **1726 sprawdzeń PASS w 13 zestawach** (841 nowych, 812 dotychczasowych, 73 kamery); szczegóły w [BUILD_TOOLS.md](docs/world/BUILD_TOOLS.md).

Walidacja poprzedniego etapu: **812 sprawdzeń PASS** w Godot 4.7.2 z Jolt (701 wcześniejszych + 111 walki i klas).

Kamera RTS: **WASD/strzałki**, **Q/E** (dół/góra), **MMB + ruch** (obrót), **rolka** (zoom), **Shift lub Ctrl + rolka** (wysokość). Architektura, strojenie i podłączenie: [RTS_CAMERA.md](docs/ui/RTS_CAMERA.md).

## Uruchomienie

1. Otwórz `project.godot` w Godot.
2. Sprawdź **Project Settings > Physics > 3D > Physics Engine = Jolt Physics**. Projekt już zawiera to ustawienie. Po zmianie silnika zapisz i zrestartuj edytor.
3. Naciśnij **F5 → Nowa Gra**. Scena startowa to teraz `scenes/main_menu.tscn`. Otwórz `scenes/main.tscn` i użyj **F6**, jeżeli chcesz uruchomić bezpośrednio samą grę. **ESC** pauzuje, a **Wznów** lub drugie ESC wznawia. Pauza zawiera **Zapisz Grę / Wczytaj Grę**; odczyt pozostaje zatrzymany do wybrania Wznów. **Ustawienia** są dostępne w obu menu; ESC z opcji wraca do pauzy, a dopiero kolejne ESC wznawia grę. Menu główne udostępnia Load po utworzeniu zapisu. Zniszczenie Kryształu otwiera ekran porażki z restartem.
4. Wykonaj cykl opisany w [BALANCE_AND_AUTO_CRAFTING.md](docs/economy/BALANCE_AND_AUTO_CRAFTING.md): wydobądź kamień, zetnij drzewo, zbuduj Pień i zaplanuj magazyn/schody. Produkcja desek uruchomi się automatycznie. Ruda służy do mieczy i przywoływania cywilów, ale nie zastępuje kamienia do budowy. **Buduj → Mały klocek → LPM** stawia projekt przy wskazanej powierzchni. LPM na górze ducha planuje kolejne piętro. HUD pokazuje zadania, materiały, zapas i populację. Dodatkowego cywila zamawia **Summon → LPM na Kryształ**; utrata wszystkich cywilów uruchamia ratunek po 15 sekundach.
5. **F3** włącza i wyłącza tryb deweloperski, domyślnie wyłączony. Pomarańczowy opis w HUD pokazuje aktywne narzędzia. Dopiero w tym trybie **Shift+LPM** natychmiast niszczy blok, **Home** resetuje mapę, **1–8** wybierają demonstratory, **P** przełącza spawner, a **K** usuwa wrogów. Wyłączenie trybu anuluje oczekujące gesty i działania testowe. **F** nadal przezbraja za dostarczony miecz w normalnej grze. Opisy demonstratorów poniżej wymagają wcześniejszego F3.
6. W trybie deweloperskim na mapie wieży **Spacja** usuwa podstawę: powstaje także surowiec z wykopanej podstawy, więc łącznie jest **35 ciał** (1 surowiec + 34 odłączone bloki). Gruz ze wszystkich rodzajów zniszczenia zachowuje ID materiału i może zgłosić HAUL.

## Architektura

[Polecenia, trwałe ID i RNG sesji](docs/system/GAME_COMMANDS.md): GameCommand waliduje 16 typów
rozkazów RTS/gospodarki. Zapis zachowuje ID i fakcje pracowników, przeciwników,
flag, drzew, stojaków i Kryształu oraz stan dwóch strumieni RNG. Dropy i zapasy
mają ID zachowywane przy zamianie DebrisBlock ↔ StoredResource i w kolejce puli.
Cargo i składniki dostarczone do zadania zachowują ID przy transporcie, zwrocie
i odczycie. Wydobycie i rozbiórka przydzielają ID przed wymianą kolidera.
Odzysk oczekujący na fale zawalenia ma ID zachowywane po odczycie i aktywacji
gruzu. Projekty i ukończone budowle zachowują construction_id po budowie
i odczycie; kopanie, produkcja i rozbiórka adresują ten numer wraz z generacją.
[Rejestr parametrów](docs/reference/REFERENCE_CATALOG.md) ma powtarzalny eksport konfiguracji
i 44 rekordy z pochodzeniem danych oraz polami pomiaru. Parametry Castle Story
bez obserwacji wersji docelowej pozostają oznaczone jako do pomiaru.

```text
Main (Node3D)
├── WorldEnvironment
├── Sun (DirectionalLight3D)
├── CameraBase (RTSCameraController)
│   └── CameraElevation (pitch)
│       └── Camera3D (perspektywa, lokalne +Z = zoom)
├── Ground (StaticBody3D, warstwa 1)
│   ├── MeshInstance3D
│   └── CollisionShape3D (BoxShape3D)
├── VoxelWorldManager (Node3D, voxel_world_manager.gd)
│   ├── Environment (Node3D)
│   │   └── TreeEntity (scenes/tree.tscn) × N
│   ├── HomeCrystal (Node3D, home_crystal.gd)
│   │   └── PickArea (Area3D; wybór Kryształu narzędziem Summon)
│   ├── Workers (Node3D; tworzony przy pierwszym przywołaniu)
│   │   └── WorkerAI (instancje scenes/worker.tscn) × N
│   ├── EnemySpawner (Node, enemy_spawner.gd)
│   ├── Enemies (Node3D; instancje scenes/enemy.tscn)
│   ├── WeaponRack (Node3D, weapon_rack.gd; modele i PickArea powstają w kodzie)
│   ├── TaskManager (Node, task_manager.gd; wspólny dla wszystkich pracowników)
│   ├── WarehouseMarker (MeshInstance3D, warehouse_inventory.gd; fizyczny zapas)
│   ├── Blueprints (MultiMeshInstance3D; przezroczyste, bez kolizji)
│   ├── StructuralIntegrityManager (Node, structural_integrity_manager.gd)
│   ├── VoxelPathfinder (Node, voxel_pathfinder.gd)
│   ├── WorkerAI (CharacterBody3D, worker_ai.gd; origin = stopy)
│   │   ├── MeshInstance3D (CapsuleMesh)
│   │   ├── CollisionShape3D (CapsuleShape3D)
│   │   ├── CarriedResource (MeshInstance3D, tworzony w configure_tasks)
│   │   ├── Sword (MeshInstance3D, tworzony przy przezbrojeniu)
│   │   └── Shield (MeshInstance3D, tworzony przy przezbrojeniu)
│   ├── Chunk (Node3D)
│   │   ├── MeshInstance3D (ArrayMesh)
│   │   ├── StaticBody3D (warstwa 2)
│   │   │   └── CollisionShape3D (ConcavePolygonShape3D)
│   │   └── RenderChunk_x_y_z × N (wyspa; lokalne meshe i kolidery 16³)
│   ├── PendingMesh (MeshInstance3D, bez kolizji)
│   └── Debris (Node3D)
│       └── DebrisBlock (RigidBody3D, debris_block.gd, warstwa 3) × N
│           ├── MeshInstance3D (współdzielony BoxMesh)
│           └── CollisionShape3D (współdzielony BoxShape3D)
├── HUD (CanvasLayer; panel stanu)
├── MainHUD (CanvasLayer; boczny katalog, dolne akcje i panel kamieniołomu)
├── QuarryMarker (Node3D; żółty obszar)
├── PlayerController (Node; narzędzia)
└── GameFlowManager (CanvasLayer, Always; pauza i porażka)
    ├── PauseMenu (Control; tworzony w kodzie)
    └── GameOverScreen (Control; tworzony w kodzie)
```

Statyczny voxel nie ma własnego węzła. Jest bajtem w `PackedByteArray` (1 048 576 komórek), indeksowanym `x + 128 * (z + 128 * y)`. Wyspa korzysta z chunków geometrii 16³; wszystkie systemy dzielą siatkę 128×64×128. Identyfikatory mają nazwy w `BlockCatalog.BlockType`, opisane w [BLOCK_TYPES.md](docs/world/BLOCK_TYPES.md). Kłoda, deska i miecz są fizycznymi surowcami, nie terenem. Konstrukcje mają słowniki typu, obrotu, kosztu i kotwic; patrz [BUILD_TOOLS.md](docs/world/BUILD_TOOLS.md). Pień Cieśli i Kuźnia pobierają modele i kolizje z prefabów; pracownik obsługuje je z boku. Komórka `(x,y,z)` zajmuje przestrzeń od `(x,y,z)` do `(x+1,y+1,z+1)`, jej środek to `Vector3(cell) + Vector3.ONE * 0.5`.

**Greedy meshing:** skanujemy granice warstw wzdłuż trzech osi. Ściana powstaje wyłącznie między bryłą i powietrzem. Łączymy prostokąty o tym samym ID i kierunku normalnej. Pełny jednorodny chunk ma 6 quadów / 12 trójkątów; voxele wewnętrzne nie dostają żadnej geometrii. Granice dwóch różnych, ale nieprzezroczystych materiałów również są pomijane. Zamknięta pusta komora ma własne ściany; ten mesher nie wykonuje dodatkowego wyszukiwania widoczności z kamery.

**BFS:** w demonstratorach z podłogą początek to wszystkie zajęte komórki y=0; na latającej wyspie są to jawne kotwice lewitacji w rdzeniu. Przejście używa sześciu sąsiadów, również w dół i w bok. Bloki nieodwiedzone tracą podparcie. Kontakt po krawędzi lub narożniku nie przenosi podparcia. Koszt O(V+E), pamięć O(V), brak rekurencji i przesuwania kolejki przy każdym odczycie. To model połączeń; nie liczy wytrzymałości materiałów, ugięcia ani momentów sił. Nawis połączony z dowolną podporą pozostaje stabilny.

**Transakcja zawalenia:** wejście gracza trafia do kolejki, realizowanej w `_physics_process`. Najpierw usuwamy bloki w danych, uruchamiamy jeden BFS, przenosimy odłączone voxele do bufora oczekującego i jednokrotnie zastępujemy statyczny mesh oraz jego kolider. Potem tworzymy fizyczne klocki, maksymalnie 24 co 0,05 s, od dołu. Kolejne kliknięcie podczas zawalenia jest poprawnie obsługiwane. `PendingMesh` utrzymuje widoczność jeszcze nieaktywowanych bloków; nie ma kolizji ani roli podpory. To świadome uproszczenie kaskady w PoC.

**Fizyka:** dokładny środek i orientacja voxela są przeliczane przez `global_transform`; `top_level=true` uniezależnia gruz od późniejszych transformacji rodzica. Gruz zawalonej konstrukcji ma rozmiar 1 m; surowiec z kopania, z upuszczenia i po dostawie ma rozmiar 0,4 m. Jeden blok reprezentuje jedną jednostkę materiału, niezależnie od wielkości modelu. Masa wynosi 2 kg. Sen kontaktujących się brył wyznacza Jolt; kod nie wymusza uśpienia pojedynczych elementów stosu. Dopóki ciało leży w świecie, może zostać obudzone. Dopiero atomowe podniesienie wyłącza jego kolizje i zwraca ciało do puli. Gruz pod globalnym y=-30 jest usuwany (Kill-Z).

## Połączenie ręczne w edytorze

Scena w repozytorium jest kompletna. Przy odtwarzaniu jej w innym projekcie zachowaj powyższe nazwy węzłów, bo skrypty korzystają ze ścieżek `$Chunk/...`, `$PendingMesh`, `$Debris`, `$StructuralIntegrityManager`.

- Podłącz `voxel_world_manager.gd` do `VoxelWorldManager`, a `structural_integrity_manager.gd` do jego dziecka `StructuralIntegrityManager`. Trzeci skrypt jest instancjonowany w kodzie; nie trzeba przygotowywać osobnej sceny gruzu.
- Dzieci menedżera świata pozostaw z transformacjami jednostkowymi. Menedżer w gotowej scenie ma pozycję `(-8,0,-8)`, skalę `(1,1,1)`; podłoże ma rozmiar `(40,1,40)` i środek `(0,-0.5,0)`, więc jego górna powierzchnia jest na y=0. Nie skaluj rodziców fizyki. Obrót wokół Y jest możliwy, jeśli cały fundament nadal pokrywa podłoże.
- `Ground`: collision layer 1, mask 3. `Chunk/StaticBody3D`: layer 2, mask 3. W Inspectorze liczby te oznaczają przyciski warstw; zapisane bitmaski to odpowiednio `1/4` i `2/4`. Gruz ustawia layer 3 i mask 1+2+3 w kodzie.
- Static mesh i static collision pozostaw puste: powstaną po uruchomieniu. `PendingMesh` musi pozostać bez kolidera.
- Dodaj aktywną kamerę, światło i środowisko. Input Map nie wymaga konfiguracji: demonstrator obsługuje zdarzenia klawiatury i myszy bezpośrednio.

## Nawigacja i WorkerAI (Filar 2)

Opis ręcznego demonstratora poniżej dotyczy trybu **3**. Tryb **4**, wybierany klawiszem 4, używa tego samego ruchu do wykonywania zadań.

`VoxelPathfinder` przechowuje `AStar3D` i własny snapshot danych. Punkt grafu oznacza **solidny blok pod stopami**, a nie powietrze zajmowane przez kapsułkę. Dla pełnej kostki wymagane są dwie puste komórki nad nią, a pozycja stóp to `(x+0.5,y+1,z+0.5)`. Płytka magazynu używa `(x+0.5,y+0.15,z+0.5)` i prześwitu dla kapsułki 1,7 m. Fizyczny zapas blokuje płytkę niezależnie od rezerwacji. ID punktu jest identyczne z indeksem voxela i pozostaje stabilne po zmianach. W tym jednym chunku przestrzeń poza granicą jest powietrzem dla kontroli prześwitu; podparcie musi być wewnątrz siatki.

Połączenia są dwukierunkowe, tylko w czterech kierunkach XZ, z różnicą wysokości -1, 0 albo +1. Przekątne, skok przez lukę i różnica dwóch poziomów nie są dozwolone. Przy schodku sprawdzamy dodatkowo trzecie pole nad **niższą** podporą: kapsułka najpierw podnosi się, a potem przechodzi nad stopniem. Dzięki temu nie przenika przez schodek ani niski sufit, mimo że oba końce krawędzi mogłyby osobno spełniać podstawowy warunek chodzalności. AStar korzysta z domyślnych odległości euklidesowych, bez ścieżek częściowych i bez wybierania najbliższego punktu przez ścianę.

`rebuild(voxels)` wykonujemy tylko przy generowaniu/resetowaniu mapy. `update_cells(voxels, changed_cells)` kopiuje wyłącznie zmienione bajty, a dla każdej zmiany `(x,y,z)` sprawdza najwyżej cztery podpory w tej samej kolumnie: y, y-1, y-2 i y-3. Ostatnia zależność dotyczy prześwitu schodka. Po aktualizacji punktów odtwarzamy tylko ich incydentne krawędzie, również do niezmienionych sąsiadów. Powtarzające się komórki są scalane. Statystyka `last_update_cell_count` pokazuje liczbę kandydatów. Duże zawalenie z natury aktualizuje większy obszar.

Świat przekazuje **wszystkie** faktycznie usunięte komórki: te wykopane i odłączone przez BFS. `PendingMesh` i fizyczny gruz nie są podłożem nawigacyjnym. Po zakończeniu całej aktualizacji pathfinder emituje jeden `graph_changed`. Pracownik sprawdza pozostałe punkty **oraz krawędzie** swojej trasy, włącznie z aktualnie wykonywanym krokiem. Utrata podpory zeruje prędkość i anuluje ruch w miejscu; odległa zmiana nie przerywa poprawnej trasy. Zmiana zajętości magazynu najpierw uruchamia ponowne wyznaczanie drogi. Zablokowany rozpoczęty krok jest wycofywany po przebytej trajektorii, bez teleportowania. Priorytet fizycznego przetwarzania pracownika to 10, a świata 0, więc zmiany mapy są zatwierdzane przed kolejnym krokiem agenta.

Przy ręcznym montażu:

1. Dodaj `VoxelPathfinder` i `WorkerAI` jako dzieci `VoxelWorldManager`, z nazwami jak w drzewie i odpowiednimi skryptami.
2. Kapsułka: wysokość 1.7 m, promień 0.28 m. Mesh i shape ustaw lokalnie na `(0,0.85,0)`, dzięki czemu origin pracownika oznacza stopy.
3. Wywołaj `worker.configure(pathfinder, self)` w `_ready()` świata, a po wypełnieniu danych `pathfinder.rebuild(voxels)` i `worker.reset_to(Vector3i(2,0,8))`.
4. Po usunięciu bloków i BFS wywołaj `pathfinder.update_cells(voxels, changed_cells)`. Lista musi uwzględniać też wszystkie oderwane bloki, przed uruchomieniem ich fal fizyki.
5. PPM trafiający w statyczny blok przekazuje jego koordynaty do `worker.move_to(cell)`. LPM nadal wykopuje. Gotowy `VoxelWorldManager` zawiera te zmiany oraz obsługę resetu i wyboru demonstratora.

Test ręczny nawigacji: **F5 → 3 → PPM na złoty blok → LPM na pomarańczowy stopień, zanim pracownik do niego dojdzie**. W HUD pojawi się „Droga przerwana — ruch anulowany”. Po R ponów marsz bez niszczenia, a następnie kliknij PPM na początkowy blok: kapsułka zejdzie po schodach. Zmiana celu w połowie kroku zachowuje bieżący odcinek i przelicza dalszy od następnego środka; nie teleportuje. Nowy niedostępny cel nie zastępuje poprzedniego polecenia.

To świadomie **kinematyczny demonstrator nawigacji**: pozycja przesuwa się z prędkością stałą `move_toward`, bez `move_and_slide`, grawitacji i kolizji z dynamicznym gruzem. Węzeł CharacterBody3D jest gotowy do późniejszego kontrolera fizycznego; warstwy/maski na razie wynoszą 0. Jeśli podłoże zniknie dokładnie pod pracownikiem, zatrzyma się w bieżącej pozycji. Jeśli zniknie aktywna krawędź w połowie kroku, nie będzie sam teleportował się na inny fragment grafu; demonstrator można odtworzyć klawiszem R. Siatka, jej prześwity i kontrola trasy są źródłem prawdy dla tego etapu.

Aktualizacja grafu i zapytania A* działają synchronicznie na głównym wątku: dla jednego chunka i pojedynczego pracownika lokalna zmiana nie uzasadnia współdzielenia mutowalnego AStar3D z wątkiem roboczym. Wielochunkowy świat i wielu agentów wymagają osobnych snapshotów/wersji grafu i planowania budżetu zapytań.

## Zadania i fizyczna logistyka

Pełne źródła: `scripts/ai/task_manager.gd`, `scripts/ai/worker_ai.gd`, `scripts/world/debris_block.gd`, `scripts/world/voxel_world_manager.gd`, `scripts/economy/warehouse_inventory.gd`, `scripts/world/home_crystal.gd`. Kolejka obsługuje MINE, HAUL, BUILD, CHOP_TREE, CRAFT_PLANKS, CRAFT_SWORD, SUPPLY_RACK i SUMMON_WORKER. `VoxelPathfinder` uwzględnia drzewa, zajęte magazyny oraz przeszkody Pnia Cieśli i Kuźni. Przywołani cywile współdzielą te same systemy.

`TaskManager` jest jednym wspólnym węzłem świata. Nie dodawaj osobnego menedżera dla każdego pracownika. Zadanie przechowuje `id`, `type`, `target_cell`, `state` i `owner_id`; HAUL dodatkowo `resource: WeakRef` oraz `resource_id`, a BUILD flagę `resource_withdrawn`. Stany kolejki to PENDING i RESERVED. Zakończone/anulowane zadania są usuwane. Powtórne kliknięcie tej samej komórki i powtórna rejestracja tego samego ciała nie duplikują pracy.

`get_next_task(worker_pos, worker_id, excluded_ids)` wybiera najbliższe przestrzennie PENDING, rozstrzygając remis przez ID, i rezerwuje je przed zwróceniem. Wszystko działa na głównym wątku, bez `await` wewnątrz rezerwacji. Kontrola właściciela uniemożliwia drugiemu pracownikowi zwolnienie lub ukończenie cudzej rezerwacji. To serializowany model PoC, nie kolejka udostępniona dowolnym wątkom. Sam przegląd odległości zadań jest liniowy. W tym PoC zapytania BUILD dodatkowo odczytują fizyczny zapas; dla dużych kolejek warto współdzielić snapshot magazynu pomiędzy zapytaniami.

FSM pracownika:

| Stan | Zachowanie |
|---|---|
| IDLE | Co 0,5 s odpytuje wspólną kolejkę. |
| MOVING_TO_TASK | Idzie do miejsca kopania, podniesienia gruzu albo obok blueprintu z materiałem. |
| FETCHING_RESOURCE | Idzie po składnik BUILD/CRAFT, miecz dla SUPPLY_RACK lub rudę dla SUMMON_WORKER; wieloskładnikowe zadania powtarzają kursy. |
| FLEEING | Zwalnia zadanie, upuszcza materiał i ucieka do kryształu; czeka na zniknięcie wykrytych zagrożeń. |
| WORKING | Przez 1 s kopie, rąbie albo buduje; produkcja wymaga 2 s, przywołanie przy Krysztale 3 s. |
| HAULING | Niesie jeden materiał do `(2,0,2)`; mały model jest widoczny przy kapsułce. Po dotarciu tworzy fizyczny surowiec w strefie. |

Pracownik nie próbuje stanąć wewnątrz solidnego celu ani kopać spod własnych stóp. Wybiera chodzalną podporę w sąsiedniej kolumnie, sprawdza zasięg ręki do 2 m i krótką linię dostępu w danych wokselowych. Dla HAUL sprawdza także drogę z miejsca podniesienia do magazynu. Nieosiągalne zlecenia wracają do PENDING. Pracownik pomija je do zakończenia rundy kolejki, po czym ponawia próby z odstępem 2 s; zmiana grafu pozwala sprawdzić je ponownie. Budżet wynosi 8 kandydatów na odpytanie. Dzięki pełnym rundom nawet wiele bliskich, nieosiągalnych zadań nie blokuje dalszej dostępnej pracy.

Usunięcie bloku tworzy należny surowiec dopiero po zastąpieniu statycznego kolidera; ziemia nie daje łupu, a konstrukcja oddaje zapisany koszt, więc Kuźnia zwraca dwa kamienie. Zawalenie używa fal tworzenia ciał, a każdy obiekt otrzymuje konfigurację logistyczną. Uśpiony `DebrisBlock` zgłasza HAUL z głównego `_physics_process`, maksymalnie co 0,25 s. Obudzonego ciała nie można podnieść. `take()` natychmiast ustawia `picked_up`, wyłącza fizyczne ciało, usuwa jego zadanie i zwraca ID materiału; odroczone `queue_free()` nie daje możliwości drugiego podniesienia tego samego obiektu.

Interaktywne Mine/Quarry używają flag: ich pracownik odbiera własny urobek i kończy HAUL przed następnym MINE. Bez zbudowanego magazynu materiał pozostaje dostępny na ziemi dla pierwszych budowniczych. Bezpośrednie API luźnego `TaskManager.add_mine_task` zachowano dla demonstratorów i narzędzi debugowania; jego dropy trafiają do globalnego HAUL.

W magazynie `deposit_resource()` tworzy fizyczną stertę z `stored=true`. Te obiekty nie zgłaszają ponownie HAUL. `WarehouseInventory` przypisuje istniejące ciała do obrysu 1×1 m każdej ukończonej płytki ID10, do wysokości strefy 16 m; dostępny surowiec musi dodatkowo spać i nie mieć rezerwacji. Fizyczne wypchnięcie poza strefę lub spadnięcie poniżej jej podłogi cofa `stored`, przywracając możliwość HAUL po osiadaniu. Nowe miejsca odkładania uwzględniają rzeczywistą geometrię płytki, voxele, oczekujące bloki zawalenia oraz cały gruz. Pracownik odkłada i pobiera z sąsiedniego pola w zasięgu ręki; nie wchodzi na zajętą płytkę. Sygnalizacja zajętości aktualizuje lokalnie A* przy pierwszym odłożeniu i ostatnim pobraniu. Pobranie zwalnia miejsce. Brak miejsca zwraca `null` z `deposit_resource()`; pracownik upuszcza swój zachowany materiał zamiast tworzyć go wewnątrz przeszkody.

Przerwanie ruchu wywołuje `abort_task`: trasa jest czyszczona i prędkość zerowana, nieukończone MINE, BUILD lub dojście do HAUL wraca do PENDING, a niesiony materiał tworzy dokładnie jeden nowy fizyczny drop pod pracownikiem. Rezerwacja magazynu zostaje zwolniona. Drop ma `stored=false` i zgłosi nowe HAUL po wylądowaniu. Pracownik wraca do IDLE. Jeśli sam blueprint utracił podporę, jego zadanie jest usuwane. Jeśli zniknęło również podparcie aktualnego kroku, nadal obowiązuje ograniczenie poprzedniego PoC: brak teleportacji i brak fizyki upadku kapsułki. Home odtwarza demonstrator.

Ręczne podłączenie do innej sceny:

1. Dodaj `TaskManager` jako dziecko świata i podepnij skrypt. Wywołaj `tasks.configure(world)` przed generowaniem zasobów.
2. Po `worker.configure(pathfinder, world)` wywołaj `worker.configure_tasks(tasks, Vector3i(2,0,2))`, ustaw `autonomy_enabled=true` i wykonaj `reset_to` na chodzalnym bloku. Configure tworzy ukryty model ładunku, jeżeli go brakuje.
3. Zapewnij chodzalny, połączony magazyn. W gotowym demo jest platforma y=0, magazyn `(2,0,2)`, spawn `(3,0,2)` i ruda `(9..11,1,5)`.
4. LPM przekazuje komórkę do `tasks.add_mine_task(cell)`. Sama rejestracja zadania nie zmienia siatki ani grafu.
5. Świat po usunięciu wszystkich komórek (w tym BFS) aktualizuje graf i wywołuje `tasks.invalidate_mine_cells(changed_cells)`. Zapisuje materiał przed wyzerowaniem komórki i tworzy surowiec po usunięciu starej kolizji.
6. Każdy nowy DebrisBlock otrzymuje `configure_resource(tasks, world, material_id, stored)` po zwykłym `configure(mesh, shape)`.

W gotowym `main.tscn` wszystko jest już podłączone. Można obserwować `WorkerAI.state`, `current_task`, `carried_material` i `TaskManager.tasks` w drzewie Remote. Do próby przerwania podczas transportu usuń Shift+LPM magazyn lub fragment trasy: ładunek pojawi się przy pracowniku i odzyska fizykę.

## Blueprinty i budowanie bottom-up

`VoxelWorldManager` posiada osobną tablicę `blueprints_voxels`. `place_blueprint(cell)` odrzuca zajętość dowolnej komórki obrysu, granice świata i miejsca zajęte przez oczekującą falę gruzu. **Co najmniej jedna dolna komórka** musi mieć bezpośrednio pod sobą solidny blok albo zwalidowany projekt; w demonstratorach z podłogą wystarcza fundament y=0. Kontakt boczny nie zastępuje podparcia. Druga połowa Dużego Klocka może wystawać nad powietrzem. Dzięki temu można planować nawisy i kilka pięter od razu; patrz [OVERHANGS_AND_BRIDGES.md](docs/world/OVERHANGS_AND_BRIDGES.md).

Niebieskie półprzezroczyste sześciany są instancjami jednego `MultiMesh`, bez koliderów. Nie należą do danych przekazywanych do A*, więc nie tworzą podparcia ani sufitu dla pracownika. Trafianie PPM używa grid-DDA, które rozpoznaje również duchy. Kolejne kliknięcie górnej ściany projektu planuje następny poziom.

`is_build_ready(cell)` wymaga **jednej solidnej dolnej podpory** albo fundamentu y=0 w scenariuszach z podłogą. Ghost wystarcza do planowania, ale nie do rozpoczęcia pracy. `TaskManager` przydziela BUILD dopiero, gdy ten warunek jest spełniony i dostępny jest cały komplet uśpionych zasobów zgodnych z recepturą. Jednocześnie rezerwuje zadanie i konkretne obiekty przez `WeakRef`. Dwie rezerwacje nie mogą wydać tej samej sztuki. Obudzenie, usunięcie, zmiana typu lub wypadnięcie zarezerwowanego obiektu ze strefy unieważnia odbiór. Wyjątek startowy bez magazynów opisuje [CRAFTING_SYSTEM.md](docs/economy/CRAFTING_SYSTEM.md).

Pracownik sprawdza drogę do materiału i drogę **od materiału do stanowiska budowy**. Po dotarciu `take_build_resource(task_id, owner_id)` konsumuje konkretny fizyczny obiekt, a model ładunku otrzymuje jego materiał. Stanowisko leży w sąsiedniej kolumnie XZ, najwyżej jeden poziom niżej niż dowolna rzeczywiście podparta dolna komórka klocka. Obowiązuje również zasięg, brak przeszkody między ręką a celem i brak przecięcia kapsułki z przyszłym obrysem. Niedostępna budowa zwalnia rezerwację i czeka na ponowną próbę.

Po sekundzie pracy `commit_build(cell, payment, worker)` sprawdza ponownie recepturę, podporę, zajęcie miejsca oraz pokwitowania materiałów. Kuźnia wymaga dwóch dostarczonych kamieni `[2, 2]`; pozostałe obecne konstrukcje kosztują jedną sztukę. Finalizacja zużywa materiał, usuwa ducha, zapisuje konstrukcję i pełny koszt, odtwarza mesh/kolider oraz lokalnie aktualizuje A*. Wywołanie bez pracownika jest niskopoziomowym API inicjalizacji/testów i samo nie pobiera zapasu. Pracownik chroni transakcję flagą `_committing_build`, aby synchroniczna zmiana grafu nie potraktowała własnego sukcesu jako przerwania. Inni pracownicy nadal otrzymują aktualizację grafu.

Po destrukcji najpierw działa BFS rzeczywistych bloków. Następnie `VoxelWorldManager._prune_blueprints()` sprawdza całe projekty według reguły ANY. Usunięcie ostatniej dolnej podpory usuwa cały obiekt i ponawia sprawdzanie zależnych wyższych projektów. Utrata jednej z kilku podpór nie usuwa nawisu. Ghost nie podtrzymuje rzeczywistych brył. Usunięcie projektu anuluje jego BUILD; jeśli pracownik niósł już materiał, od razu go upuszcza. Samo zniszczenie trasy pozostawia projekt i zwraca BUILD do kolejki.

### Historyczny demonstrator blueprintów

Poniższy układ pochodzi z wcześniejszego etapu. Aktualnie projekty stawia **Buduj → LPM**, resetuje **Home**, a małe klocki wymagają kamienia; pomarańczowa ruda nie może finansować ich budowy. Aktualną próbę pełnej ekonomii opisuje [CRAFTING_SYSTEM.md](docs/economy/CRAFTING_SYSTEM.md).

Gotowa scena jest skonfigurowana. Przy przenoszeniu do wcześniejszej wersji dodaj `Blueprints` typu `MultiMeshInstance3D` jako dziecko świata, a do istniejącego `WarehouseMarker` podepnij `warehouse_inventory.gd`. Ustawienia mesha duchów tworzy `_configure_blueprint_mesh()`. W `_ready()` świata wywoływane jest `warehouse.configure(self, debris_root, WAREHOUSE)` przed konfiguracją zadań. Użyj zaktualizowanych skryptów świata, zadań, pracownika, gruzu i integralności; `VoxelPathfinder` pozostaje ten sam. Nie dodawaj drugiego TaskManagera ani koliderów do duchów.

1. Uruchom **F5** i naciśnij **4**. **PPM** na górze dwóch sąsiednich kafelków platformy tworzy dwa dolne projekty. PPM na górze drugiego ducha tworzy trzeciego, piętro wyżej. Zweryfikowany układ to `(6,1,7)`, `(7,1,7)`, `(7,2,7)`; HUD po kliknięciu pokazuje współrzędne dodanego projektu.
2. **LPM** oznacz trzy pomarańczowe klocki `(9..11,1,5)`. Poczekaj na kopanie, osiadanie gruzu i dostawy. Można planować przed zgromadzeniem zapasu; pracownik poczeka na materiał.
3. Pracownik pobierze zasoby z magazynu, zbuduje dolne stopnie, wejdzie na nową powierzchnię i ukończy górny blok. Trzy wykopane voxele dają trzy zbudowane voxele; po zakończeniu kolejka, magazyn i ładunek są puste.
4. Aby sprawdzić przerwanie, usuń **Shift+LPM** blok na pozostałej trasie, kiedy pracownik niesie materiał. Zatrzyma się i upuści zasób. Aby sprawdzić podporę, usuń solidny kafelek bezpośrednio pod kolumną niebieskich projektów; cała osierocona kolumna zniknie wraz ze zleceniami.
5. **R** czyści projekty, zadania, rezerwacje i ładunek oraz odtwarza demonstrator.

Widoki zweryfikowanej sceny: `output/building-blueprints.png`, `output/building-carry.png`, `output/building-finished.png`.

## Historia testów i zakres

Liczby w poniższych akapitach opisują kolejne wcześniejsze etapy. Etap Pnia Cieśli zakończył się wynikiem **2591 sprawdzeń PASS w 21 zestawach**; szczegóły są w [CRAFTING_SYSTEM.md](docs/economy/CRAFTING_SYSTEM.md). Nowy zakres Kuźni i wyposażenia opisuje [FORGE_AND_EQUIPMENT.md](docs/economy/FORGE_AND_EQUIPMENT.md).

Automatyczne testy można uruchomić przez `godot --headless --path . --script res://tests/voxel_poc_test.gd --log-file .godot/poc-tests.log` po pierwszym imporcie projektu w edytorze. **175 sprawdzeń zakończyło się sukcesem w Godot 4.7.2 z Jolt.** Testują BFS (w tym most na dwóch podporach, połączenie biegnące w dół i kontakt po przekątnej), greedy meshing, granice materiałów, kolejność trójkątów, transakcję statyczne/dynamiczne, fale 24+10, dokładne położenie po obrocie/przesunięciu świata, kontakt z podłożem, uśpienie i ponowne obudzenie gruzu. Podglądy w `output/` pokazują scenę przed zniszczeniem i trzy sekundy po nim.

Testy nawigacji: `godot --headless --path . --script res://tests/navigation_poc_test.gd --log-file .godot/navigation-tests.log`. **247 sprawdzeń przeszło w Godot 4.7.2**: reguły ruchu, krawędź pod sufitem, odsłonięte niższe podparcie, 36 losowych paczek zmian porównanych z pełną przebudową, chodzenie w obu kierunkach, zmiana celu bez teleportacji, przerwania i integracja z zawaleniem. Poprzednie 175 sprawdzeń meshingu/BFS/Jolt nadal przechodzi. Dodatkowo zweryfikowano pełny przepływ zdarzeń myszy w wyrenderowanej scenie: PPM → raycast → ruch → LPM → lokalna aktualizacja → anulowanie. Zrzuty `output/navigation-start.png`, `navigation-walking.png` i `navigation-interrupted.png` pokazują przebieg.

Testy logistyki: `godot --headless --path . --script res://tests/logistics_poc_test.gd --log-file .godot/logistics-test.log`. **68 sprawdzeń przeszło**: deduplikacja i właściciele rezerwacji, wydobycie przez sekundę, pełny cykl z rzeczywistym uśpieniem Jolt, zachowanie ilości materiału, brak pętli w magazynie, upuszczanie i ponowne zgłoszenie, reset podczas niesienia, kliknięcia LPM/Shift+LPM oraz 36 nieosiągalnych celów przed dostępnym zadaniem. Razem z poprzednimi zestawami daje to **490 sprawdzeń**. Zweryfikowano też pełną dostawę po LPM w wyrenderowanej scenie; obrazy `output/logistics-start.png`, `logistics-carry.png`, `logistics-stored.png` pokazują wynik.

Testy budowania: `godot --headless --path . --script res://tests/building_poc_test.gd --log-file .godot/building-test.log`. **99 sprawdzeń przeszło**, w tym planowanie warstw, rezerwacje konkretnych ciał, odbiór materiału tylko raz, pełny MINE→HAUL→BUILD z rzeczywistym Jolt, budowa schodów, sekundowy czas pracy, przerwanie przed i po odbiorze, usunięcie podpory, lokalny update A*, reset, PPM na solid/ghost oraz trafienie z ujemnej strony chunku. Sprawdzono też omijanie statycznych i dynamicznych przeszkód przy odkładaniu i zachowanie materiału przy pełnym magazynie. Razem z poprzednimi zestawami: **589 sprawdzeń**. Dodatkowy test wyrenderowanej sceny wysłał rzeczywiste zdarzenia myszy: trzy PPM i trzy LPM zakończyły się trzema zbudowanymi blokami schodów, bez dodatkowych surowców.

Projekt obejmuje **świat 128×64×128 z chunkami geometrii 16³**, proceduralne płaskowyże, drzewa, destrukcję, fizyczne surowce, dynamiczny A*, blueprinty, kolejkę zadań, flagi, receptury, wielu autonomicznych pracowników, sterowanie RTS, płatne i awaryjne przywoływanie, przezbrojenie za miecz, walkę oraz kryształ i oblężenie. Agenci używają grawitacji i `move_and_slide()`. Zapis ZSTD, pulę gruzu, asynchroniczne chunki i porcjowanie nawigacji opisują oddzielne instrukcje. Streaming, przestrzenny indeks zadań, omijanie luźnego gruzu oraz obrażenia od spadającego gruzu pozostają poza tym PoC. Magazyny są budowanymi płytkami obsługiwanymi z sąsiednich pól, a zajęty stos blokuje A*. Luźny gruz poza magazynami nie jest dynamiczną przeszkodą grafu. Zawalenie dziesiątek tysięcy bloków jest rozłożone na fale i zależy od pojemności puli; pozostałe dropy czekają na wolny slot, zamiast znikać. Pełna skala tablicy nie oznacza miliona aktywnych ciał fizycznych.

Dalsza architektura: `WorldManager` zarządza słownikiem chunków, a obecny bufor/mesher przenosimy do `VoxelChunk`. Próbkowanie ścian musi odczytywać sąsiadujące chunki; po edycji na granicy oznaczamy oba jako brudne. Spójność musi przechodzić przez granice chunków. `y=0` lokalnego chunka **nie jest** uniwersalnym fundamentem: dla latających wysp należy zdefiniować jawne kotwice lub stabilny rdzeń wyspy. Tylko tablice robocze i wyniki meshingu/BFS mogą trafić na wątki robocze; zmiany sceny i fizyki wracają na wątek główny z kontrolą wersji danych.

Dokumentacja API: [ArrayMesh](https://docs.godotengine.org/en/stable/classes/class_arraymesh.html), [RigidBody3D](https://docs.godotengine.org/en/stable/classes/class_rigidbody3d.html), [Jolt Physics](https://docs.godotengine.org/en/stable/tutorials/physics/using_jolt_physics.html), [AStar3D](https://docs.godotengine.org/en/stable/classes/class_astar3d.html).

W pauzie i menu głównym dostępne są trzy [sloty zapisu](docs/system/SAVE_SLOTS.md)
oraz oddzielny autozapis co pięć minut aktywnej partii. Slot pierwszy zachowuje
stary plik. Autozapis można wyłączyć; jego odczyt nie pozwala na ręczne
nadpisanie. Kolejki produkcji i ścinania umożliwiają zmianę priorytetu −10…10
bez przerywania rozpoczętej pracy: [opis](docs/economy/PRODUCTION_QUEUE.md).

W widoku „Pozostałe zlecenia” panelu [kolejki](docs/economy/PRODUCTION_QUEUE.md) można
wstrzymać, wznowić, usunąć lub zmienić priorytet pojedynczego kopania,
rozbiórki i przywołania. Każde zlecenie pokazuje rodzaj oraz współrzędne celu.

Karty kopalni mają **Pauza/Wznów**: wstrzymują wydobycie i zachowują ekipę.
Stan pauzy przetrwa zapis; po odczycie pracowników przypisuje się ponownie.
[Szczegóły i granice odczytu](docs/ai/TASK_MARKERS.md).

Na karcie Kopalnia można ustawić **limit nowych przydziałów ekipy**.
0 oznacza brak limitu. Obniżenie nie usuwa obecnych górników; PPM z grupą,
która nie mieści się w dostępnych miejscach, zachowuje jej wcześniejsze
rozkazy. Limit przetrwa zapis: [reguły](docs/ai/TASK_MARKERS.md).

**Tunele**: trwała strefa Tunel w Kop / Ścinaj drąży z boku, zachowuje podłogę i strop oraz obsługuje wysokość, filtry, pauzę i ręczny przydział. [Instrukcja i odbiór](docs/world/TUNNELS.md).

**Automatyczne ekipy**: Auto na karcie strefy uzupełnia zadany cel wolnymi cywilami; Priorytet wybiera między strefami. Domyślne 0 zachowuje ręczny przydział. Bieżąca dostawa kończy się przed zwolnieniem automatycznego członka. Polityka przechodzi Save/Load. [Reguły i odbiór](docs/ai/MARKER_STAFFING.md).

**Równoległa gospodarka**: scenariusz 24 cywilów, czterech Pni Cieśli i czterech Kuźni sprawdza wydobycie, produkcję ośmiu mieczy, fizyczny transport i checkpoint w trakcie pracy na CPU/GPU. [Zakres, metryki i odbiór](docs/economy/PARALLEL_ECONOMY.md).

**Ruch w tłumie**: pracownicy mogą obejść zajęty cel, oddać pierwszeństwo stronie z dostępną drogą i wyjść z zamkniętej pętli oczekiwania. Save/Load zachowuje cele, a Stop pozostaje nadrzędny. [Reguły i odbiór](docs/ai/WORKER_TRAFFIC_CYCLES.md).

**Brama drewniana**: Funkcjonalne → Przejścia, koszt trzy deski. LPM w Zaznacz otwiera inspektor; otwarcie daje rzeczywiste przejście pod belką. Zamknięcie respektuje jednostki i towary, stan przechodzi Save/Load, a rozbiórka zwraca koszt. [Reguły i odbiór](docs/world/GATES.md).

**Biblioteka projektów**: Projekty → Zaznacz konstrukcje zapisuje całe układy ukończonych prefabów i planów. Wybierz wpis, ustaw pełny podgląd, obróć R i zatwierdź LPM. Koszt pochodzi z katalogu; niepoprawne miejsce odrzuca całą grupę. [Instrukcja i format](docs/world/BLUEPRINT_LIBRARY.md).

**Cofanie planowania**: Ctrl+Z cofa pojedynczy plan, linię lub wklejoną grupę; Ctrl+Y / Ctrl+Shift+Z ponawia. Projekty → Zaznacz konstrukcje → Anuluj zaznaczone plany usuwa całą wybraną grupę z ochroną podpór i zwrotem niewykorzystanych składników. Historia nie rozbiera gotowych budynków. [Reguły](docs/world/BLUEPRINT_HISTORY.md).

**Przenoszenie planów**: Projekty → Zaznacz konstrukcje → Przenieś zaznaczone plany pokazuje pełny podgląd grupy. R obraca, LPM przenosi wszystko, PPM anuluje. Ruch zachowuje bilans składników i można go cofać/ponawiać. [Reguły](docs/world/BLUEPRINT_MOVE.md).

**Warstwy i ściany**: narzędzie budowania ma Linia / Warstwa / Ściana / Obwód oraz 1–16 warstw całych prefabów. Nowe kształty tworzą jedną atomową grupę z kosztem i undo. Cywil wybiera stanowisko z zachowaną drogą powrotną. [Reguły i odbiór](docs/world/BUILD_SHAPES.md).

Budowniczowie realizują też dwukondygnacyjny prototyp zamku po Save/Load, zachowując materiały i wyjście. [Reguły i odbiór](docs/world/CASTLE_BUILDING.md). Cywile mogą ustąpić do zatoczki z zachowaniem pracy i celu. [Ruch w ciasnych wejściach](docs/ai/WORKER_TRAFFIC_SIDINGS.md).

Dalsze reguły wdrożonej infrastruktury: [profile pomostów](docs/world/FLAT_WALK_PROFILES.md), [dostawa na zajętą paletę](docs/ai/OCCUPIED_DELIVERY.md) i [rozszerzalna gospodarka](docs/economy/EXPANDABLE_ECONOMY.md).

Prefaby mogą wymagać wszystkich wskazanych styków podpór. Planowanie,
biblioteka i zawalenia respektują oba końce pomostu, również w wątku
latającej wyspy. [Reguły i zakres](docs/world/REQUIRED_SUPPORTS.md).

**Materiały**: Zleć produkcję → Kolejka → Materiały pokazuje pozostałe koszty,
wolne i przydzielone sztuki, istniejące towary w drodze oraz zamówione wyniki.
Przydzielony lub dostarczony materiał jest liczony raz; niezrobiony produkt
pozostaje oddzielną obietnicą. [Reguły i odbiór](docs/economy/MATERIAL_BALANCE.md).

Kontakt wręcz uwzględnia bryły kolizji prefabu: walka działa w otwartym
przejściu bramy, a słupki i belka zachowują przeszkodę.
[Reguły i odbiór](docs/combat/COMBAT_CONTACT_GEOMETRY.md).

W Opcjach → Sterowanie można zmienić sześć klawiszy kamery, anulować wybór Esc i przywrócić WASD/QE. Zmiany wymagają Zastosuj: [szczegóły](docs/ui/CAMERA_KEYBINDINGS.md).

Opcje → Interfejs pozwalają wybrać skalę 75–150%; pasek narzędzi i katalog dopasowują się do miejsca. [Opis i wyniki](docs/ui/UI_SCALE_SETTINGS.md).

Receptury katalogu obsługują do 64 fizycznych składników; odbiór obejmuje 42 oryginalne ID i Save/Load: [opis](docs/economy/LARGE_RECIPE_INPUTS.md). Odczyt referencji: [receptury i zestawy](docs/reference/REFERENCE_DIRECT_CATALOG.md), [presety](docs/reference/REFERENCE_MODE_PRESETS.md), [postacie](docs/reference/REFERENCE_CHARACTER_PREFABS.md), [wyposażenie](docs/reference/REFERENCE_GEAR_PREFABS.md).

Zestawy produkcji: [RECIPE_BUNDLES.md](docs/economy/RECIPE_BUNDLES.md) — ręczne zamówienie rozwija się atomowo w osobne, trwałe receptury; opcjonalne definicje katalogu i limit 20 zleceń.

Referencja sprzętu: [REFERENCE_SEMANTIC_STATISTICS.md](docs/reference/REFERENCE_SEMANTIC_STATISTICS.md) — 23 definicje, odrębne parametry pocisków, bonus HP i warunkowa inicjalizacja; efektywne statystyki rozgrywki nadal wymagają obserwacji.

Postacie: [HUMANOID_RIG.md](docs/ai/HUMANOID_RIG.md) — autorskie modele z sześcioma kośćmi, chodem, pracą i noszeniem; testy natywne i osobny pomiar renderowania 128 modeli.

Sterowanie celami: [AUTOMATIC_TARGETING.md](docs/combat/AUTOMATIC_TARGETING.md) — indywidualne wybieranie nowych przeciwników, preferencje grupy i zapis; rozpoczęte starcia i jawne rozkazy zachowują znaczenie.

Animacje M8 walki, obrażeń i paniki: [opis](docs/combat/COMBAT_ANIMATION.md).

Kosmetyczna śmierć postaci: [opis](docs/ai/UNIT_DEATH_ANIMATION.md).

Walka: [moduł wykonawczy](docs/combat/WORKER_MELEE_COMBAT.md), [impact i wyposażenie audio](docs/combat/COMBAT_AUDIO.md).

Referencja M0: [ticki cooldownu i poziomy](docs/reference/REFERENCE_COMBAT_TIMING.md).

M0: [warunki dostępności broni dystansowej](docs/reference/REFERENCE_PROJECTILE_RULES.md).

M0: [surowe HP i odporności 37 prefabów budowli](docs/reference/REFERENCE_STRUCTURE_PREFABS.md).

M0: [obliczanie odporności i regeneracja](docs/reference/REFERENCE_DAMAGE_RULES.md).

M0: [spójny indeks 12 raportów z 64 zweryfikowanych źródeł](docs/reference/REFERENCE_EVIDENCE_INDEX.md).

Nowe etapy M8: [HP przy modelu](docs/ai/UNIT_HEALTH_INDICATORS.md),
[animacja wyposażania](docs/economy/EQUIPPING_ANIMATION.md).
Narzędzia: [szybka odmowa błędnych skryptów](docs/testing/REGRESSION_EARLY_FAILURE.md),
[izolacja i nazwane snapshoty rejestru](docs/reference/REFERENCE_ARTIFACT_ISOLATION.md).

Etapy 16.10.2026: [moduł wyposażenia](docs/economy/WORKER_EQUIPMENT.md), [inspektor zaznaczenia](docs/ui/UNIT_SELECTION_DETAILS.md), [ułamkowe HP i zapis](docs/ai/UNIT_HEALTH_MIGRATION.md), [typowane obrażenia](docs/combat/TYPED_DAMAGE.md), [jednostki pracy receptur](docs/economy/RECIPE_WORK_UNITS.md), [duże rachunki budowy](docs/economy/LARGE_CONSTRUCTION_RECEIPTS.md).
M0: [pojemności 35 blueprintów](docs/reference/REFERENCE_BLUEPRINT_CAPACITIES.md); ich faktyczne zużycie, czas i obrys pozostają do pomiaru.

Przy dużej skali UI i zaznaczonej ekipie panel jednostek skupia rozkazy, klasy i grupy. Logistyka pozostaje widoczna; boczny katalog działa nadal. Wyczyszczenie zaznaczenia albo wybór bloku przywraca duże przyciski narzędzi. Pełne przyczyny oczekiwania grupy są w dymku opisu. [Zwarty HUD](docs/ui/COMPACT_UNIT_HUD.md), [fizyczny cykl opcjonalnego halabardnika](docs/combat/HALBERDIER_LOADOUTS.md).


### M5/M8 — opłacony pocisk i rzeczywisty cykl odzysku, 19.10.2026

Wdrożono opcjonalnego łucznika2 i autorytatywny lot oryginalnej fizycznej strzały: normalne dostawy, uzbrojenie, Attack, najbliższy kontakt, obrażenia typowane, drop/oczekiwanie puli i ponowne zebranie/uzbrojenie/strzał. Save/Load, śmierć/powrót, pauza i błędne dane zachowują rozłączność ID. Widoczny licznik amunicji i cztery skale prawdziwego selektora przeszły GPU. Domyślna zawartość i balans pozostały wcześniejsze; jednorundowy profil fixture nie jest pomiarem referencji.

Baza301 PASS/451 źródeł; kandydat53 najnowsze profile przy identycznej produkcji i jawnej różnicy jednego rozszerzonego testu; główna integracja10 PASS/464. Każdy surowy raport source_changed=false.306 najnowszych profili głównych miesza451/464 źródła i nie jest pełnym aktualnym przebiegiem308 zestawów. Dwa długie zestawy nieponowione. [Zakres i ograniczenia](docs/combat/PROJECTILE_LIFECYCLE.md), [akceptacja](output/resume-2026-10-18-reset9-acceptance.json). Cały plan, pełne klasy/content, Conquest, sieć i edytor pozostają otwarte.


Optymalizacja fizycznych pocisków i ochrona odtworzenia podczas trafienia: [PROJECTILE_PERFORMANCE.md](docs/combat/PROJECTILE_PERFORMANCE.md).

**Widoczność zapasów:** status świata pokazuje dodatnie zapasy włókien, liny, tkaniny i produktów warsztatu. Pełne nazwy i liczby są w odświeżanej podpowiedzi; widok nie tworzy drugiego bilansu. [Odbiór HUD](output/resume-2026-10-19-reset12-stock-summary-acceptance.json).


Zwroty materiałów i snapshot escrow zachowują oryginalne ID oraz wybierają niskie połączone podpory: [zakres i odbiór](docs/economy/REFUND_PLACEMENT.md).323 profile kandydata+8 głównej integracji PASS/486 źródeł;325 zestawów katalogu obejmuje2 nieponowione long.


Normalna gra ma [piec z fizycznym paliwem](docs/economy/FURNACE_PRODUCTION.md) i [opłacony łańcuch halabardnika](docs/economy/HALBERDIER_PRODUCTION.md).337 zwykłych profili końcowego kandydata+28 głównej integracji PASS/505 źródeł; katalog69. Domyślnie rycerz i halabardnik; pełny balans referencji i inne klasy pozostają otwarte.


[Poradnik wyposażenia](docs/economy/PAID_EQUIPMENT_GUIDANCE.md) wyjaśnia zwykłą produkcję halabardnika i wybór stojaka. Instrukcje przewijają się nad rozkazami, a zwinięta pomoc pozostawia minimapę dostępną;7+4 profile CPU/GPU PASS.


[Kowadło i pełny zestaw rycerza](docs/economy/ANVIL_PRODUCTION.md): realne żelazo, miecz/tarcza/hełm/koło oraz opłacone wyposażenie trzech slotów. Zachowano starszą Kuźnię i rycerza za jeden miecz.340 aktualnych profili kandydata+13 głównych PASS/509; różnica czterech fixture opisana w odbiorze.


[Postęp opłaconego wypalania](docs/economy/PAID_PRODUCTION_PROGRESS.md) ma własny widoczny wskaźnik. Automatycznym składnikiem steruje jego rzeczywiste zlecenie; pauza i odczyt zachowują postęp.23 profile kandydata+7 głównych CPU/GPU PASS/513.


[M3 — rzeczywisty Warsztat mechaniczny i trzy produkty](docs/economy/MACHINE_SHOP_PRODUCTION.md): Warsztat204 kosztuje autorskie2deski+2sztabki. Trzy receptury statyczne work10 tworzą oddzielne kuszę, zasobnik i czapkę; zestaw uruchamia trzy zlecenia. Brak domyślnej klasy i amunicji. Pełne346 kandydata i10 głównych PASS/518, eksport85;2long nieponowione.


[M4/M8 — normalny most linowy i dostępny zwarty katalog](docs/world/ROPE_BRIDGE_CONTENT.md): Most205 wymaga3desek+2lin oraz dwóch niezależnie opartych końców. Autorskie3×1×1 i podłoga0.15m. Natywna budowa nad pustką, pięć fizycznych składników, przejścia i odczyty w czterech obrotach oraz zawalenie i dokładny odzysk.20 spójnych profili kandydata i6 głównych PASS/522; naprawiono też rzeczywiste przycięcie kafelka w zwartym katalogu przy skali1.5, eksport86; nie deklaruje się pełnej349.


[M5 — kilka osobno opłaconych pocisków](docs/economy/AMMUNITION_CAPACITY.md): Opcjonalny katalogv6 obsługuje do4 osobnych ID amunicji. Strzał zużywa jeden oryginalny przedmiot, zachowuje pozostałe i trwały sprzęt. PartialLoad, zwrot/śmierć, cztery realne strzały, widoczny licznik przy4skalach i pełny fizyczny odzysk/przezbrojenie PASS.21 spójnych profili kandydata+6 głównych/525, świeży eksport86. Domyślna zawartość i parametry referencji bez zmian; pełne352 nieponowione.


Kompletna partia ponownie wykorzystuje koszt drogi tego samego fizycznego przedmiotu tylko w obrębie bieżącej, synchronicznej próby. Następne wywołanie ponownie sprawdza drogi.20 profili kandydata+8 głównych PASS/525; świeży eksport86. [Zakres](docs/economy/WAREHOUSE_ROUTE_CACHE.md), [odbiór](output/resume-2026-10-21-reset16-route-cache-acceptance.json). Cały plan otwarty.


Normalne Laboratorium206, naturalny pomarańczowy kryształ225 oraz osobno opłacone plecak226 i czepek227.30 spójnych profili kandydata+11 głównych PASS/530, eksport92. Brak normalnej klasy alchemika i działania materiałów wybuchowych. [Zakres](docs/economy/LABORATORY_PRODUCTION.md), [odbiór](output/resume-2026-10-21-reset16-laboratory-acceptance.json). Cały plan otwarty.


Własne nazwy trzech slotów i zweryfikowany podgląd pliku w menu/pauzie, bez zmiany bajtów zapisanej rozgrywki. Kontrole błędu preferencji, kopii i uszkodzenia oraz rzeczywiste kliknięcia/Escape przy4 skalach.10 profili kandydata+10 integracji PASS/532; eksport92. Miniatury i cały plan pozostają otwarte. [Zakres](docs/system/SAVE_SLOT_DETAILS.md), [odbiór](output/resume-2026-10-21-reset17-save-details-acceptance.json).


Poprawiono fixture o dwa rzeczywiste boczne przyczółki, zachowując481 dotychczasowych asercji i dodając8 kontroli podłoża. Sonda489 kontroli i3 główne zestawy PASS/532; kod gry bez zmian. Pełny starszy przebieg z pierwotną porażką pozostaje zachowany. [Zakres](docs/world/BUILDING_SUPPORT_FIXTURES.md), [odbiór](output/resume-2026-10-21-reset17-building-support-acceptance.json). Cały plan otwarty.


Dodano spójny fizyczny test Krosno–Piec–Laboratorium:130 surowców, bez gotowego szkła i tkaniny, opłacone trzy stacje, automatyczne zależności, częściowy odczyt ciepła i dwa końcowe produkty. Kod gry bez zmian. 2 profili kandydata+2 głównych PASS/534; eksport92. [Zakres](docs/economy/LABORATORY_RAW_CHAIN.md), [odbiór](output/resume-2026-10-21-reset17-raw-chain-acceptance.json). Cały plan pozostaje otwarty.


Ręczny zapis z pauzy zapisuje opcjonalną miniaturę320×180 tej samej zamrożonej sceny, bez HUD i menu. Podgląd działa po zwolnieniu świata, w czterech skalach, z ochroną przed zmianą świata i bez zmiany starszego kontraktu zapisu. 13 profili kandydata+13 głównych PASS/537; eksport92. [Zakres](docs/system/SAVE_PREVIEWS.md), [odbiór](output/resume-2026-10-21-reset17-save-preview-acceptance.json). Cały plan pozostaje otwarty.


Menu główne, pauza i porażka dopasowują wysokość i przewijają dłuższą zawartość. Kółko i fokus odsłaniają końcowe działania. Otwarty selektor magazynu nie jest zasłaniany przez rozbudowane karty zbierania. 12 profili kandydata+12 głównych PASS/538; eksport92. [Zakres](docs/ui/RESPONSIVE_MENUS_AND_INSPECTORS.md), [odbiór](output/resume-2026-10-21-reset17-menu-scroll-acceptance.json). Cały plan pozostaje otwarty.


Poprawiono fixture bez zmiany780 dotychczasowych asercji; dodano8 kontroli rzeczywistych kontaktów. Sonda788 i2 główne zestawy PASS/538, kod gry bez zmian. [Zakres](docs/world/PREFAB_PREVIEW_SUPPORT_FIXTURES.md), [odbiór](output/resume-2026-10-21-reset17-prefab-preview-acceptance.json). Cały plan otwarty.


### M0 — przyszła wersja katalogu wyposażenia,22.10.2026

Wersja6 wyposażenia obsługuje opcjonalną opłaconą amunicję; fixture ról odrzuca teraz przyszłą wersję7. Wszystkie25 asercji zachowane,5 głównych zestawów ról/katalogu/amunicji PASS/538. Kod gry bez zmian. [Odbiór](output/resume-2026-10-22-reset18-worker-role-acceptance.json). Cały plan pozostaje otwarty.


### M0/M11 — wznowienie przerwanej regresji,22.10.2026

Dodano per-zestawowe, atomowe punkty kontrolne i kontrolę niezmienności źródeł/dowodów oraz blokadę duplikatów. Rzeczywiste zatrzymanie/wznowienie dwóch testów i sondy zmiany plików PASS. Pełne267CPU+96GPU uruchomione na spójnym538; brak deklaracji pełnego PASS. [Zakres](docs/testing/CHECKPOINTED_REGRESSION.md). Cały plan pozostaje otwarty.


### M0/M7 — wybór ziarna normalnej mapy,22.10.2026

Pole ziarna, czytelna walidacja, zapis/odczyt oraz odtworzenie terenu po prawdziwej porażce i restarcie.10 profili kandydata+10 głównych PASS/542. Generator i format zapisu bez zmian; pełna macierz538 trwa osobno. [Zakres](docs/world/WORLD_SEED_SELECTION.md), [odbiór](output/resume-2026-10-22-reset18-world-seed-acceptance.json). Cały plan otwarty.


### M11 — atomowe preferencje i widoczne wycofanie błędu,22.10.2026

Awaria zapisu preferencji zachowuje poprzedni cel, nazwę i odliczanie autozapisu; kontrolki wracają do utrwalonego stanu, komunikat jest widoczny i znika po udanej próbie.13 profili kandydata+13 głównych PASS/544 po jawnym zachowaniu ziarna542. [Zakres](docs/system/SAVE_PREFERENCE_TRANSACTIONS.md), [odbiór](output/resume-2026-10-22-reset18-preferences-acceptance.json). Pełny plan otwarty.


### M11 — rzeczywisty eksport Windows bez edytora,22.10.2026

Lokalnyexe/PCK/ZIP z544 zaakceptowanych źródeł, audyt320 wpisów pakietu i20CPU+22GPU kontroli rzeczywistego release. Instrumentacja pozostaje w oddzielnym pakiecie; zwykłe menu zapisano w12 klatkach. Dane użytkownika i instalacja silnika zachowane; drugi/czysty komputer i pełny plan otwarte. [Zakres i budowanie](docs/project/WINDOWS_RELEASE_EXPORT.md), [odbiór](output/resume-2026-10-22-reset18-windows-release-acceptance.json).


### M7 —odczytowa walidacja naturalnych startów,22.10.2026

Walidator550:20 naturalnych ziaren,80 fizycznych wyjść z poprawnych spawnów i jawne dojście do pierwszych zasobów.18 map ma odsłonięty kamień; dwa zgłaszają plan trzech wykopów, wykonany natywnie przez zwykłego cywila bez dodawania materiałów. Po7 profili kandydata i głównej integracji PASS. Generator zachowany dokładnie; pełne gospodarki/archipelagi/plan otwarte. [Zakres](docs/testing/MAP_START_VALIDATION.md), [odbiór](output/resume-2026-10-22-reset18-map-start-validator-acceptance.json).


<!-- reset20-pickup-routes:begin -->

### M2/M3 — drożne trasy odbioru i 20 naturalnych gospodarek, 23.10.2026

Przed rezerwacją luźnego składnika i podczas faktycznego odbioru cywil sprawdza wolne miejsce podnoszenia oraz trasę omijającą bieżące pozycje i rozpoczęte kroki innych cywilów. Test17 kontroli odtworzył dwie czerwone blokady i zaliczył wszystkie po poprawce. Kandydat555:21CPU+6GPU oraz20 rzeczywistych gospodarek/697 kontroli PASS; ten sam kod w głównym projekcie:6CPU+3GPU PASS. Zwykłe Chop/Mine/Blueprint/Craft, prędkość1.5 i czas1, bez dodawania materiałów. Trwały Stop pozostaje rozkazem gracza; test zwalnia go zwykłym Do pracy. [Zakres](docs/economy/LOOSE_RESOURCE_ACCESS.md), [odbiór](output/resume-2026-10-23-reset19-idle-pickup-stand-acceptance.json).

<!-- reset20-pickup-routes:end -->


<!-- reset20-full553:begin -->

### M0/M11 — pełna regresja zamrożonego553, 23.10.2026

273CPU+101GPU:374PASS/0FAIL, source_changed=false. Ponownie sprawdzono553 źródła i960 hashów dowodów w374 częściach. Trzy komunikaty silnika odpowiadają wyłącznie celowym próbom uszkodzonego JSON/CFG i duplikatu ID42; stosy i asercje zachowania danych sprawdzone, brak SCRIPT ERROR. Wynik dotyczy553; późniejszym555/561 nie przypisuje się tej macierzy. [Odbiór](output/resume-2026-10-23-reset20-coherent553-full-acceptance.json).

<!-- reset20-full553:end -->


<!-- reset20-map-layouts:begin -->

### M7 — wybierany archipelag pięciu wysp, 23.10.2026

Menu oferuje dotychczasową Jedną wyspę oraz autorski Archipelag -5 wysp. Wybrany profil przechodzi przez generowanie, zweryfikowane szczegóły zapisu, Load i rzeczywisty restart. Starszy zapis bez profilu zachowuje domyślną pojedynczą wyspę.20 dawnych ziaren daje dokładnie te same sygnatury terenu/zasobów/bazy; nowy profil ma20 podpór i pięć oddzielnych mas. Kandydat561:11CPU+6GPU,20 naturalnych startów/80 rzeczywistych ruchów oraz dwie opłacone gospodarki archipelagu PASS. Główna integracja4CPU+4GPU PASS. [Zakres](docs/world/MAP_LAYOUTS.md), [odbiór](output/resume-2026-10-23-reset19-archipelago-acceptance.json). Kilka osad, biomy, pełne partie i cały M7 pozostają otwarte.

<!-- reset20-map-layouts:end -->


<!-- reset21-siege:begin -->

### M7/M2 — mapa przesmyku i wolne miejsce dostawy, 23.10.2026

Trzeci autorski profil `siege.v1` udostępnia dwie wyżyny połączone wąskim przesmykiem, osadę na zachodzie i zwykłe podejście przeciwnika ze wschodu. Wybór, zapis/odczyt i restart zachowują profil.20 naturalnych startów i80 ruchów Jolt przy prędkości1.5/czasie1 PASS;20 rzeczywistych ścieżek przeciwnika przekracza przesmyk. Dwie opłacone pierwsze gospodarki oblężeniowe PASS. Osiem pełnych generacji dwóch wcześniejszych profili zachowało dokładne sygnatury.

Dostawca przed zabraniem składnika preferuje osiągalne, wolne stanowisko pracy; dotychczasowe ustępowanie pozostaje rozwiązaniem zapasowym. Test25 kontroli odtwarza dwie czerwone blokady. Kandydat566:15CPU+6GPU i20 gospodarek pojedynczej wyspy/697 kontroli PASS; integracja główna6CPU+3GPU PASS. Zachowano formatowanie JSON użytkownika przy identycznych danych. [Odbiór](output/resume-2026-10-23-reset20-siege-layout-acceptance.json). Pełne20 gospodarek archipelagu nadal otwarte; nie jest to dowód wygranej Invasion ani balansu. Biomy, kilka osad i cały plan pozostają otwarte.

<!-- reset21-siege:end -->


<!-- reset21-status:begin -->

### M8 — zwijane informacje z widocznymi licznikami, 23.10.2026

Normalna rozgrywka domyślnie pokazuje krótszy panel informacji. Przycisk Rozwiń informacje odsłania pełne wskazówki; Zwiń informacje przywraca skrót. Liczniki materiałów, zdrowie kryształu, przeciwnicy i faza pozostają widoczne przy szerokim widoku. Wąski ekran zachowuje podpowiedzi i dotychczasowe dopasowanie. Kliknięcia panelu nie przechodzą do świata.

Kandydat2CPU+8GPU, ręczny przegląd natywnego obrazu oraz integracja główna2CPU+2GPU PASS/566. Rzeczywiste gesty sprawdzono przy czterech skalach UI. [Odbiór](output/resume-2026-10-23-reset20-status-panel-acceptance.json). Pełna wcześniejsza macierz374 dotyczy553; nowa macierz386 działa na zamrożonym566 przed tą zmianą UI i ma odrębny zakres.

<!-- reset21-status:end -->


<!-- reset21-release566:begin -->

### M11 — lokalny Windows z trzema mapami i zwijanym panelem, 23.10.2026

Gotowy release566 zawiera Jedną wyspę, Archipelag i Przesmyk oraz zwijany panel informacji. Rzeczywisty exe/PCK zaliczył41 kontroli CPU i45 GPU, w tym generowanie trzech profili, zapis/odczyt oraz restart. Audyt324 wpisów zwykłego PCK wykluczył instrumentację testową. Dwanaście klatek zwykłego uruchomienia zapisano niezależnie; końcowy obraz menu sprawdzono wizualnie.

[Uruchamialny Windows](output/builds/windows/reset21-windows570-v1/game/Blockhold.exe), [ZIP](output/builds/windows/reset21-windows570-v1/reset21-windows570-v1.zip), [odbiór](output/resume-2026-10-23-reset20-windows566-release-acceptance.json). Poprawka walidatora wykopu568 pozostaje osobnym kandydatem i nie należy do tego wydania. Test drugiego komputera, pełne partie i cały plan pozostają otwarte.

<!-- reset21-release566:end -->


<!-- reset21-excavation-return:begin -->

### M7/M11 — powrót z wykopu i40 pierwszych gospodarek, 23.10.2026

Odczytowy plan pierwszego wydobycia kamienia wymaga drogi z sąsiedniego stanowiska do wszystkich cywilów po usunięciu dwóch podpór gleby. Na77777 poprzedni plan usuwał jedyny most do osady. Cztery czerwone drogi odtworzono, a wszystkie10 kontroli przeszło po poprawce. Generator, zasoby, prędkość i zwykłe rozkazy pozostały bez zmian.

Kandydat568:8CPU+3GPU oraz20 pojedynczych wysp i20 archipelagów PASS. Główna integracja3CPU+2GPU PASS. To same pierwsze Cieśle i partie dwóch desek, a nie pełne zwycięstwa Invasion. [Odbiór](output/resume-2026-10-23-reset21-excavation-return-acceptance.json). [Pomiary42 gospodarek](docs/economy/NATURAL_START_ECONOMY.md) dodają dwie próby przesmyku na dokładnie tych samych568 źródłach; mediana czasu sesji:39.02s pojedyncza wyspa,37.95s archipelag,36.13s przesmyk przy zaledwie2 próbach. Walidator udostępnia dowód narzędziom; nie odrzuca ani nie przerabia mapy gracza.

<!-- reset21-excavation-return:end -->


<!-- reset21-anvil-conservation:begin -->

### M0 — rzeczywisty bilans rudy w transporcie, 23.10.2026

Natywna kontrola Kowadła widziała59 rud na paletach, podczas gdy oryginalną sześćdziesiątą niósł cywil do automatycznie zleconego miecza. Odtworzono parę udanej i nieudanej próby na tym samym zamrożonym566; utraty materiału nie było. Test liczy teraz oryginalne niezużyte ID w magazynie, ładunkach i dostarczonych składnikach, pomijając tokeny rezerwacji oraz zużyty wkład. Dokładne wymaganie60 rud/12 paliw i końcowe zużycie91 surowców zachowano.

Rzeczywisty zapis porażki:5 kontroli PASS, kandydat3CPU+1GPU i główna integracja1CPU+1GPU PASS/568. Kod gry bez zmian. [Odbiór](output/resume-2026-10-23-reset21-anvil-conservation-acceptance.json), [klasyfikacja i obie próby](output/reset21-anvil-transport-classification.json). Starsza niepełna macierz566 zachowuje108CPU PASS i32GPU, w tym tę jedną porażkę fixture; nie otrzymała pełnego PASS.

<!-- reset21-anvil-conservation:end -->


<!-- reset21-version570:begin -->

### M11 — widoczna wersja0.1.0-dev i opis zmian w pakiecie, 23.10.2026

Menu czyta numer rozwojowy z metadanych projektu. Nazwa aplikacji i katalog danych użytkownika pozostały takie same. Kandydat570:4CPU+4GPU, przegląd obrazu i integracja2CPU+2GPU PASS. Rzeczywisty Windows exe/PCK zaliczył42CPU+46GPU; zwykły pakiet324 wpisów nie zawiera instrumentacji, a12 klatek zwykłego uruchomienia potwierdza widoczny numer wersji. ZIP zawiera zweryfikowany opis zmian. Numer aplikacji jest oddzielny od wersji Godota i referencji Castle Story; zasoby PE pozostają oryginalnym szablonem eksportu.

[Uruchom Windows](output/builds/windows/reset21-windows570-v1/game/Blockhold.exe), [ZIP0.1.0-dev](output/builds/windows/reset21-windows570-v1/reset21-windows570-v1.zip), [opis zmian](docs/project/CHANGELOG.md), [odbiór](output/resume-2026-10-23-reset21-windows570-release-acceptance.json). Pełna macierz389 standardowych zestawów działa osobno na zamrożonym570; nie ma jeszcze pełnego wyniku. Test drugiego komputera i cały plan pozostają otwarte.

<!-- reset21-version570:end -->


<!-- reset21-natural-defender:begin -->

### M11 — pierwszy obrońca z naturalnych surowców, 23.10.2026

Wybrana naturalna mapa siege.v1/12345 ukończyła100 kontroli przy prędkości1.5 i czasie1: drewno i kamień, opłacony Cieśla, dodatkowy kamień i ruda, Kuźnia, stojak, dwie opłacone palety z filtrami, rzeczywisty transport i produkcja miecza. Zwykły rozkaz przezbrojenia przekazał pierwotnemu cywilowi dokładnie opłacony mieczID249. Cztery postacie zachowały100HP; końcowy zapis ma jednego rycerza i trzech cywilów oraz jedną pozostałą kłodę. Komunikat NO_WAREHOUSE został sprawdzony przed legalnym rozwiązaniem blokady przez budowę magazynów.

Pierwsze deski po48.62s, pierwszy rycerz po342.52s czasu sesji w tej jednej próbie Sandbox. To nie pomiar Castle Story, gracza ani gwarancja balansu Invasion. [Odbiór dokładnego568](output/resume-2026-10-23-reset21-natural-defender-playtest-acceptance.json), [końcowy bilans i obraz](output/reset21-natural-defender-final-ledger-proof.json), [natywny obraz](output/reset21-natural-first-defender.png). Osobny pełny playtest Invasion zakończył się naturalną porażką strategii jednego rycerza; opisano go poniżej.

<!-- reset21-natural-defender:end -->


<!-- reset21-natural-invasion:begin -->

### M11 — rzeczywisty wynik naturalnej Invasion, 23.10.2026

Prywatny playtest572 z niezmienionym kodem gry570 wykonał zwykłe wydobycie, produkcję, transport, przezbrojenie i obronę jednym opłaconym rycerzem. Reguły pozostały domyślne:300s przygotowania,60s przerw i fale2/4/6; czas1, prędkość cywili1.5. Pierwszy rycerz powstał po327s sesji. Ta strategia przegrała pierwszą falę po397.18s: pojawiło się2 wrogów,1 pokonano, kryształ stracił100HP.

108 kontroli PASS obejmuje rzeczywisty ekran wyniku, walidację i odczyt końcowego stanu z opłaconym wyposażeniem oraz prawdziwymi pokwitowaniami fal. To udana kontrola przepływu gry zakończonej porażką, a nie zwycięstwo lub ogólny werdykt balansu. [Dane i odbiór playtestu](output/resume-2026-10-23-reset21-natural-invasion-playtest-acceptance.json). Pierwszą nieudaną wersję kontroli zegara zachowano; poprawiona sprawdza sumę upływu i pozostałego czasu, bez wymuszania zatrzymania normalnych klatek. Osobna próba większej obrony trzema opłaconymi mieczami pozostaje w toku. Testy572/573 są prywatne; główny projekt i wydanie pozostają570.

<!-- reset21-natural-invasion:end -->


<!-- reset24-release-current:begin -->

### Bieżące lokalne wydanie588 — 24.10.2026

[Uruchom Blockhold0.1.0-dev](output/builds/windows/reset24-windows588-v1/game/Blockhold.exe), [pobierz lokalny ZIP](output/builds/windows/reset24-windows588-v1/reset24-windows588-v1.zip), [odbiór rzeczywistego exe/PCK](output/resume-2026-10-24-reset24-windows588-release-acceptance.json).

Pakiet obejmuje poprawki zachowania materiałów przy zamykaniu sceny, ponownego wyboru dojścia do zarezerwowanego materiału i dostępnych miejsc walki grupowej oraz poradnik automatycznego zapotrzebowania stojaka. Rzeczywisty plik wykonywalny zaliczył42 kontrole CPU i46 GPU z generowaniem single/archipelago/siege oraz Save/Load i restartem. Osobny zwykły PCK ma326 wpisów bez testów i instrumentacji; uruchomiono12 klatek menu i obejrzano końcową. ZIP40 372 355 bajtów, SHA256 `4b9875346cd817d9a17212c9de04f41d8554a59ebc7d5981b89a545be0c99c30`.

To lokalna walidacja GTX1650/D3D12; test drugiego komputera i naturalne zwycięstwo pozostają otwarte. Pełna macierz404 dla588 jest przygotowana w kolejce za działającą zamrożoną395 dla579. Dawne wydania i ich raporty zachowano; wcześniejsze wzmianki „aktualne” są zapisami poprzednich okien. Domyślne przygotowanie nadal300s, przerwy60s, fale2/4/6.

<!-- reset24-release-current:end -->


<!-- reset25-release-current:begin -->

### Bieżące lokalne wydanie592 — Trzymaj pozycję, 24.10.2026

[Uruchom Blockhold0.1.0-dev](output/builds/windows/reset25-windows592-v2/game/Blockhold.exe), [lokalny ZIP592](output/builds/windows/reset25-windows592-v2/reset25-windows592-v2.zip), [odbiór rzeczywistego exe/PCK](output/resume-2026-10-24-reset25-windows592-release-acceptance.json).

Nowa postawa pozwala kończyć rozpoczęty krok i walczyć w obecnym zasięgu bez pościgu. Trwały rozkaz, prawdziwe wyposażenie i przycisk mają osobny odbiór6CPU+2GPU w projekcie; ten pakiet odpowiada dokładnie592 źródłom. Rzeczywisty exe przeszedł42CPU+46GPU z generowaniem trzech profili map, Save/Load i restartem. Zwykły PCK ma328 wpisów bez instrumentacji i testów;12 klatek menu zweryfikowano, ostatnia jest identyczna z wcześniej obejrzanym menu. ZIP40 374 668 bajtów, SHA256 `f317821e25452bfcbc3220648d56acbbb0034e0d30ccae1c57cb8651c655455f`.

Wydanie powstało z czystego drzewa bez cache. Pierwszy V1 zachowuje rzeczywistą porażkę pierwszego importu WAV. Poprawiony builder ponawia wyłącznie rozpoznaną sygnaturę brakujących loaderów muzyki, po weryfikacji wygenerowanych remapów/cache, i wymaga całkowicie czystego drugiego przebiegu. Prawdziwy błędny skrypt został odrzucony bez ponawiania. [Dowód naprawy eksportu](output/resume-2026-10-24-reset25-cold-import-acceptance.json). Silnik i zainstalowane szablony pozostały niezmienione.

Weryfikacja jest lokalna GTX1650/D3D12; test drugiego komputera i naturalne zwycięstwo pozostają otwarte. Domyślne przygotowanie300s, przerwy60s, fale2/4/6 pozostały takie same. Starszy592V1 oraz pakiety588/579 i wcześniejsze zachowano.

<!-- reset25-release-current:end -->


Aktualna implementacja opcjonalnego Treningu po reorganizacji skryptów: [profil i stan walidacji](docs/project/TRAINING_PROFILE.md), [pierwsza partia](docs/project/PIERWSZA_PARTIA_TRENING.md). Obecnie obowiązuje ograniczenie użytkownika do testów CPU; historyczny pakiet Windows592V2 nie zawiera tej nowej integracji.
