# Nazwany katalog dowodów statycznych

[434 wpisy dziedzinowe](output/reference-facts-reset12-furnace-fuel.json) łączą25 raportów z68 aktualnie sprawdzonymi plikami instalacji. [Widok raportów](output/reference-facts-reset12-furnace-fuel.md) nie jest listą unikalnych przedmiotów ani procentem ukończenia planu. Bieżący58-wpisowy katalog porównania prototypu po wdrożeniu warsztatu pozostaje osobnym artefaktem: output/reference-catalog-reset12.json.

Każdy wpis ma stabilny identyfikator domena::nazwa, dokładny JSON Pointer do źródłowego poddrzewa, hash raportu i niezmienione wartości statyczne. Obok znajduje się jawny runtime_measurement o statusie unobserved, wartości null i pustych dowodach. Nie przenosi się tam ani do katalogów rozgrywki surowego HP3, maksymalnego HP, pojemności budowy czy Work/tick. Nie dodano przelicznika na sekundy ani semantycznej wersji gry.

Generator ponownie sprawdza hashe źródeł instalacji, hashe/origin raportów, wiązanie źródeł i pełny zestaw nazw. Odrzuca stale pliki, duplikaty, obcą domenę/ścieżkę, zmianę listy podmiotów oraz próbę oznaczenia danych jako runtime. Testy działają na własnych krótkich plikach fixture; nie wymagają uruchomionej referencji.

Regresja wszystkich czytników i obu generatorów: [463 PASS,53 niezmienionych fingerprintów](output/m0-factory-keys-tests.json). Narzędzie: tools/build_reference_facts.py --index output/reference-evidence-index.json --output-prefix output/reference-facts-reset10-factory-keys. Katalog nie jest importowany do normalnej rozgrywki i nie zmienia balansu ani zapisów użytkownika.


REFERENCE_FACTORY_KEYS.md wiąże162 symbole z dokładnymi parami Factory/Name i sprawdzonym konstruktorem w Brix.Core.dll; nie zakłada rozwiązanego prefabu ani równoważności materiałów. Wcześniejszy katalog266 wpisów reset9 zachowano w archiwach.


Kontrola wyboru biblioteki Core: kompletny odbiór465 PASS/54 niezmienione fingerprinty w output/m0-core-selector-tests.json. Wybranie Brix.Core.dll jest jawne; inne nazwy i ścieżki są odrzucane przed I/O. Domyślny odczyt wszystkich wcześniejszych czytników nadal wskazuje Assembly-CSharp-firstpass.dll. Indeks24 raporty/68 plików/428 wpisów pozostaje bez zmian.


Aktualizacja pieca19.10.2026:487 PASS/56 fingerprintów,25 raportów/68 plików/434 wpisy. [Statyczne paliwo i ograniczenia](REFERENCE_FURNACE_FUEL.md). Wszystkie pola runtime nadal unobserved.
