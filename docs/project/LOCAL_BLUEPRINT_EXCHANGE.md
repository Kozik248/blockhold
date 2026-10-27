# Lokalna wymiana projektów budowli

W panelu **Projekty** przyciski **Eksportuj…** i **Importuj…** przenoszą pojedynczy zapisany układ przez plik JSON. Po imporcie układ trafia do biblioteki. **Ustaw projekt** tworzy zwykłe plany, które pracownicy realizują z normalnych materiałów.

Eksport zapisuje wybrany projekt. Standardowe okno wymaga potwierdzenia zastąpienia istniejącego pliku; anulowanie zachowuje poprzednią zawartość. Nazwy plików powstają z nazwy projektu, obsługują Unicode i mogą zostać zmienione w selektorze. Aktywna biblioteka oraz istniejący plik tymczasowy są chronione przed zastąpieniem przez eksport.

Import dodaje jedną pozycję. Przy kolizji nazwy powstaje kopia z kolejnym numerem, np. „Łuk (2)”. W chwili zatwierdzenia odczytywana jest bieżąca biblioteka z dysku, dzięki czemu zachowane zostają również poprawne zmiany wprowadzone w innym oknie. Uszkodzona biblioteka pozostaje na dysku, a zapis zostaje zablokowany. Zamknięcie selektora, pauza i przejście do menu porzucają oczekującą operację.

## Format i granice

Obowiązuje dotychczasowy format biblioteki1: obiekt `version`/`designs`, z dokładnie jednym projektem w pliku wymiany. Projekt zawiera nazwę oraz pozycje względne, typy prefabów i obroty. Zachowano granice64projektów w bibliotece,512prefabów i4096komórek na układ oraz2MiB na plik. Walidacja odrzuca m.in. ułamkowe współrzędne, nakładające się obrysy, teren, nieznaną wersję i dodatkowe pola.

Importowane dane nie zawierają tożsamości świata ani opłaconych przedmiotów. Koszt oblicza lokalny katalog. Odczyt i zapis świata zachowują dotychczasowy schemat. To przyrost M10 dotyczący projektów budowli; edytor terenu, format wymiany map i odbiór między komputerami pozostają otwarte.

## Sprawdzenie

Na identycznym runtime628 przeprowadzono8CPU+4odrębneGPU PASS. Nowy test danych ma32kontrole; końcowe wejście GUI92kontrole bez błędów. Obejmuje rzeczywiste kliknięcia eksportu/anulowania, zatwierdzenie nazwy pliku Enter przy imporcie, cztery skale UI0.75/1/1.25/1.5 w720p, Unicode, odmowę nadpisania, błędny JSON, zewnętrzne zmiany biblioteki, pauzę i zwykły powrót do menu z otwartym selektorem. Import i eksport zachowały dokładny stan świata oraz licznik ID. Sprawdzono11niezmiennych obrazów GPU. Wyniki CPU nie stanowią odbioru obrazu.

[Odbiór](../../output/reset32-blueprint-exchange-acceptance.json), [przegląd obrazów](../../output/reset32-blueprint-exchange-visual-review.json), [bieżący manifest628](../../output/reset32-current628-blueprint-exchange-manifest.json). Inwentarz441=310CPU+126GPU+5długich jest wykazem testów, bez deklaracji ukończenia całej macierzy.

Wczesna próba wykazała zbyt duży selektor; końcowy rozmiar uwzględnia logiczny obszar rodzica i potrafi się zmniejszyć po zmianie skali. W testach własnego okna wymagane jest prawdziwe najechanie kursorem, więc test GPU korzysta z blokady pulpitu i przywraca pozycję kursora z początku próby. Zrzuty odrzuconych prób i ich raporty zachowano. Osobna kontrola tylko do odczytu wykazała, że wcześniejsza różnica świata była wyłącznie wygładzaniem kamery o około0.0000034stopnia; nieruchoma kamera fixture pozwala zachować pełną asercję bajtową. Jeden wcześniejszy eksperyment zakończył się błędem C++ podczas kończenia nieudanej próby. Nie ustalono jego przyczyny; końcowe testy prawidłowego zamknięcia selektora i przejścia sceny zakończyły się kodem0.

Dokumentacja użytych interfejsów: [FileDialog](https://docs.godotengine.org/en/stable/classes/class_filedialog.html), [wejście Viewport](https://docs.godotengine.org/en/stable/classes/class_viewport.html), [zdarzenia okien](https://docs.godotengine.org/en/stable/classes/class_inputeventfromwindow.html). Pełny M10 i cały plan pozostają otwarte.


## Zmiany biblioteki poza grą —okno32,630

Zapis przechwyconej konstrukcji ponownie odczytuje plik biblioteki i dopisuje projekt do aktualnej kolekcji. Zewnętrznie dodany projekt i jego kolejność pozostają zachowane. Nazwa, która pojawiła się na dysku po otwarciu panelu, jest odrzucana jako duplikat; przechwycony układ pozostaje dostępny.

Usunięcie odnajduje wybrany projekt po pełnej treści, zamiast używać nieaktualnego indeksu listy. Zewnętrzna zmiana kolejności nie usuwa innego projektu. Jeśli wybrany projekt zastąpiono lub usunięto, operacja pozostawia plik i odświeża listę z wyjaśnieniem. Uszkodzony lub usunięty wcześniej niepusty plik blokuje zapis/usuwanie/import; jego bajty nie są zastępowane danymi z pamięci. Ten sam odczyt jest wspólny dla importu.

Kontrola RED odtworzyła12 błędów w18 asercjach. Końcowe8CPU/3GPU przeszły; nowy test18CPU i14GPU obejmuje rzeczywiste kliknięcia Zapisz/Usuń oraz dwa obejrzane obrazy komunikatów. Pierwsza zielona próba18/0 pozostaje formalnie FAIL, ponieważ użyła niewłaściwego nagłówka RESULT; końcowy test zachowuje asercje i spełnia kontrakt PASS runnera.

[Odbiór630](../../output/reset32-blueprint-stale-acceptance.json). Zakres obejmuje zmiany pliku pomiędzy działaniami użytkownika; nie implementuje blokady wieloprocesowej ani atomowego compare-and-swap przy jednoczesnym zapisie w tej samej chwili. Format biblioteki i zasady symulacji pozostają bez zmian. Pełna macierz628/441 działa oddzielnie;443 w630 jest inwentarzem, nie wynikiem całego planu.


## Zachowanie pliku odzyskiwania —631

Library.write_file odmawia zapisu, gdy przed działaniem istnieje `blueprint-library.json.tmp`. Dotychczasowa biblioteka i plik odzyskiwania zachowują dokładne bajty, także gdy .tmp jest niepełny. Gra nie wybiera automatycznie wersji do odzyskania i nie usuwa tego pliku. Po błędzie przechwycony układ pozostaje w pamięci, a Zapisz pozwala ponowić po świadomym uporządkowaniu plików. Plik .tmp warto najpierw skopiować; poprawka nie wykonuje tej decyzji za gracza.

RED12/8 →12/0. Sześć zestawówCPU i dwa różneGPU potwierdziły ten sam runtime: rozszerzony test rzeczywistych przycisków21/0 i wymiana projektów92/0. Obejrzano9 obrazów. Pierwszy test wymiany w tej próbie miał92/34 przy braku hover przycisku wyboru pliku; zachowano go w archiwum. Końcowy sterownik jawnie żąda focus dla okna przed ruchem myszy i zachowuje wszystkie92 asercje. Przyczyny początkowego hover nie ustalono; wynik nie jest dowodem konkretnego błędu Windows ani nakładania procesówGPU.

[Odbiór631](../../output/reset33-library-recovery-acceptance.json). Format i symulacja pozostają bez zmian. Sprawdzono istniejący plik odzyskiwania przed działaniem; nie jest to blokada wieloprocesowa przy równoczesnym zapisie. Wydanie Windows630 jest osobnym wcześniejszym pakietem; nie zawiera jeszcze tej poprawki631.


Zmianę nazwy istniejącego układu i jej odbiór635 opisuje [Edycja biblioteki](BLUEPRINT_LIBRARY_EDITING.md).
