# Receptury automatycznej produkcji M3

Polityka ciągła lub docelowa przypina klucz receptury w DTO wersji 2.
Polecenie wersji 23 przyjmuje `recipe_key`; dawne polecenie bez klucza
zachowuje wybór już istniejącej polityki. Przy pierwszym utworzeniu wybiera
recepturę domyślną. Dawny zapis polityki v1 nadal oznacza produkt domyślny.

Pauza i wznowienie tego samego produktu zachowują zarobiony postęp. Zmiana
produktu usuwa jego pochodną partię, zwraca rzeczywiste składniki i zeruje
czas pracy, zanim nowy produkt otrzyma popyt. Błędny klucz nie zmienia
wcześniejszej polityki. Cel zapasu uwzględnia wyłącznie właściwy produkt,
w tym istniejące ręczne zamówienia i fizyczne wyniki oczekujące w puli.
Walidator zapisu odrzuca obcą recepturę oraz czas powyżej jej trwania.

Planista zależności rozpatruje wszystkie receptury ukończonych stacji.
Kandydat to para miejsca i klucza receptury. Kolejność pozostaje stabilna:
odległość, współrzędne stacji, następnie kolejność receptur w katalogu.
Nieudana próba nie zabiera części kredytów składników. Zaplanowana partia
przekazuje swój klucz do rzeczywistego zadania. Produkty innych receptur
są rozpoznawane także w transporcie i kolejce aktywacji; nie trzeba czekać
na uśpienie ciała, aby uniknąć zamówienia kolejnej kopii.

`recipe_policy_test.gd` sprawdza drugi produkt tej samej stacji, wybór
planisty, niewystarczające składniki, kopertę polecenia, pauzę i zmianę
produktu, zapis, uszkodzone DTO, odróżnienie produktów w celu zapasu,
kredyt fizycznego wyniku w puli oraz migrację v1.
`recipe_policy_physics_test.gd` i wrapper GPU wykonują pełny transport,
pracę, przerwanie ze zwrotem dziesięciu oryginalnych ID, Save/Load i ponowną
produkcję właściwego produktu. Nie zastępują transportu teleportacją.

Główna gra nadal ma pięć zasobów i dwie dotychczasowe receptury.
Testowe ilości i czasy nie deklarują zmierzonych parametrów Castle Story.
Selektor produktu wdrożono w [STATION_RECIPE_UI.md](STATION_RECIPE_UI.md).
Fizyczny test automatycznego zaspokojenia popytu budowy przez drugą
recepturę ukończono w [SECOND_RECIPE_BUILD.md](SECOND_RECIPE_BUILD.md).

Akceptacja etapu: 11 profili PASS, 0 FAIL. Nowe reguły mają 21 kontroli,
przebieg fizyczny 14 CPU i 16 GPU. Sąsiednie profile sprawdzają dotychczasową
automatyzację, pauzę zależności, fizyczny transport produkcji i diagnostykę.
Testy obejmują ten etap, nie cały katalog regresji. Zachowano początkowe
błędy typowania z naprawionych przebiegów.
[Raport](../../output/m3-recipe-policy-acceptance.json).
