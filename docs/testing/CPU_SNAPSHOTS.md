# Izolowane kopie do testów CPU

[prepare_cpu_snapshot.py](../../tools/prepare_cpu_snapshot.py) przygotowuje nowy katalog wewnątrz `.godot/`. Kopiuje monitorowane źródła, pliki UID Godota i ikonę. Sprawdza sumy kontrolne i odwołania do UID. Nie uruchamia gry.

## Manifest z raportu CPU

Uruchom w PowerShell 7 z katalogu projektu. Wybierz zakończony [raport CPU](REGRESSION.md) zgodny z bieżącymi źródłami. Poniższy przykład korzysta z lokalnego raportu trzech testów profili. Skrypt przygotowujący kopię odrzuci niezgodność sum plików lub zestaw wymagający GPU.

```powershell
$report = Get-Content -Raw -LiteralPath 'output/solo-current-invasion-profiles-headless.json' | ConvertFrom-Json
if ($report.run_passed -ne $true -or $report.completed -ne $report.selected -or
    $report.source_changed -ne $false -or @($report.results | Where-Object renderer -ne 'headless').Count) {
    throw 'Wybierz zakończony, zgodny raport CPU'
}
$id = [guid]::NewGuid().ToString('N')
$manifest = "output/regression/$id/manifest.json"
New-Item -ItemType Directory -Path "output/regression/$id" | Out-Null
@{source_sha256 = $report.source_sha256; cpu_tests = @($report.results.test)} |
    ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $manifest -Encoding utf8
```

Dla [pełnej partii Treningu](NATURAL_TRAINING_RUNNER.md) wystarczy tak przygotowany manifest. Jeśli potrzebujesz osobnej kopii do regresji CPU, wykonaj dodatkowo poniższe polecenie.

```powershell
python tools/prepare_cpu_snapshot.py --source . --baseline $manifest --destination ".godot/cpu-$id"
```

Przygotowanie wymaga nowej ścieżki. Parametr `--test` można powtarzać, wybierając podzbiór zestawów z manifestu. Testy GPU są rozpoznawane według rejestru w [skrypcie regresji](../../tests/run_regression.ps1).

[Historia walidacji UID](../../output/reset27-cpu-snapshot-uid-acceptance.json) · [Próby oddzielenia GPU](../../output/reset27-cpu-policy-acceptance.json) · [Pomiar cykli menu](../../output/reset27-menu-cycles-cpu-acceptance.json)
