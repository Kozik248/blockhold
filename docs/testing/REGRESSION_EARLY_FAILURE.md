# Szybka odmowa błędnych skryptów regresji

Długi limit900s pozostaje potrzebny m.in. do pełnej budowy zamku i testu
asynchronicznych chunków. Parser/runtime GDScript może jednak pozostawić
SceneTree bez kończącej korutyny. Harness sprawdza własny engine.log co250ms
przez współdzielony uchwyt ReadWrite i kończy wyłącznie swój proces testu.
Zachowuje stdout/stderr/log oraz rozróżnia timeout od błędu skryptu.
Chroni wyścig naturalnego wyjścia procesu, a następne profile nadal działają.

Celowe błędy ConfigFile/danych są dozwolone. PASS/exit0 z błędem GDScript
nadal daje FAIL; brak zakończenia bez błędu nadal daje prawdziwy timeout.
Siedem izolowanych scenariuszy sprawdza te kontrakty. Pierwszy prototyp
wykrył potrzebę FileShare.ReadWrite; wcześniejsze wyniki zachowano.
Główny harness przeszedł wszystkie7 przypadków: [raport](../../output/regression-early-failure-main.json).
Właściwa akceptacja gry ma21 profili PASS,0 FAIL: [raport](../../output/m8-health-equipping-main-acceptance.json).
