# Blockhold — plan prac jednoosobowych

Obecny zakres obejmuje **Sandbox** oraz **Invasion** w profilach Standard i Trening. Kooperacja, PvP, lobby, synchronizacja i pozostałe tryby czekają na osobną decyzję. Zmiany wspólnych systemów powinny służyć tym dwóm trybom.

## Otwarte zadania

1. **Invasion Standard** — sprawdzić, czy w zwykłej rozgrywce można przygotować obronę i odeprzeć wszystkie trzy fale. Na Przesmyku z ziarnem `12345` porównać ustawienie oddziału, czas uzbrojenia posiłków i przyjęcie rozkazów. Oddzielić powtórki od punktu kontrolnego od pełnych partii od startu. Po próbie wcześniejszego ustawienia obrony sprawdzić, czy przygotowanie osłony przed drugą falą pozwala utrzymać pozycję. Porównać czas, dostawy i straty.
2. **Sandbox** — sprawdzić dłuższą rozbudowę osady, wielopoziomowe konstrukcje, rozbiórkę, drożność dostaw i produkcję do zapasu. Po wczytaniu skontrolować materiały, zlecenia i możliwość dalszej budowy.
3. **Invasion Trening** — powtórzyć obronę na innych ziarnach i sprawdzić zapowiedzi fal oraz wczytanie w walce na różnych skalach interfejsu. Na Przesmyku z ziarnem 12345 potwierdzono wydobycie i zwycięstwo w pełnych partiach CPU i GPU.
4. **Oba tryby** — porównać działanie na docelowych mapach. Sprawdzić stabilność i czasy klatek w większej osadzie, dojście grup po odczycie, czytelność HUD i menu przy różnych skalach oraz działanie eksportu Windows.

Po weryfikacji obu trybów podsumować wyniki i uzgodnić dalszy zakres.

## Co już sprawdzono

| Obszar | Wynik i ograniczenia |
|---|---|
| Przesmyk, obrona | [Standard z zapisu](../../output/solo-dec18/front1-final.json) po zebraniu rycerzy na podejściu przetrwał dwie fale. Kryształ upadł w trzeciej. W Treningu 42 na wcześniejszej wersji GPU odniosło zwycięstwo, ale próby CPU zakończyły się porażką. Pozostaje sprawdzić powtarzalność przydziałów i dostaw. |
| Kontrole z 18 grudnia | Przeszło [12 zestawów CPU](../../output/solo-dec18/priority-cpu.json) i [10 GPU](../../output/solo-dec18/priority-gpu.json). Pełna regresja nadal trwa. |
| Sandbox, budowa i produkcja | [Próba CPU](../../output/solo-dec18/tower1.json) objęła pięć poziomów, rozbiórkę, ponowne użycie odzyskanego kamienia, schody z desek i uzupełnienie zapasu po wczytaniu. W kolejce i automatyzacji przycisk „Pokaż” przenosi kamerę do stanowiska. [Trzy zestawy GPU](../../output/solo-dec18/locate2.json) i [11 zestawów GPU](../../output/solo-dec18/sandbox-gpu.json) dotyczą wcześniejszych kopii z 18 grudnia. |
| Invasion, obrona | [Zablokowany dostęp do stojaka](../../output/solo-dec18/stand1.json) odtworzono po rezerwacji wyposażenia. [Po poprawce](../../output/solo-dec18/stand2.json) pracownik może podejść od innej strony. Napastnicy uwzględniają pole zajęte i cel ruchu poprzednika. [Próba na CPU](../../output/solo-dec18/column2.json) obejmuje także odczyt i zwolnienie miejsca po śmierci. W [powtórce Standardu](../../output/solo-dec18/cover3-final.json) z zapisu sprzed pierwszej fali pokonano pięciu z sześciu napastników, kryształ upadł w drugiej fali. |
| Przesmyk, ziarno 42 | [Próba wydobycia](../../output/solo-dec18/survey42-engine.log) ujawniła kamień stanowiący jedyne wyjście z wykopu. [Sprawdzenie dróg powrotnych](../../output/solo-dec18/quarry1.json) potwierdza, że gra wskazuje alternatywny wykop i nie narusza grafu ruchu. Wynik dotyczy oceny dostępu, pełna obrona wymaga osobnego sprawdzenia. |
| Wydobycie w Treningu | W powtórce CPU z zapisu GPU drugi górnik utracił przydział przy zmianie trasy w trakcie skoku. [Przed poprawką](../../output/solo-dec17/probe-ore1.log) ruda pozostała do 327,02 s. [Po poprawce](../../output/solo-dec17/probe-ore2.log) górnik zachował zlecenie i wykopał ją do 293,10 s. [Dwa zestawy CPU](../../output/solo-dec17/marker2.json) potwierdzają też zapis podczas spadania i powrót do załogi po lądowaniu. |
| Dostęp do stojaka | [Próba w wąskim przejściu](../../output/solo-dec17/test-rack-before.json) odtworzyła blokadę cywila po uzbrojeniu strażnika. Po zmianie ustępowania drogi przeszło [11 zestawów CPU](../../output/solo-dec17/test-rack2.json). Osobna próba GPU na mapie zaliczyła 129 kontroli uzbrojenia pierwszego obrońcy. |
| Poradnik i produkcja | [11 zestawów CPU](../../output/solo-dec16-live/focused-cpu-v2.json) zaliczyło 324 kontrole, w tym zapis przygotowań i wznowienie produkcji. [Trzy zestawy GPU](../../output/solo-dec16-live/focused-gpu-v2.json) zaliczyły 168 kontroli. Na zrzutach sprawdzono legendę „Zapas + zamówione”, wskazówki o brakujących deskach oraz licznik rozkazów obrony w Treningu. Licznik uwzględnia obronę punktu i trzymanie pozycji. Nie ocenia odległości od kryształu. |
| Sandbox | [Próba gospodarki na Przesmyku](../../output/reset51-sandbox-natural-current-acceptance.json) przeszła 128 kontroli CPU i 129 GPU. Obejmowała produkcję i odczyt wyposażenia. Długi test dużej osady pozostaje otwarty. |
| Trening na Przesmyku | 17 grudnia w obu pełnych partiach od startu na ziarnie 12345 potwierdzono odczyt podczas przygotowania armii, czterech uzbrojonych obrońców i zwycięstwo po trzech falach z kryształem 100/100. [CPU](../../output/solo-dec17/final-training-cpu.json) 195/195, posiłki gotowe w 593,35 s. [GPU](../../output/solo-dec17/final-training-gpu.json) 199/199, posiłki gotowe w 570,98 s. Na GPU [obie rudy wykopano do 279,77 s](../../output/solo-dec17/preparation-passive-trace.json). Na [ekranie zwycięstwa](../../output/solo-dec17/natural-training-terminal.png) pozostało trzech żołnierzy. |
| Budowanie, ruch i interfejs | [12 zestawów CPU](../../output/solo-dec17/solo-cpu.json) i [5 GPU](../../output/solo-dec17/solo-gpu.json) przeszło, w tym obsługa biblioteki projektów i generowanie mapy. Po odczycie [50 z 50 postaci dotarło na miejsce w 83,225 s](../../output/solo-dec17/group-arrival.json). Wcześniejsza próba osiągnęła 48/50 w 90 s. Powtarzalność pozostaje do sprawdzenia. |
| Standard | [Pełna partia](../../output/reset51-standard-siege-observed-outcome.json) i [powtórka z obroną przy krysztale](../../output/standard-crystal-group-observation.json) zakończyły się porażką w drugiej fali. W [powtórce z grupowym atakiem](../../output/standard-crystal-focus-observation.json) po 393,47 s obaj żyjący rycerze przyjęli rozkaz obrony. Test wymagał trzech żyjących rycerzy. Porażka tej strategii nie dowodzi odrzucenia rozkazu. |
| Standard z wcześniejszą obroną | [Powtórka CPU](../../output/solo-dec16-live/rally2-final.json) z tego samego zapisu, 44/45 kontroli. Wyznaczano obronę po uzbrojeniu kolejnych rycerzy. Trójka przyjęła rozkazy w 364,72 s i przeżyła pierwszą falę. W drugiej kryształ upadł w 559,47 s. Pokonano 5 z 6 przybyłych wrogów. Zapis i odczyt porażki przeszły, warunek zwycięstwa pozostał niespełniony. |
| Eksport Windows | [Raport z 17 grudnia](../../output/builds/windows/windows-solo-landing-dec17/build-manifest.json) potwierdza audyt paczki, 608 kontroli CPU, 649 GPU i start zwykłej wersji. |
| Zapis i HUD | Po odczycie w trakcie fali sprawdzono licznik przybyłych przeciwników i czas do następnego. Zachowano [raport CPU](../../output/invasion-restored-wave-hud-headless.json) i [raport GPU](../../output/invasion-restored-wave-hud-gpu.json). |
| Grupy | W [dwóch próbach eksportu](../../output/reset51-windows-sandbox-guide-gpu-comparison.json) do celu w limicie dotarło 48, a następnie 50 jednostek. [Dodatkowy pomiar](../../output/windows-group-arrival-diagnostics-result.json) przeszedł na CPU i GPU. Przyczyna rozbieżności pozostaje otwarta. |

## Jak weryfikować zmiany

- [Regresja](../testing/REGRESSION.md) opisuje dobór prób CPU, GPU i długotrwałych. Wyniki porównuj dla zgodnych wersji źródeł. Wygląd interfejsu oceniaj na podstawie renderowania.
- W pełnej partii zanotuj wersję źródeł, profil, mapę, ziarno, faktycznie pozyskane zasoby, moment zapisu i wynik. W raporcie oznacz nieukończone przebiegi oraz próby rozpoczęte z zapisu.
- [Eksport Windows](WINDOWS_RELEASE_EXPORT.md) ma osobne testy. Parametry gry pochodzą z [reguł Blockhold](../../scripts/system/mode_rules.gd). Pomiary referencji mają [osobny rejestr](../reference/REFERENCE_REGISTER.md).

## Historia projektu

[Audyt początkowy i pełny zakres M0–M11](../archive/PLAN_2026.md) zawierają pierwotne założenia, zależności oraz proponowane cele jakościowe. [Dziennik wdrożeń](../archive/WDROZENIA_2026.md) zachowuje szczegóły pomiarów i odnośniki do wcześniejszych raportów. Dawne listy zadań, numery wersji i polecenia w archiwum dotyczą opisanych tam etapów.
