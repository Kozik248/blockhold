# Licznik oczekiwania referencji

Osiem sprawdzonych metod metadanych wiąże WaitForTicks z właściwym przeciążeniem Waiter.Make, pulowanym węzłem i wykonaniem. Żądana całkowita wartość przechodzi bez konwersji na sekundy; Init kopiuje ją do licznika. IsDelayed porównuje starą wartość z zerem i dopiero odejmuje jeden. Dla izolowanego zainicjalizowanego nieujemnego opóźnienia pierwsze false przypada na sprawdzenie delay+1. Tick w tym przypadku ustawia numeryczny stan2, bez zgadywania nazwy enum.

To analiza statyczna, nie pomiar klatek ani sekund. Harmonogram Run/Init/Tick, ponowne użycie puli i częstotliwość wywołań pozostają niezweryfikowane. Nie zmieniono tempa ani balansu gry. Czytnik nie uruchamia kodu ani delegatów referencji.

[Raport metod](../../output/m0-installed-behavior-waiter.json), [regresja czytników](../../output/m0-behavior-waiter-tests.json), [indeks dowodów](../../output/reference-evidence-index.md).
