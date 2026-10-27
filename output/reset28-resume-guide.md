# Blockhold — okno28, stan bieżący

## Uprawnienia i wznowienie

Najnowsze bezpośrednie polecenie: kontynuować wdrażanie ze wszystkimi dostępnymi testami. Ograniczenie CPU-only zniesione. Wolno CPU/headless, GPU, renderowanie i lokalny Windows smoke. Bez subagentów, nowych czatów, publikowania, push i nadpisywania zapisów użytkownika. Zwykłe decyzje autonomicznie. Limit: zakończyć okno poniżej10% pozostałego. Nie oznaczać całego planu ukończonym, nie usuwać automatyzacji.

Plan: docs/project/PLAN_CASTLE_STORY.md. Prawdziwy poradnik: docs/project/PIERWSZA_PARTIA_TRENING.md. Zachować reorganizację commit0ca525b i skoki ef6dabb. Rootowy PLAN nie istnieje; nie przywracać płaskich plików. Brak repo AGENTS w sprawdzonych ścieżkach.

Najpierw get_usage_limits, get_goal i autonomous-resume-state.json. Okno28 primary.resetsAt1792978538. Nie duplikować aktywnego celu. Przed każdą próbą sprawdzić prawdziwy proces/commandline/CreationDate i oryginalne raporty. Sam PID nie potwierdza tożsamości. Wszystkie GPU korzystają z mutex Local\Blockhold.Regression.DesktopGpu.v1. tools/run_checkpointed_regression.py ma aktywne procesy; nie edytować.

## Aktualne źródła i kompletność

Main608/557 metadanych: output/reset28-current608-map-fixture-manifest.json i output/reset28-current608-map-fixture-sources.zip. Nazwa608 sama nie identyfikuje zawartości; obowiązują SHA. runtime jest taki jak wydany Windows608v3, później zmieniono wyłącznie izolację fixture map_start_validator_test.gd. Kandydaty poradnika i kamery testowej jeszcze NIE zintegrowane. Po ewentualnej integracji stworzyć nowy manifest/archiwum; zamrożona pełna608 nie będzie certyfikowała późniejszych zmian.

540/540 Python PASS: output/reset28-python-post-tools-tests.log. Niczego nie uznawać za pełną grę ani referencyjny balans. M0/M1–M11 pozostają otwarte, wersja Castle Story1.1.10a niepotwierdzona, bez nowych wymyślonych parametrów referencji.

## Zakończone odbiory tego okna

- Dynamiczne skoki po zmianie drzew/porcjowanym terenie: output/reset28-gap-refresh-cpu-acceptance.json i output/reset28-gap-refresh-gpu-acceptance.json. RED9/4; poprawiony kontrakt33 plus7CPU i2GPU PASS. Odrzucona asercja braku dowolnej drogi zachowana, bo nowy blok może utworzyć legalny krok pieszy.
- Save/Load w środku skoku: output/reset28-gap-save-cpu-gpu-acceptance.json.16CPU/18GPU PASS, obrazy obejrzane. Pierwotne niepodparte banki zawalały się prawidłowo; poprawiono tylko fixture.
- Kompaktowy HUD, wyjaśnienie jednoliniowe bez narzucania wieloliniowego minimum: output/reset28-compact-hud-acceptance.json.141GPU i3CPU PASS, obraz150% obejrzany. NIE usuwa osobnego nachodzenia długiego poradnika (kandydat niżej).
- Diagnostyka budowy: output/reset28-build-access-gap-fixture-acceptance.json.24CPU/36GPU PASS. Tylko fixture: rzeczywisty brak drogi przez dwukomórkowy wykop, pozytywny opłacony task przez legalny skok jednokomórkowy.
- Defend przechwytuje po rzeczywistym lądowaniu kroku zamiast dopiero na guardpoint: output/reset28-defend-travel-acceptance.json.9CPU/5GPU PASS, nowy kontrakt15/16. REDv4 jedyny poprawny15/1. V1 parse/V2 reset cywila/V3 zły promień8 nie są dowodami regresji. Promień6 i statystyki bez zmian. Nie udowodniono przyczyny naturalnej przegranej.
- Lokalny Windows608v3: output/reset28-windows608-release-acceptance.json.63CPU/70GPU,338 wpisów produkcyjnegoPCK bez instrumentacji, identycznyEXE testowegoPCK,12 klatek zwykłego startu.5 obrazów obejrzanych, w tym niezasłonięty pauzą Przesmyk. ZIP40398003b SHA d7fb6b1a5250fac9bc5bdcc6d58bb346b595e1102c68e704dddf510ae083fd08. README i docs/project/WINDOWS_RELEASE_EXPORT.md prowadzą do tego pakietu. Bez publikacji, drugiego komputera, FPS i zwycięstwa. Starszy604v1 błędnie ręcznie zapisywał auto-slot0; poprawiony harness używa slot3.606v2 PASS63/69 ma zasłonięty pauzą obraz Przesmyku, zachowany historycznie.
- Map_start fixture: oryginalny603 ma17/2 błędy, bo skok udostępnia kamień z wcześniejszej części testu. Diagnostyka output/reset28-map-start-diagnosis-prepared.json i log PASS17/0 po usunięciu jednego obcego kamienia. Zintegrowano tylko tę izolację, bez runtime. Bieżący skupiony CPU ponownie zaliczył map_start oraz first_game_help, rack_inspector i gap_dynamic.
-958 rzeczywistych lokalnych odnośników w134 przeniesionych dokumentach poprawiono; raport output/reset28-doc-output-link-rebase.json i backupZIP zachowane.

## Trwające macierze — nie duplikować

1. Oryginalna pełna603: controller4912 utworzony2026-10-25T20:39:06.633155Z; CPU20576, GPU63028 już terminalny. Inventory output/reset28-full-test-inventory.json:298CPU+115GPU+5long=418. Root .godot/current603-headless-reset28 i .godot/current603-gpu-reset28. GPU terminal111PASS/4FAIL: build_access fixture, compactHUD, first_game_help_input, rack_loadout_inspector_render. CPU ostatnio166/298,2FAIL(build_access/map_start). Po obu terminalnych controller uruchamia long5. Docelowo output/reset28-all-native-result.json/evidence.zip. To stary603, nie aktualny608.
2. Pełna608: controller56048 .godot/run_reset28_current608_all_native_tests.py. Inventory output/reset28-current608-full-test-inventory.json:301CPU+117GPU+5long=423, zero pominiętych. Czeka na ORYGINALNY uchwyt procesu4912 z kontrolą czasu utworzenia i jego rzeczywisty terminal418. Potem nowe oddzielne CPU/GPU roots .godot/current608-headless-reset28 i ...gpu..., long5 po obu. Docelowo output/reset28-current608-all-native-result.json. Nie uruchamiać kolejnej pełnej. Zatrzyma kolejkę przy braku prawdziwego terminalnego418; zachować dzieci, diagnozować błąd.
3. Skupiona608: controller75028, .godot/current608-focused-reset28. CPU4PASS i1TIMEOUT: natural_startup_physics_test.gd ma20 ziaren, dostał za krótki timeout180s;6 poprawnych SURVEY przed timeout, zero script errors, brak terminalnegoPASS. Zachować FAIL jako timeout, nie poprawiać reguł. Pełna423 ma3600s na suite i rozstrzygnie tę samą niezmienioną próbę. GPU3(first_game_help_input/rack_inspector/compactHUD) czekają uchwytu naturalnego GPU35972, potem własnego mutex. Raporty output/reset28-current608-focused-* w root. Manifesty skupionych prób dziedziczą opis CPU-only, ale jawne gpu_tests prawidłowo rejestrują GPU; renderer określa natywny registry, nie tekst scope. Nie edytować żywych manifestów.

## Naturalne partie — zachować porażki

601 z poprzedniego okna wygrał175/0 i6/6 przyKryształ100; wynik historyczny, nie dowód dla608. Świeży604 CPU DEFEAT175/1,5/6,Kryształ0. Terminalny odczyt: widoczny wróg6.144m od żywego guard przy faktycznym promieniu6; tylko wyjaśnia końcowy brak reakcji, nie wcześniejsze straty. output/reset28-training604-terminal-diagnosis.json.

Świeży608 z guardami sprawdzonymi w odległości<=4.5m od Kryształu również DEFEAT:194/1,4/6,Kryształ0,3fale rozpoczęte,2ukończone;4 opłacone miecze246/254/255/265,mid/endLoad zaliczone. output/reset28-training608-covered-cpu-result.json/evidence.zip. Nie przedstawiać jako sukcesu lub dowodu błędu walki.

GPU608 controller37952, native35972, root .godot/training608-covered-gpu-reset28, script .godot/run_reset28_training608_covered_gpu.py; oczekiwany output/reset28-training608-covered-gpu-result.json/evidence.zip. Ta sama prawdziwa ekonomia/time1, bez debuggrant, ze zdjęciami armii/trzeciej fali/terminalnegoUI. Weryfikuje źródła, UID i5 prywatnych helperów. Sprawdzić wynik terminalny i obrazy; progress.active.completed oznacza etap gospodarki, NIE zwycięstwo. Controller ma wait1700s: w przypadku TimeoutExpired sprawdzić native-started PID i tożsamość, NIE duplikować/nie zabijać, zachować żywy proces. Następne skupione kontrole czekają oryginalnego uchwytu35972. Nie puścić innego GPU jedynie dlatego, że controller zakończył błędem.

## Kandydaty UI — bez integracji do GPU PASS

Poradnik: controller6788, .godot/guide-fit-candidate-reset28, output/reset28-guide-fit-candidate-manifest.json. Oryginalny bieżący608 nadal3 błędy nachodzenia poradnika, również CPU-geometria97/3: output/reset28-guide-current608-geometry.log. Kandydat zmniejsza wyłącznie kompaktowe fonty przycisków/odstępy/marginesy, scroll minimum24 zamiast32, pozostawia tekst i nawigację. CPU97/0 i2 regularneCPU PASS. Pełne oryginalne GPU100 plus141(compactHUD) czekają mutex; wynik jeszcze nieznany. Po PASS obejrzeć rzeczywistePNG, sprawdzić identyczność kandydata i mainpoza jednym first_game_panel, backup, dopiero integracja. Rozważyć osobny6xx manifest i pełną macierz po zakończeniu608, nie podmieniać działających migawkek.

Inspektor: controller8072, .godot/rack-input-fixture-reset28, output/reset28-rack-input-fixture-manifest.json. To test-only zmiana ustawienia kamery PO rzeczywistym zaznaczeniu pracownika, które otwiera rozkazy i zasłania stary centralny promień. Odczyt CPU geometrii output/reset28-rack-geometry-diagnosis.log udowodnił poprawną blokadę przez UnitOrders. Kandydat przesuwa kamerę ku widocznemu światu, zachowuje prawdziwe kliknięcia/dropdown/Apply/asercje UI. CPU1PASS, GPU1 jeszcze czeka naturalnego GPU. Po realnymPASS sprawdzić obraz i dopiero integrować test. Nie zmieniać hit-testing, by klik przechodził przez HUD.

## Kolejność dalszej pracy

Sprawdzić rzeczywiste terminale i manifesty, nie powtarzać aktywnych prób. Przy nowych błędach odróżnić runtime, fixture i timeout, zachowaćRED i wersjęźródeł. Odbierać kandydatów dopiero z odpowiednimi GPU i przeglądem obrazu. Po każdej integracji odnowić source map i archiwum; obecne pełne608 jest zamrożone. Powiązać rezultaty z kodem, nie samym numerem plików. Utrzymać plan i rzeczywisty poradnik z przegranymi608 oraz zakresem lokalnego wydania.

Wcześniejsze pełne notatki okna: output/reset28-resume-guide-before-final-review.md. Wszystkie archiwa i błędne próby zachowane.


Dodatkowo uruchomiono osobny retry tylko natural_startup_physics_test.gd na tym samym608 z timeout3600s po rzeczywistym180sTIMEOUT. Controller68676, .godot/run_reset28_natural_startup608_retry.py, raport .godot/current608-focused-reset28/output/reset28-natural-startup608-retry-headless.json. Oryginał4PASS/1TIMEOUT zachowany. Nie startować kolejnego retry; sprawdzić terminal i source/UID guard.


## KOŃCOWY CHECKPOINT —91% użyte,9% pozostało

Okno28 zatrzymane zgodnie z limitem, cel nieukończony i automatyzacja zachowane. Bieżący main: output/reset28-current608-guide-fixed-manifest.json oraz sources.zip o tym samym prefiksie. Zintegrowano WYŁĄCZNIE first_game_panel.gd z kandydata po2CPU+2GPU PASS(100/141), dodatkowym97/0CPU i przeglądzie3PNG. Odbiór output/reset28-guide-fit-acceptance.json/evidence.zip. Pełna423 controller56048 jest nadal zamrożona PRZED tą ostatnią poprawką UI; nie przypisywać jej późniejszemu main. Windows608v3 też poprzedza wyłącznie tę zmianę produkcyjną, odnowić lokalny eksport po resecie.

Naturalny GPU608 zakończony DEFEAT198/1,4/6,2/3fal,Kryształ0. Runtime i helpery zweryfikowane, nativeexit1 po1429s, BEZtimeout1700. Obejrzano3PNG, szczegółowy przegląd output/reset28-training608-gpu-visual-review.json. CPU608 porażka194/1 zachowana. Nie duplikować tej partii bez nowego konkretnego celu diagnozy.

Kandydat kamery inspektora controller8072 zakończony CPU PASS/GPU FAIL41/9, identyczne9 błędów. Nie zintegrowany. Hipoteza przesunięcia kamery niewystarczająca; po resecie zbadać aktualny screenpoint i wszystkie blokujące panele na prawdziwymGPU. Nie usuwać asercji i nie przepuszczać klików przez HUD. Obie porażki GPU starego i kandydata zachowane.

Kontroler75028 skupionych testów i retry68676 sprawdzić po rzeczywistych raportach; nie uruchamiać ponownie w ciemno. Szczegółowy checkpoint output/reset28-window-checkpoint.json. Automatyzacja ma wszystkie testy, bezCPU-only. Wznowić po nowymresetsAt i wzroście dostępnego limitu, zachować istniejący cel i aktywne procesy.
