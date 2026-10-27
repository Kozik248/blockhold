# Laboratorium i dwa opłacone produkty

Laboratorium jest dostępne w Funkcjonalne / Rzemiosło. Autorska budowla1m³ kosztuje cztery kamienie i jedną fizyczną sztabkę szkła. Oryginalny model pokazuje stół i dwa naczynia; nie skopiowano modeli gry referencyjnej. Nazwany katalog receptur jest jedynym źródłem dużego przepisu, bez sprzecznego duplikatu w starszych polach prefabu ograniczonych do16 wejść.

| Produkt | Składniki | Jednostki pracy |
|---|---|---|
| Plecak alchemika |2tkaniny+3szkła+30pomarańczowych kryształów|21|
| Czepek alchemika |1tkanina|10|

Proporcje i work21/10 potwierdzono statycznym odczytem lokalnej biblioteki: `AlchemistPouch` daje `Backpack`, a `AlchemistHat` daje `Bonnet`. Zestaw uruchamia dwa zwykłe zadania. Czas kontaktu pracy, geometria, koszt stacji i liczność złóż są autorskie; nie przedstawia się ich jako pomiaru runtime Castle Story. Plecak i czepek nie przyznają klasy, ataku, bomb ani efektów wybuchowych.

Pomarańczowy kryształ225 ma własną grupę i tożsamość. Nie zastępuje dotychczasowego paliwa214 i nie zamienia zapisanych zasobów w inny przedmiot. Nowy świat dodaje do96 wspartych, rozdzielonych złóż na dostępnym terenie. Planowanie nie zużywa RNG dotychczasowych drzew, włókien i paliwa ani nie zmienia ich pozycji. Zapis i odczyt zachowują zużyte złoża; starsza mapa pozostaje bez nowych złóż. Dodatkowy sondaż16 jawnych seedów potwierdza ilości wystarczające na3tkaniny,4szkła i30pomarańczowych kryształów potrzebnych jednej stacji i zestawowi. To kontrola ilości, nie rzeczywistych tras wydobycia ani wszystkich seedów i pełnej gospodarki M7.

Native zaczyna z11 rzeczywistymi, jawnymi składnikami fixture:4kamieniami,4szkłami i3tkaninami. Nie deklaruje surowego łańcucha ich produkcji. Czterech cywilów opłaca budowę, wydobywa i magazynuje30 naturalnych kryształów, następnie dostarcza36 składników dwóch receptur. Checkpoint obejmuje ponad16 dostarczonych składników w jeszcze nieukończonej35-składnikowej partii. Po Load przejściowy licznik dostaw wraca do0 zgodnie z dotychczasowym kontraktem: escrow staje się fizycznym zwrotem z tymi samymi ID. Sprawdzono dokładnie jedno wystąpienie każdego z36 oryginalnych ID, ich rzeczywiste zebranie, częściowe jednostki pracy, oba nowe produkty i ostateczne zużycie wszystkich wejść. Rozbiórka zwraca dokładnie cztery kamienie i jedno szkło. GUI sprawdza rzeczywiste wybieranie zestawu przy czterech skalach.

Test asynchronicznej generacji zachowuje dokładną równość dawnego terenu i kotwic po odjęciu obu jawnie dodanych rodzajów złóż. Każde złoże musi zastępować AIR i mieć wsparcie DIRT; zwykły nowy świat musi zawierać co najmniej30 pomarańczowych kryształów. Zachowano wcześniejszy nieudany raport testu odejmującego tylko paliwo. Nie zmieniano generatora w celu dopasowania do tego fixture.

Zachowano początkowe błędy prefabu, niepoprawne powielenie dużego przepisu w starych polach, niedopasowanie wysokości0.99/1m oraz błędne oczekiwanie zachowania przejściowego licznika escrow. Model poprawiono do1m bez zmiany asercji geometrii; test escrow sprawdza rzeczywistą tożsamość, a nie nieistniejący kontrakt licznika. Produkcji nie zmieniano pod ten ostatni test.

Odbiór:24CPU+6GPU na wspólnych530 źródłach, następnie8CPU+3GPU głównej integracji i świeży eksport92. Zawiera odziedziczoną optymalizację kosztu tras. Pełnej macierzy356 ani dwóch długich benchmarków nie ponawiano. M3/M5 i cały plan pozostają otwarte.

[Odbiór](../../output/resume-2026-10-21-reset16-laboratory-acceptance.json).
