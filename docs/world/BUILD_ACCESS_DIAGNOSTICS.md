# Diagnoza dostępu do budowy

Wybrany bezczynny cywil pokazuje najnowszą przyczynę odrzucenia budowy
w panelu rozkazów, wraz z komórką konkretnego projektu. Wynik powstaje
w zwykłej próbie `_find_approach`; HUD nie wykonuje nowego A*.

Możliwe opisy: brak stanowiska na wysokości i w zasięgu, zajęte stanowiska,
brak drogi od odbioru materiałów, albo odcięcie powrotu przez przyszły blok.
Wskazówki dotyczą schodów/pomostu, prześwitu, bram i zachowania wyjścia.
Odrzucenie nie zmienia istniejących reguł budowy ani rezerwacji.

Obserwacja jest przejściowa, nie trafia do zapisu. Wygasa po pięciu sekundach,
zmianie komórki cywila, rewizji grafu lub zajętości. Jest ukrywana podczas
aktualizacji grafu, po anulowaniu/zastąpieniu projektu oraz gdy zadanie
przestaje oczekiwać. Udane znalezienie stanowiska usuwa starą diagnozę.

`build_access_diagnostics_test.gd` potwierdza rzeczywiste odrzucenie piątego
poziomu bez dojścia, dokładną lokalizację, brak zmian materiałów i liczników
zapytań przy powtarzanym HUD oraz wygaszanie po ruchu, zmianie grafu i anulowaniu.
Uzupełniono scenariusze czterech przyczyn: zatrzymani pracownicy zajmują
wszystkie stanowiska, rzeczywista wyrwa oddziela materiały od celu, a ostatni
klocek obok dachu odciąłby jedyną trasę powrotną. Odsunięcie jednostek i
odbudowa przejścia przywracają możliwość pracy i usuwają ostrzeżenia.
Końcowa para ma 21 asercji CPU i 33 GPU PASS, source_changed=false. GPU
sprawdza rzeczywisty tekst w panelu wybranego cywila, odstęp od kart przy 720p
i zapisuje cztery obrazy; obrazy obejrzano. Konsolidacja: 8 profili PASS
(5 CPU, 3 GPU), wraz z dotychczasową budową i poradnikiem. Pierwotne błędy
fixture zachowano: nietypowana tablica selekcji i porównanie niezmienności
obejmujące klatki silnika. Odczyt niezmienności jest teraz sprawdzany
bezpośrednio, oddzielnie od oczekiwania na render.
Nie jest to pełny inspektor projektów ani zamknięcie M4.

[Odbiór](../../output/m4-access-acceptance.json) · [Logi](../../output/m4-access-logs.zip)
