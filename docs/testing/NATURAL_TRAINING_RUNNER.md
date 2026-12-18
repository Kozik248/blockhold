# Pełna partia Treningu

[run_natural_training.py](../../tools/run_natural_training.py) sprawdza grę na Przesmyku. Domyślne ziarno to `12345`. Dodaj np. `--seed 42`, aby rozegrać partię na innym terenie. Dozwolone są liczby od 1 do 2147483647. Test porównuje ziarno w uruchomionej grze z wybranym i wymaga zwycięstwa na wskazanej mapie. Cywile wydobywają surowce i wytwarzają wyposażenie dla czterech obrońców. Scenariusz wydaje grupie rozkazy obrony i ataku na widocznych wrogów. Sprawdza też odczyt zapisu po uzbrojeniu oddziału i po zakończeniu partii.

W PowerShell przygotuj [manifest z raportu CPU](CPU_SNAPSHOTS.md). W tej samej sesji ustaw `GODOT_BIN` na ścieżkę do Godota. Wybierz `cpu` lub `gpu` i wykonaj cały blok dla każdej nowej próby.

```powershell
$renderer = 'cpu'
$name = 'training-' + [guid]::NewGuid().ToString('N')
python -X utf8 -B tools/run_natural_training.py --manifest $manifest --name $name --renderer $renderer --godot "$env:GODOT_BIN"
```

Program tworzy odizolowaną kopię w `.godot/natural-training/<nazwa>/`. Weryfikuje osiem plików [scenariusza](../../tools/playtests/natural_training/scenario.json), a logi i zapisy umieszcza w osobnym profilu. GPU korzysta ze [wspólnej blokady pulpitu](GPU_REGRESSION_SERIALIZATION.md). Domyślny limit procesu wynosi 3000 sekund.

Przełącznik `--prepare-only` kończy pracę po przygotowaniu kopii. Pełny przebieg ma własny raport `output/result.json` wewnątrz kopii. Sprawdź wynik końcowy i stan źródeł. W próbie GPU obejrzyj też obrazy. Na ujęciach formacji HUD jest chwilowo ukryty, więc czytelność interfejsu wymaga oddzielnej kontroli.
