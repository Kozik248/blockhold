# Wybór produktu stacji M3

W trybie produkcji kliknięcie stacji z wieloma recepturami otwiera jej
produkty zamiast natychmiast zamawiać recepturę domyślną. Każdy przycisk
pokazuje składniki, liczność produktu i czas. Okno przejmuje liczbę partii
lub cel zapasu z paska narzędzi; obsługuje partie ręczne, produkcję ciągłą
i produkcję docelową. Stacja z jedną recepturą zachowuje dotychczasowe
bezpośrednie kliknięcie. Wyłączenie automatyzacji nie wymaga wyboru produktu.

Wybrany przycisk przekazuje kopertę polecenia do kolejki kontrolera gracza.
Wykonanie odbywa się w kroku fizyki przez zwykłe sprawdzenie poleceń świata.
Tożsamość i rewizja stacji oraz kontekst świata pochodzą z chwili otwarcia
okna. Numer kolejności jest świeży przy zatwierdzeniu, więc inne polecenie
wydane w międzyczasie nie unieważnia poprawnego wyboru. Przebudowana stacja
lub stary kontekst po Save/Load nie otrzymają zlecenia. Odczyt świata i zmiana
narzędzia zamykają niedokończony wybór, a pauza nie pozwala go zatwierdzić.

Okno pojawia się nad kartami zadań także w kolejności odbierania wejścia;
obszar okna nie wysyła gestów do świata. Anulowanie nie tworzy intencji.
Test kliknięć wykrył niewłaściwą warstwę kolizji testowego warsztatu;
fixture otrzymał tę samą warstwę wybierania 2 co Pień Cieśli i Kuźnia.
Nie zmieniono modeli ani receptur katalogu gracza.

`station_recipe_input_test.gd` używa rzeczywistego HUD, raycastu stacji,
zdarzeń myszy i kolejki kontrolera. Sprawdza drugi produkt w trzech partiach,
zapis, anulowanie, politykę docelową, zmianę narzędzia, stare polecenie po
Load, przebudowę stacji, pauzę i obraz okna. Wywołanie polecenia między
otwarciem a wyborem potwierdza poprawną obsługę kolejności kopert.

Oba produkty pokazywane w testach są syntetyczne. Dla nowych zasobów
Castle Story nadal trzeba potwierdzić czasy oraz źródło włókna. Główna gra
zachowuje dotychczasowe pięć zasobów. Fizyczny test budowy wymagającej
drugiego produktu ukończono w [SECOND_RECIPE_BUILD.md](SECOND_RECIPE_BUILD.md).

Akceptacja: 8 wybranych profili PASS, 0 FAIL. Nowy profil GPU ma 20 kontroli,
w tym dopasowanie okna przy 800×600, 1280×720 i 1280×800. Kontrolnie przeszły
dotychczasowe kliknięcia partii i polityk, koperty poleceń, reguły receptur,
fizyczna produkcja oraz zapis intencji. Pierwotne błędy fixture i zasłonięty
przycisk Anuluj zachowano w archiwum. To regresja etapu, nie całego projektu.
[Wyniki](../../output/m3-recipe-ui-acceptance.json).
