& './tests/run_regression.ps1' -Godot 'D:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' -Group headless -Test 'combat_group_contact_physics_test.gd' -TimeoutSeconds 900 -GpuLockTimeoutSeconds 1800 -Report 'output/reset48-main-attack-actor-lifecycle-headless-parts/003-combat_group_contact_physics_test.json'
exit $LASTEXITCODE
