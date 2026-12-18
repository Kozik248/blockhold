# Wznowienie prac nad Blockhold

Zakres i otwarte kryteria zawiera [plan solo](../docs/project/PLAN_CASTLE_STORY.md). Poprzednie numery procesów, daty resetów i nieaktualne kolejki są w [historii](reset51-resume-history.md). Stan bieżącej automatyzacji znajduje się w [pliku wznowienia](autonomous-resume-state.json). Przed uruchomieniem testu sprawdź rzeczywiste procesy, ich czas startu i końcowe raporty.

## Próby solo z 18 grudnia

Bieżące źródła opisuje [manifest quarry1](solo-dec18/sources-quarry1.json). Kopie mają przedrostek `.godot/solo-dec18-`. W [katalogu prób](solo-dec18/) sprawdź pliki `-owner.json`, czas startu, polecenie i procesy potomne oraz raporty. Nie ponawiaj trwających kolejek. Plan i zakres pozostają ograniczone do Sandbox i Invasion solo.

- Zakończono 900 testów narzędzi ([wynik](solo-dec18/python-tests.err)). Trening przyjmuje parametr `--seed` i sprawdza ziarno rzeczywistej sesji. Domyślne pozostaje 12345.
- Na kolejnych wcześniejszych kopiach przeszły `locate2` (3 GPU), `tower1` (1 CPU), `sandbox-gpu` (11 GPU), `stand2` (3 CPU), `equipment-gpu` (3 GPU) i `column2` (6 CPU). Raporty `locate1`, `stand1`, `column1` pokazują wcześniejsze błędy. Obejrzano obrazy production-policy i production-queue z locate2. Sprawdź również działanie na skalach interfejsu.
- Na Przesmyku w Standardzie `cover1`, `cover2`, `cover3` korzystają z wcześniejszego zapisu z opłaconym pierwszym rycerzem z ok. 256 s. W cover3 po zmianie ruchu przeciwników zginął jeden rycerz przed zebraniem trójki. Dwaj żyjący przyjęli rozkaz. Dwie osłony z łupu nie wystarczyły. Porażka w 562,05 s, 5 pokonanych z 6, 44/46 kontroli. Porównaj `defense4` i `front1-final.json` na quarry1 z punktem obrony przy miejscu pierwszego kontaktu. Nie wyciągaj wniosków o balansie na podstawie jednej powtórki.
- Trening 42 na `stand2` ma oddzielne raporty CPU i GPU. Na CPU pojawił się błąd wydobycia. [Diagnoza](solo-dec18/survey42-engine.log) potwierdziła stanowisko (26,38,62) z jedynym wyjściem po kamieniu (26,39,63). Po poprawce sprawdź `quarry42-cpu`. Raporty w katalogu właściwej kopii pod `.godot/natural-training/solo-dec18-{cpu,gpu}42/output/result.json`. Nie zaliczaj postępu jako wyniku końcowego.
- Bieżące pokrycie 528 zestawów wymaga zsumowania `quarry1.json` (2 CPU zaliczone), `verify-cpu` na checkcpu (priority-cpu 12, all-long 5, other-cpu 353) i `verify-gpu` na checkgpu (priority-gpu 10, other-gpu 146). GPU czeka na zakończenie wcześniejszego Treningu GPU. Pomiędzy grupami GPU sprawdź również eksport `builds/windows/windows-solo-workshops-dec18/build-manifest.json`. Potwierdź zgodność sum źródeł i ukończenie każdego raportu oddzielnie.

### Wyniki do 03:20 czasu lokalnego

- Na źródłach zgodnych z quarry1 przeszły priority-cpu 12/12 i priority-gpu 10/10. W all-long 3/5 zakończone pomyślnie. Pozostałe zestawy i eksport sprawdź po zakończeniu. Nie dubluj kolejek.
- Front1, 45/46 kontroli, wspólna obrona przy (36,41,64). Odparto dwie fale i pokonano 6 z 12 napastników. Porażka w 695,77 s. To powtórka z zapisu, nie pełna partia.
- Trening 42 na stand2 przyniósł zwycięstwo GPU (198/198), na CPU porażkę. Na quarry1 CPU przeszedł wykop, ale przy czwartej broni odrzucono przydział górnika. Porażka, 3 błędy na 178 kontroli. W osobnej diagnostyce assign42b zlecenie przyjęto, próba utknęła wcześniej na dostawie pierwszego miecza. Zbadaj produkcję i przydziały osobno. Nie przypisuj rozbieżności samemu renderowaniu.

## Próby solo z 17 grudnia (historia)

Bieżące źródła opisuje [manifest solo1](solo-dec17/sources-solo1.json). Sprawdzono 744 sumy w projekcie i kopiach `solo1` i `ore2`. Nazwy kopii mają przedrostek `.godot/solo-dec17-`. W [katalogu prób](solo-dec17/) każdej kolejce odpowiada skrypt, plik `-owner.json`, log i plik błędów. Przed ponowieniem sprawdź czas startu, polecenie procesu i jego dzieci oraz końcowe raporty. Nie uruchamiaj ponownie całych kolejek.

- `cpu-tail` kontynuuje na wersji z 16 grudnia tylko 107 pominiętych zestawów z 356 i następnie 5 długich. Sprawdź `continued-cpu.json` i `continued-long.json`. Poprzedni raport zatrzymał się po 249 zestawach. Do 90 sekund po odczycie dotarło 48 z 50 jednostek. Na GPU przeszło 151 z 154 pozostałych zestawów, błędy dotyczyły biblioteki projektów, generowania mapy i uzbrojenia obrońcy.
- `training-cpu` oraz `training-gpu` używają wcześniejszej kopii `mine1`. Zmiana samego lądowania nie wystarczyła na GPU. Z jej prywatnego zapisu przygotowań odtworzono na CPU przerwanie marszu przez usunięcie dalszego pola w trakcie skoku. Porównaj [przed](solo-dec17/probe-ore1.log) i [po](solo-dec17/probe-ore2.log). Po zmianie w 10,32 s od wczytania robotnik 215 przeliczył drogę z flagą 248 i zleceniem 4. W 21,08 s wykopał rudę. Przy zamykaniu tej krótkiej próby silnik zgłosił dwie pozostawione instancje. Nie licz powtórki jako pełnej partii.
- [17 zestawów CPU](solo-dec17/marker-regression.json) na `mine1`, [11 zestawów ruchu](solo-dec17/test-rack2.json) na `rack2`, [dwa zestawy nawigacji](solo-dec17/marker2.json) na `ore2` oraz [898 testów narzędzi](solo-dec17/python.log) zakończyło się pomyślnie. Zestawy na wcześniejszych kopiach nie potwierdzają późniejszych zmian.
- `cpu-verify` sprawdza 12 zestawów w `solo-cpu.json` na `ore2`, następnie pełny Trening na `solo1`. `gpu-verify` sprawdza na `solo1` pięć zestawów w `solo-gpu.json` z blokadą pulpitu, następnie pełny Trening GPU i eksport `builds/windows/windows-solo-landing-dec17/build-manifest.json`. Raporty każdej partii są w katalogu odpowiedniej kopii pod `.godot/natural-training/solo-dec17-{cpu,gpu}/output/result.json`. Sprawdź każdy wynik osobno i potwierdź czterech obrońców.

### Potwierdzone wyniki z 17 grudnia

- [CPU](solo-dec17/solo-cpu.json) 12/12 i [GPU](solo-dec17/solo-gpu.json) 5/5, oba raporty końcowe ze zgodnymi źródłami. Obejrzano bibliotekę projektów, potwierdzenie i przebieg generowania mapy, [trzecią falę](solo-dec17/natural-training-third-wave.png) i [ekran wyniku](solo-dec17/natural-training-terminal.png). [Dojście 50 postaci](solo-dec17/group-arrival.json) po odczycie zajęło 83,225 s. Nie zmieniano limitu.
- Wcześniejszy Trening na `mine1` zakończył się zwycięstwem CPU i porażką GPU. Na `solo1` obie pełne partie zakończono zwycięstwem z kryształem 100/100. [CPU](solo-dec17/final-training-cpu.json) 195/195 i [GPU](solo-dec17/final-training-gpu.json) 199/199. Na GPU obie rudy wykopano do 279,77 s, w innym porządku niż w odtworzonej awarii. Przeliczenie drogi przy skoku potwierdza osobna powtórka CPU.
- [Pozostałe 107 zestawów CPU](solo-dec17/continued-cpu.json) na wersji z 16 grudnia przeszło. Na tej samej wersji zakończono [pięć długich testów](solo-dec17/continued-long.json) bez błędów. Na wersji z 17 grudnia [eksport Windows](builds/windows/windows-solo-landing-dec17/build-manifest.json) zaliczył audyt, 608 kontroli CPU, 649 GPU oraz start wersji bez diagnostyki. Wszystkie kolejki z tego okna zakończono. Kolejny priorytet to osłona kryształu przed drugą falą w Standardzie i rozbudowa osady po odczycie w Sandbox. Nie powtarzaj zakończonych kolejek.

## Historia prób z 16 grudnia

[Manifest](solo-dec16-live/sources-v2.json) obejmuje 744 pliki. Porównano sumy kontrolne projektu oraz trzech kopii w `.godot/solo-dec16-live-*`. Wyniki `focused-cpu.json` i `focused-gpu-v1.json` dotyczą wcześniejszej wersji panelu. Po poprawkach przeszło [898 testów Pythona](solo-dec16-live/python-v2.log), [11 zestawów CPU](solo-dec16-live/focused-cpu-v2.json) i [3 zestawy GPU](solo-dec16-live/focused-gpu-v2.json). Na zrzutach w `.godot/solo-dec16-live-v2/output` sprawdzono panele Sandbox i Treningu.

Przed kolejnym uruchomieniem porównaj PID, czas startu i wiersz polecenia z plikami `*-owner.json` i skryptami w [katalogu prób](solo-dec16-live/). Kolejki zapisują logi i błędy do osobnych plików. Każdy raport regresji jest częściowy do zakończenia wszystkich wybranych prób i sprawdzenia źródeł. Wartość `run_passed` musi być prawdziwa. Nie sumuj powtórzeń tego samego testu.

- [CPU](solo-dec16-live/cpu-v2.log) obejmuje 11 zestawów w `focused-cpu-v2.json`, pełny Trening, 356 pozostałych w `remaining-cpu-v2.json` oraz 5 długich w `long-v2.json`.
- [GPU](solo-dec16-live/gpu-v2.log) obejmuje lokalny eksport `windows-solo-stock-defense-dec16` z próbami uruchomienia, pełny Trening i 154 zestawy w `remaining-gpu-v2.json`. Dwa z 156 zestawów GPU przeszły w pierwszej trójce. Trzeci to dodatkowe renderowanie `tutorial_progress_test.gd` z grupy CPU.
- Wynik pełnego Treningu sprawdzaj w `.godot/natural-training/solo-dec16-v2-{cpu,gpu}/output/result.json`. Eksport ma własny raport `output/builds/windows/windows-solo-stock-defense-dec16/build-manifest.json`. Samo przejście kolejki do następnej pozycji nie potwierdza sukcesu poprzedniej.
- [Standard](solo-dec16-live/standard-v2.log) to osobna powtórka CPU z kopii opłaconego rycerza, z wcześniejszym ustawianiem obrony. Przebieg w `.godot/solo-dec16-live-rally2/output/`, końcowy raport `solo-dec16-live/rally2-final.json`. Proces zakończony z kodem 1. [Wynik](solo-dec16-live/rally2-final.json) to 44/45 kontroli. Trzy rozkazy przyjęte w 364,72 s. Pokonano 5 z 6 przybyłych, porażka w drugiej fali w 559,47 s. Jedyny błąd dotyczy zwycięstwa. Zachowano pierwotny warunek trzech rycerzy.

### Wyniki pełnych prób

16 grudnia ukończono [eksport Windows](builds/windows/windows-solo-stock-defense-dec16/build-manifest.json) z 608 kontrolami CPU i 649 GPU. Pełny [Trening CPU](solo-dec16-live/training-cpu-result.json) przeszedł 195 kontroli. [Trening GPU](solo-dec16-live/training-gpu-result.json) zakończył się porażką w drugiej fali, 3 błędy na 143 kontrole. W pierwszej kolejności porównaj [ślad przygotowań](solo-dec16-live/training-gpu-preparation-passive-trace.json) z CPU. W 390,35 s gry pole (36, 40, 61) nadal miało materiał 3, drugie było wykopane. Brak zadań, trzej cywile bezczynni. Tylko jeden z czterech obrońców potwierdzony. Nie przypisuj przyczyny rendererowi bez weryfikacji. Obie kolejki przeszły do pozostałych zestawów, sprawdź ich raporty przed uruchomieniem czegokolwiek ponownie.

## Ostatnia diagnostyka Standard

- [Obrona kryształu](standard-crystal-group-observation.json) z 15 grudnia zakończyła się po 548 s. Zaliczono 44 z 45 kontroli.
- [Obrona z grupowym atakiem](standard-crystal-focus-observation.json) z 16 grudnia zakończyła się po 544,77 s. Proces 40744 zakończony, kod wyjścia 1. Zaliczono 43 z 45 kontroli. Nie przeszły warunki utrzymania rozkazu obrony i zwycięstwa. Oryginał i logi znajdują się w `.godot/standard-crystal-focus-dec16/output/`.

Oba pomiary CPU rozpoczęto z historycznego zapisu na Przesmyku po opłaceniu pierwszego rycerza. W obu kryształ upadł w drugiej fali. W powtórce z atakiem asercja sprawdzała jednocześnie liczebność trójki i przyjęcie rozkazów. Po utracie jednego z dwóch pierwszych rycerzy w chwili uzbrojenia trzeciego żyło dwóch. Obaj otrzymali rozkaz. Nie zmieniano balansu fal.

## Źródła i testy

[Manifest ostatniego eksportu](windows-solo-wave-guide-source.json) · [Raport profili](solo-current-invasion-profiles-headless.json) · [Regresja CPU i GPU](../docs/testing/REGRESSION.md) · [Pełna partia Treningu](../docs/testing/NATURAL_TRAINING_RUNNER.md) · [Eksport Windows](../docs/project/WINDOWS_RELEASE_EXPORT.md)
