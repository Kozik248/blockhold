# Wybrane testy CPU

[run_fast_ci.ps1](../../tools/run_fast_ci.ps1) importuje projekt i uruchamia zestawy wymienione w zmiennej `$selected`. Pełna lista w skrypcie jest źródłem prawdy o zakresie tej próby.

W katalogu projektu uruchom PowerShell 7.2 lub nowszy. Podaj ścieżkę do edytora Godot zgodnego z `$ExpectedEngineVersion` w skrypcie. Domyślna wersja to `4.8.stable.official.6b1d9928d`, czyli wydanie ze strony Godota. Dla edytora ze Steama podaj w `-ExpectedEngineVersion` wynik polecenia `godot --version`. Jeśli masz ustawioną zmienną `GODOT_BIN`, wystarczy poniższe polecenie.

```powershell
./tools/run_fast_ci.ps1
```

Możesz też podać ścieżkę przez `-Godot`. Skrypt sprawdza wersję przed importem. Domyślny limit pojedynczego zestawu to 300 sekund. Zmienisz go parametrem `-TimeoutSeconds`.

Każda próba ma osobny katalog `output/ci/<id>/`. Sprawdź `import.log`, pełny raport `regression.json` i podsumowanie `summary.json`. Przy błędzie importu raporty mogą jeszcze nie istnieć. Profile importu i testów są odizolowane od zapisów gracza.

[Workflow GitHub Actions](../../.github/workflows/fast-cpu.yml) uruchamia się ręcznie na własnym komputerze wykonawczym z etykietami `self-hosted`, `Windows`, `X64` i `blockhold`. Wymaga PowerShell oraz `GODOT_BIN`. Nie publikuje wyników.

[Pozostałe grupy testów](REGRESSION.md) · [Historia zmian zakresu CI](../archive/CI_FAST_2026.md)
