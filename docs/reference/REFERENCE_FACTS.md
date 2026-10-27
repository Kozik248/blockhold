# Nazwany katalog dowodów statycznych

[434 wpisy dziedzinowe](../../output/reference-facts-reset12-furnace-fuel.json) łączą25 raportów z68 aktualnie sprawdzonymi plikami instalacji. [Widok raportów](../../output/reference-facts-reset12-furnace-fuel.md) nie jest listą unikalnych przedmiotów ani procentem ukończenia planu. Bieżący58-wpisowy katalog porównania prototypu po wdrożeniu warsztatu pozostaje osobnym artefaktem: output/reference-catalog-reset12.json.

Każdy wpis ma stabilny identyfikator domena::nazwa, dokładny JSON Pointer do źródłowego poddrzewa, hash raportu i niezmienione wartości statyczne. Obok znajduje się jawny runtime_measurement o statusie unobserved, wartości null i pustych dowodach. Nie przenosi się tam ani do katalogów rozgrywki surowego HP3, maksymalnego HP, pojemności budowy czy Work/tick. Nie dodano przelicznika na sekundy ani semantycznej wersji gry.

Generator ponownie sprawdza hashe źródeł instalacji, hashe/origin raportów, wiązanie źródeł i pełny zestaw nazw. Odrzuca stale pliki, duplikaty, obcą domenę/ścieżkę, zmianę listy podmiotów oraz próbę oznaczenia danych jako runtime. Testy działają na własnych krótkich plikach fixture; nie wymagają uruchomionej referencji.

Regresja wszystkich czytników i obu generatorów: [463 PASS,53 niezmienionych fingerprintów](../../output/m0-factory-keys-tests.json). Narzędzie: tools/build_reference_facts.py --index output/reference-evidence-index.json --output-prefix output/reference-facts-reset10-factory-keys. Katalog nie jest importowany do normalnej rozgrywki i nie zmienia balansu ani zapisów użytkownika.


REFERENCE_FACTORY_KEYS.md wiąże162 symbole z dokładnymi parami Factory/Name i sprawdzonym konstruktorem w Brix.Core.dll; nie zakłada rozwiązanego prefabu ani równoważności materiałów. Wcześniejszy katalog266 wpisów reset9 zachowano w archiwach.


Kontrola wyboru biblioteki Core: kompletny odbiór465 PASS/54 niezmienione fingerprinty w output/m0-core-selector-tests.json. Wybranie Brix.Core.dll jest jawne; inne nazwy i ścieżki są odrzucane przed I/O. Domyślny odczyt wszystkich wcześniejszych czytników nadal wskazuje Assembly-CSharp-firstpass.dll. Indeks24 raporty/68 plików/428 wpisów pozostaje bez zmian.


Aktualizacja pieca19.10.2026:487 PASS/56 fingerprintów,25 raportów/68 plików/434 wpisy. [Statyczne paliwo i ograniczenia](REFERENCE_FURNACE_FUEL.md). Wszystkie pola runtime nadal unobserved.


M0 okno31: [warunkowe gettery pracy i dispatch](REFERENCE_JOB_MODIFIERS.md) ustalają literalne zwroty i przesłanianie sześciu metod. Jednostki efektywnego ruchu/cooldown i delegowany ArrowSpeedMultiplier pozostają niezmierzone; bez zmiany rozgrywki. Indeks rozszerzono do29 raportów/70 źródeł.


M0 okno31: REFERENCE_COMBAT_RULE_BRIDGES.md dokumentuje22gettery/settery11niezależnie typowanych zmiennych pól statycznych. ArrowSpeedMultiplier jest mostem do bieżącego pola, bez potwierdzonej wartości aktywnego trybu; nie przypisano bazowego1.0 wszystkim łucznikom.9nowych/618wszystkichPythonPASS, indeks30raportów70plików. Runtime625 bez zmian; M0 otwarte.


M0 okno31: REFERENCE_LUA_TIMER.md opisuje4pełne gałęzie właściwego LuaTimer: dwa zegary, zapisany elapsed po zatrzymaniu, clamp remaining i inkluzywny Check. Wybór zegara aktywnego trybu i domyślne argumenty pozostają niezmierzone. Ścisłe typy operandów odrzucają bool/int podszywające się pod indeks/Float32; ponowny odczyt DLL potwierdził niezmienione fakty.631PythonPASS, indeks31raportów70źródeł, bez zmian runtime625.
