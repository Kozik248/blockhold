# Blockhold — audyt projektu i plan dojścia do pełnej gry

Data: **11 października 2026**. Audyt źródeł: commit **412e63f**, czysty katalog roboczy przed rozpoczęciem. Silnik uruchomiony podczas audytu: **Godot 4.7.2 / Jolt**; renderowanie: **Forward+ / D3D12, GeForce GTX 1650**.

**Realizacja planu:** BH-000 ukończony; BH-001 rozpoczęty; BH-002–007 wdrożone w opisanym zakresie. Aktualny raport i dalsze
zadania znajdują się w [sekcji 12](#12-realizacja-planu). Poniższy audyt pozostaje
historycznym punktem startowym, nie opisem zmian wykonanych po commicie 412e63f.

## Bieżący priorytet wdrożenia — 5 listopada 2026

Prace skupiają się na dwóch trybach jednoosobowych. Sandbox ma zapewniać swobodną budowę i sprawną gospodarkę. Invasion (obrona kryształu) ma zapewniać czytelne przygotowanie, obronę i zbalansowane fale, również w profilu Trening. W obu trybach priorytetem są pełne rozgrywki na docelowych mapach, niezawodny zapis i odczyt, czytelny interfejs i wydajność większych osad.

Kooperacja, PvP i pozostałe tryby są odłożone do odrębnej decyzji. Poniższe etapy nadal opisują docelowy zakres projektu.

## 1. Ocena aktualnego stanu

**Blockhold jest zaawansowanym prototypem technicznym z działającą gospodarką i podstawami walki. Nie ma jeszcze kompletnej rozgrywki odpowiadającej Castle Story.** Największy brak to połączenie istniejących systemów w scenariusze z celami, przeciwnikami, rozwojem i zakończeniem. Kolejne duże obszary to sterowanie armią, zawartość, podbój, oprawa oraz multiplayer.

Nie trzeba zaczynać od nowa. Warto zachować teren wokselowy, chunkowanie, nawigację, rezerwacje surowców, fizyczną logistykę, prefabowy katalog i zabezpieczenia zapisu. Rozbudowa wymaga jednak usunięcia kilku ograniczeń danych i wydzielenia odpowiedzialności z największych skryptów.

### Co zostało sprawdzone

- Źródła, sceny, konfiguracja projektu, dokumentacja i dostępne testy. Repozytorium zawiera **40 skryptów `.gd` i 70 zestawów `*_test.gd`**.
- Świeże wykonanie 62 zestawów headless oraz automatyczny start i render aktualnego menu, świata i katalogu budowy na rzeczywistym GPU. Wyniki końcowe znajdują się w sekcji 11 i pliku `output/audit-2026-10-11.json`.
- Porównanie zakresu z oficjalnym opisem gry i komunikatami Sauropod Studio. Przyjęty punkt odniesienia: **Castle Story 1.1.10a**, z funkcjami wcześniejszych aktualizacji.
- To nie był ręczny wielogodzinny playtest ani pomiar FPS rozbudowanej bazy. Zrzuty historyczne i liczby PASS w README są wcześniejszą dokumentacją; nie zastępują wyników tego audytu.

### Stan systemów

| Obszar | Co rzeczywiście istnieje | Co trzeba uzupełnić |
|---|---|---|
| Świat | Proceduralna latająca wyspa, ziemia, kamień, ruda, drzewa, seed, chunki 16³ | Większe mapy, archipelagi, ręcznie projektowane mapy, biomy, złoża i punkty strategiczne |
| Destrukcja | Usuwanie wokseli, BFS połączenia z podporami, zawalenia, pula fizycznego gruzu | HP budowli, obrażenia zależne od materiału, eksplozje, zachowanie obiektów dynamicznych przy zawaleniu |
| Budowanie | 7 prefabów: mały blok, cegła 2×1×1, schody, magazyn, stojak, pień cieśli, kuźnia; obrót, duchy, przeciąganie linii i mosty | Rozbudowany zestaw kształtów, konstrukcje drewniane, drzwi, bramy, mosty linowe, pułapki, biblioteka projektów |
| Kopanie | Pojedyncze kopanie, trwałe flagi kamieniołomu, limity pracowników, naturalna spirala schodów | Tunele, obszarowe ścinanie/zbieranie/sprzątanie, filtry surowców, priorytety i wstrzymywanie zadań |
| Pracownicy | Autonomiczna praca, transport, rezerwacje, reakcja na utratę podpory i zagrożenie | Zaznaczanie jednostek, rozkazy grupowe, lokalne omijanie jednostek, przydziały i pełne diagnozy bezczynności |
| Magazyny | Fizyczne stosy, 4 sztuki jednego typu na paletę, kolizja wpływa na przejście | Filtry, limity docelowe, zapasy dla warsztatów, zarządzanie dużą liczbą magazynów |
| Produkcja | Kłody → deski; ruda + deska → miecz; automatyczne zależności i dostawa do stojaka | Pełny katalog surowców i receptur, kolejkowanie ilości, produkcja ciągła, wyposażenie innych klas |
| Populacja | 4 cywilów na starcie; przyzwanie za rudę; awaryjny cywil po utracie wszystkich | Energia kryształów/shardów, właściciele i przejmowanie, rozwój populacji zgodny z trybem |
| Wojsko | Cywil i rycerz; fizyczne pobranie miecza; automatyczna obrona w promieniu 8 m | Pozostałe klasy, dystans, amunicja, pancerz, leczenie, postawy, ręczne cele, powrót do pracy |
| Przeciwnicy | Jeden typ wroga, dojście do kryształu, niszczenie przeszkód i walka wręcz | Zróżnicowani Corruptroni, grupowe ataki, obrona/ekspansja, kompozycje fal, bossowie i trudność |
| Przebieg gry | Menu, nowa gra, pauza, ustawienia, porażka po zniszczeniu kryształu, restart | Wybór trybu/mapy, faktyczne fale, zwycięstwo, wyniki, samouczek i balans partii |
| Zapis | ZSTD, hash, walidacja, plik tymczasowy i kopia; świat, jednostki, ładunki, budowy i flagi | Trwała intencja wszystkich zadań/produkcji/rozkazów, sloty, autosave, migracje, nowe systemy |
| Interfejs | Kamera RTS, katalog z ikonami, narzędzia, panel flag i informacje o gospodarce | Minimapka, mgła wojny, selekcja i inspektory, kolejki, skróty, czytelne powiadomienia |
| Oprawa | Oświetlenie, SSAO, mgła, kurz, błyski i prosta animacja ruchu/pracy | Modele postaci z rigami, pełne animacje, roślinność i materiały, muzyka, głosy i właściwe próbki audio |
| Multiplayer / edytor | Brak zaimplementowanych systemów | Fakcje, synchronizacja, lobby, kooperacja/PvP, edytor świata, import/export i zawartość społeczności |

## 2. Konkretne ograniczenia obecnego kodu

1. **Nowa gra jest gospodarcza, bez aktywnego zagrożenia.** `scenes/main.tscn` wybiera `preset = 7`. W `voxel_world_manager.gd:610` spawner jest włączany tylko dla demonstratorów 4 i 5. GPU potwierdziło czterech pracowników, zero wrogów i `spawning=false`. Klawisz P umożliwia ręczne włączenie, ale nie tworzy pełnego trybu Invasion.
2. **Nie ma wygranej ani struktury partii.** `game_flow_manager.gd:7` obsługuje RUNNING, PAUSED, GAME_OVER i TRANSITIONING; porażka jest podpięta do kryształu. Nie istnieje menedżer celów, zwycięstwo ani podbój.
3. **Spawner jest PoC.** `enemy_spawner.gd:3–9` definiuje jednego wroga co 15 sekund i limit 8. Brakuje numerów fal, składu, faz przygotowania i przerw.
4. **Sterowanie wojskiem zastępują automatyczne wybory.** `voxel_world_manager.gd:1337` przezbraja pierwszego dostępnego cywila. Rycerz sam szuka przeciwników. Nie ma systemu zaznaczania, fakcji ani poleceń dla wskazanej grupy.
5. **Zasoby są zbyt mocno związane z ID wokseli.** `debris_block.gd:7` ma 5 typów zasobów. `BlockDefinition` ogranicza receptury do indeksów 0–4, a `BlockCatalog.RESOURCE_TO_MATERIAL` mapuje je na ID terenu/bloków. To utrudnia dodanie metalu, tkaniny, liny, szkła, materiałów wybuchowych i zestawów klas.
6. **Crafting ma dobry fundament, ale wąski model.** Receptury są pobierane z prefabów, jednak `task_manager.gd:372` rozróżnia zadania CRAFT_SWORD i CRAFT_PLANKS; zwykły system Recipe/ProductionOrder powinien obsługiwać dowolny produkt, ilość i tryb produkcji.
7. **Zapis zachowuje materiały, lecz nie wszystkie polecenia.** `task_manager.gd:256–286` celowo pomija kolejkę i rezerwacje. Przy odczycie odtwarza BUILD, HAUL i SUPPLY_RACK, a flagi kopalni osobno. Ręczne CHOP_TREE, CRAFT i SUMMON nie mają trwałego rekordu intencji. Składniki w toku wracają jako zasoby. To bezpieczne gospodarczo, lecz niewystarczające do kontynuowania całej partii.
8. **Wytrzymałość budowli nie jest systemem obrażeń.** `enemy_ai.gd:430` po czasie żąda usunięcia wskazanego wokselu. To nie daje zróżnicowania drzwi, murów, broni i oblężeń. Obecny BFS mierzy połączenie z kotwicą, nie naprężenia; nie należy traktować go jako symulacji nośności.
9. **Skala świata jest stała.** `structural_integrity_manager.gd:9–13` ustala 64×48×64; indeksowanie, nawigacja i walidacja są od tego zależne. Renderowanie jest chunkowe, ale dane świata nadal są jednym skończonym wolumenem.
10. **Optymalizacje przesuwają również opóźnienia.** Chunki i BFS korzystają z wątków; wyszukiwanie ścieżek A* pozostaje synchroniczne. `find_path()` zwraca pustą ścieżkę w trakcie dużej aktualizacji grafu. Historyczny benchmark 2048 edycji rozkładał nawigację na 209 klatek. Trzeba mierzyć czas reakcji AI, nie tylko koszt pojedynczej klatki.
11. **Postacie i dźwięki są nadal zastępcze.** Modele jednostek to kapsuły; ruch/praca używają prostych transformacji. Audio ma cztery proceduralne placeholdery. Nie znaleziono modeli postaci, gotowych próbek `.ogg/.wav`, eksportu produkcyjnego ani CI w repozytorium.
12. **Ryzyko kosztownej rozbudowy skupia się w kilku plikach.** `voxel_world_manager.gd` ma 2843 linie, `worker_ai.gd` 1750, `task_manager.gd` 1300. Rozdzielać je przy dodawaniu konkretnych funkcji, zachowując istniejące testy.

## 3. Co oznacza „bardzo szczegółowe odtworzenie”

Docelowy zakres obejmuje budowanie i destrukcję, fizyczną logistykę, gospodarkę i populację, komplet klas i przeciwników, pełne sterowanie RTS, Sandbox/Invasion/Conquest, mapy i oprawę, kooperację/PvP oraz edytor i projekty wielokrotnego użytku. Oficjalny opis potwierdza wyspy, katapulty, pułapki, destrukcję, multiplayer i edytor. [Castle Story — opis wydawcy](https://store.steampowered.com/app/227860/Castle_Story/)

Aktualizacja 1.1 opisuje klasy Archer, Halberdier, Knight, Arbalist, Artificer i Alchemist, powrót żołnierzy do pracy, kolejki produkcji, minimapkę, samouczek i line of sight. To szerszy zakres niż obecne CIVILIAN/KNIGHT. [Oficjalna aktualizacja 1.1](https://store.steampowered.com/news/posts/?appids=227860&enddate=1516389381)

Późniejsze aktualizacje dodają m.in. bibliotekę blueprintów, zimowy biom, warianty drzwi i dekoracji; rozwijają ekspansję/obronę Corruptronów oraz automatyczne ładowanie katapult. [Oficjalne komunikaty 1.1.7–1.1.10a](https://steamcommunity.com/app/227860/allnews/)

**Pierwszym zadaniem produkcyjnym powinien być rejestr zgodności z referencją.** Dla każdej funkcji zapisać: wersję referencyjną, zachowanie, dane, dowód (własna obserwacja w grze lub komunikat), status Blockhold i test akceptacyjny. Parametry niepotwierdzone oznaczać jako „do pomiaru”, zamiast ustalać je z pamięci.

| Rejestr | Dane do zebrania |
|---|---|
| Bloki i konstrukcje | Obrys, siatka/obrót, koszt, HP, dostęp pracownika, podparcie, przechodzenie, salvaging |
| Surowce i produkcja | Źródło, wielkość dropu, pojemność noszenia/stosu, stacja, wejścia/wyjścia, czas, zamówienia |
| Pracownicy i zadania | Przydział, priorytet, przerwania, reakcja na pełny magazyn/brak drogi/brak składników, wznowienie |
| Klasy i broń | HP, pancerz, regeneracja, prędkość, obrażenia, zasięg, kadencja, pocisk, amunicja, postawy |
| Przeciwnicy | Typy, role, dobór celu, ataki specjalne, obrażenia budowli, łup, zachowania grupowe |
| Kryształy i tryby | Energia, przyzwanie, przejęcie, właściciele, fale, poziomy trudności, wygrana/przegrana |
| UI, mapa i audio | Gesty, hotkeye, panele, tooltipy, minimapka, widoczność, animacje, dźwięki i muzyka |

Wierność liczyć per funkcja i zachowanie. Nie wyprowadzać procentu ukończenia z liczby skryptów ani liczby PASS.

## 4. Kolejność prac i warunki ukończenia etapów

### M0 — Specyfikacja referencji i mierzalny punkt startowy

**Priorytet P0. Wielkość: mała/średnia.**

- Przygotować powyższy rejestr, listę funkcji wymaganych dla wersji 1.0 Blockhold oraz osobny wykaz parametrów do pomiaru.
- Doprowadzić istniejącą regresję do zielonego stanu: zaktualizować nieaktualne fixture'y i założenia wejścia/pollingu, a testy ruchu wykonać na rzeczywistych krokach fizyki. Nie usuwać asercji, dopóki nowe próby nie potwierdzą tego samego kontraktu. Cztery obecne czerwone zestawy opisano w sekcji 11.
- Ustalić reprezentatywne mapy i profil sprzętowy; przygotować wspólne uruchamianie testów z timeoutem i raportem. Rozdzielić testy CPU/headless, GPU i długie scenariusze.
- Oddzielić demonstratory klawiszy 1–8, Shift+LPM, P/K i Home od sterowania normalną partią; narzędzia debug zostawić w jawnie włączanym trybie deweloperskim.
- Wyznaczyć granicę poleceń symulacji (`GameCommand`), stabilne ID encji, seed RNG i fakcję. Nowe rozkazy mają przechodzić przez tę granicę; to przygotowanie do odtwarzania i sieci.

**Ukończenie:** istnieje zamknięta lista zakresu, powtarzalny raport testów i rozdzielone uruchomienie demonstratorów oraz normalnej gry. Każda nowa funkcja ma test akceptacyjny przed implementacją.

### M1 — Jedna kompletna partia Invasion

**Priorytet P0. Wielkość: średnia. Zależy od M0.**

- Dodać `GameSession`, `ModeRules`, konfigurację startu i wybór Sandbox / Invasion. Sandbox jawnie wyłącza wrogów; Invasion uruchamia określone reguły zagrożenia.
- Zastąpić timer spawnera `WaveDirector`: przygotowanie, fala, oczekiwanie na jej rozstrzygnięcie, przerwa, finał. Definicja fali określa skład, punkty wejścia i tempo spawnów.
- Dodać zwycięstwo, porażkę, statystyki partii i czytelny licznik czasu/fali.
- Zweryfikować startowe zasoby i dostępność gospodarki na mapach testowych. Dopasować czas pierwszego ataku do realnego czasu przygotowania obrony.
- Zapisywać etap partii, zegary, seed i stan fal.

**Ukończenie:** świeża gra pozwala samodzielnie wydobyć materiały, rozwinąć bazę, uzbroić obrońców, przeżyć zestaw fal i zobaczyć wynik. To samo można wykonać po Save/Load. Bez ręcznego P, K, darmowych przedmiotów i resetów Home. Pierwszy scenariusz może korzystać z obecnych jednostek; pełny katalog dochodzi w M5.

### M2 — Trwałe intencje i kontrola jednostek

**Priorytet P0/P1. Wielkość: duża. Zależy od M1.**

- Zapisywać trwałe `TaskIntent` i `ProductionOrder`: cel/strefa, ilość, priorytet, aktywność, wykonany postęp. Rezerwacje i bieżące ścieżki nadal odtwarzać po wczytaniu.
- Dodać selekcję kliknięciem/prostokątem, Shift, grupy, panel jednostek i zaznaczanie po klasie. Rozkazy: ruch, zatrzymanie, obrona, atak, attack-move i powrót do pracy.
- Przezbrajać wybrane jednostki, rezerwując rzeczywiste wyposażenie; umożliwić jego odłożenie i odzyskanie cywila.
- Dodać miejsca docelowe dla grup, lokalne omijanie i reguły ciasnych przejść. Częściowo aktualizowany graf ma oznaczać „czekam na nawigację”, a nie trwałe „brak drogi”.
- Wyświetlać przyczynę blokady: niedostępny cel, pełny magazyn, brak składnika, brak stacji, brak bezpiecznego dojścia.

**Ukończenie:** grupa przechodzi przez bramę i po schodach, zajmuje dostępne miejsca i wykonuje wskazane rozkazy. Po odczycie zachowuje zamiar, a ręczna produkcja/ścinanie/przyzwanie nie znikają. Śmierć, anulowanie i zniszczenie celu zwalniają rezerwacje bez duplikacji zasobów.

### M3 — Ogólny model gospodarki i zadania obszarowe

**Priorytet P1. Wielkość: duża. Zależy od M2.**

- Oddzielić `ResourceDefinition`, `ItemDefinition`, `RecipeDefinition` i `EquipmentDefinition` od ID wokseli. Istniejące bajtowe ID pozostawić stabilne; migrację formatu zapisu zaprojektować przed zmianą danych.
- Uogólnić crafting. Obsłużyć dowolne wejścia/wyjścia, liczbę partii, kolejkę, produkcję ciągłą/limit docelowy, anulowanie i zwrot niewykorzystanych materiałów.
- Uzupełnić łańcuchy materiałów i warsztatów według rejestru referencji: obróbka kamienia/metalu, rośliny i produkty włókiennicze, szkło, wyposażenie, amunicja i materiały wybuchowe. Dokładne koszty/czasy najpierw zmierzyć.
- Rozszerzyć flagi o ścinanie, zbieranie, transport/sprzątanie i tunele; dodać włączanie/wyłączanie typów surowców, limity pracowników, priorytety i pauzę.
- Wprowadzić filtry magazynów, obsługę pełnej pojemności, wskaźniki zapotrzebowania oraz odkładanie ładunku bez utraty przedmiotu.

**Ukończenie:** kilka warsztatów i kilkudziesięciu pracowników równolegle realizuje produkcję wieloetapową. Usunięcie stacji, pełne magazyny, niedostępny surowiec i odczyt zapisu nie powodują utraty, podwojenia ani nieskończonej rezerwacji materiałów. Nowa receptura nie wymaga nowej gałęzi w WorkerAI.

### M4 — Pełne narzędzia budowania i infrastruktura zamku

**Priorytet P1. Wielkość: duża. Zależy od M2 i podstaw M3.**

- Rozbudować edycję blueprintów: obszary/warstwy, ściany, zaznaczenie, przeniesienie/obrót/duplikowanie grupy, anulowanie i undo/redo planowania.
- Dodać rozbiórkę jako pracę cywilów i jasno określić odzysk materiałów. Odróżnić ją od natychmiastowego debugowego usuwania.
- Wprowadzić kształty według referencji: cegły, schody i narożniki, rampy, blanki, łuki, kolumny, podłogi/belki i dekoracje.
- Dodać drzwi/bramy i mosty linowe jako obiekty z własnym stanem i profilem przejścia. Obecne metadata przeszkody i schody jednego ID nie wystarczą do wszystkich kształtów.
- Uzupełnić planowanie kolejności budowy i dojście do wyższych poziomów. Pokazać, dlaczego projekt nie może być wykonany.
- Dodać bibliotekę blueprintów z zapisaniem układu, kosztem, obrotem i podglądem całej konstrukcji.

**Ukończenie:** gracz projektuje wielopiętrowy zamek, bramę i most; pracownicy realizują konstrukcję bez ręcznego dostawiania się i uwięzienia. Zapisany projekt da się obrócić i odtworzyć na innej mapie. Zniszczenie podpory aktualizuje fizykę, dostęp i zadania.

### M5 — Pełna walka, klasy i oblężenia

**Priorytet P1. Wielkość: bardzo duża. Zależy od M3/M4.**

- Wydzielić model walki, wyposażenia i wybierania celów z WorkerAI; rozdzielić stan pracy, ruchu, wyposażania i walki.
- Dodać klasy według tabeli referencji: rycerz, łucznik, halabardnik, kusznik, alchemik i artificer. Rozróżnić ich role przez parametry, sprzęt i zachowanie.
- Implementować pociski, line of sight, osłony, pancerz, obrażenia typowane, leczenie/regenerację, amunicję i postawy.
- Dodać HP budowli, odporności, eksplozje, pułapki i katapulty. Ładowanie amunicji musi być zadaniem logistycznym; strzelanie i celowanie zgodne z wybraną wersją referencji.
- Uzupełnić katalog przeciwników; Biftron i Warlock wymagają własnych ataków i ról, a nie tylko większego HP. Grupowe AI wybiera cele, reaguje na dostęp i broni punktów.
- Rozszerzyć WaveDirector o kompozycje i poziomy trudności; sprawdzić, czy mury, wysokość i ustawienie obrońców faktycznie zmieniają wynik walki.

**Ukończenie:** działają starcia mieszanych klas, obrona na murach i oblężenia. Pociski nie przenikają osłon, eksplozje zmieniają teren/budowle w przewidywalny sposób, wyposażenie i amunicja pozostają fizycznymi zasobami. Wszystkie te stany przechodzą Save/Load.

### M6 — Kryształy, energia, terytorium i Conquest

**Priorytet P1. Wielkość: duża. Zależy od M2/M5.**

- Dodać `Faction`, właścicieli kryształów/shardów, energię, reguły populacji, przejmowanie i obiekty służące utrzymaniu kontroli.
- Zastąpić jedną stałą bazę siecią punktów strategicznych. Rozdzielić neutralne, własne i skorumpowane punkty oraz ich źródła spawnów.
- Dodać mgłę wojny i eksplorację; widoczność ma kontrolować informacje i wybór celów, także po zapisie i w multiplayerze.
- Wprowadzić AI obrony, ekspansji i ataku oraz rzeczywiste warunki zwycięstwa Conquest. Parametry trybu definiować oddzielnie od Invasion.
- Dodać scenariusze wielofrakcyjne i pełne reguły dodatkowych trybów, jeśli rejestr 1.0 obejmuje Grab the Gems oraz warianty.

**Ukończenie:** da się rozegrać podbój z ekspansją, utratą i odzyskaniem terytorium. Nowe punkty wpływają na populację i zagrożenie. Wygrana i porażka wynikają z reguł trybu, a AI nie korzysta z informacji poza własną widocznością bez jawnej reguły projektowej.

### M7 — Mapy, duża skala i wydajność całej partii

**Priorytet P1/P2. Wielkość: duża. Projekt danych rozpocząć w M0; wdrożenie zależy od pomiarów M1–M6.**

- Usunąć zależność publicznych API od stałych wymiarów. Wybrać konfigurowalny skończony świat albo magazyn chunków według rozmiarów map z rejestru; nie dodawać nieskończonego świata bez potrzeby.
- Przygotować archipelagi, mosty między wyspami, kilka startów i shardów. Dodać ręczne mapy z czytelnym rozkładem zasobów i tras ataku oraz letni/zimowy biom.
- Zapewnić walidację map: startowe surowce, dojścia, brak nakładających się spawnów, możliwość wygranej i nieodwracalnych pułapek startowych.
- Profilować razem AI, A*, fizykę, meshe, graf i zapis. Przewidzieć kolejkę żądań ścieżek, budżety per klatka i indeksy przestrzenne; wdrażać na podstawie zmierzonych wąskich gardeł.
- Kontrolować zalegające aktualizacje i czas odzyskania działania po zawaleniu, a nie tylko FPS w stanie spoczynku.

**Ukończenie:** co najmniej trzy docelowe mapy, w tym archipelag i mapa oblężeniowa, przechodzą pełne partie i testy obciążenia. Rozmiar nie wymaga zmiany stałych w kilku skryptach.

### M8 — Oprawa, czytelność i samouczek

**Priorytet P1/P2. Wielkość: bardzo duża; prace artystyczne rozpocząć wcześniej, gdy znana jest skala postaci/bloków.**

- Przygotować modele z rigami i animacjami chodzenia, pracy, noszenia, wyposażania, walki, obrażeń, paniki i śmierci. Zsynchronizować kontakt narzędzia/ataku z dźwiękiem i skutkiem.
- Uzupełnić teren, materiały, rośliny, drzewa, wodę/chmury i efekty wymagane przez referencję; zadbać o rozpoznawalność zasobów i klas z wysokości kamery RTS.
- Przebudować HUD wokół minimapy, zasobów, selekcji, zadań, produkcji i ostrzeżeń. Komendy debug usunąć z instrukcji zwykłej gry.
- Dodać ustawienia audio i sterowania, zmianę klawiszy, skalę UI, tooltipy, lokalizację oraz użyteczne potwierdzenia błędów poleceń.
- Zastąpić placeholdery zestawem SFX, głosów i muzyki reagującej na stan partii. Rozróżnić odgłosy materiałów, wyposażenia i ataków.
- Zbudować samouczek prowadzący przez gospodarkę, budowę, uzbrojenie i pierwszą obronę; postęp wynika z działań w świecie.

**Ukończenie:** nowy gracz potrafi ukończyć pierwszą partię bez czytania README. Klasy, ładunki, cele i źródła zagrożenia są widoczne przy normalnym zoomie. UI mieści się w obsługiwanych rozdzielczościach.

### M9 — Kooperacja i PvP

**Priorytet P2, obowiązkowy dla pełnego zakresu. Wielkość: bardzo duża. Zależy od stabilnych M1–M7 i granicy poleceń z M0.**

- Zastosować autorytatywnego hosta/serwer dla świata, jednostek, zadań, kosztów i wyników. Fizycznego Jolta nie opierać na założeniu identycznej symulacji na różnych komputerach.
- Synchronizować polecenia, spawny/despawny, chunkowe zmiany terenu, stany jednostek i kryształów; ograniczyć częstotliwość aktualizacji wizualnych gruzu.
- Dodać lobby, wybór mapy/trybu/fakcji, gotowość, komunikację, rozłączenie, zapis/wczytanie sesji i dołączenie z pełnym snapshotem.
- Ograniczać dane przeciwnika według mgły wojny; sprawdzać koszty i własność rozkazów na hoście.
- Zacząć od kooperacyjnego Sandbox/Invasion, potem Conquest PvP i pozostałych wariantów referencji.

**Ukończenie:** dwa komputery mogą ukończyć partię z jednoczesną budową, transportem, walką i destrukcją. Opóźnienie, ponowne połączenie i odczyt nie duplikują przedmiotów ani nie rozjeżdżają właścicieli/wyniku. Lokalny test dwóch procesów nie zastępuje testu przez sieć.

### M10 — Edytor i wymiana zawartości

**Priorytet P2/P3, obowiązkowy dla pełnego zakresu. Wielkość: duża. Zależy od M4/M7.**

- Dodać edytor terenu: rzeźbienie, materiały, biomy, złoża, roślinność, kryształy i miejsca startowe, undo/redo oraz test mapy.
- Ustalić wersjonowane formaty map, bibliotek budowli i definicji treści, z walidacją przy imporcie.
- Udostępnić lokalny import/export oraz przeglądarkę map/projektów. Integracje platformowe i Workshop realizować po ustabilizowaniu formatu.

**Ukończenie:** użytkownik tworzy archipelag, eksportuje go, a drugi użytkownik może go uruchomić i rozegrać we wszystkich zgodnych trybach. Niekompletne mapy otrzymują konkretne komunikaty walidacji.

### M11 — Wydanie, balans i utrzymanie

**Priorytet P1/P2. Wielkość: duża; regresje, eksporty i balans wykonywać od M1.**

- Dodać sloty i autosave, nazwy/miniatury zapisów, migracje wersji, obsługę błędów dysku oraz zgodność katalogu treści z zapisami.
- Ustalić docelowe platformy i przygotować powtarzalny release export, wersję, opis zmian, informacje o użytych zasobach i test na czystym komputerze.
- Przeprowadzić playtesty gospodarki, tempa populacji, fal, klas, trudności i strategii obronnych. Mierzyć czas do pierwszej stacji/obrońcy, przestoje i powody porażek.
- Wprowadzić CI dla szybkiej regresji oraz osobne testy GPU i długie partie. Raportować crashe, błędy GDScript i blokujące stany AI.

**Ukończenie:** pełny zakres rejestru ma zaakceptowany status; eksport działa bez edytora; zapis i aktualizacja nie odbierają możliwości kontynuacji; partie kończą się poprawnie; nie ma otwartych błędów blokujących gospodarkę lub wynik.

## 5. Architektura, którą warto przygotować

| Moduł | Odpowiedzialność | Punkt wyjścia |
|---|---|---|
| GameSession / ModeRules / WaveDirector | Tryb, gracze, zegary, cele, wynik, fale | GameFlowManager, EnemySpawner |
| GameCommand / EntityId / Faction | Polecenia gracza, stabilna tożsamość i własność | PlayerController i API świata |
| WorldData / ChunkRenderer / WorldGeneration | Dane, generator, prezentacja i kolizje | VoxelWorldManager |
| ConstructionService / BlueprintProject | Walidacja, projekty, kolejność i realizacja | Katalog, linie, blueprint_states |
| TaskIntent / TaskScheduler / ProductionService | Trwałe cele, przydziały, kolejki i zależności | TaskManager |
| Resource / Item / Recipe / Equipment catalog | Dane gospodarki i wyposażenia | BlockDefinition, ResourceType |
| AgentMotor / WorkerBrain / CombatController | Ruch, praca, walka i stan jednostki | AgentLocomotion, WorkerAI, EnemyAI |
| NavigationService / VisibilityService | Żądania tras, profile przejścia i widoczność | VoxelPathfinder, nowe moduły |
| SaveRepository / Migration | Snapshoty i migracje całej sesji | SaveManager, SaveStateValidator |

Zachować jedno autorytatywne miejsce zmiany stanu świata. UI, AI i multiplayer mają zgłaszać polecenia, nie zmieniać niezależnie tych samych rezerwacji i materiałów. Wątki nadal powinny dostawać niezmienne dane i publikować wyniki z kontrolą rewizji.

Refaktoryzacja ma następować razem z konkretną funkcją: M1 wydziela sesję/fale, M2 intencje/polecenia, M3 dane gospodarki, M5 walkę, M7 skalę świata. Każdy krok pozostawia uruchamialny projekt i przechodzącą regresję. Dotychczasowe ID bloków i zachowanie logistyki stanowią kontrakt.

## 6. Najbliższy, konkretny backlog

0. **BH-000: stabilizacja testów i fizycznych scenariuszy przerwań.** Cztery powtarzalnie czerwone zestawy: przezbrojenie po utracie drogi, przydział przywołanych cywilów, kolejka wejścia Summon i dotarcie do schronienia. Odróżnić fixture od produkcji; użyć sceny jednostki z koliderem i rzeczywistych kroków fizyki. Gotowe, gdy niezmieniony kontrakt działania jest sprawdzany przez przechodzącą regresję, a przyczyna każdej zmiany testu jest opisana.
1. **BH-001: rejestr zgodności i docelowa konfiguracja partii.** Wersja referencji, lista obowiązkowych funkcji, trzy mapy testowe, profil sprzętowy. Gotowe, gdy każdy brak ma właściciela modułu i sprawdzalny warunek ukończenia.
2. **BH-002: GameSession i wybór trybu.** Oddzielić normalną grę od presetów; Sandbox i pierwszy Invasion uruchamiane z menu. Gotowe, gdy debugowe skróty nie są potrzebne do sterowania partią.
3. **BH-003: WaveDirector i wynik.** Przygotować autorski krótki scenariusz kontrolny z kilkoma falami oraz zakończeniem; później rozszerzyć go do parametrów referencji. Gotowe, gdy można wygrać/przegrać i odczytać grę między falami oraz w trakcie ataku.
4. **BH-004: trwała kolejka intencji.** Utrwalić ręczne ścinanie, produkcję i przyzwanie oraz dane trybu. Gotowe, gdy Save/Load zachowuje te polecenia i bilans materiałów przy dowolnym momencie pracy.
5. **BH-005: selekcja i rozkazy wojskowe.** Ruch, zatrzymanie, obrona, atak, przezbrojenie wskazanych cywilów i powrót do pracy. Gotowe, gdy można wskazać obrońców do konkretnego przejścia i odzyskać ich do gospodarki.
6. **BH-006: samouczek pierwszej partii i powody blokad.** Gotowe, gdy nowy gracz bez README buduje pierwszą produkcję i obronę oraz rozumie brak pracy jednostki.
7. **BH-007: nowy katalog zasobów/receptur i migracja zapisu.** Najpierw przenieść istniejące pięć zasobów z zachowaniem zachowania, dopiero potem dodawać nowe łańcuchy.

To pierwsza kolejka implementacyjna. Rozszerzanie dekoracji, kolejna mikrooptymalizacja gruzu lub nowe pojedyncze prefaby nie zastąpią BH-002–005.

## 7. Testy odbioru całej gry

Poniższe liczby są **proponowanymi celami jakości Blockhold**, nie zmierzonymi parametrami Castle Story ani obecnymi wynikami.

| Scenariusz | Co ma być udowodnione |
|---|---|
| Nowa partia na 20 seedach/mapach | Dostępne zasoby, poprawne spawny i możliwy start gospodarki; brak startowej pułapki |
| 60 minut gospodarki | 50 pracowników, produkcja i magazyny bez blokady/duplikacji; kontrola materiałów wejścia/wyjścia |
| Wielopiętrowa budowa | Dostęp do prac, mosty/bramy/schody, przebudowa i anulowanie; brak uwięzionych jednostek |
| Save/Load w każdym rodzaju działania | Zachowane intencje i materiały; brak dawnych rezerwacji; zgodny stan partii i fakcji |
| Zawalenie podczas transportu/walki | Świat, kolizje, nawigacja, sprzęt i AI odzyskują spójny stan bez restartu |
| Pełny Invasion i Conquest | Poprawne zwycięstwo/przegrana, statystyki, trudność, kontynuacja po odczycie |
| Bitwa i oblężenie | Co najmniej 50 własnych jednostek + 100 przeciwników, pociski i destrukcja; poprawne cele i osłony |
| Wydajność | Profil sprzętu zapisany w raporcie; cel zwykłej gry p95 czasu klatki ≤33 ms, p99 ≤50 ms; brak regularnych pauz >100 ms; mierzyć również latency poleceń i aktualizacji |
| Sieć | Dwa fizyczne komputery, opóźnienie 100–200 ms, utrata pakietów, rozłączenie/dołączenie; zgodny stan autorytatywny |
| Eksport | Instalacja/start na czystym komputerze, ustawienia, zapis i cała partia bez Godot Editor |

Budżety wydajności należy potwierdzić po M1 na wskazanym sprzęcie. Jeżeli wymagania map/liczby jednostek ulegną zmianie, aktualizować je jawnie. Syntetyczne czasy BFS/meshingu nie są pomiarem FPS całej gry.

## 8. Zależności i podział zakresu

```text
M0 → M1 → M2 → M3 → M5 → M6
               └──→ M4 ──┘
M0 + pomiary M1–M6 → M7
M4 + M7 → M10
stabilna symulacja M1–M7 → M9
M8 i M11 rozwijane przez cały projekt; finalny odbiór po pozostałych etapach
```

**Pierwsza kompletna wersja grywalna:** M0–M2 i podstawowy samouczek. Pokazuje pełną partię, ale ma obecny wąski katalog.

**Pełna gra single player bliska mechanicznie referencji:** M0–M8 oraz część wydaniowa M11; konieczne są pełny rejestr gospodarki, budowli, klas i przeciwników.

**Pełny zakres szczegółowego odtworzenia:** również M9/M10, wszystkie tryby ujęte w rejestrze, finalna oprawa i odbiór M11. Multiplayer i edytor są istotnymi elementami celu, nawet jeśli powstaną po stabilnej wersji single player.

## 9. Największe ryzyka i sposób ich ograniczenia

- **Za mało specyfikacji referencji:** prowadzić rejestr i mierzyć parametry przed dodaniem zawartości. Sama podobna lista funkcji nie oznacza zgodnego zachowania.
- **Rozbudowa enumów bez migracji:** oddzielić zasoby od terenu, zachować ID i dodać migracje; zapis sprawdzać z poprzednimi wersjami.
- **Zanik intencji przy odczycie:** zapisywać cele i kolejki, odtwarzać uchwyty/rezerwacje; porównywać liczbę poleceń i bilans przed/po.
- **AI na większej mapie:** profile przejścia, kolejka ścieżek i indeksy przestrzenne; obciążenie oceniać na grze z budową i walką, nie pustej wyspie.
- **Zbyt późna architektura sieciowa:** stabilne ID i polecenia w M0; host autorytatywny, bez wymogu deterministycznej fizyki klienta.
- **Oprawa rośnie wolniej niż kod:** osobny katalog modeli, animacji, dźwięków i stanów; odbiór czytelności na docelowym zoomie.
- **Refaktoryzacja zatrzymuje grę:** wydzielać moduły stopniowo, z istniejącymi testami i działającym scenariuszem M1 na każdym etapie.

## 10. Skala pracy

To przedsięwzięcie obejmuje kilka dużych systemów, projektowanie map, produkcję modeli/animacji/audio i testy sieciowe. Jest wielomiesięczne; pełny zakres dla jednej osoby może wymagać lat. Obecny fundament skraca drogę do pierwszej kompletnej partii, ale nie usuwa kosztu zawartości i dopracowania.

Nie ma obecnie danych o tempie wykonania, liczbie osób i docelowym katalogu, które uzasadniałyby datę wydania. Harmonogram warto oszacować po M0 i M1: zamknięciu listy zgodności oraz ukończeniu pierwszego scenariusza. Wtedy osobno wycenić kod, content, oprawę, QA i sieć, z rezerwą na poprawki po playtestach.

## 11. Wyniki walidacji audytu

**Sprawdzono 68 z 70 istniejących zestawów: 64 przechodzą, 4 nie przechodzą.** Oryginalnych testów ani mechanik nie zmieniono. Osobne warianty diagnostyczne wyjaśniły wszystkie cztery czerwone wyniki; nie są liczone jako naprawiona regresja.

| Zakres | Wynik |
|---|---|
| 62 oryginalne zestawy headless | 58 PASS, 4 FAIL; 6821 asercji, w tym 4 niespełnione |
| 6 dodatkowych zestawów na GPU | 6 PASS, 348 asercji: ikony, wejście budowania liniowego, spirala, flagi zadań, teren i stosy |
| Summon UI ponownie na GPU | Ta sama niespełniona asercja dotycząca kolejki zdarzeń |
| Ponowienie 4 czerwonych oryginałów | Wszystkie cztery błędy asercji powtarzalne |
| Osobne warianty diagnostyczne | Po korekcie wskazanego założenia każdy zestaw przechodzi |

### Przyczyny czerwonych wyników i zadania stabilizacyjne

| Oryginalny test | Co wykazała diagnostyka | Co zrobić w BH-000 |
|---|---|---|
| `forge_worker_test.gd:405` | Drugi pracownik tworzony przez `Worker.new()` nie ma kolidera sceny. Wariant z instancją `worker.tscn` przechodzi wszystkie 75 asercji | Stosować fizyczny fixture jednostki i sprawdzić przerwanie/ponowne przezbrojenie na rzeczywistych krokach fizyki |
| `summon_crystal_test.gd:364` | Test ręcznie krokował nowo przywołane jednostki z nadal aktywnym harmonogramem AI. Wyłączenie automatycznego processingu w ręcznym fixture daje 74 PASS | Uzgodnić manualne kroki z kontraktem pollingu; sprawdzić przydziały również w autonomicznej fizyce |
| `summon_ui_test.gd:117` | Test oczekuje jednego wpisu w kolejce; PlayerController kolejkuje naciśnięcie i puszczenie. Wariant z oczekiwaniem dwóch wpisów daje 12 PASS; liczba faktycznych zleceń pozostaje prawidłowa | Sprawdzać brak działania poza tickiem i dokładnie jeden rytuał po obsłudze pełnego gestu |
| `threat_poc_test.gd:204` | Po 120 ręcznych krokach pracownik nadal jest FLEEING, tuż przed kryształem. Ten sam warunek przechodzi przy 240 krokach | Zastąpić kruchy budżet ręcznych kroków testem fizycznym z warunkiem dotarcia i sensownym timeoutem; potwierdzić tempo ruchu |

Te wyniki wskazują przede wszystkim na nieaktualne fixture'y i założenia testów po zmianach ruchu/wejścia/pollingu. Nie potwierdzają czterech odrębnych usterek normalnej rozgrywki. Aktualny zestaw regresji pozostaje czerwony, dopóki BH-000 nie zostanie wykonany.

Nie uruchamiano `large_world_test.gd` oraz `extreme_performance_test.gd`, które generują osobne raporty benchmarków. Wnioski o dużej skali w tym planie wynikają z kodu i jawnie historycznych pomiarów, a nie nowego stress testu.

Szczegóły: [raport JSON](../../output/audit-2026-10-11.json), [logi, harness i warianty diagnostyczne](../../output/audit-2026-10-11-logs.zip), [aktualny start gry](../../output/audit-2026-10-11-game.png), [aktualny katalog prefabów](../../output/audit-2026-10-11-catalog.png).

Potwierdzony start GPU: menu → nowa gra → wyspa → katalog prefabów; czterech cywilów, zero surowców i przeciwników, spawner wyłączony. Render Forward+/D3D12 na GTX 1650 zakończył się kodem 0. Zrzuty aktualnego kodu powstały podczas tego audytu.

Godot w środowisku audytu zgłaszał błąd odczytu systemowego magazynu certyfikatów. Testy negatywne celowo wywołały odrzucenie duplikatu ID 42 i błędnego pliku ustawień. Nie zarejestrowano błędów `SCRIPT ERROR` ani kompilacji GDScript. Raport oddziela te komunikaty od nieudanych asercji. Profile APPDATA/LOCALAPPDATA na czas audytu skierowano do katalogu tymczasowego projektu.

Zmiany wykonane w tym zadaniu dotyczą dokumentacji i materiałów audytu. Nie zmieniono mechanik gry.

## 12. Realizacja planu

Aktualizacja: **12 października 2026**, praca na źródłach `3dc3532`.

**BH-000 — ukończony.** Naprawiono cztery czerwone fixture'y z audytu:
kolider przy przezbrojeniu, polling przywołanych jednostek, pełny gest Summon
oraz fizyczne dojście do schronienia. Przy przerwaniu drogi przezbrojenia i ucieczce
pracownika testy czekają na rzeczywiste kroki Jolt. Nie usunięto dotychczasowych asercji.

Szersza regresja ujawniła również nieaktualne oczekiwania gotowości świata
w testach kamery i restartu ustawień, zbyt krótkie limity większych map oraz błąd
klasyfikacji celowo uszkodzonej konfiguracji w uruchamiaczu. Wszystkie poprawiono.
Dodano wspólne uruchamianie z izolowanymi profilami, grupami CPU/GPU/benchmark,
limitem czasu, logami postępu i raportem JSON. Przyczyny zmian:
[REGRESSION.md](../testing/REGRESSION.md).

Test stosu 35 brył ujawnił faktyczny problem produkcyjny: własne wymuszanie snu
elementów przez DebrisBlock przeszkadzało w stabilizacji kontaktów Jolt. Usunięto
ten mechanizm oraz jego timery; naturalny sen, przebudzenie, Kill-Z i logistyczne
zgłaszanie zasobów są zachowane. Pierwotny test nadal sprawdza uśpienie po
**10 sekundach** i przechodzi wszystkie **177 asercji**. Wydłużanie tej próby
do 30 sekund było wyłącznie diagnostyką i nie stanowi finalnej poprawki.

**Walidacja: 80 unikalnych zestawów PASS, 0 nierozstrzygniętych FAIL** —
71 headless i 9 GPU, z dodatkową próbą Summon, kamery i ustawień na GPU.
Pełny przebieg bazowy uzupełniono poprawionymi próbami oraz **8/8 fizycznych
zestawów** powtórzonych po zmianie gruzu: zawalenia/ruch, pula, logistyka,
produkcja miecza, populacja, zapis, stos 35 brył i magazyny.
Nie uruchamiano dwóch długich benchmarków `large_world_test.gd` i
`extreme_performance_test.gd`. Nie jest to odbiór całej partii ani pomiar FPS.

Dowody: [zbiorczy raport](../../output/bh-000-regression.json),
[źródłowe raporty i logi wszystkich prób](../../output/bh-000-regression-logs.zip).
Raport zachowuje historię pierwszych porażek, timeoutów i przerwanej diagnostyki;
nie zastępuje ich pozornym PASS. Aktualny profil to Xeon E5-2696 v3 / RTX 3060,
Godot 4.7.2 / Jolt / Forward+ / D3D12; nie jest to GTX 1650 z pierwotnego audytu.

**BH-001 — rozpoczęty.** [REFERENCE_REGISTER.md](../reference/REFERENCE_REGISTER.md)
zawiera 42 wymagania funkcjonalne, właścicieli modułów, warunki odbioru,
źródła referencji, parametry do pomiaru oraz trzy powtarzalne mapy kontrolne.
Uwzględnia istniejącą już selekcję RTS, karty/przydziały zadań, rozbiórkę
i świat 128×64×128. Pełne katalogi elementów oraz pomiary szczegółów 1.1.10a
pozostają otwarte; nie należy oznaczać BH-001 ani całego M0 jako ukończonych.

**M0 — oddzielenie demonstratorów wdrożone.** Nowa gra ma domyślnie wyłączony
tryb deweloperski. F3 przełącza go i pokazuje pomarańczowe oznaczenie w HUD.
Klawisze 1–8, Home, P/K, Spacja oraz natychmiastowe usuwanie Shift+LPM
działają wyłącznie po jego włączeniu. Zmiana demonstratora jest wykonywana
w kroku fizyki, a wyłączenie F3 anuluje oczekujące akcje testowe i gesty gracza,
zachowując zaakceptowaną pracę symulacji. F nadal przezbraja za miecz;
Shift+LPM w normalnej grze trafia do bieżącego narzędzia gracza.
Tryb narzędzi nie jest składnikiem zapisu partii.

Walidacja tego przyrostu: **6 przebiegów PASS, 306 asercji, 0 FAIL** (5 unikalnych
zestawów). Dedykowany test akceptacyjny, logistyka i UI headless
oraz narzędzia deweloperskie, selekcja RTS i budowanie liniowe na GPU.
Dowody: [CPU](../../output/m0-developer-regression.json),
[GPU](../../output/m0-developer-gpu.json), [trwałe logi](../../output/m0-developer-logs.zip),
[oznaczenie w grze](../../output/m0-developer-mode.png).
Nie powtarzano pełnej regresji 80 zestawów ani benchmarków.

**M0 — pierwsza granica poleceń i trwałe ID wdrożone.** Ruch zaznaczonej ekipy
oraz przydział do flagi przechodzą przez GameCommand. Walidacja sprawdza całą
grupę, fakcję nadawcy, dostępność celu, rewizję flagi i powtórzony numer przed
przerwaniem pracy. Kontekst świata i epoka odczytu/resetu chronią przed starymi
poleceniami. Dotychczasowy fizyczny motor ruchu i cykl kopania/transportu są
zachowane; powodzenie wyznaczenia trasy pozostaje indywidualne dla jednostek.

EntityRegistry nadaje trwałe ID pracownikom, przeciwnikom i flagom. Zapis
zachowuje ID, fakcje i historię licznika; odczyt waliduje ich unikalność przed
skasowaniem obecnego świata. Starsze checkpointy otrzymują nowe ID i domyślnych
właścicieli. Selekcja pomija jednostki obcej fakcji. Kontrakt i jawny pozostały
zakres: [GAME_COMMANDS.md](../system/GAME_COMMANDS.md).

Walidacja: **11 unikalnych zestawów PASS, 14 przebiegów i 598 asercji**.
Osiem zestawów CPU, trzy GPU oraz powtórzenie poleceń/migracji/odzyskiwania
po zaostrzeniu kontroli formatu. Dedykowany test ma finalnie 31 asercji,
obejmujących też ID przeciwników, duplikat między typami encji oraz błędny
nagłówek zapisu. Dowody: [CPU](../../output/m0-command-regression.json),
[GPU](../../output/m0-command-gpu.json), [końcowa próba formatu](../../output/m0-command-targeted.json),
[trwałe raporty i logi](../../output/m0-command-logs.zip).
Nie powtarzano pełnej regresji ani benchmarków.
Nie jest to pełny odbiór M0: inne rozkazy
gospodarki, ID pozostałych rodzajów encji, RNG sesji oraz pomiary referencji
pozostają otwarte.

**M0 — rozkazy gospodarki i RNG sesji wdrożone.** GameCommand v2 obsługuje
kopanie, projekty pojedyncze i liniowe, produkcję, przywoływanie, rozbiórkę
oraz tworzenie kamieniołomu. V1 pozostaje zgodna dla dwóch rozkazów RTS.
Payload jest kopiowany i walidowany; generacja docelowej konstrukcji chroni
przed zleceniem rozbiórki/produkcji obiektu postawionego ponownie w tym samym
miejscu. Istniejące receptury, rezerwacje i częściowe powodzenie budowy linii
są zachowane. Powtórzenie numeru nie dubluje zleceń.

SessionRng wydziela wybór losowego seeda mapy i osobny strumień rozgrywki.
Generowanie synchroniczne i w tle otrzymuje seed rozwiązany na głównym wątku.
Stały seed zachowuje wartość i nie zużywa losowania; globalne losowania nie
zmieniają strumieni sesji. Snapshot zapisuje oba stany i seed, odczyt kontynuuje
sekwencję, a starsze zapisy inicjalizują RNG z zapisanego seeda mapy.
Strumień rozgrywki jest przygotowany dla nowych systemów; dotychczasowe AI
nie zostało wzbogacone o losowe decyzje.

Walidacja: **15 unikalnych zestawów PASS, 17 przebiegów, 1734 asercje** —
12 CPU, 3 GPU i końcowe powtórzenie poleceń gospodarki/RNG po inicjalizacji
strumieni także dla świata poza drzewem sceny. Pokryto generowanie wyspy w tle,
migrację, zapis/odczyt, produkcję, przywoływanie, rozbiórkę, UI i linie budowy.
Finalny test RNG ma 28 asercji; szeroki raport zachowuje wcześniejsze 27.
Dowody: [CPU](../../output/m0-economy-regression.json), [GPU](../../output/m0-economy-gpu.json),
[końcowa próba](../../output/m0-economy-targeted.json), [logi](../../output/m0-economy-logs.zip).
Nie powtarzano pełnej regresji ani benchmarków. Szczegóły: [GAME_COMMANDS.md](../system/GAME_COMMANDS.md).

**M0 — edycja i usuwanie flag wdrożone (12 października).** PlayerController
przekazuje rozpoczęcie gestu, przesuwanie, zmianę rozmiaru, usunięcie i zakończenie
do GameCommand. Granica waliduje ID, fakcję i rewizję; obce flagi nie otwierają
edytowalnego panelu. Snapshot gestu jest własnością świata. Pauza/utrata fokusu
pozwala wyłącznie anulować istniejący gest; nie dopuszcza nowego ruchu lub pracy.
Anulowanie przywraca kotwicę i rozmiar, chyba że inny system wprowadził nowszą
zmianę — wtedy zachowuje ją i zwalnia blokadę kończenia kopalni. Usunięcie flagi
sprząta także aktywny snapshot gestu i przydziały. Dotychczasowe normalizowanie
obszaru oraz chwytanie i przeciąganie przy krawędzi mapy są zachowane.

**Końcowa walidacja: 9 unikalnych zestawów PASS, 344 asercje** — 7 CPU i 2 GPU.
Dedykowany zestaw ma 17 asercji; próby GPU potwierdzają rzeczywiste kliknięcia,
suwaki, przeciąganie, anulowanie i selekcję RTS na finalnym kodzie.
Pierwsza próba ujawniła brak jawnego typu boolean, co przerwało kompilację
i zakończyło test timeoutem. Pierwszy fixture rewizji wysyłał starszy numer
polecenia, więc prawidłowo otrzymywał `duplicate`, a oczekiwał `target`.
Poprawiony fixture używa świeżego numeru ze starą rewizją, zachowując asercję
odrzucenia przed zmianą flagi. Obie przyczyny są usunięte; wcześniejsze wyniki
pozostają w archiwum. Nie powtarzano pełnej regresji ani benchmarków.
Dowody: [CPU](../../output/m0-marker-regression.json), [GPU](../../output/m0-marker-gpu.json),
[wszystkie próby i logi](../../output/m0-marker-logs.zip). Kontrakt: [GAME_COMMANDS.md](../system/GAME_COMMANDS.md).

**M0 — ścinanie i trwałe ID drzew wdrożone (12 października).** Narzędzie
ścinania wysyła CHOP z ID drzewa przez GameCommand. Cel musi nadal istnieć,
mieć podporę, należeć do bieżącego świata i mieć fakcję NEUTRAL lub PLAYER.
Usunięcie drzewa i utworzenie kolejnego w tej samej komórce nie przekierowuje
starego rozkazu. Powtórzenie numeru nie dubluje zadań. Istniejący cykl CHOP
nadal daje dokładnie trzy fizyczne kłody po ukończeniu pracy; utrata podpory
usuwa drzewo bez łupu.

Wersja 2 rozszerzenia tożsamości zapisuje również ID/fakcje drzew i sprawdza
unikalność między wszystkimi czterema rodzajami encji przed odczytem.
Wcześniejsza wersja 1 zachowuje ID aktorów/flag i nadaje drzewom nowe neutralne
tożsamości; zapisy sprzed rozszerzenia również pozostają obsługiwane.
Rejestr nie skanuje całego lasu przy każdym wyszukaniu ID; sprzątanie słabych
uchwytów wykonuje porcjami co 64 nowe rejestracje. Nie zmieniono generatora
terenu/drzew ani kosztów gospodarki.

Walidacja: **10 unikalnych zestawów PASS, 14 przebiegów, 608 asercji** —
3 próby akceptacyjne, 9 CPU i 2 GPU. Dedykowany zestaw ma 18 asercji, obejmuje
nowy format i oba starsze warianty zapisu, duplikat ID drzewa/pracownika,
powtórzenia i wymianę drzewa w tej samej komórce. Potwierdzono pełny cykl
logistyki, produkcję, zapis/odczyt i generowanie wyspy w tle. Nie powtarzano
pełnej regresji ani benchmarków.
Dowody: [akceptacja](../../output/m0-chop-targeted.json), [CPU](../../output/m0-chop-regression.json),
[GPU](../../output/m0-chop-gpu.json), [raporty i logi](../../output/m0-chop-logs.zip).
Kontrakt: [GAME_COMMANDS.md](../system/GAME_COMMANDS.md).

**M0 — przezbrojenie i ID stojaków wdrożone (12 października).** F i starszy
adapter kliknięcia stojaka wybierają własnego cywila/stojak i wysyłają REARM
przez GameCommand. Polecenie ma jedno ID wykonawcy i ID stojaka; sprawdza
własność, dostępność oraz generację budowanej konstrukcji. Powtórzenie numeru
nie restartuje rezerwacji. Zachowano istniejące reguły: jeden dostarczony miecz
może być zarezerwowany przez jednego cywila, przerwanie dojścia zwalnia miecz,
a dopiero rzeczywiste dojście i zmiana roli zużywają wyposażenie. Komunikat
pustego stojaka i dotychczasowy wybór pierwszego własnego cywila przez F są
zachowane; nie dodano darmowej promocji ani przezbrojenia zdalnego.

Rozszerzenie tożsamości v3 zapisuje ID/fakcje stojaków, z unikalnością także
względem pracowników, przeciwników, flag i drzew. Zapisy v1/v2 otrzymują nowe
ID stojaków i własność PLAYER. Jawna fakcja zapisu v3 jest odtwarzana; starszy
zapis i reset nie dziedziczą obcej fakcji ponownie używanego węzła sceny.

Walidacja: **10 unikalnych zestawów PASS, 15 przebiegów, 900 asercji** —
pierwsza akceptacja, 9 CPU, 2 GPU i końcowa rozszerzona akceptacja.
Finalny dedykowany zestaw ma 24 asercje; raporty zachowują wcześniejsze warianty
z 20 i 22 asercjami. Sprawdzono produkcję/dostawę/przezbrojenie pod Jolt,
przerwanie rezerwacji, pojedyncze zużycie miecza, walkę, F i kamerę na GPU,
zapis/odczyt oraz wcześniejsze wersje tożsamości i siatki.
Nie powtarzano pełnej regresji ani benchmarków.
Dowody: [CPU](../../output/m0-rearm-regression.json), [GPU](../../output/m0-rearm-gpu.json),
[końcowa akceptacja](../../output/m0-rearm-targeted.json), [raporty i logi](../../output/m0-rearm-logs.zip).
Kontrakt: [GAME_COMMANDS.md](../system/GAME_COMMANDS.md).

**M0 — ID Kryształu i adresowane przywołanie wdrożone (12 października).**
SUMMON wskazuje ID aktualnego Kryształu oraz jego cykl życia. Przed zleceniem
rytuału granica sprawdza żywy cel, fakcję, bieżący świat i lifecycle_id.
Ponowne uruchomienie Kryształu unieważnia stary rozkaz mimo zachowania węzła/ID;
odczyt dodatkowo zmienia epokę poleceń. Koszt 1 rudy, czas 3 sekund i awaryjne
odtworzenie cywila pozostają w dotychczasowych systemach.

Rozszerzenie tożsamości v4 zapisuje ID/fakcję w pojedynczym rekordzie Kryształu,
z globalną kontrolą unikalności względem pozostałych pięciu rodzajów encji.
Snapshot rejestruje Kryształ przed zapisaniem górnej granicy licznika.
Wersje 1–3 i zapisy bez rozszerzenia otrzymują nowe ID Kryształu i własność
PLAYER; nie dziedziczą obcej fakcji ponownie użytego węzła. V4 zachowuje jawne
ID/fakcję. Fixture'y wcześniejszych wersji usuwają teraz odpowiednie nowe pola,
aby nadal przedstawiały rzeczywisty dawny format.

Walidacja: **14 unikalnych zestawów PASS, 16 przebiegów, 557 asercji** —
5 prób akceptacyjnych, 9 CPU i 2 GPU. Dedykowany zestaw ma 22 asercje.
Sprawdzono rytuały, populację w fizyce Jolt, błędne ID/fakcje, wszystkie
wcześniejsze warianty tożsamości, migrację siatki, zapis/odczyt i odzyskiwanie
zapisu oraz menu Save/Load i Summon na GPU. Nie powtarzano pełnej regresji
ani benchmarków.
Dowody: [akceptacja](../../output/m0-crystal-targeted.json), [CPU](../../output/m0-crystal-regression.json),
[GPU](../../output/m0-crystal-gpu.json), [raporty i logi](../../output/m0-crystal-logs.zip).
Kontrakt: [GAME_COMMANDS.md](../system/GAME_COMMANDS.md).

**M0 — ID dropów, zapasów i kolejki puli wdrożone (12 października).**
DebrisPool przydziela logiczny numer ze wspólnego licznika już przy zamówieniu
dropu, także bez wolnego ciała lub budżetu aktywacji. ID przetrwa aktywację,
zamianę DebrisBlock → StoredResource i wypuszczenie zapasu z powrotem do puli.
Ponowne użycie tego samego RigidBody dla innego dropu dostaje nowy numer.
Poprzednia reprezentacja jest wycofywana przed utworzeniem następnej.

Opcjonalne resource_id w rekordach debris zapisuje aktywne, magazynowane i
oczekujące sztuki. Kontrola zakresu/unikalności obejmuje też ID pozostałych
encji i odrzuca uszkodzenie przed skasowaniem świata. Nagłówek pozostaje v4;
wcześniejsze rekordy bez pola dostają nowe ID. Lookup zasobu zwraca tylko żywą
reprezentację, a dla kolejki null do czasu aktywacji; nie jest częścią ticku AI.

Walidacja końcowa: **9 unikalnych zestawów PASS, 10 przebiegów, 657 asercji** —
2 akceptacyjne CPU, 6 regresyjnych CPU i 2 GPU. Dedykowany test ma 18 asercji:
ponowne użycie ciała, magazyn/wypuszczenie, zapis zapasu i kolejki, kolizje ID
z aktorem i innym zasobem oraz migracja bez resource_id. Regresja sprawdza
fizyczną produkcję, logistykę, stosy, zapis/odczyt i migrację starszej siatki.
Pierwsza próba ujawniła błąd fixture: użyto ziemi zamiast płyty magazynu;
naprawiono scenę i dodano bezpieczne zakończenie po nieudanym przyjęciu.
Archiwum zachowuje także logi tej próby i wcześniejszego wariantu akceptacji.
Nie powtarzano pełnej regresji ani benchmarków.
Dowody: [akceptacja](../../output/m0-resource-targeted.json), [CPU](../../output/m0-resource-regression.json),
[GPU](../../output/m0-resource-gpu.json), [raporty i logi](../../output/m0-resource-logs.zip).
Kontrakt i granice zakresu: [GAME_COMMANDS.md](../system/GAME_COMMANDS.md).

**M0 — ID cargo i dostarczonych składników wdrożone (12 października).**
WorkerAI przejmuje resource_id przed podniesieniem gruzu lub pobraniem składnika
z rezerwacji. Magazyn dostaje ten sam numer; odrzucona dostawa zachowuje cargo
wraz z ID. Abort, śmierć i upadek przekazują je do żądania puli, również przy
wyczerpanym budżecie aktywacji. Wyzerowanie materiału zeruje tożsamość cargo;
powtórny abort nie tworzy kolejnej sztuki. Przekazanie do magazynu wycofuje
ładunek przed utworzeniem nowej reprezentacji i przywraca go przy odmowie.

Opcjonalne carried_resource_id w rekordzie pracownika zachowuje tożsamość po
odczycie; zapis bez tego pola otrzymuje nowy numer. Walidacja sprawdza obecność
materiału, typ, zakres i unikalność względem cargo, dropów i innych encji przed
skasowaniem bieżącego świata. Format nagłówka tożsamości pozostaje v4.

Pokwitowanie pobrania w TaskManager przechowuje logiczne ID. Dostawa jawnego ID
innej sztuki jest odrzucana; starsze API bez argumentu korzysta z pokwitowania.
Składniki odłożone do zadania mają delivered_resource_ids. Anulowanie zwraca
te same sztuki, checkpoint zapisuje je jako dropy z zachowanym ID, a zatwierdzona
receptura kończy tożsamość składników i przydziela nowe ID produktom.
Lookup nadal wskazuje tylko drop lub wpis magazynu; cargo/escrow przechowują
tożsamość u swoich właścicieli.

Walidacja końcowa: **12 unikalnych zestawów PASS, 13 przebiegów, 912 asercji** —
2 akceptacyjne CPU, 8 regresyjnych CPU, zgodność pokwitowań i 2 GPU.
Dedykowany test ma 33 asercje, w tym rzeczywisty transport odczytanego cargo
pod Jolt, przerwanie, kolejkę zwrotów, odmowę magazynu, migrację, błędne ID
i escrow. Regresja obejmuje receptury, budowę, transport, magazyn, przywołanie,
zapis i migrację siatki. Pierwsze próby testu miały błąd deklaracji typu oraz
położenia surowca: fixture przesuwa świat, więc punkt wymaga to_global.
Naprawiono scenę testową i zabezpieczono zakończenie po nieudanym pobraniu.
Archiwum zachowuje także logi wcześniejszych prób. Pełnej regresji ani
benchmarków nie powtarzano.
Dowody: [akceptacja](../../output/m0-cargo-targeted.json), [CPU](../../output/m0-cargo-regression.json),
[pokwitowania](../../output/m0-cargo-receipts.json), [GPU](../../output/m0-cargo-gpu.json),
[raporty i logi](../../output/m0-cargo-logs.zip). Kontrakt: [GAME_COMMANDS.md](../system/GAME_COMMANDS.md).

**M0 — ID wydobycia czekającego na kolider wdrożone (12 października).**
Usunięcie bloku przydziela resource_id każdej należnej sztuce materiału.
Dotyczy to naturalnego wydobycia, odzysku kosztów konstrukcji i kopania przy
fladze. _deferred_mined zachowuje numery podczas przebudowy geometrii, a
checkpoint zapisuje je w rekordach debris. Po gotowości koliderów te same ID
trafiają do żądań puli, także bez budżetu aktywacji, i następnie do fizycznych
ciał. Reguły unikalności rozszerzenia v4 obejmują te rekordy bez nowej migracji.

Próba aktywnego BFS ujawniła błąd flush_chunk_updates: blokujący wait odbierał
zadanie WorkerThreadPool, a następnie polling pytał o już usunięte ID i bariera
nie kończyła pracy. Wspólny _collect_integrity_result odbiera wynik bez drugiego
pytania; polling normalnej klatki zachowuje nieblokującą kontrolę gotowości.

Nowa akceptacja sprawdza rzeczywisty tryb przebudowy wyspy, naturalną rudę i
dwie sztuki odzysku Kuźni, zapis przed koliderem, powtórny snapshot, błędne ID,
kolejkę puli, aktywację i odczyt. Test pracownika flagi używa teraz preset=7
i kotwic gruntu zamiast demonstratora z synchronicznym BFS; śledzi numer od
_deferred_mined do magazynu po rzeczywistym transporcie pod Jolt.
Wcześniejsze próby zachowano w logach: błędna konfiguracja preset/kotwic,
niepoprawny typ pustej tablicy oraz timeout ujawniający błąd bariery.

Końcowa weryfikacja: **7 unikalnych zestawów PASS, 8 udanych przebiegów,
515 asercji** — akceptacja 29, regresja CPU i pracownik flagi na GPU.
Test przebudowy w tle przeszedł wszystkie 101 sprawdzeń, także zmiany kotwic,
wyścigi rewizji, reset/odczyt i duży teren. Pozostałe próby obejmują rozbiórkę,
cargo, ID puli/magazynu i zapis/odczyt. Pełnej regresji i benchmarków nie powtarzano.

Pierwszy przebieg CPU pracownika flagi nie zakończył transportu. Diagnostyka
wykazała utratę podłoża podczas przełączania fixture na kolidery wyspy;
przebudowa całej geometrii przed uruchomieniem aktora naprawiła próbę.
Sam większy limit klatek nie rozwiązywał tego błędu. Wariant asynchroniczny
ma teraz zapas klatek dla pracy w tle i nadal ogranicza go watchdog 55 s.
Końcowe 46 asercji przeszły na CPU i GPU. Zestawienie wskazuje każdy źródłowy
raport i oddzielnie zachowuje zastąpiony wynik FAIL, zamiast zmieniać surowy raport.
Dowody: [końcowa weryfikacja](../../output/m0-deferred-verified.json),
[akceptacja](../../output/m0-deferred-targeted.json), [pierwsza regresja CPU](../../output/m0-deferred-regression.json),
[końcowy pracownik CPU](../../output/m0-deferred-marker-cpu.json), [GPU](../../output/m0-deferred-gpu.json),
[raporty i logi](../../output/m0-deferred-logs.zip). Kontrakt: [GAME_COMMANDS.md](../system/GAME_COMMANDS.md).

**M0 — ID odzysku oczekującego na fale zawalenia wdrożone (12 października).**
_transfer_detached przydziela numery każdej należnej sztuce, zanim powstanie
żądanie puli. _pending_resource_ids zawiera listy powiązane z pokwitowaniami
_pending_salvage. Kuźnia zachowuje dwa numery dla dwóch kamieni, a dodatkowe
komórki obrysu dużego klocka mają puste listy i nie tworzą dodatkowego odzysku.
Fala wycofuje przekazaną komórkę i przekazuje te same ID do puli, również przy
braku budżetu aktywacji. Położenie i pełny/standardowy rozmiar brył są zachowane.

Snapshot dodaje opcjonalny słownik pending_resource_ids przy rozszerzeniu v4.
Przed skasowaniem świata walidacja sprawdza związek z odzyskiem, liczność list,
typ i zakres ID oraz unikalność względem innych zasobów i encji. Starsze
pokwitowania bez numerów dostają świeże ID podczas odczytu; kolejne snapshoty
zachowują numery. Zapis pomiędzy falami zachowuje jednocześnie ID już
przekazane do puli i nadal oczekujące. Reset czyści metadane kolejki.

Końcowa walidacja: **8 unikalnych zestawów PASS, 10 przebiegów, 691 asercji** —
akceptacja CPU, 7 regresyjnych CPU i 2 GPU. Dedykowany test ma 32 sprawdzenia:
odłączenie Kuźni/dużego klocka, zapis między falami, błędne ID/kolizje/liczność,
kolejkę puli, aktywację, zachowanie rozmiaru i starszy format. Regresja obejmuje
zapis/odczyt, migrację siatki, cargo, magazyn/pulę, serwerowe kolidery i wszystkie
177 sprawdzeń topologii/fizyki gruzu, także sen oraz przebudzenie w Jolt.
Archiwum zachowuje dodatkową wcześniejszą próbę puli/migracji; powyższe liczby
dotyczzą trzech końcowych raportów. Pełnej regresji ani benchmarków nie powtarzano.
Dowody: [akceptacja](../../output/m0-collapse-targeted.json), [CPU](../../output/m0-collapse-regression.json),
[GPU](../../output/m0-collapse-gpu.json), [raporty i logi](../../output/m0-collapse-logs.zip).
Kontrakt: [GAME_COMMANDS.md](../system/GAME_COMMANDS.md).

**M0 — trwałe ID projektów i budowli wdrożone (12 października).**
Projekt otrzymuje construction_id przy tworzeniu, a ukończenie przekazuje ten
sam numer konstrukcji. Wszystkie komórki obrysu wskazują jedną kotwicę/ID.
Nieudana płatność zachowuje projekt; anulowanie, usunięcie albo zawalenie kończy
tożsamość obiektu. Odbudowa w tym samym miejscu otrzymuje nowy numer. Teren
naturalny zwraca ID 0, a materiały odzysku mają odrębne resource_id.

Snapshot zapisuje opcjonalne construction_id w block_states/blueprint_states
przy nagłówku v4. Walidacja zakresu/typu/unikalności obejmuje także pozostałe
encje, dropy, cargo i odzysk oczekujący na fale, przed usunięciem świata.
Odczyt zachowuje ID; wcześniejsze rekordy dostają świeże numery. Fixture'y
zapisów bez nagłówka usuwają nowe pole, aby nadal reprezentowały dawny format.

get_construction_id korzysta z właściciela obrysu; resolve_construction zwraca
niezależny rekord wartości z kotwicą i etapem albo pusty słownik. Budowla nie
wymaga osobnego Node. Funkcjonalny stojak zachowuje swoje odrębne entity_id.
MINE/CRAFT/DECONSTRUCT adresują trwały numer i lokalną generację celu; kontekst
i epoka nadal unieważniają polecenia po resecie/odczycie. Reguły przejęcia
i własności budowli pozostają częścią przyszłych trybów gry.

Końcowa walidacja: **14 unikalnych zestawów PASS, 15 przebiegów,
1571 asercji** — 2 akceptacyjne CPU, 10 regresyjnych CPU i 3 GPU.
Dedykowany test ma 36 sprawdzeń: obrys obróconego klocka, przejście projektu
do budowli, nieudana płatność, niezależny lookup, zapis obu etapów, błędne ID
i kolizje, adresowanie rozbiórki, usunięcie/odbudowa, anulowanie oraz migracja.
Regresja obejmuje produkcję/budowę, prefabrykaty, linie/mosty, koszt odzysku,
migrację siatki, polecenia oraz zapis/odczyt. GPU sprawdza tożsamość i rzeczywiste
gesty budowy liniowej oraz rozbiórki. Archiwum zachowuje także 3 wcześniejsze
próby przygotowania; powyższe liczby dotyczą trzech końcowych raportów.
Pełnej regresji i benchmarków nie powtarzano.
Dowody: [akceptacja](../../output/m0-construction-targeted.json),
[CPU](../../output/m0-construction-regression.json), [GPU](../../output/m0-construction-gpu.json),
[raporty i logi](../../output/m0-construction-logs.zip). Kontrakt: [GAME_COMMANDS.md](../system/GAME_COMMANDS.md).

**M0 — szczegółowy rejestr parametrów i eksporter wdrożone (12 października).**
Katalog zawiera 44 rekordy: 20 aktualnego prototypu oraz 24 wybrane nazwy/
funkcje wskazane w oficjalnych komunikatach. Każdy wpis ma trwałe ID, rodzaj,
pochodzenie danych, źródła, pola pomiarowe i scenariusz akceptacyjny. Dane
Blockhold są odczytem aktywnego katalogu prefabów, scen jednostek i stałych,
z SHA-256 plików źródłowych. Odczyt nie zmienia kosztów ani parametrów gry.

Potwierdzono konkretne komunikaty 1.1, 1.1.7, 1.1.9, 1.1.10 i 1.1.10a;
10 faktów historycznych ma wersję, datę, tytuł i punkt źródła. Nie przeniesiono
ich automatycznie do statystyk wersji docelowej. Wszystkie 293 pola pomiaru
1.1.10a pozostają do_pomiaru/null, bez dowodów OBS. Katalog pełnych wariantów
i obserwacje działającej referencji nadal są otwarte; liczba rekordów nie jest
procentem zgodności ani deklaracją ukończenia całego BH-001.

reference_catalog.gd tworzy i waliduje dane; tools/export_reference_catalog.gd
zapisuje czytelny Markdown i JSON. Walidator odrzuca brakujące/nieznane pola,
powtórzone ID, zerwane odwołania i nieudokumentowane wartości docelowe.
REFERENCE_CATALOG.md opisuje próby, rozdzielenie czasu pracy/marszu oraz trzy
powtórzenia z wersją, mapą i dowodami. Do zatwierdzonych obserwacji będzie
potrzebny kolejny przyrost schematu. Rycerz ma powiązanie z prototypem bez
przypisywania jego parametrów referencji.

Próba starego katalogu wykryła błąd wcześniejszego nadawania resource_id:
configure_resource(null, null, SWORD) wywoływało metodę nieistniejącego świata,
przerywając konfigurację geometrii. Dodano is_instance_valid(world); istniejący
kontrakt pracy bez świata zachowuje wszystkie 698 asercji, na CPU i GPU.

Końcowa walidacja: **6 unikalnych zestawów PASS, 8 przebiegów, 1761 asercji** —
akceptacja CPU, 6 regresyjnych CPU i katalog geometrii na GPU. Finalna akceptacja
rejestru ma 29 asercji; raport regresji zachowuje wcześniejszy wariant z 27.
Sprawdzono schemat, odczyt prefabów/receptur, JSON round trip, powtarzalność,
odciski plików i odrzucanie nieudokumentowanych danych. Samodzielny eksporter
również zakończył się PASS. Pierwszy FAIL katalogu i jego log są zachowane.
Pełnej regresji i benchmarków nie powtarzano.

Dowody danych: [protokół](../reference/REFERENCE_CATALOG.md), [katalog](../../output/reference-catalog.md),
[JSON](../../output/reference-catalog.json), [źródła historyczne](data/castle_story_reference.json).
Dowody testów: [akceptacja](../../output/m0-reference-targeted.json),
[CPU](../../output/m0-reference-regression.json), [GPU](../../output/m0-reference-gpu.json),
[raporty, dane i logi](../../output/m0-reference-logs.zip).

**Następna kolejność:** BH-002 — GameSession i wybór Sandbox/Invasion, na jawnych
autorskich parametrach Blockhold. Uzupełnianie obserwacji i pełnych wariantów
referencji prowadzić dalej przed wdrażaniem odpowiednich funkcji M3–M5.
ID wyposażenia w stojakach/na jednostkach pozostają częścią przyszłego systemu przedmiotów.
Dalej BH-003: fale i wynik.

### M1 — BH-002: GameSession i Sandbox / Invasion (12.10.2026)

Menu uruchamia oba tryby na proceduralnej wyspie, z czterema cywilami i bez
darmowego wyposażenia. Wybrany tryb trafia do sceny przed jej uruchomieniem.
Lokalny `GameSession` przechowuje tryb, rzeczywisty seed, zegar aktywnej symulacji
i stan running/defeat. Zegar startuje po generowaniu i gotowości kolizji,
zatrzymuje się w pauzie i po porażce. HUD pokazuje tryb oraz oba odliczania.

Sandbox blokuje tworzenie przeciwników, także po ręcznym włączeniu spawnera.
Invasion uruchamia obecny spawner bez klawisza P: pierwszy i kolejni wrogowie
co 60 sekund, limit 8 żywych. Są to **autorskie parametry Blockhold** wersji 1,
bez potwierdzonego balansu. Zniszczenie kryształu kończy sesję. Restart zachowuje
tryb i zeruje zegary; menu pozwala wybrać nowy tryb, domyślnie Sandbox.

Opcjonalny rekord `game_session` wersji 1 zapisuje tryb, seed, czas, wynik i wersję
reguł. Istniejący rekord spawnera zachowuje odliczanie i wejście. Walidacja przed
teardown odrzuca błędne typy/czas/seed, niespójną porażkę, nieaktywny kryształ
oraz wrogów/aktywny spawner w Sandbox. Starsze zapisy odtwarzają dawny spawner,
bez wymyślania historii sesji; ich restart przyjmuje Sandbox. Demonstratory
pozostają bez sesji i zachowują dotychczasowe parametry. README wskazuje używany
Godot 4.7.2, ponieważ przygotowanie sceny korzysta z API tej wersji.

**Walidacja: 9 unikalnych zestawów PASS, 12 przebiegów, 553 asercje.**
Finalna akceptacja CPU ma 50 sprawdzeń, GPU 53 wraz z eksportem trzech obrazów;
raporty zachowują też wcześniejszą akceptację 42 CPU i drugi przebieg 50 CPU.
Regresje obejmują sterowanie grą, zapis, RNG, demonstratory, zagrożenie,
wczytywanie przez menu, ustawienia i generację świata. Test używa prawdziwych
scen, kroków fizyki, wroga i pliku zapisu. GPU potwierdza czytelne menu oraz HUD
obu trybów. Pierwszy błąd kompilacji testu (wnioskowanie typu) zachowano w raporcie;
finalne przebiegi nie mają błędów skryptu. Pełnej regresji ani benchmarków nie powtarzano.

Dowody: [reguły i format zapisu](../system/GAME_SESSION.md),
[finalna akceptacja](../../output/m1-session-final.json),
[regresja CPU](../../output/m1-session-regression.json),
[menu/ustawienia/generacja](../../output/m1-session-ui-regression.json),
[GPU](../../output/m1-session-gpu.json), [raporty i logi](../../output/m1-session-logs.zip),
[menu](../../output/session-menu.png), [Sandbox](../../output/session-sandbox.png),
[Invasion](../../output/session-invasion.png).

**Następne: BH-003 — WaveDirector, skończone fale, finał i wynik partii.**
BH-002 nie zamyka całego M1: pozostają zwycięstwo, statystyki, zapis faz fal
i dostrojenie czasu przygotowania do rzeczywistej gospodarki.

### M1 — BH-003: skończone fale, zapis faz i wynik (12.10.2026)

Nowa Invasion używa `WaveDirector`: przygotowanie 300 s, trzy grupy po 2/4/6
przeciwników, odstęp 5 s i przerwy po 60 s. To autorskie reguły Blockhold wersji 2,
bez potwierdzonego balansu. Spawner tworzy encje, a kierownik prowadzi skład,
odliczanie i zakończenie. Nieudane wejście nie zużywa członka fali; długi krok
nie nadrabia kilku spawnów. Żywi członkowie blokują postęp, a deweloperskie
usunięcie wymaga zastąpienia wroga. Powtórzony sygnał śmierci nie daje podwójnego wyniku.

Odparcie finału daje zwycięstwo. Oba wyniki zamrażają grę, pokazują czas, fale,
przybyłych/pokonanych wrogów i końcową populację/HP. Restart zachowuje tryb.
Zapis sesji wersji 2 zawiera wynik, a kierownik wersji 1 — fazę, odliczanie,
postęp i żywe ID. Walidacja przed teardown sprawdza powiązania z encjami,
zgodne zegary i wynik. Odczyt wyniku pozostaje zamrożony. Sesje BH-002 wersji 1
zachowują oryginalny timer, bez wymyślania historii fal.

**Walidacja: 9 unikalnych zestawów PASS, 11 przebiegów, 484 asercje.**
Kierownik: 33; integracja prawdziwych EnemyAI: 28 CPU / 30 GPU. Pozostałe próby
obejmują RNG, zapis, stare zagrożenie, generację, ustawienia oraz start/restart
na GPU. Podglądy zwycięstwa i porażki sprawdzono. Integracja przyspiesza zegary
i używa kontrolowanych obrażeń: nie zastępuje przejścia gospodarki i walki
bez narzędzi testowych. Pełnej regresji ani benchmarków nie powtarzano.
Pierwsze timeouty 180/120 s zachowano; finalna integracja trwała 234 s CPU
i 217 s GPU. Pierwszy test podpisu menu wystartował przed jego aktualizacją;
finalny wariant przeszedł 53 asercje na GPU.

Dowody: [reguły, zapis i ograniczenia](../combat/WAVE_DIRECTOR.md),
[CPU](../../output/m1-waves-regression.json), [integracja CPU](../../output/m1-waves-integration-second.json),
[GPU](../../output/m1-waves-gpu.json), [start/restart GPU](../../output/m1-waves-session-gpu.json),
[raporty i logi](../../output/m1-waves-logs.zip), [zwycięstwo](../../output/invasion-victory.png),
[porażka](../../output/invasion-defeat.png).

**Następne: BH-004 — trwałe intencje ścinania, produkcji i przyzwania.**
M1 nadal wymaga dostrojenia przygotowania i pełnego scenariusza gospodarka →
obrona → finał na kontrolnych mapach. Obserwacje parametrów referencji pozostają otwarte.

### M2 — BH-004: trwała kolejka intencji pracy (12.10.2026)

`task_intents` wersji 1 utrwala ręczne ścinanie, partie produkcji, przyzwanie,
rozbiórkę i bezpośrednie zadania kopania. ID używa wspólnego alokatora świata;
cel drzewa/kryształu/konstrukcji ma trwały ID. Każda produkcja/przyzwanie pozostają
oddzielną płatną operacją. Kopanie przez pasek narzędzi nadal zapisuje istniejącą
flagę. Automatyczne BUILD/HAUL/SUPPLY_RACK i zależności produkcji odtwarzają się
z bieżących danych, bez starych rezerwacji i właścicieli.

Zapis zachowuje aktywność, priorytet i częściowy czas pracy. Nieaktywne zlecenie
nie jest przydzielane ani nie zamawia zależności; wyższy priorytet wyprzedza
bliższy cel. Pola są w modelu, bez nowego edytora w UI. Limit 4096 odpowiada
formatowi danych; odmowa nie wydaje nowego ID. Walidacja przed teardown sprawdza
globalną unikalność ID, typy, ilość, postęp, granice, tożsamość i własność celu.
Przestarzały cel nie wznawia pracy na zastępczej encji. Starsze zapisy bez pola
intencji zachowują dawną rekonstrukcję kolejki.

Dostarczone składniki wracają po odczycie jako fizyczne zasoby z tymi samymi ID,
niesiony składnik pozostaje tym samym ładunkiem. Pracownik odzyskuje logistykę,
odkłada ładunek i rezerwuje recepturę na nowo. Kontynuuje pozostały czas pracy;
stare pokwitowanie nie wykonuje ponownie produkcji ani przyzwania.

**Walidacja: 15 unikalnych zestawów PASS, 23 zaliczone przebiegi, 916 asercji.**
Finalna kolejka: 44; produkcja: 18 CPU / 18 GPU; ścinanie/przyzwanie: 15.
Prawdziwy ruch i fizyka potwierdzają odczyt podczas dostawy i pracy, pojedynczy
miecz z dwóch pierwotnych składników, trzy kłody oraz jeden płatny nowy cywil.
Zachowano testy bilansu, rezerwacji i ID. Regresja zapisu zmienia dawną asercję
„skasuj ręczne zlecenie” na „zachowaj intencję bez dawnego właściciela”.
Historyczne fixture'y pomijają pole, którego wówczas nie było. Pierwsze FAIL
kosztu Kuźni, flagi zamiast zadania, typu testu i dawnego kontraktu są zachowane.
Pełnej regresji ani benchmarków nie powtarzano.

Dowody: [format i zachowanie](../ai/TASK_INTENTS.md), [finalna kolejka](../../output/m2-intents-final.json),
[CPU produkcji](../../output/m2-intents-physics.json), [GPU produkcji](../../output/m2-intents-physics-gpu.json),
[ścinanie/przyzwanie](../../output/m2-intents-actions.json), [własność](../../output/m2-intents-ownership.json),
[migracje/zapis](../../output/m2-intents-migration-regression.json),
[pracownicy](../../output/m2-intents-workers-regression.json), [raporty i logi](../../output/m2-intents-logs.zip).

**Następne: BH-005 — zatrzymanie, obrona, atak, przezbrojenie wybranych cywilów
i powrót do pracy.** Selekcja i ruch grupowy już istnieją; należy je rozszerzyć.

### M2 — BH-005: rozkazy wybranej ekipy i powrót do pracy (12.10.2026)

`GameCommand` wersji 3 dodaje STOP, DEFEND, ATTACK, ATTACK_MOVE i RETURN_WORK;
wersje 1/2 zachowują dawny zakres. Cała własność i wymagane role są sprawdzane
przed przerwaniem zadania pierwszego wykonawcy. Rozkazy idą przez krok fizyki.
Panel wybranej ekipy obejmuje Stop, obronę punktu, atakowanie w drodze,
uzbrojenie oraz Do pracy; PPM na wroga wskazuje konkretny ID. Wojskowe przyciski
filtrują rycerzy, pozostawiając wybranych cywilów przy poprzednim rozkazie.

Stop kończy bezpieczny rozpoczęty krok bez teleportowania. Obrona pilnuje
stałej kotwicy w promieniu 6 m i wraca po utracie celu. Attack-move przechwytuje
dostępnego przeciwnika, wraca do celu i po dotarciu broni punktu. Ręczny atak
śledzi konkretny wrogi ID. Odczyt opcjonalnego `unit_order` wersji 1 zachowuje
pełny cel ruchu, obronę i atak; dawne rekordy domyślnie używają AUTO.
Zwykły ruch nadal anuluje się przy utracie trasy; reset usuwa stare polecenie.

Uzbrój/F/PPM na stojak operują na wybranych cywilach. Jeden miecz ma tylko
jednego rezerwującego; cywile szukają własnych dostępnych stojaków. Normalna
partia nie wybiera pierwszego pracownika przy F bez zaznaczenia. Do pracy
odkłada dokładnie jeden fizyczny miecz na wolnym sąsiednim polu i zmienia klasę
bez leczenia. Odmowa przy braku miejsca zachowuje klasę/wyposażenie. Ponowienie
nie tworzy miecza. Ilość jest zachowana; ID wyposażenia stojaka/jednostki nadal
pozostają zagadnieniem M3. Formacji i lokalnego omijania nie dodano.

**Walidacja: 11 unikalnych zestawów PASS, 15 przebiegów, 553 asercje.**
Finalna granica: 26; fizyka: 27 CPU / 27 GPU; przyciski/PPM: 14 GPU.
Rzeczywisty dostarczony miecz został zużyty przy promocji, odłożony i ponownie
użyty do uzbrojenia. Przeszły obrona/atak/attack-move, Stop w połowie kroku,
odczyt całej trasy, rezerwacja tylko jednego wybranego cywila i anulowanie
gestu przy pauzie. Regresje obejmują dawną selekcję, ruch, polecenia, przezbrojenie,
zapis, zagrożenie oraz intencje gospodarki. Panel i obraz GPU sprawdzono.

Pierwsze FAIL wykryły wznowienie anulowanej trasy i celu sprzed resetu;
poprawiono kod, zachowując stare asercje. Panel przeniesiono nad dolne karty,
aby nie przesłaniał jednostek. Test zaopatrzenia ma limit 60 s dla prawdziwego
HAUL łupu oraz powtórnej dostawy miecza; attack-move czeka na zmianę postawy
w następnym ticku. Pierwsze błędy diagnostyki/typu testu i raporty są zachowane.
Pełnej regresji ani benchmarków nie powtarzano.

Dowody: [sterowanie, zapis i ograniczenia](../ai/UNIT_ORDERS.md),
[finalna granica](../../output/m2-orders-final-core.json), [regresja](../../output/m2-orders-regression.json),
[fizyka CPU](../../output/m2-orders-physics-final.json), [GPU](../../output/m2-orders-gpu-final.json),
[selekcja GPU](../../output/m2-orders-input-second.json), [raporty i logi](../../output/m2-orders-logs.zip).

**Następne: BH-006 — samouczek pierwszej partii i czytelne powody blokad.**
Dalej pozostają M2 formacje/omijanie, M3 ogólna gospodarka i pomiary referencji.

### M2 — BH-006: poradnik i przyczyny oczekiwania, pierwszy przyrost (12.10.2026)

Normalna partia otwiera zwijany poradnik: surowce → magazyn → produkcja →
uzbrojenie → obrona. Kroki można przeglądać przyciskami Wstecz/Dalej.
Obserwacje gotowych budowli, wyposażenia i obrońcy wynikają z bieżącej wyspy;
nie utożsamiają planu lub rezerwacji z ukończeniem. Demonstratory nie pokazują
poradnika. Zamknięcie przez gracza jest respektowane przy odświeżaniu.

Panel wybranej jednostki wyjaśnia Stop, panikę, spadanie, klasę rycerza,
wyposażanie, ruch/pracę, wyłączoną autonomię, flagę, nieudaną próbę dojścia
oraz pustą/zajętą/nieaktywną kolejkę. Dla mieszanej grupy pełne różne powody
są dostępne po najechaniu. Znikają po usunięciu zaznaczenia. Odczyt informacji
nie przydziela zadań, nie rezerwuje materiałów i nie planuje produkcji/tras.
Niepotwierdzony brak składnika lub drogi nie jest podawany jako fakt.

**Walidacja: 7 unikalnych zestawów PASS, 199 asercji końcowej akceptacji.**
Podpowiedzi/grupy: 24; prawdziwe kliknięcia i układ GPU: 18; selekcja: 33;
rozkazy: 14; katalog referencji: 29; karty: 62 CPU / 19 GPU.
Układ poradnika i selekcji sprawdzono dla wszystkich pięciu kroków w 720p.
Pierwszy podgląd ujawnił nakładanie poradnika na stan wyspy; przeniesiono go
obok katalogu. Regresja selekcji wykryła przechwytywanie kliknięć w demonstratorze;
poradnik jest teraz widoczny wyłącznie w normalnej sesji. Pierwsze błędy fixture'a
RNG i typu zmiennej testu oraz raporty FAIL zachowano. Nie wykonano pełnej regresji.

Dowody: [opis i ograniczenia](../ui/FIRST_GAME_HELP.md),
[zebrana akceptacja](../../output/m2-help-acceptance.json),
[GPU i selekcja](../../output/m2-help-final.json),
[grupy i karty](../../output/m2-help-summary-final.json),
[regresje](../../output/m2-help-regression-final.json),
[podgląd](../../output/first-game-help.png), [raporty i logi](../../output/m2-help-logs.zip).

**Następne w BH-006:** szczegółowe braki składników/stacji/pojemności i ich
wznowienie, cele ćwiczeń potwierdzane faktyczną dostawą/produkcją oraz pełna
pierwsza partia bez README. Ten przyrost nie zamyka odbioru BH-006.

### M2 — BH-006: konkretne blokady, trwałe cele i pełny start (12.10.2026)

Wspólny odczyt `work_diagnostics.gd` rozróżnia konkretny brak materiałów i ich
ilości, brak ukończonego producenta/magazynu, zajęte stanowisko, niegotową
podporę oraz stos pełny lub zawierający inny rodzaj urobku. Obce rezerwacje,
HAUL oraz własny urobek flagi są wykluczone z wolnych składników. Cała partia
musi pochodzić z jednego źródła; Kuźnia używa wyłącznie magazynu. Wyświetlane
przyczyny znikają po dostawie, zwolnieniu rezerwacji lub dodaniu palety. Jeden
odczyt na cykl HUD jest współdzielony przez wybraną grupę; nie planuje pracy.

Poradnik koryguje kolejność startu: kamień → Pień Cieśli → kłody/deski → magazyny
→ Kuźnia/miecz → stojak/rycerz → obrona. Kopnięcie bloku wymaga przypisania
cywila do flagi. Zaliczają się faktyczne ścinanie/urobek, ukończone budowle,
transport, produkcja, płatne wyposażenie oraz osiągalny rozkaz obrony. Cele,
krok i zwinięcie panelu utrwala opcjonalny DTO `tutorial_progress` wersji 1;
starszy zapis bez niego nie wymyśla historycznych osiągnięć. Błędny rekord
odrzuca się przed zmianą świata, a odczyt/restart nie nalicza pustych celów.

**Walidacja: 15 unikalnych zestawów PASS, 16 końcowych przebiegów, 629 asercji.**
Blokady: 32; wznowienie z Jolt: 23; opis GPU: 12; zapis celów: 27;
pełny start: 46 CPU / 47 GPU. Dochodzą podpowiedzi/selekcja/rozkazy, magazynowe
receptury, karty, zapis, sesja i katalog referencji. Próba pełnego startu nie
wstrzykuje budowli, przedmiotów ani postępu: jeden cywil zbiera jedno drzewo,
3 kamienie i 1 rudę, buduje Pień, trzy palety, Kuźnię oraz stojak, odczytuje
checkpoint i dochodzi jako płatny rycerz do obrony. Wszystkie pięć ćwiczeń
jest zaliczonych, a zdrowie cywila i Kryształu zachowane.

Jest to kontrolna płaska arena, bez roszczenia o pomiarach Castle Story,
20 proceduralnych seedach lub badaniu użyteczności z nowym ludzkim graczem.
Takie badanie i odbiór całej proceduralnej partii pozostają otwarte. Pierwsze
błędy fixture'a niepodpartej budowy, innego pozostałego braku, mylenia ID
zasobu z ID encji oraz tablicy selekcji są zachowane w raportach. Nie zmieniano
kosztów, testów bilansu ani fizyki w celu obejścia FAIL. Pełnej regresji i
benchmarków nie powtarzano.

Dowody: [format, zachowanie i zakres](../ui/FIRST_GAME_HELP.md),
[zebrana akceptacja](../../output/m2-tutorial-acceptance.json),
[cała partia CPU](../../output/m2-first-party-cpu-final.json),
[cała partia GPU](../../output/m2-first-party-gpu-first.json),
[obraz końca ćwiczeń](../../output/first-party-complete.png),
[blokady i fizyka](../../output/m2-blockers-physics-second.json),
[cele i migracja](../../output/m2-tutorial-progress-first.json),
[regresja sesji](../../output/m2-tutorial-session-regression.json),
[raporty i logi](../../output/m2-tutorial-logs.zip).

**Następne: BH-007 — przeniesienie pięciu zasobów i dwóch receptur do osobnego
katalogu, przy zachowaniu dawnych ID, ilości, kosztów, fizyki i odczytu.**

### M3 — BH-007: pięć zasobów, dwie receptury i migracja (12.10.2026)

Osobny `data/economy_catalog.json` oraz walidowany loader definiują kamień,
rudę, kłodę, deskę i miecz jako rodzaje raw/processed/equipment. Klucze są
niezależne od bajtowego terenu i unikatowego ID sztuki. Katalog dostarcza
nazwy, niezmienione grupy stosów/rozmiary kolizji oraz dwie dotychczasowe
receptury. Domyślne stacje przyjmują ich dane; własne prefabrykaty zachowują
import eksportowanych receptur. Wersja 1 nie pozwala po cichu zmienić bilansu
ani czasu istniejących dwóch przepisów.

Snapshot ma osobny nagłówek katalogu i zgodne klucze dla gruzu, stosów, cargo,
zwrotów escrow, dropów oczekujących na kolider/pulę, kosztów budowli i przyszłego
odzysku zawalenia. Numery materiałów, ID sztuk, rachunki i siatki pozostają
identyczne. Dawne PoC ziemia/złoty blok zachowują dokładne inty i reguły.
Odczyt bez nowych pól jest zgodny, a ponowny zapis dopisuje metadane. Nieznana
wersja/klucz, brak wymaganego pola i rozbieżność odrzucają cały odczyt atomowo.
Kontener zapisu oraz rejestr ID nie zmieniają wersji. Rejestr referencji
obejmuje klucze i hashe nowego pliku oraz loadera.

**Walidacja: 16 unikalnych zestawów PASS, 1678 asercji.** Zestawy obejmują
definicje/kopie, pięć fizycznych palet i dwa oczekujące aliasy, odczyt starego
świata, niepoprawną metadaną, zachowanie ID, ilości i rachunków, zwykły oraz
własny prefab, zależności produkcji, cargo/escrow, fizykę po odczycie i obraz
stosu. Pełny start z jednym cywilem i zebranymi surowcami ponownie przeszedł
na GPU z nowym katalogiem. Kosztów, czasów, bilansu ani fizyki nie zmieniono.
Pełnej regresji i benchmarków nie powtarzano.

Dowody: [definicje i migracja](../economy/ECONOMY_CATALOG.md),
[akceptacja](../../output/m3-economy-acceptance.json),
[definicje/prefaby](../../output/m3-economy-final-core.json),
[stare zapisy i ID](../../output/m3-economy-save-first.json),
[migracja/zależności](../../output/m3-economy-migration-first.json),
[fizyka i stosy](../../output/m3-economy-physics-first.json),
[cała partia i render GPU](../../output/m3-economy-final-gpu.json),
[raporty/logi](../../output/m3-economy-logs.zip).

**Następne M3:** liczba partii i zarządzanie kolejką istniejącej produkcji,
następnie pauza/anulowanie, produkcja ciągła/limit, filtry i model wyposażenia.
Nowe łańcuchy i ich koszty/czasy pozostają uzależnione od pomiarów referencji.

### M3 — partie, pauza, wznowienie i anulowanie produkcji (12.10.2026)

Narzędzie produkcji zamawia 1–20 partii na kliknięcie. Wartość jest pobierana
podczas gestu; każda partia pozostaje osobną trwałą intencją `quantity=1`, z
pełną recepturą, ID i postępem. Przy braku miejsca w kolejce/ID cały pakiet
jest odrzucany bez częściowych partii. GameCommand v4 wprowadza liczebność,
v5 — adresowane ID `SET_INTENT_ACTIVE` oraz `CANCEL_INTENT`; v1–4 zachowują
swój zakres. Powtórzenie, obcy nadawca, stary kontekst i podmieniona stacja
nie tworzą/zmieniają zlecenia.

Przycisk Kolejka otwiera 20 wierszy na stronę, zachowując istniejące elementy.
Pauza zwalnia wykonawcę, rezerwacje i fizyczne składniki, zachowując czas;
wznowienie zbiera komplet i kontynuuje. Usuń kasuje tylko wskazaną partię.
Zależności przerwanego rodzica są odwoływane, a pozostałe aktywne zamówienia
planują je ponownie. Nie ma obietnicy produktu ze wstrzymanej partii. Stary
format intencji zachowuje pauzę i wyklucza usunięte zamówienie. Panel nie
zasłania stacji przed otwarciem, respektuje menu pauzy i nie przepuszcza klików.

Native Jolt udowadnia 3 pierwotne kłody → 6 desek po częściowym checkpointcie.
Druga próba przerywa pracę Kuźni, odnosi oba pierwotne składniki, odczytuje
dwie wstrzymane partie, wznawia czas, anuluje pierwszą i wytwarza drugą jako
jeden miecz z tych samych dwóch sztuk. Własne ID składników i bilans są
zachowane w obu zwrotach. Regresja obejmuje stare polecenia, intencje,
zależności, selekcję, rozkazy oraz karty; GPU sprawdza prawdziwe przyciski
i paginację 25 partii. Kosztów/czasów nie zmieniano. Pełnej regresji nie powtarzano.

Dowody: [sterowanie i format](../economy/PRODUCTION_QUEUE.md),
[zebrana akceptacja](../../output/m3-queue-acceptance.json),
[3 kłody/6 desek](../../output/m3-batches-physics-first.json),
[dwa zwroty i końcowy miecz](../../output/m3-queue-physics-first.json),
[zależności](../../output/m3-queue-dependency-first.json),
[przyciski i paginacja](../../output/m3-queue-input-second.json),
[regresja](../../output/m3-queue-final-regression.json),
[raporty/logi](../../output/m3-queue-logs.zip).

**Następne M3:** produkcja ciągła i do docelowego zapasu, następnie filtry
magazynów oraz ogólny model wyposażenia. Pomiary nowych łańcuchów nadal otwarte.

### M3 — produkcja ciągła/do zapasu i filtrowane palety (12.10.2026)

Selektor produkcji ma Partie, Ciągle, Do zapasu i Wyłącz. Polityka gotowego
stanowiska utrzymuje jedną własną partię; docelowy zapas 1–100 uwzględnia
istniejące rzeczy, transport, escrow, dropy oczekujące, odzysk i aktywne
produkty innych zamówień. Cel 3 przy partii 2 desek daje 4 sztuki, a zużycie
dwóch na rzeczywiste budowle wznawia uzupełnienie. Zakładka Automatyzacja
pozwala wstrzymywać/wznawiać/usuwać politykę. Opcjonalny DTO zachowuje cel,
aktywność, ID stanowiska i zarobiony czas; Native checkpoint wychwycił brak
aktualizacji czasu w partii automatycznej, co poprawiono w WorkerAI.

**Polityki: 11 unikalnych zestawów PASS, 319 asercji.** Próba Jolt obejmuje
checkpoint podczas pracy, osiągnięcie celu, odczyt, dwa rzeczywiste koszty
budowy, uzupełnienie, brak rosnącej kolejki bez surowca, pauzę i wznowienie
po dostawie. GPU potwierdza ustawienie i kontrolę polityki. GameCommand v6
sprawdza ID/revizję konstrukcji; starsza koperta nie deklaruje nowego typu.

Magazyny mają osobne narzędzie boczne: wybór rodzaju i limitu dostaw 1–4.
Zmiana rodzaju/limitu zachowuje zamrożony dotychczasowy towar, nawet ponad
nowy limit. Kurier ponownie sprawdza przyjęcie podczas niesienia, wybiera
inną paletę lub bezpiecznie odkłada ładunek. Wersjonowany filtr jest związany
z konkretnym ID palety; odczyt nie używa limitu jako kasowania istniejących
sztuk. Starsze zapisy/reset mają reguły domyślne. GameCommand v7 dodaje zmianę
filtra z ochroną celu i zaufanego nadawcy.

**Filtry: 11 unikalnych zestawów PASS, 539 asercji.** Objęto przyjęcie dwóch
sztuk i odmowę trzeciej, zmianę zajętego stosu na inny rodzaj/limit, zachowanie
ID, odczyt, opróżnienie i późniejszą nową dostawę, błędne dane i podmienioną
paletę. Native zmienia filtr w trakcie rzeczywistego HAUL i dostarcza ten sam
ID rudy do alternatywnego magazynu. GPU potwierdza wybór palety/Zastosuj,
pauzę oraz regresje polityk, selekcji i kart. Pierwszy fixture UI umieszczał
paletę poniżej otaczającego terenu; poprawiono scenariusz na normalny plan
nad podłożem, zachowując prawdziwy raycast i asercje. Pełnej regresji nie powtarzano.

Dowody: [polityki i zapis](../economy/PRODUCTION_QUEUE.md),
[akceptacja polityk](../../output/m3-policy-acceptance.json),
[częściowy checkpoint/Jolt](../../output/m3-policy-physics-third.json),
[polityki GPU](../../output/m3-policy-input-first.json),
[filtry i zapis](../economy/STOCKPILE_FILTERS.md),
[akceptacja filtrów](../../output/m3-filters-acceptance.json),
[przekierowanie Jolt](../../output/m3-filters-physics-second.json),
[ustawienia GPU](../../output/m3-filters-input-second.json),
[regresja wejścia](../../output/m3-filters-final-input.json),
[raporty polityk](../../output/m3-policy-logs.zip), [raporty filtrów](../../output/m3-filters-logs.zip).

**Następne:** ogólny model wyposażenia i ID sprzętu, więcej rodzajów zadań
obszarowych, formacje/omijanie oraz pomiary nowych łańcuchów. Te elementy
nie zostały zaliczone przez wykonane przyrosty gospodarki.

### M3 — końcowa integracja gospodarki i czytelność kolejek

**13 zestawów PASS, 373 asercje** w dobranej regresji, bez powtarzania całej
grupy 130 testów. Native Kuźnia przerywa automatyczną częściową pracę,
odnosi oba składniki z pierwotnym ID, zapisuje pauzę i czas, wznawia,
wyłącza w trakcie pracy, zwraca je ponownie i wykonuje ręcznie jeden fizyczny
miecz. Pierwsza asercja końcowa używała bilansu zawierającego obietnicę,
więc została poprawiona na rzeczywisty produkt; wcześniejsze FAIL są zachowane.

SaveManager zapisuje równocześnie wstrzymaną ręczną partię, osobny cel
automatyzacji i filtr zajętej palety. Rzeczywisty plik zachowuje oba czasy,
ID, menu pauzy i towary ponad nowy limit/innego rodzaju; wadliwa transakcja
nie zastępuje wcześniejszego poprawnego pliku. Stare polecenie sprzed odczytu
nie może nadpisać przywróconego filtra. Końcowe próby pełnej pierwszej partii
i odczytu potwierdzają wspólną regresję mechanik.

Wiersze kolejki otrzymały podpowiedzi rzeczywistych braków i pauzy; opis celu
odróżnia gotowy towar od zamówienia. Korzystają ze wspólnej migawki HUD,
bez nowego planowania, rezerwacji czy ID. Zmiana zakładki wraca na pierwszą
stronę. Panel magazynu pokazuje zawartość stosu i osobno obowiązującą regułę,
odświeża status bez resetowania edycji i zamyka stare ustawienia zastąpionej
palety. Nowa paleta ignoruje poprzedni filtr także w kontrolkach i opisie.
GPU potwierdza zmianę dwóch sztuk rudy na filtr desek/limit 1 z zachowaniem
obu ID oraz render przy wysokości 720 pikseli.

Dowody: [końcowa akceptacja](../../output/m3-economy-final-acceptance.json),
[pauza rzeczywistej automatyzacji](../../output/m3-policy-pause-physics-third.json),
[plik wspólnych reguł](../../output/m3-economy-rules-file-first.json),
[diagnostyka](../../output/m3-economy-final-diagnostics.json),
[GPU 720](../../output/m3-economy-final-ui-720.json),
[zastąpiona paleta](../../output/m3-economy-final-replacement.json),
[podgląd 720](../../output/stockpile-filter-720.png),
[archiwum raportów i logów](../../output/m3-economy-final-logs.zip).

### M3 — definicja wyposażenia i trwałe ID mieczy

**18 zestawów PASS, 547 asercji** w dobranej regresji. Wyposażenie ma osobny
katalog definicji i klucz `knight.sword` wskazujący istniejący przedmiot oraz rolę.
Koszt nadal wynosi jeden miecz; model tarczy jest częścią wizualizacji rycerza.
Pozostałe klasy, zestawy wielu przedmiotów i amunicja pozostają otwarte.

Ta sama sztuka zachowuje ID przez magazyn/cargo/stojak/pracownika/odłożenie.
Zniszczenie stojaka i śmierć wyposażonego pracownika publikują drop z tym samym
ID. Przekazanie aktualizuje obu właścicieli przed sygnałem: Native sprawdza
poprawność snapshotu także w synchronicznym obserwatorze wyposażenia.
Obieg obejmuje dwa rzeczywiste uzbrojenia, powrót do stojaka, śmierć oraz
odczyt dropu czekającego na budżet puli; potwierdzony na CPU i GPU.

`entity_identity` v5 wymaga ID i klucza wyposażenia w zapisanych pracownikach
i stojakach. Unikalność obejmuje również pozostałe encje, cargo, zasoby,
budowy i intencje. Błędne dane odrzucane są przed teardown. Stare wersje
migrują dawną sztukę na jedno świeże ID; resave/odczyt nie przydziela go drugi raz.
Rzeczywisty SaveManager potwierdza odczyt różnych ID w stojaku i na rycerzu.

Pierwszy test po śmierci indeksował listę żywych pracowników, choć jej brak
jest prawidłowy; poprawiono fixture, zachowując kontrolę dropu i braku
fantomowego wyposażenia. Wcześniejszy FAIL/timeout i logi są zachowane.
Katalog referencji odczytuje teraz definicję sprzętu z odciskiem źródła,
bez nadawania parametrom Blockhold statusu pomiarów Castle Story.

Dowody: [reguły i migracja](../economy/EQUIPMENT_IDENTITY.md),
[akceptacja](../../output/m3-equipment-acceptance.json),
[plik i katalog](../../output/m3-equipment-final-save.json),
[rzeczywisty obieg](../../output/m3-equipment-final-physics.json),
[obieg GPU](../../output/m3-equipment-gpu-physics.json),
[regresja selekcji/panelu](../../output/m3-equipment-reference-gpu.json),
[archiwum](../../output/m3-equipment-logs.zip).

**Następne:** miejsca docelowe grup i oczekiwanie na graf, później lokalne
omijanie, rodzaje stref i kolejne zmierzone produkty. Nie zaliczono tych
obszarów przez testy samego wyposażenia.

### M2 — różne miejsca grup i trwałe oczekiwanie na graf

**14 zestawów PASS, 449 asercji** w dobranej akceptacji (CPU/GPU), z odczytem
pliku i dotychczasowym obiegiem wojskowym. GameCommand v8 przydziela różne
połączone miejsca dla MOVE/DEFEND/ATTACK_MOVE, omijając cele innych pracowników.
Preflight sprawdza całą grupę przed przerwaniem pracy. Stare koperty zachowują
wspólny cel; v8 przyjmuje opcjonalny boolean `spread`. Pojedyncza jednostka
zachowuje dokładny punkt. Przydział jest niezależny od kolejności listy aktorów.

Native przeprowadza trzech pracowników przez jednokomórkową bramę, zapisuje
marsz, odtwarza pełne indywidualne cele i kończy na trzech różnych pozycjach.
Potem potwierdza różne kotwice obrony oraz zakończenie ataku w drodze.
GPU powtarza rzeczywisty obieg i PPM dwóch zaznaczonych jednostek.

Niepełny graf tworzy trwały zamiar oczekiwania; po spójnej aktualizacji
koordynator rozpoczyna ruch sam. Snapshot przechowuje tylko kind/aktorów/cel
i tryb rozdziału, bez ścieżek/rezerwacji/Node. Stop lub nowy rozkaz usuwa
wybranych członków z oczekiwania, pozostali zachowują zamiar. Pauza i wynik
blokują wykonanie. Walidacja odrzuca cudzych/nieznanych/martwych aktorów,
zduplikowane przydziały, złe rodzaje/typy i rozkazy wojskowe dla cywilów.

Druga próba Native wykonuje rzeczywiste porcjowane zmiany terenu/grafu,
zapis w oczekiwaniu i wznowienie po odczycie oraz po aktualizacji na żywo.
Przebudowa w połowie fizycznego kroku zachowuje także już przypisane MOVE,
bez teleportacji i utraty celu. Diagnostyka/HUD nazywa oczekiwanie na graf,
a brak drogi w stabilnym preflight zachowuje wcześniejsze rozkazy.
Wspólny plik SaveManager zachowuje zamiar wraz z polityką, partią i filtrem.

Nie zaliczono jeszcze lokalnego omijania pracowników w marszu: kapsuły mają
dotychczasową warstwę i mogą chwilowo dzielić punkt bramy. Potwierdzono
osobne miejsca końcowe i ciągłość zamiaru, nie cały warunek ukończenia M2.
Limity planera są opisane w [regułach ruchu grup](../ai/GROUP_MOVEMENT.md).

Dowody: [akceptacja](../../output/m2-group-acceptance.json),
[preflight i DTO](../../output/m2-group-final-core.json),
[rzeczywista przebudowa podczas marszu](../../output/m2-group-navigation-midmarch-first.json),
[brama i oczekiwanie GPU](../../output/m2-group-gpu-physics.json),
[PPM/panel](../../output/m2-group-navigation-final-input.json),
[wspólny plik i regresja rozkazów](../../output/m2-group-file-physics-regression.json),
[archiwum](../../output/m2-group-logs.zip).

**Następne:** lokalne omijanie, reguły ruchu w ciasnych przejściach i próby
naprzeciwległych grup; dalsze rodzaje stref i zmierzone receptury nadal otwarte.

### M2 — kooperacja kroków i lokalne omijanie pracowników

**19 zestawów PASS, 401 asercji** w dobranej akceptacji. Aktualne pole i koniec
rozpoczętego kroku wyznaczają zajętość; kolejny pracownik czeka na odstęp.
Przy ruchu naprzeciwległym ID rozstrzyga próbę obejścia. AStar omija zajęte
punkty i zablokowaną pierwszą krawędź w zapytaniu bez yield/callbacków,
odtwarzając całą strukturę przed zwrotem. Cel i rezerwacje materiałów nie znikają.

Bezczynny autonomiczny cywil może ustąpić na podparte pole, gdy trzeba zająć
jego miejsce albo obejście jest niemożliwe. Stop, flaga i aktywna praca nie są
samowolnie przesuwane. Miejsca obsługi palet, warsztatów, stojaków i rytuału
pomijają zajęte stanowiska i cele kolegów. Watchdog nadal wykrywa utknięcie
na koliderze, lecz nie traktuje prawidłowego oczekiwania na odstęp jako awarii.

Native i GPU potwierdzają zamianę sąsiednich celów po checkpointcie,
odległości kapsuł w całym mijaniu, ustąpienie i niezmieniony Stop. Trzech
pracowników przechodzi po orientowanych schodach w korytarzu szerokości
jednego pola; zapis w podejściu/wspinaniu odtwarza cele i nie powoduje upadku.
Przydział wysyła wcześniejsze osoby na dalsze miejsca, żeby nie zamknęły
dojścia do pozostałych celów. Regresja bramy wykryła potrzebę preferowania
obejścia przed przesuwaniem już przybyłego kolegi; poprawiono tę kolejność.

Kurier omija zatrzymanego pracownika przy palecie i dostarcza jedną oryginalną
sztukę rudy z tym samym ID; odczyt zachowuje wynik. Pełny start poradnika,
pauza automatycznej Kuźni, zmiana filtru podczas transportu, płatny obieg
uzbrojenia oraz wejście RTS przeszły dobraną regresję. Pierwszy błąd typu
zmiennej/timeout i wcześniejszy FAIL bramy są zachowane w raportach.

Odstępy wynikają z żywych pozycji i odcinków; nie ma trwałej tabeli roszczeń
komórek do zapisu. Przeciwnicy mają dotychczasowy motor, a benchmark
50 pracowników/100 wrogów i pełna matryca ciasnych przejść są nadal otwarte.
Nie zaliczono jeszcze grup selekcji i zaznaczania po klasie z całego zakresu M2.

Dowody: [reguły i ograniczenia](../ai/WORKER_TRAFFIC.md),
[akceptacja](../../output/m2-traffic-acceptance.json),
[mijanie i brama](../../output/m2-traffic-third-integration.json),
[schody/odczyt](../../output/m2-traffic-stairs-first.json),
[transport](../../output/m2-traffic-haul-first.json),
[gospodarka](../../output/m2-traffic-economy-regression.json),
[GPU](../../output/m2-traffic-gpu-physics.json),
[wejście](../../output/m2-traffic-final-input.json), [archiwum](../../output/m2-traffic-logs.zip).

Dodatkowa regresja sesji potwierdza odczyt fal i odrzucenie świeżego rozkazu
po wyniku także przy chwilowo odblokowanej pauzie UI. Pierwszy limit 180 s
przerwał końcową migrację bez błędu skryptu; pełny ponowny przebieg zakończył
się PASS po 186 s: [raport](../../output/m2-group-session-waves-final.json).

### M2 — grupy zaznaczenia i własne klasy

**8 zestawów PASS, 134 asercje.** Narzędzie Zaznacz ma wybór własnych żywych
cywilów/rycerzy, selektor grupy i przyciski Zapisz/Wybierz. Ctrl + 1–9 zapisuje,
1–9 wywołuje, Shift dodaje. Fokus tekstu i pauza nie tworzą przypadkowej grupy;
zwykłe cyfry w jawnej konsoli deweloperskiej zachowują wybór demonstratora.
Nie ma zmiany rozkazów ani darmowego wyposażenia przy samym zaznaczaniu.

Opcjonalny DTO `selection_groups` zapisuje sloty i stabilne ID. Odczyt
wiąże je z nowymi obiektami, nie dawnymi referencjami. Błędny/cudzy/martwy
członek, slot, typ lub duplikat odrzuca plik przed teardown. Śmierć nie powoduje
dziedziczenia członkostwa przez nowy aktor. Starszy zapis/reset ma puste grupy.
Rzeczywisty SaveManager przechowuje je obok oczekującego ruchu, produkcji i filtrów.

GPU potwierdza przyciski, Ctrl/Shift, odczyt, pauzę i fokus LineEdit oraz 720p.
Pierwszy test klawiszy wysyłał press/release w jednej klatce; helper zachowuje
rzeczywisty odstęp między zdarzeniami. Początkowe FAIL/timeout są zachowane.
Regresja zachowuje selekcję RTS, rozkazy, poradnik, kolejki i filtry. Pełnej
regresji ani benchmarków dużej armii nie wykonano.

Dowody: [reguły](../ui/SELECTION_GROUPS.md),
[akceptacja](../../output/m2-selection-groups-acceptance.json),
[klawisze/plik](../../output/m2-selection-groups-final-file.json),
[regresja wejścia](../../output/m2-selection-groups-final-regression.json),
[720p](../../output/selection-groups.png), [archiwum](../../output/m2-selection-groups-logs.zip).

**Następne:** zadania obszarowe M3, dalsze zmierzone produkty i matryca
dużych/naprzeciwległych grup. M2 ma teraz główne narzędzia kontroli, lecz
nie zaliczono skali ani wszystkich przypadków ciasnych przejść.

### M3 — ścinanie obecnych drzew z prostokąta

**14 zestawów PASS, 199 asercji** w dobranej regresji. Kop / Ścinaj przyjmuje
Alt + przeciągnięcie LPM pomiędzy punktami terenu; release wybiera obecne
własne/neutralne drzewa w kolumnach X/Z. Podgląd nie daje zasobów i nie tworzy
flagi kopania. Release nad HUD, utrata wejścia, zmiana narzędzia i pauza anulują gest.

GameCommand v9 dodaje CHOP_AREA. Kolejka pomija już przyjęte cele, sprawdza
limit 256 nowych drzew, dostępne intencje i ID przed pierwszym append oraz
publikuje całość jednym sygnałem. Niepełna pojemność odrzuca całą partię.
Intencje używają rzeczywistych ID drzew; odczyt, pauza i wznowienie nie ścinają
ponownie ukończonych celów. Panel Zlecenia drzew daje współrzędne, stan,
pauzę/wznowienie/usunięcie jednego celu.

Native na CPU/GPU ścina jeden z dwóch celów, zapisuje drugi w pauzie, odczytuje,
wznawia i uzyskuje dokładnie sześć kłód. Drzewo spoza obszaru pozostaje.
GPU potwierdza prawdziwy gest, przyciski, brak przypadkowej flagi i anulowanie.
Pierwszy assert begin wykonywał się przed przetworzeniem fizycznej kolejki;
helper czeka teraz również na następną klatkę, zachowując prawdziwe wejście.
Pojedyncze CHOP, intencje, produkcja, zaznaczanie, karty i kolejki przeszły regresje.

To lista obecnych drzew, nie trwała ogólna flaga z automatycznym przyjęciem
przyszłych drzew. Limity pracowników, zbieranie/sprzątanie/tunele oraz pełny
model stref M3 są otwarte; nie dodano niezmierzonych materiałów/czasów.

Dowody: [reguły](../world/CHOP_AREA.md), [akceptacja](../../output/m3-chop-area-acceptance.json),
[preflight/wejście](../../output/m3-chop-area-final-core-input.json),
[rzeczywiste ścinanie](../../output/m3-chop-area-physics-first.json),
[fizyka GPU](../../output/m3-chop-area-gpu-physics.json),
[panel](../../output/m3-chop-area-queue-second.json),
[intencje](../../output/m3-chop-area-intents-regression.json),
[archiwum](../../output/m3-chop-area-logs.zip).

### M3 — edycja priorytetów intencji

**8 zestawów PASS, 83 asercje.** GameCommand v10 dodaje zmianę priorytetu
−10…10 istniejącej własnej intencji. Panel produkcji i ścinania udostępnia
pole liczbowe. Wyższy priorytet decyduje o następnej pracy; nie przerywa
rozpoczętej, nie zeruje czasu ani nie zwraca zarezerwowanych materiałów.
Automatyczne zależności dziedziczą priorytet i reagują na kolejną zmianę.
Save/load zachowuje wybór. Błędny typ/zakres, nieaktualny ID, stara wersja
rozkazu, ponowne wykonanie oraz pauza nie wywołują nieprawidłowej zmiany.
Native CPU/GPU sprawdza wybór dalszego drzewa o wyższym priorytecie po odczycie.

Dowody: [reguły](../economy/PRODUCTION_QUEUE.md),
[akceptacja](../../output/m3-priority-acceptance.json),
[archiwum](../../output/m3-priority-logs.zip).

### M11 — trzy sloty ręczne i oddzielny autozapis

Menu główne i pauza oferują trzy niezależne zapisy oraz odczyt autozapisu.
Slot 1 zachowuje dotychczasowy plik. Domyślny autozapis co pięć minut aktywnej
partii pomija pauzę, generowanie, demonstratory, zajętą transakcję i wynik gry.
Nowa sesja zeruje timer; wybór slotu i przełącznik są pamiętane po restarcie.
Każdy plik korzysta z istniejącej zweryfikowanej transakcji i własnej kopii.
Przy autozapisie wybrany ręczny slot nie zmienia się. Uszkodzenie jednego
slotu nie wpływa na pozostałe ani na bieżący świat.

Sprawdzono niezależne odczyty, błąd tymczasowego pliku, uszkodzony slot,
interwał i preferencje. GPU wykonuje kliknięcia zapisu, odczytu i przełącznika
oraz sprawdza 720p. Pierwsze próby używały nieprzeskalowanych współrzędnych
myszy; test uwzględnia teraz transformację viewportu. Zachowano raporty błędów.
Dotychczasowe testy menu pauzy, pełnego save/load i katalogu przeszły regresję.
Pełna matryca zabicia procesu, eksport, CI i końcowy odbiór M11 są otwarte.

Dowody: [obsługa](../system/SAVE_SLOTS.md), [720p](../../output/save-slots.png),
[akceptacja](../../output/m11-save-slots-acceptance.json),
[archiwum](../../output/m11-save-slots-logs.zip).

M11: **5 zestawów PASS, 224 asercje**, obejmujące nowy zapis i interfejs,
dotychczasowy save/load, przepływ menu oraz rejestr referencji.

### M3 — panel pozostałych ręcznych intencji

Kopanie pojedynczego celu, rozbiórka i przywołanie mają wspólny widok z nazwą,
współrzędnymi, pauzą/wznowieniem, usunięciem i priorytetem. Narzędzia Przywołaj
i Rozbierz udostępniają „Zlecenia pracy”; w narzędziu Kop selektor istniejącego
panelu pozwala przejść ze ścinania do innych intencji. Lista zawiera wyłącznie
ręczne zadania z trwałym ID, bez automatycznego transportu lub blueprintów.
Do dwudziestu wierszy na stronę; sortowanie według priorytetu i ID dotyczy
widoku, bez przestawiania listy menedżera ani przerywania rozpoczętej pracy.

GPU sprawdza rodzaje celów, rzeczywiste przyciski, strzałkę priorytetu, zmianę
widoku, kolejne strony, odczyt, blokadę w pauzie i 720p. Wielokrotne odświeżenie
nie zmienia zadań ani licznika ID. Pierwszy test klikał ukryty panel po odczycie,
który zgodnie z regułami wraca do Zaznacz; test wybiera ponownie narzędzie.
Zachowano raport. Regresje obejmują intencje, produkcję, ścinanie i automatyzację.

Dowody: [reguły](../economy/PRODUCTION_QUEUE.md), [ekran](../../output/manual-queue.png),
[akceptacja](../../output/m3-manual-queue-acceptance.json),
[archiwum](../../output/m3-manual-queue-logs.zip).
Dalsze M3: trwałe ogólne strefy, zbieranie/sprzątanie/tunele, limity ekipy
oraz kolejne zmierzone łańcuchy. Nie zaliczono pełnej regresji 151 zestawów.
Panel pozostałych intencji: **8 zestawów PASS, 109 asercji** w dobranej regresji,
z uwzględnieniem odczytu, rzeczywistego wejścia oraz zachowanej automatyzacji.

Końcowy odbiór slotów po zerowaniu timera odczytu i regresji odzyskiwania: **7 zestawów PASS, 274 asercji**. Szczegóły i wcześniejsze próby zachowano w raporcie oraz archiwum M11. Sesję wdrażania zakończono przy 2% pozostałego limitu pięciogodzinnego; dalsze otwarte zadania pozostają w planie.

### M3 — pauza i wznowienie kamieniołomów (13.10.2026)

Karta każdej Kopalni ma Pauza/Wznów. Flaga zachowuje ekipę, geometrię i rewizję;
wstrzymuje nowe podzadania oraz naliczanie czasu już rozpoczętego wydobycia.
Pracownik może dokończyć dojście i dostawę wcześniej wydobytego surowca.
Animacja oraz dźwięk kopania ustają. Wznowienie bieżącej sesji kontynuuje tę samą
rezerwację i osiągnięty czas. Oczekujące potwierdzenie wydobycia pozostaje
w kolejce świata; pauza nie usuwa bloku ani nie tworzy ID dropu. Wznowienie
wykonuje je raz, a zmiana strefy/usunięcie flagi unieważniają stary cel.

GameCommand v11 dodaje SET_MARKER_ACTIVE z ID, rewizją i booleanem. Odmowa
błędnego payloadu, starej wersji, cudzej/nieaktualnej flagi, powtórzenia i pauzy
gry następuje przed zmianą. Stan work_enabled ma opcjonalne pole checkpointu;
niepoprawny typ odrzuca odczyt przed teardown, brak pola oznacza dawną aktywną
flagę. Ekipy i częściowy czas automatycznych podzadań nadal nie są checkpointem:
po odczycie potrzebny jest ręczny przydział, a pozostały blok ma nowe podzadanie.

Native CPU/GPU bada rzeczywiste dojście, pauzę dłuższą od czasu kopania,
zachowanie właściciela i czasu, zatrzymanie animacji oraz pojedynczy surowiec.
Osobny przebieg bada ukończone kopanie oczekujące na aplikację świata.
GPU sprawdza przyciski, kropki przydziału, plik ZSTD, odtworzoną kartę,
pauzę gry i realne kliknięcie w 720p. Przycisk leży obok tytułu, zachowując
odstęp od paska narzędzi. Diagnoza i poradnik wskazują pauzę kopalni.

Pierwsze próby wykryły inferencję WeakRef, zbyt wczesny odczyt odroczonej karty,
brak pola screen w kolejce kliknięcia i zwiększenie wysokości karty.
Poprawiono kod i oczekiwanie fixture; zachowano raporty błędów oraz timeoutu.
Regresje flag, górników, kart, GameCommand, zapisu, poradnika i katalogu przeszły.
Pełnych 154 zestawów i benchmarków dużej armii nie uruchamiano.

Dowody: [reguły](../ai/TASK_MARKERS.md), [ekran](../../output/marker-activity.png),
[akceptacja](../../output/m3-marker-activity-acceptance.json),
[archiwum](../../output/m3-marker-activity-logs.zip).
Dalsze M3: trwałe ogólne strefy ścinania/zbierania/sprzątania, tunele,
limity ekipy i kolejne zmierzone łańcuchy. Samo wstrzymanie kopalni nie
zamyka pozostałego zakresu M3.

Bieżący odbiór: **14 zestawów PASS, 477 asercji**; zestaw fizyki liczony osobno dla CPU i GPU.

### M3 — limit nowych przydziałów ekipy kopalni (13.10.2026)

**18 zestawów PASS, 442 asercje** w dobranej regresji. Karta Kopalnia ma pole
Limit: 0 = bez limitu, 1–4096 = limit nowych przydziałów. Domyślne ustawienie
zachowuje duże dotychczasowe ekipy. Obniżenie nie zwalnia członków, nie przerywa
ich zadań ani nie upuszcza ładunku. Ponowne wskazanie tego samego członka nie
restartuje pracy i nie zajmuje kolejnego miejsca. Rycerze nie zajmują miejsc
przeznaczonych dla nowych górników.

Grupowy ASSIGN_MARKER sprawdza miejsce na wszystkich nowych członków przed
pierwszym abort lub anulowaniem oczekujących ruchów. Odmowa marker_capacity
zachowuje poprzednie flagi, zadania i ruch; HUD wskazuje mniejsze zaznaczenie
albo zwiększenie limitu. WorkerAI, TaskManager i sama flaga stosują ten sam
warunek. Zwolnienie członka otwiera miejsce dopiero poniżej nowego limitu.

GameCommand v12 dodaje SET_MARKER_LIMIT z ID, rewizją i całkowitym limitem.
Stara wersja, payload poza zakresem/z błędnym typem, cudza/nieaktualna flaga
oraz pauza gry nie zmieniają ustawienia. Opcjonalny worker_limit zachowuje
limit w pliku; brak pola i dawne max_workers nadal oznaczają brak ograniczeń.
Odczyt zachowuje dotychczasową zasadę ręcznego ponownego przydziału ekipy.

Native CPU/GPU sprawdza dwóch fizycznie pracujących górników, obniżenie limitu,
pauzę, niezmienione rezerwacje/czas, odmowę trzeciemu i dokładnie dwa dropy.
GPU sprawdza szybkie strzałki, prawdziwy PPM, kropki, plik ZSTD i 720p.
Regresja zachowuje m.in. 70-osobową domyślną ekipę, stare przydziały, rozkazy,
pauzę kopalni, produkcję, filtry, odczyt i rejestr referencji.

Wykryto rzeczywisty błąd kolejki wejścia: release nad HUD usuwał także polecenie
SpinBox wysłane na press przed krokiem fizyki. Anulowanie gestów świata
zachowuje teraz jawne polecenia kontrolek; pauza i utrata fokusu nadal czyszczą
całość. Karta odświeża anulowane/odrzucone ustawienie do rzeczywistej wartości.
Pierwsze próby wejścia miały też niespójne współrzędne/maski myszy i flagę pod
panelem zaznaczonych jednostek. Fixture używa lokalnego wejścia viewportu,
poprawnych masek i widocznej flagi. Błędne diagnostyczne zapytanie ray poza
krokiem fizyki usunięto z testu; raporty wcześniejszych FAIL zachowano.

Dowody: [reguły](../ai/TASK_MARKERS.md), [karta 720p](../../output/marker-worker-limit.png),
[akceptacja](../../output/m3-marker-worker-limit-acceptance.json),
[archiwum](../../output/m3-marker-worker-limit-logs.zip).
Nie wykonano pełnej regresji 157 zestawów ani benchmarków armii. Dalej pozostają
trwałe ogólne strefy ścinania/zbierania/sprzątania, tunele i kolejne zmierzone
łańcuchy; limit kopalni nie domyka całego M3.

### M3 — filtry materiałów kopalni (13.10.2026)

Karty kopalni mają Ziemia/Kamień/Ruda/Inne. Filtr dotyczy nowych celów;
rozpoczęte roszczenie i transport kończą się. Pominięta bryła blokuje niższą
warstwę i nie powoduje fałszywego ukończenia flagi. Diagnoza wskazuje filtr.
Domyślna maska 15 zachowuje dawną pracę, maska 0 zachowuje pustą kolejkę
nowych celów oraz przydział ekipy. GameCommand v13 i opcjonalne pole
material_filter checkpointu mają walidację typu/zakresu, własności i rewizji.

Native Jolt potwierdza dokończenie rozpoczętego kamienia po zmianie filtru,
wydobycie nowej rudy, pozostawienie drugiego kamienia oraz dokładnie dwa
fizyczne zasoby. GPU bada realne checkboxy, szybki press/release, ZSTD,
odczyt, pauzę i układ 720p. Pierwsza próba wykryła nachodzenie powiększonej
karty na pasek narzędzi; układ uwzględnia teraz minimalną wysokość kart.
Ponowny odbiór filtrów, limitu, pauzy i kart przeszedł. Dobraną regresję
kopalni, spirali, rozkazów, zapisu i diagnoz wykonano bez błędów skryptów.

Dowody: [reguły](../ai/TASK_MARKERS.md), [karta 720p](../../output/marker-filter.png),
[odbiór](../../output/m3-marker-filter-acceptance.json),
[archiwum prób](../../output/m3-marker-filter-logs.zip).
Pełnej regresji wszystkich zestawów nie wykonano. Dalej pozostają trwałe
strefy ścinania/zbierania/sprzątania, tunele oraz kolejne zmierzone łańcuchy.

### M3 — trwałe strefy ścinania i transport kłód (13.10.2026)

Kop/Ścinaj ma opcjonalną Trwałą strefę dla gestu Alt+LPM. Jedna flaga
Ścinanie zachowuje obszar także po wyczerpaniu obecnych drzew; nie odradza
drzew. Ręczny przydział PPM, pauza, limit, przesuwanie, resize i Edytuj
na karcie działają z typowanym CHOP_TREE oraz stabilnymi ID pni.
Nakładające się strefy i jednorazowe zlecenia współdzielą rezerwacje.
Przydzielony drwal obsługuje własne trzy kłody przed kolejnym drzewem.
Pełny magazyn nie gubi materiału, a brak magazynu pozostawia go dla budowy.

GameCommand v14 dodaje FORESTRY_AREA. Save/Load zachowuje typ, obszar,
pauzę i limit; ekipa po odczycie nadal wymaga ponownego ręcznego przydziału.
Walidacja odrzuca niepoprawną wysokość, schody i filtr terenu dla ścinania.
Pula rejestruje własność kłód przy aktywacji również po opóźnionym spawnie;
stary callback nie odtwarza przydziału po usunięciu flagi/odczycie.

Native Jolt bada rzeczywiste dojście, pauzę ścinania, transport do magazynu,
nowy pień we wcześniej pustej strefie, cztery magazynowane i dwie luźne kłody,
opóźniony spawn oraz checkpoint dokładnie trzech unikatowych ID zasobów.
GPU bada realną kontrolkę, gest obszaru, PPM, LPM, pauzę, Edytuj, ZSTD i 720p.
Pierwsze próby ujawniły błędne nazwy metod/licznika ID w fixture oraz inferencję
typu i enum w nowych skryptach. Test kliknięć ujawnił zasłonięcie centralnej
flagi przez koronę; wolna pozycja i Edytuj zapewniają dostęp do strefy.
Tło edytora zasłania konkurujący tekst informacji świata.

Dowody: [reguły](../ai/TASK_MARKERS.md), [ekran](../../output/forestry-zone.png),
[odbiór](../../output/m3-forestry-acceptance.json),
[wszystkie próby](../../output/m3-forestry-logs.zip).
Wybrana regresja zachowuje kopalnie, spiralę, filtry, limit, pauzę, karty,
jednorazowe ścinanie, logistykę drzew, zapis, diagnozę i katalog referencji.
Nie wykonano pełnej regresji wszystkich zestawów. Dalsze M3: zbieranie/
sprzątanie, tunele oraz kolejne zmierzone łańcuchy produkcji.

### M3 — trwałe zbieranie luźnych surowców (13.10.2026)

Wybór rodzaju przy Trwałej strefie rozróżnia drzewa i luźne surowce. Zbieranie
tworzy poziomą flagę z ekipą, pauzą, limitem, edycją i pięcioma filtrami towarów.
Rezerwuje istniejące ciała, a nie komórki: współpracuje z globalnym HAUL,
budową oraz nakładającymi się flagami bez podwójnego pobrania. Nie wydobywa
terenu. Pełny/brakujący magazyn wstrzymuje nowe pobrania, nowa pojemność
wznawia je; rozpoczęta dostawa kończy się po zmianie filtru i pauzie.

GameCommand v15 dodaje CLEANUP_AREA i rozszerza maskę tylko dla zbierania.
Walidator rozróżnia zapis kopalni, ścinania i zbierania przed teardown.
Checkpoint zachowuje obszar, typ, filtr i aktywność; ponowny przydział ekipy
pozostaje ręczny. Pusta strefa nie znika i może objąć późniejsze dropy.

Native Jolt sprawdza dwa rodzaje surowców, zachowanie ID aż do magazynu,
pełny stos, wznowienie po budowie palety i już niesioną rudę po pauzie.
Test logiki bada również dwa ciała w jednej komórce, rezerwację globalnego
HAUL, filtry, zapis i ponowne żądanie bez dodatkowego roszczenia.
GPU bada rzeczywistą kontrolkę, popup i klawiaturę, Alt+LPM, checkboxy,
edytor, pauzę, ZSTD i jawne przywrócenie okna 720p po odczycie.

Pierwsze fixture'y myliły format serializacji magazynu i zakładały stałą
paletę wybraną przez AI. Poprawiono odczyt rzeczywistych StoredResource
i znalezienie faktycznego stosu kamienia; asercje pojemności zachowano.
Popup zaczynał bez zaznaczonego wiersza, dlatego test wybiera drugi element
dwoma krokami klawiatury. Próby FAIL i timeout są w archiwum.

Dowody: [reguły](../ai/TASK_MARKERS.md), [ekran](../../output/cleanup-zone.png),
[odbiór](../../output/m3-cleanup-acceptance.json),
[próby](../../output/m3-cleanup-logs.zip).
Dobraną regresję kopalni, ścinania, magazynów, tożsamości zasobów i zapisu
wykonano. Pełnego M3 nie zamknięto: pozostają tunele, priorytety ogólnych stref,
szersze zmierzone łańcuchy oraz większe scenariusze równoległej produkcji.

### M2 — zachowanie ekip flag przy przebudowie nawigacji (13.10.2026)

Niekompletny graf oznacza oczekiwanie dla kopalni, ścinania i zbierania.
Nowy przydział nie tworzy podzadania skazanego na pusty wynik A*. Rozpoczęty
marsz zachowuje konkretne roszczenie i ekipę; półkrok po stopniu najpierw
kończy bezpieczny odcinek. Fizyczny ładunek zachowuje typ i logiczne ID.
W trakcie trwającego kopania/ścinania czas, animacje oraz dźwięki są wstrzymane.
Spójny graf wznawia dojście przez rozłożony polling AI; nie wykonuje grupy
synchronicznych A* z callbacku grafu. Pełny magazyn po przebudowie zachowuje
niesiony materiał aż do zwolnienia miejsca lub zbudowania nowej palety.

Test logiki sprawdza trzy typy flag, brak nowych roszczeń w niegotowym grafie,
zachowanie tego samego zadania w marszu oraz Stop bez późniejszego wskrzeszenia.
Native Jolt bada rzeczywiste edycje wokseli i czasowo niekompletny graf,
dojście, trwające wydobycie, dokładnie jeden drop, niesiony materiał z ID,
zapełnienie magazynu podczas oczekiwania i wznowienie do nowej palety.
Osobny przebieg przerywa faktyczny kontrolowany krok drwala w górę i sprawdza
bezpieczne dokończenie, zachowany pień i dokładnie trzy kłody po wznowieniu.

Checkpoint ekip nie został rozszerzony: po odczycie flagi nadal wymagają
ponownego ręcznego przydziału, a rezerwacje odtwarzają się automatycznie.
Dowody: [reguły](../ai/TASK_MARKERS.md),
[odbiór](../../output/m2-marker-navigation-acceptance.json),
[archiwum prób](../../output/m2-marker-navigation-logs.zip).

Dodatkowa próba wykryła osierocenie zatrzymanego ładunku po usunięciu flagi.
Dostawa korzysta teraz z odzyskiwania tego samego ID, czeka na spójne
przejścia i kończy się bez przywrócenia usuniętej ekipy. Konkurujące globalne
zlecenie nie zastępuje oczekującego ładunku. Native CPU/GPU sprawdza ten przypadek.

### M0 — porządkowanie pełnej regresji (13.10.2026)

Uruchomiono 141 zestawów headless i wszystkie 25 GPU. GPU zakończyło się
25/25 PASS. Pierwsza próba CPU używała zbyt krótkiego limitu 240 sekund dla
async_chunks_test; standardowe 900 sekund pozwoliło ukończyć 101 asercji.
Test trwał ok. 342 s, a niezmieniony commit w odizolowanym eksporcie HEAD
ok. 325 s. To limit próby, nie potwierdzony błąd chunków ani pomiar FPS.

crafting_poc_test i deconstruction_test miały stare oczekiwania resetowania
czasu rzemiosła oraz utraty zlecenia rozbiórki. Oba błędy odtworzono na HEAD.
Fixture'y sprawdzają teraz obowiązujące trwałe intencje M2: zachowany czas,
brak przedwczesnego produktu, jednokrotny wynik, ten sam cel/ID rozbiórki,
świeżą rezerwację i jednokrotny odzysk. Ponowne próby wraz z testami intencji
przeszły; nie usunięto kontroli bilansu materiałów.

Runner zapisuje odciski SHA256 źródeł oraz informację o zmianie plików w trakcie
przebiegu. Końcowa próba grawitacji, ładunku i nawigacji flag ma 4/4 PASS
oraz source_changed=false. W trakcie pierwszego pełnego przebiegu dopracowano
odzyskiwanie ładunku; jego krytyczne przypadki powtórzono na końcowym źródle.

Dowody: [GPU](../../output/implementation-2026-10-13-gpu.json),
[pełny przebieg CPU](../../output/implementation-2026-10-13-headless.json),
[ponowiona próba chunków](../../output/implementation-2026-10-13-async-retry.json),
[bazowe chunki](../../output/implementation-2026-10-13-async-baseline.json),
[bazowe fixture'y](../../output/implementation-2026-10-13-legacy-baseline.json),
[poprawione fixture'y](../../output/implementation-2026-10-13-legacy-fixtures.json),
[końcowe źródło](../../output/implementation-2026-10-13-final-source.json).
Raport pełnego CPU jest zapisywany stopniowo; status końcowy odbioru podano
poniżej po zamknięciu wszystkich prób. Dwa długie benchmarki nie należą
do tych przebiegów.

Końcowy odbiór: **166 różnych zestawów PASS** — 141 headless i 25 GPU —
oraz dodatkowa próba nawigacji flag na GPU, razem **167 profili PASS**.
Wynik zbiorczy zastępuje początkowe FAIL wyłącznie udokumentowanymi udanymi
ponownymi próbami; pierwszy raport i wszystkie jego błędy zachowano.
worker_fail_safes_test także odtworzył stare oczekiwania na bazowym commicie:
wymuszony sen po 3 sekundach, usunięte _awake_time i przechodzenie przez cywila.
Fixture bada obecne reguły: ruchomy gruz nie jest zbieralny, naturalny kontakt
z podłożem prowadzi do snu, pokwitowanie starej generacji puli nie przejmuje
nowego towaru, a omijanie zachowuje odstęp i watchdog. Zestaw i regresje puli,
magazynów oraz ruchu przeszły. Kod gry nie przywraca wymuszonego snu.

[Zbiorczy odbiór](../../output/implementation-2026-10-13-acceptance.json),
[logi odbioru](../../output/implementation-2026-10-13-logs.zip),
[bazowe zabezpieczenia](../../output/implementation-2026-10-13-fail-safes-baseline.json),
[aktualne zabezpieczenia](../../output/implementation-2026-10-13-fail-safes-fixture.json).

### M3 — drążenie tuneli (13.10.2026)

Wdrożono czwarty typ flagi: prostokątny tunel o wysokości minimum 2. Cywil otwiera kolejne kolumny od dołu z poziomu podłogi i wchodzi do korytarza; nie kopie z dachu. Budżetowany skan wznawia front, respektuje filtry, całe prefaby, inne roszczenia i schody kopalni. Pauza, limit, edycja, zapis i walidacja korzystają z istniejących kontraktów flag. GameCommand v16 dodaje TUNNEL_AREA.

Native CPU/GPU potwierdza osiem różnych zasobów z ośmiu bloków, przejście kapsuły pod stropem, zapis podczas pauzy i po wydobyciu przed aktywacją puli. Test wykrył utratę przydziału po zapełnieniu magazynu już po podniesieniu kamienia: dostawa teraz zachowuje ekipę i ID, czeka na pojemność i wznawia się po dodaniu stosu. Rzeczywiste gesty, wybór wysokości, PPM, inspektor i zapis sprawdzono w 720p. Końcowe 8 CPU oraz 5 GPU przeszły przy source_changed=false.

[Reguły](../world/TUNNELS.md), [odbiór](../../output/m3-tunnel-acceptance.json), [logi](../../output/m3-tunnel-logs.zip). Pozostały automatyczne przydziały, priorytety stref i duże scenariusze produkcyjne; cały M3 pozostaje otwarty.

### M4 — lokalna biblioteka projektów (13.10.2026)

Dodano wybór całych prefabów prostokątem ekranowym, nazwy projektów, lokalny JSON v1, koszt z bieżących receptur, obrót układu/kierunków i pełny podgląd grupy. Biblioteka kopiuje ukończone konstrukcje oraz plany bez towarów, ID świata, postępu ani ustawień stacji. Każde wklejenie dostaje nowe ID. GameCommand v17 BUILD_DESIGN sprawdza wszystkie kolizje, granice i zakorzeniony graf podpór przed utworzeniem kompletnej grupy; wiszący cykl nie wspiera sam siebie.

Próby CPU obejmują dokładne obrysy wielopolowych cegieł w czterech kierunkach, niewystarczające ID, zły format i nienadpisanie uszkodzonego pliku, odtworzenie na nowej mapie. Native Jolt cywil buduje układ dwupoziomowy z kamienia i drewna, zużywa dokładny koszt, zachowuje ID planów, a kopia ukończonego układu pozostaje nieopłacona. GPU sprawdza realny prostokąt, pisanie nazwy z R, zapis, obrót, hover, LPM/PPM, anulowanie nad UI i przez pauzę oraz 720p.

[Instrukcja](../world/BLUEPRINT_LIBRARY.md), [odbiór](../../output/m4-library-acceptance.json), [logi](../../output/m4-library-logs.zip). Edycja/przenoszenie grup, undo/redo, warstwy, bramy i mosty pozostają otwarte; nie zaliczono całego M4.

### M4 — historia planowania i anulowanie grup (13.10.2026)

Dodano Ctrl+Z / Ctrl+Y / Ctrl+Shift+Z oraz przyciski w panelu Projekty. Historia traktuje pojedynczy plan, linię i wklejoną grupę jako osobne kroki; limit 32 kroków, do 512 prefabów / 4096 komórek każdy. Anulowanie zaznaczonych blueprintów też można cofnąć. Dokładne ID chronią zastępcze i ukończone konstrukcje. Operacja odrzuca usunięcie podpory nieobjętych nią planów. Ponawianie sprawdza aktualne miejsce i przydziela świeże ID, a nowe planowanie czyści gałąź ponawiania. GameCommand v18 adresuje te operacje.

Próby obejmują wiszące zależności, kolizję ponowienia i późniejszą udaną próbę, limit historii, szybkie dwa skróty w jednym ticku, fokus tekstu i 720p. Native kuźnia ma pierwszy składnik w escrow i drugi niesiony: anulowanie zwraca dokładnie oba pierwotne ID. Zapis przed aktywacją refundów w puli odtwarza dokładnie dwa towary bez przywrócenia planu. Historia sesji czyści się przy Load; blueprinty nadal zachowuje zwykły checkpoint.

[Reguły](../world/BLUEPRINT_HISTORY.md), [odbiór](../../output/m4-history-acceptance.json), [logi](../../output/m4-history-logs.zip). Przenoszenie/edycja grup, warstwy/ściany oraz bramy i mosty pozostają otwarte.

### M4 — przenoszenie i obrót grup planów (13.10.2026)

Zaznaczenie w panelu Projekty rozróżnia ukończone konstrukcje i plany. Nowy przycisk przenosi tylko całe blueprinty, z podglądem, obrotem i atomowym zatwierdzeniem. Wirtualna walidacja ignoruje własne stare obrysy, umożliwiając częściowe nakładanie; nie traktuje źródeł jako podpory celu. Dokładne ID chronią ukończone/zastąpione cele, a zależne podpory wymagają wspólnego zaznaczenia. Niepoprawny cel pozostawia wszystko. Identyczny układ jest no-op bez przerwania budowy. Udany ruch i undo/redo mają świeże ID oraz bezpieczny zwrot niewykorzystanych materiałów. GameCommand v19 dodaje MOVE_BLUEPRINTS.

CPU sprawdza wszystkie kierunki i dokładny powrót geometrii. Native kuźnia w trakcie dostawy zwraca oba pierwotne ID, cofa/ponawia ruch, przechodzi checkpoint z refundami w puli i kończy budowę w nowym miejscu za dokładnie oryginalny koszt. GPU wykonuje rzeczywistą selekcję także z ukończonym budynkiem, przycisk, R, hover, LPM, Ctrl+Z/Y oraz Load. Panel przewija się nad kartami, bez nakładania w 720p.

[Instrukcja](../world/BLUEPRINT_MOVE.md), [odbiór](../../output/m4-move-acceptance.json), [logi](../../output/m4-move-logs.zip). Pozostały obszary/warstwy/ściany, bramy, mosty i scenariusze dużych zamków; całe M4 pozostaje otwarte.

### M4 — warstwy, ściany, obwody i bezpieczne stanowisko (13.10.2026)

Dodano cztery przyciski kształtów oraz 1–16 warstw całych prefabów. Prostokąt, pozioma ściana DDA i obwód zachowują siatkę po obrocie, pusty środek obwodu i unikatowe narożniki. Początkowa wysokość jest stała. Limit 512 prefabów / 4096 komórek jest sprawdzany przed alokacją podglądu. Pełny kolor i koszt pochodzą z walidacji grupy, a BUILD_DESIGN zatwierdza wszystko albo nic. Jedna grupa daje jeden krok historii. Dolny pasek i panel Projektów reagują na wysokość kontrolek.

Native test wykrył cywila pozostającego na szczycie ściany bez zejścia. BUILD wybiera teraz fizycznie osiągalne stanowisko także z podłoża do drugiej warstwy i sprawdza powrót po zajęciu przyszłego obrysu. Zapytanie A* przywraca tymczasowo wyłączone punkty; cache unieważniają ID zadania/konstrukcji oraz rewizje grafu i zajętości. Kontrola podczas pracy zapobiega wydaniu składników po utracie wyjścia. Cywil zbudował sześć bloków za sześć pierwotnych kamieni i fizycznie odszedł z placu. Próba logiki osobno odrzuca pozornie dostępny dach, który straci jedyną drogę powrotną.

GPU sprawdza katalog, przyciski, strzałkę warstw, dwuwarstwowy obwód, pełne odrzucenie przy jednej kolizji, prostokąt, undo, Load i 720p. Dotychczasowa próba linii zachowuje obrót i anulowanie nad UI; kamerę fixture'u dopasowano do wyższego paska i jawnie sprawdzono końce gestu poza HUD. Regresje budowania, nawisów, tożsamości i fail-safe pozostają w odbiorze.

[Instrukcja](../world/BUILD_SHAPES.md), [odbiór](../../output/m4-shapes-acceptance.json), [logi](../../output/m4-shapes-logs.zip). Wysokie zamki, zamknięte dziedzińce, bramy i mosty wymagają kolejnych prób i wdrożeń; nie zamknięto całego M4.

### Zamknięcie tej sesji według limitu użycia

Aktualny cel użytkownika miał próg poniżej 10% pozostałego limitu pięciogodzinnego. Po osiągnięciu 9% domknięto bieżące sprawdzenia i dokumentację; ostatni odczyt pokazał 6% (94% wykorzystane). Nie rozpoczęto kolejnej funkcji. Plan nie jest w całości ukończony — otwarte zakresy pozostają opisane w etapach.

Końcowy odbiór kształtów i bezpiecznej budowy ma 15 profili PASS, 0 FAIL. Ponowna próba zgodności budowy ściany, czystej logiki, nawisów i realnej linii ma 4/4 PASS i source_changed=false. Odbiory wcześniejszych etapów oraz pierwszy pełny CPU/GPU zachowano osobno; nie przedstawiono ich jako jednego przebiegu na identycznym końcowym źródle. Pierwotne błędy, ponowne próby i logi pozostają dostępne. Konsolidator wybiera nowsze rozpoczęte i zakończone próby według run_id, a nie kolejności ukończenia timeoutów.

[Końcowy odbiór](../../output/m4-shapes-acceptance.json), [zgodność źródła](../../output/m4-shapes-compatibility.json), [logi](../../output/m4-shapes-logs.zip).

### M3 — automatyczne ekipy i priorytety stref (14.10.2026)

Po potwierdzonym resecie pięciogodzinnego limitu (0% wykorzystane) wznowiono
wdrażanie z progiem użytkownika poniżej 10% pozostałego limitu.
Każdy typ flagi ma jawny docelowy rozmiar automatycznej ekipy i priorytet.
Wolni cywile po sprawdzeniu ogólnej kolejki wypełniają aktywne strefy zgodnie
z priorytetem i stabilnym ID. Ręczne ekipy, Stop, wojsko, ładunek i limit
przydziałów są respektowane. Zmniejszenie Auto kończy rozpoczętą dostawę
przed zwolnieniem członka; puste strefy oddają ekipę z cooldownem, a tunel
zachowuje budżetowany iterator skanu. Polityka przechodzi odczyt, stare
zapisy pozostają ręczne. GameCommand v20 dodaje SET_MARKER_STAFFING.

Próby CPU sprawdzają konkurencję stref, globalny crafting przed rekrutacją,
pojemność, ręczne przejęcie członka, ochronę Stop/klas/nawigacji, payload,
rewizję, pauzę i odrzucenie uszkodzonego zapisu przed teardown.
Native CPU/GPU potwierdza rzeczywiste wydobycie i dokładne ID dostarczanego
kamienia po wyłączeniu Auto w marszu; po Load cywil sam dokańcza drugi blok.
GPU sprawdza prawdziwe strzałki SpinBox, szybki press/release, ZSTD i 720p.
Pierwsza próba odkryła usuwanie nowej akcji UI na puszczeniu przycisku:
lista trwałych zdarzeń obejmuje teraz marker_staffing. Fixture przewożonego
urobku nie zakłada obecności current_task.id po zakończonym pickup.

Pierwsze 10 CPU i 6 GPU przeszły przy source_changed=false. Wcześniejsze
nieudane próby i timeouty zachowano. Nie zamknięto całego M3: brak nowych
zmierzonych łańcuchów i odbioru większej równoległej gospodarki.
[Reguły](../ai/MARKER_STAFFING.md), [odbiór](../../output/m3-staffing-acceptance.json),
[logi](../../output/m3-staffing-logs.zip).

### M3/M2 — równoległa gospodarka i omijanie zajętego celu (14.10.2026)

Dodano kontrolowany scenariusz 24 natywnych cywilów, czterech Pni Cieśli,
czterech Kuźni i automatycznej kopalni rudy. Checkpoint w trakcie pracy
zachowuje kolejkę i składniki. Cztery kłody oraz osiem sztuk rudy (połowa
z wydobycia) kończą jako dokładnie osiem nowych, różnych mieczy w magazynie.
Zmierzono maksymalnie 12 aktywnych/ruchomych cywilów i dwa równocześnie
pracujące warsztaty. To kontrolowany obszar 34×34 z dotychczasowymi recepturami,
nie benchmark FPS pełnej mapy ani odbiór nowych łańcuchów.

Próba wykryła dwa rzeczywiste zakleszczenia aktywnych pracowników:
cel marszu zajęty przez drugiego uczestnika i pierwszeństwo ID strony
pozbawionej obejścia przez otaczającą ekipę. WorkerTraffic dopuszcza obejście
przez drugiego uczestnika, zachowując jego zadanie i ładunek. Zapytania
przywracają graf. Regresja zachowuje odstęp kapsuł, Stop, transport i schody.
Automatyczna rekrutacja ma także ochronę przed synchronicznym ponownym
wejściem z sygnału przydziału lub atomowej rezerwacji globalnego zadania.

Pierwsze raporty zachowują FAIL. Bilans uwzględnia faktyczne towary, a nie
produkty dopiero zaplanowane przez _production_total. Pierwotny limit 90 s
na GPU zakończył próbę przy siedmiu produktach i trwającym ruchu; zwiększenie
do 180 s nie zmieniło asercji. Następna blokada CPU doprowadziła do poprawki
obejścia w tłumie. Końcowe scenariusze CPU/GPU mają po 31 asercji PASS.
Ostatnie 4 CPU i 3 GPU przeszły przy source_changed=false; wcześniejsze
udane profile zgodności pozostają odrębnymi dowodami etapu.

[Scenariusz i metryki](../economy/PARALLEL_ECONOMY.md),
[odbiór](../../output/m3-parallel-acceptance.json),
[archiwum wszystkich prób](../../output/m3-parallel-logs.zip).
M3 pozostaje otwarte: kolejne zmierzone łańcuchy materiałowe i większe
scenariusze na docelowych mapach wymagają dalszego wdrażania.

### M2 — zamknięte pętle ruchu jednostek (14.10.2026)

Przed poprawką nowa fizyczna próba odtworzyła cykl czterech cywilów:
każdy otrzymał rozkaz do komórki zajmowanej przez kolejnego. Po checkpoint
wszyscy nadal czekali. Reguła dla idącego lidera traktowała tę stojącą
pętlę jako normalne podążanie, więc żaden aktor nie szukał wyjścia.

WorkerTraffic dopuszcza teraz obejście, gdy lider sam czeka na ruch,
zachowując odstęp przy rzeczywiście postępującym marszu. Bez przeniesienia
lub przerwania rozkazów cztery natywne kapsuły po Load dochodzą do swoich
pierwotnych celów. Próba CPU/GPU zachowuje co najmniej 0,55 m odstępu.
Regresja sprawdza pary, zatłoczone cele, Stop, transport i schody.
Powtórzony scenariusz 24 cywilów na CPU/GPU nadal kończy się dokładnie
ośmioma mieczami, bez pozostałych składników i powielonych ID.

Odbiór obejmuje 9 profili PASS (6 CPU i 3 GPU), wszystkie przy
source_changed=false; scenariusz gospodarki uruchomiono w obu profilach,
a pierwotny FAIL zachowano. Nie jest to gwarancja minięcia w korytarzu
bez fizycznego miejsca na obejście ani zakończenie całego M2.
[Reguły](../ai/WORKER_TRAFFIC_CYCLES.md),
[odbiór](../../output/m2-traffic-cycle-acceptance.json),
[logi](../../output/m2-traffic-cycle-logs.zip).

### M2 — trwałość ręcznych ekip po Save/Load (14.10.2026)

Nowe checkpointy zapisują manual_workers jako stabilne ID ręcznie
przydzielonych cywilów. Wszystkie cztery typy flag odtwarzają intencję ekipy
bez starych roszczeń i ścieżek. Pauza pozostaje, a obniżony limit nowych
przydziałów nie usuwa poprawnie zapisanych dotychczasowych członków.
Automatycznych członków nie kopiuje się jako ręcznych; polityka Auto
odtwarza ich później. Starsze pliki bez pola pozostają zgodne i wymagają
ponownego ręcznego przydziału. Walidator przed teardown odrzuca obce,
nieistniejące, powtórzone i sprzeczne referencje aktorów.

Native CPU/GPU potwierdza zapis w trakcie rzeczywistej dostawy z pełną
paletą: ten sam ID pozostaje niesiony, nowa paleta wznawia transport,
pauza chroni kolejny blok, a wznowienie daje dokładnie sześć unikatowych
zasobów (cztery wejściowe i dwa wydobyte). Osobny przypadek usuwa ostatnią
paletę przed kolejnym tickiem AI: odczyt oddaje ten sam ładunek do fizyki,
zachowując manualną ekipę. Nie powtarza wykopu.

Pierwsza próba odbioru odtworzyła poprzednią utratę ekipy po odczycie.
Starsze fixture'y oczekiwały zerowych kropek/przydziałów; zmieniono wyłącznie
te oczekiwania na właściwą liczbę członków oraz brak podwójnego liczenia
na karcie bezczynnych. Kontrole braku zarezerwowanego podzadania, tożsamości,
pełnego magazynu, pending pool, geometrii i pauzy pozostały. Odbiór ma
25 profili PASS (16 CPU i 9 GPU). Ostatnie
5 CPU i 3 GPU przeszły przy source_changed=false, wraz z szerszą dobraną
regresją flag, odzyskiwania zapisu, ZSTD i UI w 720p.

Częściowy czas bieżącego podzadania flagi nie jest nowym rekordem postępu;
teren zachowuje ukończone wydobycie/ścinanie. Nie zamknięto całego M2.
[Reguły](../ai/MARKER_CREW_CHECKPOINT.md),
[odbiór](../../output/m2-crew-acceptance.json),
[wszystkie próby](../../output/m2-crew-logs.zip).

### M4 — brama z rzeczywistym stanem i przejściem (14.10.2026)

Dodano prefab 1×2×1 z zamkniętym/otwartym profilem (ID240/241, bez zmiany
CUSTOM15). Brama jest w Funkcjonalne → Przejścia. Jej koszt to trzy deski,
zgodnie z H-RICKETY w dotychczasowym rejestrze. Geometria jest lokalnym
prototypem dla kapsuł Blockhold; wymiary/HP referencji pozostają do pomiaru.
Katalog wiąże CS-RICKETY z BH-BLOCK-240, bez przypisywania potwierdzonego HP.

Otwarcie aktualizuje rzeczywiste kolizje oraz zwykły i oblężniczy profil
nawigacji. Wejście respektuje słupki i obrót. Pusty portal nie jest podłogą,
belka pozostaje podporą. Zamknięcie chroni cywilów, wojsko, wroga, luźne
zasoby i rozpoczęty odcinek wejścia/wyjścia; nie anuluje przyznanego kroku.
Stan zachowuje konstrukcyjne ID, faktycznie opłacone materiały i Save/Load.
Biblioteka kopiuje nową zamkniętą bramę. Wewnętrzny otwarty wariant jest
ukryty i odrzucany przez planowanie/import. GameCommand v21 dodaje
SET_GATE_OPEN z konstrukcyjnym ID i rewizją.

Inspektor działa przez rzeczywisty raycast i przyciski; pauza/Load usuwają
oczekujące kliknięcia. Native CPU/GPU potwierdza budowę za trzy fizyczne
deski, przejście w korytarzu pod belką, checkpoint w trakcie marszu, ochronę
jednostek i towaru. Przełączenie stanu w trakcie rozbiórki zachowuje to samo
zlecenie i czas, a fizyczny odzysk/dostawa zwraca dokładnie trzy materiały.
Logika sprawdza wszystkie obroty, belkę, brak fałszywej podłogi, oblężenie,
wroga, stare komendy i bibliotekę. GPU sprawdza ZSTD, kliknięcia, ikony,
projekty, kształty i 720p. Obrazy oglądnięto; panel bramy ma odrębny materiał.

Odbiór ma 20 profili PASS (15 CPU i 5 GPU). Pierwotne FAIL zachowano:
brak definicji, zła nazwa kolekcji wrogów i stare fixture'y siedmiu prefabów,
jednej warstwy/surface. Fixture obejmuje teraz dodatkowy wymiar Y i oba
materiały, zachowując kontrolę footprintów, tintów, normalnych i windingu.
Ostatnie 2 CPU i 2 GPU przeszły przy source_changed=false; szersze odbiory
są odrębnymi etapami, nie pełną regresją 194 zestawów na końcowym źródle.
[Reguły](../world/GATES.md), [odbiór](../../output/m4-gate-acceptance.json),
[wszystkie próby](../../output/m4-gate-logs.zip).
Mosty linowe, większe zamki, warianty bram i obrażenia nadal pozostają otwarte.

### Końcowa weryfikacja wznowionej sesji — 14.10.2026

Zakończono sesję po osiągnięciu progu poniżej 10% pozostałego limitu pięciogodzinnego. Na końcowym odczycie zostało 1% (99% wykorzystania). Nie zamknięto całego planu Castle Story; otwarte etapy pozostają opisane wyżej.

Pełny CPU: 160 zakończonych zestawów, pierwotnie 159 PASS i 1 FAIL. Pełny GPU: 32 zestawy, pierwotnie 31 PASS i 1 FAIL. Poprawiono układ panelu rozkazów względem rzeczywistej wysokości kart zadań w 720p; powtórka pięciu powiązanych testów GPU przeszła 5/5, a obraz work-blockers.png obejrzano. W teście migracji game_command_test usunięto z fixture legacy nową listę manual_workers, odwołującą się do identyfikatorów usuniętych na potrzeby symulacji starego formatu. Dawne zapisy nie zawierały takiej listy. Powtórka migracji i walidacji ekip przeszła 2/2; kontrola rzeczywistego zapisu ekip pozostaje.

Skonsolidowany odbiór: **192 profile PASS, 0 FAIL** (160 CPU i 32 GPU), według najnowszej zakończonej próby każdego testu/renderera. Pierwotne błędy i wszystkie zamknięte logi zachowano. Pełny CPU obejmuje zmianę main_hud.gd i fixture game_command_test.gd w trakcie; source_changed=true, więc nie jest pojedynczym niezmiennym snapshotem. Osobne powtórki 5 GPU i 2 CPU mają source_changed=false. Dwóch długich benchmarków nie uruchomiono w tym przebiegu; katalog liczy 194 zestawy. git diff --check nie wykazał błędów whitespace.

[Końcowy odbiór](../../output/implementation-2026-10-14-acceptance.json),
[pełne logi wraz z pierwotnymi błędami](../../output/implementation-2026-10-14-logs.zip).
Zmiany źródeł i wyniki wcześniejszych etapów zachowano. Historyczne śledzone obrazy przywrócono z HEAD; nowe obrazy funkcji i raporty pozostają.

### M4 — rzeczywista budowa na wysokości po checkpointcie (14.10.2026, kolejna sesja)

Potwierdzono reset limitu (0% wykorzystania) i wznowiono otwarte etapy.
Dodano scenariusz pięciopoziomowej wieży oraz schodów: 14 prefabów opłaconych
11 fizycznymi kamieniami i 3 deskami. Pracownik sam buduje dostęp, wznawia
pracę po Save/Load w trakcie fundamentów, rzeczywiście wchodzi na górny
poziom i wraca na ziemię przez normalny rozkaz MOVE. Wszystkie zaplanowane
ID konstrukcji zachowano, każde pierwotne ID zasobu zużyto dokładnie raz,
nie pozostał niezapłacony materiał ani niesiony ładunek.

Końcowe próby: CPU 49 asercji PASS, GPU 50 asercji PASS,
source_changed=false. Obraz GPU obejrzano. Pierwsza dodatkowa asercja
wysokości miała błędne przesunięcie 0,85 m (origin WorkerAI oznacza stopy);
poprawiono pomiar oraz odłączenie obserwatora przed zwolnieniem sceny.
Pierwotne logi zachowano w odbiorze. Nie zmieniano reguł symulacji, ponieważ
ten scenariusz przeszedł na istniejącym budowaniu. Nie zamyka całego M4:
wielopiętrowy zamek z pomieszczeniami, mosty linowe i pełny katalog nadal
wymagają dalszej implementacji i własnych prób.

[Odbiór](../../output/m4-multistorey-acceptance.json),
[wszystkie próby](../../output/m4-multistorey-logs.zip),
[obraz](../../output/multistorey-built.png). Katalog ma teraz 196 zestawów:
161 CPU, 33 GPU i 2 długie benchmarki.

### M4 — szczegółowa diagnoza odrzuconej budowy (14.10.2026)

WorkerAI zapisuje przejściowy wynik rzeczywistej próby dostępu do budowy.
HUD wskazuje konkretny projekt i rozróżnia brak stanowiska na wysokości,
zajęte stanowiska, brak trasy oraz odcięcie wyjścia przez przyszły blok.
Nie wykonuje dodatkowego A* ani rezerwacji podczas odświeżania opisu.
Wynik jest związany z ID zadania i konstrukcji, pozycją cywila, rewizjami
grafu/zajętości i krótkim czasem ważności. Znikający projekt nie pozostawia
ostrzeżenia. Udana próba usuwa starą diagnozę.

Test przed implementacją wykazał brak szczegółowego opisu wysokiego celu.
Końcowa dobrana regresja: 7/7 PASS (5 CPU, 2 GPU), source_changed=false.
Potwierdza brak wysokiego stanowiska, lokalizację, brak mutacji przez HUD,
wygaszanie po ruchu/grafie/anulowaniu oraz dotychczasowe budowanie i UI.
Dedykowane próby TRAFFIC/ROUTE/EXIT pozostają następnym zadaniem; nie zamknięto
całego M4. Katalog ma 197 zestawów: 162 CPU, 33 GPU i 2 długie benchmarki.
[Reguły](../world/BUILD_ACCESS_DIAGNOSTICS.md), [odbiór](../../output/m4-access-acceptance.json),
[logi z pierwotnymi próbami](../../output/m4-access-logs.zip).

Uzupełnienie: wszystkie cztery przyczyny sprawdzono przez rzeczywiste
próby planowania na danych świata. Zatrzymani cywile blokują stanowiska;
wyrwa w podłożu oddziela zapas od dostępnego celu; budowa ostatniego stopnia
odcięłaby wyjście z dachu. Odsunięcie jednostek i odbudowa przejścia
przywracają pracę. Ostatnia para: 21 asercji CPU i 33 GPU PASS,
source_changed=false. GPU sprawdza tekst czterech opisów, odstęp paneli
w 720p i obrazy, które obejrzano. Odbiór ma teraz 8 profili PASS (5 CPU,
3 GPU). Pierwotne błędy fixture zachowano w logach.

Rozpoczęto następny scenariusz: czterech budowniczych i dwukondygnacyjny
zamek z bramą, wewnętrznymi schodami i checkpointem. Jego wynik nie jest
jeszcze potwierdzony. Katalog ma 199 zestawów (163 CPU, 34 GPU, 2 długie).

Próby większego zamku: pierwotne CPU zakończyło się nieukończoną budową
po 237 s. Powtórka z pomiarem postępu zakończyła się po 232 s;
ślad pokazuje dalsze ukończone prefaby, marsz i pracę, więc sam wynik
nie dowodzi pełnego zastoju. Scenariusz ma 91 prefabów i czterech budowniczych,
co wymaga dłuższego budżetu niż test 14-prefabowej wieży. Następna próba
ma limit etapu 600 s i dodatkowe odrzucenie po 60 s bez ukończonego prefabu.
Nie zwiększa czasu pracy ani prędkości jednostek; oryginalne błędy pozostają
w output/m4-castle-initial-cpu.json oraz output/m4-castle-trace-cpu.json.
Bieżący przebieg: output/m4-castle-budget-cpu.json. Odbiór zamku nadal otwarty.

### M4/M2 — kolejność budowy, zasięg i wejście w tłumie (14.10.2026)

Dłuższa próba potwierdziła minutę bez postępu przy 47 pozostałych projektach,
więc sam dłuższy timeout nie rozwiązywał problemu. Test izolowany wykazał,
że dotychczasowy wybór stanowiska chronił własne wyjście, lecz mógł zamknąć
jedyne wyjście innemu cywilowi. Kontrola obejmuje teraz pozostałych żywych
pracowników z istniejącą trasą; bierze ich rozpoczęte kroki i uwzględnia
zmianę pozycji w cache. Konstrukcyjne miejsca w kolejce są porządkowane
od niższych poziomów, najpierw schody i narożniki. Jawne priorytety oraz
pozycje innych rodzajów zadań pozostają wiążące. Pierwsze trzy dobrane testy
(ochrona drugiego cywila, kolejność i trwałe intencje) przeszły.

Poprawiono fixture zamku: poprzednie podesty były za krótkie za belką bramy
i na końcu schodów. Wariant 5×7 ma 116 prefabów, 112 fizycznych kamieni
i 6 desek, z podestami i schodami do drugiej kondygnacji. Nie zmniejsza
zakresu próby. Kolejna próba utknęła przy 71 projektach. Test zasięgu przed
poprawką wykazał, że promień do środka projektu przechodził przez niższą
kolumnę. Budowa korzysta teraz z punktu na obrysie komórki zwróconego ku
ręce, zachowując limit 2 m i test widoczności. Trzeci poziom jest dostępny
z ziemi; czwarty nadal wymaga wyższego rzeczywistego stanowiska. Cztery
dobrane zestawy przeszły. Osobny test fizyczny schodów przechodzi wszystkie
cztery obroty, wejście/zejście i brak gotowego górnego podestu (24 asercje);
nie zmieniano motoru tylko na podstawie podejrzenia.

Budowa doszła do 48 pozostałych projektów, gdzie cztery jednostki blokowały
jedno wejście. Izolowany test przed poprawką odtworzył ten układ po Load.
Ruch cywilów dopuszcza teraz chwilowy postój poza pozostałą trasą jednostki
z pierwszeństwem, do dwóch kroków od miejsca ustąpienia. Zachowuje zadanie,
ładunek i pierwotny cel; czeka aż jednostka z pierwszeństwem minie zwolnione
pole, zamiast od razu wracać i blokować je ponownie. Stop i utrata życia
nie są nadpisywane. Stan ustępowania jest przejściowy; zapis zachowuje
oryginalne rozkazy i rozpoczęty fizyczny krok. Pierwsza dobrana regresja:
3 profile PASS, w tym 8 asercji nowej próby wejścia po Load i odstęp kapsuł.

Pełna próba zamku z ustępowaniem nadal trwa:
output/m4-castle-siding-cpu.json. Odbiór zamku pozostaje otwarty.
Katalog ma 204 zestawy: 168 CPU, 34 GPU i 2 długie benchmarki.

Rozszerzenie ustępowania wykryło regresje zachowania celów; nie pominięto
starych asercji. Kontrola obejmuje teraz łańcuch oczekujących, powrót
bez przechodzenia przez końcowy cel odbiorcy i głębsze cele w ciasnym
korytarzu, również gdy ich jednostka chwilowo stoi w zatoczce.
Szukanie zatoczki jest ograniczone do czterech kroków i omija zarezerwowane
cele innych przemieszczających się jednostek. Bezczynny cywil bez aktywnej
intencji zachowuje dawną możliwość ustąpienia i zwykłą autonomię; jednostka
z ruchem/zadaniem zachowuje swój pierwotny cel. Ostatnia dobrana regresja:
3/3 PASS (cykl 8 asercji, dotychczasowy ruch 14, zatoczka 8), bez zmiany
asercji celów i odstępu. Ślady diagnostyczne usunięto z produkcyjnego kodu.
Pełną budowę wznowiono w output/m4-castle-queued-siding-cpu.json;
wynik nadal nie jest potwierdzony. Na ostatnim odczycie pozostało 31% limitu.

### Odbiór zamku i końcowa regresja zmian — 14.10.2026

Po ponownym uruchomieniu przerwanego procesu pełna budowa 116-prefabowego
zamku przeszła: **359 asercji CPU i 360 GPU PASS**. Czterech budowniczych
samodzielnie kończy pomieszczenia, podłogę piętra, ściany, bramę i schody po
checkpointcie w trakcie fundamentów, po czym wychodzi na osobne pola.
Zachowano każde konstrukcyjne ID i zużyto dokładnie 112 pierwotnych kamieni
oraz 6 desek. Obraz GPU obejrzano. Jest to otwarty od góry prototyp 5×7,
nie potwierdzenie pełnego katalogu ani zamknięcie całego M4.

Końcowa dobrana regresja: **62 profile PASS, 0 FAIL**: 26 CPU dotyczących
ruchu, grup, budowania, zapisu ekip, ładunków i 24-osobowej gospodarki;
34 GPU istniejącego katalogu; dwa profile zamku. Nie jest to pełna regresja
205 zestawów ani dwa długie benchmarki. CPU i pełny GPU wykonano bez zmiany
źródeł. Dwa błędy GPU dotyczyły kadrowania fixture po pokazaniu panelu
jednostek: punkty PPM leżały pod panelem. Skorygowano kamerę tylko na czas
przydziału, zachowując rzeczywiste kliknięcia, przeciąganie, pauzę, zapis
oraz wszystkie asercje. Najnowsze powtórki obu fixture przeszły.

W trakcie próby zamku GPU zmieniono tests/task_marker_input_test.gd;
source_changed=true. Kod symulacji nie zmienił się w końcowych przebiegach.
Pierwotne błędy i logi przerwanego przebiegu 20261014-124306-138 zachowano
w archiwach. Przy zmianie środowiska utracono proces i nie powstał raport;
nie uznano samego częściowego logu za ukończenie.

[Reguły zamku](../world/CASTLE_BUILDING.md), [ustępowanie](../ai/WORKER_TRAFFIC_SIDINGS.md),
[odbiór zamku](../../output/m4-castle-acceptance.json),
[zbiorczy odbiór](../../output/resume-2026-10-14-acceptance.json),
[pełne logi](../../output/resume-2026-10-14-logs.zip),
[obraz zamku](../../output/castle-built.png). Katalog ma 205 zestawów:
168 CPU, 35 GPU i 2 długie benchmarki.

Końcowe uzupełnienie: test build_peer_exit obejmuje też rzeczywisty krok
odchodzący z zamykanego słupa: 8 asercji PASS, bez zmiany źródeł w przebiegu.
Pierwszą próbę tej asercji przerwano po błędnej nazwie pola fixture;
po użyciu istniejącego stanu kroku test przeszedł. Raport zbiorczy nadal
obejmuje 62 profile PASS. Sesję zakończono przy 9% pozostałego limitu
pięciogodzinnego. Otwarte etapy całego planu pozostają do kontynuacji.
### M2 — utrata dojścia po ustąpieniu, 14.10.2026

Po potwierdzonym resecie limitu wznowiono pracę, zachowując poprzednie
zmiany i raporty. Nowy test najpierw odtworzył nieskończony postój: po
zablokowaniu pierwotnego celu pracownik utrzymywał zadanie i ładunek.
Wdrożono rozróżnienie przebudowy grafu, rzeczywistej utraty dojścia oraz
ręcznego rozkazu gracza. Zadanie autonomiczne zwalnia rezerwacje i oddaje
jeden materiał z pierwotnym ID; ręczny ruch zachowuje cel i wraca do marszu
po przywróceniu drogi. Panel jednostki opisuje rzeczywistą przyczynę.

Odbiór: 9 profili PASS, 0 FAIL; nowy scenariusz 24 asercje CPU i 27 GPU,
siedem sąsiednich zestawów CPU (ruch, zatoczki, cykl, przewóz, nawigacja
flag/grup i tożsamość ładunku). Końcowa para source_changed=false.
Podczas sąsiedniej regresji poprawiono wyłącznie typ tablicy selekcji
w nowym fixture GPU; oryginalny błąd zapisano. Obraz GPU obejrzano.
Nie zamknięto całego M2. Katalog obecnie liczy 207 zestawów: 169 CPU,
36 GPU, dwa długie benchmarki.

[Odbiór](../../output/m2-traffic-return-acceptance.json), [logi](../../output/m2-traffic-return-logs.zip),
[reguły ruchu](../ai/WORKER_TRAFFIC_SIDINGS.md), [obraz](../../output/traffic-return.png).
### M4 — deklarowany profil niskiego pomostu, praca w izolacji

W kopii .godot/bridge-work dodano metadane wysokości płaskiej powierzchni
prefabu, walidację pełnego pomostu i wolnego korytarza kapsuły oraz użycie
profilu w zwykłym i oblężniczym grafie. Dotychczasowe kostki, schody i
magazyny zachowują swoje profile. Nowy custom prefab 3x1x1 z podłogą 15 cm
przeszedł cztery obroty, fizyczne przejście w obu kierunkach, Save/Load w
marszu, blokadę stropem i lokalne naprawienie grafu: 60 asercji CPU i 61 GPU.
Osiem powiązanych prób przeszło; odbiór ma 10 profili PASS. Obraz obejrzano.
Nie jest to jeszcze most linowy ani jego cena/HP referencji. Integracja do
katalogu głównego czeka na ukończenie regresji 169 CPU z niezmienionych źródeł.

Ta regresja wykryła też liczenie ponownego odłożenia ID18 jako trzeciej
deski w auto_crafting_test. Ślad pokazał sześć różnych materiałowych ID,
które opłaciły wszystkie trzy budowle. W izolacji poprawiono licznik na
odrębne ID, dodając kontrolę sześciu tożsamości, dwóch oryginalnych kłód
w magazynie i braku ukrytego ładunku. Dokładne ilości/cel produkcji zachowano.
92 asercje CPU PASS. Oryginalny błąd i ślad są zachowane; poprawka fixture
również czeka na integrację po bieżącym pełnym przebiegu.

[Profil pomostu](../../output/m4-flat-profile-acceptance.json), [logi](../../output/m4-flat-profile-logs.zip),
[liczenie materiałów](../../output/m3-auto-output-acceptance.json), [ślad](../../output/m3-auto-output-logs.zip).
Profil uzupełniono o pełny korytarz między kotwicami: cienki słupek na
granicy pól jest odrzucany, a poręcz poza trasą kapsuły dozwolona. Graf
powstający w porcjach również używa deklarowanej wysokości. Końcowa próba
profilu ma 72 CPU / 73 GPU asercje PASS. Zweryfikowane źródła zachowano
również w zarządzanym worktree C:/Users/MSI/.codex/worktrees/rope-bridge/blockhold.
Główny kod nadal pozostaje nieruszony do zakończenia pełnej regresji.
### Integracja profilu pomostu i naprawa zajętej palety — 14.10.2026

Bazowa pełna regresja zakończyła 169 CPU: 167 PASS, 2 FAIL,
source_changed=false. Jeden błąd był licznikiem ponownej aktywacji tej samej
deski. Drugi był rzeczywistym zatorem po checkpointcie: przewoźnik czekał
bez końca na paletę zajętą przez bezczynnego cywila, blokując pobranie
składników dwóch ostatnich mieczy. Oryginalne wyniki zachowano.

Po odtworzeniu zajętej palety wdrożono wybór fizycznie wolnej alternatywy
po krótkim postoju. Brak alternatywy zachowuje wybrany magazyn i cargo;
zmiana filtra wznawia dostawę także po Load, bez nadpisania Stop i bez
drugiego dropu. Diagnoza panelu jest odczytem obserwacji, bez zapytań A*.
Nowy scenariusz ma 19 CPU / 22 GPU asercje PASS. 24-osobowa gospodarka znów
wykonała wszystkie osiem produktów: 31 asercji PASS.

Po zakończeniu bazowego przebiegu sprawdzono, że główne źródła nadal mają
te same SHA256, i zintegrowano profil pomostu, naprawę licznika oraz dostawę.
Próby fizyki pomostu i dostawy wyłączają podłogę demonstratora. Pomost ma
76 CPU / 77 GPU asercji PASS, z kontrolą rzeczywistej wysokości stóp.
Próba integracji w głównym katalogu: 7/7 CPU PASS, source_changed=false,
w tym oba wcześniej czerwone zestawy, nowe profile, filtry i zatoczki.
Pełny GPU został rozpoczęty osobno; wyniku jeszcze nie zaliczono.
Katalog: 211 zestawów, 171 CPU / 38 GPU / 2 długie benchmarki.

[Profil](../world/FLAT_WALK_PROFILES.md), [dostawa](../ai/OCCUPIED_DELIVERY.md),
[baza 169 CPU](../../output/continuation-2026-10-14-full-cpu.json),
[integracja](../../output/continuation-2026-10-14-integrated-cpu.json),
[odbiór dostawy](../../output/m3-occupied-delivery-acceptance.json).
### M3 — rozszerzenia katalogu materiałów, etap w toku

W izolacji rozpoczęto usuwanie ograniczenia do pięciu zasobów. Loader
przyjmuje dodatkowe nazwane definicje i receptury, zachowując rdzeniowe ID,
aliasy ziemi/złota i obie dotychczasowe receptury. Grupy są niezależne od
kolejności pliku; nieprawidłowy reload nie zastępuje aktywnego katalogu.
Próby: 17 nowych asercji, 30 katalogu bazowego i 52 migracji PASS.
Pierwotne odrzucenie rozszerzeń oraz błąd guardu pierwszego fixture są
zachowane. test_fiber/test_rope i receptura są wyłącznie danymi testowymi.
Nie wdrożono jeszcze fizycznego transportu nowych typów, nazwanych receptur
prefabów, rozszerzonego zapisu ani ich interfejsu. Ten zakres jest kolejnym
krokiem M3 przed rzeczywistym łańcuchem włókien/lin i mostem linowym.

[Loader](../../output/m3-resource-extension-acceptance.json), [logi](../../output/m3-resource-extension-logs.zip).

Pełny GPU po integracji zakończony: 38/38 PASS, source_changed=false.
Zbiorczy najnowszy odbiór ma 209 profili PASS (171 CPU, 38 GPU).
To dobór z bazowego i późniejszych przebiegów, nie ponowny pełny CPU
na jednym końcowym źródle; dwa długie benchmarki pozostają niewykonane.
[Odbiór sesji](../../output/continuation-2026-10-14-acceptance.json).

### M3 — fizyczne rozszerzenia surowców i nazwane receptury, integracja

Po bazowym 38/38 GPU wdrożono obsługę nazwanych kosztów, wejść i produktu
prefabu oraz nowych fizycznych materiałów: kształty, pula, grupy stosów,
transport, zapis z kluczem semantycznym, filtry magazynów i zbierania.
Loader dopuszcza do 32 definicji, chroniąc rdzeń i rezerwowane ID. Cache
geometrii odświeża się po zmianie katalogu. Nowy materiał nie staje się
samodzielnie dozwolonym voxelem. WorkerAI nie dostał gałęzi nowego produktu.

Syntetyczna trzecia receptura została wykonana przez jednego rzeczywistego
pracownika, z checkpointem pracy, zużyciem oryginalnych ID, dwoma odrębnymi
produktami w magazynie, odrzuceniem fałszywego klucza i dropem bez aktywacji
puli. Maski zbierania obejmują nowe grupy i przechodzą zapis; przycisk Apply
na GPU zapisuje wybrany nowy klucz. 24 CPU / 28 GPU asercji PASS. Osiem
sąsiednich CPU oraz dotychczasowe filtry GPU również PASS. Po integracji do
głównego katalogu 9/9 profili PASS, source_changed=false.

Pierwotne błędy, zbyt krótki budżet czterech podróży, stary limit
spawn_debris oraz błędy nowego fixture GUI zachowano. Zegar przyspieszono
przy kroku fizyki 1/60 s; nie usunięto asercji ilości ani tożsamości.
Domyślny katalog nadal zawiera pięć materiałów. test_fiber/test_rope,
receptura i test_loom.tscn są danymi testowymi, nie parametrami referencji.
Pełne łańcuchy i most linowy pozostają otwarte. Katalog testów: 214 zestawów,
173 CPU / 39 GPU / 2 długie benchmarki.

[Reguły](../economy/EXPANDABLE_ECONOMY.md), [integracja](../../output/m3-resource-extension-integrated.json),
[odbiór](../../output/m3-resource-extension-acceptance.json), [logi](../../output/m3-resource-extension-logs.zip).
### Odbiór budowy i odzysku rozszerzonego materiału

Nowy rzeczywisty test Jolt opłaca prefab jednym materiałem test_rope,
zapisuje pracującego budowniczego, odtwarza pierwotny projekt i potwierdza
zapisaną płatność [33]. Pierwotne ID surowca znika dokładnie raz. Następnie
zwykły rozkaz rozbiórki odzyskuje jedną sztukę z nowym ID, grupą 6 i typem
semantycznym. Drop bez aktywacji puli przechodzi zapis, a po przywróceniu
budżetu gruz jest fizycznie przewieziony do magazynu. 14 CPU / 15 GPU
asercji PASS, source_changed=false. Oryginalne błędy nowego fixture zachowano;
nie wymagało to nowej gałęzi WorkerAI ani kolejnej zmiany produkcyjnej.

Katalog obecnie liczy 216 zestawów: 174 CPU / 40 GPU / dwa długie benchmarki.
Fixture jest syntetyczny i poza menu gracza; cały M3 i M4 pozostają otwarte.
[Odbiór cyklu](../../output/m3-extended-build-acceptance.json), [logi](../../output/m3-extended-build-logs.zip).
Stan porządkowania: zarządzany worktree został zarchiwizowany przez Codex
z odzyskiwalnym snapshotem 42 zmienionych/nowych plików źródeł i dokumentów.
27 raportów izolacji oraz ich pełne katalogi logów skopiowano do głównego
workspace; archiwa odbiorów sprawdzono, wszystkie mają 0 FAIL dla najnowszych
profili. Obraz końcowego odzysku obejrzano. Żaden proces Godot nie pozostał
uruchomiony. Podręczna kopia .godot/bridge-work pozostaje: automatyczna
kontrola odrzuciła jej rekursywne usunięcie przy oczekującej archiwizacji.
Nie ponawiano usuwania; główny kod i wyniki są zachowane.

Następne otwarte kroki: potwierdzone parametry i rzeczywisty łańcuch
włókien/lin, stan oraz podparcie obu końców mostu, narzędzie jego planowania
w bibliotece projektów, a także dalsze zakresy M3–M9 opisane w planie.
Nie zaliczono pełnego Castle Story ani całego M3/M4. Nie przeprowadzono
pełnego 216-zestawowego przebiegu na ostatnim identycznym snapshotcie
ani dwóch długich benchmarków; każdy raport zachowuje własną proweniencję.

Sesję zakończono po potwierdzeniu 9% pozostałego limitu pięciogodzinnego.
Wymagane dla wykonanych zmian testy i odbiory są zakończone; otwarte etapy
całego planu pozostają do dalszych sesji. Źródła i wszystkie wyniki zachowano.

### M4 — wymagane styki podpór, wznowienie 14.10.2026

Potwierdzono reset limitu: 98% pozostałego okna. Zgodnie z kolejną prośbą
użytkownika automatyzację tego samego czatu zaktualizowano na 15.10.2026
02:50 Europe/Warsaw, po wskazanym resecie 02:46:49. Najpierw zweryfikuje
rzeczywisty reset i zachowa dotychczasowe zmiany. Nie utworzono subagentów
ani nowych czatów. Nowy aktywny cel kontynuuje otwarte etapy do pozostałych
mniej niż 10% limitu, zgodnie z przyjętą instrukcją wznowienia.

BlockDefinition.required_support_cells deklaruje 2–16 unikalnych styków
zewnętrznego obrysu. Wszystkie są wymagane; obrót zmienia je razem z obiektem.
Pusta lista zachowuje dowolny kontakt istniejących klocków i podłoże stacji.
Biblioteka i grupy rozwiązują ALL grup / ANY kontaktów, niezależnie od
kolejności wpisów, bez samopodtrzymujących cykli duchów. Budowa czeka na
rzeczywiste styki. Utrata wymaganego pola usuwa cały niezbudowany prefab.

BFS gotowych obiektów początkowo wyłącza wymagający prefab z połączeń.
Aktywuje go dopiero po osiągnięciu wszystkich styków z niezależnego
podłoża/kotwic; ten sam przebieg obsługuje zależne przęsła i kaskady.
Pokład nie podtrzymuje sam swojego zerwanego brzegu. Job posiada kopię
reguł; zmiana metadanych unieważnia wynik tak samo jak zmiana wokseli.
Nie dodano kolejnego skanu całego wolumenu dla każdej podpory.

Test syntetycznego pomostu: cztery obroty, walidacja, biblioteka, cykle,
kaskady, immutable snapshot, rzeczywisty marsz i zapis. Native cywil pobiera
jeden oryginalny materiał, zapisuje się przy pracy, kończy pierwotny projekt
i przechodzi po podłodze nad pustką. Cięcie fundamentu podczas marszu
uruchamia rzeczywisty wątek wyspy, usuwa podłogę/nawigację i powoduje
spadanie. Checkpoint zachowuje jeden rachunek i ID odzysku całego przęsła.
Wyłączono fizyczną podłogę demonstratora. GPU 1280×720 obejrzano.

177 CPU / 179 GPU asercji PASS, test dotychczasowego joba 19 PASS,
source_changed=false. Odbiór sąsiadów objął rzeczywistą bibliotekę,
przenoszenie, bramę i tożsamość odzysku. Próba zamku otrzymała zbyt krótki
timeout 240 s wobec poprzednich 386 s; wynik zachowano i scenariusz zostaje
ponowiony w pełnej regresji CPU z budżetem 900 s. Nie obniżono asercji.

Katalog: 218 zestawów, 175 CPU / 41 GPU / 2 długie. Domyślny katalog gracza
nie zmienia materiałów ani nie otrzymuje niezweryfikowanego mostu. Rzeczywisty
łańcuch włókien/lin, parametry i narzędzie mostu oraz reszta M4 pozostają
otwarte. Pełna regresja CPU na obecnym snapshotcie jest następnym odbiorem.

[Reguły](../world/REQUIRED_SUPPORTS.md), [raport](../../output/m4-required-support-threaded.json),
[obraz zawalenia](../../output/required-support-collapse.png).

### M0/M3 — źródło mostu i luka planisty materiałów, etap w toku

Oficjalne API Steam zwróciło zapowiedź Rope Bridges z 11.04.2017:
budowanie między brzegami bez ekipy po drugiej stronie, również pomiędzy
budowlami. Zachowano metadane, adres API, identyfikator i SHA-256 treści
w output/m0-bridge-source-evidence.json. Komunikat nie podaje kosztów,
długości ani HP docelowej wersji; nie przeniesiono do rejestru fałszywych
pomiarów. Pozostałości lokalnej referencji nie zawierają wykonywalnej gry.
Zapisy mają krosno i włókna, lecz nie kompletną recepturę ani dowód builda.

Odczyt TaskManager wykrył stały zakres 1..7 w _dependency_supply. Osobny
proces na niezmienionych źródłach wykazał stored_fiber=3, stored_rope=1,
lecz supply_fiber=0, supply_rope=0 i odrzucone planowanie. Main nadal przechodzi
pełną regresję wcześniejszego snapshotu; nie zmieniono jego kodu w trakcie.

Utworzono własną kopię aktualnych źródeł w .godot/extended-dependencies,
bez .git, subagentów i dodatkowych czatów. Poprawka liczy wszystkie ID
aliasów z Economy, rozdzielając rzeczywiste 1/2 zamiast dublować kredyt.
Diagnostyka rozpoznaje pojemność każdego zarejestrowanego materiału i
brakujące stanowiska według katalogu, bez stałych nazw dwóch produktów.
W izolacji 20 nowych asercji i 32 dotychczasowe asercje diagnostyki PASS.
Pierwotny FAIL i błąd przygotowania testu zachowano w raportach kopii.

Native próba automatycznie uruchamia krosno na potrzeby projektu z test_rope,
bez ręcznego zlecenia produkcji. Cywil dostarcza oryginalne cztery składniki,
zapisuje escrow, po Load odtwarza zależność i buduje pierwotny projekt.
Jedna sztuka opłaca budowę, druga z dwusztukowej partii trafia do magazynu.
16 asercji CPU PASS, source_changed=false; próba GPU trwa osobno.
Koszty test_fiber/test_rope nadal są syntetyczne. Integracja do main jest
oczekującym krokiem po zakończeniu obecnej pełnej regresji.

Odbiór izolacji zakończony: 9 profili PASS, 0 FAIL dla najnowszych kompletnych
przebiegów, także GPU (17 asercji native oraz 12 starego GUI diagnoz).
Próby partii i polityk również PASS. Obraz obejrzano; źródła nie zmieniały
się podczas poszczególnych przebiegów. Raporty i odpowiadające katalogi
logów skopiowano do main bez usunięcia kopii roboczej; oryginalne błędy
zostały w archiwum. To odbiór izolacji, nie deklaracja integracji.
[Raport](../../output/m3-dependency-extension-acceptance.json),
[logi](../../output/m3-dependency-extension-logs.zip),
[obraz](../../output/extended-auto-production.png).

### M3 — odczyt zapotrzebowania materiałów, izolacja 14.10.2026

Przygotowano Materiały jako piąty widok istniejącej kolejki. Pokazuje koszty
aktywnych zleceń pomniejszone o escrow, wolne magazynowane/luźne sztuki,
przydzielone towary oraz rzeczywiste ładunki i oczekujące dropy. Zamówione
wyniki są odrębne: nie redukują fizycznego braku przed powstaniem produktu.
Wstrzymane zadania i usunięte cele nie tworzą popytu ani obietnic. Odczyt
nie przydziela, nie rezerwuje, nie alokuje ID i nie uruchamia A*.

UI tworzy najwyżej 20 wierszy strony, zachowuje wcześniejsze indeksy widoków
i pokazuje pełną nazwę/liczniki w opisie. Licznik braku jest osobnym polem,
więc długa nazwa go nie zasłania. Katalog 29 rodzajów przechodzi strony 20+9,
rzeczywiste Dalej/Wstecz i powrót do siedmiu rodzajów bez nieaktualnych wierszy.

17 asercji CPU / 31 GPU PASS, source_changed=false. Native rozszerzonego
łańcucha ma obecnie 18 asercji, również dla rzeczywistego escrow i nadwyżki.
Dotychczasowe GUI kolejki i polityk PASS. Pierwotne błędy nowego fixture
zachowano: błędna droga zdarzeń popupu oraz nazwa poza limitem 64 znaków.
Popup otrzymuje Input.parse_input_event z własnym window_id; kontrola
przechodzi przez przycisk Kolejka i wybór klawiaturą. Nie wymuszono końcowego
widoku samą zmianą flagi. Obraz 720p obejrzano przed końcową próbą długich nazw.
Główny kod pozostaje na snapshotcie pełnej regresji; integracja jest otwarta.

[Reguły](../economy/MATERIAL_BALANCE.md). Dane testowe nadal nie są parametrami referencji.

### Pełny snapshot M4 i integracja przyrostu M3 — 14.10.2026

Pełna regresja wcześniejszego snapshotu skończyła się 175/175 CPU PASS,
source_changed=false. Powtórna budowa zamku: 404.68 s PASS; krótki timeout
240 s zachowano w starszym raporcie. Odbiór M4 ma 176 najnowszych profili
(175 CPU oraz wymagane podpory na GPU), 0 FAIL. Nie uruchamiano tutaj dwóch
długich benchmarków ani całego zestawu GPU.

Ponownie sprawdzono wszystkie SHA-256 względem zakończonego snapshotu:
0 rozbieżności. Dopiero wtedy zintegrowano TaskManager, WorkDiagnostics,
ProductionQueuePanel, nowy MaterialBalance i pięć testów. Główne pliki
mają te same SHA-256 co odebrana kopia; nie nadpisano nowych cudzych plików.
Integracja main: 10/10 profili CPU/GPU PASS, source_changed=false.

Native rozszerzonego łańcucha ma 24 CPU / 25 GPU asercji: po odczycie escrow
gotowe dwie sztuki czekają przy budżecie aktywacji 0, mają różne ID, przechodzą
następny Save/Load i dziesięć ponownych odpytów bez dodatkowej produkcji.
Bilans rozpoznaje je jako rzeczywisty towar, nie niezrobioną obietnicę.
Po przywróceniu budżetu pierwotny projekt zostaje wykonany, jedna nadwyżka
magazynowana, popyt i obietnice znikają. Widok: 17 CPU / 31 GPU asercji PASS,
29 rodzajów, rzeczywiste przyciski, popup, paginacja i długa nazwa z widocznym
brakiem. Obraz końcowego widoku obejrzano. Oryginalne błędy i logi zachowano.

Obecny katalog liczy 223 zestawy: 178 CPU / 43 GPU / dwa długie.
Pełne 175 CPU odnosi się do snapshotu sprzed tej integracji; późniejszy
przyrost ma odrębny, adekwatny odbiór dziesięciu profili, nie przypisano
starego pełnego wyniku nowym źródłom. Cały M3/M4 nadal jest otwarty.

[Pełny CPU](../../output/m4-required-support-full-cpu.json),
[M4 odbiór](../../output/m4-required-support-acceptance.json),
[integracja M3](../../output/m3-material-balance-integrated.json),
[odbiór M3](../../output/m3-material-balance-acceptance.json).

### M5 — kontakt wręcz z geometrią prefabów, 14.10.2026

Sprawdzenie zajętego voxela traktowało otwartą bramę jak ścianę, chociaż
nawigacja pozwalała wejść w portal. CombatRules zachowuje zasięg 1.6 m,
sąsiedztwo, kadencje i obrażenia; ContactVisibility sprawdza krótki odcinek
względem rzeczywistych logicznych AABB z get_cell_collision_boxes. Obrót
i kotwica pochodzą z tego samego katalogu co budowa. Mała przestrzeń pól
odcinka jest przeglądana dokładnie, z deduplikacją właścicieli prefabów;
cienki narożnik nie znika między dawnymi próbkami 10 cm. Nie dodano A* ani
zapytania PhysicsServer. Niefinitywne współrzędne odrzucane przed pętlą.

Native fixture płaci jeden oryginalny miecz, uzbraja rzeczywistą jednostkę,
przemieszcza ją przez Jolt do podejścia i wydaje zwykły Atak po ID wroga.
Obie strony zadają cios wewnątrz otwartego portalu. Zapis przywraca tę samą
broń/jednostki, stan przejścia i zmienione zdrowie. Cztery obroty, przesunięty
świat, słupek, belka i odcinek przecinający mniej niż 1 cm narożnika PASS.
76 CPU / 77 GPU asercji PASS, source_changed=false. Dotychczasowa walka,
rzeczywista brama i trwałe rozkazy jednostek również PASS. Nie obniżono
parametrów przeszkód. Błędy nowego fixture (nieaktywne uzbrojenie, reset klasy,
sygnatura komendy i styczny narożnik) zachowano w oryginalnych raportach.

Katalog: 225 zestawów, 179 CPU / 44 GPU / dwa długie. To przyrost kontaktu
wręcz, nie pełny LOS ani ukończenie M5. Parametry i brakujące klasy pozostają
do dalszych etapów. Pytanie o inną działającą referencję pozostaje opcjonalne;
nie zatrzymało prac ani nie zastąpiono pomiarów wymyślonymi kosztami.

[Reguły](../combat/COMBAT_CONTACT_GEOMETRY.md), [odbiór](../../output/m5-contact-geometry-acceptance.json),
[obraz](../../output/combat-open-gate.png).

### Zamknięcie bieżącego okna użycia — 14.10.2026, 23:53

Potwierdzono 92% wykorzystania, czyli 8% pozostałego limitu pięciogodzinnego.
Sesja osiągnęła przyjęty próg poniżej 10%. Odpowiednie testy zakończone,
żaden proces Godot nie pozostaje uruchomiony. Zachowano zmiany, pierwotne
błędy, spójne raporty i kopie robocze. Nie wykonywano usuwania kopii ani
nadpisania zapisów gracza. Nie utworzono subagentów lub nowych czatów.

Odebrane zakresy: wymagane styki podpór i kaskady, 175/175 CPU dla ich
snapshotu, naprawa rozszerzonych zapasów planisty i diagnoz, widok materiałów
z integracją 10/10 CPU/GPU, kontakt wręcz względem geometrii prefabów
z odbiorem 6 profili. Obecne 225 zestawów nie przeszło jednego wspólnego
pełnego przebiegu; każdy późniejszy przyrost ma własny adekwatny odbiór
i SHA-256. Dwa długie benchmarki oraz pełny ostatni zestaw GPU są otwarte.

Automatyzacja tego samego czatu pozostaje ACTIVE: 15.10.2026 o 02:50
Europe/Warsaw, po resecie wskazanym na 02:46:49. Wznowienie ponownie sprawdzi
rzeczywiste limity przed rozpoczęciem. Główny katalog nadal ma pięć materiałów;
receptury referencji, pełny most, pozostałe klasy i dalsze M3–M11 są otwarte.
Następna sesja powinna korzystać z obecnego main i raportów, zachować dane
oraz wybrać kolejny rzeczywisty otwarty krok, bez ponawiania ukończonych prób.

### Wznowienie po resecie — 15.10.2026

Potwierdzono reset względem 00:46:49 UTC: nowe okno ma 2% wykorzystania,
98% pozostałe i późniejszy resetsAt. Utworzono aktywny cel dalszego wdrażania
w tym samym czacie do progu poniżej 10%. Jednorazowa automatyzacja wznowienia
wykonała swoje zadanie i została usunięta. Zachowano dotychczasowe zmiany,
kopie, raporty i zapisy; nie utworzono subagentów ani nowych czatów.

Wybrano otwarty M7: długie testy i przestój po fali zmian. Large world PASS;
benchmark ujawnił dwa stare założenia fixture (brak logicznego przydziału ID
oraz liczba punktów dla dawnych wymiarów). Zachowano oryginalny błędny raport
oraz metryki i naprawiono fixture bez osłabiania fizycznych budżetów.

Wdrożono pomijanie AIR bez punktu w zwykłej kolejce grafu. Istniejące punkty
usuniętych podpór są nadal usuwane, pełna maska oblężenia zachowana.
Dla 4096 usunięć: 417 → 129 klatek, 2864 → 876 ms; wynikowe 12288 punktów
i wszystkie krawędzie zgodne z wersją synchroniczną. Maksymalny slice
1,513 ms, bez podnoszenia budżetu. Nie jest to benchmark FPS pełnej partii.
Pierwszy odbiór CPU 7/7 PASS, source_changed=false. Odbiór native/GPU trwa.
Szczegóły: [NAVIGATION_EMPTY_SUPPORTS.md](../ai/NAVIGATION_EMPTY_SUPPORTS.md).
Odbiór M7 po zakończeniu: **13 profili PASS, 0 FAIL** — siedem CPU,
trzy native i trzy GPU. Każdy przebieg ma source_changed=false. Rzeczywiste
rozkazy grup i flag wznawiają się po transakcji i odczycie, worker wraca
z mijanki, pomosty i kaskady zachowują poprawny ruch/falling na Jolt.
Odbiór: [m7-empty-support-acceptance.json](../../output/m7-empty-support-acceptance.json).
Cel dalszego wdrażania pozostaje aktywny; nie ogłoszono ukończenia całego M7.
### M5/M6 — spójna wrogość frakcji, 15.10.2026

Znaleziono i potwierdzono asymetrię: przeciwnik wybierał każdego rycerza,
choć WorkerAI odrzucał własną i neutralną frakcję. Nowy test przed zmianą:
53 sprawdzenia, 16 FAIL w kontakcie, zapamiętanym celu, skanowaniu i odwecie.
Wspólna reguła Faction.are_hostile używana przez obie strony i CombatRules
pozwala walczyć tylko dwóm różnym aktywnym frakcjom. Neutral i własna frakcja
są wykluczone także po zmianie już zapamiętanego celu. Nie zmieniono obrażeń,
kadencji, sprzętu, geometrii ani władzy gracza nad rozkazami.

Fixture płaci prawdziwy miecz, uzbraja przez istniejącą rezerwację, ustanawia
kontakt Jolt i rejestruje oryginalne ID. Sześć par własności sprawdza kontakt
w obie strony, normalny Atak, skan, odwet i Save/Load z zachowaniem sprzętu.
53 asercje CPU i GPU. Dawny zewnętrzny rycerz fixture ma teraz jawną własność.
Pierwotny błąd oraz parse errors pierwszego zapisu zachowano.
Szczegóły: [COMBAT_HOSTILITY.md](../combat/COMBAT_HOSTILITY.md).
Odbiór końcowy: **7 profili PASS, 0 FAIL** — CPU 5/5, GPU 2/2;
source_changed=false w obu poprawnych przebiegach. Katalog liczy teraz
227 zestawów: 180 CPU, 45 GPU i dwa długie benchmarki. To odbiór reguły
wrogości, nie ukończenie pełnego M5 ani Conquest. Zachowano wszystkie
wcześniejsze zmiany i wyniki.
[Odbiór](../../output/m5-hostility-acceptance.json).
### M7 — ograniczony cache niedostępnych dróg, 15.10.2026

Zmierzono powtarzane A* w dwóch odciętych powierzchniach (3088 punktów):
64 zapytania tej samej pary 17,545 ms. Zwykły find_path przechowuje teraz
wyniki brak drogi w stabilnym grafie, maksymalnie 256 uporządkowanych par.
Każda rewizja grafu unieważnia wpisy przed ponownym użyciem, cold rebuild
czyści je, a niepełny graf nie zapisuje wyników. Nie cache'uje tras ani
wyników chwilowego omijania jednostek. Nowe cele nadal wykonują zwykłe A*.

Pierwszy pomiar po wdrożeniu: 0,640 ms, jeden rzeczywisty search i 63 cache
hits. Obowiązkowa asercja liczników chroni przed powrotem 64 obliczeń.
Naprawa mostu, opróżnienie zajętej płyty, ponowne zerwanie, 320 różnych par
z bounded eviction, cold rebuild oraz niezależny traffic avoidance PASS.
Odbiór: **10 profili PASS, 0 FAIL**, siedem CPU i trzy GPU; każdy zakończony
przebieg source_changed=false. Grupy i flagi wznawiają prawdziwy ruch Jolt,
worker wraca z mijanki; pomost i kontakt przez otwartą bramę zachowane.
Wyniki czasu są syntetyczne, nie FPS całej partii. Katalog: 228 zestawów,
181 CPU, 45 GPU, dwa długie. Pełne M7 i kolejka wszystkich żądań nadal otwarte.
[Reguły](../ai/UNREACHABLE_PATH_CACHE.md), [odbiór](../../output/m7-unreachable-acceptance.json).

### M8 — minimapa i skupianie kamery, 15.10.2026

Zwykły HUD pokazuje mapę terenu, żywe jednostki według frakcji, kryształ
i środek kamery. LPM przesuwa kamerę, zachowując wysokość, obrót, pitch,
zoom i wygładzanie. Kliknięcie zachowuje zaznaczenie i nie rozpoczyna
gestu selekcji ani polecenia świata. Minimapa należy do wspólnej detekcji UI.

Najwyższe voxele kolumn są odświeżane po publikacji geometrii, z limitem
64 operacji i miękkim budżetem 1 ms na klatkę. Zmiany i skanowanie są
przeplatane. Ukryta mapa zwija zdarzenia do pełnego odświeżenia; 100 zmian
nie pozostawia kolejki batches. Reset i Save/Load odbudowują dane. Nie
wprowadzono mgły wojny ani nie ogłoszono ukończenia całego M8.

Odbiór: **10 profili PASS, 0 FAIL** (pięć CPU, pięć GPU), source_changed=false
w każdym zakończonym przebiegu. Finalny fixture minimapy ma 33 CPU / 36 GPU
sprawdzeń: materiały, void, edycja w trakcie skanowania, własność, prawdziwe
GUI, zachowanie selekcji i parametrów kamery, przesunięty świat, odczyt,
ukrywanie oraz 800×600, 1280×720 i 1600×900. Obraz pochodzi ze świeżej
normalnej gry z czterema pracownikami i właściwie położonym kryształem.

Weryfikacja obrazu wykryła zasłanianie starego panelu informacji. Minimapa
jest teraz obok niego; test potwierdza brak nakładania. Oryginalne błędy
typów i składni zachowano. Test starej selekcji wybiera odsłonięty fragment
terenu zamiast klikać przez nowy HUD; wszystkie asercje zachowane i dodana
asercja odsłonięcia. Sąsiednie selekcja, task cards, produkcja i brama PASS.
Katalog: 230 zestawów, 182 CPU / 46 GPU / dwa długie.
[Reguły](../ui/WORLD_MINIMAP.md), [odbiór](../../output/m8-minimap-acceptance.json),
[obraz](../../output/world-minimap.png).

### M0 — dostępna instalacja referencji po odpowiedzi użytkownika

Ponownie sprawdzono wskazane D:\SteamLibrary\steamapps\common\Castle Story.
Katalog zawiera teraz Castle Story.exe, dane, Lua i manifest Steam z buildid
3418235. Wcześniejsza obserwacja braku plików nie opisuje już obecnego stanu.
SHA-256 pliku gry zapisano w osobnym dowodzie. Numer 5.6.5.2927702 w exe
identyfikuje silnik; plik version ma v1.8.8 i nie dowodzi wersji gry 1.1.10a.
UI Lua odczytuje receptury przez Crafting.GetRecipeInfo; same odwołania nie
potwierdzają ilości. Potrzebna dalsza obserwacja działającej referencji.
Nie zmieniono kosztów na podstawie niepotwierdzonej wersji ani nie kopiowano
kodów i zasobów gry do Blockhold.
[Dowód instalacji](../../output/m0-installed-reference-evidence.json).

### M0 — publiczna referencja i powtarzalny odczyt receptur

Użytkownik pokazał domyślną publiczną gałąź Steam z datą 21.12.2018.
Oficjalny Hotfix 1.1.10a ma tę samą datę. Zapisano identyfikację przez datę
wydania i bieżące hashe exe/assembly, oddzielnie od nieobserwowanego numeru
patcha w menu. Link do Blueprint Library prowadzi do starszego 1.1.9 i nie
był użyty jako dowód wersji. Castle Story uruchomiono, ale Computer Use nie
przechwycił obrazu także po próbie Alt+Enter. Nie klikano na ślepo i nie
nadpisano zapisów. Brak obrazu nie zastąpił danych wymyślonymi wartościami.

Dodano narzędzie odczytujące statyczne definicje bez wykonywania kodu gry.
Sześć testów parsera PASS; odczyt rzeczywistej assembly PASS. Potwierdzone
domyślne ilości: 10 Plant → 1 Rope oraz 10 Plant → 1 Fabric. Obie receptury
mają Work=10, Heat=0, DropOnCompletion=false; Work nie został uznany za czas
sekundowy. Pole seconds pozostaje null. Parser zachowuje nazwy semantyczne,
SHA-256 źródła, RVA i zakresy IL. Do repo nie skopiowano kodu ani zasobów gry.

Katalog Godot pozostaje 230 zestawów; osobny moduł Python ma sześć testów.
Główna gospodarka nadal ma pięć zasobów. Kolejny M3 wymaga wielu receptur
jednej stacji oraz utrwalenia wyboru, zamiast osobnego AI dla tkaniny i liny.
[Metoda i zakres](../reference/REFERENCE_RECIPE_READER.md),
[dane](../../output/m0-installed-recipe-defaults.json).

### M3 — katalog wielu receptur jednej stacji

Usunięto ograniczenie jednej receptury na ID stacji; wszystkie receptury tego
ID muszą wskazywać tę samą scenę. Prefab przechowuje uporządkowane wybory,
a odczyt składników/wyniku/czasu/opisu przyjmuje opcjonalny klucz. Pierwszy
wybór pozostaje domyślny dla dotychczasowego kodu. Obcy lub nieznany klucz
nie przełącza produkcji na inny produkt. Katalog gracza pozostaje bez zmian.
Nowy zestaw ma 19 kontroli; katalog Godot liczy teraz 231 zestawów.
Obsługa wyboru w zadaniach, politykach, zapisie i UI pozostaje otwarta.
[Zakres i następny krok](../economy/STATION_RECIPE_CATALOG.md).

### M3 — receptura przypięta do ręcznego zlecenia i zapisu

Polecenie v22 przekazuje opcjonalny klucz receptury. Nowa intencja v2
utrwala wybrany produkt, a intencje v1 zachowują znaczenie domyślne.
Ten sam klucz wyznacza fizyczne składniki, czas pracy, wynik, prognozę,
bilans materiałów i opis kolejki. Odczyt odrzuca obce klucze i postęp
przekraczający czas wybranej receptury przed wymianą świata.
Test fizyczny drugiego produktu jednej stacji zużywa dziesięć odrębnych ID
wejścia oraz odtwarza wybór po zapisie w trakcie pracy. Nie dodano zasobów
do katalogu gracza ani osobnego rodzaju AI. Otwarte są wybór w politykach,
planowanie wszystkich receptur oraz selektor produktu w UI.
[Przebieg i ograniczenia](../economy/RECIPE_INTENTS.md).

Akceptacja tego etapu: 15 profili PASS, 0 FAIL; nowa produkcja ma 26
kontroli CPU i 28 GPU, w tym zapis dodatniego postępu pracy. Katalog Godot
liczy 233 zestawy (184 CPU, 47 GPU, 2 długie). Nie jest to pełna regresja
233 zestawów w jednym przebiegu.
[Raport](../../output/m3-recipe-intent-acceptance.json).

### M3 — receptura polityki i kandydaci zależności

Polityka v2 przypina wybraną recepturę; polecenie v23 przenosi klucz.
Pauza/wznowienie bez jawnego klucza zachowują produkt. Zmiana produktu
przerywa partię, zwraca oryginalne składniki i zeruje niezgodny postęp.
Cel zapasu i kolejka opisują właściwy produkt. Planista zależności
rozpatruje wszystkie receptury stacji i przekazuje klucz do partii,
uwzględniając fizyczny kredyt wszystkich produktów także w puli.

Akceptacja: 11 profili PASS, 0 FAIL; 21 kontroli reguł, 14 fizycznych CPU,
16 GPU. Test przerwania zwraca dziesięć oryginalnych ID, potem wznawia
właściwy produkt po Save/Load i nie dubluje partii po osiągnięciu celu.
Katalog regresji: 236 zestawów (186 CPU, 48 GPU, 2 długie); nie uruchamiano
całego katalogu w tym etapie. Otwarte: selektor produktu oraz fizyczny test
automatycznej budowy wymagającej drugiej receptury.
[Opis](../economy/RECIPE_POLICIES.md), [wyniki](../../output/m3-recipe-policy-acceptance.json).

### Tryb autonomiczny — kolejne resety limitu

Użytkownik 15.10.2026 zlecił dalsze samodzielne wdrażanie również po każdym
następnym resecie, bez oczekiwania na odpowiedzi podczas jego pracy.
Utworzono aktywny cykliczny heartbeat `kontynuuj-blockhold-po-resetach-limitu`
w tym czacie: kontrola co godzinę, potwierdzenie nowego okna limitu,
zachowanie zmian i testy CPU/GPU do pozostałego limitu poniżej 10%.
Monitor nie uruchamia równoległej realizacji aktywnego celu. Stan okna jest
w `output/autonomous-resume-state.json`; bieżący resetsAt 1792063381.
Powiadomienia dotyczą ukończenia całego planu, istotnego błędu lub decyzji.
Nie utworzono nowych czatów ani subagentów. Lokalna praca harmonogramu
wymaga działającego komputera i aplikacji.

### M3 — wybór produktu w interfejsie

Kliknięcie stacji z wieloma recepturami otwiera produkty z ilościami
składników, wynikami i czasem. Wybór działa dla partii ręcznych, produkcji
ciągłej i docelowej; dotychczasowe stacje jednoproduktowe działają bez
dodatkowego kroku. Okno utrwala tożsamość stacji i kontekst świata, ale
przy potwierdzeniu otrzymuje świeży numer polecenia. Odczyt i zmiana
narzędzia anulują wybór; przebudowana stacja i pauza nie przyjmują go.

Akceptacja: 8 profili PASS, 0 FAIL; nowe GUI ma 20 kontroli i trzy wymiary
okna. Obraz testu wykrył zasłonięte Anuluj; okno otrzymuje teraz pierwszeństwo
rysowania i wejścia nad kartami. Fixture stacji otrzymał warstwę kolizji 2,
zgodną z wybieraniem innych stacji. Główne receptury i zasoby bez zmian.
Katalog: 237 zestawów (186 CPU, 49 GPU, 2 długie). Nadal otwarty jest fizyczny
test budowy wymagającej produktu drugiej receptury.
[Opis](../economy/STATION_RECIPE_UI.md), [wyniki](../../output/m3-recipe-ui-acceptance.json).

### M3 — fizyczna budowa przez drugą recepturę

Ukończono otwarty przebieg: blueprint wymaga produktu drugiej receptury
tej samej stacji, planista zamawia ją automatycznie, a cywil dostarcza
dziesięć oryginalnych ID. Odczyt w trakcie pracy rekonstruuje popyt z
blueprintu. Produkt zachowuje jedno ID w zablokowanej puli oraz po jej
zapisie i odczycie, a następnie opłaca dokładnie pierwotną konstrukcję.
Nie pozostaje kopia składnika, produktu domyślnego ani ukrytego ładunku.

Akceptacja: 2 profile PASS, 0 FAIL, po 22 kontrole CPU i GPU. Początkowy
fixture blokował pulę przed aktywacją dwóch z dziesięciu wejść, przy budżecie
osiem na klatkę; naprawiono barierę testu bez zmiany budżetu lub kodu gry.
To dowód infrastruktury, nie ukończenie pełnego katalogu gospodarki M3.
Katalog: 239 zestawów (187 CPU, 50 GPU, 2 długie). Kolejny otwarty element
M8: regulacja głośności i trwałe preferencje audio w istniejącym menu opcji.
[Opis](../economy/SECOND_RECIPE_BUILD.md),
[wyniki](../../output/m3-second-recipe-build-acceptance.json).

### M8 — trwałe preferencje głośności

Dodano suwaki głośności głównej i efektów świata, procenty, wyciszenie
przy 0%, obsługę klawiatury i pracę podczas pauzy. Zastosuj zapisuje cfg
przed zmianą aktywnego audio; Powrót porzuca szkic. Dawny format opcji v1
otrzymuje brakujące poziomy 100%, a zapis świata nie przechowuje preferencji.
Po utworzeniu magistrali AudioManager ponownie stosuje zapisany miks.
Poziom 100% zachowuje istniejące Master 0 dB oraz WorldSFX −3 dB.

Akceptacja: 8 profili PASS, 0 FAIL; nowe audio 20 kontroli CPU i 33 GPU,
w tym nieudany zapis bez zmiany aktywnego miksu, realne klawisze i przyciski,
pauza oraz układ 800×600 i 1280×800. Dotychczasowe menu i menedżer opcji
przeszły na CPU i GPU; testy efektów przestrzennych również PASS. Katalog:
241 zestawów (188 CPU, 51 GPU, 2 długie). To regresja etapu, nie całego
projektu. Klawisze konfigurowalne, skala UI i pełna oprawa audio M8 są otwarte.
[Opis](../ui/AUDIO_SETTINGS.md), [wyniki](../../output/m8-audio-settings-acceptance.json).

### M8 — zapisywane odwrócenie pionowego obrotu kamery

Dodano preferencję w sekcji Sterowanie. Zastosuj aktualizuje istniejące
kamery po udanym zapisie; nowe kamery odczytują ją przy starcie. Powrót
porzuca szkic, stary cfg zachowuje pierwotny kierunek, a błąd zapisu nie
zmienia aktywnego sterowania. Opcja nie zmienia zoomu ani widoku świata.
Akceptacja: 6 profili PASS, 0 FAIL; 12 kontroli CPU i 13 GPU. Ruch myszy
sprawdza znak zmiany pitch, a test kliknięć działa również podczas pauzy.
Katalog: 243 zestawy (189 CPU, 52 GPU, 2 długie); pełna regresja katalogu
nie była uruchamiana dla tego etapu. Zmiana klawiszy, skala UI, pozostała
zawartość i duże etapy całego planu są nadal otwarte.
[Opis](../ui/CAMERA_CONTROL_SETTINGS.md),
[wyniki](../../output/m8-camera-controls-acceptance.json).

### Zakończenie bieżącego okna użycia — 15.10.2026

Odczyt limitów po ostatniej implementacji: użyte 92% pięciogodzinnego okna,
pozostałe 8%, resetsAt 1792063381. Osiągnięto warunek zatrzymania poniżej
10%. Zakończono testy i zapisano dokumentację podjętych zmian; wszystkie
ostatnie profile etapu sterowania PASS. Nie oznacza to ukończenia całego
planu ani pełnej regresji 243 zestawów. Zachowano zmiany robocze i dowody.

Cykliczne wznowienie `kontynuuj-blockhold-po-resetach-limitu` pozostaje
aktywne co godzinę. Ma potwierdzić następny reset, utworzyć nowy cel tego
samego czatu i kontynuować bez oczekiwania na odpowiedź użytkownika.
Stan przekazania: `output/autonomous-resume-state.json`. Dalsze M8 obejmuje
konfigurację klawiszy i skalę UI; pełne M3 nadal wymaga potwierdzonych
parametrów i źródeł materiałów referencyjnych. Nie publikowano zmian.


### M8 — konfiguracja sześciu klawiszy kamery, po resecie 15.10.2026

Reset potwierdzono: użycie 97% → 0%, nowy primary.resetsAt 1792083072.
Wznowiono ten sam projekt i zachowano wcześniejszą pracę. Opcje pozwalają
zmienić fizyczne litery sześciu kierunków kamery, anulować wybór Esc oraz
przywrócić WASD/QE. Konflikty i zarezerwowane R są odrzucane; strzałki
pozostają alternatywą. Dopiero udany zapis zmienia własne akcje InputMap.
Stare cfg otrzymują wartości domyślne, a błąd zapisu zachowuje sterowanie.

Akceptacja: 8 profili PASS, 0 FAIL. Nowe testy: 44 kontrole CPU / 46 GPU;
menu prawdziwej partii: po 56 CPU/GPU, także pierwszeństwo Esc podczas
przechwytywania klawisza w pauzie. Obraz GPU sprawdzono wizualnie. Pierwotne
niepowodzenia zachowano; testy synchronizują teraz bufor wejścia i używają
logicznych współrzędnych GUI. Katalog: 245 zestawów (190 CPU, 53 GPU, 2 długie).
To regresja etapu; nie ukończono całego planu ani pełnego mapowania skrótów.
[Opis](../ui/CAMERA_KEYBINDINGS.md), [wyniki](../../output/m8-camera-keys-acceptance.json).


### M8 — skala interfejsu i dopasowanie HUD, 15.10.2026

Dodano trwałą skalę 75/100/125/150% w istniejących Opcjach, ze szkicem,
Powrotem, transakcyjnym Zastosuj, zgodnością cfg v1 i ochroną przy błędzie
zapisu. Skala zmienia logiczne płótno, zachowując fizyczny obraz GPU i widok
kamery. Szeroki pasek przechodzi w trzy kolumny, kategorie i poradnik można
przewijać, a katalog oraz minimapa kończą się nad kartami. Poradnik i katalog
w kompaktowym układzie współdzielą miejsce z minimapą. Status skraca tekst,
ale pokazuje jego aktualną całość pod kursorem i blokuje wejście świata.
Podpowiedź kamery uwzględnia skonfigurowane klawisze bez wymogu resize.

Akceptacja: 14 profili PASS, 0 FAIL. Nowa skala: 35 kontroli CPU, 54 GPU,
wszystkie skale w dwóch rozmiarach oraz realna partia i kliknięcie minimapy.
Dodatkowe GPU obejmuje narzędzia, budowanie, zaznaczenie, karty, minimapę i
poradnik; CPU również wcześniejsze opcje i nawigację poradnika. Pierwotne
usterki układu i fixture zachowano w raportach. Ostateczny obraz GPU
sprawdzono wizualnie. Katalog: 247 zestawów (191 CPU, 54 GPU, 2 długie).
Nie oznacza to jeszcze pełnej regresji katalogu ani ukończenia całego planu.
[Opis](../ui/UI_SCALE_SETTINGS.md), [wyniki](../../output/m8-ui-scale-acceptance.json).


### M0 — statyczna ilość włókien i znaczenie Work, 15.10.2026

Podczas pełnej regresji Godota rozwinięto niezależne narzędzia referencyjne
Python. Potwierdzono PlantData typ 1, prognozę 2 i fizyczny spawn 2 RawFiber
z PlantRegistry. Znaczenie qte zweryfikowano w metadanych parametrów fabryki.
Recipe.WorkOn odejmuje 1 jednostkę pracy na wywołanie; Work=10 nie zostało
przeliczone na sekundy. Czasy zbioru, cyklu pracy i odrastania pozostają null.
Główne zasoby i receptury projektu pozostają na wcześniej zweryfikowanym
katalogu; nowe dane nie uzasadniają wymyślania brakującego czasu.

Nowy ścisły czytnik uruchomiono na istniejącej DLL, bez uruchamiania kodu
gry i bez kopiowania jej zasobów. Łącznie 15 testów parserów PASS (6+9),
niezależnie od 247 zestawów Godota. Trwająca pełna regresja ma zamrożone
GDScript, sceny, dane gry i testy Godota; powyższe narzędzia nie zmieniają
ich wejścia. [Opis](../reference/REFERENCE_HARVEST_WORK.md),
[dane](../../output/m0-installed-plant-work.json),
[testy](../../output/m0-reference-work-tests.json).


### M0 — 31 receptur, sześć zestawów i osiem stacji, 15.10.2026

Rozszerzono powtarzalny statyczny odczyt katalogu z dwóch receptur krosna
na 31 jawnych RecipeMaker. Metadane MapRecipes potwierdziły sześć zestawów
jako listy osobnych receptur. Odczyt dosłownych menu Lua potwierdził osiem
stacji i kolejność produktów, bez wykonywania Lua. Koszty i Work/Heat
pozostają w ich oryginalnych jednostkach; czas sekundowy nadal jest null.
Testy parserów: 27 PASS. Wszystkie czytniki sprawdzono na rzeczywistej
instalacji; raporty mają hashe i lokalizatory.

Ujawniono konkretne otwarte różnice demonstratora M3: Planks daje w referencji
3 jednostki, Sword wymaga 2 Iron po rafinacji, a piec używa Heat przy Work=0.
Nie zmieniano znaczenia istniejących zamówień ani zasobów na czas pełnej
regresji. Pełne jednostki, migracja, rafinacja i zestawy wymagają osobnego
wdrożenia. Odczyt danych nie jest ukończeniem całego M0 ani M3.
[Pełna tabela i ograniczenia](../reference/REFERENCE_DIRECT_CATALOG.md),
[receptury](../../output/m0-installed-direct-recipes.json),
[zestawy/menu](../../output/m0-installed-recipe-bundles.json),
[testy](../../output/m0-reference-catalog-tests.json).


### M0 — presety Invasion i Conquest, 15.10.2026

Dodano ścisły odczyt dosłownych sv_Settings i budżetów postaci z dwóch
trybów oraz 18 presetów JSON (8 Invasion, 10 Conquest). Raport rozróżnia
bazę i nadpisania, bez twierdzenia o aktywnym presecie runtime. Normal
Invasion ma waveDuration 600 i bonus 300; Conquest Normal ma interwały
900/300 oraz bonus 0. Koszty najazdu przeciwników różnią się między trybami
(np. Minitron 3 i 1.5); nie utożsamiono ich z HP ani obrażeniami.

Testy wszystkich czytników: 35 PASS. Zweryfikowano odczyt rzeczywistej
instalacji, końcowe przecinki poza napisami, duplikaty, typy i odmowę
interpretacji dynamicznego Lua. Tryby demonstratora nie otrzymały jeszcze
nowych reguł; integracja profili i Conquest pozostaje otwarta.
[Opis i tabela](../reference/REFERENCE_MODE_PRESETS.md),
[dane](../../output/m0-installed-mode-presets.json),
[testy](../../output/m0-reference-mode-tests.json).


### M0 — pięć prefabów postaci, 15.10.2026

Dodano powtarzalny odczyt wartości zapisanych w prefabach Bricktron,
Biftron, Minitron, Corruptron i Magitron: HP/stamina, regeneracja,
parametry locomotion i surowy cooldown profesji. Fabryki i komponenty
mają jednoznaczne lokalizatory, hashe źródeł i weryfikowane rozmiary danych.
Odtworzono schemat z metadanych, bez uruchamiania gry. Wykrytą rozbieżność
wyrównania nagłówka odrzucono; poprawny odczyt musi zgadzać się niezależnie
w czterech polach i konsumować wszystkie bajty komponentu.

Serialized _maxHP: 350 / 2400 / 250 / 500 / 2400. Nie jest to deklaracja
HP po inicjalizacji, ekwipunku i poziomach. Wspólnego _hp=3 nie uznano za
startowe HP, a cooldownu 75/200 za sekundy. Runtime pozostaje do pomiaru.
Wszystkie czytniki referencji: 42 testy PASS, rzeczywisty odczyt pięciu
prefabów PASS. Nie zmieniono statystyk obecnych postaci projektu.
[Opis](../reference/REFERENCE_CHARACTER_PREFABS.md),
[dane](../../output/m0-installed-character-prefabs.json),
[testy](../../output/m0-reference-character-tests.json).


### M0 — osiem szablonów wyposażenia, 15.10.2026

Dodano powtarzalny odczyt miecza, tarczy, hełmu rycerza, łuku, kuszy i
trzech szablonów broni przeciwników. Dopasowano właściwe uchwyty Prop i
zachowano surowe pola zasięgu, siły, amunicji oraz lokalizatory. Nie uznano
Power za obrażenia ani obecności komponentu ProjectileWeapon za aktywny
atak danej klasy. Efektywne obrażenia i dostępność runtime pozostają null.

Wspólny odczyt schematu komponentu sprawdza nagłówek niezależnie i wymaga
pełnej długości danych. Zakończono odczyt rzeczywistej instalacji: osiem
szablonów i powtórnie pięć postaci. Czytniki: 50 testów PASS. Ostateczne
statystyki walki i semantyka fabryk pozostają otwartymi danymi M0/M5.
[Opis](../reference/REFERENCE_GEAR_PREFABS.md), [dane](../../output/m0-installed-gear-prefabs.json),
[testy](../../output/m0-reference-gear-tests.json).


### Pełna regresja CPU/GPU po wznowieniu 15.10.2026

Zakończono 191 zestawów headless i 54 GPU: 245 profili PASS, 0 FAIL.
Oba kompletne przebiegi mają source_changed=false. Profile użytkownika
były izolowane; dwa osobne długie benchmarki nie były uruchamiane ponownie.
Czytniki referencji przeszły niezależnie końcowe 52 testy Python. Work
oczekuje na zdarzenie animacji, a guard 2000 ms nie jest czasem receptury;
raport pozostawia czas null. [Pełna akceptacja](../../output/resume-2026-10-15-reset2-acceptance.json),
[testy czytników](../../output/m0-reference-final-tests.json).

### M3 — receptury do 64 składników i fizyczny odbiór 42 ID

Po spójnym zakończeniu powyższej regresji zwiększono granicę wejść receptur
z 16 do 64, ponieważ rzeczywiste definicje referencji wymagają m.in. 42.
Wynik nadal ma granicę 16; historyczne receptury, koszty budowy i znaczenie
zapisów pozostają zachowane. Fixture używa 40 włókien, deski i rudy;
jego 0.75 s jest syntetyczne, nie zmierzone w referencji.

Cywil fizycznie dostarczył składniki, Save po co najmniej 17 dostawach
zachował wszystkie 42 ID pojedynczo, a Load pozwolił ukończyć i zmagazynować
jeden właściwy produkt bez kopii, ładunku i rezerwacji. Akceptacja celowana:
10 profili PASS, 0 FAIL; 18 kontroli CPU, 19 GPU. Katalog: 249 zestawów
(192 CPU, 55 GPU, 2 długie). Nie jest to ponowna pełna regresja 249 zestawów.
[Opis](../economy/LARGE_RECIPE_INPUTS.md), [wyniki](../../output/m3-large-inputs-acceptance.json).

### Koniec drugiego okna po resecie — 15.10.2026

Końcowy odczyt limitu: wykorzystano 91%, pozostało 9%, primary.resetsAt
1792083072. Osiągnięto warunek zatrzymania poniżej 10%; zakończono wszystkie
podjęte testy i zapisano wyniki. Cały plan pozostaje otwarty. Automatyzacja
kontynuacji po kolejnych resetach pozostaje aktywna; bez nowych czatów,
subagentów, publikacji, push ani nadpisywania zapisów użytkownika.

Następny sensowny zakres M3: zamawianie zestawu jako kilku odrębnych
receptur (sześć zestawów potwierdza REFERENCE_DIRECT_CATALOG.md), ze stabilnymi
intencjami i atomową odmową. Nadal potrzebne są rzeczywiste czasy pracy,
pełne jednostki zasobów i migracja gospodarki; prefabowe liczby M5 nie
zastępują pomiaru statystyk po inicjalizacji, ekwipunku i poziomach.


### M3 — atomowe zestawy ręcznej produkcji, trzeci reset 15.10.2026

Potwierdzono nowe okno: primary.resetsAt 1792103988, dostępność wzrosła
z 3% do 100%. Wdrożono opcjonalne nazwane zestawy katalogu i payload CRAFT
v24. Zestaw rozwija się w osobne TaskIntent v2, ze wspólną walidacją
receptur, kolejki i ID przed zmianą świata. Nie tworzy nowego fizycznego
przedmiotu. Ręczny panel pokazuje zestaw, koszty oraz faktyczną liczbę
zleceń; ciągła/docelowa polityka pozostaje przypisana pojedynczemu produktowi.

Testowy cywil fizycznie zużył 13 włókien i deskę, wykonał dwie odrębne
receptury, a częściowy Save/Load zachował tylko nieukończony komponent.
Wynik: dwie liny i tkanina, bez dodatkowego produktu/kopii. Czasy są
syntetyczne; rzeczywiste zestawy klas nie zostały jeszcze włączone.
Akceptacja celowana: 16 profili PASS, 0 FAIL. Pierwotne błędy założeń
fixture i przewijania zachowano. Katalog: 254 zestawy (195 CPU,57 GPU,
2 długie). Pełna regresja CPU/GPU została uruchomiona osobno.
[Opis](../economy/RECIPE_BUNDLES.md), [wyniki](../../output/m3-bundles-acceptance.json).


### M0 — 23 semantyczne definicje sprzętu i znaczenie Protection

Metadane `Apparence` zawierają jawne MeleeDamage/RangeDamage, Protection,
bonusy staminy i inne ilości. Odczytano 23 definicje bez wykonywania `$type`
lub delegatów. Sword24, Bow36 i Crossbow70 są zapisanymi statystykami,
nie pomiarem końcowych ciosów. Getter walki wręcz stosuje minimum12,
mnożnik reguł i poziomu. Protection trafia do bonusu maksymalnego HP,
nie procentowej redukcji. Pozostawiono efektywne obrażenia/HP runtime null.
Wszystkie czytniki: 68 testów PASS; źródła i lokalizatory w raporcie.
[Opis](../reference/REFERENCE_SEMANTIC_STATISTICS.md),
[fakty](../../output/m0-installed-semantic-statistics.json),
[testy](../../output/m0-reference-semantics-tests.json).


Rozszerzenie odczytu sprzętu: opcjonalne `--all-equipment` potwierdziło
komponenty tych samych 23 kluczy, również ArtificerShot/ThrowableBomb/
WarlockBlast i narzędzi cywila. Domyślny zakres 8 zachowano. Power,
zasięgi i AmmoCount pozostają polami prefabów; nie zastępują efektywnych
obrażeń ani stanu po wyposażeniu. Końcowa regresja czytników: 70 testów
PASS. [Fakty](../../output/m0-installed-expanded-gear-prefabs.json),
[testy](../../output/m0-expanded-gear-tests.json),
[opis](../reference/REFERENCE_SEMANTIC_STATISTICS.md).


M0: dodatkowo zweryfikowano warunkową inicjalizację HP z maksimum przy
pustym timestampie obrażeń i korektę bieżącego HP/staminy przy zmianie
maksimum: clamp(current+new_max-old_max,1,new_max). Nie przypisano runtime
zdrowia na podstawie prefabowego HP3. Końcowy komplet czytników: 73 testy
PASS. [Opis](../reference/REFERENCE_SEMANTIC_STATISTICS.md),
[testy i hashe](../../output/m0-health-initialization-tests.json).


### Trzeci reset — pełny punkt kontrolny i modele M8

Zakończono 195 profili CPU i 57 GPU na wspólnym, niezmiennym źródle.
Początkowa CPU miała jeden błąd otwarcia diagnostycznego JSON rejestru;
sprawdzenie dostępu i ponowny profil bez zmiany źródła przeszły. Dokładnej
przyczyny nie ustalono; pierwotny błąd zachowano. Zbiorcza akceptacja:
252 PASS, 0 FAIL. Dwa osobne długie benchmarki nie były powtarzane.
[Pełny punkt kontrolny](../../output/resume-2026-10-15-reset3-acceptance.json).

Następnie wdrożono autorskie modele cywila, rycerza i przeciwnika z sześcioma
kośćmi, chodzeniem, pracą, noszeniem i niezależnymi pozami. Logika Jolt,
kolizja, zasoby i zapis zachowują znaczenie. Materiały klas są współdzielone,
a lokalny błysk wraca do materiału klasy i nie nadpisuje nowszego przezbrojenia.

Akceptacja zmiany: 12 profili CPU/GPU PASS, 0 FAIL; nowy test 27/28 kontroli,
stare efekty 45 bez osłabiania. Pierwszy izolowany test wykrył obrót
pozostający po abort; poprawiono reset pozy i zachowano logi. Katalog na
tym etapie: 256 zestawów (196 CPU,58 GPU,2 długie). Nie jest to ponowna
pełna regresja 256 profili po zmianie oprawy. Pomiar 128 modeli porównuje
osobno CPU renderera, skrypt i GPU; nie zastępuje pełnej klatki symulacji.
[Opis](../ai/HUMANOID_RIG.md), [wyniki](../../output/m8-humanoid-acceptance.json).


### M5 — wybieranie nowych celów i wydzielenie sterowania celami

Dodano per-unit bool automatic_targeting, grupowe polecenie v25/opcode40
oraz kontrolkę „Nowe cele” w zaznaczeniu. Wyłączenie dotyczy pozyskania
kolejnych wrogów; nie przerywa aktualnego starcia ani jawnego Atak /
Idź i atakuj. Praca cywila i bieżące rozkazy pozostają aktywne, a jego
preferencja działa po uzbrojeniu. To kontrola prototypu, bez twierdzenia
o zmierzonym zachowaniu postaw referencji.

Zapis zachowuje osobne preferencje; brak pola daje wcześniejsze true,
nieprawidłowy typ odrzuca odczyt atomowo. Cała grupa przechodzi sprawdzenie
własności przed zmianą pierwszej jednostki. GUI zachowuje ID zaznaczenia
z chwili gestu i pokazuje mieszane wartości. Sprawdzono pauzę i skalę UI.

Kwalifikacja przeciwnika, wybór celu i pozycje dojścia są teraz w
worker_targeting.gd; WorkerAI zachowuje delegujące punkty wejścia.
Końcowa akceptacja: 18 profili PASS,0 FAIL. Nowe profile:16 kontroli
koperty i zapisu,14 fizyki,10 GUI. Pierwsze pominięte odwołania przy
wydzieleniu spowodowały błąd parsowania; przerwano własny test, poprawiono
i zachowano log. Osiem zależnych profili przeszło po poprawce.
Katalog:259 zestawów (198 CPU,59 GPU,2 długie); nie twierdzimy, że wszystkie
259 wykonano ponownie. Rejestr zgodności odświeżono do obecnych hashy.
[Opis](../combat/AUTOMATIC_TARGETING.md),[wyniki](../../output/m5-auto-targeting-acceptance.json).


### Końcowa kontrola współdziałania trzeciego okna

Po wszystkich zmianach przeszły dodatkowo dwa profile aktualnego kodu:
42 składniki w fizyce CPU oraz rozwinięty zestaw receptur w GPU, z obecnym
zapisem jednostek i kopertą v25. Oba source_changed=false. Porównanie
377 hashy aktualnych plików jest zgodne z końcową fizyką/integracją i
ostatnim przebiegiem wydzielonego sterowania celami. Źródła wszystkich
73 testów czytników również zgadzają się z zapisanym raportem. Bez nowego
pełnego przebiegu 259 zestawów i bez ponawiania dwóch długich benchmarków.
[Punkt kontrolny okna](../../output/window3-checkpoint.json),
[integracja](../../output/window3-final-integration.json).


Koniec trzeciego okna użycia: ostatni odczyt 92% wykorzystane / 8%
pozostałe, primary.resetsAt1792103988. Warunek zatrzymania poniżej10%
został osiągnięty; wszystkie uruchomione testy zakończono i zapisano.
Cały plan pozostaje otwarty. Kontynuacja po kolejnym resecie pozostaje
aktywna; bez nowych czatów, subagentów, publikacji, push i zapisu danych
użytkownika. Stan oraz wyniki: output/window3-checkpoint.json.

### M8 — walka, obrażenia i panika, czwarty reset

Potwierdzono reset: primary.resetsAt 1792123000, dostępność wzrosła z 8% do 96%.
Wdrożono pozy walki obu stron na podstawie istniejących liczników AI; kontakt
wypada w ticku rzeczywistego ciosu, bez zmiany obrażeń i czasu. Miecz i tarcza
podążają za ramieniem, model patrzy na cel, a kapsuła pozostaje niezależna.
Panika cywila podnosi ręce; poprawne obrażenia odchylają głowę wraz z lokalnym
błyskiem. Pauza, STOP, przerwanie i odczyt kasują/zatrzymują transienty.
Akceptacja: 10 profili CPU/GPU PASS, 0 FAIL, source_changed=false.
[Opis](../combat/COMBAT_ANIMATION.md), [wyniki](../../output/m8-combat-animation-acceptance.json).

### M8 — oddzielny model śmierci

Logiczna śmierć, zwolnienie zadania, wynik i oryginalny drop następują od razu.
Autorska kopia sześciu kości wykonuje krótkie przewrócenie i zanika; nie ma
AI, kolizji, grupy jednostek ani trwałego ID. Działa po zwolnieniu wroga,
podlega pauzie i wspólnym limitom VFX, a Load usuwa poprzednie efekty.
Naprawiono kwalifikację jednostek w kontenerach Workers/Enemies; pierwotne
błędy fixture, typowania oraz raporty zachowano. Końcowe 5 profili PASS,
0 FAIL; 18 kontroli CPU / 19 GPU, source_changed=false.
[Opis](../ai/UNIT_DEATH_ANIMATION.md), [wyniki](../../output/m8-unit-death-acceptance.json).

### M8 — przestrzenne trafienie i zmiana wyposażenia

Dodano dwie kategorie z osobnymi próbkami placeholder mono: UNIT_HIT oraz
EQUIP_ARMOR. Emitują po dodatnich obrażeniach albo rzeczywistym commit
wyposażenia/odłożenia, korzystając z istniejącej puli 32 głosów i limitera.
Odmowy, rezerwacje, pauza i Load nie odtwarzają spekulacyjnych efektów.
Weryfikacja: 6 profili PASS, 0 FAIL, source_changed=false; nowe 15 kontroli
oraz dotychczasowe DSP, miks i ustawienia. To nie są docelowe nagrania.
[Opis](../combat/COMBAT_AUDIO.md), [wyniki](../../output/m8-combat-audio-acceptance.json).

### M5 — wykonywanie walki w osobnym module

worker_melee_combat.gd przejmuje przechwycenie, zegar ciosu, sprawdzenie
kontaktu i zatrzymanie trasy, obok wcześniejszego worker_targeting.gd.
WorkerAI zachowuje delegujące metody, motor, stan, rozkaz oraz fizyczną
własność wyposażenia i zapis. Nie zmieniono czasu/obrażeń ani bezpiecznego
kroku. Sprawdzono 8 profili CPU/GPU PASS,0 FAIL, source_changed=false.
Pełna regresja aktualnego kodu jest osobnym przebiegiem.
[Opis](../combat/WORKER_MELEE_COMBAT.md), [wyniki](../../output/m5-melee-module-acceptance.json).

### M0 — ticki cooldownu i skalowanie poziomu

Sześć ścisłych odczytów metadanych potwierdza AttackCooldown używany jako
ticki zachowania: WaitForTicks i NextAttackFrame=CurrentFrame+cooldown.
NextFrame zwiększa licznik o1; częstotliwość runtime i sekundy nadal null.
Poziom daje mnożnik 1+max(level-1,0)*0.3, a setter dzieli bazę fabryki,
bez ponownego skalowania poprzedniej wartości. Nie przestrojono prototypu.
Łączna regresja czytników: 89 testów PASS, w tym16 nowych.
[Opis](../reference/REFERENCE_COMBAT_TIMING.md), [fakty](../../output/m0-installed-combat-timing.json),
[testy i hashe](../../output/m0-combat-timing-tests.json).

### M0 — amunicja, stamina i alternatywa rzutu

Pięć sprawdzonych metod potwierdza (AmmoCount>0 lub obecny GrabbedTarget)
i wystarczającą staminę jako predykat IsAvailableFor. Sam komponent nie
potwierdza aktywności klasy, trafienia, LOS ani amunicji po inicjalizacji.
Nie zmieniono balansu ani uzbrojenia prototypu. Nowych14 testów, razem103
PASS; wyniki mają hash źródła i lokalizatory.
[Opis](../reference/REFERENCE_PROJECTILE_RULES.md), [fakty](../../output/m0-installed-projectile-rules.json),
[testy i hashe](../../output/m0-projectile-rules-tests.json).

### M0 — 37 identyfikowanych fabrycznie budowli

Odczytano pola ObjectDamageReceiver dla37 prefabów level6, z pełnymi bajtami,
uchwytem fabryki i lokalizatorami. M.in. Furnace/Catapult mają _maxHP1500,
HeavyDoor960, stacje480, Chest180. To surowe maksima, nie zmierzone zdrowie
startowe. Odporności pozostają polami bez niezweryfikowanego wzoru redukcji.
Nie przestrojono bloków/terenu ani nie włączono HP budowli w prototypie.
Pominięto SoulStone bez jednoznacznej fabryki; odróżniono blueprinty o tej
samej nazwie. Nowych14 kontroli, razem117 testów czytników PASS.
[Opis](../reference/REFERENCE_STRUCTURE_PREFABS.md), [fakty](../../output/m0-installed-structure-prefabs.json),
[testy i hashe](../../output/m0-structure-reader-tests.json).

### M0 — wzory odporności i regeneracji

Potwierdzono10 metod oraz7 stałych DamageType: pięć odporności skaluje
obrażenia przez(1-resistance), a Suicide/Absolute przechodzą bez skalowania
w tym etapie. Timestamp używa Unity Time.time; regen sprawdza własny rate
nie częściej niż co1 czasu gry i leczy dopiero po ścisłym delay, bez catchup.
Heal dodaje amount, a setter ogranicza HP do[0,MaxHP]. To semantyka metod,
nie pomiar pełnego pipeline/runtime ani aury. Nie zmieniono int HP i balansu
prototypu. Nowych16 testów, razem133 PASS.
[Opis](../reference/REFERENCE_DAMAGE_RULES.md), [fakty](../../output/m0-installed-damage-rules.json),
[testy i hashe](../../output/m0-damage-rules-tests.json).

### M0 — spójny indeks dowodów i warianty fabryk

Połączono11 raportów, weryfikując64 aktualne źródła i zgodność jednej
biblioteki referencyjnej. Odmowa przy drift, sprzecznych hashach, ścieżkach
spoza instalacji, duplikatach i fałszywym runtime. Wykryto37 prefabów pod35
uchwytami: PylonGround/PylonWard mają wspólną fabrykę, lecz _maxHP120/60;
zachowano oba i nie wybrano niepotwierdzonego wariantu. Pola runtime
i balans nadal bez zmian. Regresja czytników/indeksu:150 testów PASS.
[Opis](../reference/REFERENCE_EVIDENCE_INDEX.md), [indeks](../../output/reference-evidence-index.json),
[testy i24 hashe](../../output/m0-evidence-index-tests.json).

### Czwarty reset — pełny punkt kontrolny i wdrożone rozszerzenia M8

Pełna CPU201 profili miała200 PASS i błąd otwarcia wspólnego artefaktu
rejestru. Powtórka niezmienionego profilu przeszła; GPU61/61 PASS. Źródła
384 plików były identyczne w obu pełnych przebiegach i retry; każdy
source_changed=false. Zbiorczo262 PASS,0 FAIL, z zachowanym pierwotnym
błędem i przerwanymi próbami ze zbyt krótkim limitem240s. Właściwe pełne
przebiegi użyły900s; poprzednie pomiary budowy/chunków wymagają322–464s.
Dwa osobne długie benchmarki nie były uruchamiane ponownie.
[Pełny punkt](../../output/resume-2026-10-16-reset4-acceptance.json).

Po tym punkcie zastosowano chronione hashami, wcześniej zweryfikowane
zmiany. HP pojawia się przy zaznaczonych i świeżo uszkodzonych modelach,
bez kolizji/ID lub zapisu transientu. Wspólny QuadMesh, materiał i skończony
cache zastąpiły128 osobnych draw call jednym w kontrolowanym przypadku.
Animacja wyposażania działa po fizycznym dojściu i zapłacie, z priorytetem
walki, pauzą i resetem; koszt oraz rola zmieniają się w dawnym momencie.

Harness kończy własny test po rzeczywistym błędzie GDScript, zachowując
prawdziwy timeout i celowe błędy danych. Test rejestru zapisuje do osobnego
user:// i sprawdza świeże bajty; narzędzie eksportuje nazwane snapshoty
przez sprawdzony plik tymczasowy. Przyczyna pierwotnego błędu starego celu
pozostaje nieustalona, a źródłowy log jest zachowany.

Akceptacja głównego końcowego kodu:21 profili CPU/GPU PASS,0 FAIL,
source_changed=false; nowe22/23 kontrole HP,18/19 wyposażania,35 rejestru.
Osobno7 scenariuszy harnessu i6 eksportera PASS. Katalog268 zestawów:
203 CPU,63 GPU,2 długie; nie wykonano wszystkich268 po końcowej zmianie.
Aktualny snapshot45 rekordów ma nazwę reference-catalog-reset4.json.
[Akceptacja](../../output/m8-health-equipping-main-acceptance.json),
[HP](../ai/UNIT_HEALTH_INDICATORS.md), [wyposażanie](../economy/EQUIPPING_ANIMATION.md),
[harness](../testing/REGRESSION_EARLY_FAILURE.md), [artefakty](../reference/REFERENCE_ARTIFACT_ISOLATION.md).

### Zakończenie czwartego okna użycia

Ostatni odczyt:91% wykorzystane /9% pozostałe, primary.resetsAt1792123000.
Osiągnięto warunek zatrzymania poniżej10%. Wszystkie rozpoczęte testy są
zakończone.389 aktualnych hashy źródeł zgadza się z końcową akceptacją21
profili,24 hashe czytników/indeksu ze150 testami, a cztery źródła benchmarku
z jego raportem. Sprawdzono lokalne odsyłacze dokumentacji i git diff --check.
Cały plan pozostaje otwarty; automatyczna kontynuacja po resetach aktywna.
[Punkt kontrolny](../../output/window4-checkpoint.json). Nie stosować ponownie
zachowanych patchy — wszystkie przygotowane etapy zostały już wdrożone.

### M5/M8 — moduł wyposażenia i inspektor zaznaczenia, 16.10.2026

Polecenia przezbrojenia, dojście, zwalnianie rezerwacji, powrót do pracy i prezentacja klasy są w `worker_equipment.gd`; WorkerAI zachowuje publiczne wrappery, stan i format zapisu. Zachowano pojedynczy fizyczny miecz, brak leczenia przy zmianie klasy i animację po zapłacie. Istniejące dziesięć profili regresji CPU/GPU przechodzi: [raport](../../output/m5-equipment-module-verified.json), [zakres](../economy/WORKER_EQUIPMENT.md).

Panel zaznaczonych własnych jednostek pokazuje rzeczywiste HP i stan, wyposażenie/ładunek w tooltipie oraz sumę HP i liczbę rannych w grupie. Odczyt nie przydziela ID ani nie modyfikuje świata. Naprawiono relayout przy zmianie minimum panelu. Pięć profili CPU/GPU przechodzi, w tym cztery skale UI: [raport](../../output/m8-selection-details-verified.json), [opis](../ui/UNIT_SELECTION_DETAILS.md). Pełne M5/M8 pozostają otwarte.

### M5 — jawna migracja ułamkowego HP, 16.10.2026

Wersja `unit_health_version: 1` pozwala zachować ułamkowe HP pracowników i przeciwników bez zaokrąglania przyszłych odporności/regeneracji. Brak nagłówka zachowuje dawną walidację całkowitą; całkowite wartości nadal zapisują się jako int. Nieznane wersje i błędne HP są odrzucane przed usunięciem sceny. Kryształ zachowuje wcześniejszy format.

Wspólny pomocnik zapewnia skończoną arytmetykę, leczenie ograniczone do maksimum bez wskrzeszania, brak reakcji na NaN/Inf i nieprawidłowe kwoty. Paski oraz inspektor zachowują życie poniżej 1 HP. Nie zmieniono bazowego balansu ani nie włączono regeneracji. Jedenaście profili CPU/GPU przechodzi: [raport](../../output/m5-fractional-health-verified.json), [projekt i zakres](../ai/UNIT_HEALTH_MIGRATION.md).

### M5 — typowane obrażenia i profile odporności, 16.10.2026

Wspólny model obsługuje siedem identyfikatorów typów i zmierzoną formułę pięciu odporności `obrażenia * (1 - odporność)`; Absolute/Suicide omijają ten etap. Publiczne API odrzuca nieznane typy, co jest lokalną walidacją wejścia. Domyślne profile są puste i zachowują wcześniejszy balans. Nie przypisano darmowych statystyk tarczy ani nie przeniesiono niepotwierdzonego zachowania całej referencji.

Profile v1 są kopiowane na wejściu/wyjściu, zapisują się tylko przy niepustych odpornościach i są walidowane przed usunięciem świata. Pełna odporność nie tworzy fałszywego trafienia/audio. Pięć profili CPU/GPU przechodzi, w tym prawdziwe płatne dojście do stojaka, kontakt wręcz oraz kompresowany Save/Load ułamkowego HP: [raport](../../output/m5-typed-damage-verified.json), [zakres](../combat/TYPED_DAMAGE.md). Pełne M5 pozostaje otwarte.

### M0 — skalarna pojemność blueprintów referencji, 16.10.2026

Odczytano 35 nazwanych kontenerów blueprintów level6: klucze wynikowych prefabów, 16 rozróżnionych typów semantycznych i ich ilości, z kontrolą MD5 JSON, aliasów wartości oraz SHA-256 plików przed/po odczycie. Przykłady: Loom ma PlankBlock6, a Lab Iron2+Glass4+PlankBlock6+OrangeCrystal40. To pojemność serializowanego odbiornika; faktyczne zużycie, czas i obrys pozostają niepotwierdzone. Nie zmieniono kosztów gry na podstawie samego pola.

Uwzględniono jawne aliasy nazw oraz współdzielone/brakujące drivery zamiast identyfikować blueprint tylko po uchwycie. Zagnieżdżone deskryptory pozostają biernym JSON. Regresja wszystkich czytników/indeksu:170 PASS; indeks 12 raportów weryfikuje 64 różne pliki instalacji. [Raport](../../output/m0-installed-blueprint-capacities.json), [zakres i ograniczenia](../reference/REFERENCE_BLUEPRINT_CAPACITIES.md).

### M3 — produkcja liczona w kontaktach pracy, 16.10.2026

Receptury v2 mogą podawać dodatnie całkowite `work_units`, zamiast utożsamiać Work z sekundami. Zegar symulacji nalicza kontakty i steruje pozycją narzędzia; kosmetyczny tween nie kończy produkcji. Intencje i polityki v3 zachowują ukończone jednostki, a przerwana część cyklu zaczyna się od nowa. Lokalne, autorskie tempo cyklu przeżywa zapis; nie jest pomiarem kadencji Castle Story. Receptury rdzeniowe i ich balans pozostały wcześniejsze.

Izolowane testy obejmują dziesięć fizycznych wejść i dokładnie dziesięć kontaktów mimo pauzy/odczytu, brak wczesnego produktu, polityki, zestawy, błędne wersje, stare receptury, cztery skale UI i prawdziwy render pozy pracy. Poprawkę zastosowano po pełnej regresji bazowej 271 PASS. [Opis](../economy/RECIPE_WORK_UNITS.md), [archiwum dowodów](../../output/m3-work-units-isolated-evidence.zip). Wynik głównej integracji jest zapisywany osobno w `output/m3-m4-main-*.json`.

### M4 — duże rachunki budowy i zwarty odzysk, 16.10.2026

Autorskie rozszerzenia prefabów mogą wymagać do 64 fizycznych materiałów. Nowy nagłówek `construction_materials_version: 1` obejmuje rachunki i kolejkę zawalenia; brak nagłówka zachowuje dawny limit 16. Skalarne pojemności referencji nie zostały uznane za rzeczywiste koszty budowy. Fixture 40 kamieni+12 desek testuje pełne dostawy Jolta, escrow, odczyt, jeden commit, rachunek, rozbiórkę i dokładne 52 zwroty.

Duże zwroty zaczynają się w kolumnach 2×2 nad własną komórką podparcia; wcześniejsza linia rozciągałaby 52 materiały na 22,44 m. Małe zwroty zachowują wcześniejszy układ. Dodatkowe 9 kontroli potwierdza 52 wpisy materiałów/kluczy/ID w strukturalnej kolejce, odczyt oraz odrzucenie niezgodnych i powtórzonych ID. [Opis](../economy/LARGE_CONSTRUCTION_RECEIPTS.md), [archiwum](../../output/m4-large-build-isolated-evidence.zip). Pełne M3/M4 nadal mają otwarte zadania.


### M5 — fizyczne zestawy wyposażenia i regeneracja, 16.10.2026

Katalog wyposażenia v2 pozwala definiować nazwane zestawy do ośmiu unikalnych slotów dla istniejącego rycerza. Stojak otrzymuje każdy fizyczny przedmiot zwykłą dostawą cywila; częściowy zestaw nie przezbraja. Pełna rezerwacja i rzeczywiste dojście przenoszą wszystkie oryginalne ID, a powrót oraz śmierć zwracają je po jednym, również przy wyczerpanej puli. Komenda v26/kind41 wybiera zestaw pustego stojaka. Dodatkowy manifest zapisu jest sprawdzany przed teardownem; stary pojedynczy miecz pozostaje zgodny. Inspektor wymienia faktycznie posiadane elementy. [Zakres i migracja](../economy/EQUIPMENT_LOADOUTS.md). Zestaw trzech przedmiotów występuje wyłącznie w fixture; nie dodano niezmierzonych bonusów ani nowych klas.

Opcjonalny wspólny model regeneracji pracownika i wroga używa czasu fizyki, ścisłego opóźnienia po obrażeniu, pojedynczego leczenia na sprawdzenie i nie nadrabia wielu tyknięć po dużym delta. Domyślnie pozostaje wyłączony. Zachowuje zegary w zapisie, pauzę, ułamkowe HP i brak wskrzeszenia/audio trafienia; rzeczywiste obrażenie resetuje opóźnienie, pełna odporność go nie resetuje. [Projekt i ograniczenia](../ai/UNIT_REGENERATION.md).

Osiem bieżących profili CPU/GPU przechodzi bez zmiany źródeł: [raport](../../output/m5-loadout-regen-final.json), [zestaw GPU](../../output/equipment-loadout.png), [regeneracja GPU](../../output/unit-regeneration.png). Pierwsze diagnostyczne porażki zachowano; naprawiono wykryty warunek HP przy zwrocie po śmierci i fixture opartą o kolejność grupy zamiast stabilnego ID. To część M5, nie zamknięcie klas, ekwipunku statystycznego ani całego planu.

### M0 — zweryfikowany statyczny cykl blueprintu, 16.10.2026

Pięć sprawdzonych metod wiąże zmianę inwentarza odbiornika z warunkami serwera, zwolnienia obiektu i pełnej pozostałej pojemności przed morphem. Jawnie wybrano przeciążenie Boolean IsFull(). Opis semantyczny dostarczonego deskryptora pomniejsza pojemność; nie jest to jeszcze dowód kosztu w sztukach fizycznych. Czas i zużyte materiały pozostają null. [Zakres](../reference/REFERENCE_BLUEPRINT_LIFECYCLE.md), [fakty](../../output/m0-installed-blueprint-lifecycle.json). Indeks obejmuje 13 raportów i 64 sprawdzone pliki instalacji. Pełna regresja czytników: [180 PASS](../../output/m0-blueprint-lifecycle-tests.json), bez zmiany 28 fingerprintów źródeł.


### Zamknięcie okna6, 16.10.2026

Próg rezerwy przekroczono podczas kończenia pełnej regresji. W głównym kodzie pozostają fizyczne wieloelementowe zestawy i opcjonalna regeneracja. Akceptacja etapowa:283 profili PASS,0 FAIL — pełna baza CPU212 PASS/1 błąd precyzyjnego komunikatu, GPU70 PASS i końcowa naprawa ForgeWorker75 asercji PASS. Raporty pierwotne zachowano; to dwa spójne snapshoty415 źródeł różniące się jednym komunikatem, nie pełna powtórka bieżącej wersji. [Akceptacja](../../output/resume-2026-10-16-reset6-acceptance.json), [checkpoint](../../output/window6-checkpoint.json). Dwa długie zestawy nie były uruchamiane.

Ochrona maks.HP i widoczność nowych automatycznych celów są przygotowane w izolowanej kopii422 źródeł:32 profile oraz dwie natywne partie PASS. Nie zostały zintegrowane po osiągnięciu progu limitu. Także runner zachowujący PNG ma7+4 poprawne próby, ale pozostaje kandydatem. Zabezpieczone skrypty integracji i kolejność następnej sesji zapisano w stanie wznowienia. Nie powtarzać starszych zastosowanych patchy.

M0 obejmuje14 statycznych raportów,67 sprawdzonych plików instalacji i200 testów czytników/indeksu. Fizyczne deskryptory nie są pomiarem runtime kosztów. Zainstalowany Steam build3418235 jest potwierdzony, semantyczna wersja gry pozostaje niezweryfikowana. Cały plan pozostaje otwarty; automatyzacja kolejnych resetów pozostaje aktywna.

### M5/M11 — promocja ochrony HP, widoczności i artefaktów, 17.10.2026

Przygotowany poprzednio kod został zastosowany z kontrolą bazowych hashy i kopią zapasową. Bonus maksymalnego HP wymaga posiadanych fizycznych przedmiotów; nowe cele automatyczne wymagają widoczności przez rzeczywistą geometrię wokseli/prefabów. Domyślne katalogi i balans pozostają wcześniejsze.32 profile głównej gry PASS na422 źródłach, następnie3 CPU/GPU PASS po dodaniu zachowania PNG w runnerze (423 źródła). Każdy przebieg source_changed=false, obrazy zostały zachowane bez błędów. [Akceptacja](../../output/reset7-promotion-acceptance.json), [archiwum](../../output/reset7-promotion-evidence.zip). Pełna aktualna regresja217CPU/72GPU trwa osobno. Inspektor zestawów stojaka jest odrębnym, niewdrożonym kandydatem. Cały plan pozostaje otwarty.

### M5/M8 — inspektor zestawów, autorska muzyka i modele posiadanego sprzętu, 17.10.2026

Wdrożono wybór istniejących zestawów pustego stojaka przez normalny interfejs i granicę komend. Częściowy/pełny lub zarezerwowany zestaw nie traci przedmiotów przy zmianie ustawień; pauza, fokus, odczyt i wymiana stojaka odrzucają nieaktualne żądania. Inspektor szanuje zasłonięcie przez jednostki i obiekty. Rzeczywiście posiadane własne zestawy otrzymują współdzielone autorskie modele slotów, pozycjonowane na rigach i zachowywane w kosmetycznej kopii po śmierci, bez dodatkowych ID/kolizji/statystyk.

Pięć oryginalnych nagrań reaguje na menu, budowę, falę i wynik. Stałe dwa odtwarzacze łagodnie zmieniają utwór i ściszają muzykę w pauzie; osobna zapisywana głośność nie zmienia efektów świata. Nie użyto próbek Castle Story ani zewnętrznych utworów. Reprodukcję PCM i manifest hashy sprawdza sześć testów.

Pełna baza przed tym etapem:289PASS na423 źródłach. Połączony kandydat:44PASS na437 źródłach; główna integracja po wdrożeniu:14PASS na tym samym437-plikowym zestawie. Każdy przebieg source_changed=false. Bieżący katalog296 zestawów obejmuje220CPU,74GPU i2 długie; nie wykonano nowej pełnej regresji296 po promocji. [Wynik główny](../../output/resume-2026-10-17-reset7-post-combined.json), [źródła](../../output/reset7-applied-sources.zip), [dowody](../../output/reset7-main-post-promotion-evidence.zip). Cały plan nadal otwarty, w tym klasy, pociski, Conquest, sieć i edytor.

### M5/M8 — przeniesienie modeli do scen .tscn i moduł walki wroga, 18.10.2026

Przeniesiono wygląd i geometrię ze skryptów bezpośrednio do plików scen .tscn:
- scenes/worker.tscn i scenes/enemy.tscn: placeholder CapsuleMesh zastąpiony właściwymi modelami torsu BoxMesh z materiałami ról; w scenie pracownika dodano predefiniowany węzeł CarriedResource.
- scenes/home_crystal.tscn: predefiniowana geometria obu pryzmatów kryształu CylinderMesh, złotej podstawy oraz obszaru detekcji kliknięć PickArea.
- scenes/weapon_rack.tscn: predefiniowana drewniana rama stojaka na broń (Base, Frame, słupki) oraz strefa PickArea.
- scenes/selection_ring.tscn: pierścień zaznaczenia jednostki oparty o TorusMesh ze złotym nieszadującym materiałem, zastępujący proceduralny 288-wierzchołkowy ArrayMesh z kodu.

Zgodnie z wymaganiami M5 dotyczącymi wydzielania odpowiedzialności z dużych skryptów AI, logikę walki wręcz przeciwnika i skanowania rycerzy wydzielono z enemy_ai.gd do osobnego modułu scripts/enemy_melee_combat.gd (analogicznie do wcześniejszego worker_melee_combat.gd). Wszystkie testy regresyjne przeszły pomyślnie.
### M5 — model klas i centralizacja ról w worker_role.gd, 18.10.2026

W ramach przygotowania pod pełen zestaw klas (REF-23: Knight, Archer, Halberdier, Arbalist, Alchemist, Artificer):
- Utworzono moduł scripts/worker_role.gd zawierający definicje identyfikatorów enum Id, nazwy ról dla UI oraz funkcje pomocnicze is_military(), is_civilian(), valid_role().
- Rozszerzono enum Role w scripts/worker_ai.gd o identyfikatory klas docelowych z zachowaniem stałych wartości numerycznych (CIVILIAN = 0, KNIGHT = 1, ARCHER = 2 itd.).
- Zintegrowano nazewnictwo w unit_selection_details.gd z WorkerRole.role_name().
- Uogólniono _sync_equipment_health() w worker_ai.gd dla wszystkich ról bojowych.
- Zweryfikowano działanie testami: unit_selection_details_test.gd, unit_order_test.gd, rts_selection_test.gd, selection_groups_input_test.gd, equipment_health_bonus_test.gd — wszystkie PASS.
### M5 — uogólnienie walidacji rozkazów wojskowych (REF-23), 18.10.2026

W skrypcie scripts/worker_ai.gd zintegrowano walidację z WorkerRole.is_military(role):
- command_defend, command_attack, command_attack_move przyjmują teraz dowolną klasę wojskową zamiast wyłącznie sztywnego role == Role.KNIGHT.
- W pętli fizyki _physics_process oraz _scan_threats uogólniono sprawdzanie jednostek wojskowych (WorkerRole.is_military), zapobiegając ucieczce (FLEEING) jednostek bojowych przed wrogiem oraz kierując je do pętli walki.
- Zweryfikowano działanie testami: unit_order_test.gd, unit_order_physics_test.gd, unit_order_input_test.gd, combat_hostility_test.gd — wszystkie 4/4 PASS.
### M0 - licznik oczekiwania, 18.10.2026

Osiem metod potwierdza przekazanie żądanej liczby, inicjalizację i porównanie starego licznika z postdekrementacją. Liczba sprawdzeń nie jest pomiarem sekund/klatek; kadencja runtime pozostaje nieznana. Pełna regresja czytników: 239 PASS, bez zmiany 32 fingerprintów. Indeks:15 raportów /67 plików instalacji. [Zakres i ograniczenia](../reference/REFERENCE_BEHAVIOR_WAITER.md), [testy](../../output/m0-behavior-waiter-tests.json).

### M0 - bramki zasięgu i staminy, 18.10.2026

Pięć metod potwierdza różnicę między minimum odległości 3D a poziomym przedziałem MinRange/MaxRange, właściwe przeciążenie projekcji XZ i przepływ żądania wydania staminy do ograniczającego settera. To nie dowód udanego strzału, aktywacji klasy ani zużycia amunicji.260 testów czytników PASS,34 fingerprinty bez zmian; indeks16 raportów /67 plików instalacji. [Szczegóły i ograniczenia](../reference/REFERENCE_PROJECTILE_PARAMETERS.md), [regresja](../../output/m0-projectile-parameters-tests.json).

### M0 - kolejność rzutów i lokalne rozliczenie amunicji, 18.10.2026

Cztery metody potwierdzają kolejność jednostka/przedmiot/pocisk i lokalne AmmoCountGetter - 1 po wywołaniach tworzenia/Spawn na ścieżce końcowego true TryThrowBullet. Callback rodzica i runtime pozostają niezweryfikowane. Ograniczony dekoder literałów ma10 nowych testów; wszystkie czytniki290 PASS,36 fingerprintów bez zmian. Indeks17 raportów /67 plików. [Zakres](../reference/REFERENCE_PROJECTILE_FIRING.md), [testy](../../output/m0-projectile-firing-tests.json).

### M0 - półkroki grawitacji i bramki ruchu pocisku, 18.10.2026

Siedem metod potwierdza pobranie G z Physics.gravity.y, kolejność dwóch zapisów HalfG*delta przez ref, kopię aktualizowanej prędkości, kontrolę kolizji przed Move i osobne ścieżki magic/Rigidbody. Nie przyjęto liczbowej grawitacji ani częstotliwości runtime; rekonstrukcja czasu lotu i samo rozwiązywanie kolizji pozostają otwarte.314 testów PASS,38 fingerprintów bez zmian, indeks18 raportów /67 plików instalacji. [Zakres](../reference/REFERENCE_PROJECTILE_MOTION.md), [testy](../../output/m0-projectile-motion-tests.json).

### M0 - nazwane fakty z wiązaniem źródeł, 18.10.2026

Generator łączy235 wpisów dziedzinowych z18 raportów i67 sprawdzonych plików, zachowując JSON Pointer, hash, surowe poddrzewo statyczne i oddzielny pomiar runtime null. Nie jest to liczba unikalnych elementów ani ukończenie planu. Wszystkie czytniki/generatory334 PASS,40 fingerprintów bez zmian. [Katalog i ograniczenia](../reference/REFERENCE_FACTS.md), [regresja](../../output/m0-reference-facts-tests.json). Domyślne dane gry i dotychczasowy45-wpisowy katalog prototypu pozostały niezmienione.

### M5/M8 - dodatkowy fizyczny cykl klasy i zwarty HUD, 18.10.2026

Po pełnej bazie294 PASS/442 źródła wdrożono opcjonalny zestaw halabardnika przez prawdziwą logistykę, rezerwację i dojście. Rolę zachowują komendy, walka/wrogość, zapis, inspektor, zwrot i śmierć. Dodatkowa broń nie otrzymuje darmowego ID, a stary0/1 zapis nie udaje nowego rozszerzonego schematu. Kandydat48 PASS/446; główna integracja8 PASS/446. Domyślne receptury i lokalny balans pozostały wcześniejsze; inne klasy i pełne parametry referencji otwarte. [Zakres](../combat/HALBERDIER_LOADOUTS.md).

Podczas QA znaleziono nakładanie statusu/minimapy na rozkazy przy dużej skali. Zwarty układ zachowuje przyciski rozkazów, logistykę i pełny tooltip grupy; pasek dużych narzędzi wraca po wyczyszczeniu wyboru lub wyborze bloku. Kandydat20 PASS/447, główna integracja10 PASS/447. Test133 asercji obejmuje dwa żądane rozmiary okna, cztery skale, separację paneli i prawdziwe kliknięcia. [Zakres](../ui/COMPACT_UNIT_HUD.md).

Najnowsza akceptacja298 profili miesza442/446/447 źródeł; nie jest pełnym przebiegiem bieżących300 zestawów. Dwa długie zestawy nie były ponawiane. [Raport](../../output/resume-2026-10-18-reset8-acceptance.json), [źródła](../../output/reset8-applied-sources.zip), [dowody](../../output/reset8-main-integration-evidence.zip). Cały plan pozostaje otwarty.

### M0 - zapisana domyślna grawitacja projektu, 18.10.2026

PhysicsManager z globalgamemanagers przechowuje m_Gravity=(0,-9.8100004196167,0). To dokładny float32 domyślnych ustawień projektu, nie pomiar runtime ani dowód braku nadpisań przed inicjalizacją pocisku. Nie zmieniono fizyki Blockhold. Wszystkie czytniki/generatory348 PASS,42 fingerprinty bez zmian; indeks19 raportów/68 plików i236 nazwanych wpisów statycznych. [Zakres](../reference/REFERENCE_PHYSICS_SETTINGS.md), [testy](../../output/m0-physics-settings-tests.json).


### M5 — pierwszy kontakt odcinka i wspólna kapsuła, 18.10.2026

Wdrożono skończoną geometrię kapsuł w rzeczywistym zaznaczaniu oraz najbliższy logiczny kontakt terenu z t/punktem/kotwicą. Istniejąca automatyczna widoczność korzysta z tego samego przejścia. Cienkie i obrócone słupki/bramy, poprawny najbliższy kontakt i Save/Load:7CPU+6GPU PASS na wspólnych451 źródłach, source_changed=false. Nowe testy:4428 czystych asercji i54/55 natywnych. Pełne224CPU/77GPU trwają osobno; pełnych pocisków, amunicji i M5 jeszcze nie ukończono. [Zakres](../combat/SEGMENT_CONTACTS.md).

### M0 — inicjalizacja i obsługa kontaktu pocisku, 18.10.2026

Dwanaście statycznie zweryfikowanych metod opisuje wybór AttackTemplate, bramki serwera/sojuszników/samego strzelca i rozdzielenie Apply od późniejszego odzysku. ComputeFlightDuration używa pełnego przemieszczenia3D w liczniku, a prędkościXZ w mianowniku; nie zamieniono tego w pomiar czasu.375 testów czytników PASS,44 niezmienione źródła,20 raportów/68 plików/248 nazwanych wpisów. Wersja gry, damage runtime i fizyczna amunicja pozostają otwarte. [Zakres](../reference/REFERENCE_PROJECTILE_CONTACT.md), [regresja](../../output/m0-projectile-contact-tests.json).


### M0 — bazowe szablony i przepływ obrażeń pocisku, 18/19.10.2026

Osiem metod potwierdza dziewięć inicjalnych szablonów, zapis referencji ataku, bazowe damage oraz FloorToInt po kolejnych mnożnikach odbiorcy i CombatRules przed ReceiveAttack. Arrow ma początkowe damage20, a Bolt45; to nie jest pomiar utraty HP ani Weapon.Power. Bieżące mnożniki, późniejsze zapisy i końcowy odbiorca pozostają otwarte.398 testów PASS/46 źródeł bez zmian;21 raportów/68 plików/256 nazwanych wpisów. [Zakres](../reference/REFERENCE_PROJECTILE_DAMAGE.md), [regresja](../../output/m0-projectile-damage-tests.json). Domyślne dane gry nie zostały zmienione.


### M0 — powiązany callback i stan amunicji, 18/19.10.2026

Cztery metody wiążą opcjonalny callback ProjectileWeapon ze stanem CharacterState poprzez sprawdzony cel ldftn, sygnaturę i RVA. Płaska nazwa anonimowa nie wystarcza. Potwierdzono kolejność wywołania settera sieciowego ammoCount, późniejszego odczytu updateId i przekazania wartości+1. Nie potwierdzono fizycznych strzał, uzupełniania ani semantyki9999999.422 testy czytników PASS/49 niezmienionych źródeł;22 raporty/68 plików/260 nazwanych wpisów. [Zakres](../reference/REFERENCE_PROJECTILE_AMMO.md), [regresja](../../output/m0-projectile-ammo-tests.json). Domyślna zawartość gry pozostała wcześniejsza.


### M0 — krokowy raycast i fizykalizacja, 19.10.2026

Sześć metod wiąże konkretne generyczne przeciążenie kolizji z wywołującym je kodem, potwierdza pełne kroki1/(|velocity|+Abs(G)), pojedynczy Raycast na odcinek i brak skracania ostatniego kroku. Wynik odrzucony przez predykat nie jest ponownie szukany w tym samym odcinku. Physicalize włącza kolider/Rigidbody i wyłącza zachowanie pocisku; nie dowodzi to transportowanego zasobu lub odzysku magazynowego. Inicjalizatory Power50/MinRange0.5/MaxRange80 sprzed konstruktora bazowego nie stają się parametrami runtime.446 testów PASS/51 niezmienionych źródeł;23 raporty/68 plików/266 nazwanych wpisów. [Zakres](../reference/REFERENCE_PROJECTILE_RESOLUTION.md), [regresja](../../output/m0-projectile-resolution-tests.json). Domyślna gra pozostała wcześniejsza.


### M5/M8 — opłacony pocisk i rzeczywisty cykl odzysku, 19.10.2026

Wdrożono opcjonalnego łucznika2 i autorytatywny lot oryginalnej fizycznej strzały: normalne dostawy, uzbrojenie, Attack, najbliższy kontakt, obrażenia typowane, drop/oczekiwanie puli i ponowne zebranie/uzbrojenie/strzał. Save/Load, śmierć/powrót, pauza i błędne dane zachowują rozłączność ID. Widoczny licznik amunicji i cztery skale prawdziwego selektora przeszły GPU. Domyślna zawartość i balans pozostały wcześniejsze; jednorundowy profil fixture nie jest pomiarem referencji.

Baza301 PASS/451 źródeł; kandydat53 najnowsze profile przy identycznej produkcji i jawnej różnicy jednego rozszerzonego testu; główna integracja10 PASS/464. Każdy surowy raport source_changed=false.306 najnowszych profili głównych miesza451/464 źródła i nie jest pełnym aktualnym przebiegiem308 zestawów. Dwa długie zestawy nieponowione. [Zakres i ograniczenia](../combat/PROJECTILE_LIFECYCLE.md), [akceptacja](../../output/resume-2026-10-18-reset9-acceptance.json). Cały plan, pełne klasy/content, Conquest, sieć i edytor pozostają otwarte.


### M5/M7 - koszt kontaktów i odtworzenie podczas publikacji trafienia, 19.10.2026

Wdrożono przygotowanie geometrii kapsuł na krok i konserwatywny obrys; po zakończeniu strzału aktorzy/osłony są odczytywani ponownie. Rewizja wykonawcy i epoka chronią pociski odtworzone pod tymi samymi ID.2254 porównania geometrii,11 kontraktów kontekstu (przed poprawką9 błędów),21 profili kandydata i4 głównej integracji PASS/468 źródeł. Ten sam benchmark50 nieruchomych łuczników/100 wrogów CPU/GPU obniżył medianę kosztu advance około8.5 raza; nadal występuje pojedynczy kosztowny krok masowych trafień. To nie pomiar FPS ruchomej bitwy. [Zakres i ograniczenia](../combat/PROJECTILE_PERFORMANCE.md). Pełny plan oraz pełna ruchoma bitwa pozostają otwarte.


### M0 - jawne klucze fabryk produktów, 19.10.2026

Cztery zamknięte metody wiążą162 symbole z parami Factory/Name i sprawdzonym konstruktorem Brix.Core, bez przyjmowania równoważności podobnie nazwanych prefabów.463 testy PASS/53 niezmienione fingerprinty;24 raporty/68 plików instalacji/428 nazwanych wpisów. Rozwiązanie klucza do rzeczywistego prefabu i runtime pozostają otwarte. [Zakres](../reference/REFERENCE_FACTORY_KEYS.md). Katalogi normalnej produkcji nie zostały zmienione.

### M3 — normalny zbiór włókien i Krosno, 19.10.2026

Wdrożono nową generację roślin, dwa fizyczne włókna ze zbioru, odzysk strefy leśnej i jedno aktywne roszczenie pracownika. Krosno200 budowane za dwie deski daje linę lub tkaninę za10 włókien/work10; oba produkty zachowują ID przez magazyn i Save/Load. CUSTOM15 i stare receptury pozostają zgodne. Osiem filtrów i prawdziwy selektor przy czterech skalach przeszły GPU. Statyczne proporcje nie oznaczają czasu runtime; koszt i geometria są autorskie.

Pełny kandydat235CPU+79GPU PASS, następnie główna integracja9CPU+4GPU PASS na tych samych476 źródłach. Eksport51 rekordów, dwa długie benchmarki nieponowione; zachowano diagnostykę ostrzeżeń ObjectDB i formatowania importera. [Zakres](../economy/FIBER_PRODUCTION.md), [odbiór](../../output/resume-2026-10-19-reset11-acceptance.json). Następny przyrost to warsztat i Bow/Quiver/Cap. Domyślnie nadal tylko rycerz; M3 oraz cały plan pozostają otwarte.

### M0 — lokalne zużycie paliwa pieca, 19.10.2026

Sześć zamkniętych metod potwierdza wybór orangeCrystal, pojedynczy wybrany obiekt i dekrementację heat wyłącznie po udanym ConsumeFrom, bramkę heat>0 oraz przekazanie argumentu czasu do Milliseconds i osobnego efektu. Czas liczbowy, pełna pętla delegatów i wielkość fizycznej jednostki nadal niezweryfikowane.487 testów PASS/56 fingerprintów;25 raportów/68 plików/434 wpisy. [Zakres](../reference/REFERENCE_FURNACE_FUEL.md). Piec normalnej gry pozostaje następnym otwartym etapem; ta analiza nie zmienia produkcji.

### M3 — normalny Warsztat i trzy produkty zestawu,19.10.2026

Warsztat201 budowany za2 deski realizuje trzy receptury work10: deska+lina→łuk, deska→kołczan, tkanina→czapka. Zestaw oznacza3 zwykłe zlecenia, bez syntetycznego przedmiotu i bez darmowej klasy. Native obejmuje rzeczywiste zależności od20 włókien przez Krosno, opłacenie obu stanowisk, odrębne ID oraz Save/Load i cztery skale selektora. Pełny kandydat238CPU+81GPU PASS, następnie9CPU+4GPU głównej integracji PASS/482 identyczne źródła; eksport58. Dwa długie zestawy nieponowione. [Zakres](../economy/WORKBENCH_PRODUCTION.md), [odbiór](../../output/resume-2026-10-19-reset12-acceptance.json). Domyślnie nadal rycerz; piec, amunicja, pełne klasy i cały plan otwarte.

Aktualizacja widoczności zapasów19.10.2026: ograniczone wiersze nowych materiałów i pełne podpowiedzi, 9 profili kandydata+3 głównej integracji PASS/483 źródła. Native88kontroli obejmuje3 rozdzielczości×4 skale, rzeczywiste towary i hover oraz niezmienność ID/intencji. Poprzednie pełne319 wykonano na482 źródłach; nie deklaruje się pełnej aktualnej macierzy322 ani ponowienia2long. [Odbiór](../../output/resume-2026-10-19-reset12-stock-summary-acceptance.json). Cały plan pozostaje otwarty.


### M3 — niskie fizyczne zwroty i pozycje escrow,19.10.2026

Wdrożono planowanie przy połączonych podporach dla anulowania i snapshotu. Oryginalne ID pozostają jednokrotne; planowanie nie tworzy zasobów. Native14kamieni i15kontraktów geometrii,323 zwykłe profile kandydata oraz8 głównej integracji PASS/486 źródeł. Trzy zbyt krótkie timeouty300s zachowano, prawidłowe900s na tych samych źródłach PASS. Nie gwarantuje to odzysku przy braku miejsca/grafu. [Zakres](../economy/REFUND_PLACEMENT.md), [odbiór](../../output/resume-2026-10-19-reset13-refund-acceptance.json). Piec i domyślna dodatkowa klasa wciąż w prywatnym kandydacie; cały plan otwarty.


### M3/M5 — normalny piec i rzeczywiście opłacony halabardnik,19.10.2026

Wdrożono wspólnie końcowy snapshot505: naturalne paliwo214 tylko w nowych światach, piec202 za4kamienie,10rudy+2paliwa→żelazo215 i10kamieni+5paliwa→szkło216. Autorskie2s/jednostkę i operator nie są pomiarem referencji. Intencjav5 chroni opłacone automatyczne ciepło przez pauzę/odczyt i wiąże je ze stabilną intencją/polityką/blueprintem/stojakiem. Warsztat wytwarza halabardę217 i kapalin218; oba fizyczne przedmioty są wymagane przez zwykły stojak i domyślną klasę3. Bez nowego referencyjnego HP/pancerza i bez amunicji/łucznika.337 końcowych profili kandydata PASS/505, osobno333 pieca/501 i28 głównej integracji/505, eksport69;2long nieponowione. Poprzedni surowy problem utraty autoheat i audyt normalnych zachowano, oba naprawiono. Nie promowano osobnego pośredniegoH501. [Piec](../economy/FURNACE_PRODUCTION.md), [klasa](../economy/HALBERDIER_PRODUCTION.md), [odbiór](../../output/resume-2026-10-19-reset13-furnace-class-acceptance.json). Cały M3/M5 oraz plan nadal otwarte.


### M8 - opłacone wyposażenie w poradniku i dostępność paneli,20.10.2026

Poradnik pokazuje zwykły łańcuch halabardnika, a przezbrajanie opisuje komplet wyposażenia. Rozdzielono tytuł poradnika od Projektów, ograniczono przewijaną instrukcję do miejsca nad rozkazami i zachowano minimapę po zwinięciu.7 profili kandydata+4 głównej integracji PASS/505 źródeł;83 kontrole natywne obejmują2 rozdzielczości×4 skale oraz prawdziwe kliknięcia. Zapis postępu i parametry gry bez zmian. [Zakres](../economy/PAID_EQUIPMENT_GUIDANCE.md). Pełna macierz337 dotyczy wcześniejszego snapshotu pieca/klasy; cały plan otwarty.


### M3/M5 - Kowadło i opłacony pełny zestaw rycerza,20.10.2026

Zwykłe Kowadło203 kosztuje autorskie2kamienie+1sztabkę i oferuje miecz/tarczę/hełm/koło z żelaza według statycznych proporcji work10/10/10/6. Wariant knight.complete wymaga trzech realnych przedmiotów; stara Kuźnia i knight.sword zachowują koszty oraz zapis. Bez wymyślonych bonusów HP/pancerza. Native91surowców obejmuje siedem wytopów, rzeczywistą budowę, produkcję, dojście, walkę, dwa częściowe odczyty, zwrot i śmierć.340 aktualnych profili przy identycznej produkcji i jawnej różnicy czterech poprawionych fixture liczby prefabów, ikon, paginacji i testowego materiału,13 głównych PASS/509, eksport78. Nie twierdzi się, że340to jeden pełny snapshot końcowy. [Zakres](../economy/ANVIL_PRODUCTION.md), [odbiór](../../output/resume-2026-10-20-reset14-anvil-acceptance.json). Cały plan otwarty.


### M8 - widoczny opłacony postęp i sterowanie zapotrzebowaniem,20.10.2026

Kolejka pokazuje osobny wskaźnik etapów/procentu wypalania oraz faktycznie zużyte paliwo w podpowiedzi. Automatyczny składnik nie oferuje odrzucanych przez backend przycisków; kieruje do sterującego zapotrzebowania. Pauza i odczyt polityki zachowują widoczny postęp bez zmiany symulacji.23 aktualne profile kandydata przy identycznej produkcji i dwóch jawnych różnicach fixture prefabów oraz zapasów oraz7 głównych PASS/513; cztery skale i rzeczywiste kliknięcia, widoczność panelu po Load i geometria nieucinającego się wskaźnika. Katalog78 nadal aktualny; pełnej343 ani2long nie ponawiano. [Zakres](../economy/PAID_PRODUCTION_PROGRESS.md), [odbiór](../../output/resume-2026-10-20-reset14-production-progress-acceptance.json). Cały plan otwarty.


### M0/M11 — wspólny dostęp regresji do pulpitu GPU,20.10.2026

Runner rezerwuje nazwany mutex dla zestawów graficznych, również przy wyborze pojedynczego testu. CPU pozostaje niezależne. Rzeczywista konkurencja dwóch runnerów, limit oczekiwania i zwolnienie po celowej porażce zostały sprawdzone;5 testów głównej integracji PASS/514. Dane gry bez zmian. Nie potwierdzono przyczyny wcześniejszej porażki filtra. [Zakres](../testing/GPU_REGRESSION_SERIALIZATION.md). Cały plan otwarty.


### M3 — rzeczywisty Warsztat mechaniczny i trzy produkty,20.10.2026

Warsztat204 kosztuje autorskie2deski+2sztabki. Trzy receptury statyczne work10 tworzą oddzielne kuszę, zasobnik i czapkę; zestaw uruchamia trzy zlecenia. Brak domyślnej klasy i amunicji. Pełne346 kandydata i10 głównych PASS/518, eksport85;2long nieponowione. [Zakres](../economy/MACHINE_SHOP_PRODUCTION.md), [odbiór](../../output/resume-2026-10-20-reset15-machine-shop-acceptance.json). Cały plan otwarty.


### M4/M8 — normalny most linowy i dostępny zwarty katalog,20.10.2026

Most205 wymaga3desek+2lin oraz dwóch niezależnie opartych końców. Autorskie3×1×1 i podłoga0.15m. Natywna budowa nad pustką, pięć fizycznych składników, przejścia i odczyty w czterech obrotach oraz zawalenie i dokładny odzysk.20 spójnych profili kandydata i6 głównych PASS/522; naprawiono też rzeczywiste przycięcie kafelka w zwartym katalogu przy skali1.5, eksport86; nie deklaruje się pełnej349. [Zakres](../world/ROPE_BRIDGE_CONTENT.md), [odbiór](../../output/resume-2026-10-20-reset15-rope-bridge-acceptance.json). Cały plan otwarty.


### M5 — kilka osobno opłaconych pocisków,20.10.2026

Opcjonalny katalogv6 obsługuje do4 osobnych ID amunicji. Strzał zużywa jeden oryginalny przedmiot, zachowuje pozostałe i trwały sprzęt. PartialLoad, zwrot/śmierć, cztery realne strzały, widoczny licznik przy4skalach i pełny fizyczny odzysk/przezbrojenie PASS.21 spójnych profili kandydata+6 głównych/525, świeży eksport86. Domyślna zawartość i parametry referencji bez zmian; pełne352 nieponowione. [Zakres](../economy/AMMUNITION_CAPACITY.md), [odbiór](../../output/resume-2026-10-20-reset15-ammunition-capacity-acceptance.json). Cały plan otwarty.


### M0/M11 — globalny wynik regresji i zmiana źródeł,20.10.2026

Runner nie zwraca już sukcesu całego przebiegu przy source_changed=true. Globalne run_passed i kod2 odróżniają zmianę snapshotu od zaliczonych asercji; kod1 zachowuje porażkę zestawu. Odtworzony czerwony przypadek i trzy kontrolowane próby exit0/2/1, potem3 główne CPU/GPU PASS/525. Kod i dane gry bez zmian. [Zakres](../testing/REGRESSION_SOURCE_COHERENCE.md). Cały plan otwarty.


### M7 — koszt trasy liczony raz w jednej rezerwacji partii,21.10.2026

Kompletna partia ponownie wykorzystuje koszt drogi tego samego fizycznego przedmiotu tylko w obrębie bieżącej, synchronicznej próby. Następne wywołanie ponownie sprawdza drogi.20 profili kandydata+8 głównych PASS/525; świeży eksport86. [Zakres](../economy/WAREHOUSE_ROUTE_CACHE.md), [odbiór](../../output/resume-2026-10-21-reset16-route-cache-acceptance.json). Cały plan otwarty.


### M3 — Laboratorium i odrębny pomarańczowy kryształ,21.10.2026

Normalne Laboratorium206, naturalny pomarańczowy kryształ225 oraz osobno opłacone plecak226 i czepek227.30 spójnych profili kandydata+11 głównych PASS/530, eksport92. Brak normalnej klasy alchemika i działania materiałów wybuchowych. [Zakres](../economy/LABORATORY_PRODUCTION.md), [odbiór](../../output/resume-2026-10-21-reset16-laboratory-acceptance.json). Cały plan otwarty.


### M11 - nazwy i informacje o zapisach,21.10.2026

Własne nazwy trzech slotów i zweryfikowany podgląd pliku w menu/pauzie, bez zmiany bajtów zapisanej rozgrywki. Kontrole błędu preferencji, kopii i uszkodzenia oraz rzeczywiste kliknięcia/Escape przy4 skalach.10 profili kandydata+10 integracji PASS/532; eksport92. Miniatury i cały plan pozostają otwarte. [Zakres](../system/SAVE_SLOT_DETAILS.md), [odbiór](../../output/resume-2026-10-21-reset17-save-details-acceptance.json).


### M0 - rzeczywiste podparcie mostu w ogólnym teście budowania,21.10.2026

Poprawiono fixture o dwa rzeczywiste boczne przyczółki, zachowując481 dotychczasowych asercji i dodając8 kontroli podłoża. Sonda489 kontroli i3 główne zestawy PASS/532; kod gry bez zmian. Pełny starszy przebieg z pierwotną porażką pozostaje zachowany. [Zakres](../world/BUILDING_SUPPORT_FIXTURES.md), [odbiór](../../output/resume-2026-10-21-reset17-building-support-acceptance.json). Cały plan otwarty.


### M3 - rzeczywisty łańcuch surowców trzech stanowisk,21.10.2026

Dodano spójny fizyczny test Krosno–Piec–Laboratorium:130 surowców, bez gotowego szkła i tkaniny, opłacone trzy stacje, automatyczne zależności, częściowy odczyt ciepła i dwa końcowe produkty. Kod gry bez zmian. 2 profili kandydata+2 głównych PASS/534; eksport92. [Zakres](../economy/LABORATORY_RAW_CHAIN.md), [odbiór](../../output/resume-2026-10-21-reset17-raw-chain-acceptance.json). Cały plan pozostaje otwarty.


### M11 - miniatury świata w ręcznych zapisach,21.10.2026

Ręczny zapis z pauzy zapisuje opcjonalną miniaturę320×180 tej samej zamrożonej sceny, bez HUD i menu. Podgląd działa po zwolnieniu świata, w czterech skalach, z ochroną przed zmianą świata i bez zmiany starszego kontraktu zapisu. 13 profili kandydata+13 głównych PASS/537; eksport92. [Zakres](../system/SAVE_PREVIEWS.md), [odbiór](../../output/resume-2026-10-21-reset17-save-preview-acceptance.json). Cały plan pozostaje otwarty.


### M8 - dostępne menu i selektor ponad kartami zadań,21.10.2026

Menu główne, pauza i porażka dopasowują wysokość i przewijają dłuższą zawartość. Kółko i fokus odsłaniają końcowe działania. Otwarty selektor magazynu nie jest zasłaniany przez rozbudowane karty zbierania. 12 profili kandydata+12 głównych PASS/538; eksport92. [Zakres](../ui/RESPONSIVE_MENUS_AND_INSPECTORS.md), [odbiór](../../output/resume-2026-10-21-reset17-menu-scroll-acceptance.json). Cały plan pozostaje otwarty.


### M0 - rzeczywiste kontakty mostu w testach hologramu,21.10.2026

Poprawiono fixture bez zmiany780 dotychczasowych asercji; dodano8 kontroli rzeczywistych kontaktów. Sonda788 i2 główne zestawy PASS/538, kod gry bez zmian. [Zakres](../world/PREFAB_PREVIEW_SUPPORT_FIXTURES.md), [odbiór](../../output/resume-2026-10-21-reset17-prefab-preview-acceptance.json). Cały plan otwarty.


### M0 — przyszła wersja katalogu wyposażenia,22.10.2026

Wersja6 wyposażenia obsługuje opcjonalną opłaconą amunicję; fixture ról odrzuca teraz przyszłą wersję7. Wszystkie25 asercji zachowane,5 głównych zestawów ról/katalogu/amunicji PASS/538. Kod gry bez zmian. [Odbiór](../../output/resume-2026-10-22-reset18-worker-role-acceptance.json). Cały plan pozostaje otwarty.


### M0/M11 — wznowienie przerwanej regresji,22.10.2026

Dodano per-zestawowe, atomowe punkty kontrolne i kontrolę niezmienności źródeł/dowodów oraz blokadę duplikatów. Rzeczywiste zatrzymanie/wznowienie dwóch testów i sondy zmiany plików PASS. Pełne267CPU+96GPU uruchomione na spójnym538; brak deklaracji pełnego PASS. [Zakres](../testing/CHECKPOINTED_REGRESSION.md). Cały plan pozostaje otwarty.


### M0/M7 — wybór ziarna normalnej mapy,22.10.2026

Pole ziarna, czytelna walidacja, zapis/odczyt oraz odtworzenie terenu po prawdziwej porażce i restarcie.10 profili kandydata+10 głównych PASS/542. Generator i format zapisu bez zmian; pełna macierz538 trwa osobno. [Zakres](../world/WORLD_SEED_SELECTION.md), [odbiór](../../output/resume-2026-10-22-reset18-world-seed-acceptance.json). Cały plan otwarty.


### M11 — atomowe preferencje i widoczne wycofanie błędu,22.10.2026

Awaria zapisu preferencji zachowuje poprzedni cel, nazwę i odliczanie autozapisu; kontrolki wracają do utrwalonego stanu, komunikat jest widoczny i znika po udanej próbie.13 profili kandydata+13 głównych PASS/544 po jawnym zachowaniu ziarna542. [Zakres](../system/SAVE_PREFERENCE_TRANSACTIONS.md), [odbiór](../../output/resume-2026-10-22-reset18-preferences-acceptance.json). Pełny plan otwarty.


### M11 — rzeczywisty eksport Windows bez edytora,22.10.2026

Lokalnyexe/PCK/ZIP z544 zaakceptowanych źródeł, audyt320 wpisów pakietu i20CPU+22GPU kontroli rzeczywistego release. Instrumentacja pozostaje w oddzielnym pakiecie; zwykłe menu zapisano w12 klatkach. Dane użytkownika i instalacja silnika zachowane; drugi/czysty komputer i pełny plan otwarte. [Zakres i budowanie](WINDOWS_RELEASE_EXPORT.md), [odbiór](../../output/resume-2026-10-22-reset18-windows-release-acceptance.json).


### M11 —pełna spójna regresja538,22.10.2026

Ukończono267CPU+96GPU:363PASS/0FAIL/source_changed=false. Zweryfikowano hashe1288 plików dowodowych. Trzy komunikaty silnika pochodzą wyłącznie z jawnych testów błędnego JSON, zduplikowanego ID42 i uszkodzonego CFG; sprawdzono stosy oraz asercje zachowania danych. Brak SCRIPT ERROR. To odbiór zamrożonej bazy538; późniejsze ziarno542 i preferencje544 mają własne testy celowane, nie przypisano im tej pełnej macierzy. Dwa długie benchmarki i cały plan pozostają otwarte. [Odbiór](../../output/resume-2026-10-22-reset18-coherent538-full-acceptance.json).


### M7 —odczytowa walidacja naturalnych startów,22.10.2026

Walidator550:20 naturalnych ziaren,80 fizycznych wyjść z poprawnych spawnów i jawne dojście do pierwszych zasobów.18 map ma odsłonięty kamień; dwa zgłaszają plan trzech wykopów, wykonany natywnie przez zwykłego cywila bez dodawania materiałów. Po7 profili kandydata i głównej integracji PASS. Generator zachowany dokładnie; pełne gospodarki/archipelagi/plan otwarte. [Zakres](../testing/MAP_START_VALIDATION.md), [odbiór](../../output/resume-2026-10-22-reset18-map-start-validator-acceptance.json).


### M2/M3 - osiągalne luźne składniki przed rezerwacją,23.10.2026

Naprawiono rzeczywistą blokadę Cieśli na naturalnym ziarnie2: cywil pomija niedostępną najbliższą kłodę i rezerwuje osiągalny, odrębny przedmiot według własnych reguł podnoszenia.15 kontroli jednostkowych oraz12CPU+2GPU kandydata i te same14 głównych PASS/553.20 pełnych gospodarek nadal otwarte: zachowano porażki424242/12345 i ich różne przyczyny. [Zakres](../economy/LOOSE_RESOURCE_ACCESS.md), [odbiór](../../output/resume-2026-10-23-reset19-loose-resource-acceptance.json). Cały plan otwarty.


<!-- reset20-pickup-routes:begin -->

### M2/M3 — drożne trasy odbioru i 20 naturalnych gospodarek, 23.10.2026

Przed rezerwacją luźnego składnika i podczas faktycznego odbioru cywil sprawdza wolne miejsce podnoszenia oraz trasę omijającą bieżące pozycje i rozpoczęte kroki innych cywilów. Test17 kontroli odtworzył dwie czerwone blokady i zaliczył wszystkie po poprawce. Kandydat555:21CPU+6GPU oraz20 rzeczywistych gospodarek/697 kontroli PASS; ten sam kod w głównym projekcie:6CPU+3GPU PASS. Zwykłe Chop/Mine/Blueprint/Craft, prędkość1.5 i czas1, bez dodawania materiałów. Trwały Stop pozostaje rozkazem gracza; test zwalnia go zwykłym Do pracy. [Zakres](../economy/LOOSE_RESOURCE_ACCESS.md), [odbiór](../../output/resume-2026-10-23-reset19-idle-pickup-stand-acceptance.json).

<!-- reset20-pickup-routes:end -->


<!-- reset20-full553:begin -->

### M0/M11 — pełna regresja zamrożonego553, 23.10.2026

273CPU+101GPU:374PASS/0FAIL, source_changed=false. Ponownie sprawdzono553 źródła i960 hashów dowodów w374 częściach. Trzy komunikaty silnika odpowiadają wyłącznie celowym próbom uszkodzonego JSON/CFG i duplikatu ID42; stosy i asercje zachowania danych sprawdzone, brak SCRIPT ERROR. Wynik dotyczy553; późniejszym555/561 nie przypisuje się tej macierzy. [Odbiór](../../output/resume-2026-10-23-reset20-coherent553-full-acceptance.json).

<!-- reset20-full553:end -->


<!-- reset20-map-layouts:begin -->

### M7 — wybierany archipelag pięciu wysp, 23.10.2026

Menu oferuje dotychczasową Jedną wyspę oraz autorski Archipelag -5 wysp. Wybrany profil przechodzi przez generowanie, zweryfikowane szczegóły zapisu, Load i rzeczywisty restart. Starszy zapis bez profilu zachowuje domyślną pojedynczą wyspę.20 dawnych ziaren daje dokładnie te same sygnatury terenu/zasobów/bazy; nowy profil ma20 podpór i pięć oddzielnych mas. Kandydat561:11CPU+6GPU,20 naturalnych startów/80 rzeczywistych ruchów oraz dwie opłacone gospodarki archipelagu PASS. Główna integracja4CPU+4GPU PASS. [Zakres](../world/MAP_LAYOUTS.md), [odbiór](../../output/resume-2026-10-23-reset19-archipelago-acceptance.json). Kilka osad, biomy, pełne partie i cały M7 pozostają otwarte.

<!-- reset20-map-layouts:end -->


<!-- reset21-siege:begin -->

### M7/M2 — mapa przesmyku i wolne miejsce dostawy, 23.10.2026

Trzeci autorski profil `siege.v1` udostępnia dwie wyżyny połączone wąskim przesmykiem, osadę na zachodzie i zwykłe podejście przeciwnika ze wschodu. Wybór, zapis/odczyt i restart zachowują profil.20 naturalnych startów i80 ruchów Jolt przy prędkości1.5/czasie1 PASS;20 rzeczywistych ścieżek przeciwnika przekracza przesmyk. Dwie opłacone pierwsze gospodarki oblężeniowe PASS. Osiem pełnych generacji dwóch wcześniejszych profili zachowało dokładne sygnatury.

Dostawca przed zabraniem składnika preferuje osiągalne, wolne stanowisko pracy; dotychczasowe ustępowanie pozostaje rozwiązaniem zapasowym. Test25 kontroli odtwarza dwie czerwone blokady. Kandydat566:15CPU+6GPU i20 gospodarek pojedynczej wyspy/697 kontroli PASS; integracja główna6CPU+3GPU PASS. Zachowano formatowanie JSON użytkownika przy identycznych danych. [Odbiór](../../output/resume-2026-10-23-reset20-siege-layout-acceptance.json). Pełne20 gospodarek archipelagu nadal otwarte; nie jest to dowód wygranej Invasion ani balansu. Biomy, kilka osad i cały plan pozostają otwarte.

<!-- reset21-siege:end -->


<!-- reset21-status:begin -->

### M8 — zwijane informacje z widocznymi licznikami, 23.10.2026

Normalna rozgrywka domyślnie pokazuje krótszy panel informacji. Przycisk Rozwiń informacje odsłania pełne wskazówki; Zwiń informacje przywraca skrót. Liczniki materiałów, zdrowie kryształu, przeciwnicy i faza pozostają widoczne przy szerokim widoku. Wąski ekran zachowuje podpowiedzi i dotychczasowe dopasowanie. Kliknięcia panelu nie przechodzą do świata.

Kandydat2CPU+8GPU, ręczny przegląd natywnego obrazu oraz integracja główna2CPU+2GPU PASS/566. Rzeczywiste gesty sprawdzono przy czterech skalach UI. [Odbiór](../../output/resume-2026-10-23-reset20-status-panel-acceptance.json). Pełna wcześniejsza macierz374 dotyczy553; nowa macierz386 działa na zamrożonym566 przed tą zmianą UI i ma odrębny zakres.

<!-- reset21-status:end -->


<!-- reset21-release566:begin -->

### M11 — lokalny Windows z trzema mapami i zwijanym panelem, 23.10.2026

Gotowy release566 zawiera Jedną wyspę, Archipelag i Przesmyk oraz zwijany panel informacji. Rzeczywisty exe/PCK zaliczył41 kontroli CPU i45 GPU, w tym generowanie trzech profili, zapis/odczyt oraz restart. Audyt324 wpisów zwykłego PCK wykluczył instrumentację testową. Dwanaście klatek zwykłego uruchomienia zapisano niezależnie; końcowy obraz menu sprawdzono wizualnie.

[Uruchamialny Windows](../../output/builds/windows/reset20-windows566-v1/game/Blockhold.exe), [ZIP](../../output/builds/windows/reset20-windows566-v1/reset20-windows566-v1.zip), [odbiór](../../output/resume-2026-10-23-reset20-windows566-release-acceptance.json). Poprawka walidatora wykopu568 pozostaje osobnym kandydatem i nie należy do tego wydania. Test drugiego komputera, pełne partie i cały plan pozostają otwarte.

<!-- reset21-release566:end -->


<!-- reset21-excavation-return:begin -->

### M7/M11 — powrót z wykopu i40 pierwszych gospodarek, 23.10.2026

Odczytowy plan pierwszego wydobycia kamienia wymaga drogi z sąsiedniego stanowiska do wszystkich cywilów po usunięciu dwóch podpór gleby. Na77777 poprzedni plan usuwał jedyny most do osady. Cztery czerwone drogi odtworzono, a wszystkie10 kontroli przeszło po poprawce. Generator, zasoby, prędkość i zwykłe rozkazy pozostały bez zmian.

Kandydat568:8CPU+3GPU oraz20 pojedynczych wysp i20 archipelagów PASS. Główna integracja3CPU+2GPU PASS. To same pierwsze Cieśle i partie dwóch desek, a nie pełne zwycięstwa Invasion. [Odbiór](../../output/resume-2026-10-23-reset21-excavation-return-acceptance.json). [Pomiary42 gospodarek](../economy/NATURAL_START_ECONOMY.md) dodają dwie próby przesmyku na dokładnie tych samych568 źródłach; mediana czasu sesji:39.02s pojedyncza wyspa,37.95s archipelag,36.13s przesmyk przy zaledwie2 próbach. Walidator udostępnia dowód narzędziom; nie odrzuca ani nie przerabia mapy gracza.

<!-- reset21-excavation-return:end -->


<!-- reset21-anvil-conservation:begin -->

### M0 — rzeczywisty bilans rudy w transporcie, 23.10.2026

Natywna kontrola Kowadła widziała59 rud na paletach, podczas gdy oryginalną sześćdziesiątą niósł cywil do automatycznie zleconego miecza. Odtworzono parę udanej i nieudanej próby na tym samym zamrożonym566; utraty materiału nie było. Test liczy teraz oryginalne niezużyte ID w magazynie, ładunkach i dostarczonych składnikach, pomijając tokeny rezerwacji oraz zużyty wkład. Dokładne wymaganie60 rud/12 paliw i końcowe zużycie91 surowców zachowano.

Rzeczywisty zapis porażki:5 kontroli PASS, kandydat3CPU+1GPU i główna integracja1CPU+1GPU PASS/568. Kod gry bez zmian. [Odbiór](../../output/resume-2026-10-23-reset21-anvil-conservation-acceptance.json), [klasyfikacja i obie próby](../../output/reset21-anvil-transport-classification.json). Starsza niepełna macierz566 zachowuje108CPU PASS i32GPU, w tym tę jedną porażkę fixture; nie otrzymała pełnego PASS.

<!-- reset21-anvil-conservation:end -->


<!-- reset21-version570:begin -->

### M11 — widoczna wersja0.1.0-dev i opis zmian w pakiecie, 23.10.2026

Menu czyta numer rozwojowy z metadanych projektu. Nazwa aplikacji i katalog danych użytkownika pozostały takie same. Kandydat570:4CPU+4GPU, przegląd obrazu i integracja2CPU+2GPU PASS. Rzeczywisty Windows exe/PCK zaliczył42CPU+46GPU; zwykły pakiet324 wpisów nie zawiera instrumentacji, a12 klatek zwykłego uruchomienia potwierdza widoczny numer wersji. ZIP zawiera zweryfikowany opis zmian. Numer aplikacji jest oddzielny od wersji Godota i referencji Castle Story; zasoby PE pozostają oryginalnym szablonem eksportu.

[Uruchom Windows](../../output/builds/windows/reset21-windows570-v1/game/Blockhold.exe), [ZIP0.1.0-dev](../../output/builds/windows/reset21-windows570-v1/reset21-windows570-v1.zip), [opis zmian](CHANGELOG.md), [odbiór](../../output/resume-2026-10-23-reset21-windows570-release-acceptance.json). Pełna macierz389 standardowych zestawów działa osobno na zamrożonym570; nie ma jeszcze pełnego wyniku. Test drugiego komputera i cały plan pozostają otwarte.

<!-- reset21-version570:end -->


<!-- reset21-natural-defender:begin -->

### M11 — pierwszy obrońca z naturalnych surowców, 23.10.2026

Wybrana naturalna mapa siege.v1/12345 ukończyła100 kontroli przy prędkości1.5 i czasie1: drewno i kamień, opłacony Cieśla, dodatkowy kamień i ruda, Kuźnia, stojak, dwie opłacone palety z filtrami, rzeczywisty transport i produkcja miecza. Zwykły rozkaz przezbrojenia przekazał pierwotnemu cywilowi dokładnie opłacony mieczID249. Cztery postacie zachowały100HP; końcowy zapis ma jednego rycerza i trzech cywilów oraz jedną pozostałą kłodę. Komunikat NO_WAREHOUSE został sprawdzony przed legalnym rozwiązaniem blokady przez budowę magazynów.

Pierwsze deski po48.62s, pierwszy rycerz po342.52s czasu sesji w tej jednej próbie Sandbox. To nie pomiar Castle Story, gracza ani gwarancja balansu Invasion. [Odbiór dokładnego568](../../output/resume-2026-10-23-reset21-natural-defender-playtest-acceptance.json), [końcowy bilans i obraz](../../output/reset21-natural-defender-final-ledger-proof.json), [natywny obraz](../../output/reset21-natural-first-defender.png). Osobny pełny playtest Invasion zakończył się naturalną porażką strategii jednego rycerza; opisano go poniżej.

<!-- reset21-natural-defender:end -->


<!-- reset21-natural-invasion:begin -->

### M11 — rzeczywisty wynik naturalnej Invasion, 23.10.2026

Prywatny playtest572 z niezmienionym kodem gry570 wykonał zwykłe wydobycie, produkcję, transport, przezbrojenie i obronę jednym opłaconym rycerzem. Reguły pozostały domyślne:300s przygotowania,60s przerw i fale2/4/6; czas1, prędkość cywili1.5. Pierwszy rycerz powstał po327s sesji. Ta strategia przegrała pierwszą falę po397.18s: pojawiło się2 wrogów,1 pokonano, kryształ stracił100HP.

108 kontroli PASS obejmuje rzeczywisty ekran wyniku, walidację i odczyt końcowego stanu z opłaconym wyposażeniem oraz prawdziwymi pokwitowaniami fal. To udana kontrola przepływu gry zakończonej porażką, a nie zwycięstwo lub ogólny werdykt balansu. [Dane i odbiór playtestu](../../output/resume-2026-10-23-reset21-natural-invasion-playtest-acceptance.json). Pierwszą nieudaną wersję kontroli zegara zachowano; poprawiona sprawdza sumę upływu i pozostałego czasu, bez wymuszania zatrzymania normalnych klatek. Osobna próba większej obrony trzema opłaconymi mieczami pozostaje w toku. Testy572/573 są prywatne; główny projekt i wydanie pozostają570.

<!-- reset21-natural-invasion:end -->

<!-- reset22-guide-and-native-save-start -->
### M0/M8 — przewijanie zapisów i zmierzona ścieżka pierwszego miecza (23.10.2026)

Skorygowano dwa testy zapisów do rzeczywistego obszaru logicznego oraz przewijanego menu. Zachowano prawdziwe kliknięcia, Escape, zmianę nazwy i niezmienione bajty zapisów; 8 GPU kandydata (w tym pięć podklas) i 2 GPU głównego projektu przeszły. Historyczny pełny przebieg570 pozostaje 282 CPU PASS oraz105/107 GPU PASS; nie przepisano go na zielony wynik.

Poradnik pokazuje opłaconą ścieżkę dwóch kłód i dwóch magazynów: cztery deski finansują stojak, magazyn rudy, magazyn desek i miecz. Wyjaśnia faktyczną dostawę składników do magazynów i wydanie obrony przed kolejną rozbudową. Test długiego kroku ujawnił natywny crash pętli układu. Zachowano powtórzenia i odrzuconą próbę zmiany wysokości; sygnał minimum poradnika planuje teraz co najwyżej jedno dodatkowe przeliczenie na najbliższą klatkę. Te same99 natywnych sprawdzeń przeszły, podobnie70 sprawdzeń mapy, 2 CPU kandydata i2 CPU/2 GPU głównego projektu. Natywny obraz kroku magazynów obejrzano.

Odbiory: `output/resume-2026-10-23-reset22-save-scroll-acceptance.json` i `output/resume-2026-10-23-reset22-defender-guide-acceptance.json`. Pełna regresja finalnych źródeł i nowy eksport mają osobne raporty. [Próby obrony](../testing/NATURAL_DEFENSE_PLAYTESTS.md) dokumentują rzeczywiste porażki; żadna nie jest deklaracją wygranej ani ukończenia całego planu.
<!-- reset22-guide-and-native-save-end -->

<!-- reset22-local-ci-start -->
### M11 — lokalne polecenie CI CPU i ręczny workflow (23.10.2026)

`tools/run_fast_ci.ps1` wykonał 8 rzeczywistych testów CPU z niezmienionymi źródłami 570. Niezgodna wersja silnika kończy się niezerowym kodem przed startem testów; po celowym wyjątku przywrócono APPDATA/LOCALAPPDATA. Każdy przebieg ma osobny raport i profil. PowerShell przeszedł parsowanie AST. Odbiór: `output/resume-2026-10-23-reset22-fast-ci-local-acceptance.json`.

Przygotowano ręczny workflow GitHub dla osobnego runnera Windows/X64 z etykietą `blockhold`. Nie wysłano zmian ani nie uruchomiono zdalnego joba; konfiguracja runnera i pierwsze zdalne wykonanie pozostają otwarte. [Instrukcja i ograniczenia](../testing/CI_FAST.md). To skupiony zestaw 8 CPU, niezależny od pełnej macierzy 389 i naturalnych partii.
<!-- reset22-local-ci-end -->


## Odbiór22: zasoby przy budowie i wczytywaniu (23.10.2026)

Potwierdzono utratę zdobytej kłody221: po wczytaniu była wewnątrz stolarni i spadała do KillZ. Budowa planuje teraz podparte pozycje drobnych luźnych zasobów przed pobraniem kosztu; wczytywanie przenosi głęboko osadzone rekordy na kopii danych. Zachowano ID, materiały i format zapisu. Brak bezpiecznego miejsca blokuje nową budowę przed zapłatą; nie każdy nieprawidłowy dawny zapis jest naprawialny.

Poprawny test z dodatnimi ID: przed zmianą8 kontroli/1FAIL, po zmianie25PASS; GPU26PASS. Kandydat:8CPU+3GPU, main:3CPU+2GPU PASS. [Odbiór573](../../output/resume-2026-10-23-reset22-construction-resource-acceptance.json). Rzeczywisty zapis partii po poprawce dostarczył dwie deski; przypisanie konwersji do jedynej kłody jest wnioskowaniem z obserwacji i receptury. Próba trzech rycerzy nadal kończy się porażką. [Dowód i ograniczenia](../../output/reset22-paid-defender-clearance-replay-proof.json).

[Lokalny pakiet Windows573](../../output/resume-2026-10-23-reset22-windows573-release-acceptance.json):42CPU/46GPU PASS,12 klatek normalnego startu. Pełna regresja391 dla573 jest przygotowana, bez deklaracji PASS. Starsza pełna389 dotyczy zamrożonych570. Cały plan pozostaje otwarty; [punkt wznowienia](../../output/reset22-final-resume-guide.md).


<!-- reset23-occupied-defense:begin -->
### M2/M5 — obrona przy chwilowo zajętym punkcie (23.10.2026)

Rzeczywisty playtest ujawnił, że drugi opłacony rycerz czekał na zajęty punkt obrony i przyjmował ciosy bez walki. Kontrolowany test z dodatnim ID miecza potwierdził przyczynę:14 kontroli/1FAIL, wróg80→80HP. Obrona wybiera teraz widocznego, osiągalnego przeciwnika we własnej dotychczasowej strefie także przed dotarciem do punktu, po bezpiecznym domknięciu kroku. Zachowuje cel obrony, preferencję automatycznych celów i miecz; po zwolnieniu miejsca wraca do tego samego punktu.

Kandydat575:1CPU skupiony,7CPU powiązanych i3GPU PASS; główna integracja4CPU/2GPU PASS. Ten sam fixture uzyskał20CPU/21GPU PASS, wróg80→55HP, a natywny obraz obejrzano. [Odbiór575](../../output/resume-2026-10-23-reset23-defend-occupied-acceptance.json). Katalog odczytano ponownie:92 rekordy bez zmiany faktów, aktualne30 hashy wejściowych.

W próbie na identycznym zdobytym zapisie i strategii pierwsza fala została rzeczywiście odparta, lecz druga zakończyła partię porażką po542.58s. Kontrakt trzech obrońców pozostał niezaliczony; niezależne przebiegi fizyki nie są izolowanym pomiarem wpływu poprawki na czas. [Wynik i ograniczenia](../../output/reset23-paid-guardfix-replay-result.json). Prywatna próba600s przygotowania także przegrała; jej parametr przekraczał limit starego pola zapisu. Nie przeniesiono jej do gry; domyślne przygotowanie nadal300s.

Szybkie CI rozszerzono8→9 o tę fizyczną regresję: wszystkie9 testów na575 PASS, PowerShell AST bez błędów, bez zmiany źródeł podczas przebiegu. [Odbiór lokalnego CI9](../../output/resume-2026-10-23-reset23-fast-ci9-acceptance.json). Pełna regresja391 dotyczy nadal zamrożonych573 i ma osobny wynik; cały plan pozostaje otwarty.
<!-- reset23-occupied-defense:end -->


<!-- reset23-minimum-defender:begin -->
### M1/M7/M8/M11 — minimalna naturalna gospodarka i poradnik, 23.10.2026

Na naturalnej mapie siege.v1/12345 puste stojaki tworzą zwykłe zapotrzebowanie na miecz i jego składniki. Nowy długi test przechodzi od czterech oryginalnych cywilów i pustego terenu do opłaconych warsztatów, stojaka, dwóch filtrowanych palet i rycerza. Automatyczna produkcja zużywa dwie z trzech kłód drzewa; jedna zachowuje oryginalne ID. Odczyt zachowuje cztery ID postaci i dokładny opłacony miecz. Czas1, prędkość1.5, bez przyznawania sprzętu lub edycji terenu poza normalnym wydobyciem.

Główne579 zaliczyło5CPU/3GPU, w tym112 kontroli naturalnego CPU i121 GPU. Pierwszy rycerz powstał po238.23s CPU i280.07s GPU czasu sesji w tych dwóch próbach Sandbox; to próbki jednej mapy i strategii, bez gwarancji czasu dla wszystkich map lub graczy. Natywny kadr45°/−65° pokazuje całego rycerza z wyposażeniem, osadę i liczniki3 cywilów/1 wojskowego po rzeczywistym Save/Load. [Odbiór źródeł579](../../output/resume-2026-10-23-reset23-minimum-defender-acceptance.json), [osobny przegląd końcowego obrazu](../../output/reset23-minimum-defender-main-visual-review.json).

Poradnik wyjaśnia, że pusty stojak automatycznie zamówi miecz; ręczne Zleć produkcję dodaje osobną partię. Nowe ślady, migawki i obrazy mają osobne nazwy dla CPU i GPU. Test CPU `natural_first_defender_test.gd` jest piątym długim zestawem; natywny wariant znajduje się w grupie GPU. Bieżąca standardowa macierz to285CPU+110GPU=395, a pięć długich CPU pozostaje osobno. Pełne395 są przygotowane i czekają na zakończenie zamrożonej391 dla573; nie deklarujemy jeszcze ich PASS. Nieuruchomioną kolejkę historycznych575 zastąpiono aktualnymi579, zachowując jej snapshot i pojedynczy test kontrolera.

Poprawka budżetu obrony usuwała podwójne odliczanie po dotarciu do punktu: kontrolowany test240 ticków/4 sekund fizyki zmienił10 skanów na7 przy budżecie najwyżej9, z tym samym celem i opłaconym mieczem. Skupiony test, pięć powiązanych CPU i natywny test kandydata przeszły; główne5CPU/3GPU obejmują tę regresję. To liczba wywołań AI, bez pomiaru FPS.

Osobna świeża Invasion na domyślnych300s/60s i falach2/4/6 utworzyła pierwszego rycerza po275.62s, a trzy żywe opłacone zestawy po479.02s; zwykła grupowa obrona przydzieliła różne miejsca. Pierwszą falę odparto, drugą przegrano po550.72s, pokonując4 z6 wydanych wrogów.146 kontroli/1FAIL to niezaliczony warunek zwycięstwa, bez błędów GDScript; dane i poprawny odczyt końcowej porażki zachowano. [Wynik z ograniczeniami](../../output/reset23-natural-minimum-invasion-v2-result.json). M1 i cały plan pozostają otwarte; następną strategią może być wcześniejsze wydobycie dodatkowej rudy równolegle z budową. Starsze ręczne warianty z dublowanymi partiami i przestojem drugiego składnika zachowano w `output/reset23-natural-manual-and-demand-history.zip`; nie zostały przepisane na zielone wyniki.

[Rzeczywisty Windows579](../../output/resume-2026-10-23-reset23-windows579-release-acceptance.json) zaliczył42CPU/46GPU i12 klatek normalnego startu. To lokalny pakiet, bez publikacji i testu na drugim komputerze. Katalog odczytano ponownie:30 hashy wejściowych i92 rekordy z niezmienionymi faktami referencji.
<!-- reset23-minimum-defender:end -->


<!-- reset24-escrow-lifetime:begin -->
### M3/M11 — materiały w toku przy zamykaniu sceny, 24.10.2026

Potwierdzono błąd silnika przy wyjściu z całej sceny: korzeń gruzu opuszcza drzewo przed pracownikiem, chociaż świat nadal zgłasza obecność. Zwolnienie jego zadania próbowało wtedy odtworzyć opłacony składnik w odłączonej puli. Wyjście pracownika zachowuje teraz pokwitowanie, gdy korzeń gruzu już odłączono; usunięcie pojedynczego pracownika z żywego świata nadal oddaje dokładnie oryginalny surowiec. Zachowana scena po ponownym dołączeniu zachowuje pokwitowanie i może bezpiecznie oddać materiał raz.

Ten sam kontrolowany test: przed poprawką30 kontroli/2FAIL z rzeczywistym `get_global_transform`; po poprawce30CPU/31GPU bez błędów. Kandydat581:1 skupiony+7 powiązanych CPU/2GPU PASS; główna integracja3CPU/2GPU PASS. Odczyt i zwroty zachowują dodatnie ID i nie poszerzają formatu zapisu. [Odbiór581](../../output/resume-2026-10-24-reset24-escrow-exit-acceptance.json), [osobny przegląd rzeczywistego kadru GPU](../../output/reset24-escrow-main-visual-review.json). Katalog:30 hashy/92 niezmienione rekordy faktów. To poprawka cyklu życia, bez twierdzenia o rozwiązaniu dawnego przestoju transportu.

Historyczna pełna regresja573 zakończyła391/391 PASS: [odbiór](../../output/resume-2026-10-23-reset22-coherent573-full-acceptance.json). Zamrożona579 ma oddzielną trwającą macierz395; nie jest pełnym wynikiem dla581. Cały plan pozostaje otwarty.
<!-- reset24-escrow-lifetime:end -->


<!-- reset24-fetch-and-preparation:begin -->
### M3/M11 — zmiana miejsca odbioru drugiego składnika, 24.10.2026

Potwierdzono niezależny przypadek: po rezerwacji dwóch składników wolne miejsce odbioru deski zajmuje inny cywil z jawnym rozkazem Stop, chociaż przy tej samej palecie pozostaje inne wolne dojście. Pracownik ponawiał dojście do dawnego pola. Przy dotychczasowym rytmie ponawiania co0.5s sprawdza teraz inny punkt odbioru tego samego zarezerwowanego składnika, zachowując właściciela zadania i dostarczoną rudę. Nie przerywa rozkazu Stop drugiej postaci.

Kontrolowane ID rudy7/deski8: przed zmianą15 kontroli/1FAIL; po19CPU/20GPU PASS. Kandydat583:1 skupiony+8 powiązanych CPU/3GPU; main3CPU/2GPU PASS. Zapis zachowuje każde ID raz i bajty wejścia. [Odbiór583](../../output/resume-2026-10-24-reset24-fetch-access-acceptance.json), [osobny przegląd natywnego kadru](../../output/reset24-fetch-main-visual-review.json). To własny dowiedziony kontrakt, bez twierdzenia, że ustalono przyczynę wcześniejszego naturalnego przestoju V4.

### M1/M11 — zapis czasu przygotowania względem autorskiej reguły

Próba prywatnego600s ujawniła niezgodność stałego limitu starego timera zapisu. Sesja falowa celowo odwzorowuje pozostały czas dyrektora w starym polu spawnera. Walidacja używa teraz większej z wartości300 i zaufanej reguły przygotowania wyłącznie po wcześniejszym potwierdzeniu poprawnej sesji falowej. Format bez fal i stary format wersji1 nadal mają limit300; zgodność obu zegarów, skończone wartości i pozostałe warunki nadal są wymagane.

Ta sama prywatna próba600:6 kontroli/1FAIL przed,11PASS po; domyślne300 także11PASS. Pięć powiązanych CPU, główne3CPU/1GPU i rzeczywisty odczyt zasobów PASS. [Odbiór584](../../output/resume-2026-10-24-reset24-preparation-bound-acceptance.json), [przegląd własnego kadru GPU](../../output/reset24-bound-main-visual-review.json). Domyślne300s, przerwy60s, fale2/4/6 i format zapisów pozostają takie same. Prywatne próby balansu600 mają odrębny zakres; nie uznano ich za ukończoną M1.
<!-- reset24-fetch-and-preparation:end -->


<!-- reset24-combat-contact-current:begin -->

### Okno24 — walka grupowa, poradnik i bieżąca regresja588, 24.10.2026

Wybór podejścia wręcz respektuje zajęte miejsca i zapowiedziane cele ruchu sojuszników. Kontrolowana próba z trzema normalnie przezbrojonymi rycerzami wykazała wspólny cel przed poprawką i trzy różne cele po niej. Mocniejszy osobny test588 potwierdza jednoczesny rzeczywisty kontakt trzech kapsuł Jolt, zadawanie obrażeń i zachowanie dokładnych ID mieczy po Save/Load:35 kontroli CPU i37 GPU. Negatywna kontrola na wcześniejszym module wyboru celu ma2 błędy. Dummy1000HP należy wyłącznie do testu; parametry wrogów produkcyjnych pozostały niezmienione. [Odbiór588](../../output/resume-2026-10-24-reset24-group-contact-acceptance.json).

Poradnik prowadzi przez jedną ręczną partię desek i późniejsze automatyczne zapotrzebowanie stojaka. Poprawiono wyłącznie kamery scen weryfikacyjnych, uwzględniając przesunięcie świata; obejrzano cztery natywne obrazy, a końcowy obraz588 pokazuje wszystkie trzy jednostki ponad HUD. Kandydat poradnika2CPU+4GPU i integracja2CPU+4GPU PASS; [odbiór](../../output/resume-2026-10-24-reset24-automatic-guide-acceptance.json). Dawny pusty kadr został jawnie odrzucony, nie stanowi dowodu wizualnego.

Lokalny wrapper CI10 na dokładnych588 źródłach zaliczył10/10 bez zmiany źródeł; [raport](../../output/resume-2026-10-24-reset24-ci10-current588-acceptance.json). Pełna wcześniejsza macierz573 zakończyła283CPU+108GPU PASS. Zamrożona579 nadal działa osobno; bieżące588 ma przygotowane290CPU+114GPU (404 standardowe zestawy), bez deklarowania wyniku przed zakończeniem. Pięć długich zestawów jest osobną grupą. M1, naturalne zwycięstwo, test drugiego komputera i cały plan pozostają otwarte.

<!-- reset24-combat-contact-current:end -->


<!-- reset25-hold-accepted:begin -->

### M2/M5/M8 — autorska postawa Trzymaj pozycję, 24.10.2026

Wybrani wojskowi kończą rozpoczęty bezpieczny krok, potem walczą wyłącznie w obecnym zasięgu, bez planowania pościgu. Dotychczasowe Stop i Broń punktu zachowują swoje działanie. Postawa ma wersjonowane polecenie27/opcode42, trwały zamiarHOLD6, kontrolę własności i ról oraz odczyt dokładnego wyposażenia. Opcjonalny łucznik używa jednej dostarczonej fizycznej strzały i nie uzupełnia jej przy odczycie. Parametry obrażeń, zasięgów, produkcji i domyślne300/60/2,4,6 pozostały bez zmian.

Kandydat592:25 kontroli prawdziwego miecza/ruchu/Load,19 kontroli łuku i42 kontrole GPU z faktycznie zastosowanymi skalami0.75/1/1.25/1.5 oraz rzeczywistymi kliknięciami. Główna integracja6CPU+2GPU PASS bez zmiany źródeł; końcowy obraz UI identyczny bajtowo z obejrzanym kandydatem. Panel zachowuje pięć dawnych działań obok nowego w dwóch liniach. Powiązana gałąź591 ma dodatkowe14CPU/4UI PASS oraz zachowaną pierwotną porażkę helpera kliknięć; nie jest deklarowana pełną regresją592. [Zakres i ograniczenia](../ai/HOLD_POSITION.md), [odbiór](../../output/resume-2026-10-24-reset25-hold-position-acceptance.json).

Pełne395 dla579 zamknięto285CPU+110GPU PASS. Zamrożone588 nadal wykonuje osobną404 i trzy długie próby naturalne; wyników nie przypisuje się592. Postawa jest autorskim rozwiązaniem Blockhold, bez deklaracji zmierzonej zgodności nazwy/zachowania referencji. Naturalne zwycięstwo, cały M1 i cały plan pozostają otwarte.

<!-- reset25-hold-accepted:end -->


<!-- reset25-long588-and-cold-import:begin -->

### M7/M11 — długie naturalne próby588 i zimny eksport592

Na dokładnym zamrożonym588 zakończono trzy długie zestawy:20 pierwszych gospodarek pojedynczej wyspy,20 archipelagu i pierwszy opłacony obrońca, wszystkie PASS bez zmiany źródeł. [Odbiór](../../output/resume-2026-10-24-reset25-frozen588-natural-long-acceptance.json). To zakres CPU588, osobny od pełnej404, późniejszej postawy592 i zwycięstwa Invasion.

Eksport592 z czystego drzewa ujawnił bootstrap importu muzyki. Zachowano nieudany V1; builder rozpoznaje wyłącznie dokładną sygnaturę WAV/autoload, sprawdza wygenerowane remapy i wymaga czystego ponownego importu. Rzeczywisty błędny autoload jest nadal odrzucany bez ponawiania. V2 rzeczywiście zaliczył42CPU+46GPU i12 klatek zwykłego startu, bez zmian runtime między V1/V2. [Odbiór naprawy](../../output/resume-2026-10-24-reset25-cold-import-acceptance.json). Benchmarki wydajności i drugi komputer pozostają osobnym zakresem; cały plan otwarty.

<!-- reset25-long588-and-cold-import:end -->


Postęp prywatnego eksperymentu okna25: opcjonalny autorski Trening900/90/1,2,3 osiągnął naturalne zwycięstwo świeżego prototypu179/179. Właściwy zarejestrowany profil595 jest kandydatem i wymaga końcowych partii CPU/GPU; główny Standard592 pozostaje300/60/2,4,6. Szczegóły i ograniczenia w TRAINING_PROFILE.md oraz output/reset25-training-wip-checkpoint.json. Nie zamyka M1.


Aktualizacja po refaktoryzacji katalogów: opcjonalny Trening wdrożono do bieżących skryptów i WorldSaveSerializer. Na najnowsze polecenie użytkownika prace są kontynuowane bez uruchamiania testów. Bieżąca integracja nie ma odbioru CPU/GPU; poprzednich wyników592 ani kandydatów nie należy przypisywać aktualnemu kodowi. Zakres i kopia bezpieczeństwa: output/training-current-integration-no-tests.json. M1 i cały plan pozostają otwarte.


Bieżące wdrażanie CPU: przywrócono rozkaz Hold i zegar ponownego strzału po refaktoryzacji, zintegrowano Trening oraz poprawiono rozpoznawanie Hold w poradniku. CI15 na600 V1:15/15 PASS. Pełna regresja ujawniła pominięty proces termiczny; poprawkę600 V2 wdrożono po131+92+107 kontrolach CPU kowadła, pieca i zależności paliwowych. Naturalny Trening na zamrożonej poprzedzającej rewizji599 wygrał3 fale/6 wrogów,180 kontroli, Kryształ100HP, z rzeczywistym Save/Load. To nie jest zwycięstwo Standardu ani odbiór całego aktualnego kodu. Pełne295CPU poprawionej rewizji są w kolejce; GPU i wydanie pozostają niezweryfikowane zgodnie z aktualnym poleceniem użytkownika. Raporty: output/reset26-heat-refactor-cpu-acceptance.json oraz output/reset26-training-natural-cpu-result.json. Cały plan pozostaje otwarty.


Okno27, wyłącznie CPU: po potwierdzonym resecie przywrócono zabezpieczenie escrow przy wyjściu całej sceny, pominięte w refaktoryzacji. Natywna czerwona próba starego snapshotu wykazała zwrot do odłączonego Debris i utratę pokwitowania; kandydat z zachowaniem tożsamości zasobów zaliczył escrow_exit, save_entities i fetch_access (3/3). Wdrożono wyłącznie funkcję _exit_tree. Odbiór: output/reset27-escrow-exit-cpu-acceptance.json. Snapshot601 okna27 przygotowano do pełnych296CPU, ale ich nie rozpoczęto; istniejących procesów poprzedniej regresji i kolejki nie przerywano. Cały plan i odbiór GPU pozostają otwarte.


M0 okna27: dodano zweryfikowany czytnik statycznej hierarchii fabryk i prefabów;69 kluczy Accessories oraz16 wyników receptur wiąże się z rzeczywistymi obiektami i uchwytami Lua.501 testów CPU czytników PASS; indeks26 raportów sprawdza68 plików instalacji. REFERENCE_TEMPLATE_LINKS.md opisuje dokładny zakres. Dane nie są obserwacją gry ani potwierdzeniem wersji1.1.10a; nie zmieniono parametrów ani katalogów rozgrywki.


M1/M11 okna27: CI20 CPU20/20 PASS na601 v1; rozszerzenie zwykłego menu Load/Restart32 kontroli PASS, bez zmiany kodu produkcji; sześć dalszych wcześniej czerwonych łańcuchów cieplnych PASS na601 v2. Trzy cykle menu dały104 kontrole i stałe liczniki węzłów/sierot, bez twierdzenia o pomiarze pamięci lub FPS. M0 rozszerzono do127 statycznych powiązań trzech fabryk i22 wyników receptur;35 kluczy nadal nierozwiązanych. Snapshoty zachowują UID (550 plików metadanych, osobne hashe), a20 testów narzędzia potwierdza odrzucanie GPU błędnie wpisanego jako CPU. Aktualna pełna296 CPU czeka na naturalne zakończenie starej295; istniejących procesów nie przerywano. Naturalną partię Treningu uruchomiono ponownie na bieżących601 źródłach i zachowanych UID, wynik jeszcze nieznany. CPU_SNAPSHOTS.md i REFERENCE_TEMPLATE_LINKS.md opisują dokładny zakres. Cały plan, M1 oraz odbiór GPU pozostają otwarte.


Okno27 — aktualizacja końcowego zakresu CPU: stara zamrożona295 zakończyła się283 PASS/12 FAIL na wcześniejszym kodzie; jej wyniki są historyczne. Nowa pełna296 na601 źródłach i550 metadanych UID działa pod kontrolerem84084 i weryfikatorem63500, ostatnio106/296, wynik końcowy nieznany. Nie zatrzymano wcześniejszych procesów. Bieżący świeży Trening na601 zakończył się DEFEAT:180 kontroli,1 błąd zwycięstwa,5/6 pokonanych, Kryształ0. Nie zastępuje go historyczne zwycięstwo599. Poprawny replay zwykłego Defend również przegrał; pierwszy replay był nieważny przez rozkaz podczas pauzy. Nowa świeża próba Defend przed warsztatami trwa, bez zmiany parametrów. Osobny kontrolowany przypadek wykazał planowanie marszu przez ciało celu pomimo wolnego obejścia; poprawka pozostaje prywatnym kandydatem do czasu pełnych ukierunkowanych kontroli CPU. Nie jest dowodem przyczyny przegranej. M0 ma162 statyczne powiązania/23 wyniki receptur,514 testów czytników PASS,26 raportów/70 plików. Automatyzacja sprawdza reset co godzinę; nadal tylko CPU. Cały plan, M1 i odbiór GPU pozostają otwarte.


Okno27 — wdrożono omijanie aktualnej i rozpoczętej komórki wroga w wyborze podejścia wojownika, rzeczywistym ruchu i objazdach ruchu przyjaznych. Ucieczka z zajętego magazynu również pomija zablokowanego pierwszego sąsiada. Nowy test melee_hostile_transit_physics_test.gd:30 kontroli PASS; cztery testy CPU kandydata PASS, wcześniejszy kandydat dodatkowo6/6 PASS. Pierwotny kontrolowany test28 miał1 błąd planowania drogi przez ciało celu. Odbiór output/reset27-melee-hostile-route-integrated-acceptance.json, kopia poprzednich plików i dowody zachowane. Aktualnie602 źródła/551 metadanych; trwająca pełna296 na wcześniejszych601 nie potwierdzi całego602. Nie zmieniono obrażeń, zasięgu ani formatu zapisów i nie wykazano przyczyny przegranej Treningu.


Zakończona świeża partia Trening601 z Broń punktu na otwartym przedpolu: VICTORY,175 kontroli/0 błędów,6/6 wrogów,3 fale, Kryształ100HP,1325.6833 sekund gry; cztery opłacone miecze246/254/255/265 i rzeczywisty Save/Load. Dowody output/reset27-training-front-defend-result.json/evidence.zip. Poprzednie przegrane i błędny replay zachowano. Nie jest to izolowany dowód przyczyny przegranej ani pełna partia aktualnego602 z późniejszą poprawką drogi. Pierwotny weryfikator zachowano wraz z błędem nazwy pliku; poprawiony osobny weryfikator odczytał rzeczywisty raport producenta i sprawdził źródła/metadane. Poradnik PIERWSZA_PARTIA_TRENING.md zaktualizowany wyłącznie w zmierzonym zakresie CPU.


Okno28: użytkownik dopuścił wszystkie testy, znosząc ograniczenie CPU. Plan przeniesiony do docs/project; zachowano commit ef6dabb ze skokami przez szczeliny. Historyczna pełna601 zakończyła296/296CPU PASS. Uruchomiono całość418 zestawów na zamrożonym603:298CPU,115GPU i5 długotrwałych; wynik częściowy, bez odbioru całości.540 testów Python PASS. Kontrolowany test zmiany przeszkody w szczelinie wykazał9 kontroli/4 błędy aktualizacji grafu; poprawka pozostaje odizolowanym kandydatem do weryfikacji. output/reset28-resume-guide.md zawiera aktualny stan i procesy.


Wdrożono poprawkę lokalnego odświeżania krawędzi skoków po zmianie maski drzew i porcjowanych zmianach terenu. Oryginalny RED9/4 zachowany; nowy test33 kontroli PASS,7 powiązanych CPU PASS na identycznym runtime. Jedną pierwotną asercję poprawiono: nowy blok może utworzyć legalną drogę pieszą, więc test wymaga usunięcia nielegalnej krawędzi skoku i legalności każdego kroku zastępczej trasy. Bieżące604 źródła/553 metadane, odbiór output/reset28-gap-refresh-cpu-acceptance.json; backup i archiwum zachowane. Dwa skupione GPU w kolejce blokady pulpitu, stan w current_gap_refresh_corrected_contract. Pełna418 na poprzednich603 działa dalej i nie potwierdzi604. Zaktualizowane statystyki i wyniki GPU wymagają osobnego odczytu.


M2/M11: dodano stałe gap_jump_save_physics_test.gd i wariant GPU oraz rejestrację GPU. Prawdziwy Move, zapis w środku skoku, walidacja i Load zachowują bajty dokumentu, ID jednostki, cel na drugim brzegu i realny kontakt z podłożem po dotarciu. CPU16 i GPU18 kontroli PASS; dwa rzeczywiste obrazy obejrzane. Początkowy fixture miał niepodparte brzegi, które prawidłowo zawalały się podczas Load; poprawiono wyłącznie geometrię testową, bez zmian runtime. Dowody output/reset28-gap-save-cpu-gpu-acceptance.json/evidence.zip. Obecnie606 źródeł/555 metadanych, runtime identyczny z604; pełny rejestr421 zestawów (300CPU/116GPU/5long). Zamrożona pełna418 na603 nadal osobno; nie potwierdza całego606.


Naprawiono rzeczywisty regres kompaktowego HUD: jednoliniowe wyjaśnienie nie wymusza już wieloliniowej wysokości, pełny opis zostaje w dymku, zwykły układ nadal zawija. Niezmieniony test GPU141 kontroli PASS na8 kombinacjach1280x720/1280x800 i skal0.75/1/1.25/1.5;3 powiązane CPU PASS. Oryginalne4 błędy i PNG zachowano; nowy obraz skali150% obejrzano. Odbiór output/reset28-compact-hud-acceptance.json/evidence.zip. Bieżący606 z poprawionym UI: output/reset28-current606-ui-fixed-manifest.json. Rozpoczęto osobny eksport reset28-windows606-v2 z poprawionym harness slot3; kontroler16252, wynik jeszcze nieznany. Pierwszy604v1 zachowany z błędem testowego wyboru auto-slot0.


Fixture diagnostyki budowy po skokach: CPU24/GPU36 PASS, zachowano kontrakt braku drogi przez dwukomórkowy wykop oraz odtworzenie dojścia po moście; dodano pozytywną próbę rzeczywistego opłaconego zlecenia przez jednokomórkową szczelinę. Zmieniono tylko tests/build_access_diagnostics_test.gd. Obraz Brak drogi obejrzany, oryginalne CPU1/GPU2 błędy zachowane. Odbiór output/reset28-build-access-gap-fixture-acceptance.json, bieżący manifest606 output/reset28-current606-fixtures-fixed-manifest.json. Windows606v2 zakończył standalone63CPU+69GPU, pack338entries i12 klatek startu; przegląd obrazów i osobny odbiór eksportu jeszcze do wykonania. Naturalny Training604 zakończony DEFEAT175checks/1failure,5/6 i crystal0: output/reset28-training604-front-cpu-result.json/evidence.zip. Nadal nie twierdzić, że M1 lub cały plan odebrany. Dodatkowy kontrolowany Defend REDv3:15checks/1failure, prawdziwy rycerz doprowadzony Move z oryginalnym mieczem; widoczny wróg w obszarze obrony nie zostaje zaatakowany przed dojściem do odległego guardpoint. V1 parser i V2 reset-to-civilian setup failures nie są semantycznym RED; zachowano. Nie dowodzi przyczyny naturalnej przegranej.


Wdrożono bezpieczne przechwycenie wroga przez obrońcę na granicy kroku:9CPU i5GPU PASS, nowy kontrakt15CPU/16GPU. Prawidłowy REDv4 ma15kontroli/1błąd z rzeczywistym promieniem6 i guard10; V1 parser, V2 reset cywila i V3 literal8 były błędami fixture, nie dowodami regresji. Oryginały zachowano. Dwa runtime pliki, dwa testy i wpis GPU; promień6, statystyki i zapis bez zmian. Obraz rzeczywistego przechwycenia obejrzano. Odbiór output/reset28-defend-travel-acceptance.json/evidence.zip. Aktualnie608 źródeł/557 metadanych, manifest output/reset28-current608-defend-fixed-manifest.json, rejestr423 zestawy (301CPU/117GPU/5long). Pełna418 na603 nadal osobno i nie certyfikuje608.


Okno28 — lokalny Windows608v3 odebrany funkcjonalnie:63CPU/70GPU,338 wpisów normalnegoPCK bez instrumentacji, identycznyEXE,12 klatek zwykłego startu;5 obrazów sprawdzonych. output/reset28-windows608-release-acceptance.json. Pełna423 (301CPU/117GPU/5long) przygotowana na odrębnych migawkach608 po izolacji fixture map_start; controller56048 czeka na rzeczywiste zakończenie418 na603. GPU603 zakończony111/115PASS,4FAIL; CPU nadal częściowy. Nie zastępować tych wyników odbiorem eksportu.

Aktualny Trening608 CPU przegrał194/1,4/6,Kryształ0 mimo czterech opłaconych mieczy i faktycznego objęcia Kryształu obszarem obrony. Historyczna wygrana601 nie certyfikuje608. Próba GPU608 trwa. Wykryto również nachodzenie poradnika przy150%: kandydat first_game_panel ma97/0 kontroli geometrii i wejściaCPU oraz2 regularneCPU PASS; pełne GPU100/141 czekają, kandydat nie jest w main. Osobny test inspektora miał promień zasłonięty przez poprawnie blokujący panel rozkazów; kandydat zmienia tylko kamerę testową, CPU PASS, GPU w kolejce. Szczegóły w output/reset28-resume-guide.md; niczego nie uznawać za cały ukończony plan.


Końcowy stan okna28: GPU Trening608 również DEFEAT198/1,4/6,Kryształ0; obrazy i raport zachowane w output/reset28-training608-covered-gpu-result.json i reset28-training608-gpu-visual-review.json. Poprawka kompaktowego poradnika wdrożona po2CPU+2GPU PASS(100/141),97/0CPU i przeglądzie3PNG: output/reset28-guide-fit-acceptance.json. Obecny Windows608v3 oraz zamrożona pełna423 poprzedzają tę ostatnią poprawkę poradnika. Kandydat kamery inspektora nie usunął9 błędówGPU i nie został zintegrowany. Cel/plan pozostają otwarte.


Okno29: fixture inspektora stojaka zachowuje rzeczywiste kliknięcia i wszystkie asercje; ekranowy cel omija aktualne panele zamiast trafiać z rozkazów w minimapę.1CPU/1GPU PASS42; obraz obejrzany. Niezależny pełny graf w world_generation używa tej samej polityki skoków co graf produkcyjny:3CPU PASS(22/33/25). Runtime tych dwóch poprawek bez zmian.

Naprawiono rzeczywiste ustępowanie po odczycie: cywil, który już osiągnął swój cel, był trwale odsyłany na boczne miejsce przez przechodnia. Nowy kontraktRED9/2 zachowany. Po poprawce powraca po przejściu pracownika, a jawny zajęty cel nadal może zwolnić.11CPU+2GPU PASS, dwa obrazy obejrzane, output/reset29-idle-courtesy-acceptance.json. Aktualnie609 źródeł/558 metadanych, rejestr424=301CPU+118GPU+5long. Pełna424 czeka kontrolera56048 i końcowego423; niczego nie duplikować. Świeży Trening609 z opłaconą armią i zwykłym grupowym Attack na widoczny cel trwa, wynik nieznany. GPU wystartuje wyłącznie po prawdziwym zwycięstwie CPU tej samej migawki.

Lokalny Windows6090.1.0-dev przeszedł63CPU/70GPU,338 wpisów normalnegoPCK i12 klatek zwykłego startu;5 obrazów sprawdzonych. output/reset29-windows609-release-acceptance.json. Python549/549 PASS po dodaniu9 przypadków czytnika tożsamości instalacji. Oficjalna data hotfixa1.1.10a potwierdzona, lokalnybuild3418235 i luźny plikversion=v1.8.8 zapisane jako oddzielne dowody; nie przypisano bezpośrednio wersji instalacji. Pełny plan pozostaje otwarty.


M1 okno29: świeży Trening609CPU VICTORY187/0,6/6,3fale,Kryształ100HP po1319.05s; rzeczywiste4opłacone miecze,6jawnych grupowych Atak na widocznych wrogów, Save/Load armii i wyniku. Przeżyło3rycerzy. Formacja sześć pól na przedpolu; promień obrony i statystyki niezmienione. output/reset29-training609-visible-front-cpu-result.json/evidence.zip. Poradnik opisuje dokładnie wykonane rozkazy. Świeży GPU609 oraz CPU611 pozostają osobnymi próbami w toku; całego M1/plan ani aktualnego611 nie uznano za ukończone na podstawie historycznego609.


M0 okno29: konstruktor Profession ustawia `_characterLevel=1`, getter czyta dokładnie to pole. Czytnik rozpoznaje pełny kształt i sygnatury IL, odrzuca późniejsze nadpisanie lub dodatkowe wywołanie; nie wykonuje DLL. Dowód output/m0-installed-character-level-reset29.json. To statyczna inicjalizacja, nie pomiar poziomu/HP żywej postaci. Indeks27raportów/70plików aktualnie zgodny;559PythonPASS. M0 pozostaje otwarte.


M2 okno29: jawny wojskowy MOVE w DIRECT_MOVE korzysta z istniejących tymczasowych zatoczek. Nowa kontrolowana próba z4fizycznymi mieczami, Rearm, Save/Load, bramą/schodami i Stop: RED42/1, po zmianie42CPU/43GPU;16CPU+3GPU PASS. Nie zmieniono zachowania walki/Defend/Hold/Stop ani statystyk. Szczegóły WORKER_TRAFFIC_SIDINGS.md, output/reset29-military-junction-acceptance.json. Główne611źródeł/560metadanych ma302CPU+119GPU+5long=426; pełna macierz nadal czeka starszych procesów.


M2 okno29: jawny Atak zachowuje intencję podczas rzeczywistej przebudowy grafu. RED25/1 accepted0/3, po zmianie47CPU/49GPU,9CPU+3GPU PASS. Trzy fizyczne miecze, żywe dokończenie grafu bez nowego rozkazu, Save/Load pierwotnego checkpointu, faktyczne kontakty, późniejszy Stop i odrzucany trwale odcięty cel.3obrazy obejrzane. output/reset29-attack-navigation-acceptance.json. Jedna bramka worker.command_attack, bez zmiany statystyk i formatu zapisu. Nie udowodniono przyczyny naturalnego odrzucenia609/611. Główne613/562metadanych; świeży CPU613 przez run_natural_training w toku. Wydanie611 pozostaje ostatnim odebranym pakietem, nowego eksportu613 jeszcze nie uruchomiono.


M0 okno30: statyczne mapy narzędzi do kategorii/pracy/animacji zweryfikowane z niezależnymi sygnaturami, podklasami i enumami;592PythonPASS, indeks28raportów/70plików. REFERENCE_OCCUPATION_MAPS.md i output/m0-installed-occupation-tool-maps-reset30-v2.json opisują zakres. Nie zmieniono statystyk lub danych rozgrywki i nie potwierdzono runtime klas. Aktualny613CPU187/0 naturalnie wygrał3fale,6/6,Kryształ100; odbiór output/reset30-training613-launcher-cpu-acceptance.json. Świeży GPU i eksport613 pozostają osobnymi próbami.


Okno30: Windows613 odebrany63CPU/70GPU,338wpisówPCK,12klatek i5obrazów; output/reset30-windows613-release-acceptance.json. Naturalny613GPU zakończył VICTORY6/6,192/1 z odrzuceniem jednego grupowego Ataku, Kryształ50HP. Świeży pełny trace613 zakończył DEFEAT135/3: równoległa dodatkowa ruda nie została ukończona, powstał tylko jeden rycerz; oba zarejestrowane Ataki przyjęte. Dwa replaye zarobionej armii CPU/GPU wygrały bez odrzucenia; nie ustalono przyczyny wcześniejszego odrzucenia. Nie zamykać M1. Dowody output/reset30-training613-launcher-gpu-result.json i reset30-training613-fresh-command-trace-gpu-result.json z archiwami.

M5 okno30: wdrożono opcjonalny fundament kusznika i natychmiastowe wyjaśnienie zaznaczenia.28CPU+8odrębnychGPU na identycznym runtime; pierwotne28CPU+7/8GPU zachowano, ostatni test wejścia poprawiony wyłącznie przez oczekiwanie układu przed kliknięciem,14/0. Nowe testy kusznika161CPU/172GPU, mieszanych klas76CPU/103GPU oraz Hold, realne skończone składniki i dwa pociski, Save/Load, UIkliknięcia czterech skal.9obrazów sprawdzonych. REDwyjaśnienia76/2 zachowany. ARBALIST_FOUNDATION.md i output/reset30-arbalist-acceptance.json opisują dokładny zakres. Domyślny katalog i parametry referencji bez zmian; M5 pozostaje otwarte. Główne621źródeł/570metadanych, pełny inwentarz435=307CPU+123GPU+5long, bez deklaracji pełnej macierzy.


Windows621 odebrany lokalnie63CPU/70GPU,338wpisówPCK,12klatek i5obejrzanych obrazów; output/reset30-windows621-release-acceptance.json. Pełne435=307CPU/123GPU/5long zamrożono i zakolejkowano po rzeczywistym zakończeniu613, bez duplikowania starszych procesów. Replay zarobionego pierwszego miecza613, z poprawioną wyłącznie brakującą tablicą historii, zakończył67/0: cztery rzeczywiste opłacone miecze i normalny Save/Load armii. Nie odtworzono nieukończonego wydobycia z pełnej świeżej próby; to kontynuacja zapisu, nie pełna nowa partia ani dowód przyczyny. Oryginalny błąd metadanych zachowany osobno.


Okno31: reset potwierdzony. Zamrożona611 zakończyła301/302CPU,119/119GPU,4/5długich: task_cards ma2błędy pollingu, natural_first_defender nieukończoną Kuźnię. Poprawiono wyłącznie fixture kart: kontrolowany wolny zegar odtwarza62/2, oczekiwanie rzeczywistych emisji natywnegoTimera daje66/0 przy zegarze1 oraz0.1. Oryginalne asercje populacji/pauzy/wznowienia zachowane i wzmocnione kontrolą sygnałów/czasu pozostałego, bez ręcznego odświeżenia. output/reset31-task-card-poll-acceptance.json. Runtime621 i odebrane wydanie Windows pozostają identyczne. Nowy pełnyGPU621 zbiera pasywne stany przygotowania i rozkazów; wynik nieznany.


M1/M0 okno31: wykazano przyczynę nieukończonej Kuźni w historycznej611. Strategia dodatkowego kopania usuwała jedyny schodek powrotny; aktualny replay rzeczywistego zapisu zachował blokadę przez60sekund gry. Kontrolowany test ma RED9/2. Poprawiono wyłącznie strategię testu: odczytowy wybór celu z drogą do całej osady, zwykły Move na sprawdzone stanowisko i sprawdzenie rzeczywistego grafu po kopaniu. Kontrola21CPU/22GPU,3CPU+1GPU oraz świeży pierwszy obrońca Sandbox128/0 z opłaconym mieczem246 i Save/Load. Pierwsza geometria kontrolna z niepodpartym kryształem była błędnym fixture; zachowano ją osobno. Początkowe i końcowe ID215/216/217/219 niezależnie zgodne z próbkami. output/reset31-safe-mining-strategy-acceptance.json. Reguły produkcji i AI bez zmiany.

M1/M2 okno31: rzeczywista świeża partia621 ponownie VICTORY192/1,6/6,3fale,Kryształ70HP. Tym razem zachowano dokładny odrzucony snapshot: wróg485 schodził z36,41,64 do35,40,64, co chwilowo wykluczało każdy aktualny kontakt wręcz. Replay tego samego dokumentu RED11/1 accepted0/4; planowanie przy końcu rozpoczętego legalnego kroku daje22/0 accepted4/4, bez wczesnych obrażeń, z prawidłowym Save/Load i Stop. Trwały fizyczny RED29/1 ->42CPU/45GPU; łącznie15CPU+5GPU PASS,7obrazów GPU obejrzanych. CombatRules, wykonanie obrażeń i statystyki mają identyczne bajty. ATTACK_MOVING_TARGETS.md i output/reset31-attack-transition-acceptance.json opisują zakres. Główne625/574metadanych, inwentarz439=309CPU+125GPU+5long. Windows625 i nowa pełna partia625 wymagają osobnych terminalnych wyników; nie uznano M1/całego planu za ukończone.


M0 okno31: [gettery pracy i metody wirtualne](../reference/REFERENCE_JOB_MODIFIERS.md) zweryfikowano z rzeczywistej DLL bez wykonywania metod. Rozdzielono Job.Archer3 od Type.Archer2; bazowe1.0 i false nie są ogólnymi parametrami łuczników/pościgu, ponieważ istnieją override Builder/Magitron. Sześć przepływów, niezmierzone jednostki i delegowana reguła pozostają jawnie oddzielone. Indeks29raportów/70źródeł, bez modyfikacji runtime Blockhold; M0 otwarte.


Okno31: świeża renderowana partia625 zakończona199/0 VICTORY,3fale,6/6,Kryształ100HP,1315.75s gry przy czasie1. Cztery rzeczywiste opłacone miecze, sześć jawnych grupowych Ataków bez odrzucenia (4/4/4/4/4/3 przy rzeczywistych liczbach żywych obrońców), Save/Load armii i wyniku. Trzy obrazy sprawdzone; kontroler0 i identyczne źródła625/574. [Odbiór](../../output/reset31-training625-projected-full-gpu-result.json). Wynik dotyczy autorskiego Treningu900/90/1,2,3 na siege.v1/12345. Standard, balans, pełna439 i cały M1/plan pozostają otwarte. Windows625 osobno odebrany63CPU/70GPU.


M0 okno31: REFERENCE_COMBAT_RULE_BRIDGES.md dokumentuje22gettery/settery11niezależnie typowanych zmiennych pól statycznych. ArrowSpeedMultiplier jest mostem do bieżącego pola, bez potwierdzonej wartości aktywnego trybu; nie przypisano bazowego1.0 wszystkim łucznikom.9nowych/618wszystkichPythonPASS, indeks30raportów70plików. Runtime625 bez zmian; M0 otwarte.


Świeża CPU625 także zakończona191/0 VICTORY3fale6/6,Kryształ100,1317.7167s gry, cztery rzeczywiste miecze244/252/253/263 i Save/Load. output/reset31-current625-natural-cpu-acceptance.json/evidence.zip. Zweryfikowano źródła625/574 i oryginalne osiem prywatnych helperów (kopiowane przed promocją diagnostyki). Obie niezależne nowe partie625 CPU191/0 oraz GPU199/0 wygrały przy czasie1 na autorskim Treningu siege12345; bez twierdzenia o Standardzie, innych mapach, pełnej439 lub zamknięciu całego M1/planu. Nie ponawiać tych samych ukończonych prób bez nowej zmiany lub powodu.


M0 okno31: REFERENCE_LUA_TIMER.md opisuje4pełne gałęzie właściwego LuaTimer: dwa zegary, zapisany elapsed po zatrzymaniu, clamp remaining i inkluzywny Check. Wybór zegara aktywnego trybu i domyślne argumenty pozostają niezmierzone. Ścisłe typy operandów odrzucają bool/int podszywające się pod indeks/Float32; ponowny odczyt DLL potwierdził niezmienione fakty.631PythonPASS, indeks31raportów70źródeł, bez zmian runtime625.


Bieżący625 bezpośrednio zaliczył także świeży SandboxGPU pierwszego obrońcy129/0: miecz246, pierwotneID215/216/217/219,281.55s gry, Save/Load i jeden sprawdzony obraz. output/reset31-natural-first625-gpu-acceptance.json/evidence.zip. To bezpośredni aktualny odbiór poprawionej strategii kopania po jedynej historycznej porażce613GPU79/2; stare428wyników pozostaje427PASS/1FAIL i nie jest przepisywane. Cały plan otwarty.


M10 okno32: lokalny import/eksport pojedynczego projektu wdrożono do628/577. Dotychczasowy JSONversion1, automatyczny numer kopii przy kolizji nazwy, ochrona aktywnej/uszkodzonej biblioteki i świeże odczytanie zewnętrznych zmian przed importem.8CPU+4odrębneGPU PASS na identycznym runtime; nowe32CPU/92GUI, cztery skale720p, Unicode, rzeczywista odmowa nadpisania, pauza i przejście do menu,11obrazów sprawdzonych. LOCAL_BLUEPRINT_EXCHANGE.md i output/reset32-blueprint-exchange-acceptance.json opisują zakres oraz zachowane nieudane próby. Koszty, reguły i format świata bez zmiany. Pełna441 tylko zinwentaryzowana; zamrożona625439 pozostaje oddzielna. M10/cały plan otwarte.


### M0/M11 — okno32: konstrukcja timera i Windows628

Dwa dodatkowe kompletne przepływy LuaTimer potwierdzają przekazanie jawnych argumentów i dokładne przeciążenie konstruktora.640 testów Python zaliczonych; indeks32raportów/70źródeł. Domyślny brakujący argument i zegar trybu pozostają nieustalone. Zobacz ../reference/REFERENCE_LUA_TIMER.md i ../../output/reset32-python-construction-result.json.

Samodzielny Windows628 odebrany63CPU/70GPU,340wpisów PCK,12klatek startu i5obrazów; ZIP zweryfikowany. Zamrożona625 zakończyła439/439 zestawów i została niezależnie sprawdzona. Nowa bieżąca628/441 została uruchomiona osobno; nie ma jeszcze pełnego wyniku. Cały plan pozostaje otwarty.


### M10 — zachowanie zewnętrznych zmian biblioteki,630

Odtworzono i naprawiono utratę zewnętrznie dodanych projektów oraz usuwanie niewłaściwej pozycji po zmianie kolejności. Zapis/usuwanie/import ponownie odczytują plik; zastąpiony projekt i uszkodzone bajty pozostają zachowane. RED18/12 → końcowe18CPU/14GPU;8CPU/3GPU zaliczone i2obrazy obejrzane. Szczegóły i ograniczenie jednoczesnego IO: LOCAL_BLUEPRINT_EXCHANGE.md. Format biblioteki i symulacja bez zmian.443 to inwentarz630; pełna628/441 trwa osobno.


### M0 — zatrzymanie i wznowienie LuaTimer, okno33

Trzy kompletne przepływy Stop/get_running/set_running oraz argumenty generyczne do rzeczywistego typu LuaTimer zostały sprawdzone. true→false zapamiętuje elapsed, false→true ustawia startTime=selectedClock-storedElapsed. Start nie jest dowodem bezwarunkowego resetu; setter może nadpisać jego startTime.656testów Python,9ponownie odczytanych przepływów timera i2starsze raporty bez zmiany faktów; indeks33/70. Zegar aktywnego trybu, domyślny brakujący argument i wersja docelowa pozostają niepotwierdzone. Nie zmieniono czasu fal ani symulacji. ../reference/REFERENCE_LUA_TIMER.md, ../../output/reset33-python-lua-timer-running-result.json.


### M10/M11 — pliki odzyskiwania biblioteki,631

Library.write_file zachowuje istniejący .tmp i poprzednią bibliotekę; nie naprawia ani nie usuwa ich automatycznie. RED12/8 →12/0,6CPU i2różneGPU na identycznym runtime,21/0 i92/0,9obrazów obejrzanych. Pierwotny92/34 z brakiem hover zachowano; jawny focus okna dodano wyłącznie w teście, przyczyny nie uznano za ustaloną. LOCAL_BLUEPRINT_EXCHANGE.md i ../../output/reset33-library-recovery-acceptance.json opisują zakres. Windows630 odebrany osobno; kod631 i444inwentarza nie oznaczają pełnej macierzy ani całego planu.


### M4/M10 — zmiana nazwy zapisanego układu,635

Oddzielny moduł dialogu i czysta operacja biblioteki zachowują koszt/prefaby, zewnętrzne dodatki i pełną tożsamość wybranego układu.7CPU/3GPU zaliczone,40CPU/64GPU i9obrazów; cztery skale, Unicode, mysz/Enter/Escape, odzyskiwanie, reset i menu. Testy wejścia kierują zdarzenia przez natywną ścieżkę Window; wcześniejsze nieudane próby i92asercje wymiany zachowano. BLUEPRINT_LIBRARY_EDITING.md i ../../output/reset33-blueprint-rename-acceptance.json.446 jest inwentarzem, pełna628/441 trwa osobno.


Etap637: duplikowanie zapisanych projektów wdrożone i zweryfikowane8CPU/4GPU,57nowych kontroliGPU,8obrazów; output/reset33-blueprint-duplicate-acceptance.json. Pełny M10 i cały plan pozostają otwarte.

M0: siedem dalszych statycznych przepływów LuaTimer Set/Reset/gettery/nazwane metody serializacji;668PythonPASS,34raporty/70źródeł. output/reset33-python-lua-timer-mutators-result.json. Rejestracja serializacji i runtime niepotwierdzone.

M11: Windows637 odebrany78CPU/85GPU,342PCK,12klatek startu,6obrazów. Skompilowane usługi biblioteki mają15 dodatkowych kontroli na renderer; wcześniejsze63/70 zachowano. output/reset33-windows637-release-acceptance.json. README wskazuje nowy lokalny pakiet; cały plan otwarty.

M11: szybkie CI rozszerzone20→26CPU o6 kontraktów biblioteki, na izolowanym63726/26PASS. Oba Hold przechodzą w tej próbie. output/reset33-fast-ci637-acceptance.json; nie zastępuje pełnej macierzy i GPU.

M10: wymiana konfiguracji generowanej mapy642 odebrana4CPU/4GPU,60+4CPU/67GPU,11obrazów. MAP_PRESETS.md opisuje seed/layout-only, trzy układy, ochronę profilu i anulowania. Zwykły Start zaimportowanegoSiegeTraining sprawdzony; pełny M10 otwarty.

M11: Windows642 odebrany84CPU/91GPU,12klatek i6obrazów, opis zmian i pochodzenie audio zweryfikowane wZIP. output/reset34-windows642-release-acceptance.json. Pełna historyczna628/441 niezależnie sprawdzona440PASS/1FAIL (naturalne przezbrojenie); diagnoza w toku, nie utożsamiać z bieżącym642.

M11: CI28/28CPU na642, dodane dwa kontrakty map, poprzednie26 zachowane. output/reset34-fast-ci642-acceptance.json.

M2/M11:644 dopuszcza płatne cywilne EQUIPPING do istniejącej tymczasowej mijanki, zachowując rezerwację i koszt. RED10/3→13/0CPU14/0GPU, skupione13CPU/4GPU oraz świeże naturalne128CPU/129GPU PASS. docs/ai/EQUIPPING_TRAFFIC.md rozdziela kontrolowany dowód od nieustalonej dokładnej przyczyny dawnej628. Pełna644/453 uruchomiona po odbiorze, wynik w toku.

M10:645 dodaje konkretne przyczyny odrzucenia mapy i ochrony eksportu;4CPU/4GPU,25CPU/96GPU,15obrazów. Udany formatv1, tryb, profil i zapisy zachowane. output/reset34-map-preset-reasons-acceptance.json; pełny M10 nadal otwarty.

Potwierdzenia operacji mapy są złote; błędy pozostają czerwone, także po wcześniejszym sukcesie. Zweryfikowano 6 zestawów CPU i 5 GPU, w tym 113 kontroli rzeczywistego wejścia mapy oraz 119 preferencji. Raport: output/reset34-menu-feedback-acceptance.json. To zakres menu, nie potwierdzenie całego planu.

M10: model odwracalnego szkicu terenu37CPU przyjęty; [zakres i dalsze wymagania](TERRAIN_EDITOR.md). To fundament edytora, nie ukończony edytor ani wymiana pełnych map.

M10: panel szkicu terenu pod przyciskiemEdytor przyjęty2CPU3GPU,102kontrole wejścia i20obrazów. [Zakres i braki](TERRAIN_EDITOR.md). Pełny dokument mapy, trwałySave/Load, metadata startów i próba zwykłej partii pozostają otwarte.


M10 okno36: własne projekty map672 obejmują pełny teren i metadane kryształu/startów/roślin/wyjścia wrogów, trwały JSON, wspólne Undo/Redo i przycisk Testuj mapę. Powrót z rzeczywistej próby przywraca ten sam szkic oraz historię; zapis rozgrywki jest w próbie zablokowany. Końcowy odbiór7CPU3GPU i17 obejrzanych obrazów: output/reset36-editor-playtest-acceptance.json. Wcześniejsze odbiory formatu, modelu i edytora pozostają oddzielne. Bieżący eksport672 dopiero weryfikowany; ostatni odebrany Windows651. Pełne M10, pełna macierz471 i cały plan nie są zamknięte.

M11 okno37: Windows672 niezależnie odebrany101CPU/112GPU,366PCK,12klatek startu i10obejrzanych obrazów; ZIP/źródła/audio/opis sprawdzone. output/reset36-windows672-release-acceptance.json. README wskazuje odebrany pakiet. Pełna471 i cały plan pozostają otwarte.

Window37: CI37/37 independentlyaccepted on overlay672 (original30+7authoredmap/model/editor), bothHoldPASS. Main focus guard then accepted1CPU1GPU+realrelease101CPU112GPU with exact harness hash of failedv1; editor CPU did not reproduce, no false RED claim. Current canonical reset37-current672-editor-close-focus-green-manifest.json/sources.zip. Full471330CPU136GPU5long originalcontroller98432 launched on frozen focusguard672, output/reset37-current672-full-test-inventory.json. Partial is not fullPASS; do not duplicate. Wholeplanopen.

MapBrowser677 integrated3CPU1GPU/16actualimages: Przeglądaj mapy in editor opens foldercatalog; backgroundThread scans bounded32directJSONs; explicit selection/refresh/load, stalefile guard, rejectedcount, Escape returnseditor. Native75/100/125/150% picker+row+stale+loaded verified. output/reset37-map-browser-acceptance.json. Largerfolders currently explicittruncation; pagination remains next. Maincanonical reset37-current677-map-browser-manifest.json/sources.zip;474inventorynotfullrun; frozen672471controller98432 separate. No runtimeplayability/wholeplanclaim.

BrowserPaging677 integrated3CPU1GPU,4actualsecondpageimages. Previous/Next retain bounded32-file background scans while covering wholefolder; rejected JSON countsperpage, page deletionclamp, clearstale selection and hashverifiedload. output/reset37-map-browser-paging-acceptance.json. Firstimportwrongpath stoppedonlyownedprocesses withidentity proof; initialCPUfixture2fails preserved and waitcorrected. EarlyGPUselected0 is NOTPASS; finalexplicitregisteredGPUselected1passed. Frozen672 full471 controller98432 separate,wholeplanopen. Nextbiome staticLua dispatch/palettes investigation, runtimeunmeasured.

M0/M10 Window37: installed editor Lua exact Green→Summer,Desert,Winter terrain/plant palette dispatch verified;15surface-symbol rows+18plant slots from7sourcefiles.11new/683allPythonPASS, index35reports77sources. output/reset37-python-editor-biomes-result.json, REFERENCE_EDITOR_BIOMES.md. StaticUI-only; numericenum/materialcolors/prefab/yields and1.1.10a runtime unverified. Main677 unchanged; full672471controller98432 stillrunning separately. Next trace actual terrain/biome storage and runtime materials before faithful implementation.

M0 biome-selection:4completeILflows+3Int32enum declarations verified in installedfirstpass/Brix.Core;12new/695allPythonPASS, index36reports77sources. GameParam.GetBiomeName reads Asset_Map.biomeName; BiomeToLoad First uses exact-name predicate. GetBiomeType0default notrendererfallback. Reference namedterrainenumvalues nowverified butLuaTerrainTypealias/materials/colors/prefabs/runtime1.1.10a remainunverified. output/reset37-python-biome-selection-result.json. Main677 unchanged, full672471 separatelyrunning.

M0 biome-assets: complete serializedBiomeIndex level8owner92comp575script713/408bytes,3materials18plantlinks6tree/rocklinks resolved;10new/705allPythonPASS,37reports80sources. output/reset37-python-biome-assets-result.json. Green/Winter sharedboulderTransform199, eachmaterialColorwhite rawshaderinput notappearance. No textures/models exported, no runtime/yields/1.1.10a claim. Main677unchanged, full672471controller98432 separatelyrunning.

TerrainBrush680 integrated4CPU2GPU12actualimages: bounded slice-editor square/round widths1/3/5/7, native exactareas/interpolateddedupdrag and one-actionUndoRedo at4scales, brush setting restored after actual trial. output/reset37-terrain-brush-acceptance.json. Widths are own prototype authoring bounds, NOT measured reference sizes (reference UI slider0..1 normalized). Whole3Dsculpting/biomes not claimed. Canonicalreset37-current680-terrain-brush-manifest.json/sources.zip,476inventoryonly. Frozen672471controller98432 independent; README still acceptedolder672package.

M11 Windows680 independentlyaccepted114CPU127GPU372PCK12bootframes12actualimages: compiled browser/paging/stale-guard/brush/returnsetting plus previous checks. AllZIPentrySHA+CRC and notes/audio verified. output/reset37-windows680-release-acceptance.json. README updated. CI40 stillpending, frozen672471 stillrunning; not fullplan/cleansecondcomputer/FPS proof.

Okno38: ręcznie utworzony w edytorze archipelag682 odebrany4CPU2GPU i7obejrzanych obrazów. Trzy oddzielne wyspy,651komórek, wspólny przenośny MapProject i cztery odrębne prywatne profile. Sandbox/Invasion/Trening: normalny start, faktyczny ruch cywila, ścięcie drzewa i trzy kłody oraz powrót do zaimportowanego projektu. output/reset38-archipelago-exchange-acceptance.json. Pierwszy CPU21PASS; pierwszy GPU utracił fokus pierwszego selektora i5kontroliFAIL zachowano, poprawiono wyłącznie testowe skupienie okna. Runtime680 bez zmian. To lokalne profile na jednym komputerze, nie dowód drugiego komputera/multiplayer/pełnych partii.

Okno38: Podgląd3D685 odebrany5CPU4GPU,28PNG hashów i16obejrzanych obrazów. Pełny szkic, kolorowe znaczniki, obrót, zoom, dopasowanie, pusty projekt, powrót i niezmienność historii. output/reset38-map-preview-acceptance.json; MAP_EDITOR_3D.md. Pierwsze4FAIL fit były błędem testu: brak release kółka; diagnostyka potwierdziła zatrzymanie przechwycenia GUI. Oryginalny kod produktu przeszedł po poprawieniu testu. Niewłączony eksperyment input-isolation zachowano. Kolejny kandydat688 dodaje rzeźbienie; pierwszy raycast wykrył null assigned World3D, poprawiana kopia używa find_world_3d. Nie promować przed CPU/GPU.

Okno38: rzeźbienie3D690 odebrane8CPU5GPU,52CPUray,40PNG hashów i21obejrzanych obrazów. Dodawanie tylkoAIR, erase/paint tylko istniejącego terenu, sześcian/kula1/3/5/7, wspólne64Undo/Redo i atomowy limit4096. Kamera obrót/pan/zoom/FOV-aspect-fit, zachowanie ujęcia po przebudowie. Początkowe promienie Jolt poza fazą fizyki odrzucono; kolejka poprawiona przechodziła7CPU5GPU, ale dodatkowyRED wykazał2 błędy dwóch kliknięć przed następną fizyką. Finalnie bezpieczny promień przechodzi dokładną wyświetlaną siatkę, zakończone gesty są synchroniczne, tylko przebudowy siatki łączą się w tle. Wszystkie stare raporty zachowano. output/reset38-spatial-sculpt-acceptance.json; pełny484 kontroler106372 uruchomiony osobno, nie wynik484PASS. MapProjectv1/metadane i gameplay bez migracji.

Okno38 M0/M10: metadata materiałów3biomów: wspólny shader Castle Story/Terrain/Terrain 2 MultiTrans,10deklaracji,15Texture2D-lokatorów2048²/12mipów/DXT5. Main/Normal/Trans scale(1/16,-1/16), pozostałe(1,1), bez wniosku o układzie atlasu lub kolorze. PlayerSettingsbundle1.0/Unity5.6.5f1 nie dowodzą wersji gry1.1.10a.16nowych/721wszystkichPythonPASS, indeks38raportów80źródeł, powtórny odczyt identyczny. output/reset38-python-biome-materials-result.json. Nie kopiowano pikseli/programów shaderów/modeli ani zapisów. Główne690 bez zmiany runtime; pełny484 kontroler106372 trwa. Windows690 niezależnie odebrany139CPU154GPU376PCK12klatek14obrazów, output/reset38-windows690-release-acceptance.json; README wskazuje ten pakiet.


M10/M11,29.10.2026,okno38: po powrocie z Testuj mapę zachowywany jest także wybrany materiał edytora. Reprodukcja RED:1 błąd zachowania stanu, bez błędów skryptu. Poprawka zweryfikowana1CPU (25 kontroli) oraz1GPU (29 kontroli);4 skróty PNG, obejrzany obraz powrotu z zaznaczoną Rudą. Odbiór: output/reset38-material-return-acceptance.json. Bieżący manifest690: output/reset38-current690-material-return-manifest.json. Zamrożona macierz484 i zaakceptowany pakiet Windows690v1 mają wcześniejszy fingerprint przestrzennego edytora. Nowy pakiet Windows690material-return-v2 jest w budowie i testach; nie stanowi jeszcze zakończonego odbioru. Cały plan pozostaje otwarty.


Okno39: zamrożony przestrzenny690 zakończył pełną regresję484/484PASS (338CPU141GPU5long); niezależnie sprawdzono źródła, UID, części raportów, logi, skróty PNG i CRC/SHA archiwum. output/reset39-frozen690-full-verification.json. Poprawka zachowania materiału690 ma odrębny odbiór1CPU1GPU i Windows690v2140CPU155GPU (14 obejrzanych obrazów), output/reset39-windows690-material-return-release-acceptance.json. Nowe przestrzenne znaczniki692:4CPU4GPU,33PNG/8 nowych obejrzanych obrazów, output/reset39-spatial-markers-acceptance.json. Kryształ, cztery starty, drzewa, włókna, kotwy, wejście wrogów i usuwanie na górnej ścianie; wspólna historia i formatv1. Pełne486 oraz eksport692 uruchomiono oddzielnie, wynik jeszcze nieodebrany. M0:3 kompletne przepływy pakowanego UV i poleByte,12 nowych/733 wszystkichPythonPASS,39 raportów80 źródeł; aktywne powiązanie enumu i wygląd biomów nadal nieustalone. Cały plan pozostaje otwarty.


## Window39 current698 reconciliation

Native698 static own object art is accepted4CPU4GPU: orbit-only Models checkbox, seven authored objects/eighteen mesh instances/twelve shared groups; edit modes use pins. No actor scene instantiation, AI or colliders; fitting uses logical marker positions instead of headless renderer readback. Native695 brush feedback is accepted4CPU4GPU: green add/red remove/yellow paint prospective and held cells, release commits once, Escape cancels; render-only feedback never mutates history. These are own Blockhold assets, not reference appearance.

Latest verified standalone Windows remains695 (186CPU203GPU378PCK12normalframes16image content reviews), which includes brush feedback but predates698 object models. Compiled698v1 and diagnosticv2 fail one of200 CPU assertions: expected model top>23.8, observed22.66, despite strict enclosure and all projected corners passing. Under diagnosis; neither package is accepted. Original failures preserved.

Inventory698490 is not490PASS. Full692486 remains separate/running; frozen690484/484 independently verified. M0 now767PythonPASS,41reports80sources; column metadata verified statically, active rendering and reference version unverified. No MapProjectv1 schema change.


M10/M11 okno40:699 naprawia pełny Transform3D skompilowanych modeli bez instancjonowania encji (5CPU4GPU); Windows699 niezależnie odebrany201CPU219GPU380PCK12klatek17obrazów, oryginalna asercja wysokości zachowana.701 dodaje wspólne skróty historii warstwy/3D, ochronę tekstu i anulowanie trzymanego gestu (4CPU4GPU, cztery skale i obrazy). Zamrożony692486/486PASS niezależnie sprawdzony; nowy pełny701493 dopiero trwa. M0 pozostaje767Python/41raportów80źródeł; cały plan otwarty.


Okno40 dalsze M10/M11:705 pobiera materiał z dokładnie wyświetlanej siatki bez zużywania historii (4CPU4GPU, cztery nowe obejrzane obrazy);703 pokazuje konkretne naprawy po dwóch rzeczywistych porażkach mapy i ukrywa HUD/tooltip w ładowaniu (4CPU2GPU,12obrazów8bezpośrednio+4identyczne). Wstępne porażki i pierwsze zielone wyniki z wykrytą wadą wizualną zachowano. Windows705 niezależnie odebrany246CPU268GPU380PCK12klatek21obrazów. Bieżący497 to tylko inwentarz; pełny starszy701493 nadal trwa. M0:797Python/43raporty80źródeł, bez przypisania px do średnicy wokseli lub niepotwierdzonej wersji referencji. Kandydat709 zapisuje jawne reguły próby w odrębnym formaciev2, ale jeszcze nie jest odebrany ani wdrożony do głównego kodu.


### Okno40 — kandydat709, stan częściowy

Opcjonalne reguły próby projektu są zamrożone w output/reset40-map-project-rules-numeric-manifest.json.8 zestawów CPU przeszło;5GPU kończy się kolejno pod wspólną blokadą. Osiem rzeczywistych obrazów nowego selektora w skalach75/100/125/150% obejrzano. Początkowy kandydat miał2PASS6FAIL z powodu numerycznego JSON i typowanego Array.has; wszystkie porażki i wtórne ScriptErrors zachowano. Poprawiona walidacja nadal odrzuca boolean, ułamki, obce profile i nadmiarowe pola. Bez jawnego wyboru pozostaje dokładny formatv1; jawny wybór korzysta z v2. Nie oznacza to ukończenia M10. Eksport reset40-windows709-project-rules-v1 jest osobnym kandydatem; README pozostaje przy odebranym705. Weryfikator przyszłego odbioru: .godot/accept_reset40_map_project_rules.py, uruchomić dopiero po5/5GPU.


### Odbiór709 — reguły próby projektu

Zakończono8CPU5GPU i przegląd8 nowych rzeczywistych obrazów. Źródła709, UID658, części raportów, logi, obrazy oraz ZIP sprawdzono niezależnie; pierwotne1RED i kandydat2PASS6FAIL zachowano z wtórnymi ScriptErrors. Raport output/reset40-map-project-rules-acceptance.json.500 jest tylko inwentarzem347CPU148GPU5długich. Skompilowany709v2 ma271CPU PASS; GPU, normalny start i niezależny odbiór są osobne. README705 pozostaje aktualnym odebranym pakietem. M10 i cały plan nadal otwarte.


### Okna41/42 — generator714 i pełny709

714 tworzy edytowalny projekt z istniejącego ziarna/układu bez zmiany parametrów generatora. Potwierdzenie, praca w tle, anulowanie z zachowaniem Redo, ochrona nowszego szkicu, pełne znaczniki, plik/3D/rzeczywista próba i powrót odebrane7CPU4GPU/16obrazów; output/reset42-generated-project-acceptance.json. Windows714 odebrany290CPU318GPU386PCK12klatek27obrazów. Pełny starszy709 zakończył500/500PASS i ma niezależną weryfikację źródeł/UID/raportów/logów/PNG/ZIP: output/reset42-frozen709-full-verification.json. Nowa pełna714503 (349CPU149GPU5długich) kontroler107540 trwa osobno;503 to jeszcze nie503PASS. M0:811Python44raporty80źródeł,7pełnych przepływów podglądu i10typów pól; lokalna skala i parametr _Radius nie dowodzą śladu w świecie. Wbudowany atlas level20 pozostaje eksploracją. Cały M10 i plan pozostają otwarte.


2026-10-30 window42 M0:852Python PASS,46 accepted metadata reports,82 fingerprinted sources. Report45 reads selected level20 AtlasComponent116 (592bytes,15 terrain rows,12 VisualEntry descriptors,padding2048/8/0); report46 verifies15 complete lookup/cache/callback method flows and22 typed fields. No texture pixels, shader behavior, active runtime atlas or1.1.10a claim. Acceptance output/reset42-python-atlas-lookup-result.json; earlier evidence preserved. Native714503 matrix remains separate and running. Candidate718 original Blockhold surface palettes are not yet accepted/promoted.


2026-10-30 window42 MAIN718 accepted:6CPU3GPU24newactualimages; original prototype upper Dirt palettes Lato/Pustynia/Zima, strict projectv3/sourcev2 and exact default legacy envelopes. Real private save restore/corrupt preflight, frozen file/browser/3D/trial/return, unchanged physics and other colors. Windows718 independently318CPU352GPU388PCK12normalframes33contentimages(20direct13exact-byte714), source/PCK/harness/PNGCRC+decoded scanlines/ZIPCRC+allentrySHA verified. Acceptance output/reset42-biome-caps-acceptance.json and output/reset42-windows718-release-acceptance.json. Full714503 remains separate and running; current718506 inventory only. Camera occlusion found at125/150has separate722 candidate, no main promotion yet. No fullbiome/referencepixel/secondPC/fullparty/M10/wholeplan claim.


2026-10-30 window42 MAIN722 accepted6CPU3GPU34imageintegrity(18direct16exact-byte718): actual authored starter neighborhood frames into largest HUD-free rectangle at75/100/125/150percent, frustum math and manual-target guard. No procedural overview, physics/source/palette/save-isolation changes. output/reset42-authored-view-acceptance.json. Initial mixed-indent parser failure preserved. Windows722v1newfixture lacked Stone and preflight correctly refused start;v2same runtime corrects onlyfixture, acceptance pending. Windows718 independently accepted remains current package. Full714503running, latest722509queued on original714handle+creationtime+terminal report guard. No fullbiome/M10/wholeplan claim.


Window42 quota stop: primary91used/9remaining, nextresume2026-10-30T16:19:24Z. MAIN722 native6CPU3GPU accepted; Windows722v2builder terminal538CPU576GPU but independent acceptance still pending, README718 retained.13changed smoke images viewed/23same718 verified; normal frames/source/PCK/ZIP remain gated. M0 classification873Python47reports82sources independently accepted. Full714503 running; full722509 waits original714handle+creationtime+terminal report. All jobs/results retained; wholeplan remains open.


2026-10-30 Okno43: M2 usuwa zakleszczenie ruchomego cywila IDLE wracającego po ustąpieniu naprzeciw uzbrajanej jednostki. MAIN724 odebrany14CPU(w tym naturalny długi)6GPU,6 obejrzanych obrazów; naturalna gospodarka CPU128/0 GPU125/0 bez darmowych zasobów i zmiany terminów. Oryginalne722508/509 zachowano. Pełny724511 i Windows724 trwają. M8 ma osobny otwarty błąd wczesnego licznika ludności po Load w pauzie. Cały plan pozostaje otwarty.


01.11.2026 okno44: pełny724511(354CPU152GPU5długich) niezależnie zweryfikowany, Windows724 odebrany538CPU576GPU390PCK37obrazów13direct24same722; pierwotny ZIP dowodów z powtórzoną identyczną nazwą zachowano, nowy unikalny ZIP i raportv2 są kanoniczne. MAIN726 publikuje ludność i szczegóły HUD po kompletnej transakcji Load również w pauzie/klatce fizyki; RED12/2, GREEN12/0CPU13/0GPU, odbiór8CPU3GPU6obrazów. Pełny726513 i eksportWindows726 trwają. Cały plan, pełne docelowe partie i drugi komputer pozostają otwarte.


01.11.2026 Okno44: MAIN728 poprawia początkowy odczyt minimapy5CPU3GPU6obrazów; RED9/3→GREEN9/0CPU10/0GPU, budżety64kolumn/1ms zachowane. Inwentarz728515 jest osobny; pierwotny błąd metadanych naprawiony z archiwum726, poprzedni raport zachowany, kanoniczny odbiórv2. M0 ma898Python48raportów84źródła i statycznie związane pola rodziny1.1.10a, pełna etykieta1.1.10a.98ca; aktywny UI i globalnytarget_game_version_verified nadal false. Pełny726513/freshTraining726 są w toku; Windows726 ma niezależny odbiór538CPU576GPU390PCK37obrazów. Cały plan pozostaje otwarty.


02.11.2026 okno44: Windows728 niezależnie odebrany538CPU576GPU390PCK12klatek37obrazów(16direct21same726); źródła/UID/PCK/ZIP/PNG zweryfikowane, cały harness722 zachowany. Początkowe nietrafne przypisanie identyczności normalnej klatki odrzucone przed odbiorem; oryginalny weryfikator zachowano, nowy obraz obejrzano bez zmiany produktu. README wskazuje728. Świeży pełny naturalny Trening726 CPU odebrany195/0 VICTORY3fale6wrogów,kryształ100,time1,900s/90s,oryginalni8pomocników,rzeczywista płatna gospodarka i Save/Load. Pełne726513 i zakolejkowane728515 pozostają osobne i nieukończone. Cały plan otwarty.


02.11.2026 M2/M7: MAIN729 usuwa tworzenie pełnych tablic komórek podczas samego liczenia dokładnej trasy dla formacji. Ten sam AStar, reguły wyjścia z palety i pamięć braku drogi. Odbiór output/reset44-group-scale-acceptance.json:10CPU2GPU2obrazy, nowy test27/0, dwa porównania361/0 z identycznym przypisaniem miejsc dla1/10/50/100/256jednostek. Kontrolowane mediany50:63,663→37,675ms,256:167,770→142,565ms na współdzielonym obciążeniu; bez odbioru FPS/M7, nadal konieczne dalsze ograniczenie kosztu dużych grup. Pierwszy fixture miał błąd argumentów i logi zachowano; brak nowej metody1/1 nie jest dowodem błędnych dawnych tras. Dokument docs/ai/GROUP_ROUTE_PREFLIGHT_COST.md. Inwentarz729516 tylko357CPU154GPU5long; Windows728 i pełne726513/zakolejkowane728515 to wcześniejsze fingerprinty. Cały plan otwarty.


02.11.2026 okno45: pełny zamrożony726513/513(355CPU153GPU5long) i728515/515(356CPU154GPU5long) niezależnie zweryfikowane względem dokładnych inwentarzy, źródeł/UID, każdej części raportu i logów, skrótów obrazów oraz pełnych CRC/SHA archiwów. Raporty output/reset45-frozen726-full-verification.json i output/reset45-frozen728-full-verification.json. Nie oznacza to ponownego obejrzenia każdego historycznego obrazu ani całej partii/całego planu. Główny729 ma późniejszą optymalizację10CPU2GPU. Kandydat porcjowania grup pozostaje osobny i nieodebrany: CPU39/0, lecz fizyka50 jednostek ujawniła blokady ruchu i jest nadal naprawiana.


02.11.2026 okno46, M2/M7 — nadal izolowany kandydat: naprawiono cykl nieaktualnego ustąpienia oraz utratę gałęzi dojścia przy ponawianiu ruchu. Wersja740 przeszła35CPU11GPU i fizyczne50 po dwóch Save/Load, ale nowe czyste testy wykazały niedostępne wejście na schody oraz nakładanie celów równoczesnych grup;740 nie zintegrowano.744 dodaje porcjowane128-węzłowe odkrywanie rzeczywistego dojścia, zachowuje8 prób AStar na krok oraz rozdziela cele przygotowanych i przywróconych żądań. Fizyczne6 na schodach przechodzi13/0 z Save/Load na podejściu i odstępem kapsuł, dwie grupy po5 przechodzą6/0, rezerwacje15/0. Pełny wybrany odbiór744 to38CPU PASS i11GPU PASS,1GPU FAIL:48/50 w90,008s przy4706 klatkach. Niezależny raport output/reset46-group744-failed-verification.json i archiwum niepowodzenia zachowują źródła/UID/części/logi/13PNG. Obraz sześciu i nieukończonej grupy obejrzano. To nie jest odbiór pozytywny.

Odrębny wariant bez kopiowania niezmiennego rekordu w każdej klatce przeszedł niezależne8CPU1GPU,50/50 w89,278s (21/0,4942 klatki).722ms zapasu nie stanowi gwarancji stabilnej wydajności. Porównanie50 aktorów po1000 odświeżeń: mediany355487µs poprzednio i262264µs po zmianie, identyczny zapis i gotowość; bez roszczenia FPS. Kolejny zamrożony wariant ogranicza budowanie niezmiennych indeksów celów/przodków i wykluczeń, unieważnianych także po Stop. Weryfikacja9CPU/1GPU i dalszych29CPU/11GPU pozostaje osobna; nie zmieniono50 aktorów,90s, szybkości1,5 ani czasu1. Main729 i odebrany Windows728 pozostają aktualne;528 jest tylko inwentarzem kandydata. Smoke eksportu zachowuje stare asercje i ma nowe prawdziwe zapisy plikowe podczas planowania/ruchu, lecz nowy eksport nie został jeszcze uruchomiony. Cały plan pozostaje otwarty.

02.11.2026 koniec okna46: osobny wariant najbliższego bezpiecznego ustąpienia został odrzucony:8CPU PASS,50CPU FAIL 35/50 w90008ms/5349klatkach; GPU nie uruchomiono. Raport output/reset46-cohort-parking-failed-verification.json. Nie zintegrowano żadnego prototypu; main729/678 i Windows728 zachowane. Pozostało9% limitu, automatyzacja ustawiona na rzeczywisty reset+1s:02.11.2026 23:19:32UTC. Cały plan otwarty.

### Okno 47 — ruch grupowy w głównym katalogu

Ograniczono zbędne zapytania o trasę do miejsca ustąpienia i uproszczono wyszukiwanie jednostki blokującej pole. Krótsze ustąpienie jest dopuszczalne po dotarciu pozostałych członków grupy i po sprawdzeniu zajętości, rezerwacji, trasy przechodzącej jednostki oraz możliwości powrotu. Wcześniejsze warianty z samą optymalizacją zapytań oraz z samą optymalizacją wykrywania blokady zakończyły próbę GPU z wynikiem 49/50.

Przyjęty wariant przeszedł 38 prób CPU i 12 GPU w izolacji. Wszystkie 50 jednostek dotarło do celu w dwóch przebiegach GPU po 87,510 s i 87,858 s przy limicie 90 s. Zweryfikowano raporty, skróty i 15 obrazów. Po integracji przeszło kolejnych 12 prób CPU i 3 GPU. Dowody zapisano w `output/reset47-group-final-pair-candidate-acceptance.json` oraz `output/reset47-main744-cache-integration-controller.json`. Macierz 528 prób i eksport Windows mają osobne raporty.

Po pierwszym wdrożeniu test pakietu Windows zatrzymał się na 49 z 50 jednostek po 90,263 s. W osobnym wariancie ograniczono odczyty encji podczas odświeżania formacji i przebudowę indeksu członków. Eksport tego wariantu przeszedł 603 kontrole CPU i 643 GPU, a 50 jednostek dotarło po 87,882 s w próbie GPU z zapisem i odczytem plików. Sprawdzono 396 wpisów PCK, 12 klatek uruchomienia oraz 39 obrazów, w tym 18 bezpośrednio. Po przeniesieniu tych dwóch zmian do głównego katalogu test GPU dał 48 z 50 po 90,006 s. Przywrócono dwa pliki z kopii poprzedniego odebranego kodu. Eksport pozostaje dowodem dla odrębnego wariantu. Brakujące 478 prób uruchomiono na zamrożonych źródłach odpowiadających przywróconemu kodowi.

Następna próba odtworzyła zbędny postój po dotarciu jednostki zależnej. Bramka ruchu nakładała ponownie 0,2 s zwłoki w każdej klatce oczekiwania, mimo że nie wykonywała nowego zapytania o trasę. Test samej bramki dał 8/9 przed poprawką i 9/9 po niej. Poprawka zachowuje trwającą zwłokę po rzeczywistej blokadzie. Scenariusze fizyczne i renderowanie są sprawdzane osobno.

Poprawka bramki ruchu weszła do głównego kodu po pozytywnych 38 próbach CPU, 12 GPU i powtórce GPU50 w izolacji oraz 3 CPU i 1 GPU po integracji. Lokalny pakiet Windows v3 odpowiada tym samym źródłom. Przeszedł 603 kontrole CPU i 643 GPU, w tym ruch 50 jednostek po zapisie i wczytaniu po 86,693 s w próbie GPU. Pełna macierz wcześniejszego zamrożonego wariantu oraz naturalny Trening biegną osobno.

Kandydat M3/M8 przywraca osobno liczbę partii i docelowy zapas po zmianie trybu. Próba z celem 47 odtworzyła cztery błędy na 13 kontroli przed poprawką. Po poprawce przeszła próba CPU i cztery GPU, a obrazy potwierdziły cel 47 i komunikat obsługujący dowolne stanowisko. Integracja kandydata oczekuje po resecie limitu.

### M3/M8 — ilości w trybach produkcji, 04.11.2026

W głównym kodzie przełączanie trybów zachowuje niezależnie liczbę partii i docelowy zapas. Podpowiedź odróżnia partie receptury od sztuk produktu, a komunikaty wyboru obejmują wszystkie stanowiska. Świeża próba CPU i cztery próby GPU przeszły na głównych źródłach. Test polityki sprawdza także rzeczywiste kliknięcie stanowiska i cel 47 po przełączeniu trybów. Raporty znajdują się w output/reset48-main-production-quantity-headless.json i output/reset48-main-production-quantity-gpu.json.

W odrębnej próbie naturalnego Treningu CPU na źródłach sprzed tej zmiany osiągnięto zwycięstwo, ale jedna ze 196 kontroli nie przeszła. Rozkaz ataku na przeciwnika w trakcie kroku przyjęło trzech z czterech rycerzy. Zachowano zapis i ślad rozkazu do dalszej diagnostyki.


Lokalny eksport Windows z poprawką produkcji przeszedł 603 kontrole CPU i 643 GPU. W próbie ruchu po zapisie i wczytaniu dotarło 50 z 50 jednostek w 84,325 s. Sprawdzono 396 wpisów PCK i 39 obrazów. [Odbiór pakietu](../../output/reset48-windows744-production-acceptance.json).


### M2/M5 — przyjęcie ataku przy chwilowo zajętym dojściu, 04.11.2026

Rozkaz ataku sprawdza istnienie dojścia po terenie i może zaczekać na wolne miejsce przy przeciwniku. W trakcie pościgu jednostki nadal wybierają wolne pozycje i zadają obrażenia dopiero przy fizycznym kontakcie. Próby potwierdziły atak bez ponawiania rozkazu po zwolnieniu pozycji, odrzucenie celu odciętego terenem oraz zachowanie rozkazu po wczytaniu. W głównym katalogu przeszły 4 zestawy CPU i 2 GPU. Odtworzenie starszego zapisu przyjęło 4 z 4 rozkazów na poprzednim kodzie. Świeży naturalny Trening na poprawce pozostaje oddzielną próbą. [Raport integracji](../../output/reset48-main-attack-traffic-acceptance.json).


### M7 — koszt wydania grupowego rozkazu ataku, 04.11.2026

W kontrolowanej próbie CPU 50 jednostek przyjęło rozkaz na osiągalny cel. Samo wydanie rozkazu wykonało 100 zapytań o ścieżkę, a mediana trzech powtórzeń wyniosła 38,342 ms. Cel za fosą szeroką na dwa pola odrzuciło poprawnie wszystkich 50 jednostek. W tym przypadku wykonano 200 zapytań, z medianą 106,008 ms. Pomiar izoluje wywołanie rozkazu na syntetycznych rolach wojskowych. Próba wydajności całej partii pozostaje otwarta.


W głównym kodzie zapamiętujemy małe odcięte obszary grafu terenu do kolejnej zmiany grafu. Gdy wynik nie rozstrzyga dojścia, walidacja nadal sprawdza trasę i omija pola zajęte przez wroga. W kontrolowanej próbie 50 jednostek cel odcięty odrzucano bez zapytań A*, z medianą 39,464 ms zamiast 106,008 ms. Cel osiągalny pozostał blisko 39 ms. Integracja przeszła 5 zestawów CPU i 2 GPU. [Raport](../../output/reset48-main-cached-reachability-acceptance.json).


### M1/M2/M11 — świeży Trening po poprawce przyjmowania ataku, 04.11.2026

Naturalny Trening CPU na ziarnie 12345 przeszedł 195 kontroli. Czterech rycerzy uzbrojono z własnej gospodarki. Rozgrywka objęła wczytanie stanu w trakcie uzbrajania oraz trzy fale i pokonanie sześciu przeciwników. Kryształ zakończył partię ze 100 HP. Wszystkie jednostki przyjęły rozkazy w sześciu zarejestrowanych atakach grupowych. Próba obejmuje kod sprzed optymalizacji grafu i zabezpieczenia znikającego celu. [Raport](../../output/reset48-attack-traffic-natural-training-acceptance.json).


### M2 — przeciwnik usunięty podczas rozkazu grupowego, 04.11.2026

Przed zapisaniem ataku gra ponownie sprawdza cel, ponieważ powiadomienie o zatrzymaniu jednostki może wywołać zmianę świata. Jeśli cel usunięto, rozkaz nie odwołuje się do zwolnionego obiektu. Wynik zawiera liczbę przyjętych poleceń, a jednostki, które nie otrzymały ataku, zachowują wcześniejsze rozkazy. Kontrolowana reprodukcja zgłaszała wcześniej dwa błędy skryptu. Główny katalog przeszedł 4 próby CPU i 1 GPU. [Raport](../../output/reset48-main-attack-target-lifecycle-acceptance.json).


### M2 — jednostka usunięta w trakcie rozkazu grupowego, 04.11.2026

Jeśli wcześniejsze powiadomienie usunie późniejszego członka grupy, dyspozytor pomija tę jednostkę i wydaje rozkaz pozostałym. Przed wykonaniem sprawdza również, czy jednostka nadal należy do świata i nadawcy. Test grupy z trzema rycerzami potwierdził prawidłowy wynik dwóch przyjętych rozkazów bez błędu skryptu. W głównym katalogu przeszły 3 zestawy CPU i 1 GPU. [Raport](../../output/reset48-main-attack-actor-lifecycle-acceptance.json).

Wcześniejszy zamrożony wariant formacji przeszedł pełne 528 prób: 367 CPU, 156 GPU i 5 długotrwałych. Sprawdzono zgodność raportów z inwentarzem oraz sumy plików dowodowych. Pełna regresja bieżących źródeł jest osobnym przebiegiem. [Raport starszego wariantu](../../output/reset48-historical-final-pair-full-acceptance.json).


Regresja zamrożonych źródeł zakończyła część CPU z wynikiem 363/364. Cztery asercje jednego testu oczekiwały dawnych podpowiedzi z dwiema recepturami. Zaktualizowany test sprawdza wybór trybu, stanowiska i produktu oraz wyjście z trybu. Przeszedł 88/88 kontroli w głównym katalogu. Zmiana dotyczy wyłącznie testu. Oryginalny raport CPU pozostaje zachowany, a próby GPU i długotrwałe biegną na zamrożonych źródłach.


W Invasion podczas przygotowania i między falami HUD pokazuje numer nadchodzącej fali, czas w formacie mm:ss i liczbę wrogów. Dane pochodzą z bieżącego profilu, w tym Treningu. Próby CPU potwierdziły zapowiedzi i odczyt faz, a próba GPU wyświetliła zapowiedź przed pierwszą i drugą falą po wczytaniu. Sprawdzono obie klatki w 1280 × 800. [Raport](../../output/reset50-invasion-forecast-acceptance.json).


Menu Invasion pokazuje przed startem czas przygotowania, przerwy i liczebność każdej fali. Opis korzysta z bieżących reguł profilu Standard lub Trening. Powrót do Sandbox przywraca opis spokojnej budowy. Dwa zestawy CPU i jeden GPU przeszły. Zweryfikowano oba profile w 1024 × 768 oraz zapis, odczyt i restart Treningu. Próba GPU zgłosiła przy zamknięciu dwa niezwrócone obiekty ObjectDB, których źródło pozostaje do ustalenia. [Raport](../../output/reset50-invasion-menu-acceptance.json).


HUD Sandbox pokazuje stan kryształu i informację o spokojnej budowie bez najazdów. Invasion nadal pokazuje liczbę wrogów i zapowiedź fali. Próby sesji CPU i GPU przeszły, a oba widoki sprawdzono w 1280 × 800. W dodatkowych próbach Treningu CPU i GPU ostrzeżenie ObjectDB nie powtórzyło się. [Raport](../../output/reset50-sandbox-status-acceptance.json).

Szczegóły zapisu Invasion pokazują nazwę profilu i stan fali z chwili zapisu. Podgląd korzysta ze sprawdzonej zawartości slotu. Przeszły dwa zestawy CPU i dwa GPU. Widok zapisu Treningu sprawdzono w 1024 × 768. [Raport](../../output/reset50-invasion-save-details-acceptance.json).

### M1/M8 — powrót do zapisu z ekranu wyniku, 05.11.2026

Ekran wyniku umożliwia wczytanie wybranego slotu, gdy istnieje zapis. Zapis trwającej partii otwiera się w pauzie. Zapis zakończonej partii przywraca jej wynik. Błąd wczytania jest widoczny na ekranie wyniku i zachowuje bieżący stan. Panel dopasowuje wysokość po zawinięciu tekstu. Próby renderowania obejmują zwycięstwo i porażkę w 1280 × 800. [Raport](../../output/reset50-result-load-fit-acceptance.json).

Szczegóły slotu gry na mapie autorskiej pokazują tytuł z definicji dołączonej do sprawdzonego zapisu. Sloty map proceduralnych nadal pokazują ziarno generatora. Przeszły dwa zestawy CPU i dwa GPU, w tym zapis Sandbox na mapie autorskiej i przegląd jego okna szczegółów. [Raport](../../output/reset51-authored-save-title-acceptance.json).

HUD gry na mapie autorskiej pokazuje ten sam tytuł podczas nowej partii i bezpośrednio po wczytaniu. Sprawdzono rzeczywistą rozgrywkę Sandbox na mapie autorskiej oraz sesje proceduralne Sandbox i Invasion. Przeszły dwa zestawy CPU i dwa GPU. [Raport](../../output/reset51-authored-hud-title-acceptance.json).

Pełna próba Treningu CPU na ziarnie 12345 zakończyła się zwycięstwem w naturalnym tempie gry. Uzbrojono czterech rycerzy z własnej produkcji i wczytano zapis w trakcie uzbrajania. Odparto trzy fale i pokonano sześciu przeciwników, a kryształ zakończył partię ze 100 HP. Przeszło 195 z 195 kontroli. Próba dotyczy zamrożonej wersji z wczytywaniem z ekranu wyniku, sprzed zmian tytułów map autorskich. [Raport](../../output/reset51-singleplayer-natural-training-acceptance.json).

Menu pauzy dopasowuje wysokość do zawartości po otwarciu i po zmianach rozmiaru tekstu. Próba CPU i dwie próby GPU objęły otwarcie klawiszem Escape, działanie przycisków oraz obsługę slotów na wszystkich czterech skalach UI. Sprawdzono klatkę pauzy w 1280 × 800. [Raport](../../output/reset51-pause-fit-acceptance.json).

Lokalny eksport Windows ze źródeł użytych w pełnej próbie Treningu przeszedł 607 kontroli CPU i 647 GPU. Przetestowano wczytanie zapisu z ekranu wyniku i zapowiedź fali w szczegółach zapisu Treningu. Sprawdzono ZIP, zgodność źródeł, 396 wpisów PCK oraz 12 klatek startowych. Pakiet powstał przed zmianami tytułów map autorskich i menu pauzy. [Raport](../../output/reset51-windows-singleplayer-fit-acceptance.json).

### M1 — pomiar obrony Standard na Przesmyku, 05.11.2026

Świeża próba CPU na aktualnych źródłach, z ziarnem 12345, w normalnym tempie i bez dodatkowych murów. Pierwszy rycerz otrzymał rozkaz obrony po 256,30 s, około 44 s przed pierwszą falą. Trzech rycerzy uzbrojono po 460,47 s. Pierwsza fala została odparta, a druga zniszczyła kryształ po 543,17 s. Pokonano trzech z sześciu wydanych wrogów. Spośród 146 kontroli nie przeszedł warunek zwycięstwa. Zachowano zapis sprzed ustawienia pierwszego rycerza i końcowy zapis porażki. To wynik jednej strategii. [Raport](../../output/reset51-standard-siege-observed-outcome.json).

Dwie próby CPU z tego samego zapisu, po uzbrojeniu pierwszego rycerza, porównały obronę punktu z obroną uzupełnioną grupowymi rozkazami ataku na widocznych wrogów. Drugi wariant przyjął wszystkie siedem poleceń dla jednostek w czterech grupowych atakach. Oba warianty odparły pierwszą falę i pokonały trzech z sześciu wydanych przeciwników. Porażka nastąpiła po 543,10 s i 544,15 s. Czasy uzbrojenia posiłków różniły się między przebiegami. Pierwszą, błędną próbę skryptu zachowano osobno. [Porównanie](../../output/reset51-standard-tactics-observed-comparison.json).

Wariant późnej budowy osłony rozpoczął się po uzbrojeniu trzeciego rycerza w 419,78 s. Gra przyjęła pierwszy z dwóch kamiennych projektów, ale żaden blok nie został ukończony. Druga fala ponownie zniszczyła kryształ. Próba ujawniła opóźnienie budowy w tej strategii. Skuteczność ukończonej osłony pozostaje do sprawdzenia. [Raport](../../output/reset51-standard-fortification-observation.json).

W osobnej próbie CPU z obserwacją zadań dostępne były dwie luźne sztuki kamienia. Cywil przyjął zlecenie, odebrał materiał i ukończył oba bloki po 418,32 s i 421,97 s, przed drugą falą. Kryształ padł po 541,80 s. Odparto jedną falę i pokonano dwóch z sześciu wydanych wrogów. Próba obejmuje konkretną dwublokową osłonę. Wcześniejszy postój nie powtórzył się, a jego przyczyna pozostaje nieustalona. [Próbki i zapis projektu](../../output/reset51-standard-fortification-diagnostics-observation.json).

### M8 — osobny poradnik Sandbox, 06.11.2026

Poradnik spokojnej gry prowadzi przez zbieranie surowców, pierwsze deski, magazyn, budowę i utrzymywanie zapasu. Sam projekt budowy nie zalicza kroku. Ukończony blok i aktywna polityka zapasu są sprawdzane na bieżąco. Zapis nadal używa dotychczasowego formatu postępu, a Invasion zachowuje ścieżkę przygotowania obrony. Przeszła jedna próba CPU i dwie GPU. [Raport](../../output/reset51-sandbox-guide-acceptance.json).

Pełne próby gospodarki Sandbox na aktualnych źródłach, Przesmyku i ziarnie 12345 dały 128 kontroli CPU i 129 GPU bez błędów. Pierwsze deski powstały po około 44 s, a pierwszy rycerz otrzymał wytworzony miecz po około 265 s czasu gry. Sprawdzono tożsamość miecza po zapisie i odczycie oraz obejrzano klatkę z gry. [Raport](../../output/reset51-sandbox-natural-current-acceptance.json).
