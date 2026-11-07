# Lokalny eksport Windows x86_64

## Aktualny odebrany pakiet728 — 02.11.2026

[EXE](../../output/builds/windows/reset44-windows728-minimap-initial-v1/game/Blockhold.exe), [ZIP](../../output/builds/windows/reset44-windows728-minimap-initial-v1/reset44-windows728-minimap-initial-v1.zip), [odbiór](../../output/reset44-windows728-release-acceptance.json).538CPU576GPU390 wpisów PCK,12 klatek zwykłego startu i37 obrazów treści:16 obejrzanych bezpośrednio,21 identycznych z odebranym726. Źródła728, UID677, pełny niezmieniony harness722, logi, noty/audio, SHA/CRC archiwów i rzeczywiste wiersze PNG sprawdzono niezależnie.

Pakiet zawiera ustępowanie cywila724, publikację ludności po Load726 i początkowy odczyt minimapy728. Wczesne porcje minimapy mają osobny odbiór natywny5CPU3GPU; nie dodawano nowej asercji minimapy do skompilowanego harnessu. Klatka zwykłego startu różniła się od722: pierwotne porównanie poprawnie ją odrzuciło, zachowano weryfikator i obejrzano rzeczywisty nowy obraz. Nie przypisuje się jej identyczności. Pełne726513 i728515 zakończyły się PASS i niezależną weryfikacją dokładnych inwentarzy, źródeł/UID, raportów/logów, obrazów oraz ZIP. [Weryfikacja728](../../output/reset45-frozen728-full-verification.json). Późniejsza optymalizacja729 ma osobny odbiór10CPU2GPU. Brak publikacji, drugiego komputera i ukończenia całego planu.


## Historyczny pakiet724 — 01.11.2026

[EXE](../../output/builds/windows/reset43-windows724-idle-return-v1/game/Blockhold.exe), [ZIP](../../output/builds/windows/reset43-windows724-idle-return-v1/reset43-windows724-idle-return-v1.zip), [odbiór](../../output/reset44-windows724-release-acceptance-v2.json).538CPU576GPU390PCK,12 klatek zwykłego startu i37 obrazów treści(13 obejrzanych bezpośrednio,24 identyczne z722). Cały poprzedni skrypt722 jest identyczny. Źródła, UID, wpisy ZIP/PCK, logi, PNG CRC i zdekodowane wiersze sprawdzono niezależnie.

724 naprawia ustępowanie cywila na drodze po rzeczywiste wyposażenie. Pełna natywna macierz724511 jest osobno zweryfikowana. Główny kod726 ma późniejszą poprawkę licznika ludności w pauzie, nieobecną w tym pakiecie; Windows726 jest w testach. Pierwsze archiwum dowodów724 zawierało dwukrotnie identyczny wpis harnessu; jest zachowane, a odbiórv2 odwołuje się do nowego archiwum z unikalnymi nazwami i pełną kontrolą CRC/SHA. Eksportu nie powtarzano z tego powodu. Brak publikacji, drugiego komputera i ukończenia całego planu.

## Historyczny pakiet722v2 - 30.10.2026

[EXE](../../output/builds/windows/reset42-windows722-authored-view-v2/game/Blockhold.exe), [ZIP](../../output/builds/windows/reset42-windows722-authored-view-v2/reset42-windows722-authored-view-v2.zip), [odbiór](../../output/reset42-windows722-release-acceptance.json).538CPU576GPU390PCK,12 klatek zwykłego startu i37 obrazów treści (13 bezpośrednio obejrzanych,24 identyczne z718). Własna paleta biomu oraz początkowy obszar mapy mieszczą się poza rzeczywistymi panelami HUD przy75/100/125/150% skali.

Cały skrypt718 i jego asercje zachowano. Pierwszą nieudaną wersję nowej mapy testowej bez kamienia zachowano; v2 poprawia wyłącznie tę mapę, bez zmian runtime722 lub osłabienia walidacji. Sprawdzono wszystkie źródła, UID, SHA/CRC ZIP/PCK i obrazów, noty oraz audio. Pełna natywna macierz722 jest osobna:508/509, z nieudanym naturalnym uzbrojeniem pierwszego obrońcy. Brak odbioru czystego drugiego komputera, pełnych partii i całego planu. Pakiet nie jest publikowany.

## Historyczny pakiet714 — 30.10.2026

[EXE](../../output/builds/windows/reset41-windows714-generated-project-v1/game/Blockhold.exe), [ZIP](../../output/builds/windows/reset41-windows714-generated-project-v1/reset41-windows714-generated-project-v1.zip), [odbiór](../../output/reset42-windows714-release-acceptance.json).290CPU318GPU386PCK,12klatek zwykłego startu i27obrazów (15obejrzanych bezpośrednio,12identycznych z709). Zachowano cały wcześniejszy skrypt709, w tym oryginalną asercję transformacji modeli.

Generuj z ziarna tworzy pełny edytowalny archipelag w tle; potwierdzenie zamraża dane, anulowanie chroni Redo. W skompilowanym pakiecie sprawdzono zapis/odczyt,3D, rzeczywistą próbę wygenerowanego terenu, czterech cywilów, izolację zapisów i dokładny powrót. Wszystkie źródła, UID, wpisy ZIP/PCK, logi, obrazy, noty i audio sprawdzono SHA/CRC. Brak publikacji, czystego drugiego komputera, pełnej partii i ukończenia całego planu. Zakończona macierz709500/500 jest osobna od nowej714503.

## Historyczny pakiet705 - 30.10.2026

[EXE](../../output/builds/windows/reset40-windows705-sampling-feedback-v1/game/Blockhold.exe), [ZIP](../../output/builds/windows/reset40-windows705-sampling-feedback-v1/reset40-windows705-sampling-feedback-v1.zip), [odbiór](../../output/reset40-windows705-release-acceptance.json).246CPU268GPU,380wpisów PCK,12klatek zwykłego startu i21obrazów o sprawdzonej treści (13 bezpośrednio obejrzanych,8 identycznych z wcześniejszym odbiorem).

Pobierz materiał wybiera materiał dokładnie wyświetlanego terenu po puszczeniu myszy, synchronizuje obie palety i zachowuje historię. Faktyczne nieudane próby map z brakiem dostępnego drzewa i rozdzielonymi startami pokazują konkretne wskazówki oraz powrót do tego samego szkicu. HUD jest ukryty podczas ładowania i błędu, a widoczny w działającej partii i pod pauzą. Zachowano wcześniejsze kontrole skryptu i oryginalną asercję wysokości modeli.

Wszystkie źródła, wpisy ZIP, raporty, obrazy, dwanaście klatek i noty audio porównano SHA/CRC. Brak publikacji, czystego drugiego komputera, całej aktualnej macierzy497 i zamknięcia planu. SHA256 ZIP: `b05b9ad5d9d19b5fe02e43c0b43aec4b4c1a1dff649f946325e0c5aae8a70446`.

## Historyczny pakiet699 - 30.10.2026

[EXE](../../output/builds/windows/reset40-windows699-scene-transforms-v1/game/Blockhold.exe), [ZIP](../../output/builds/windows/reset40-windows699-scene-transforms-v1/reset40-windows699-scene-transforms-v1.zip), [odbiór](../../output/reset40-windows699-release-acceptance.json).201CPU219GPU,380 wpisów PCK,12 klatek zwykłego startu,17 obrazów o sprawdzonej treści (11 obejrzanych bezpośrednio,6 identycznych z wcześniejszym odbiorem).

Binary SceneState zapisuje transform zamiast osobnych position/rotation/scale. Poprawiony czytnik zachowuje pełny transform bez tworzenia encji. Oryginalna asercja wysokości pozostała: skompilowana korona23.90, poprzednio22.66. Wszystkie osiem narożników modeli mieści się w kamerze. Nieudane698v1/v2/v3 zachowano; nie osłabiono asercji.

Pakiet obejmuje modele i wcześniejsze pędzle/znaczniki; poprzedza skróty701. Pełne701/493, czysty drugi komputer, FPS i cały plan pozostają osobne. Wszystkie wpisy ZIP/raporty/obrazy/noty audio zweryfikowane SHA/CRC.

## Historyczny pakiet695 - 29.10.2026

[Uruchom](../../output/builds/windows/reset39-windows695-brush-feedback-v1/game/Blockhold.exe), [ZIP](../../output/builds/windows/reset39-windows695-brush-feedback-v1/reset39-windows695-brush-feedback-v1.zip), [odbiór](../../output/reset39-windows695-release-acceptance.json).

695 źródeł,186 kontroli CPU/203GPU,378 wpisów PCK,12 klatek zwykłego startu i16 obrazów o sprawdzonej treści (7 obejrzanych teraz,9 identycznych z poprzednim odbiorem). Wcześniejsze114/127 kontroli zachowano w całości. Skompilowana wersja sprawdza wizualny podgląd pędzla bez zmiany szkicu przed puszczeniem LPM, wszystkie rodzaje znaczników i cztery starty cywilów, wspólną historię, rzeźbienie, dwa szybkie gesty z osobnymi Undo/Redo, dokładną wyświetlaną siatkę, przenośny projekt, przesuwanie kamery i dopasowanie wszystkich narożników. Natywne gesty w czterech skalach mają osobny odbiór8CPU5GPU w źródłach.

Wszystkie wpisy ZIP, raporty, klatki i dołączone informacje o audio/zmianach porównano skrótami i CRC. Zwykły pakiet nie zawiera instrumentacji; testowany plik wykonywalny jest identyczny w normalnym i instrumentowanym wariancie. Bez publikacji, czystego drugiego komputera, pomiaru FPS ani potwierdzenia całej trwającej macierzy486 lub całego planu.

SHA256 ZIP: `38962980281058713cd8d99ed12938b2a93f9477be2bbba201572ef53e70e8d4`.

## Historyczny pakiet692 - 29.10.2026

[Uruchom](../../output/builds/windows/reset39-windows692-spatial-markers-v1/game/Blockhold.exe), [ZIP](../../output/builds/windows/reset39-windows692-spatial-markers-v1/reset39-windows692-spatial-markers-v1.zip), [odbiór](../../output/reset39-windows692-release-acceptance.json).

692 źródeł,175 kontroli CPU/191GPU,376 wpisów PCK,12 klatek zwykłego startu i15 faktycznie obejrzanych obrazów. Wcześniejsze114/127 kontroli zachowano w całości. Skompilowana wersja sprawdza wszystkie rodzaje znaczników i cztery starty cywilów, wspólną historię, rzeźbienie, dwa szybkie gesty z osobnymi Undo/Redo, dokładną wyświetlaną siatkę, przenośny projekt, przesuwanie kamery i dopasowanie wszystkich narożników. Natywne gesty w czterech skalach mają osobne odbiory: rzeźbienie6908CPU5GPU oraz znaczniki6924CPU4GPU.

Wszystkie wpisy ZIP, raporty, klatki i dołączone informacje o audio/zmianach porównano skrótami i CRC. Zwykły pakiet nie zawiera instrumentacji; testowany plik wykonywalny jest identyczny w normalnym i instrumentowanym wariancie. Bez publikacji, czystego drugiego komputera, pomiaru FPS ani potwierdzenia całej trwającej macierzy486 lub całego planu.

SHA256 ZIP: `79391bdf4cfb3ad4fe5fe024d8e7a1e83bb25421a3ab803f59bb6e9e0e8d9d30`.

## Historyczny pakiet690v2 - 29.10.2026

[Uruchom](../../output/builds/windows/reset38-windows690-material-return-v2/game/Blockhold.exe), [ZIP](../../output/builds/windows/reset38-windows690-material-return-v2/reset38-windows690-material-return-v2.zip), [odbiór](../../output/reset39-windows690-material-return-release-acceptance.json).

690 źródeł,140 kontroli CPU/155GPU,376 wpisów PCK,12 klatek zwykłego startu i14 faktycznie obejrzanych obrazów. Wcześniejsze114/127 kontroli zachowano w całości. Skompilowana wersja sprawdza rzeźbienie, dwa szybkie gesty z osobnymi Undo/Redo, dokładną wyświetlaną siatkę, przenośny projekt, przesuwanie kamery i dopasowanie wszystkich narożników. Natywne gesty w czterech skalach mają osobny odbiór8CPU5GPU w źródłach.

Wszystkie wpisy ZIP, raporty, klatki i dołączone informacje o audio/zmianach porównano skrótami i CRC. Zwykły pakiet nie zawiera instrumentacji; testowany plik wykonywalny jest identyczny w normalnym i instrumentowanym wariancie. Bez publikacji, czystego drugiego komputera, pomiaru FPS ani potwierdzenia całej trwającej macierzy484 lub całego planu.

SHA256 ZIP: `413c36f9c4acd499b1a8714115961f3d1727dc99db75339af7e3f787b231f505`.

## Historyczny pakiet690v1 - 29.10.2026

[Uruchom](../../output/builds/windows/reset38-windows690-spatial-editor-v1/game/Blockhold.exe), [ZIP](../../output/builds/windows/reset38-windows690-spatial-editor-v1/reset38-windows690-spatial-editor-v1.zip), [odbiór](../../output/reset38-windows690-release-acceptance.json).

690 źródeł,139 kontroli CPU/154GPU,376 wpisów PCK,12 klatek zwykłego startu i14 faktycznie obejrzanych obrazów. Wcześniejsze114/127 kontroli zachowano w całości. Skompilowana wersja sprawdza rzeźbienie, dwa szybkie gesty z osobnymi Undo/Redo, dokładną wyświetlaną siatkę, przenośny projekt, przesuwanie kamery i dopasowanie wszystkich narożników. Natywne gesty w czterech skalach mają osobny odbiór8CPU5GPU w źródłach.

Wszystkie wpisy ZIP, raporty, klatki i dołączone informacje o audio/zmianach porównano skrótami i CRC. Zwykły pakiet nie zawiera instrumentacji; testowany plik wykonywalny jest identyczny w normalnym i instrumentowanym wariancie. Bez publikacji, czystego drugiego komputera, pomiaru FPS ani potwierdzenia całej trwającej macierzy484 lub całego planu.

SHA256 ZIP: `3b4a6889817cc5b060a46655a487bb9cd4b74d42b29c95210b83af68a8233542`.

## Historyczny pakiet680 — 29.10.2026

[Uruchom](../../output/builds/windows/reset37-windows680-map-browser-brush-v1/game/Blockhold.exe), [ZIP](../../output/builds/windows/reset37-windows680-map-browser-brush-v1/reset37-windows680-map-browser-brush-v1.zip), [odbiór](../../output/reset37-windows680-release-acceptance.json).

680 źródeł,114 kontroli CPU/127GPU,372 wpisy PCK,12 klatek zwykłego startu i12 obejrzanych obrazów z całego odbioru. Pakiet zawiera przeglądarkę map ze skanowaniem w tle i stronicowaniem, odmowę wczytania pliku zmienionego po wyborze, pędzle kwadratowe/okrągłe i jednokrokowe cofanie/ponawianie całego pociągnięcia. Powrót z próby przywraca także pędzel i historię. Zwykły zapis/odczyt, restart oraz profile generowanych map zachowują wcześniejsze kontrole.

Test eksportu wywołuje skompilowane kontrolery i rzeczywisty wątek skanowania; natywne kliknięcia w czterech skalach są odebrane osobno w projekcie. Wymiary pędzli1/3/5/7 komórek są autorskimi ograniczeniami obecnego edytora warstwowego, nie zmierzonymi wymiarami referencji. Biomy i pełny zakres rzeźbienia3D pozostają otwarte.

Wszystkie pliki ZIP, raporty i klatki sprawdzono sumami oraz CRC archiwum; informacje o zmianach i pochodzeniu audio są dołączone i porównane z zamrożonym źródłem. Zwykły PCK nie zawiera instrumentacji testu eksportu. Bez publikacji, testu drugiego komputera, pomiaru FPS i potwierdzenia całej macierzy476 lub całego planu.

SHA256 ZIP: `9098b206d3942a34e6387531cd3a1887404c15cc606ff366576fa48503764c78`.


## Historyczny pakiet672 — 29.10.2026

[Uruchom](../../output/builds/windows/reset36-windows672-map-project-v2/game/Blockhold.exe), [ZIP](../../output/builds/windows/reset36-windows672-map-project-v2/reset36-windows672-map-project-v2.zip), [odbiór](../../output/reset36-windows672-release-acceptance.json).

672 źródła,101 kontroli CPU/112 GPU,366 wpisów PCK,12 klatek startu i10 obejrzanych obrazów. Skompilowany projekt mapy zachowuje teren i metadane w JSON. Testuj mapę uruchamia własny świat; powrót przywraca ten sam szkic i historię. Próba odrzuca zapis/odczyt rozgrywki i autosave. Zwykły zapis, odczyt i restart pozostają sprawdzane osobno. Test eksportu wywołuje kontrolery; natywne kliknięcia objęto osobnym odbiorem7CPU3GPU.

SHA256 ZIP: `dbd458161b916fc1d947a27e144c99f2d961019c345169e202bb615879a9d6dc`. Wszystkie pliki ZIP i dowody sprawdzone sumami oraz CRC, informacje o zmianach i audio dołączone. Bez publikacji, testu drugiego komputera, pomiaru FPS ani potwierdzenia całego planu. Pierwotny eksportv1 zakończył101 kontroli funkcjonalnych, lecz wykrył błąd odroczonego fokusu po natychmiastowym przejściu scen w teście; zachowany. V2 czeka3 klatki po zamknięciu edytora, bez zmian kodu gry.


## Historyczny pakiet651

[Uruchom](../../output/builds/windows/reset35-windows651-current-v1/game/Blockhold.exe), [ZIP](../../output/builds/windows/reset35-windows651-current-v1/reset35-windows651-current-v1.zip), [odbiór](../../output/reset36-windows651-release-acceptance.json).

651źródeł,92CPU/101GPU,352wpisy PCK,12klatek startu i8obejrzanych obrazów. Nowe skompilowane kontrole sprawdzają edytor terenu, malowanie dwóch komórek, cofanie i ponawianie. To wywołania kontrolera; natywne wejście sprawdzono osobno w odbiorze edytora. Szkic w tym pakiecie nie ma jeszcze zapisu do pliku ani uruchamiania własnej mapy. Informacje o zmianach i pochodzeniu audio znajdują się w sprawdzonym ZIP.

SHA256 ZIP: `8f4b418b82b671f541779e371e2fc1ec8a26ec3e2ecfcd056f282c8d2b284c31`. Pakiet lokalny, bez testu drugiego komputera, pomiaru FPS ani potwierdzenia całego planu. Późniejsza usługa TerrainDocument z main653 nie wchodzi do tego pakietu.

## Historyczny pakiet646 -27.10.2026

[Uruchom](../../output/builds/windows/reset34-windows646-current-v1/game/Blockhold.exe), [ZIP](../../output/builds/windows/reset34-windows646-current-v1/reset34-windows646-current-v1.zip), [odbiór](../../output/reset35-windows646-release-acceptance.json).

646źródeł,85CPU/93GPU, 346 wpisów zwykłegoPCK,12klatek normalnego startu i7obejrzanych obrazów. Sześć dodatkowych kontroli skompilowanych presetów map na każdy renderer; dotychczasowe78/85 zachowano. Obejmuje Mapa↓/↑, ochronę profilu i generatorv1. CHANGELOG oraz AUDIO_PROVENANCE są w ZIP i sprawdzone sumami. [Zakres map](MAP_PRESETS.md). Bez publikacji, testu drugiego komputera, dowodu FPS i pełnego planu.

SHA256 ZIP: `c6c9d05f51d94aa1a5870fdfad97d66d3aab749b4499088df27feafb5096f918`. Historyczna pełna628/441:440PASS/1FAIL naturalnego przezbrojenia, diagnoza odrębna.

## Historyczny pakiet637 -27.10.2026

[Uruchom](../../output/builds/windows/reset33-windows637-current-v1/game/Blockhold.exe), [ZIP](../../output/builds/windows/reset33-windows637-current-v1/reset33-windows637-current-v1.zip), [odbiór](../../output/reset33-windows637-release-acceptance.json).

637źródeł,78CPU/85GPU,342 wpisy zwykłego PCK,12klatek startu i6obejrzanych obrazów. Zawiera zmianę nazwy, niezależne kopie projektów i ochronę istniejącego pliku odzyskiwania. Rozszerzony smoke dodaje15 kontroli usług biblioteki na renderer: Unicode, trwały zapis, rename/copy, głęboka niezależność, konflikt źródła, limit64, retry po błędzie i niezmieniony świat/ID. To skompilowane usługi; rzeczywiste wejście UI ma osobne odbiory635/637 opisane w BLUEPRINT_LIBRARY_EDITING.md. Poprzednie63CPU/70GPU zachowano; instrumentacja pozostaje w oddzielnym PCK i nie trafia do normalnego pakietu.

SHA256 ZIP: `128278185397f87e82b53b5bb141c8383056c0be3106e9a661466c98afe1783e`. Pakiet lokalny; bez publikacji. Pełna628/441 nadal działa osobno. Nie jest to potwierdzenie całego planu, balansu, FPS ani drugiego komputera.

## Historyczny pakiet630 —27.10.2026

[Uruchom](../../output/builds/windows/reset32-windows630-current-v1/game/Blockhold.exe), [ZIP](../../output/builds/windows/reset32-windows630-current-v1/reset32-windows630-current-v1.zip), [odbiór](../../output/reset33-windows630-release-acceptance.json).

630 źródeł,63CPU/70GPU,340 wpisów PCK,12 klatek startu i5obejrzanych obrazów. Obejmuje zachowanie zewnętrznych zmian biblioteki; osobny odbiór8CPU/3GPU opisuje LOCAL_BLUEPRINT_EXCHANGE.md. Pełna628/441 działa osobno; wynik smoke nie potwierdza całego planu, FPS ani drugiego komputera.

SHA256 ZIP: `b79e08a8d8a533246aa7eb1401d3076631eca0616bb34d777e10be5bc481ecc1`. Pakiet lokalny.

## Historyczny pakiet628 —26.10.2026

[Uruchom](../../output/builds/windows/reset32-windows628-current-v1/game/Blockhold.exe), [ZIP](../../output/builds/windows/reset32-windows628-current-v1/reset32-windows628-current-v1.zip), [odbiór](../../output/reset32-windows628-release-acceptance.json).

628 źródeł,63CPU/70GPU,340 wpisów zwykłegoPCK bez instrumentacji,12 klatek startu i5 obejrzanych obrazów. Wydanie obejmuje lokalną wymianę projektów JSON; jej osobny odbiór8CPU/4GPU opisuje LOCAL_BLUEPRINT_EXCHANGE.md. Funkcjonalny smoke eksportu nie zastępuje pełnej macierzy441, balansu, FPS ani drugiego komputera.

SHA256 ZIP: `ffffa05ccb5da2b3c675fc56d66bbe3febda581b86d130107b596ef772d8103e`. Pakiet lokalny; cały plan otwarty.

## Historyczny pakiet625 —26.10.2026

[Uruchom](../../output/builds/windows/reset31-windows625-current-v1/game/Blockhold.exe), [ZIP](../../output/builds/windows/reset31-windows625-current-v1/reset31-windows625-current-v1.zip), [odbiór](../../output/reset31-windows625-release-acceptance.json), [manifest](../../output/builds/windows/reset31-windows625-current-v1/build-manifest.json).

Samodzielny625 przeszedł63CPU/70GPU,338wpisów normalnegoPCK,12klatek zwykłego startu i5obejrzanych obrazów. Start/Details/Load/Restart Treningu zachowują profil i ID. Wydanie uwzględnia legalny koniec rozpoczętego kroku przy planowaniu Ataku; rzeczywiste zasady trafienia i obrażeń nie zmieniły się. Zobacz ATTACK_MOVING_TARGETS.md.

SHA256 ZIP: `b76a27210f31f04a99c294a564121d6d5ac72995750058283da15d1162c9a4f6`. Pakiet jest lokalny.15CPU/5GPU oraz dokładny replay22/0 potwierdzają skupiony zakres poprawki; świeża pełna partia625 ma osobny wynik. Inwentarz439 nie oznacza pełnej zaliczonej macierzy. FPS, drugi komputer i cały plan pozostają otwarte.

## Historyczny pakiet621 —26.10.2026

[Uruchom](../../output/builds/windows/reset30-windows621-current-v1/game/Blockhold.exe), [ZIP](../../output/builds/windows/reset30-windows621-current-v1/reset30-windows621-current-v1.zip), [odbiór](../../output/reset30-windows621-release-acceptance.json), [manifest](../../output/builds/windows/reset30-windows621-current-v1/build-manifest.json).

Release621 zaliczył63CPU/70GPU; normalnyPCK338 wpisów bez instrumentacji,12 klatek zwykłego startu i5 obejrzanych obrazów. Profil Treningu przechodzi Start/Details/Load/Restart. Zawiera opcjonalny fundament kusznika i natychmiastowe wyjaśnienie zaznaczenia; domyślne receptury i statystyki pozostają bez zmian. ARBALIST_FOUNDATION.md opisuje zakres.

SHA256 ZIP: `efb41c3ec96f12a06ac33e6fb66007e32450ba56dc9fe26cc5bb03d9c180ddc1`. Pakiet jest lokalny. Pełna435 na621 jest tylko zakolejkowana po aktualnej613; nie jest odebrana. Naturalne wyniki613 poniżej nie są pełną partią621. Nie potwierdzono FPS, drugiego komputera ani ukończenia całego planu.

## Historyczny pakiet613 —26.10.2026

[Uruchom](../../output/builds/windows/reset30-windows613-current-v1/game/Blockhold.exe), [ZIP](../../output/builds/windows/reset30-windows613-current-v1/reset30-windows613-current-v1.zip), [odbiór](../../output/reset30-windows613-release-acceptance.json), [manifest](../../output/builds/windows/reset30-windows613-current-v1/build-manifest.json).

Rzeczywisty release613 zaliczył63CPU/70GPU; normalnyPCK338 wpisów bez instrumentacji,12 klatek normalnego startu i5 obejrzanych obrazów. Start/Details/Load/Restart Treningu zachowują profil i ID. Wydanie zawiera przyjęcie intencji Atak podczas nieukończonego grafu; nie zmienia domyślnych statystyk.

SHA256 ZIP: `cdd60f1b9d7cae8e3b0bba99df9ee39a4fb89fdd367329454300b0591110cd9e`. Pakiet pozostaje lokalny. CPU613 naturalnie wygrał187/0; świeży GPU613 maVICTORY, lecz192/1 przez odrzuconą komendę grupową. Nie jest pełnym odbiorem M1 ani zamknięciem całego planu. Pełna428, FPS i drugi komputer mają osobne warunki ukończenia.


## Poprzedni pakiet611 —26.10.2026

[Uruchom Blockhold](../../output/builds/windows/reset29-windows611-current-v1/game/Blockhold.exe), [ZIP](../../output/builds/windows/reset29-windows611-current-v1/reset29-windows611-current-v1.zip), [odbiór](../../output/reset29-windows611-release-acceptance.json), [manifest](../../output/builds/windows/reset29-windows611-current-v1/build-manifest.json).

Rzeczywisty lokalny release611 zaliczył63CPU/70GPU: trzy mapy, Start Treningu, zapis/Details/Load/Restart z zachowaniem profilu, zegara i ID. NormalnyPCK338 wpisów nie zawiera testów, narzędzi ani instrumentacji; osobny pakiet testowy używa identycznegoEXE. Dwanaście klatek zwykłego startu oraz5 rzeczywistych obrazów menu, szczegółów zapisu i map obejrzano. Kod obejmuje tymczasowe ustępowanie oraz wojskowy jawnyMove przez zatoczki; silnik i szablony pozostały zgodne z wejściowymi hashami.

SHA256 ZIP: `58da60cff8fc585cbefdaf5896188bb29940edc5d4d4a21e6323d80e62295b2b`. To odbiór funkcjonalny eksportu. Naturalny GPU609 i CPU611 osiągnęły ekran VICTORY, lecz oba mają pojedynczy błąd kontraktu przyjęcia grupowego Atak; nie są pełnym PASS. Pełna426, FPS, drugi komputer oraz pozostałe platformy wymagają osobnych wyników. Pakiet pozostaje lokalny.


## Poprzedni pakiet609 —26.10.2026

[Uruchom Blockhold](../../output/builds/windows/reset29-windows609-current-v1/game/Blockhold.exe), [ZIP](../../output/builds/windows/reset29-windows609-current-v1/reset29-windows609-current-v1.zip), [odbiór](../../output/reset29-windows609-release-acceptance.json), [manifest](../../output/builds/windows/reset29-windows609-current-v1/build-manifest.json).

Pakiet obejmuje zaakceptowany kompaktowy poradnik i naprawę tymczasowego ustępowania: po przepuszczeniu przechodnia bezczynny cywil wraca do poprzedniego miejsca, ale zwalnia je, gdy jest jawnym celem innego rozkazu. Zaliczył63 kontroleCPU i70GPU jako prawdziwy release bez funkcji edytora. Trzy mapy i Trening zachowują zapis, odczyt, restart oraz profil; normalnyPCK338 wpisów nie zawiera testów, narzędzi i instrumentacji. Dwanaście klatek zwykłego startu i5 obrazów menu/map/szczegółów zapisu zweryfikowano. Source map609 jest zgodna z bieżącym main w momencie odbioru.

SHA256 ZIP: `20332c87304ef7ac53d1583a9d5ed82de2a3c20d6ef8bcdfe6b5bcdb89b7926a`. Pełna macierz424, naturalna partia, FPS, drugi komputer i pozostałe platformy wymagają osobnych wyników. Pakiet pozostaje lokalny, niczego nie opublikowano.


## Poprzedni pakiet608 — 25.10.2026

[Uruchom Blockhold](../../output/builds/windows/reset28-windows608-v3/game/Blockhold.exe), [ZIP](../../output/builds/windows/reset28-windows608-v3/reset28-windows608-v3.zip), [odbiór](../../output/reset28-windows608-release-acceptance.json), [manifest](../../output/builds/windows/reset28-windows608-v3/build-manifest.json).

Rzeczywisty executable release zaliczył63 kontroleCPU i70GPU. Test obejmuje trzy układy map oraz Trening: Start, ręczny zapis w slocie3, szczegóły profilu, powrót do menu, Load z zachowaniem ID jednostek i restart z zegarem900s. ZwykłyPCK ma338 wpisów i nie zawiera instrumentacji; osobny pakiet testowy używa identycznegoEXE. Dwanaście klatek zwykłego startu oraz menu, szczegóły zapisu, Archipelag i niezasłonięty pauzą Przesmyk sprawdzono wizualnie. Instalacja silnika i szablony pozostały niezmienione.

SHA256 ZIP: `d7fb6b1a5250fac9bc5bdcc6d58bb346b595e1102c68e704dddf510ae083fd08`. Pakiet jest lokalny. Wynik funkcjonalny nie potwierdza zwycięstwa w naturalnej partii, pełnej regresji608, FPS ani działania na drugim komputerze. Świeży Trening608 CPU zakończył się DEFEAT194/1,4/6 pokonanych, Kryształ0HP; raport i wcześniejsze wyniki zachowano. Te ograniczenia pozostają otwarte.

## Wcześniejsze pakiety i narzędzia


Powstał samodzielny pakiet Blockhold: `Blockhold.exe` i `Blockhold.pck`, wraz z dostarczonymi przez silnik informacjami o licencji oraz dotychczasową proweniencją audio. [Pakiet ZIP](../../output/builds/windows/reset23-windows579-v1/reset23-windows579-v1.zip) jest lokalnym artefaktem; niczego nie opublikowano. [Manifest](../../output/builds/windows/reset23-windows579-v1/build-manifest.json) wiąże pliki z579 zaakceptowanymi źródłami, presetem, skryptami i hashami silnika4.7.2.

Eksport używa istniejących szablonów Windows4.7.2, odnalezionych w samowystarczalnej instalacjiSteam. Edytor do budowania ma osobny katalog ustawień w workspace. Narzędzie przygotowawcze jest idempotentne; hashe instalacji i szablonów pozostały niezmienione. Konfiguracja presetu oraz szablony są wymaganymi elementami standardowego [eksportuGodota](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_projects.html); [opcjeWindows](https://docs.godotengine.org/en/4.7/classes/class_editorexportplatformwindows.html) określają architekturę, pakiet i metadane.

Inspektor odczytał dokładny produkcyjnyPCK:326 wpisów, zero testów, narzędzi autorskich, raportów, zapisów i instrumentacji. Rzeczywisty executable release, z `editor_feature=false`, wykonał42 kontroliCPU i46GPU: normalne menu, trzy profile single/archipelago/siege, ziarna12345/424242, rzeczywista generacja i restart, czterech cywilów/kryształ,25 zasobów/20 receptur, wybór slotu i nazwy, akcjaZapisz w pauzie, odświeżenieWczytaj, zweryfikowany zapis/odczyt, natywna miniatura oraz kontrolowana awaria i udane ponowienie preferencji. Użyto wyłącznie oddzielnych profili danych użytkownika. GPU:GTX1650/D3D12/Forward+.

Sterowanie odbiorcze znajduje się w osobnym pakiecie testowym, na identycznym binarnieexe. ZwykłyPCK go nie zawiera. Dodatkowo zwykły, nieinstrumentowany pakiet uruchomił menu i zapisał12 klatek kontroli obrazu. Rozdzielenie jest potrzebne, ponieważ standardowy release ogranicza nadpisywanie ścieżek, w tym zewnętrznych skryptów; opisuje to [referencjaCLI4.7](https://docs.godotengine.org/en/4.7/tutorials/editor/command_line_tutorial.html).

Uruchom z katalogu repozytorium, podając ścieżkę lokalnego edytora i nową nazwę artefaktu:

```powershell
python tools/prepare_windows_release.py --engine "D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe" --output output/windows-release-toolchain.json
$releaseState = Get-Content output/autonomous-resume-state.json -Raw | ConvertFrom-Json
python tools/build_windows_release.py --source . --manifest $releaseState.last_acceptance_report --toolchain output/windows-release-toolchain.json --name windows-local-next --smoke
```

Nowy eksport tworzy osobny katalog i nie nadpisuje wcześniejszych wyników. Manifest musi odpowiadać źródłom; po zmianach wybierz aktualny odbiór. Wcześniejszy błąd typu w inspektorze zachowano wV1, działającyV2 zachowano oddzielnie;V3 wzmacnia test do rzeczywistego przepływu zapisu z menu.

Odbiór dotyczy obecnego hostaWindows. Test drugiego/czystego komputera, pozostałe platformy, własne metadane PE, pełny audyt zasobów, zdalne uruchomienie CI, balans oraz cała gra pozostają otwarte. Numer aplikacji, opis zmian i lokalne polecenie CI mają osobne odbiory. To kontrola funkcjonalna eksportu, bez pomiaruFPS i pełnego playtestu.

[Aktualny odbiór0.1.0-dev/579](../../output/resume-2026-10-23-reset23-windows579-release-acceptance.json). Starszy [odbiór544](../../output/resume-2026-10-22-reset18-windows-release-acceptance.json) i jego pliki pozostają zachowane.


<!-- reset21-release566:begin -->

### M11 — lokalny Windows z trzema mapami i zwijanym panelem, 23.10.2026

Gotowy release566 zawiera Jedną wyspę, Archipelag i Przesmyk oraz zwijany panel informacji. Rzeczywisty exe/PCK zaliczył41 kontroli CPU i45 GPU, w tym generowanie trzech profili, zapis/odczyt oraz restart. Audyt324 wpisów zwykłego PCK wykluczył instrumentację testową. Dwanaście klatek zwykłego uruchomienia zapisano niezależnie; końcowy obraz menu sprawdzono wizualnie.

[Uruchamialny Windows](../../output/builds/windows/reset20-windows566-v1/game/Blockhold.exe), [ZIP](../../output/builds/windows/reset21-windows570-v1/reset21-windows570-v1.zip), [odbiór](../../output/resume-2026-10-23-reset20-windows566-release-acceptance.json). Poprawka walidatora wykopu568 pozostaje osobnym kandydatem i nie należy do tego wydania. Test drugiego komputera, pełne partie i cały plan pozostają otwarte.

<!-- reset21-release566:end -->


<!-- reset21-version570:begin -->

### M11 — widoczna wersja0.1.0-dev i opis zmian w pakiecie, 23.10.2026

Menu czyta numer rozwojowy z metadanych projektu. Nazwa aplikacji i katalog danych użytkownika pozostały takie same. Kandydat570:4CPU+4GPU, przegląd obrazu i integracja2CPU+2GPU PASS. Rzeczywisty Windows exe/PCK zaliczył42CPU+46GPU; zwykły pakiet324 wpisów nie zawiera instrumentacji, a12 klatek zwykłego uruchomienia potwierdza widoczny numer wersji. ZIP zawiera zweryfikowany opis zmian. Numer aplikacji jest oddzielny od wersji Godota i referencji Castle Story; zasoby PE pozostają oryginalnym szablonem eksportu.

[Uruchom Windows](../../output/builds/windows/reset21-windows570-v1/game/Blockhold.exe), [ZIP0.1.0-dev](../../output/builds/windows/reset21-windows570-v1/reset21-windows570-v1.zip), [opis zmian](CHANGELOG.md), [odbiór](../../output/resume-2026-10-23-reset21-windows570-release-acceptance.json). Pełna macierz389 standardowych zestawów działa osobno na zamrożonym570; nie ma jeszcze pełnego wyniku. Test drugiego komputera i cały plan pozostają otwarte.

<!-- reset21-version570:end -->

<!-- reset22-release-current -->
Aktualny pakiet `reset23-windows579-v1` zawiera zmierzoną ścieżkę dwóch magazynów i pierwszego miecza oraz poprawkę ponownego układania długiego poradnika. Odbiór: `output/resume-2026-10-23-reset22-windows570-release-acceptance.json`. Rzeczywiste 42 kontrole CPU i 46 GPU przeszły; normalny PCK ma 324 wpisy, bez testów i instrumentacji. Zwykłe menu uruchomiono niezależnie przez 12 klatek; ostatnią obejrzano. Starsze pakiety pozostają zachowane. Pełna regresja finalnych źródeł biegnie na oddzielnym, niezmiennym snapshotcie, bez przepisywania wcześniejszych błędów.


Pakiet573 obejmuje także ochronę luźnych zasobów przy budowie i wczytywaniu; [odbiór zmiany](../../output/resume-2026-10-23-reset22-construction-resource-acceptance.json). Pełna regresja391 i naturalne zwycięstwo pozostają otwarte.


Wydanie575 zawiera odebraną poprawkę obrony strefy przy zajętym punkcie docelowym. Rzeczywisty exe przeszedł42 kontroli CPU i46 GPU oraz12 klatek zwykłego startu; ZIP ma SHA256 `c9a849ede575d2aa09126c925850637ed1e422f7ff786d3e4081e9ae4c569ff2`. [Odbiór pakietu575](../../output/resume-2026-10-23-reset23-windows575-release-acceptance.json). Poprzednie wydania573/570 zachowano; pełna macierz393 dla575 startuje osobno po zakończeniu zamrożonej391 dla573.


Aktualne wydanie579 zawiera poradnik wyjaśniający automatyczne zamawianie miecza przez stojak i zachowany odstęp skanowania po dotarciu do punktu obrony. Pakiet ponownie zaliczył42CPU/46GPU oraz12 klatek zwykłego startu; SHA256 ZIP `e2dc170cf6680c141b2595e66a7f24f3ec36f837141662ad381db9fb67bb3206`. [Odbiór579](../../output/resume-2026-10-23-reset23-windows579-release-acceptance.json) zawiera także przegląd rzeczywistego opłaconego rycerza po Save/Load. Starsze wydania575/573/570 i ich hashe zachowano.


<!-- reset24-release-current:begin -->

### Bieżące lokalne wydanie588 — 24.10.2026

[Uruchom Blockhold0.1.0-dev](../../output/builds/windows/reset24-windows588-v1/game/Blockhold.exe), [pobierz lokalny ZIP](../../output/builds/windows/reset24-windows588-v1/reset24-windows588-v1.zip), [odbiór rzeczywistego exe/PCK](../../output/resume-2026-10-24-reset24-windows588-release-acceptance.json).

Pakiet obejmuje poprawki zachowania materiałów przy zamykaniu sceny, ponownego wyboru dojścia do zarezerwowanego materiału i dostępnych miejsc walki grupowej oraz poradnik automatycznego zapotrzebowania stojaka. Rzeczywisty plik wykonywalny zaliczył42 kontrole CPU i46 GPU z generowaniem single/archipelago/siege oraz Save/Load i restartem. Osobny zwykły PCK ma326 wpisów bez testów i instrumentacji; uruchomiono12 klatek menu i obejrzano końcową. ZIP40 372 355 bajtów, SHA256 `4b9875346cd817d9a17212c9de04f41d8554a59ebc7d5981b89a545be0c99c30`.

To lokalna walidacja GTX1650/D3D12; test drugiego komputera i naturalne zwycięstwo pozostają otwarte. Pełna macierz404 dla588 jest przygotowana w kolejce za działającą zamrożoną395 dla579. Dawne wydania i ich raporty zachowano; wcześniejsze wzmianki „aktualne” są zapisami poprzednich okien. Domyślne przygotowanie nadal300s, przerwy60s, fale2/4/6.

<!-- reset24-release-current:end -->


<!-- reset25-release-current:begin -->

### Bieżące lokalne wydanie592 — Trzymaj pozycję, 24.10.2026

[Uruchom Blockhold0.1.0-dev](../../output/builds/windows/reset25-windows592-v2/game/Blockhold.exe), [lokalny ZIP592](../../output/builds/windows/reset25-windows592-v2/reset25-windows592-v2.zip), [odbiór rzeczywistego exe/PCK](../../output/resume-2026-10-24-reset25-windows592-release-acceptance.json).

Nowa postawa pozwala kończyć rozpoczęty krok i walczyć w obecnym zasięgu bez pościgu. Trwały rozkaz, prawdziwe wyposażenie i przycisk mają osobny odbiór6CPU+2GPU w projekcie; ten pakiet odpowiada dokładnie592 źródłom. Rzeczywisty exe przeszedł42CPU+46GPU z generowaniem trzech profili map, Save/Load i restartem. Zwykły PCK ma328 wpisów bez instrumentacji i testów;12 klatek menu zweryfikowano, ostatnia jest identyczna z wcześniej obejrzanym menu. ZIP40 374 668 bajtów, SHA256 `f317821e25452bfcbc3220648d56acbbb0034e0d30ccae1c57cb8651c655455f`.

Wydanie powstało z czystego drzewa bez cache. Pierwszy V1 zachowuje rzeczywistą porażkę pierwszego importu WAV. Poprawiony builder ponawia wyłącznie rozpoznaną sygnaturę brakujących loaderów muzyki, po weryfikacji wygenerowanych remapów/cache, i wymaga całkowicie czystego drugiego przebiegu. Prawdziwy błędny skrypt został odrzucony bez ponawiania. [Dowód naprawy eksportu](../../output/resume-2026-10-24-reset25-cold-import-acceptance.json). Silnik i zainstalowane szablony pozostały niezmienione.

Weryfikacja jest lokalna GTX1650/D3D12; test drugiego komputera i naturalne zwycięstwo pozostają otwarte. Domyślne przygotowanie300s, przerwy60s, fale2/4/6 pozostały takie same. Starszy592V1 oraz pakiety588/579 i wcześniejsze zachowano.

<!-- reset25-release-current:end -->


## Window39 current698 reconciliation

Native698 static own object art is accepted4CPU4GPU: orbit-only Models checkbox, seven authored objects/eighteen mesh instances/twelve shared groups; edit modes use pins. No actor scene instantiation, AI or colliders; fitting uses logical marker positions instead of headless renderer readback. Native695 brush feedback is accepted4CPU4GPU: green add/red remove/yellow paint prospective and held cells, release commits once, Escape cancels; render-only feedback never mutates history. These are own Blockhold assets, not reference appearance.

Latest verified standalone Windows remains695 (186CPU203GPU378PCK12normalframes16image content reviews), which includes brush feedback but predates698 object models. Compiled698v1 and diagnosticv2 fail one of200 CPU assertions: expected model top>23.8, observed22.66, despite strict enclosure and all projected corners passing. Under diagnosis; neither package is accepted. Original failures preserved.

Inventory698490 is not490PASS. Full692486 remains separate/running; frozen690484/484 independently verified. M0 now767PythonPASS,41reports80sources; column metadata verified statically, active rendering and reference version unverified. No MapProjectv1 schema change.


## Lokalny pakiet z poprawką produkcji, 04.11.2026

Pakiet v4 odpowiada źródłom po integracji poprawki produkcji. Przeszedł 603 kontrole CPU, 643 GPU oraz audyt 396 wpisów PCK. Zweryfikowano 12 klatek zwykłego uruchomienia i 39 obrazów interfejsu lub świata. [Odbiór pakietu](../../output/reset48-windows744-production-acceptance.json). Próba na drugim komputerze pozostaje otwarta.


## Lokalny pakiet z poprawką przyjmowania ataku, 04.11.2026

Windows v5 przeszedł 603 kontrole CPU i 643 GPU. Zweryfikowano 396 wpisów PCK, 12 klatek uruchomienia i 39 obrazów. Pakiet odpowiada źródłom sprawdzonym w świeżym Treningu CPU z wynikiem 195/195. Późniejsze poprawki nawigacji i obsługi usuwanych obiektów pozostają w źródłach. [Raport odbioru](../../output/reset48-windows744-attack-traffic-acceptance.json).
