# Ruch grup i oczekiwanie na nawigację

Nowe rozkazy Ruch, Broń punktu i Atakuj w drodze przydzielają wybranej grupie
różne miejsca blisko klikniętego celu. Najpierw sprawdzają dostęp do całej
grupy; niedostępny członek lub droga nie przerywa wcześniejszych rozkazów.
Jedna wybrana jednostka zachowuje dokładną wskazaną komórkę.

Przydział korzysta ze stabilnych ID i połączonych punktów aktualnego grafu.
Omija zajęte miejsca oraz cele innych pracowników. Kandydaci są ograniczeni
do ośmiu pól poziomo i dwóch wysokości od punktu, z limitem 1024 sprawdzanych
punktów oraz 256 członków. Brak miejsca daje konkretny komunikat. Nie jest
to pełny system formacji bojowych. [Lokalne odstępy i omijanie](WORKER_TRAFFIC.md)
koordynują rozpoczęte kroki; pierwsze osoby zajmują dalsze miejsca korytarza.

GameCommand v8 wprowadza domyślny rozdział miejsc i opcjonalny boolean
`spread`; `false` zachowuje wspólny cel. Wersje 1–7 nadal mają dawny wspólny
cel. Starsza koperta nie deklaruje nowego payloadu. Obrona i atakowanie
w drodze zapisują oddzielną komórkę każdego rycerza; ręczny atak nadal
wskazuje jednego konkretnego przeciwnika.

Jeżeli graf jest chwilowo niepełny, v8 zachowuje oczekujący rozkaz, zwalnia
dotychczasową pracę/ładunki i bezpiecznie zatrzymuje członków. Po przebudowie
sprawdza cel ponownie i sam rozpoczyna ruch. Działa to także dla jednej
jednostki. Już rozpoczęty MOVE zachowuje swój indywidualny cel podczas
transakcji grafu; nie teleportuje pracownika i nie interpretuje chwilowej
niedostępności jako ostatecznej utraty trasy. Po rzeczywistym usunięciu
celu dotychczasowe reguły przerwania pozostają aktywne.

Oczekiwanie ma opcjonalny zapis `pending_group_orders`. DTO v2 zawiera
wersję, rodzaj, ID aktorów, komórkę i boolean rozdziału; odczyt v1 bez tego
booleanu zachowuje rozdział grupy. Nie zapisuje ścieżek, rezerwacji ani Node.
Nieznany/cudzy/martwy aktor, cywil przy celu militarnym, zduplikowany przydział,
zły typ lub komórka odrzuca plik przed usunięciem świata. Starszy zapis bez
listy nie tworzy oczekiwania. Plik ZSTD przechowuje ten zamiar razem z produkcją
i filtrami, także z menu pauzy.

Stop, nowy ruch, nowy przydział lub uzbrojenie usuwa oczekiwanie dotyczące
wybranych jednostek. Pozostałe osoby mogą wznowić swój rozkaz. Śmierć i zmiana
roli/właściciela usuwają nieuprawnionych członków. Pauza i wynik partii blokują
odroczone wykonanie. Bez dostępnej drogi/miejsc zamiar czeka z wyjaśnieniem,
aż teren się zmieni albo gracz wyda nowy rozkaz.

Próby Native obejmują trzy jednostki przechodzące bramę szerokości jednego pola,
checkpoint w marszu, trzy różne miejsca, obronę i atakowanie w drodze. Druga
próba uruchamia prawdziwe porcjowane zmiany grafu, zapis podczas oczekiwania,
wznowienie po odczycie i bez odczytu oraz przebudowę w połowie fizycznego kroku.
GPU sprawdza te same scenariusze i prawdziwy PPM dwóch wybranych jednostek.
Nie są to pomiary wydajności pełnej partii. Osobne próby lokalnego omijania
obejmują także naprzeciwległy ruch, schody i transport z zachowaniem ID.
