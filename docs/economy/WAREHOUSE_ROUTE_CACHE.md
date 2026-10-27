# Koszt odbioru w jednej kompletnej partii

Magazyn zachowuje atomowe rezerwacje, rzeczywistą dostępność, najbliższy przedmiot i dotychczasową kolejność przy równych kosztach. Powtarzający się składnik nie uruchamia kolejnego A* dla tego samego ciała w ramach jednej próby. Lokalny słownik znika po wywołaniu; nowa pozycja pracownika i zmiana grafu zawsze powodują nowy odczyt. Nie dodano persistent cache ani stanu zapisu. Wybór nie wykonuje yield ani zmiany zapasu przed zatwierdzeniem całej partii.

Czerwony kontrakt285 asercji ma trzy oczekiwane porażki nadmiarowych zapytań; po poprawce przechodzi, razem z kontrolą rzeczywistych ID, zmiany pozycji i niedostępnego magazynu po przebudowie grafu. Kontrolowane trzy próby rezerwacji tego samego kompletu30 prawdziwych rud, zwalnianego po każdej próbie zmniejszają zapytania kosztu z1395 do90. Dokładna kolejność wszystkich wybranych ID, trzydzieści ciał i brak pozostałych rezerwacji są identyczne. Zmierzono2012193µs przed i139240µs po pod współdzielonym obciążeniem hosta. To pomiar podsystemu magazynu/A*, nie FPS mapy ani tempa partii.

Wcześniejszy ilościowy preflight nadal odrzuca niekompletny zestaw bez zapytań tras. Kompletne zestawy nadal wymagają rzeczywiście osiągalnych ciał; nie powstają żadne nowe materiały, receptury, parametry walki czy wartości referencji.

Odbiór:15CPU+5GPU kandydata na jednym525-źródłowym snapshotcie, następnie5CPU+3GPU integracji i świeży eksport86. Pełnej macierzy352 ani dwóch długich benchmarków nie ponawiano. Cały plan pozostaje otwarty.

[Odbiór](../../output/resume-2026-10-21-reset16-route-cache-acceptance.json).
