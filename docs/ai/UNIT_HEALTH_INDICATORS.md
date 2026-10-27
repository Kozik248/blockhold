# Zdrowie przy modelu jednostki

Pasek pokazuje rzeczywiste bieżące/maksymalne HP zaznaczonego pracownika
oraz przez4 autorskie sekundy po dodatnich obrażeniach pracownika/wroga.
Nie ujawnia martwych jednostek lub tych ukrytych przez geometrię; jest
billboardem podlegającym depth-test, bez kolizji, AI, ID i stanu w zapisie.
Pauza zatrzymuje timer, Load odtwarza HP bez dawnego transientu. Istniejący
health_changed aktualizuje też odczyt i zmianę maksimum. Pasek nie buja się
wraz z ciałem i nie tworzy efektów obrażeń przy samym ustawieniu HP.

Pierwszy Sprite3D wymagał128 dodatkowych draw call dla128 pasków. Po
pomiarze użyto współdzielonego QuadMesh i niezmiennych materiałów/tekstur
według kolumny wypełnienia i palety. Cache ma skończone maksimum122 pozycji;
zmiana zdrowia jednego aktora nie modyfikuje tekstury sąsiadów. Niezmienione
HP nie tworzy ani nie podmienia zasobów w każdym ticku.

Kontrolowane GPU A/B128 identycznych pasków:130 draw call przy ukrytych,
131 przy widocznych, zamiast258 w pierwszym Sprite3D. Wspólna tekstura
64×8 ma2KiB surowego payloadu pikseli zamiast256KiB dla128 osobnych.
Nie jest to VRAM ani pełna klatka gry; wynik wyklucza AI/Jolt/nawigację,
a pomiary GPU/CPU mają własny szum i osobne mediany w JSON. Granicę cache
sprawdzono na ponad2000 próbkach HP; scenariusz zmiennych wartości może
potrzebować więcej materiałów niż jeden kontrolowany wspólny stan.

Pierwszy izolowany test wykrył nieaktualne HP po Load; podłączono istniejący
sygnał health_changed. Raporty i pierwotne logi zachowano. Akceptacja głównego projektu obejmuje21 profili CPU/GPU PASS,0 FAIL,
source_changed=false. Nowe profile:22 kontrole CPU /23 GPU. Obejmuje też
historię zapisu, fizyczne ID wyposażenia, rozkazy i42 składniki produkcji.
[Wyniki](../../output/m8-health-equipping-main-acceptance.json),
[pomiar aktualnego źródła](../../output/health-indicator-render-metrics.json),
[obraz GPU](../../output/unit-health-indicators.png).

Końcowy pomiar głównego projektu: CPU render0.500/0.519ms dla ukrytych
oraz0.537/0.553ms dla widocznych; GPU0.921/0.804 oraz0.812/0.805ms.
Kolejność ABBA,30 klatek rozgrzewki i120 próbek na przypadek. Porównanie
liczby draw calls jest stabilne; pomiary GPU różnią się między przypadkami,
więc nie wyprowadzono twierdzenia o przyspieszeniu GPU całej gry.
