# Automatyczne ekipy stref

Karta każdej kopalni, strefy ścinania/zbierania i tunelu ma `Auto` (0–4096)
oraz `Priorytet` (−10–10). Auto określa docelową liczbę całej ekipy, łącznie
z ręcznie przypisanymi cywilami. 0 zachowuje dotychczasowy ręczny przydział.
Osobny Limit nadal ogranicza nowe przydziały; 0 w polu Limit oznacza brak limitu.

Wolny autonomiczny cywil najpierw sprawdza globalną kolejkę budowania,
transportu i produkcji. Dopiero po jej przejrzeniu może uzupełnić strefę.
Wyższy priorytet wygrywa między strefami; remis rozstrzyga stabilne ID flagi.
To priorytet nowych przydziałów, a nie przerywanie rozpoczętej pracy.
Nie przenosi ręcznych ekip i nie zmienia rozkazów ruchu, Stop ani wojska.
Nie przydziela w czasie pauzy, odczytu świata lub przebudowy grafu.

Zmniejszenie Auto lub ustawienie 0 zwalnia automatycznych członków dopiero
po wykonaniu rozpoczętego kroku i zakończeniu transportu własnego urobku.
Pełny magazyn zachowuje ładunek i jego ID aż do udanej dostawy.
Ręcznie przydzieleni członkowie pozostają. PPM z ponownym ręcznym rozkazem
do tej samej flagi przejmuje już przypisanego cywila bez restartu jego pracy.
Pauza strefy zachowuje aktualną ekipę i blokuje uzupełnianie.

Pusta lub niedostępna strefa oddaje automatycznego cywila, który przez
5 sekund czasu rzeczywistego nie wybiera jej ponownie. Tunele zachowują
budżetowany iterator skanu aż do ukończenia rundy. Dzięki temu pusta strefa
nie zatrzymuje ekipy na stałe, a ograniczony skan nie zaczyna od początku
po każdym odpytaniu. Nowe cele mogą wznowić pracę. Całkowicie wyczerpane
kopalnie/tunele zachowują istniejącą regułę zamknięcia po dostawie urobku.

GameCommand v20 dodaje `SET_MARKER_STAFFING` (38), z `count` i `priority`,
identyfikatorem i rewizją flagi. Typy, zakresy, właściciel, deduplikacja
i dostępność sesji są walidowane przed zmianą. Zapis przechowuje politykę,
bez bieżących ekip, ścieżek i rezerwacji. Po Load wolni cywile ponownie
realizują Auto. Starsze zapisy bez tych pól pozostają ręczne.

Rekrutacja jest operacją synchroniczną bez await. Strażnik wyklucza ponowne
wejście z callbacku przydziału oraz z trwającej rezerwacji globalnego zadania.
Nie podłącza WorkerAI do flagi usuniętej synchronicznie przez obserwatora.

Testy `marker_staffing_test`, `marker_staffing_physics_test` i
`marker_staffing_input_test` badają odpowiednio konkurencję stref/komendy,
rzeczywiste wydobycie i zachowanie ID po zmianie polityki oraz strzałki UI,
szybkie press/release, ZSTD i 720p. Odbiór i pełne logi są w
[raporcie](../../output/m3-staffing-acceptance.json) oraz
[archiwum prób](../../output/m3-staffing-logs.zip).
