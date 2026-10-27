# Rejestr parametrów i protokół pomiaru

[Katalog do czytania](../../output/reference-catalog.md) i [pełny JSON](../../output/reference-catalog.json)
zawierają 44 rekordy: 20 aktualnego prototypu oraz 24 wybrane nazwy/funkcje
potwierdzone w komunikatach. To pierwszy szczegółowy przyrost BH-001,
nie kompletny katalog obiektów Castle Story ani deklaracja zgodności.
Zamknięty zakres funkcjonalny pozostaje w [REFERENCE_REGISTER.md](REFERENCE_REGISTER.md).

## Znaczenie danych

`blockhold.values` to odczyt konfiguracji z aktualnego katalogu prefabów,
scen jednostek i stałych skryptów. Nie jest pomiarem czasu działania gry.
Wymiary obrysu są w komórkach; geometria kolizji prototypu w metrach.
Listy receptur zawierają trwałe bajtowe ID materiałów, z osobnym rekordem
BH-RESOURCE dla każdego z nich. Ziemia i historyczny złoty blok są jawnie
oznaczone jako zgodność dawnych demonstratorów, poza normalną gospodarką.
Statystyki Kryształu są domyślnymi ustawieniami skryptu, a jednostek odczytem
ich scen; konfiguracja konkretnej mapy może je nadpisać.

`reference.measurements` zawiera wymagane pola dla każdego rodzaju wpisu.
W tej wersji wszystkie mają `status=do_pomiaru`, `value=null`, `evidence=[]`.
Brak wartości nie oznacza zera, braku mechaniki ani zgodności z prototypem.
Walidator schematu 1 odrzuca próby wpisania niezaobserwowanych wartości,
nieznane pola, brak wymaganych pól, powtórzone ID i zerwane powiązania dowodów.
Zatwierdzone obserwacje wymagają kolejnego przyrostu schematu oraz walidatora.

`historical_facts` przechowuje informacje z komunikatów pod ich własną wersją,
datą publikacji i konkretnym nagłówkiem/punktem. Nie przenosi ich automatycznie
do pól docelowej wersji 1.1.10a. `sources` podaje adres, tytuł komunikatu i wersję;
`source_sha256` identyfikuje lokalne pliki użyte przy odczycie prototypu.
Wartości referencji nie są importowane do ustawień gry.

## Powtarzalny eksport

```powershell
godot --headless --audio-driver Dummy --path . --script res://tools/export_reference_catalog.gd
```

Eksporter odczytuje aktywny katalog, waliduje rekordy i zapisuje JSON/Markdown
w `output/`. Nie uruchamia świata ani nie zmienia kosztów/parametrów gry.
Uruchamiać jako osobny proces, nie w trwającej partii.
Aktualny silnik używany do walidacji: Godot 4.7.2.

```powershell
./tests/run_regression.ps1 -Godot godot -Test reference_catalog_test.gd -Report output/m0-reference-targeted.json
```

Test sprawdza pokrycie aktywnego katalogu, rzeczywiste receptury, geometrię,
odciski źródeł, powtarzalność, JSON round trip oraz odrzucanie nieudokumentowanych
wartości docelowych. Zapisuje również oba artefakty w profilu testowym bez
korzystania z zapisów gracza.

## Obserwacja referencji przed implementacją

Każdy przyszły dowód OBS musi zawierać wersję/build widoczny w grze,
mapę i tryb, ustawienia szybkości, datę, identyfikator obiektu i pole pomiaru,
stan początkowy/końcowy oraz ścieżki do nagrania, zdjęć lub pliku obserwacji.
Dla materiałów i kosztów zapisać nazwy oraz liczby, nie tylko ikonę.
Czas mierzyć przy normalnej szybkości, z granicami zdarzeń opisanymi w dowodzie;
odróżniać samą pracę od marszu/dostaw i czasu ściennego testu.
Wykonać trzy powtórzenia i zachować rozrzut, zamiast ukrywać różnice w jednej liczbie.

| Rodzaj | Próba pomiarowa |
|---|---|
| Blok | Obrys na siatce i cztery obroty; koszt przy budowie, podparcie, przejście pracownika; odzysk przy rozbiórce i zawaleniu. HP dopiero przy kontrolowanych obrażeniach. |
| Surowiec | Osobne źródło i liczba dropów; pojemność ładunku/stosu; przerwanie, śmierć, pełny magazyn i odczyt. |
| Receptura | Zliczyć wejścia i wyjścia jednej partii; zmierzyć pracę po dostarczeniu całości; anulować przed/po dostawie i przed końcem; sprawdzić kolejkę i tryby produkcji. |
| Klasa/wróg | Zmierzyć marsz na znanym odcinku; kontrolowane starcie, kadencję i zasięg; osobno pancerz/regenerację, LOS, amunicję i celowanie. |
| Kryształ | Koszt/czas przywołania, energia i limit populacji; utrata/przejęcie punktu i powiązanie z wynikiem. |
| System/UI | Powtarzalny gest, stan przed/po, zachowanie po anulowaniu i odczycie; dla widoczności sprawdzić granicę ujawnienia celu. |

Nie przypisano żadnego OBS ani nie wykonano obserwacji uruchomionej referencji.
Pełne zestawienie wariantów schodów, dekoracji, zasobów i receptur pozostaje
do inwentaryzacji. Rejestr już wskazuje pola i próby potrzebne do ich dopisania.
Prace nad autorską partią Sandbox/Invasion mogą korzystać z jawnie oznaczonych
parametrów Blockhold; nie należy przedstawiać ich jako zmierzonej zgodności 1.1.10a.
