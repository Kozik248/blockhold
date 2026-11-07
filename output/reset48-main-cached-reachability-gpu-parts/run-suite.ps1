& './tests/run_regression.ps1' -Godot 'D:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' -Group gpu -Test 'attack_navigation_wait_render_test.gd' -TimeoutSeconds 900 -GpuLockTimeoutSeconds 1800 -Report 'output/reset48-main-cached-reachability-gpu-parts/002-attack_navigation_wait_render_test.json'
exit $LASTEXITCODE
