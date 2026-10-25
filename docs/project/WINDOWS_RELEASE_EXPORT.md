# Lokalny eksport Windows x86_64

Powstał samodzielny pakiet Blockhold: `Blockhold.exe` i `Blockhold.pck`, wraz z dostarczonymi przez silnik informacjami o licencji oraz dotychczasową proweniencją audio. [Pakiet ZIP](output/builds/windows/reset23-windows579-v1/reset23-windows579-v1.zip) jest lokalnym artefaktem; niczego nie opublikowano. [Manifest](output/builds/windows/reset23-windows579-v1/build-manifest.json) wiąże pliki z579 zaakceptowanymi źródłami, presetem, skryptami i hashami silnika4.7.2.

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

[Aktualny odbiór0.1.0-dev/579](output/resume-2026-10-23-reset23-windows579-release-acceptance.json). Starszy [odbiór544](output/resume-2026-10-22-reset18-windows-release-acceptance.json) i jego pliki pozostają zachowane.


<!-- reset21-release566:begin -->

### M11 — lokalny Windows z trzema mapami i zwijanym panelem, 23.10.2026

Gotowy release566 zawiera Jedną wyspę, Archipelag i Przesmyk oraz zwijany panel informacji. Rzeczywisty exe/PCK zaliczył41 kontroli CPU i45 GPU, w tym generowanie trzech profili, zapis/odczyt oraz restart. Audyt324 wpisów zwykłego PCK wykluczył instrumentację testową. Dwanaście klatek zwykłego uruchomienia zapisano niezależnie; końcowy obraz menu sprawdzono wizualnie.

[Uruchamialny Windows](output/builds/windows/reset20-windows566-v1/game/Blockhold.exe), [ZIP](output/builds/windows/reset21-windows570-v1/reset21-windows570-v1.zip), [odbiór](output/resume-2026-10-23-reset20-windows566-release-acceptance.json). Poprawka walidatora wykopu568 pozostaje osobnym kandydatem i nie należy do tego wydania. Test drugiego komputera, pełne partie i cały plan pozostają otwarte.

<!-- reset21-release566:end -->


<!-- reset21-version570:begin -->

### M11 — widoczna wersja0.1.0-dev i opis zmian w pakiecie, 23.10.2026

Menu czyta numer rozwojowy z metadanych projektu. Nazwa aplikacji i katalog danych użytkownika pozostały takie same. Kandydat570:4CPU+4GPU, przegląd obrazu i integracja2CPU+2GPU PASS. Rzeczywisty Windows exe/PCK zaliczył42CPU+46GPU; zwykły pakiet324 wpisów nie zawiera instrumentacji, a12 klatek zwykłego uruchomienia potwierdza widoczny numer wersji. ZIP zawiera zweryfikowany opis zmian. Numer aplikacji jest oddzielny od wersji Godota i referencji Castle Story; zasoby PE pozostają oryginalnym szablonem eksportu.

[Uruchom Windows](output/builds/windows/reset21-windows570-v1/game/Blockhold.exe), [ZIP0.1.0-dev](output/builds/windows/reset21-windows570-v1/reset21-windows570-v1.zip), [opis zmian](CHANGELOG.md), [odbiór](output/resume-2026-10-23-reset21-windows570-release-acceptance.json). Pełna macierz389 standardowych zestawów działa osobno na zamrożonym570; nie ma jeszcze pełnego wyniku. Test drugiego komputera i cały plan pozostają otwarte.

<!-- reset21-version570:end -->

<!-- reset22-release-current -->
Aktualny pakiet `reset23-windows579-v1` zawiera zmierzoną ścieżkę dwóch magazynów i pierwszego miecza oraz poprawkę ponownego układania długiego poradnika. Odbiór: `output/resume-2026-10-23-reset22-windows570-release-acceptance.json`. Rzeczywiste 42 kontrole CPU i 46 GPU przeszły; normalny PCK ma 324 wpisy, bez testów i instrumentacji. Zwykłe menu uruchomiono niezależnie przez 12 klatek; ostatnią obejrzano. Starsze pakiety pozostają zachowane. Pełna regresja finalnych źródeł biegnie na oddzielnym, niezmiennym snapshotcie, bez przepisywania wcześniejszych błędów.


Pakiet573 obejmuje także ochronę luźnych zasobów przy budowie i wczytywaniu; [odbiór zmiany](output/resume-2026-10-23-reset22-construction-resource-acceptance.json). Pełna regresja391 i naturalne zwycięstwo pozostają otwarte.


Wydanie575 zawiera odebraną poprawkę obrony strefy przy zajętym punkcie docelowym. Rzeczywisty exe przeszedł42 kontroli CPU i46 GPU oraz12 klatek zwykłego startu; ZIP ma SHA256 `c9a849ede575d2aa09126c925850637ed1e422f7ff786d3e4081e9ae4c569ff2`. [Odbiór pakietu575](output/resume-2026-10-23-reset23-windows575-release-acceptance.json). Poprzednie wydania573/570 zachowano; pełna macierz393 dla575 startuje osobno po zakończeniu zamrożonej391 dla573.


Aktualne wydanie579 zawiera poradnik wyjaśniający automatyczne zamawianie miecza przez stojak i zachowany odstęp skanowania po dotarciu do punktu obrony. Pakiet ponownie zaliczył42CPU/46GPU oraz12 klatek zwykłego startu; SHA256 ZIP `e2dc170cf6680c141b2595e66a7f24f3ec36f837141662ad381db9fb67bb3206`. [Odbiór579](output/resume-2026-10-23-reset23-windows579-release-acceptance.json) zawiera także przegląd rzeczywistego opłaconego rycerza po Save/Load. Starsze wydania575/573/570 i ich hashe zachowano.


<!-- reset24-release-current:begin -->

### Bieżące lokalne wydanie588 — 24.10.2026

[Uruchom Blockhold0.1.0-dev](output/builds/windows/reset24-windows588-v1/game/Blockhold.exe), [pobierz lokalny ZIP](output/builds/windows/reset24-windows588-v1/reset24-windows588-v1.zip), [odbiór rzeczywistego exe/PCK](output/resume-2026-10-24-reset24-windows588-release-acceptance.json).

Pakiet obejmuje poprawki zachowania materiałów przy zamykaniu sceny, ponownego wyboru dojścia do zarezerwowanego materiału i dostępnych miejsc walki grupowej oraz poradnik automatycznego zapotrzebowania stojaka. Rzeczywisty plik wykonywalny zaliczył42 kontrole CPU i46 GPU z generowaniem single/archipelago/siege oraz Save/Load i restartem. Osobny zwykły PCK ma326 wpisów bez testów i instrumentacji; uruchomiono12 klatek menu i obejrzano końcową. ZIP40 372 355 bajtów, SHA256 `4b9875346cd817d9a17212c9de04f41d8554a59ebc7d5981b89a545be0c99c30`.

To lokalna walidacja GTX1650/D3D12; test drugiego komputera i naturalne zwycięstwo pozostają otwarte. Pełna macierz404 dla588 jest przygotowana w kolejce za działającą zamrożoną395 dla579. Dawne wydania i ich raporty zachowano; wcześniejsze wzmianki „aktualne” są zapisami poprzednich okien. Domyślne przygotowanie nadal300s, przerwy60s, fale2/4/6.

<!-- reset24-release-current:end -->


<!-- reset25-release-current:begin -->

### Bieżące lokalne wydanie592 — Trzymaj pozycję, 24.10.2026

[Uruchom Blockhold0.1.0-dev](output/builds/windows/reset25-windows592-v2/game/Blockhold.exe), [lokalny ZIP592](output/builds/windows/reset25-windows592-v2/reset25-windows592-v2.zip), [odbiór rzeczywistego exe/PCK](output/resume-2026-10-24-reset25-windows592-release-acceptance.json).

Nowa postawa pozwala kończyć rozpoczęty krok i walczyć w obecnym zasięgu bez pościgu. Trwały rozkaz, prawdziwe wyposażenie i przycisk mają osobny odbiór6CPU+2GPU w projekcie; ten pakiet odpowiada dokładnie592 źródłom. Rzeczywisty exe przeszedł42CPU+46GPU z generowaniem trzech profili map, Save/Load i restartem. Zwykły PCK ma328 wpisów bez instrumentacji i testów;12 klatek menu zweryfikowano, ostatnia jest identyczna z wcześniej obejrzanym menu. ZIP40 374 668 bajtów, SHA256 `f317821e25452bfcbc3220648d56acbbb0034e0d30ccae1c57cb8651c655455f`.

Wydanie powstało z czystego drzewa bez cache. Pierwszy V1 zachowuje rzeczywistą porażkę pierwszego importu WAV. Poprawiony builder ponawia wyłącznie rozpoznaną sygnaturę brakujących loaderów muzyki, po weryfikacji wygenerowanych remapów/cache, i wymaga całkowicie czystego drugiego przebiegu. Prawdziwy błędny skrypt został odrzucony bez ponawiania. [Dowód naprawy eksportu](output/resume-2026-10-24-reset25-cold-import-acceptance.json). Silnik i zainstalowane szablony pozostały niezmienione.

Weryfikacja jest lokalna GTX1650/D3D12; test drugiego komputera i naturalne zwycięstwo pozostają otwarte. Domyślne przygotowanie300s, przerwy60s, fale2/4/6 pozostały takie same. Starszy592V1 oraz pakiety588/579 i wcześniejsze zachowano.

<!-- reset25-release-current:end -->
