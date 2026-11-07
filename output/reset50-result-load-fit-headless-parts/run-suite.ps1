& './tests/run_regression.ps1' -Godot 'D:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' -Group headless -Test 'game_flow_test.gd' -TimeoutSeconds 900 -GpuLockTimeoutSeconds 1800 -Report 'output/reset50-result-load-fit-headless-parts/002-game_flow_test.json'
exit $LASTEXITCODE
