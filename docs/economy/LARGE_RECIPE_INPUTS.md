# Receptury z większą liczbą fizycznych składników

Zweryfikowany katalog referencji zawiera receptury wymagające 42 sztuk
wejścia. Dotychczasowy limit 16 w EconomyCatalog uniemożliwiał opisanie
ich nawet po zbudowaniu infrastruktury zasobów i wielu produktów stacji.
Zwiększono do 64 granicę ilości jednego składnika i sumy wejść receptury.
Pozostaje maksymalnie 16 rodzajów wejścia, jeden rodzaj wyniku oraz do
16 sztuk wyniku. To granica techniczna, a nie parametr referencyjny.

Dwie historyczne receptury i ich zapisy zachowują znaczenie. Zwiększenie
limitu nie włącza nowych materiałów lub niezmierzonych czasów w głównej
gospodarce. Lokalne koszty prefabów i reguły kosztów budowy są bez zmian.

Nowy test używa jawnie syntetycznej receptury: 40 włókien fixture, jedna
deska i jedna ruda dają jeden produkt fixture. Jej 0.75 s nie jest pomiarem
Castle Story. Cywil w prawdziwej fizyce dostarcza ponad 16 składników.
Zapis po co najmniej 17 dostawach zawiera wszystkie 42 oryginalne ID
pojedynczo. Normalny odczyt rekonstruuje zamówienie, a cywil kończy i
magazynuje jeden właściwy produkt. Nie pozostają kopie, ukryty ładunek
ani rezerwacje. Końcowy zapas ponownie przechodzi Save/Load.

Granice 64/65, suma 66, nadal zabroniony wynik 17 i atomowa odmowa
przeładowania błędnego katalogu są sprawdzone osobno. Akceptacja: 10 profili
PASS, 0 FAIL; nowe testy mają 18 kontroli CPU i 19 GPU. Regresja obejmuje
historyczny katalog, reguły, rozszerzenia zasobów, receptury stacji,
polityki, intencje i zapis. Obraz kolejki po częściowej dostawie obejrzano.

Przed tą zmianą zakończono pełne 191 zestawów CPU oraz 54 GPU: 245 PASS,
0 FAIL i source_changed=false w obu przebiegach. Nie uruchamiano ponownie
dwóch osobnych długich benchmarków. Nowy katalog regresji liczy 249
zestawów (192 CPU, 55 GPU, 2 długie); ostatnie zwiększenie granicy ma
odbiór celowany, a nie nową pełną regresję wszystkich 249.

[Wyniki etapu](../../output/m3-large-inputs-acceptance.json),
[pełna regresja poprzedzająca zmianę](../../output/resume-2026-10-15-reset2-acceptance.json),
[kolejka GPU](../../output/large-recipe-inputs.png),
[zweryfikowane receptury referencji](../reference/REFERENCE_DIRECT_CATALOG.md).
