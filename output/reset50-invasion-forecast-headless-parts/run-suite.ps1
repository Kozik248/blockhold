& './tests/run_regression.ps1' -Godot 'D:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' -Group headless -Test 'invasion_profile_world_test.gd' -TimeoutSeconds 900 -GpuLockTimeoutSeconds 1800 -Report 'output/reset50-invasion-forecast-headless-parts/004-invasion_profile_world_test.json'
exit $LASTEXITCODE
