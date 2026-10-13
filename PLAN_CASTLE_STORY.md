# Blockhold — audyt projektu i plan dojścia do pełnej gry

Data: **11 października 2026**. Audyt źródeł: commit **412e63f**, czysty katalog roboczy przed rozpoczęciem. Silnik uruchomiony podczas audytu: **Godot 4.7.2 / Jolt**; renderowanie: **Forward+ / D3D12, GeForce GTX 1650**.

**Realizacja planu:** BH-000 ukończony; BH-001 rozpoczęty; BH-002–007 wdrożone w opisanym zakresie. Aktualny raport i dalsze
zadania znajdują się w [sekcji 12](#12-realizacja-planu). Poniższy audyt pozostaje
historycznym punktem startowym, nie opisem zmian wykonanych po commicie 412e63f.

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

Szczegóły: [raport JSON](output/audit-2026-10-11.json), [logi, harness i warianty diagnostyczne](output/audit-2026-10-11-logs.zip), [aktualny start gry](output/audit-2026-10-11-game.png), [aktualny katalog prefabów](output/audit-2026-10-11-catalog.png).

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
[REGRESSION.md](REGRESSION.md).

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

Dowody: [zbiorczy raport](output/bh-000-regression.json),
[źródłowe raporty i logi wszystkich prób](output/bh-000-regression-logs.zip).
Raport zachowuje historię pierwszych porażek, timeoutów i przerwanej diagnostyki;
nie zastępuje ich pozornym PASS. Aktualny profil to Xeon E5-2696 v3 / RTX 3060,
Godot 4.7.2 / Jolt / Forward+ / D3D12; nie jest to GTX 1650 z pierwotnego audytu.

**BH-001 — rozpoczęty.** [REFERENCE_REGISTER.md](REFERENCE_REGISTER.md)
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
Dowody: [CPU](output/m0-developer-regression.json),
[GPU](output/m0-developer-gpu.json), [trwałe logi](output/m0-developer-logs.zip),
[oznaczenie w grze](output/m0-developer-mode.png).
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
zakres: [GAME_COMMANDS.md](GAME_COMMANDS.md).

Walidacja: **11 unikalnych zestawów PASS, 14 przebiegów i 598 asercji**.
Osiem zestawów CPU, trzy GPU oraz powtórzenie poleceń/migracji/odzyskiwania
po zaostrzeniu kontroli formatu. Dedykowany test ma finalnie 31 asercji,
obejmujących też ID przeciwników, duplikat między typami encji oraz błędny
nagłówek zapisu. Dowody: [CPU](output/m0-command-regression.json),
[GPU](output/m0-command-gpu.json), [końcowa próba formatu](output/m0-command-targeted.json),
[trwałe raporty i logi](output/m0-command-logs.zip).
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
Dowody: [CPU](output/m0-economy-regression.json), [GPU](output/m0-economy-gpu.json),
[końcowa próba](output/m0-economy-targeted.json), [logi](output/m0-economy-logs.zip).
Nie powtarzano pełnej regresji ani benchmarków. Szczegóły: [GAME_COMMANDS.md](GAME_COMMANDS.md).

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
Dowody: [CPU](output/m0-marker-regression.json), [GPU](output/m0-marker-gpu.json),
[wszystkie próby i logi](output/m0-marker-logs.zip). Kontrakt: [GAME_COMMANDS.md](GAME_COMMANDS.md).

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
Dowody: [akceptacja](output/m0-chop-targeted.json), [CPU](output/m0-chop-regression.json),
[GPU](output/m0-chop-gpu.json), [raporty i logi](output/m0-chop-logs.zip).
Kontrakt: [GAME_COMMANDS.md](GAME_COMMANDS.md).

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
Dowody: [CPU](output/m0-rearm-regression.json), [GPU](output/m0-rearm-gpu.json),
[końcowa akceptacja](output/m0-rearm-targeted.json), [raporty i logi](output/m0-rearm-logs.zip).
Kontrakt: [GAME_COMMANDS.md](GAME_COMMANDS.md).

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
Dowody: [akceptacja](output/m0-crystal-targeted.json), [CPU](output/m0-crystal-regression.json),
[GPU](output/m0-crystal-gpu.json), [raporty i logi](output/m0-crystal-logs.zip).
Kontrakt: [GAME_COMMANDS.md](GAME_COMMANDS.md).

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
Dowody: [akceptacja](output/m0-resource-targeted.json), [CPU](output/m0-resource-regression.json),
[GPU](output/m0-resource-gpu.json), [raporty i logi](output/m0-resource-logs.zip).
Kontrakt i granice zakresu: [GAME_COMMANDS.md](GAME_COMMANDS.md).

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
Dowody: [akceptacja](output/m0-cargo-targeted.json), [CPU](output/m0-cargo-regression.json),
[pokwitowania](output/m0-cargo-receipts.json), [GPU](output/m0-cargo-gpu.json),
[raporty i logi](output/m0-cargo-logs.zip). Kontrakt: [GAME_COMMANDS.md](GAME_COMMANDS.md).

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
Dowody: [końcowa weryfikacja](output/m0-deferred-verified.json),
[akceptacja](output/m0-deferred-targeted.json), [pierwsza regresja CPU](output/m0-deferred-regression.json),
[końcowy pracownik CPU](output/m0-deferred-marker-cpu.json), [GPU](output/m0-deferred-gpu.json),
[raporty i logi](output/m0-deferred-logs.zip). Kontrakt: [GAME_COMMANDS.md](GAME_COMMANDS.md).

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
Dowody: [akceptacja](output/m0-collapse-targeted.json), [CPU](output/m0-collapse-regression.json),
[GPU](output/m0-collapse-gpu.json), [raporty i logi](output/m0-collapse-logs.zip).
Kontrakt: [GAME_COMMANDS.md](GAME_COMMANDS.md).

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
Dowody: [akceptacja](output/m0-construction-targeted.json),
[CPU](output/m0-construction-regression.json), [GPU](output/m0-construction-gpu.json),
[raporty i logi](output/m0-construction-logs.zip). Kontrakt: [GAME_COMMANDS.md](GAME_COMMANDS.md).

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

Dowody danych: [protokół](REFERENCE_CATALOG.md), [katalog](output/reference-catalog.md),
[JSON](output/reference-catalog.json), [źródła historyczne](data/castle_story_reference.json).
Dowody testów: [akceptacja](output/m0-reference-targeted.json),
[CPU](output/m0-reference-regression.json), [GPU](output/m0-reference-gpu.json),
[raporty, dane i logi](output/m0-reference-logs.zip).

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

Dowody: [reguły i format zapisu](GAME_SESSION.md),
[finalna akceptacja](output/m1-session-final.json),
[regresja CPU](output/m1-session-regression.json),
[menu/ustawienia/generacja](output/m1-session-ui-regression.json),
[GPU](output/m1-session-gpu.json), [raporty i logi](output/m1-session-logs.zip),
[menu](output/session-menu.png), [Sandbox](output/session-sandbox.png),
[Invasion](output/session-invasion.png).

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

Dowody: [reguły, zapis i ograniczenia](WAVE_DIRECTOR.md),
[CPU](output/m1-waves-regression.json), [integracja CPU](output/m1-waves-integration-second.json),
[GPU](output/m1-waves-gpu.json), [start/restart GPU](output/m1-waves-session-gpu.json),
[raporty i logi](output/m1-waves-logs.zip), [zwycięstwo](output/invasion-victory.png),
[porażka](output/invasion-defeat.png).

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

Dowody: [format i zachowanie](TASK_INTENTS.md), [finalna kolejka](output/m2-intents-final.json),
[CPU produkcji](output/m2-intents-physics.json), [GPU produkcji](output/m2-intents-physics-gpu.json),
[ścinanie/przyzwanie](output/m2-intents-actions.json), [własność](output/m2-intents-ownership.json),
[migracje/zapis](output/m2-intents-migration-regression.json),
[pracownicy](output/m2-intents-workers-regression.json), [raporty i logi](output/m2-intents-logs.zip).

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

Dowody: [sterowanie, zapis i ograniczenia](UNIT_ORDERS.md),
[finalna granica](output/m2-orders-final-core.json), [regresja](output/m2-orders-regression.json),
[fizyka CPU](output/m2-orders-physics-final.json), [GPU](output/m2-orders-gpu-final.json),
[selekcja GPU](output/m2-orders-input-second.json), [raporty i logi](output/m2-orders-logs.zip).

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

Dowody: [opis i ograniczenia](FIRST_GAME_HELP.md),
[zebrana akceptacja](output/m2-help-acceptance.json),
[GPU i selekcja](output/m2-help-final.json),
[grupy i karty](output/m2-help-summary-final.json),
[regresje](output/m2-help-regression-final.json),
[podgląd](output/first-game-help.png), [raporty i logi](output/m2-help-logs.zip).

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

Dowody: [format, zachowanie i zakres](FIRST_GAME_HELP.md),
[zebrana akceptacja](output/m2-tutorial-acceptance.json),
[cała partia CPU](output/m2-first-party-cpu-final.json),
[cała partia GPU](output/m2-first-party-gpu-first.json),
[obraz końca ćwiczeń](output/first-party-complete.png),
[blokady i fizyka](output/m2-blockers-physics-second.json),
[cele i migracja](output/m2-tutorial-progress-first.json),
[regresja sesji](output/m2-tutorial-session-regression.json),
[raporty i logi](output/m2-tutorial-logs.zip).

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

Dowody: [definicje i migracja](ECONOMY_CATALOG.md),
[akceptacja](output/m3-economy-acceptance.json),
[definicje/prefaby](output/m3-economy-final-core.json),
[stare zapisy i ID](output/m3-economy-save-first.json),
[migracja/zależności](output/m3-economy-migration-first.json),
[fizyka i stosy](output/m3-economy-physics-first.json),
[cała partia i render GPU](output/m3-economy-final-gpu.json),
[raporty/logi](output/m3-economy-logs.zip).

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

Dowody: [sterowanie i format](PRODUCTION_QUEUE.md),
[zebrana akceptacja](output/m3-queue-acceptance.json),
[3 kłody/6 desek](output/m3-batches-physics-first.json),
[dwa zwroty i końcowy miecz](output/m3-queue-physics-first.json),
[zależności](output/m3-queue-dependency-first.json),
[przyciski i paginacja](output/m3-queue-input-second.json),
[regresja](output/m3-queue-final-regression.json),
[raporty/logi](output/m3-queue-logs.zip).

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

Dowody: [polityki i zapis](PRODUCTION_QUEUE.md),
[akceptacja polityk](output/m3-policy-acceptance.json),
[częściowy checkpoint/Jolt](output/m3-policy-physics-third.json),
[polityki GPU](output/m3-policy-input-first.json),
[filtry i zapis](STOCKPILE_FILTERS.md),
[akceptacja filtrów](output/m3-filters-acceptance.json),
[przekierowanie Jolt](output/m3-filters-physics-second.json),
[ustawienia GPU](output/m3-filters-input-second.json),
[regresja wejścia](output/m3-filters-final-input.json),
[raporty polityk](output/m3-policy-logs.zip), [raporty filtrów](output/m3-filters-logs.zip).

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

Dowody: [końcowa akceptacja](output/m3-economy-final-acceptance.json),
[pauza rzeczywistej automatyzacji](output/m3-policy-pause-physics-third.json),
[plik wspólnych reguł](output/m3-economy-rules-file-first.json),
[diagnostyka](output/m3-economy-final-diagnostics.json),
[GPU 720](output/m3-economy-final-ui-720.json),
[zastąpiona paleta](output/m3-economy-final-replacement.json),
[podgląd 720](output/stockpile-filter-720.png),
[archiwum raportów i logów](output/m3-economy-final-logs.zip).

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

Dowody: [reguły i migracja](EQUIPMENT_IDENTITY.md),
[akceptacja](output/m3-equipment-acceptance.json),
[plik i katalog](output/m3-equipment-final-save.json),
[rzeczywisty obieg](output/m3-equipment-final-physics.json),
[obieg GPU](output/m3-equipment-gpu-physics.json),
[regresja selekcji/panelu](output/m3-equipment-reference-gpu.json),
[archiwum](output/m3-equipment-logs.zip).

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
Limity planera są opisane w [regułach ruchu grup](GROUP_MOVEMENT.md).

Dowody: [akceptacja](output/m2-group-acceptance.json),
[preflight i DTO](output/m2-group-final-core.json),
[rzeczywista przebudowa podczas marszu](output/m2-group-navigation-midmarch-first.json),
[brama i oczekiwanie GPU](output/m2-group-gpu-physics.json),
[PPM/panel](output/m2-group-navigation-final-input.json),
[wspólny plik i regresja rozkazów](output/m2-group-file-physics-regression.json),
[archiwum](output/m2-group-logs.zip).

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

Dowody: [reguły i ograniczenia](WORKER_TRAFFIC.md),
[akceptacja](output/m2-traffic-acceptance.json),
[mijanie i brama](output/m2-traffic-third-integration.json),
[schody/odczyt](output/m2-traffic-stairs-first.json),
[transport](output/m2-traffic-haul-first.json),
[gospodarka](output/m2-traffic-economy-regression.json),
[GPU](output/m2-traffic-gpu-physics.json),
[wejście](output/m2-traffic-final-input.json), [archiwum](output/m2-traffic-logs.zip).

Dodatkowa regresja sesji potwierdza odczyt fal i odrzucenie świeżego rozkazu
po wyniku także przy chwilowo odblokowanej pauzie UI. Pierwszy limit 180 s
przerwał końcową migrację bez błędu skryptu; pełny ponowny przebieg zakończył
się PASS po 186 s: [raport](output/m2-group-session-waves-final.json).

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

Dowody: [reguły](SELECTION_GROUPS.md),
[akceptacja](output/m2-selection-groups-acceptance.json),
[klawisze/plik](output/m2-selection-groups-final-file.json),
[regresja wejścia](output/m2-selection-groups-final-regression.json),
[720p](output/selection-groups.png), [archiwum](output/m2-selection-groups-logs.zip).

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

Dowody: [reguły](CHOP_AREA.md), [akceptacja](output/m3-chop-area-acceptance.json),
[preflight/wejście](output/m3-chop-area-final-core-input.json),
[rzeczywiste ścinanie](output/m3-chop-area-physics-first.json),
[fizyka GPU](output/m3-chop-area-gpu-physics.json),
[panel](output/m3-chop-area-queue-second.json),
[intencje](output/m3-chop-area-intents-regression.json),
[archiwum](output/m3-chop-area-logs.zip).

### M3 — edycja priorytetów intencji

**8 zestawów PASS, 83 asercje.** GameCommand v10 dodaje zmianę priorytetu
−10…10 istniejącej własnej intencji. Panel produkcji i ścinania udostępnia
pole liczbowe. Wyższy priorytet decyduje o następnej pracy; nie przerywa
rozpoczętej, nie zeruje czasu ani nie zwraca zarezerwowanych materiałów.
Automatyczne zależności dziedziczą priorytet i reagują na kolejną zmianę.
Save/load zachowuje wybór. Błędny typ/zakres, nieaktualny ID, stara wersja
rozkazu, ponowne wykonanie oraz pauza nie wywołują nieprawidłowej zmiany.
Native CPU/GPU sprawdza wybór dalszego drzewa o wyższym priorytecie po odczycie.

Dowody: [reguły](PRODUCTION_QUEUE.md),
[akceptacja](output/m3-priority-acceptance.json),
[archiwum](output/m3-priority-logs.zip).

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

Dowody: [obsługa](SAVE_SLOTS.md), [720p](output/save-slots.png),
[akceptacja](output/m11-save-slots-acceptance.json),
[archiwum](output/m11-save-slots-logs.zip).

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

Dowody: [reguły](PRODUCTION_QUEUE.md), [ekran](output/manual-queue.png),
[akceptacja](output/m3-manual-queue-acceptance.json),
[archiwum](output/m3-manual-queue-logs.zip).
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

Dowody: [reguły](TASK_MARKERS.md), [ekran](output/marker-activity.png),
[akceptacja](output/m3-marker-activity-acceptance.json),
[archiwum](output/m3-marker-activity-logs.zip).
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

Dowody: [reguły](TASK_MARKERS.md), [karta 720p](output/marker-worker-limit.png),
[akceptacja](output/m3-marker-worker-limit-acceptance.json),
[archiwum](output/m3-marker-worker-limit-logs.zip).
Nie wykonano pełnej regresji 157 zestawów ani benchmarków armii. Dalej pozostają
trwałe ogólne strefy ścinania/zbierania/sprzątania, tunele i kolejne zmierzone
łańcuchy; limit kopalni nie domyka całego M3.
