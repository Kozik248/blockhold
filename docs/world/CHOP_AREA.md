# Ścinanie drzew z obszaru

W narzędziu Kop / Ścinaj przytrzymaj Alt i przeciągnij LPM pomiędzy dwoma
punktami terenu. Zwolnienie tworzy zlecenia dla obecnych własnych/neutralnych
drzew w prostokącie kolumn X/Z, niezależnie od ich wysokości. Pojedynczy LPM
nadal ścina wskazane drzewo albo tworzy flagę kopania. Podgląd gestu niczego
nie wycina; zwolnienie nad HUD, zmiana narzędzia, utrata fokusu i pauza anulują
niedokończony gest.

Opis poniżej dotyczy domyślnego, jednorazowego gestu. Zaznaczenie **Trwała
strefa** udostępnia Drzewa lub Luźne surowce i tworzy flagę z ręcznie przypisaną
ekipą, pauzą i limitem. Te flagi pozostają także po wyczerpaniu bieżących celów.
[Aktualne reguły stref, filtrów i nawigacji](../ai/TASK_MARKERS.md).

GameCommand v9 dodaje CHOP_AREA z dwoma wartościowymi końcami obszaru.
Starsza koperta nie może deklarować tego rodzaju. Po sprawdzeniu granic i
własności obszar wybiera istniejące ID drzew, pomija już zlecone i tworzy
do 256 nowych intencji naraz. Brak miejsca w kolejce lub historii ID odrzuca
całą partię przed dodaniem pierwszego wiersza. Jeden sygnał publikuje gotowy
zestaw. Ponowne wysłanie przyjętej koperty nie duplikuje zleceń.

Zlecenia mają dotychczasowy TaskIntent: ID, konkretny cel drzewa, aktywność,
priorytet i wykonany czas. Zapis/odczyt zachowuje pozostałe cele; ukończone
drzewo nie jest ścinane ponownie. Narzędzie Zlecenia drzew pokazuje współrzędne,
stan, pauzę, wznowienie i usunięcie. Skasowanie wiersza zachowuje niewycięte
drzewo. Można ponownie objąć je obszarem, aby zlecić pracę na nowo.

Jednorazowy wariant M3 pozostaje listą aktualnych drzew. Trwałe flagi ścinania
oraz zbierania są opisane osobno; tunele i pełny katalog pracy obszarowej
pozostają otwarte.
Wartości są dotychczasowymi regułami Blockhold: jedno drzewo daje trzy kłody
po rzeczywistej pracy, a samo zaznaczenie nie daje surowców.

Próby Native i GPU ścinają dwa oryginalne drzewa, wstrzymują jedno, zapisują
pozostały cel, wznawiają i uzyskują dokładnie sześć kłód. Drzewo poza obszarem
pozostaje. GPU sprawdza prawdziwy Alt/drag/release, panel zleceń, pauzę/wznowienie/
usunięcie oraz anulowanie nad HUD i po utracie wejścia. Regresje zachowują
pojedyncze ścinanie, intencje, produkcję, selekcję i wcześniejsze kolejki.
[Podgląd gestu](../../output/chop-area.png).
