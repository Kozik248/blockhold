# Równoległa gospodarka — scenariusz odbioru

Scenariusz używa 24 rzeczywistych cywilów Jolt na płaskim obszarze 34×34,
czterech Pni Cieśli, czterech Kuźni i 16 palet magazynowych. Cztery fizyczne
kłody dają osiem desek. Cztery magazynowane i cztery wydobywane sztuki rudy
oraz osiem desek mają dać dokładnie osiem mieczy. Automatyczna ekipa kopalni
ma cel czterech członków. Praca i transport korzystają ze zwykłego AI.

Checkpoint powstaje po faktycznie rozpoczętej pracy z częściowym czasem.
Odczyt odtwarza populację, zlecenia, materiały i politykę ekipy. Test wymaga
ukończenia produkcji, umieszczenia wszystkich mieczy w rzeczywistym magazynie,
ośmiu unikatowych nowych ID, braku pozostałych składników oraz kolejnego
poprawnego checkpointu. Nie przenosi cywilów ani nie wywołuje ręcznie pracy
po przygotowaniu sceny. Co najmniej ośmiu cywilów musi być aktywnych,
czterech w drodze i dwa warsztaty pracować równocześnie.

Pierwsza próba ujawniła blokadę dwóch aktywnych cywilów idących naprzeciw
siebie. Dotychczasowe pierwszeństwo stabilnego ID mogło zabronić obejścia
pracownikowi zajmującemu końcowy cel partnera. Ten pracownik może teraz
zaplanować obejście i zwolnić cel, zachowując swoją pracę i ładunek.
Zwykłe pierwszeństwo ID pozostaje w pozostałych spotkaniach.
Powtórzona próba ujawniła także pracownika z pierwszeństwem otoczonego
bezczynnymi cywilami. Jeśli nie ma dostępnego obejścia, szuka go drugi
uczestnik spotkania. Zapytanie A* przywraca wszystkie wyłączone punkty
i krawędź przed powrotem; nie przenosi, zatrzymuje ani rozładowuje jednostek.
`worker_traffic_goal_test` sprawdza ten wyjątek i zachowanie pierwotnej reguły.
Fizyczne testy ruchu sprawdzają odstęp, zamianę miejsc, schody, transport
oraz respektowanie Stop.

W teście użyto dotychczasowych receptur Blockhold. Są to reguły projektu,
nie nowy pomiar Castle Story. `_production_total` służące limitom produkcji
uwzględnia także przyszłe produkty z kolejki; odbiór odejmuje je i wymaga
faktycznych towarów. Pierwsze nieudane próby zachowano w logach.

Metryki podają zaobserwowaną równoległość i czas ścienny przy jawnych
`time_scale=4` i 240 krokach fizyki/s. Nie są pomiarem FPS zwykłej partii
ani dowodem zamknięcia całego M3, dużych map czy nowych łańcuchów materiałów.
Końcowy kontrolowany scenariusz ma 31 asercji PASS na CPU i GPU: osiem
mieczy, zero pozostałych składników, 12 aktywnych/ruchomych cywilów oraz
dwa jednocześnie pracujące warsztaty. GPU potrzebowało więcej niż pierwotny
90-sekundowy limit oczekiwania; końcowy limit to 180 sekund, bez usunięcia
asercji bilansu. Pierwszą próbę z siedmioma produktami i trwającym ruchem
zachowano, podobnie jak rzeczywiste blokady i późniejsze poprawki.
Wyniki poszczególnych profili znajdują się w
[CPU](../../output/parallel-economy-metrics-cpu.json),
[GPU](../../output/parallel-economy-metrics-gpu.json),
[odbiorze](../../output/m3-parallel-acceptance.json) oraz
[archiwum wszystkich prób](../../output/m3-parallel-logs.zip).
