& './tests/run_regression.ps1' -Godot 'D:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' -Group gpu -Test 'group_planning_budget_render_test.gd' -TimeoutSeconds 900 -GpuLockTimeoutSeconds 1800 -Report 'output/reset47-main744-refresh-pass-integration-gpu-parts/001-group_planning_budget_render_test.json'
exit $LASTEXITCODE
