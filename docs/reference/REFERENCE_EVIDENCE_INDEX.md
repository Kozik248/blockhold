# Spójny indeks dowodów M0

W przykładach PowerShell zmienna `CASTLE_STORY_DIR` wskazuje lokalny katalog instalacji gry referencyjnej.

[Indeks](../../output/reference-evidence-index.md) / [JSON](../../output/reference-evidence-index.json)
łączy14 raportów: receptury, pracę/rośliny, zestawy, tryby, postacie, sprzęt,
statystyki, zegar ataku, predykaty pocisków, budowle i damage/regen.
Sprawdzono aktualne hashe67 odrębnych plików z nazwanej instalacji.
Wszystkie raporty wskazują jedną bibliotekę Assembly-CSharp-firstpass.dll
z hashem6f11399f7350ccbca05efca7f47ccb3f041b7dac36ae5b1bb2f1ab5b457a9f31.

Indeks nie uzupełnia pól obserwacji runtime ani balansu gry. Wersja gry
pozostaje niepotwierdzona; fingerprint identyfikuje odczytany stan. Liczby
w różnych dziedzinach nie sumują się do liczby unikalnych przedmiotów.
Raporty zachowują surowe wartości, ograniczenia i lokalizatory.

Narzędzie odrzuca sprzeczne hashe tego samego źródła, zmienioną instalację,
ścieżki spoza wskazanego katalogu, niezgodny schemat/pochodzenie, duplikaty
JSON/tożsamości i brak jawnego runtime_observed=false. Źródła są czytane
raz na odrębną ścieżkę. Nie czyta statystyk konta ani zapisów użytkownika.

Indeksowanie ujawniło37 prefabów budowli pod35 uchwytami, m.in.
PylonGround/PylonWard ze wspólnym fy_PylonWard i różnymi _maxHP120/60.
Zachowano warianty z nazwą oraz pathID. Sam uchwyt nie rozstrzyga,
który wariant jest tworzony w runtime. Nie wybrano dowolnego wariantu.

Uruchomienie: Python `tools/build_reference_evidence_index.py --installation
"$env:CASTLE_STORY_DIR"`. Indeks JSON/Markdown jest
zapisywany po pełnym sprawdzeniu źródeł. Testy izolowane tworzą własne pliki
wewnątrz .godot; obejmują drift, konflikt, ścieżki i fałszywe statusy runtime.
Cały komplet czytników/indeksu:150 testów PASS,24 hashe źródeł w
`output/m0-evidence-index-tests.json`. Wcześniejsze133/117/103/89 pozostają
historycznymi punktami kontrolnymi.

Reset5 update: blueprint receiver capacities form a twelfth report, with 35 named component containers. The index still verifies 64 distinct installed files. Current reader/index acceptance is 170 tests with 26 fingerprints in `output/m0-blueprint-reader-tests.json`; the older 150-test artifact remains historical. Capacity does not prove consumed building resources, duration or footprint.

Reset6 update: a thirteenth report checks five blueprint lifecycle methods and explicit no-argument IsFull overload. All 64 installed files still match; physical costs and runtime duration remain unknown. Reader/index acceptance:180 tests PASS and28 source fingerprints in `output/m0-blueprint-lifecycle-tests.json`.

Dated installation snapshot: Steam app227860, installed build3418235 (`output/m0-installed-steam-build.json`). This is a Steam build identifier, not confirmation of semantic game version1.1.10a. The mutable appmanifest is not added to the immutable source index; no account fields or saves are exported.

Current reset6 index:14 reports, 67 distinct installed sources verified,200 reader/index tests PASS and30 source fingerprints in `output/m0-resource-descriptor-tests.json`. The previous13-report index and pre-integration200-test report are retained under named snapshots. The mutable Steam build snapshot remains separate.

01.11.2026 Okno44:48raportów84źródła,898PythonPASS. release-identity ma10 typowanych przepływów i wybrany komponent→TextAsset. Literalna rodzina1.1.10a oraz pełne1.1.10a.98ca są osobnym dowodem statycznym; index/runtime pozostają unobserved. output/reset44-python-release-identity-result.json.
