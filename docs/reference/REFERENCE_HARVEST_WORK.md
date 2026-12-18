# Referencja: źródło włókien i jednostka pracy

W przykładach PowerShell zmienna `CASTLE_STORY_DIR` wskazuje lokalny katalog instalacji gry referencyjnej.

Dalszy statyczny odczyt tej samej zainstalowanej referencji potwierdził:

| Element | Odczytany fakt | Lokalizator CIL (RVA) |
|---|---|---:|
| PlantData.get_Type | typ natury 1 | 553628 |
| NatureData.ExpectedQte dla typu 1 | 2 sztuki | 551172 |
| PlantRegistry.SpawnGarnottes | qte=2, RawFiber, naturelle=true | 555232 |
| Recipe.WorkOn | odejmuje jedną jednostkę z recipe.work | 969224 |

Fabryka Garnotte.Nouvelle jest statyczna i ma parametry position, qte,
assetKey, naturelle. Ilość 2 jest więc argumentem ilościowym, a nie czasem.
Prognoza zasobu typu roślinnego i fizyczny spawn zgadzają się. Mapa Lua
wcześniej potwierdziła semantyczne Plant jako wejście włókien dla krosna.

Recipe.WorkOn nie odejmuje delta czasu: jedna inwokacja odejmuje 1.
Wcześniej odczytane Work=10 dla lin i tkaniny nadal nie oznacza 10 sekund.
Generator pracy stacji korzysta z jej animacji; nie ustalono odstępów
czasowych, czasu zbioru, warunków wzrostu ani odrastania roślin. Odpowiednie
pola raportu pozostają null. Są to fakty statyczne dla konkretnego hasha DLL,
bez obserwacji ewentualnych zmian runtime. Nie dodano niezmierzonych czasów
ani nowych materiałów do głównej gospodarki gry.

Czytnik tools/read_reference_work.py nie uruchamia kodu gry. Waliduje
rozpoznany getter, konkretną gałąź switch, sygnaturę fabryki, pozycję spawnu
oraz operację na polu pracy. Odrzuca obce pola, inne zasoby, dodatkowe
wywołania, niewłaściwe ilości i nieznane gałęzie. Raport zawiera hash i RVA,
bez kopii zasobów czy metod gry w śledzonych plikach projektu.

    python tools/read_reference_work.py --installation "$env:CASTLE_STORY_DIR" --output output/m0-installed-plant-work.json
    python -m unittest discover -s tests -p "test_reference_*reader.py" -v

Łącznie 15 testów parserów PASS: 6 wcześniejszych receptur i 9 nowych
semantyki pracy i zbioru. Nowy czytnik sprawdzono także na rzeczywistej
instalacji. Testy referencji są niezależne od 247 zestawów Godota.

[Dowód odczytu](../../output/m0-installed-plant-work.json),
[testy i hashe narzędzi](../../output/m0-reference-work-tests.json),
[receptury krosna](REFERENCE_RECIPE_READER.md).

Dalszy dowód: AnimationNodes.WaitForHit (RVA 791332) oczekuje na
animationEventBoard.OnEvent. Ma osobny guard 2000 ms prowadzący do błędu;
nie jest to okres produkcji. Czytnik odróżnia te wartości i nadal zapisuje
elapsed_recipe_seconds=null. Nowe testy odrzucają obce źródło zdarzenia,
niepoprawny timeout lub brak ścieżki błędu. Końcowy zestaw wszystkich
czytników referencji ma 52 testy PASS: [raport](../../output/m0-reference-final-tests.json).
