# Kontakt bojowy i geometria prefabu

Walka wręcz zachowuje dotychczasowy zasięg, sąsiedztwo nawigacyjne, kadencję
i obrażenia. Odcinek między tułowiami sprawdza teraz bryły kolizji terenu
i prefabów. Otwarta brama pozwala na kontakt w przejściu; słupki i górna
belka blokują odcinek przecinający ich wnętrze.

Reguła jest wspólna dla rycerza i przeciwnika, a rycerz korzysta z niej
również przy wyborze stanowiska ataku. Geometria ma ten sam obrót i kotwicę
co budowa oraz nawigacja. Dokładny test odcinka względem AABB wykrywa
cienki słupek na granicy komórki. Nie wykonuje A* ani zapytania przestrzeni
fizyki. Odrzuca niefinitywne współrzędne przed wyliczeniem pól.

Test płaci rzeczywisty miecz do stojaka, uzbraja pracownika przez rezerwację,
prowadzi go ruchem Jolt do podejścia i wydaje rozkaz Atak po ID przeciwnika.
Obie strony wykonują cios; checkpoint zachowuje oryginalne jednostki,
wyposażenie, stan bramy i zmienione HP. Cztery obroty oraz przesunięcie
świata zachowują kontakt. Osobne odcinki przecinają słupek, belkę i krótkie
wnętrze narożnika.

76 asercji CPU / 77 GPU PASS, source_changed=false. Dotychczasowe testy walki,
rzeczywistej bramy i trwałych rozkazów przechodzą. Pierwotne błędy fixture
i nieudane próby pozostają w archiwum. Pełne klasy, pociski, pancerz,
osłony innych obiektów, amunicja i parametry referencji pozostają otwarte.

[Odbiór](../../output/m5-contact-geometry-acceptance.json) ·
[Obraz](../../output/combat-open-gate.png)
