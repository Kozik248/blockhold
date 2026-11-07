& './tests/run_regression.ps1' -Godot 'D:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' -Group headless -Test 'tutorial_progress_test.gd' -TimeoutSeconds 900 -GpuLockTimeoutSeconds 1800 -Report 'output/reset51-sandbox-guide-headless-parts/001-tutorial_progress_test.json'
exit $LASTEXITCODE
