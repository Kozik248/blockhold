# Blockhold — opis zmian

- Potwierdzenia importu/eksportu map są złote, błędy czerwone; komunikaty wyjaśniają niezgodny format, wersję, generator i problem zapisu.
- Cywil w drodze po opłacone wyposażenie może ustąpić w mijance bez utraty rezerwacji stojaka.

- Zapisany projekt można przemianować w osobnym oknie; zmiany pliku poza grą, błąd zapisu i anulowanie zachowują pozostałe układy.
- Biblioteka zachowuje istniejący plik odzyskiwania .tmp zamiast nadpisywać go podczas kolejnego zapisu; nieudany zapis pozostawia przechwycony układ do ponowienia.
- Zapis i usuwanie projektu zachowują zmiany biblioteki wykonane poza grą; zmieniony lub uszkodzony plik nie jest zastępowany nieaktualną kolekcją.
## 0.1.0-dev

- Dodano postawę Trzymaj pozycję: zakończenie rozpoczętego kroku i zwykła walka w obecnym zasięgu bez pościgu, trwały zapis oraz przycisk dla wybranych wojskowych.

- Usprawniono rezerwacje materiałów przy zamykaniu sceny i zmianie dojścia do palety, rozdzielono miejsca grupowego ataku oraz doprecyzowano automatyczną produkcję pierwszego miecza.

Wersja rozwojowa. To nie jest deklaracja ukończenia całej gry.

- Trzy wybierane autorskie mapy: Jedna wyspa, Archipelag pięciu wysp i Przesmyk z zachodnią osadą.
- Zwijany panel informacji zachowujący liczniki materiałów, kryształu i przeciwników.
- Wybór ziarna mapy, ręczne sloty z nazwami i miniaturami, autozapis oraz zachowanie profilu przy wczytaniu i restarcie.
- Cywil sprawdza wolną trasę odbioru składnika i preferuje wolne miejsce dostawy przed zabraniem ładunku.
- Odczytowa walidacja planu pierwszego wydobycia kamienia zachowuje dojście z wykopu do osady.
- Numer wersji widoczny w menu i zapisany w manifeście lokalnego wydania; opis zmian dołączony do pakietu obok informacji o silniku i dźwięku.

- Poradnik opisuje oszczędną kolejność dwóch magazynów i pierwszego miecza; długie instrukcje zachowują responsywny układ po zmianie skali interfejsu.

- Budowa zachowuje luźne surowce przy stanowisku; odczyt starszego zapisu przenosi zagłębione małe przedmioty na pobliską wolną podporę z zachowaniem ich tożsamości.

- Rycerze z rozkazem obrony reagują na wroga w swojej strefie także przed dotarciem do chwilowo zajętego punktu.

- Poradnik wyjaśnia automatyczne zamawianie miecza przez stojak; naturalna minimalna gospodarka, opłacone przezbrojenie i Save/Load mają powtarzalny test CPU/GPU. Obrona zachowuje zwykły odstęp skanowania po dotarciu do punktu.

Pełne partie i balans, biomy, kilka osad, kooperacja/PvP, edytor wymiany zawartości i test na drugim komputerze pozostają otwarte. Metadane aplikacji są oddzielne od wersji silnika Godot. Projekt nie zawiera przejętej muzyki ani grafiki Castle Story.

- Opcjonalny fundament kusznika: osobna klasa, model kuszy, fizyczne bełty i zapis amunicji, bez nowych produktów w domyślnym katalogu. Opis zaznaczenia aktualizuje się od razu po zmianie klasy lub jednostek.

- Planowanie Ataku uwzględnia koniec już rozpoczętego kroku wroga; rzeczywiste zasady kontaktu i obrażeń pozostają bez zmian.

- Projekty: dodano lokalny eksport i import pojedynczego układu JSON, numerowanie kopii przy kolizji nazw oraz ochronę bibliotek zmienionych lub uszkodzonych na dysku. Okno plików dopasowuje się do skali interfejsu; zatwierdzone plany nadal wymagają normalnej budowy i materiałów.

## Przyrost map i bibliotek642

- Zmiana nazwy i niezależne kopie projektów; zachowanie zmian zewnętrznych i plików odzyskiwania.
- Wczytywanie i eksport jawnego ziarna i układu mapy, z zachowaniem wybranego trybu, profilu i zapisów.

- Przycisk Edytor otwiera osobny warstwowy szkic terenu: malowanie, usuwanie, wybór obszaru oraz cofanie i ponawianie pociągnięć. Szkic nie ma jeszcze trwałego zapisu na dysk ani uruchomienia jako partii.


### Edytor własnych map i próba rozgrywki
- Projekt mapy zapisuje teren i znaczniki, także nieukończone; import wcześniejszych plików terenu pozostaje dostępny.
- Narzędzia kryształu, startów jednostek, roślinności i wejścia wrogów mają wspólną historię cofania.
- Testuj mapę uruchamia własny świat; powrót przywraca projekt i historię. Próba nie korzysta z zapisów rozgrywki.
- Główny kryształ korzysta z kompletnej sceny wizualnej. Błędna mapa pokazuje powód i pozwala wrócić do edytora.


### Przeglądarka i pędzle edytora
- Lokalne projekty map można przeglądać według nazw, odświeżać i wczytywać; pliki odczytywane są w tle na kolejnych stronach. Zmieniony plik wymaga ponownego wyboru.
- Kwadratowe i okrągłe pędzle przyspieszają malowanie warstw. Całe pociągnięcie ma jeden krok cofania/ponawiania.
- Powrót z próby mapy przywraca także wybrany pędzel; nakładające się znaczniki są widoczne jednocześnie.
- Odroczony fokus po zamknięciu edytora sprawdza, czy menu nadal należy do drzewa sceny.

29.10.2026: edytor mapy otrzymał odczytowy podgląd3D całego szkicu ze znacznikami, obrotem, przybliżeniem i powrotem do edycji warstwy. Aktualny pakiet Windows680 poprzedza tę zmianę.

29.10.2026: przestrzenne dodawanie, usuwanie i malowanie terenu, sześciany/kule oraz wspólne Cofnij/Ponów z warstwą. Szybkie pociągnięcia mają osobne kroki historii; kamera ma przesuwanie ŚPM i dopasowanie całej mapy. Dotychczasowy format projektów pozostaje obsługiwany.


2026-10-29 window38: TestMap return now preserves selected terrain material (Ruda fixture), alongside brush/tool/view. RED1 failing CPU suite; GREEN1CPU +1GPU passed,25CPU/29GPU checks,4 PNG hashes and returned editor visually reviewed. Acceptance: output/reset38-material-return-acceptance.json; current690 material-return manifest/sourceZIP. Frozen full484 and accepted Windows690v1 predate this two-file patch; no claim of full matrix/export coverage for it. Whole plan remains open.

29.10.2026: edytor3D pozwala ustawić kryształ, cztery starty cywilów, drzewa, włókna, kotwy i wejście wrogów na górnej ścianie terenu. Wspólne cofanie i format MapProjectv1; znaczniki pozostają kolorowymi punktami. Odbiór źródeł692:4CPU4GPU, pełna historyczna regresja przestrzennego690:484/484PASS.

29.10.2026: podgląd pędzla3D pokazuje przyszłe i trzymane komórki bez zmiany szkicu: zielone dodawanie, czerwone usuwanie, żółte malowanie. Zakończenie gestu zatwierdza pokazane zmiany; Esc anuluje. Odbiór źródeł695:4CPU4GPU, odrębny render-only MultiMesh z limitem4096.

29.10.2026: w trybie Obracaj edytor3D pokazuje istniejące modele Blockhold: drzewa, włókna, kryształ i statyczne postaci na startach. Przełącznik Modele obiektów; edycja używa czytelnych znaczników. Bez instancjonowania AI i fizyki. Dopasowanie kamery uwzględnia pełne modele i logiczne pozycje znaczników także w headless. Odbiór698:4CPU4GPU.


### 2026-10-30 - transformacje eksportu i historia edytora

Podgląd własnych modeli odczytuje pełny Transform3D zapisany w skompilowanych scenach, zachowując położenie koron drzew i pozostałych części. Nadal nie tworzy encji ani kolizji. Edytor warstwy i3D obsługuje Ctrl+Z, Ctrl+Y oraz Ctrl+Shift+Z we wspólnej historii. Pola tekstowe zachowują własne Cofnij; otwarte operacje plików i przeglądarka blokują skróty projektu. Cofnięcie podczas trzymanego pociągnięcia najpierw je anuluje, a puszczenie myszy nie zatwierdza anulowanej zmiany.


### 2026-10-30 - pobieranie materiału i naprawa mapy

Tryb Pobierz materiał wybiera materiał widocznej komórki dopiero po puszczeniu myszy; aktualizuje obie palety bez zmiany projektu ani historii. Escape anuluje wybór. Nieudana rzeczywista walidacja mapy podaje wskazówkę dotyczącą drzew, kamienia lub rozdzielonych startów. Ekran błędu dopasowuje tekst do widoku i ukrywa HUD rozgrywki; powrót zachowuje dokładny szkic i historię.


### 2026-10-30 - reguly proby przypisane do projektu mapy

Projekt moze zapamietac Sandbox lub istniejacy profil Inwazji. Wybor dziala we wspolnej historii i przechodzi przez zapis, odczyt oraz przegladarke map. Domyslne Z menu gry zachowuje format1; jawne reguly korzystaja z wersji2. Proba nie zmienia ustawien zwyklej gry ani zapisow rozgrywki.


### 2026-10-30 — edytowalny projekt z ziarna i układu

Generuj z ziarna tworzy pełny teren, roślinność i znaczniki istniejącego układu bez uruchamiania partii. Potwierdzenie pokazuje zamrożone ziarno i układ; anulowanie zachowuje poprzedni szkic i historię. Praca odbywa się w tle, a nowsze zmiany szkicu chronią się przed spóźnionym wynikiem. Gotową mapę można zmienić, zapisać i uruchomić jako izolowaną próbę.


Window42 MAIN718 accepted6CPU3GPU24newactualimages; Windows718318CPU352GPU388PCK. Original upper Dirt surface palettes Lato/Pustynia/Zima, strict portable projectv3/authored-sourcev2; exact old defaults, shared history, frozen file/browser/3D/trial and ordinary save restore; invalid restore atomic, physics unchanged. Fullbiomes and M10 remain open.


2026-11-01: cywil wracający po ustąpieniu potrafi ponownie zwolnić ciasne przejście dla uzbrajanej jednostki, zachowując cel i rzeczywisty miecz. Wczytanie w pauzie od razu publikuje zgodne liczniki ludności oraz szczegóły HUD. Poprawki724/726 odebrane14CPU6GPU i8CPU3GPU; pełny724511 niezależnie zweryfikowany, pełny726513 oraz aktualny eksport są oddzielnymi testami. Cały plan pozostaje otwarty.


01.11.2026: minimapa po zmianie świata usuwa stary obraz i znaczniki oraz najpierw odczytuje rzeczywistą okolicę kryształu, zachowując budżet64kolumn/1ms na porcję. Wskaźnik Mapa… oznacza trwający skan.728 odebrano5CPU3GPU; pełne515 i eksport są osobne. Dotychczasowe reguły, mapa, kamera, zadania i identyfikatory nie są zmieniane przez odświeżanie.


02.11.2026 M2/M7: MAIN729 usuwa tworzenie pełnych tablic komórek podczas samego liczenia dokładnej trasy dla formacji. Ten sam AStar, reguły wyjścia z palety i pamięć braku drogi. Odbiór output/reset44-group-scale-acceptance.json:10CPU2GPU2obrazy, nowy test27/0, dwa porównania361/0 z identycznym przypisaniem miejsc dla1/10/50/100/256jednostek. Kontrolowane mediany50:63,663→37,675ms,256:167,770→142,565ms na współdzielonym obciążeniu; bez odbioru FPS/M7, nadal konieczne dalsze ograniczenie kosztu dużych grup. Pierwszy fixture miał błąd argumentów i logi zachowano; brak nowej metody1/1 nie jest dowodem błędnych dawnych tras. Dokument docs/ai/GROUP_ROUTE_PREFLIGHT_COST.md. Inwentarz729516 tylko357CPU154GPU5long; Windows728 i pełne726513/zakolejkowane728515 to wcześniejsze fingerprinty. Cały plan otwarty.
