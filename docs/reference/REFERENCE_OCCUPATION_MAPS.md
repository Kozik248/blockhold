# Statyczne mapy kategorii narzędzi i klas referencji

Narzędzie `tools/read_reference_occupation_tables.py` sprawdza pełny inicjalizator trzech słowników, ich typy generyczne, trzy bezparametrowe konstruktory słowników, typowane singletony kategorii oraz stałe dwóch niezależnych enumów. Odczyt DLL jest metadanymi; kod gry nie jest wykonywany.

| Pole kategorii narzędzia | Occupation.Type | Occupation.Job | ID animacji Int32 |
|---|---|---|---:|
| knightTool | Knight (1) | Knight (2) | 1 |
| archerTool | Archer (2) | Archer (3) | 2 |
| crossbowTool | Archer (2) | Arbalist (4) | 3 |
| alchemistTool | Archer (2) | Alchemist (5) | 4 |
| geomancerTool | Archer (2) | Artificer (6) | 5 |
| halbardTool | Knight (1) | Halberdier (1) | 6 |

Słownik kategorii używa `Brix.Game.AI.CategorieOutil`. Pola `Adjectif.knightTool` i pozostałe mają własne konkretne podklasy tej kategorii; nie są samym typem bazowym ani surowymi napisami JSON. Zweryfikowano9 takich pól,9 przypisań kategorii zawodu,6 przypisań nazwanej pracy i6 identyfikatorów animacji. Trzech liczników nie wolno sumować jako liczby odrębnych klas.

Przykład: CrossbowTool przypisuje kategorię Archer(2), pracę Arbalist(4) i ID animacji3. Wartości2/4/3 pochodzą z różnych dziedzin i nie są zamienne. Dodatkowe kikiriTool/slingerTool/lancerTool istnieją tylko w odczytanej tabeli kategorii; nie potwierdzają dostępności klas lub wyposażenia w normalnej rozgrywce.

To nie jest pomiar doboru klasy żywej postaci. Kolejność wyboru z wielu pasujących kategorii, skład fizycznego zestawu, produkcja, zachowanie i parametry walki nadal wymagają niezależnych dowodów. Nie zmieniono katalogu gry ani statystyk. M0 pozostaje otwarte.

[Raport z lokalizatorami i hashami](../../output/m0-installed-occupation-tool-maps-reset30-v2.json), [indeks28 raportów/70 sprawdzonych plików](../../output/reference-evidence-index.json), [592 testy Python](../../output/reset30-python-with-occupation-maps-result.json). Wczesny raport reset30 bez dodatkowej kontroli podklas zachowano jako historyczny pomiar; aktualnym dowodem jest v2.
