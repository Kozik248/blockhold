# Blockhold — audyt projektu i plan dojścia do pełnej gry

Data: **11 października 2026**. Audyt źródeł: commit **412e63f**, czysty katalog roboczy przed rozpoczęciem. Silnik uruchomiony podczas audytu: **Godot 4.7.2 / Jolt**; renderowanie: **Forward+ / D3D12, GeForce GTX 1650**.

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
