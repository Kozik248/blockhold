# Wiele receptur jednej stacji — katalog M3

Katalog gospodarki dopuszcza kilka unikatowych kluczy receptur dla tego samego
ID stacji i tej samej sceny. Sprzeczne ścieżki scen przy jednym ID są błędem
całego przeładowania; poprzedni kompletny katalog pozostaje aktywny.

`Economy.recipes_for_station` zwraca niezależne kopie w kolejności katalogu.
Pierwsza receptura zachowuje znaczenie domyślnej receptury dla starszych
wywołań. Prefab przechowuje wszystkie powiązane definicje, a
`BlockCatalog.craft_recipe_keys` udostępnia klucze. Metody składników,
produktu, liczności, czasu i tekstu przyjmują opcjonalny klucz receptury.
Nieznany klucz lub klucz innej stacji zwraca pustą recepturę, nigdy produkt
domyślny. Nie dodano zasobów ani receptur do katalogu gracza.

Test `station_recipe_catalog_test.gd` sprawdza dwie receptury na rzeczywistym
prefabie testowego warsztatu, rozwinięcie dziesięciu składników, poprawny
produkt, czas i opis, izolację kopii, atomowe odrzucenie sprzecznej sceny
oraz zgodność starego API. Jego 19 kontroli przechodzi. Czas 0,75 s i produkt
testowej tkaniny są wyłącznie danymi syntetycznymi; nie przeliczają `Work=10`
z Castle Story na sekundy.

To warstwa katalogu. Kolejny etap wdrożył wybór w ręcznym poleceniu,
przypięcie klucza do intencji, walidację zapisu, dostarczanie składników,
zakończenie pracy i bilans właściwego produktu; opisuje go
[RECIPE_INTENTS.md](RECIPE_INTENTS.md). Polityki i planowanie wszystkich
receptur wdrożono w [RECIPE_POLICIES.md](RECIPE_POLICIES.md).
Selektor produktu wdrożono w [STATION_RECIPE_UI.md](STATION_RECIPE_UI.md).
