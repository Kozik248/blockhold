# Paleta zajęta przez jednostkę

Transport nie odkłada materiału pod stojącą lub przechodzącą jednostką.
Po krótkim oczekiwaniu na zakończenie przejścia przewoźnik szuka innej
zgodnej, osiągalnej i fizycznie wolnej palety. Sprawdzenie jest rozłożone
przez istniejący harmonogram cięższych zapytań AI.

Brak alternatywy zachowuje wybrany magazyn i jeden niesiony materiał z
pierwotnym ID. Pracownik nie tworzy kolejnych dropów i nie nadpisuje Stop.
Zmiana filtra albo udostępnienie innej palety pozwala automatycznie
kontynuować dostawę. Zapis zachowuje ładunek i intencję; chwilowe oczekiwanie
jest ponownie wyliczane po wczytaniu.

Panel jednostki opisuje fizycznie zajętą paletę i możliwość udostępnienia
innej. Diagnoza czyta obserwację pracy bez szukania drogi ani zmiany zadania.
Po rozpoczęciu dalszego marszu lub dostawie stary komunikat znika.

Test wykonuje dwie rzeczywiste dostawy Jolt. Druga ma tylko jedną zgodną
paletę zajętą przez Stop; sprawdza postój, zapis, odczyt i zmianę filtra.
Oba oryginalne ID trafiają do magazynu bez duplikacji. Podłoga demonstratora
jest wyłączona, a odstęp kapsuł kontrolowany. Odbiór: 19 CPU / 22 GPU
asercje PASS; obraz panelu przy 720p obejrzano.

Poprawka usunęła także zator kończący równoległą gospodarkę na sześciu
mieczach. Czterech cieśli, cztery kuźnie, ekipa wydobycia i 24 pracowników
ukończyli wszystkie osiem produktów po checkpointcie: 31 asercji PASS.
Scenariusz jest dowodem współbieżnej logistyki, nie benchmarkiem FPS mapy.

[Raport](../../output/m3-occupied-delivery-acceptance.json) · [Obraz](../../output/occupied-delivery.png)
