& './tests/run_regression.ps1' -Godot 'D:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' -Group headless -Test 'natural_first_defender_test.gd' -TimeoutSeconds 1200 -GpuLockTimeoutSeconds 1800 -Report 'output/reset51-sandbox-natural-current-headless-parts/001-natural_first_defender_test.json'
exit $LASTEXITCODE
