& './tests/run_regression.ps1' -Godot 'D:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' -Group headless -Test 'game_command_test.gd' -TimeoutSeconds 900 -GpuLockTimeoutSeconds 1800 -Report 'output/reset48-main-production-quantity-headless-parts/001-game_command_test.json'
exit $LASTEXITCODE
