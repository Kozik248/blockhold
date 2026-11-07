& './tests/run_regression.ps1' -Godot 'D:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' -Group gpu -Test 'invasion_profile_flow_test.gd' -TimeoutSeconds 900 -GpuLockTimeoutSeconds 1800 -Report 'output/reset50-invasion-menu-gpu-parts/001-invasion_profile_flow_test.json'
exit $LASTEXITCODE
