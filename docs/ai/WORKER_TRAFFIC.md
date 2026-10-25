# Odstępy i lokalne omijanie pracowników

Pracownik przed rozpoczęciem kolejnego odcinka sprawdza żywych współpracowników.
Aktualna komórka i koniec rozpoczętego kroku są zajęte aż do jego ukończenia.
Podążający cywil czeka na odstęp, zamiast wchodzić w poprzednika. Fizyczne
warstwy kapsuł pozostają bez wzajemnej kolizji; odstępy wynikają z kooperacji
motoru, nie z odpychania postaci przez Jolt. Przeciwnicy nadal używają własnych
reguł ruchu; to przyrost ruchu pracowników, nie pełny system tłumu bojowego.

W razie blokady motor szuka obejścia, zachowując cel. Dla przeciwległych
pracowników na sąsiednich polach pierwszeństwo próby obejścia rozstrzyga ID.
Bezczynny autonomiczny cywil może ustąpić na podparte pole, jeśli potrzebne
jest zajęcie jego miejsca albo nie ma obejścia. Osoba z rozkazem Stop,
przydziałem do flagi lub aktywną pracą nie zostaje samowolnie przesunięta.
Gdy teren nie pozwala się minąć, pracownik czeka z wyjaśnieniem.

Obejście tymczasowo wyłącza zajęte punkty i pierwszą zablokowaną krawędź
AStar na głównym wątku, bez yield i callbacków; przed zwrotem ścieżki odtwarza
każdy punkt i krawędź. Teren, kolidery i rezerwacje materiałów pozostają
niezmienione. Nie zapisuje nowych trwałych roszczeń do komórek. Po Save/Load
odstępy wynikają z odtworzonych pozycji, rozpoczętych kroków i intencji.

Miejsca pracy, dostaw do palet, uzbrojenia oraz rytuału pomijają zajęte
stanowiska i cele innych pracowników. Oczekiwanie na współpracownika nie jest
awarią fizycznego ruchu, więc watchdog nie przerywa wówczas transportu.
Zwykłe utknięcie na koliderze nadal podlega wcześniejszemu zabezpieczeniu.

Przydział grup uwzględnia długość dojścia i kierunek marszu: pierwsi dochodzący
zajmują dalsze miejsca w korytarzu. Dzięki temu osoba kończąca ruch nie zamyka
przejścia do celu kolejnego członka. Przy równym dojściu decyduje ID; kolejność
listy wybranych osób nie zmienia wyniku.

Próby rzeczywistej fizyki obejmują zamianę miejsc dwóch idących naprzeciw,
zapis w oczekiwaniu, ustąpienie cywila, blokujący Stop, trzy osoby w bramie,
korytarz szerokości jednego pola i schody z odczytem podczas wspinania.
Odległości kapsuł są próbkowane w ruchu, także na GPU. Autonomiczny kurier
wybiera dostęp palety przy zatrzymanym koledze i dostarcza ten sam ID rudy.
Regresje sprawdzają cały start od surowców do obrony, częściową produkcję,
filtry, płatny obieg wyposażenia oraz prawdziwe wejście RTS.

Nie przeprowadzono benchmarku 50 pracowników/100 przeciwników ani wszystkich
układów ciasnych przejść. Obejścia pozostają synchronicznymi zapytaniami AStar.
Korytarz bez fizycznego miejsca na mijanie może wymagać zmiany rozkazu albo
poszerzenia terenu; motor pokazuje oczekiwanie zamiast nakładać postacie.
