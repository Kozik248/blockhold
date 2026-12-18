# BH-007 — zasoby, przedmioty i receptury poza wokselami

`data/economy_catalog.json` jest osobnym katalogiem pięciu rodzajów przedmiotów
i dwóch istniejących receptur. `scripts/economy/economy_catalog.gd` ładuje go jako
walidowane dane bez węzłów i zwraca niezależne kopie definicji. Klucze to
`stone`, `ore`, `wood_log`, `wood_plank`, `sword`; miecz ma kategorię equipment,
deska processed, pozostałe raw. Każda definicja zawiera nazwę, most dawnych ID,
grupę zgodnego stosu i dotychczasowy rozmiar fizyczny.

Klucze receptur to `carpentry.planks` oraz `forge.sword`. Zawierają stanowisko,
scenę, ilości wejść/wyjść i czas. Domyślne prefabrykaty Pnia Cieśli i Kuźni
otrzymują te dane podczas budowania rejestru `BlockCatalog`. Własne prefabrykaty
z innych scen zachowują dotychczasowy import receptur z eksportowanych pól;
przeszła istniejąca próba własnej stacji z wieloma składnikami i inną ilością.

Pierwsza migracja nie zmienia kosztów, proporcji, kolejności dostaw, czasu
ani geometrii. Wersja 1 pilnuje pierwotnych dwóch receptur; zmiana ich kosztów
wymaga następnej wersji i określenia migracji zapisanych zleceń. Grafika oraz
teren pozostają w prefabrykatach/wokselach. Powiązanie przez dawny integer jest
mostem zgodności, nie nowym przydziałem bajtowych ID.

## Zapis i migracja

Nowy snapshot dodaje `economy_catalog: {version: 1}` oraz zgodne klucze:

- `debris[].material_key` dla aktywnych, magazynowych i oczekujących dropów,
  zwrotów escrow i urobku czekającego na kolider;
- `workers[].carried_material_key`, także pusty klucz dla braku ładunku;
- `block_states[].material_keys` dla opłaconych składników konstrukcji;
- `warehouses[].stored_key` oraz `pending_material_keys` dla zawalenia.

Dotychczasowe `material_id`, `stored_type`, materiały konstrukcji, cargo i
bufory bajtowe pozostają identyczne. Klucz rodzaju nie zastępuje unikatowego
`resource_id` konkretnej sztuki ani `entity_id` jednostki. Dawne PoC ID ziemi 1
i złotego bloku 4 mapują się do rodzin stone/ore, ale zachowują swój integer
i dawne reguły dopasowania receptury; odczyt nie zamienia ich na 2/3.

Walidator wymaga wszystkich kluczy przy nowym nagłówku i sprawdza ich zgodność
z liczbami, grupami stosów oraz rachunkami budowli. Nieznany rodzaj, błędna
wersja, brak pola i rozbieżność odrzucają cały odczyt przed usunięciem sceny.
Starszy snapshot bez nagłówka i kluczy jest akceptowany; ponowny zapis dodaje
metadane bez wymiany ID, sztuk, budowli lub siatki. Kontener SaveManager
zachowuje wersję 1, a nagłówek to niezależna wersja katalogu.

## Zakres i walidacja

Przeniesiono pięć istniejących rodzajów, fizyczne grupy i dwa domyślne przepisy.
Katalog referencji zapisuje też ich klucze oraz hash pliku danych i loadera.
Wartości nadal są autorskimi parametrami Blockhold, nie pomiarami Castle Story.

Testy obejmują walidację definicji, kopie bez możliwości mutacji, zamrożenie
oryginalnego bilansu, niestandardowe prefabrykaty, aktywne/cargo/stos/escrow/
kolejkę/rachunki, dawny snapshot, tożsamości, automatyczne zależności oraz
prawdziwą produkcję po odczycie. Cały start z zebranych surowców przechodzi
także na GPU z nowym katalogiem, a render fizycznych stosów pozostaje poprawny.

Nie dodano nowych łańcuchów materiałów ani ogólnego modelu wyposażenia.
Nowe koszty i czasy wymagają najpierw pomiarów referencji zgodnie z planem.
Kolejne kroki M3 obejmują ilość partii, zarządzanie kolejką, pauzę/anulowanie,
produkcję ciągłą/limit, filtry magazynów i szersze definicje sprzętu.
