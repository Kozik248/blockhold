# Wybrana receptura w zleceniu M3

Ręczne polecenie produkcji w wersji 22 może podać `recipe_key` obok liczby
partii. Walidacja stacji odrzuca nieznany klucz i recepturę innej stacji przed
utworzeniem intencji. Polecenie bez klucza nadal oznacza produkt domyślny.
Koperta przyjmuje historyczne wersje 1–21; jawny wybór wymaga wersji 22.

Nowe zadanie przypina stabilny klucz, także dla domyślnej receptury zapisanej
w katalogu. Intencja w wersji 2 utrwala ten klucz; historyczna wersja 1
odtwarza produkt domyślny. Prefaby definiujące recepturę wyłącznie lokalnymi
polami zachowują dotychczasowy zapis bez klucza. Walidator odczytu sprawdza
zgodność produktu z rodzajem zadania i czas pracy według wybranej receptury.
Obcy klucz, zły typ oraz nadmierny postęp odrzucają zapis przed wymianą świata.

Wymagania dostawy, czas pracy cywila, końcowa transakcja, prognoza produktu,
bilans materiałów i opis w kolejce odczytują tę samą recepturę. Końcowa
transakcja nie zużywa składników pustej receptury. Numery dotychczasowych
rodzajów zadań pozostają bez zmian; nie dodano osobnego AI dla tkaniny.

`station_recipe_physics_test.gd` i wariant GPU używają normalnego świata,
Jolt, rzeczywistych magazynów i cywila. Dziesięć odrębnych ID testowego
włókna opłaca jeden produkt drugiej receptury. Zapis przed i podczas pracy
zachowuje wybór, a odczyt gotowego stanu nie powiela produktu. Test obejmuje
również błędne polecenia, atomowe odrzucenie uszkodzonych intencji, właściwy
bilans oraz migrację dawnej intencji. Wariant GPU sprawdza opis drugiego
produktu w zwykłej kolejce i zapisuje `output/station-recipe-queue.png`.

Katalog gracza nadal zawiera pięć zasobów i dwie receptury. Ilości i czas
testowej receptury są syntetyczne; nie przyjęto czasu 0,75 s dla Castle Story.
Kolejny etap wdrożył jawny wybór w polityce ciągłej/docelowej i planowanie
z użyciem wszystkich receptur: [RECIPE_POLICIES.md](RECIPE_POLICIES.md).
Selektor produktu wdrożono w [STATION_RECIPE_UI.md](STATION_RECIPE_UI.md).
Fizyczny test budowy przez drugą recepturę ukończono w
[SECOND_RECIPE_BUILD.md](SECOND_RECIPE_BUILD.md). Udostępnienie nowego
łańcucha nadal wymaga zmierzonych parametrów referencji.

Akceptacja: 15 wybranych profili PASS, 0 FAIL, w tym CPU 26 kontroli oraz
GPU 28 kontroli nowej produkcji. Pozostałe profile obejmują katalog,
partie, intencje, polityki domyślne, bilans, transport zależności,
interfejs kolejki, koperty poleceń i migracje zapisów. To testy etapu,
nie pełna regresja całego projektu. Oryginalne błędy kompilacji walidatora
i asercji wielkości liter zachowano w archiwum; raport wybiera najnowszy
kompletny przebieg dla każdego profilu.
[Wyniki](../../output/m3-recipe-intent-acceptance.json).
