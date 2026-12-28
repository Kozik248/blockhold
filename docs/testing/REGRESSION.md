# Testy Blockhold

## Jednym kliknięciem

Kliknij dwukrotnie [TESTY.cmd](../../TESTY.cmd) i wybierz zestaw. Potrzebny jest tylko Git. Skrypt pobiera zmiany z `main`, a przy pierwszym uruchomieniu także Godot 4.8 i w razie potrzeby PowerShell 7 do `%LOCALAPPDATA%\BlockholdTesty`. Potem importuje projekt i uruchamia testy. Wyniki zapisuje w `output/testy`, robi z nich commit i wysyła lokalny `main` na GitHub.

Opcja 1 uruchamia szybki zestaw oraz testy z listy [testy_zalecane.txt](../../tools/testy_zalecane.txt). Uaktualniaj ją razem ze zmianami w kodzie.

## Ręcznie

Uruchamiaj polecenia z katalogu projektu w PowerShell 7.2 lub nowszym. Zaimportuj projekt w Godot 4.8. Ustaw `GODOT_BIN` na pełną ścieżkę do edytora. Jeżeli masz polecenie `godot` w PATH, użyj poniższego przykładu.

```powershell
$env:GODOT_BIN = (Get-Command godot -ErrorAction Stop).Source
```

## Wybór testów

Na początek możesz uruchomić [wybrane testy CPU z importem](CI_FAST.md). Do sprawdzania konkretnych zmian służy [run_regression.ps1](../../tests/run_regression.ps1). Przykładowa próba profili Invasion zapisuje osobny raport przy każdym uruchomieniu.

```powershell
$id = [guid]::NewGuid().ToString('N')
./tests/run_regression.ps1 -Godot $env:GODOT_BIN -Group headless -Test invasion_profile_values_test.gd,invasion_profile_flow_test.gd,invasion_profile_world_test.gd -Report "output/regression/$id/profiles.json"
```

Aby uruchomić całą grupę, wybierz wartość `$group` i wykonaj poniższy blok.

```powershell
$group = 'headless'
$limit = if ($group -in 'long','all') { 3600 } else { 900 }
$id = [guid]::NewGuid().ToString('N')
./tests/run_regression.ps1 -Godot $env:GODOT_BIN -Group $group -TimeoutSeconds $limit -Report "output/regression/$id/$group.json"
```

| Grupa | Zakres |
|---|---|
| `headless` | Zwykłe testy CPU, bez renderowania i długich zestawów |
| `gpu` | Testy wymagające renderowania |
| `long` | Długie próby gospodarki, dużych światów i wydajności |
| `all` | Wszystkie grupy w jednym przebiegu |

Parametr `-Test` zastępuje wybór plików według grupy. Test z listy GPU nadal uruchamia renderowanie, nawet przy `-Group headless`. Grupa `gpu` wymusza je również dla wskazanych testów CPU. Próby GPU uruchamiaj kolejno przez skrypt, który zakłada [blokadę pulpitu](GPU_REGRESSION_SERIALIZATION.md). Limit czasu dotyczy pojedynczego zestawu.

## Odczyt wyniku

Raport JSON aktualizuje się po każdym zestawie. Wynik końcowy wymaga `completed == selected`, `failed == 0`, `source_changed == false`, `run_passed == true` i kodu wyjścia 0. Puste pole `run_passed` oznacza wynik częściowy.

Skrypt tworzy osobny profil dla każdego zestawu. Logi i kopie obrazów znajdziesz w `.godot/regression/<run_id>/`. Testy mogą zastępować obrazy w głównym katalogu `output/`. Przy porównywaniu przebiegów używaj kopii przypisanych do konkretnego uruchomienia.

[Zachowanie obrazów](REGRESSION_ARTIFACTS.md) · [Spójność źródeł](REGRESSION_SOURCE_COHERENCE.md) · [Wznawianie prób](CHECKPOINTED_REGRESSION.md) · [Eksport Windows](../project/WINDOWS_RELEASE_EXPORT.md) · [Historia regresji](../archive/REGRESSION_2026.md)
