# Trzymaj pozycję — postawa bez pościgu

Stan okna25: Hold wdrożony w głównych592 źródłach. Kandydat2CPU+1GPU oraz główna integracja6CPU+2GPU PASS, przegląd natywnego UI zaakceptowany. [Odbiór](../../output/resume-2026-10-24-reset25-hold-position-acceptance.json).

Postawa z zakresu M2/M5 pozwala wybranym wojskowym ukończyć rozpoczęty krok, a następnie walczyć wyłącznie w obecnym zasięgu. Nie wybiera dojścia do przeciwnika. Rycerz/halabardnik korzysta ze wspólnych reguł kontaktu; opcjonalny łucznik strzela dostarczoną fizyczną amunicją wyłącznie w prawidłowym zasięgu i widoczności. Po utracie celu pozostaje na miejscu. Przełącznik „Nowe cele” zachowuje dotychczasowe znaczenie. Stop pozostaje rozkazem oczekiwania bez walki, a Broń punktu nadal pozwala przechwytywać w obrębie dotychczasowej strefy.

Polecenie HOLD_POSITION42 w wersji27 ma listę własnych wojskowych, pusty payload, zero celu/rewizji i brak punktu do wskazania. Starsze wersje poleceń nie przyjmują nowego opcode. Trwały zamiar HOLD6 ma ten sam czteropolowy kształt co wcześniejsze rozkazy; wcześniejsze zapisy pozostają obsługiwane. Odczyt odrzuca Hold przypisany cywilowi. Postawa nie zmienia HP, obrażeń, zasięgów, kosztów, czasu ani katalogu produkcyjnego. Jest autorskim sterowaniem Blockhold; nie stanowi pomiaru nazwy lub dokładnego zachowania Castle Story.

Wspólny panel ma dwie linie po trzy działania. Trzymaj pozycję jest wyłączone bez wojskowych; kliknięcie na mieszanej selekcji wybiera odpowiednie role przez normalną granicę poleceń. Bezpośrednio przesłana grupa z cywilem lub obcym właścicielem jest odrzucana przed zmianą innych jednostek.

Pierwsza próba przed implementacją wykazała brak polecenia (7 kontroli,1 oczekiwany błąd). Pierwszy kandydat zaliczył24 fizyczne kontrole, a rozszerzony592 ma25 kontroli kontaktu/ruchu/Load oraz19 kontroli faktycznej strzały i pustego zestawu po Load. Osobny czerwony test wykrył maskowanie nowej postawy przez ogólną nazwę Obrona w inspektorze; poprawiona etykieta ma własną kontrolę. NativeGPU weryfikuje rzeczywiste kliknięcia oraz widoczność w czterech skalach. Dwie wcześniejsze porażki helpera kliknięć pozostają zachowane; brak sygnału przy poprawnej geometrii skierował dalszą próbę na sprawdzony wzorzec zdarzeń lokalnych viewportu.

Pełna zamrożona395 dla579 zakończyła285CPU+110GPU PASS, bez zmiany źródeł. Główna588 ma osobną biegnącą404 (290CPU+114GPU) oraz trzy długie próby naturalnych gospodarek. Ich wyników nie przypisuje się kandydatowi592. Nowa postawa sama nie jest dowodem balansu lub naturalnego zwycięstwa; cały plan pozostaje otwarty.

Końcowy natywny test ma42 kontrole, faktyczne skale0.75/1/1.25/1.5, po jednym rzeczywistym sygnale przycisku i odświeżony inspektor. CPU obejmuje25 kontroli miecza i19 kontroli łuku/amunicji. Powiązana wcześniejsza gałąź591 zaliczyła14CPU i4 inne UI; jej nieudany pierwotny helper Hold pozostaje jawnie zachowany i nie jest przypisywany do pełnej macierzy592.
