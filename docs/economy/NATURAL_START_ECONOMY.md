# Naturalne pierwsze gospodarki — pomiar scenariusza

Zamrożony kandydat568 wykonał42 rzeczywiste pierwsze gospodarki:20 pojedynczych wysp,20 archipelagów i2 przesmyki. Zwykłe Chop/Mine/Blueprint/Craft zużyły wydobyty kamień na Cieślę i jedną z trzech naturalnych kłód na dwie fizyczne deski. Czterej cywile zachowali prędkość1.5, czas1 i pierwotne role. Wszystkie grupy mają dokładnie te same hashe568 źródeł.

| Profil | Prób | Minimum [s sesji] | Mediana | Maksimum |
|---|---:|---:|---:|---:|
| single.v1 | 20 | 18.55 | 39.02 | 92.43 |
| archipelago.v1 | 20 | 14.87 | 37.95 | 57.28 |
| siege.v1 | 2 | 23.62 | 36.13 | 48.65 |

Czas sesji obejmuje pracę, transport, budowę i pierwszą partię. Każda grupa używa tego samego podstawowego wyboru konstrukcyjnie legalnego, osiągalnego miejsca Cieśli. Nie zastosowano dawnych eksperymentalnych nadpisań miejsca pracy V3–V5. Poprawka odczytowego planu kopania na77777 wybiera trzy zwykłe rozkazy Mine zachowujące drogę powrotną; nie zmienia generatora, terenu startowego, zasobów ani prędkości.

To pomiar Blockhold na obecnym hoście i wybranych ziarnach. Nie jest pomiarem Castle Story, FPS ani dowodem balansu lub wygranej Invasion. Źródła są kandydatem568; odbiór głównej integracji i kolejnego release mają osobne raporty.

[Wiersze CSV](../../output/reset21-natural-first-economy-metrics.csv), [pełne dane i hashe](../../output/reset21-natural-first-economy-metrics.json). Cały plan pozostaje otwarty.


<!-- reset23-minimum-defender:begin -->
### M1/M7/M8/M11 — minimalna naturalna gospodarka i poradnik, 23.10.2026

Na naturalnej mapie siege.v1/12345 puste stojaki tworzą zwykłe zapotrzebowanie na miecz i jego składniki. Nowy długi test przechodzi od czterech oryginalnych cywilów i pustego terenu do opłaconych warsztatów, stojaka, dwóch filtrowanych palet i rycerza. Automatyczna produkcja zużywa dwie z trzech kłód drzewa; jedna zachowuje oryginalne ID. Odczyt zachowuje cztery ID postaci i dokładny opłacony miecz. Czas1, prędkość1.5, bez przyznawania sprzętu lub edycji terenu poza normalnym wydobyciem.

Główne579 zaliczyło5CPU/3GPU, w tym112 kontroli naturalnego CPU i121 GPU. Pierwszy rycerz powstał po238.23s CPU i280.07s GPU czasu sesji w tych dwóch próbach Sandbox; to próbki jednej mapy i strategii, bez gwarancji czasu dla wszystkich map lub graczy. Natywny kadr45°/−65° pokazuje całego rycerza z wyposażeniem, osadę i liczniki3 cywilów/1 wojskowego po rzeczywistym Save/Load. [Odbiór źródeł579](../../output/resume-2026-10-23-reset23-minimum-defender-acceptance.json), [osobny przegląd końcowego obrazu](../../output/reset23-minimum-defender-main-visual-review.json).

Poradnik wyjaśnia, że pusty stojak automatycznie zamówi miecz; ręczne Zleć produkcję dodaje osobną partię. Nowe ślady, migawki i obrazy mają osobne nazwy dla CPU i GPU. Test CPU `natural_first_defender_test.gd` jest piątym długim zestawem; natywny wariant znajduje się w grupie GPU. Bieżąca standardowa macierz to285CPU+110GPU=395, a pięć długich CPU pozostaje osobno. Pełne395 są przygotowane i czekają na zakończenie zamrożonej391 dla573; nie deklarujemy jeszcze ich PASS. Nieuruchomioną kolejkę historycznych575 zastąpiono aktualnymi579, zachowując jej snapshot i pojedynczy test kontrolera.

Poprawka budżetu obrony usuwała podwójne odliczanie po dotarciu do punktu: kontrolowany test240 ticków/4 sekund fizyki zmienił10 skanów na7 przy budżecie najwyżej9, z tym samym celem i opłaconym mieczem. Skupiony test, pięć powiązanych CPU i natywny test kandydata przeszły; główne5CPU/3GPU obejmują tę regresję. To liczba wywołań AI, bez pomiaru FPS.

Osobna świeża Invasion na domyślnych300s/60s i falach2/4/6 utworzyła pierwszego rycerza po275.62s, a trzy żywe opłacone zestawy po479.02s; zwykła grupowa obrona przydzieliła różne miejsca. Pierwszą falę odparto, drugą przegrano po550.72s, pokonując4 z6 wydanych wrogów.146 kontroli/1FAIL to niezaliczony warunek zwycięstwa, bez błędów GDScript; dane i poprawny odczyt końcowej porażki zachowano. [Wynik z ograniczeniami](../../output/reset23-natural-minimum-invasion-v2-result.json). M1 i cały plan pozostają otwarte; następną strategią może być wcześniejsze wydobycie dodatkowej rudy równolegle z budową. Starsze ręczne warianty z dublowanymi partiami i przestojem drugiego składnika zachowano w `output/reset23-natural-manual-and-demand-history.zip`; nie zostały przepisane na zielone wyniki.

[Rzeczywisty Windows579](../../output/resume-2026-10-23-reset23-windows579-release-acceptance.json) zaliczył42CPU/46GPU i12 klatek normalnego startu. To lokalny pakiet, bez publikacji i testu na drugim komputerze. Katalog odczytano ponownie:30 hashy wejściowych i92 rekordy z niezmienionymi faktami referencji.
<!-- reset23-minimum-defender:end -->


<!-- reset24-natural-observations:begin -->
### 24.10.2026 — wcześniejsza ruda i odczyt żywego ruchu

Świeża Invasion siege.v1/12345 na niezmienionych300s/60s/2,4,6 wydała zwykłe rozkazy dodatkowej rudy po145.55s; oba wydobycia skończyły się do151.08s. Pierwszy opłacony rycerz powstał jednak po341.02s. Partia przegrała pierwszą falę po392.27s, bez pokonanych z dwóch wydanych wrogów;131 kontroli/2FAIL obejmują brak kolejnego miecza przed końcem oraz niewygranie partii. Końcowy zapis i jego odczyt są poprawne, bez błędów skryptów lub silnika. [Wynik i ograniczenia](../../output/reset24-natural-early-ore-result.json). Ta obserwacja nie uzasadnia uznania wcześniejszej rudy za poprawę ani ogólnego werdyktu o balansie.

Osobny świeży GPU z dawnym ręcznym zamawianiem dodatkowych partii zaliczył118 kontroli i utworzył rycerza po284.65s. Co2 sekundy gry zapisywał także żywe ścieżki, cele ustępowania, oczekiwanie na ruch i miejsce pobrania. W tej próbie nie odtworzono dawnego zastoju drugiego składnika. [Wynik i pełny ślad](../../output/reset24-manual-live-traffic-result.json). Nie uznajemy starej przyczyny za dowiedzioną ani naprawioną; jeden udany przebieg nie zamyka tej obserwacji.

Oddzielna poprawka zamykania sceny581 usuwa potwierdzony błąd zwrotu pokwitowań do odłączonego korzenia gruzu: [odbiór](../../output/resume-2026-10-24-reset24-escrow-exit-acceptance.json). Nie zmienia wydobycia, szybkości, parametrów walki lub domyślnych300 sekund. Próby prywatnych reguł600s mają osobne dane i nie oznaczają zmiany zasad głównej gry.
<!-- reset24-natural-observations:end -->


<!-- reset24-natural-final-observations:begin -->

### Okno24 — dalsze jawne wyniki nieudanych strategii

Świeży focus trzema rycerzami przy domyślnym300 zakończył się porażką398.70s (131 kontroli,2 błędy,1/2 wrogów pokonany; pierwszy miecz241.28s). Prywatny600 osiągnął trzy opłacone miecze442.65s i poprawny odczyt dokładnego stanu armii, ale przegrał852.10s:159 kontroli,1 błąd zwycięstwa,3/6 pokonanych, pierwsza fala ukończona. [Dane300](../../output/reset24-natural-focus3-300-v2-result.json), [dane prywatnego600](../../output/reset24-natural-focus3-600-v2-result.json).

Adaptacyjny prywatny600, z dodatkową rudą wydobytą po wcześniejszych wykopach i drugim naturalnie ściętym drzewem, rzeczywiście osiągnął cztery opłacone mieczeID246/254/255/265 po628.40s oraz dokładny odczyt armii. Strategia przegrała852.15s, pokonując4/6 wrogów (176 kontroli,1 błąd zwycięstwa). To nie wcześniejsza próba four600, która utknęła przed uzbrojeniem czwartej jednostki. [Wynik i logi](../../output/reset24-natural-adaptive4-600-result.json).

Dwa odczyty rzeczywiście zarobionego zapisu trzech rycerzy przegrały po846s, pokonując3/6. Oba heurystyczne sterowniki wycofywania nie wydały ani jednego rozkazu odwrotu; zatem nie potwierdzają skuteczności ani nieskuteczności wykonanego odwrotu. Drugi zachowuje log pozycji, zdrowia, segmentów i rozkazów co sekundę do dalszej diagnozy. [Drugi wynik](../../output/reset24-natural-rotation600-v2-result.json). Wejściowy zapis zachowano bajtowo.

Żaden600 nie został włączony do głównej gry: nadal300s/60s/fale2,4,6, czas1 i zwykła prędkość1.5. Brak grantów surowców, zdrowia lub debugowego zwycięstwa. Niezależne czasy prób są obserwacjami, bez przypisywania przyczyn samej różnicy przygotowania. Naturalne zwycięstwo pozostaje otwarte.

<!-- reset24-natural-final-observations:end -->
