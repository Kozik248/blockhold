# Lokalny eksport Windows x86_64

## Aktualny pakiet651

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
