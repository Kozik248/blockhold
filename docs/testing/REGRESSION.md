# Testy Blockhold

## Jednym kliknięciem

Kliknij dwukrotnie [TESTY.cmd](../../TESTY.cmd). Potrzebny jest tylko Git. Skrypt pobiera zmiany z `main`, a przy pierwszym uruchomieniu także Godot 4.8 i w razie potrzeby PowerShell 7 do `%LOCALAPPDATA%\BlockholdTesty`. Bez wyboru po 15 sekundach ruszają wszystkie testy. Klawisz `2` uruchamia szybki zestaw oraz testy z listy [testy_zalecane.txt](../../tools/testy_zalecane.txt). Uaktualniaj ją razem ze zmianami w kodzie.

Testy działają [równolegle](#równolegle) i zajmują cały komputer, więc do końca najlepiej nic na nim nie robić. Klawisz `Q` kończy je wcześniej i zachowuje dotychczasowe wyniki. Na koniec skrypt robi commit wyników i wysyła go na `main`. Jeżeli zamkniesz okno w trakcie, zapisane do tej pory wyniki wyśle następne uruchomienie.

| W folderze `output/testy/<data>/` | Zawartość |
|---|---|
| `podsumowanie.txt` | Wynik, czas, testy niezaliczone i zaliczone dopiero przy powtórce |
| `raport.json` | Każda próba z powodem niepowodzenia, zużyciem procesora i pamięci oraz obciążenie komputera w czasie |
| `bledy/` | Logi nieudanych prób i ostatnie obrazy niezaliczonych testów GPU |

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

## Równolegle

[run_parallel_regression.ps1](../../tests/run_parallel_regression.ps1) uruchamia naraz tyle testów, ile pozwala komputer. Korzysta z niego `TESTY.cmd`. Uruchomiony ręcznie nie pobiera zmian i nie wysyła wyników.

```powershell
./tests/run_parallel_regression.ps1 -Godot $env:GODOT_BIN -ReportDir output/regression/wszystkie
./tests/run_parallel_regression.ps1 -Godot $env:GODOT_BIN -ReportDir output/regression/wybrane -Test invasion_profile_flow_test.gd,invasion_profile_world_test.gd
```

- **Kopia projektu.** Skrypt kopiuje projekt do `%ProgramData%\BlockholdTesty` i tam go importuje, więc testy nie zmieniają plików w repozytorium. Każda próba ma własny folder `output`, profil użytkownika i folder plików tymczasowych. Pozostałe foldery `res://` są wspólne, dlatego test może zapisywać tylko w `res://output` i `user://`.
- **Obciążenie.** Kolejny test startuje, dopóki procesor, karta graficzna i pamięć mają zapas. Progi są na początku skryptu. Okna testów GPU działają na ukrytych pulpitach i rysują najwyżej 60 klatek na sekundę, a w testach przyspieszających grę 80.
- **Zaliczenie.** Obowiązują te same zasady co w `run_regression.ps1`. Test niezaliczony jest powtarzany przy mniejszym obciążeniu, a test GPU także na zwykłym pulpicie i bez limitu klatek. Każdy ma najwyżej trzy próby. Test zaliczony dopiero przy powtórce jest wymieniony w podsumowaniu.
- **Czasy.** [parallel_regression_seconds.json](../../tests/parallel_regression_seconds.json) ustala kolejność i limity czasu. Nowego testu nie trzeba tam dopisywać. Limit przerywa tylko zawieszony test. Testy gry liczą czekanie w krokach fizyki, a nie na zegarze, więc na zajętym komputerze trwają dłużej, ale mają tyle samo czasu gry.
- **Podział.** Próby gospodarki na 20 światach są podzielone na 10 części, a próby startu mapy na 5. Zmienna `BLOCKHOLD_SEED_PART=2/10` wybiera co dziesiąty świat, zaczynając od drugiego.

## Odczyt wyniku

Raport JSON aktualizuje się po każdym zestawie. Wynik końcowy wymaga `completed == selected`, `failed == 0`, `source_changed == false`, `run_passed == true` i kodu wyjścia 0. Puste pole `run_passed` oznacza wynik częściowy.

`run_regression.ps1` tworzy osobny profil dla każdego zestawu. Logi i kopie obrazów znajdziesz w `.godot/regression/<run_id>/`. Testy mogą zastępować obrazy w głównym katalogu `output/`. Przy porównywaniu przebiegów używaj kopii przypisanych do konkretnego uruchomienia.

[Zachowanie obrazów](REGRESSION_ARTIFACTS.md) · [Spójność źródeł](REGRESSION_SOURCE_COHERENCE.md) · [Wznawianie prób](CHECKPOINTED_REGRESSION.md) · [Eksport Windows](../project/WINDOWS_RELEASE_EXPORT.md) · [Historia regresji](../archive/REGRESSION_2026.md)
