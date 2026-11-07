& './tests/run_regression.ps1' -Godot 'D:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' -Group gpu -Test 'save_slot_details_render_test.gd' -TimeoutSeconds 900 -GpuLockTimeoutSeconds 1800 -Report 'output/reset51-authored-save-title-gpu-parts/002-save_slot_details_render_test.json'
exit $LASTEXITCODE
