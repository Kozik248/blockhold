# Koszt planowania rozkazów grupowych

Kod729 zachowuje dokładnie wybraną trasę AStar oraz przydział miejsc formacji. Podczas wstępnego planowania potrzebuje liczby punktów trasy, więc nie tworzy już dla każdej jednostki dodatkowej tablicy wszystkich komórek Vector3i. Rzeczywisty ruch nadal otrzymuje pełną trasę. Wyjście z zajętej palety korzysta z dotychczasowego wyboru według kosztu; częściowy graf, pamięć nieosiągalnych celów i jej unieważnianie po zmianie grafu zachowują wcześniejszą semantykę.

[Odbiór](../../output/reset44-group-scale-acceptance.json):10CPU2GPU, dwa bezpośrednio obejrzane rzeczywiste obrazy. Nowy test27/0 obejmuje dostępne i nieprawidłowe pola, ten sam początek/cel, zajętą paletę, brak drogi, wspólną pamięć odrzuceń, niegotowy graf i ponowne otwarcie przejścia. Dotychczasowe próby obejmują fizyczny ruch grup, oczekiwanie na nawigację, Save/Load, schody, palety, rozkazy oraz realny kontakt trzech uzbrojonych jednostek z przeciwnikiem.

## Kontrolowany pomiar CPU

Rzeczywisty planista,256 istniejących nieruchomych pracowników,4096 połączonych pól na płaskim terenie64×64, siedem próbek na rozmiar. Przypisania wszystkich stabilnych ID do miejsc były identyczne przed i po zmianie, również po odwróceniu zaznaczenia; obie próby361/0. [Porównanie](../../output/reset44-group-scale-comparison.json).

| Liczba jednostek w rozkazie | Mediana przed(ms) | Mediana po(ms) |
| --- | ---: | ---: |
| 1 | 14,335 | 12,197 |
| 10 | 21,543 | 15,695 |
| 50 | 63,663 | 37,675 |
| 100 | 68,976 | 58,835 |
| 256 | 167,770 | 142,565 |

Równolegle działała pełna regresja726. Wcześniejszy pomiar bazowy50 jednostek miał medianę42,236ms, co pokazuje zmienność obciążenia. To obserwacja kosztu konkretnego wywołania, nie wiarygodny procent przyspieszenia całej gry, naturalna gospodarka, pełna bitwa150 jednostek, pomiar renderowania lub odbiór M7. Duże grupy nadal przekraczają docelowy budżet klatki; potrzebne są dalsze pomiary oraz planowanie porcjami bez zmiany atomowości rozkazów i ich trwałości.

Pierwszy nowy fixture miał błędną liczbę argumentów usuwania bloku i nie kompilował się; oba oryginalne logi zachowano. Poprawiony fixture przed zmianą wykazał brak nowej metody liczenia(1/1), a po zmianie27/0. Sam brak nowej metody jest kontrolą nowej możliwości, nie dowodem błędu wcześniejszych tras. Właściwym punktem startowym optymalizacji są zachowane rzeczywiste pomiary.

Pełny inwentarz729 ma516 scenariuszy(357CPU154GPU5długich); nie jest wynikiem516PASS. Działająca pełna726513 i zakolejkowana728515 mają wcześniejsze źródła. Odebrany pakiet Windows728 poprzedza tę optymalizację. Cały plan pozostaje otwarty.

## Następny brak: ograniczenie pracy w obsłudze wejścia

Osobny test przed implementacją na niezmienionym729:50 jednostek wykonuje100 wyszukiwań AStar w jednym rozkazie(50 podczas planowania formacji i50 w command_direct_move→move_to),34,872ms w tej próbie. Pięć kontroli, cztery oczekiwane porażki nowego kontraktu pracy porcjami; brak błędów skryptu. [Zachowany raport](../../output/reset44-group-budget-input-red-result.json). Akceptacja wszystkich50 aktorów pozostaje poprawna. Ten RED nie unieważnia odebranej optymalizacji729; ujawnia kolejny brak względem celu M7.

Samo podzielenie wstępnego planowania pozostawiłoby50 wyszukiwań przy zatwierdzeniu. Dalsza implementacja musi przygotować także trasy ruchu, sprawdzić aktualność grafu, startów i intencji, a następnie atomowo ustawić cele całej grupy bez ponownego wyszukiwania. Wymagane dodatkowe próby: globalny budżet każdego kroku, Save/Load w trakcie, Stop/nowy rozkaz, usunięcie aktora i zmiana nawigacji. Proponowany limit8 zapytań jest własnym limitem pracy, nie parametrem referencji ani gwarancją czasu ściennego. Kod tej kolejnej zmiany nie został jeszcze wdrożony.

Aktualizacja02.11.2026/okno46: dalszy kandydat740 opisano w [porcjowaniu rozkazów](GROUP_ORDER_PLANNING.md). Kod główny729 pozostaje dotąd bez integracji tego kandydata. Audyt wykazał, że27-kontrolny test liczenia używał pustej palety, więc sama ta próba nie ćwiczyła wyjścia z faktycznie zajętego pola. Nowy28-kontrolny wariant wymusza i potwierdza maskę zajętości; osobny test dokładności tras ma59 kontroli. Historyczne raporty zachowano, nie przypisano im nowego pokrycia. Pełne zamrożone726513 i728515 niezależnie zakończyły się PASS w oknie45, na wcześniejszych źródłach.
