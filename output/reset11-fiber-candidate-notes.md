# Produkcja włókien — kandydat w trakcie regresji, 19.10.2026

Prywatny projekt: `.godot/fiber-production-reset10`. Główna gra pozostaje na odebranych 468 źródłach; nowego łańcucha jeszcze do niej nie przeniesiono. Snapshot kandydata obejmuje 475 zwykłych źródeł i pięć pomocniczych narzędzi GD, łącznie 480 fingerprintów. Archiwum: `output/reset11-fiber-candidate-sources.zip`.

Kandydat dodaje do normalnego katalogu włókna roślinne, linę i tkaninę oraz budowane za dwie rzeczywiste deski Krosno. Rodzime rośliny dają po dwa fizyczne włókna; zwykłe rozkazy zbioru, transport, magazyn, dostawy i kontakty animacji realizują dwie receptury: 10 włókien → 1 tkanina lub 1 lina, po 10 jednostek pracy. Zapis zachowuje gatunek, oryginalne ID oraz częściowy postęp. Trwała strefa zbioru odzyskuje własne dostępne zasoby także po odtworzeniu oczekującej puli; ruda pozostaje poza jej filtrem.

Ilości i jednostki pracy pochodzą ze statycznych danych instalacji opisanych przez `m0-installed-plant-work.json`, `m0-installed-direct-recipes.json` i `m0-installed-recipe-bundles.json`. Nie są pomiarem czasu runtime. Koszt budowy, modele, kolidery, kadencja animacji i deterministyczne rozmieszczenie do 24 roślin przy bazie są autorskimi decyzjami Blockhold. Nie potwierdzono pełnej zgodności referencji.

Przy nowej zawartości pełna stara macierz wykazała niepełny obrys prefabrykatu oraz dwa oczekiwania liczące osiem domyślnych prefabrykatów. Zachowano przerwane raporty, logi i obrazy w `reset10-fiber-first-matrix-aborted.zip` (CPU 25/26, GPU 11/12; niepełne przebiegi). Obrys Krosna poprawiono do pełnej komórki. Asercje nadal sprawdzają geometrię i materiały, a liczbę legalnych prefabrykatów zmieniono na dziewięć, uwzględniając Krosno. Fixture GPU ponownie uruchamia kontroler rozkazów, dzięki czemu prawdziwe przyciski przekazują komendy do fizyki.

Po poprawkach: `block_catalog_test` 886 sprawdzeń PASS; `block_icon_render_test` 231 PASS; `fiber_production_render_test` 73 PASS przy niezmienionych 480 źródłach. Ten ostatni wykonuje opłaconą budowę, zbiór 20 różnych włókien, obie fizyczne serie, zapis w trakcie pracy i po zakończeniu, odrzucenie czterech nieprawidłowych gatunków przed rozbiórką świata oraz prawdziwe kliknięcia wyboru i anulowania w czterech skalach UI. Obraz `fiber-production.png` obejrzano: widoczne autorskie Krosno i rośliny, interfejs mieści się w oknie.

Uruchomiono świeże pełne 234 CPU i 79 GPU na tym samym zamrożonym źródle. Dwa długie zestawy nie zostały ponowione. Raporty przyrastają w prywatnym `output/reset11-fiber-full-headless.json` i `reset11-fiber-full-gpu.json`; wynik całej macierzy i spójność źródeł można potwierdzić dopiero po jej zakończeniu. Przed promocją należy rozpatrzyć wszystkie błędy i sprawdzić niezmienność bazy głównej. Cały PLAN_CASTLE_STORY.md pozostaje otwarty.

## Audyt pozostałych założeń i eksporter M0

Przebieg v1 zatrzymano przy CPU 6/234 i GPU 12/79 (wszystkie ukończone profile PASS), ponieważ niezależne krótkie testy potwierdziły dalsze stare założenia: pięć grup w filtrach, osiem prefabrykatów i dwie receptury. Archiwum: `reset11-fiber-matrix-v1-aborted.zip`; źródła v1 pozostają w poprzednim archiwum. Zmieniono oczekiwania na rzeczywisty katalog, zachowując przełączanie konkretnych bitów, granice stref, rezerwacje, zapis i negatywne maski spoza katalogu. Nowe legalne bity nie są traktowane jako uszkodzenie zapisu.

Wykryto też rzeczywistą lukę eksportera: odczytywał tylko pierwszą recepturę każdej stacji i siedem historycznych ID. Nowe 41 asercji pokazało sześć błędów przed poprawką. Eksporter iteruje teraz wszystkie produkty i kanoniczne zasoby, zachowując ID domyślnych receptur i historyczne aliasy oraz nieznane pola referencji. Po poprawce 41/41 PASS; aktualny prototyp ma 51 rekordów, w tym obie receptury Krosna i trzy nowe zasoby. Pięć profili CPU PASS; GPU rozszerzonej logistyki PASS; osobny powtórzony test GUI zbierania PASS po uzupełnieniu brakującego importu w teście.

Zamrożony kandydat v2: nadal 475+5 źródeł, 32 zmienione/dodane pliki względem głównych 468. `reset11-fiber-candidate-v2-sources.zip` i `reset11-fiber-v2-checkpoint.json`. Główna gra niezmieniona. Pełna regresja v2 dopiero przed nami; żadnego przerwanego przebiegu nie uznano za kompletny.

## Dalszy przegląd rezerwacji — wymagana poprawka przed integracją

Osobny pięciokontraktowy probe na niezmienionych źródłach v2 potwierdził dwa błędy: ponowne wywołanie adaptera strefy podczas istniejącego CHOP_TREE potrafi dodatkowo zarezerwować dostępne luźne włókno jako HAUL. Źródłem jest odzysk sprawdzany przed dotychczasowym warunkiem właściciela ścinania. Pierwsza próba bez uśpienia bryły była nierozstrzygająca i jest oddzielnie zachowana; rozstrzygający test wymaga realnej dostępności zasobu w strefie. Dowód: `reset11-forestry-claim-probe-ready.json/.log`. Główna gra nie otrzymała tej zmiany. Strażnik promocji blokuje integrację do rozwiązania ustalenia.

Zachować spójność trwającej pełnej macierzy v2. Po jej zakończeniu przenieść kontrolę aktywnej rezerwacji przed odzysk, dodać trwały test pojedynczego przydziału i sprawdzić normalny odzysk/pulę, strefy, obsadę, cleanup i logistykę CPU/GPU. Nie oznaczać wcześniejszej macierzy jako sprawdzającej późniejszą poprawkę ani nowy test.

## Tożsamość własnych prefabrykatów — druga poprawka przed integracją

Pełny przebieg v2 wykazał również, że prywatne Krosno15 zajęło historyczne `BlockType.CUSTOM=15`. Niezmieniony `prefab_world_test` nie mógł zarejestrować własnej stacji i zakończył się kaskadą ośmiu asercji oraz błędem indeksu. Nie zmieniamy starego CUSTOM ani fixture: nieopublikowane Krosno otrzyma jawne `LOOM=200`, dane stacji i nowe testy odwołają się do tej tożsamości. Stare bajty15 i prefabrykaty15..19 pozostaną sprawdzane przez istniejącą integrację i dodatkową asercję enumu. Tych źródeł jeszcze nie zastosowano do trwającej macierzy.

Pozostałe znane niepowodzenia v2: dwie asercje testowych grup=6, każda na CPU/GPU, oraz globalny negatywny mask32, który po dodaniu zasobów stał się legalnym bitem. Poprawki nadal mają wymagać odrzucenia niedozwolonego bitu przez sam kamieniołom i odrzucenia maski poza całym aktualnym katalogiem.

Po ukończeniu v2 planujemy pełną spójną macierz v3:235 CPU+79 GPU, po krótkiej kontroli naprawionych ścieżek. Z uwagi na zmianę nieopublikowanej tożsamości, enumu, danych i rezerwacji nie będziemy nazywać poprzednich mieszanek pełnym aktualnym PASS. Dwa długie zestawy pozostają osobno i nie są tu ponawiane. Główna gra nadal na468 odebranych źródłach.
