# Zestawy ręcznej produkcji M3

Katalog gospodarki może opcjonalnie definiować nazwane `bundles`. Zestaw
rozwija się w osobne, zwykłe intencje receptur na jednej stacji. Nie tworzy
nowego przedmiotu ani wspólnego wyniku. Jest to model zgodny ze statycznie
odczytanymi sześcioma zestawami referencji opisanymi w
[REFERENCE_DIRECT_CATALOG.md](../reference/REFERENCE_DIRECT_CATALOG.md).

Przykład schematu dodatkowego pola katalogu wersji 1:

```json
"bundles": [{
  "key": "test.textiles",
  "name": "Testowe tekstylia",
  "recipes": [
    {"recipe_key": "test.loom", "batches": 1},
    {"recipe_key": "test.fabric", "batches": 1}
  ]
}]
```

Każdy wpis wskazuje istniejącą recepturę. Składniki zestawu muszą należeć
do tej samej stacji i sceny; klucze są unikatowe, liczby całkowite dodatnie,
a suma nie przekracza 20. Dozwolone jest do 128 definicji zestawów.
Niepoprawny przeładunek katalogu zachowuje cały poprzedni katalog.
Dotychczasowe pliki z trzema polami nie wymagają migracji, a przeładunek
bez `bundles` usuwa poprzednie opcjonalne zestawy.

Polecenie `CRAFT` wersji 24 przyjmuje `batches` i `bundle_key`, wykluczając
jednoczesne `recipe_key`. Limit 20 obejmuje liczbę **rozwiniętych zleceń**:
dwa produkty × 10 kopii to 20, natomiast 11 kopii zostaje odrzuconych.
Całość jest sprawdzana przed przydziałem ID: świat, tożsamość i rewizja
stacji, każda receptura, wolne miejsca intencji i wspólny budżet ID.
Obserwatorzy otrzymują jeden sygnał dopiero po dodaniu wszystkich wierszy.
Odrzucenie nie dodaje części zestawu ani nie zużywa ID zadań/intencji.

Okno wyboru produktu pokazuje zestawy w trybie ręcznym, z liczbą osobnych
zleceń i podglądem receptur w tooltipie. Zbyt duży zestaw ma wyłączony
przycisk i objaśnienie limitu. Produkcja ciągła i docelowa nadal wybiera
pojedynczy produkt. Wybór zapamiętuje rewizję katalogu oraz fizyczną
stację; przeładunek katalogu, odczyt świata, przebudowa i pauza nie mogą
zatwierdzić starego wyboru.

Każda rozwinięta receptura zachowuje własne koszty, czas, stabilny klucz,
postęp, ID i możliwość anulowania. Zapis zawiera istniejące TaskIntent v2,
więc częściowo wykonany zestaw odtwarza tylko nieukończone receptury.
Nie zapisuje ani nie odtwarza polecenia zestawu, które mogłoby powielić
ukończone produkty. Historyczne polecenia i znaczenie domyślnych receptur
pozostają zgodne.

Fixture tekstyliów wykorzystuje testową stację i syntetyczne czasy
0.5/0.75 s. Łącznie płaci 13 włókien i jedną deskę za dwie liny oraz
jedną tkaninę. Nie jest pomiarem czasu ani gospodarki Castle Story.
Katalog gracza nadal wymaga potwierdzenia brakujących danych i migracji
łańcuchów przed włączeniem rzeczywistych zestawów wyposażenia.

Akceptacja celowana: **16 profili PASS, 0 FAIL**; katalog zestawów 19 kontroli,
atomowość i zgodność 24, fizyka CPU 11, fizyka GPU 12, natywne wejście 20.
Przypadki obejmują dokładną granicę 20, przepełnienie kolejki, wyczerpanie
ID, obcą stację/frakcję, odtworzenie stacji, odczyt częściowego postępu,
niezależne anulowanie i rzeczywiste przewijanie do przycisku zestawu.
Pierwszy test błędnie utożsamiał ukończenie receptury z późniejszym
transportem produktu; poprawka zachowuje sprawdzanie obu etapów. Pierwsze
kliknięcie celowało w wiersz poza przewinięciem; test używa teraz zdarzeń
rolki. Oba pierwotne niepowodzenia zachowano w archiwum.
[Wyniki](../../output/m3-bundles-acceptance.json),
[wybór zestawu](../../output/recipe-bundle-selector.png),
[produkty](../../output/recipe-bundle-products.png).

Uruchomiono dodatkowo pełną regresję CPU/GPU po tej zmianie. Jej wyniki
będą zapisane osobno, po zakończeniu wszystkich profili.
