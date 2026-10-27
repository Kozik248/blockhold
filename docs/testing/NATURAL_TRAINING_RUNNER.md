# Powtarzalna naturalna partia Treningu

`tools/run_natural_training.py` przygotowuje nową, niezmienną kopię źródeł i osiem zachowanych helperów scenariusza. To pełna świeża gospodarka: Przesmyk/12345, rzeczywiste wydobycie, produkcja i cztery opłacone miecze, Broń punktu na przedpolu oraz jawny grupowy Atak na widocznych wrogów. Scenariusz sprawdza odczyt uzbrojonej armii i końcowego wyniku. Parametry własnego Treningu pozostają900s/90s/fale1,2,3, czas1; nie są pomiarem Castle Story ani gwarancją wygranej.

Z katalogu `D:\GoDot\blockhold` w PowerShell:

```powershell
$py = 'C:\Users\MSI\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe'
$godot = 'D:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe'
& $py -X utf8 -B tools/run_natural_training.py --manifest output/reset29-current611-military-move-manifest.json --name moja-partia-cpu-01 --renderer cpu --godot $godot
```

Dla osobnej partii renderowanej zmień nazwę na `moja-partia-gpu-01` i renderer na `gpu`. GPU czeka na wspólną blokadę `Local\Blockhold.Regression.DesktopGpu.v1`, używaną także przez regresję i eksport. CPU nie przejmuje blokady pulpitu. Pełna partia trwa około23 minut czasu gry; domyślny limit procesu wynosi3000 sekund czasu rzeczywistego. Timeout kończy własny proces przed zwolnieniem blokady; nie oznacza PASS.

Każde uruchomienie wymaga nowej nazwy. Istniejący katalog i jego wyniki zostają zachowane. Kopia oraz wszystkie logi, prywatne zapisy, raporty i ewentualne obrazy trafiają do `.godot/natural-training/NAZWA`. Narzędzie używa oddzielnych APPDATA i LOCALAPPDATA; nie korzysta z zapisów użytkownika. `output/result.json` wewnątrz tej kopii powstaje po terminalnym przebiegu i powtórnym sprawdzeniu hashy. Wynik zawiera renderer, zakres źródeł i rzeczywiste dane partii. Przegrana ma `passed=false` i kod1; wyjątek/timeout zachowuje `controller-error.json` oraz częściowe logi.

`--prepare-only` przygotowuje i sprawdza kopię bez uruchamiania Godota. Taki katalog nie ma wyniku PASS i nie należy nadawać mu nazwy planowanego późniejszego przebiegu. Manifest musi odpowiadać aktualnym źródłom; po zmianach kodu wybierz nowy zatwierdzony manifest, zamiast wyłączać sprawdzanie hashy.

Zachowany scenariusz znajduje się w `tools/playtests/natural_training`, wraz z `scenario.json` i hashami helperów. Plik `.gdignore` wyłącza jego import w głównym projekcie; launcher kopiuje wyłącznie osiem wskazanych helperów do właściwego katalogu `diagnostics` odizolowanego projektu. Przygotowanie nie zmienia źródeł gry ani rejestru natywnych testów. Helpery i launcher są oddzielnie identyfikowane w dowodzie. Dwanaście testów Python sprawdza izolację, brak nadpisania, zmianę źródeł/helperów, ścisły warunek zwycięstwa, prywatne profile i zwolnienie blokady po timeout; nie zastępują prawdziwej partii.

Wynik CPU609187/0 i6/6 stanowi historyczny dowód tej strategii; świeżeCPU611 iGPU611 mają własne raporty. Renderowany przebieg również wymaga obejrzenia zapisanych PNG. Observer chwilowo ukrywa HUD na obrazach formacji, więc te kadry nie potwierdzają czytelności całego interfejsu. Naturalna partia, funkcjonalny smoke samodzielnego eksportu i pełna macierz regresji pozostają odrębnymi odbiorami.
