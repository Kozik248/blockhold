# M7: powtarzane zapytania do odciętych celów

Wdrożono 15.10.2026. Zwykły find_path przechowuje wyłącznie brak drogi
między istniejącymi punktami w stabilnym grafie. Klucz obejmuje uporządkowaną
parę punktów, a cache ma limit 256 rekordów. FIFO usuwa najstarszy wpis;
następne zapytanie oblicza go ponownie. Nie przechowuje pełnych tras ani
wyników tymczasowego omijania innych jednostek.

Każda opublikowana zmiana graph_revision unieważnia wpisy przed ponownym
użyciem. Cold rebuild czyści cache, a częściowy graf w ogóle nie publikuje
wyników. Zmiana terenu, schodów, bramy, zajętości magazynu czy drzew nadal
korzysta z istniejących transakcji. Cache nie rozstrzyga bezpieczeństwa
aktualnego kroku ani fizycznej kolizji i nie zmienia kolejki rozkazów.

Pomiar CPU: dwie odcięte powierzchnie mają 3088 punktów. 64 zapytania jednej
pary trwały 17,545 ms przed i 0,640 ms po zmianie. Liczniki rzeczywistych
wywołań A* potwierdziły jeden search i 63 trafienia cache. To syntetyczny
pomiar konkretnego układu, nie FPS pełnej partii ani obietnica stałego czasu.

Test sprawdza wykonanie rzeczywistego search, zmianę odciętego celu w osiągalny
po ukończeniu mostu, barierę częściowego grafu, zajęcie i opróżnienie jedynej
płyty magazynu, rozdzielenie tymczasowego traffic avoidance, nową przerwę,
przepełnienie przez 320 par i poprawne obliczenie wyrzuconego wpisu, a także
cold rebuild. Native testy potwierdzają wznowienie grup i flag oraz powrót
z mijanki. GPU obejmuje pomost, mijankę i rzeczywisty kontakt rycerza przez
cztery obroty otwartej bramy.

[Oryginalne metryki](../../output/m7-unreachable-baseline-metrics.json),
[aktualne metryki](../../output/unreachable-path-metrics.json),
[odbiór](../../output/m7-unreachable-acceptance.json).

Pozostają otwarte budżetowanie wszystkich różnych żądań A*, duże armie,
konfigurowalne mapy i pełne M7. Ta zmiana eliminuje powtarzane stabilne
niepowodzenia; każdy nowy cel nadal wymaga zwykłego wyszukiwania.