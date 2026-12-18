# Lokalny eksport Windows x86_64

## Uruchomienie gry

Ostatni opisany pakiet to [windows-solo-wave-guide](../../output/builds/windows/windows-solo-wave-guide/windows-solo-wave-guide.zip). Rozpakuj cały katalog i uruchom [Blockhold.exe](../../output/builds/windows/windows-solo-wave-guide/game/Blockhold.exe) obok pliku `Blockhold.pck`. Pakiet jest dostępny lokalnie.

[Manifest wydania](../../output/builds/windows/windows-solo-wave-guide/build-manifest.json) zawiera wyniki 608 kontroli CPU i 649 GPU, audyt PCK i klatki startowe. Wyniki dotyczą tej konkretnej kompilacji. Pełne rozgrywki i sprawdzenie na drugim komputerze pozostają osobnymi zadaniami.

## Nowa kompilacja

Potrzebujesz Pythona, edytora Godot i zgodnych szablonów Windows x86_64. Ustaw `GODOT_BIN` na ścieżkę do edytora. Przygotuj raport z zakończonej [regresji](../testing/REGRESSION.md) zawierający `source_sha256` albo użyj [manifestu źródeł ostatniego pakietu](../../output/windows-solo-wave-guide-source.json), jeśli pliki wciąż są identyczne.

W PowerShell, z katalogu projektu, uruchom poniższe polecenia. W razie zmiany kodu przypisz do `$manifest` ścieżkę do nowego raportu. Skrypt porównuje pliki z manifestem przed budowaniem.

```powershell
$manifest = 'output/windows-solo-wave-guide-source.json'
$name = 'windows-' + [guid]::NewGuid().ToString('N')
$toolchain = "output/builds/$name-toolchain.json"
python tools/prepare_windows_release.py --engine "$env:GODOT_BIN" --output $toolchain
if ($LASTEXITCODE -ne 0) { throw 'Błąd przygotowania eksportu' }
python tools/build_windows_release.py --source . --manifest $manifest --toolchain $toolchain --name $name --smoke
if ($LASTEXITCODE -ne 0) { throw 'Błąd eksportu lub testów pakietu' }
```

Jeśli szablony są w innym katalogu, dodaj `--templates` ze ścieżką do pierwszego polecenia Python. [Skrypt przygotowawczy](../../tools/prepare_windows_release.py) korzysta z osobnych ustawień edytora. [Skrypt eksportu](../../tools/build_windows_release.py) wymaga nowej nazwy dla każdego przebiegu.

Opcja `--smoke` uruchamia testy CPU i GPU osobnego pakietu kontrolnego oraz sprawdza start zwykłej gry. Testy GPU korzystają ze wspólnej blokady pulpitu. W katalogu `output/builds/windows/<nazwa>/` znajdziesz grę, ZIP i `build-manifest.json`. Sprawdź końcowy stan `export_and_runtime_smoke_passed`. Eksport pozostaje lokalny.

[Historia pakietów i pomiarów](../archive/WINDOWS_RELEASE_2026.md)
