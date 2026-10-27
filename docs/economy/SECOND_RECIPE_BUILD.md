# Automatyczna budowa przez drugą recepturę M3

Test rozpoczyna się od dziesięciu rzeczywistych ID włókna w magazynach.
Zwykłe polecenie blueprintu tworzy popyt na tkaninę. Stacja ma również
domyślną recepturę liny, ale planista wybiera tkaninę, przypina klucz do
pochodnej partii i nie wymaga ręcznego zamówienia produkcji ani nowej
gałęzi WorkerAI. Cywil dostarcza wszystkie dziesięć oryginalnych składników.

Odczyt podczas pracy rekonstruuje automatyczny popyt z pierwotnego
blueprintu. Wynik czeka następnie w puli gruzu z jednym własnym ID. Kolejny
zapis i odczyt zachowują to ID. Bilans rozpoznaje fizyczny produkt oczekujący
na aktywację, a wielokrotne odpytanie planisty nie zamawia następnej kopii.
Po aktywacji cywil opłaca oryginalną konstrukcję dokładnie jednym produktem.
Gotowy stan nie zawiera włókien, luźnej tkaniny, liny ani ukrytego ładunku.
Odczyt ukończonej budowy nie odnawia zakończonego popytu.

Początkowy test blokował pulę zbyt wcześnie: po odczycie tylko osiem z
dziesięciu zwróconych składników mogło od razu otrzymać ciało. Dwa pozostawały
w kolejce, więc nie mogły zostać dostarczone. Poprawiony fixture czeka na
aktywację wejść, zanim blokuje dopiero wynik produkcji. Nie podniesiono
budżetu puli i nie wymuszono wyniku w kodzie gry. Pierwotny błąd zachowano.

Testy `second_recipe_build_physics_test.gd` i wrapper GPU wykorzystują
Jolt, zwykłe polecenia, realne magazyny, cywila, zapis i kolejkę aktywacji.
Prefab odbiorcy oraz receptura tkaniny są syntetycznymi fixture; nie dodano
ich do menu ani katalogu gracza. Nie deklarują pomiaru czasu Castle Story.
Zakończenie tego przebiegu potwierdza infrastrukturę drugiej receptury,
nie pełne ukończenie M3 ani pomiar wszystkich łańcuchów referencji.

Akceptacja: 2 profile PASS, 0 FAIL; po 22 kontrole CPU i GPU.
[Raport](../../output/m3-second-recipe-build-acceptance.json).
