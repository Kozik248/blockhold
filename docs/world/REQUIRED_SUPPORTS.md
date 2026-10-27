# Wymagane styki podpór prefabu

`BlockDefinition.required_support_cells` opisuje 2–16 różnych pól siatki
przylegających do zewnętrznej ściany znormalizowanego obrysu. Każde pole
musi mieć podparcie. Lista pusta zachowuje istniejącą zasadę dowolnego
kontaktu: zwykłe bloki mogą tworzyć nawisy, a stacje wymagają podłoża.
Obrót zmienia styki razem z obrysem, bez zmiany ID, kosztu i płatności.

Przykładowy syntetyczny pomost 3×1×1 wymaga pól `(-1, 0, 0)` i `(3, 0, 0)`:
dwóch brzegów na tej samej wysokości. Autor może zamiast nich wskazać pola
pod końcami. Nie są to zmierzone parametry mostu Castle Story.

Planowanie sprawdza wszystkie styki. Biblioteka rozwiązuje zależności
całych prefabów: każda grupa wymaga podparcia, a zwykły prefab zachowuje
jedną grupę dopuszczalnych kontaktów. Brakujący brzeg można zaplanować
razem z pomostem, jeśli sam jest zakorzeniony. Cykl duchów nie tworzy
własnej podpory. Gotowy projekt czeka na rzeczywiste wykonanie brzegów.
Usunięcie wymaganego styku kasuje cały niezbudowany obiekt.

Podczas badania spójności gotowy pomost jest początkowo wyłączony z grafu.
Przekazuje podparcie dopiero po dotarciu BFS do wszystkich wymaganych pól
z kotwic lub podłoża. Nie może podtrzymać zerwanego brzegu przez własny
pokład. Ten sam przebieg aktywuje zależne obiekty i wykrywa zawalenia;
wzajemnie zależne pomosty bez niezależnego oparcia pozostają odłączone.

Obliczenie w wątku posiada kopię wokseli, kotwic i reguł. Zmiana dowolnego
z tych danych unieważnia wynik przed zastosowaniem. Zapis odtwarza reguły
z katalogu prefabu. Wielopolowy obiekt zachowuje jeden rachunek materiałów
i istniejące identyfikatory odzysku, również w oczekującym zawaleniu.

Test `required_support_test.gd` obejmuje walidację danych, cztery obroty,
bibliotekę, cykle i kaskady, izolację snapshotu, ruch Jolt i Save/Load.
Dodatkowy scenariusz buduje pomost z jednego oryginalnego materiału,
zapisuje pracującego cywila, przecina fundament w trakcie marszu i sprawdza
utratę podłogi, drogi i pojedynczy odzysk. Wersja renderowana korzysta
z rzeczywistego GPU, a fizyka ma wyłączoną podłogę demonstratora.

Odbiór ścieżki wątkowej: 177 asercji CPU / 179 GPU PASS oraz 19 asercji
dotychczasowego testu snapshotu BFS. Raport
[próby wątkowej](../../output/m4-required-support-threaded.json) potwierdza
`source_changed=false`. Pierwotne błędy nowego fixture i za krótki timeout
oddzielnej próby zamku zachowano. Pełna regresja CPU jest uruchamiana osobno;
wynik tego przyrostu nie oznacza ukończenia całego M4.

Domyślny katalog gracza nie otrzymuje jeszcze mostu linowego. Nadal otwarte
są potwierdzone materiały i parametry referencji, długości i narzędzie
planowania mostu oraz pełny zakres M4.

Oficjalny komunikat „0.9 & You — Rope Bridges” z 11.04.2017 potwierdza
budowę między brzegami bez pracowników po drugiej stronie oraz możliwość
łączenia budowli. Treść pobrano z API Steam po błędzie pobrania strony;
[metadane i SHA-256](../../output/m0-bridge-source-evidence.json) zachowują dowód.
To komunikat historyczny, bez kosztów i limitu długości wersji 1.1.10a.
