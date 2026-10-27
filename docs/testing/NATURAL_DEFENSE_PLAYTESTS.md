# Naturalne próby obrony — zmierzone wyniki

Każda próba zaczyna się od zwykłego Przesmyku `siege.v1`, ziarna12345, czterech cywilów i pustej gospodarki. Drewno, kamień, rudę, magazyny, Kuźnię, stojak i miecz zdobywają rzeczywiste rozkazy. Przygotowanie300s, przerwa60s i fale2/4/6 pozostają niezmienione. Czas symulacji1, prędkość cywila1.5. Są to pomiary Blockhold, bez nowych parametrów referencji.

| Próba | Pierwszy opłacony rycerz [s sesji] | Wynik | Koniec [s sesji] | Pokonani / wydani | Asercje |
|---|---:|---|---:|---:|---|
| Jeden rycerz, bez dodatkowych murów | 327.00 | DEFEAT | 397.18 | 1 / 2 | PASS: 108 sprawdzeń, 0 błędów |
| Dwa dalsze miecze dopiero po pierwszym rycerzu | 326.98 | DEFEAT | 397.17 | 1 / 2 | FAIL: 128 sprawdzeń, 1 błędów |
| Rozkaz obrony niewykonany — brak dojścia do Kuźni | — | DEFEAT | 388.68 | 0 / 2 | FAIL: 79 sprawdzeń, 1 błędów |
| Oddzielone stanowiska i wczesna obrona Kryształu | 285.72 | DEFEAT | 392.25 | 0 / 2 | FAIL: 133 sprawdzeń, 1 błędów |

PASS pierwszej próby potwierdza rzeczywisty wynik porażki, ekran końca i Save/Load. Nie oznacza zwycięstwa. Kolejne trzy próby miały dodatkowe wymagania, których nie spełniły; ich raporty pozostają czerwone.

W próbie bez pierwszego rycerza zapis odtworzono odczytowo. Każdy cywil nie znajdował podejścia do oczekującej Kuźni `(33,41,64)`; obok stał ukończony stojak `(34,41,64)`. To nie był pomiar skuteczności obrony, ponieważ rozkaz nie został wydany. Następny kandydat wybierał późniejsze stanowiska z odstępem od wcześniejszych budynków i planów. W nim rycerz powstał przed końcem przygotowania i otrzymał rzeczywisty rozkaz obrony przy Krysztale. Nadal przegrał pierwszą falę, zanim powstały posiłki.

Odstęp trzech komórek to jawna strategia wyboru miejsca w prywatnym scenariuszu; nie jest nową regułą budowy ani zmierzoną wartością Castle Story. Niezależne przebiegi fizyki i rozmieszczenie stanowisk różnią się, więc nie przypisujemy różnic czasu samemu rozkazowi obrony.

Zachowano pełne źródła, logi, wyniki i rzeczywisty stan sprzed rozkazu obrony: [dowody575](../../output/reset22-natural-invasion-open-guard-sources-and-evidence.zip), [wynik575](../../output/reset22-natural-invasion-open-guard-result.json). Ten opłacony stan umożliwia kolejne porównania strategii na tej samej podstawie. Nie dodaje darmowych zasobów, jednostek ani czasu.

[Dane JSON](../../output/reset22-natural-defense-playtests.json), [CSV](../../output/reset22-natural-defense-playtests.csv). Wyniki dotyczą jednego wybranego ziarna; wygrane pełne partie i ogólny balans pozostają otwarte.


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


## Okno28 — aktualne wyniki Treningu

Historyczna wygrana601 (175/0,6/6,Kryształ100) pozostaje zachowana. Kolejne świeże partie nie powtórzyły zwycięstwa:

| Próba | Wynik | Pokonani | HP Kryształu | Kontrole/błędy | Dowód |
|---|---|---|---|---|---|
| 604 CPU, przedpole | DEFEAT | 5/6 | 0 | 175/1 | [raport](../../output/reset28-training604-front-cpu-result.json) |
| 608 CPU, objęcie Kryształu | DEFEAT | 4/6 | 0 | 194/1 | [raport](../../output/reset28-training608-covered-cpu-result.json) |

Obie partie używały prawdziwego wydobycia, dostaw, czterech opłaconych mieczy oraz czasu1. Sprawdzono Save/Load armii i stanu końcowego. W608 każdy faktycznie przydzielony punkt obrony leżał maksymalnie4.5m od Kryształu przy niezmienionym promieniu6m. Próby różnią się kodem i rozmieszczeniem; wyniki nie izolują przyczyny przegranej. Renderowana świeża608 pozostaje w toku, a zakończenie gospodarki nie oznacza wygrania fal.

Lokalny Windows608v3 osobno zaliczył63CPU/70GPU dla przepływów menu, trzech map, Treningu, zapisu, Load i restartu. [Odbiór eksportu](../../output/reset28-windows608-release-acceptance.json). Ten funkcjonalny wynik nie zamyka naturalnej partii ani M1.


Końcowy stan okna28: GPU Trening608 również DEFEAT198/1,4/6,Kryształ0; obrazy i raport zachowane w output/reset28-training608-covered-gpu-result.json i reset28-training608-gpu-visual-review.json. Poprawka kompaktowego poradnika wdrożona po2CPU+2GPU PASS(100/141),97/0CPU i przeglądzie3PNG: output/reset28-guide-fit-acceptance.json. Obecny Windows608v3 oraz zamrożona pełna423 poprzedzają tę ostatnią poprawkę poradnika. Kandydat kamery inspektora nie usunął9 błędówGPU i nie został zintegrowany. Cel/plan pozostają otwarte.


## Okno29 — świeży Trening z jawnym dowodzeniem

| Zamrożony kod i strategia | Wynik | Pokonani | HP Kryształu | Kontrole/błędy | Dowód |
|---|---|---|---|---|---|
| 609 CPU, punkty bliżej Kryształu + widoczny grupowy Atak | DEFEAT |4/6|0|214/1|[raport](../../output/reset29-training609-visible-focus-cpu-result.json)|
| 609 CPU, sześć pól na przedpole + widoczny grupowy Atak | VICTORY |6/6|100|187/0|[raport](../../output/reset29-training609-visible-front-cpu-result.json)|

Druga próba zakończyła3 fale po1319.05 sekund gry. Użyła zwykłych rozkazów, naturalnego wydobycia i dostaw oraz czterech opłaconych mieczy246/254/255/265. Faktycznie wydano6 grupowych Atak na widocznych wrogów, a po walce wracano do Broń punktu. Przeżyło3 rycerzy; zapis i odczyt sprawdzono po uzbrojeniu oraz na końcu. Czas1 i własne reguły Treningu900s/90s/fale1,2,3 pozostały niezmienione, bez grantów lub zmian zdrowia i obrażeń.

Różniła się formacja, a niezależna fizyka nie daje izolowanego dowodu przyczyny wyniku. Dwa przydzielone pola leżały6.16m od Kryształu przy6m strefie obrony; zwycięstwa nie opisuje sama automatyczna obrona. [Instrukcja pierwszej partii](../project/PIERWSZA_PARTIA_TRENING.md) uwzględnia rzeczywiste rozkazy. Świeży GPU609 i CPU611 mają odrębne bieżące raporty; wynik609CPU nie potwierdza ich wyników, wyglądu ani całego planu.


Aktualizacja okna29: GPU609 rzeczywiście zakończył VICTORY przy6/6,3falach, Kryształ70HP i3 żywych rycerzach po1332.92s; wszystkie3 obrazy obejrzano. Jednak pełny kontrakt ma192 kontrole/1FAIL: jeden grupowy Atak nie został przyjęty dla wszystkich wskazanych rycerzy. CPU611 również osiągnął VICTORY z Kryształem70HP, lecz ma188/1 z tym samym rodzajem błędu. Nie przepisano tych raportów na PASS. [GPU609](../../output/reset29-training609-visible-front-gpu-result.json), [przegląd obrazów](../../output/reset29-training609-front-gpu-visual-review.json), [CPU611](../../output/reset29-training611-visible-front-cpu-result.json).

Warunkowy GPU611 nie wystartował po niezaliczonym kontrakcieCPU. Jego historyczny komunikat „did not win” dotyczy warunku całego odbioru: faktyczny wynik partiiCPU toVICTORY. Nie jest to przegrana ani zielony pełny odbiór. Rozpoczęto osobną kontrolowaną diagnozę Atak podczas rzeczywistej przebudowy nawigacji; bez śladu odrzuconej komendy naturalnej partii nie przypisujemy jej tego błędu.


Okno30: świeży CPU613 przez powtarzalny launcher zaliczył187/0 i wygrał6/6,3fale,Kryształ100HP. Świeży GPU613 osiągnął VICTORY przy50HP, lecz192/1: nadal jeden błąd przyjęcia całego Atak. Nie jest pełnym PASS. Odtworzenia faktycznie zarobionego zapisu armii613 naCPU iGPU wygrały bez błędów; każde zarejestrowało6 komend i żadnej odrzuconej. Nie dowodzą przyczyny różnicy ani świeżej partii. Uruchomiono pełny świeży GPU613 z obserwacyjnym śladem każdej próby komendy i zachowanymi oryginalnymi asercjami. Parametry i zasoby bez zmian. Raporty output/reset30-training613-command-trace-*-replay-result.json; cała historia pozostaje zachowana.
