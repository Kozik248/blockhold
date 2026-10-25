# Potwierdzone statyczne klucze fabryk produktów

Czytnik tools/read_reference_factory_keys.py wiąże symbole produktów z dokładną parą AssetKey.Factory/Name przez pełne, zamknięte inicjalizatory trzech grup. Nie zakłada zgodności nazwy pola z nazwą zasobu; zachowuje oba ciągi oddzielnie. W Brix.Core.dll sprawdza konkretny konstruktor dwóch stringów (sygnatura2002010e0e): wywołanie System.Object::.ctor, bezpośredni zapis argumentu1 doFactory iargumentu2 doName, bez normalizacji w tym ciele. Nowa instrukcja, obce pole, nieznane przeciążenie, inna kolejność lub duplikat są odrzucane. Nie wykonuje bibliotek gry, delegatów ani nie kopiuje zasobów graficznych.

162 klucze: BuildResources 10, Accessories 69, Blocks 83. Cztery metody i dwa pliki DLL są wskazane wraz z SHA-256, RVA i sygnaturami; każdy wpis ma pozycję inicjalizatora.

Odczyt wypełnia lukę między symbolem CookBook a kluczem fabryki. **Nie dowodzi** jeszcze, że dany klucz rozwiązuje się do konkretnego prefabu z opisu zasobu, ani że prefab o podobnej nazwie jest wymienny. Nie dowodzi bieżących nadpisań, parametrów runtime, wielkości stosu czy liczby fizycznych sztuk. Przed przeniesieniem kolejnych danych do normalnej produkcji trzeba sprawdzić rejestr fabryk, powiązanie szablonów i zależności receptur. Dotychczasowe zestawy i menu stanowisk już opisuje output/m0-installed-recipe-bundles.json; SetDefault stanowiska sam w sobie nie jest listą receptur.

17 nowych testów PASS; komplet czytników/generatorów463 PASS przy53 niezmienionych fingerprintach. Indeks24 raporty/68 plików instalacji; nazwany katalog428 wpisów dziedzinowych. To nie liczba unikalnych przedmiotów ani procent ukończenia. Wszystkie runtime_measurement pozostają unobserved.

Dowody: output/m0-installed-factory-keys.json, output/m0-factory-keys-tests.json/.log, output/reference-facts-reset10-factory-keys.json/.md oraz output/reset10-reference-factory-keys-evidence.zip. Główna gra zachowuje468 źródeł po odebranej optymalizacji pocisków; bieżący przyrost M0 nie zmienia balansu ani domyślnych katalogów.


Kontrola wyboru biblioteki Core: kompletny odbiór465 PASS/54 niezmienione fingerprinty w output/m0-core-selector-tests.json. Wybranie Brix.Core.dll jest jawne; inne nazwy i ścieżki są odrzucane przed I/O. Domyślny odczyt wszystkich wcześniejszych czytników nadal wskazuje Assembly-CSharp-firstpass.dll. Indeks24 raporty/68 plików/428 wpisów pozostaje bez zmian.


Okno27: wcześniejszą lukę powiązania z prefabami zawężono dla69 kluczy Accessories, wymagając bezpośredniej hierarchii Factory/CloneTemplate i porównując LuaDriver.16 wyników receptur ma zgodne niezależne ID prefabów wyposażenia. Szczegóły: REFERENCE_TEMPLATE_LINKS.md. Nadal nie potwierdza to runtime AssetKey resolution ani ilości/parametrów podczas gry.501 testów CPU czytników PASS, bez zmian katalogów rozgrywki.
