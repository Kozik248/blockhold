# Odczyt receptur z zainstalowanej referencji

W przykładach PowerShell zmienna `CASTLE_STORY_DIR` wskazuje lokalny katalog instalacji gry referencyjnej.

15.10.2026. Użytkownik wskazał instalację i pokazał w Steam domyślną publiczną
gałąź z datą 21.12.2018. Oficjalny komunikat z tej daty to Hotfix 1.1.10a.
To identyfikacja wydania przez gałąź i datę, a nie odczyt numeru patcha z
działającego menu. Aktualne exe i assembly mają zapisane SHA-256. Plik version,
wersja silnika 5.6.5f1 i Unity PlayerSettings.bundleVersion=1.0 nie są numerem
patcha Castle Story. Lokalny napis Rope Coil zgadza się ze zmianą nazwy
w aktualizacji 1.1.10.

Gra uruchomiła się. Computer Use nie uzyskał obrazu: FrameArrived timed out
i window capture timed out. Po informacji o pełnym ekranie wysłano Alt+Enter,
ale kolejny capture również się nie powiódł; zmiany trybu nie potwierdzono
obrazem. Nie wykonywano kliknięć w nieobserwowanym interfejsie. Nie nadpisano
zapisu gracza. Pliki gry pozostały bez zmian.

Dodano tools/read_reference_recipes.py. Czyta metadane i stały konstruktor
CookBook w Assembly-CSharp-firstpass.dll, nie ładuje assembly do runtime.
Ograniczony decoder odrzuca nieznane instrukcje, warunki, brak wymaganych
wartości i nieprawidłowe składniki zamiast zgadywać. Wyjście zawiera wyłącznie
dane liczbowe, semantyczne nazwy, hash źródła, RVA i zakresy IL, bez metod
gry, tekstur, modeli czy innych kopiowanych zasobów.

Potwierdzone domyślne dane aktualnej instalacji:

| Receptura | Wejście | Wyjście | Work | Heat |
|---|---|---|---:|---:|
| RopeBallot (Rope Coil) | 10 Plant | 1 Rope | 10 | 0 |
| FabricPile | 10 Plant | 1 Fabric | 10 | 0 |

Plant jest semantycznym zasobem z Lua. Lokalizacja opisuje go jako włókno
roślinne do produkcji lin i tkaniny. Ilość 10 pochodzi z RecipeMaker.With,
a wyjście 1 z QteCreated. Work jest jednostką pracy; czas sekundowy pozostaje
null. Nie przyjęto Work=seconds. Obie receptury mają DropOnCompletion=false.
To statyczne domyślne receptury tego hasha, nie pomiar obsługi w UI ani
działania ewentualnych runtime overrides.

Instalacja zależności do ignorowanego katalogu analizy:

    python -m pip install --target .godot/reference-tools -r tools/reference_requirements.txt

Powtarzalny odczyt:

    python tools/read_reference_recipes.py --installation "$env:CASTLE_STORY_DIR" --output output/m0-installed-recipe-defaults.json

Test decoderów bez posiadania gry:

    python -m unittest discover -s tests -p test_reference_recipe_reader.py -v

Sześć testów PASS obejmuje ilości wejścia/wyjścia, zachowanie jednostek,
odrzucenie brakujących wartości, instrukcji warunkowych, zerowych ilości,
obcego symbolu i nieopublikowanego buildera. Actual installed reader zakończył
się poprawnie i zarejestrował dwie receptury. Nie dodano nowych zasobów do
głównej gospodarki tylko na podstawie tego przyrostu. Wiele receptur i trwałe wskazanie produktu zostały następnie wdrożone: [receptury](../economy/RECIPE_INTENTS.md), [polityki](../economy/RECIPE_POLICIES.md), [interfejs](../economy/STATION_RECIPE_UI.md) i [fizyczny odbiór budowy](../economy/SECOND_RECIPE_BUILD.md). Nadal brak pomiaru czasu oraz potwierdzonego źródła Plant w rozgrywce.

[Dowód instalacji](../../output/m0-installed-reference-evidence.json),
[odczyt danych](../../output/m0-installed-recipe-defaults.json),
[testy](../../output/m0-reference-reader-tests.json),
[oficjalne komunikaty](https://steamcommunity.com/app/227860/allnews/).

Dalszy odczyt potwierdził statyczne źródło RawFiber po 2 sztuki i odejmowanie jednej jednostki pracy na inwokację: [dowód i ograniczenia](REFERENCE_HARVEST_WORK.md). Czas nadal nie jest zmierzony.
