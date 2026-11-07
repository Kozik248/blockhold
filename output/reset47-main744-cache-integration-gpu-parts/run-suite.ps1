& './tests/run_regression.ps1' -Godot 'D:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' -Group gpu -Test 'unit_order_input_test.gd' -TimeoutSeconds 900 -GpuLockTimeoutSeconds 1800 -Report 'output/reset47-main744-cache-integration-gpu-parts/003-unit_order_input_test.json'
exit $LASTEXITCODE
