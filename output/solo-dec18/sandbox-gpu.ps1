$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath .).Path
if ($root -ne 'D:\GoDot\blockhold') {throw 'Expected project root'}
$engine='D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
$dir='output/solo-dec18'
$old='output/solo-dec17'
$env:PYTHONUTF8='1'
$env:PYTHONDONTWRITEBYTECODE='1'
$OutputEncoding=[Text.UTF8Encoding]::new($false)
$cases=@('manual_queue_input_test.gd','material_balance_render_test.gd','multistorey_build_render_test.gd','production_progress_render_test.gd','recipe_policy_render_test.gd','station_recipe_input_test.gd','station_recipe_render_test.gd','stock_summary_render_test.gd','ui_scale_settings_render_test.gd','work_diagnostics_input_test.gd','world_minimap_render_test.gd')
$report=Join-Path $root "$dir/sandbox-gpu.json"
if(Test-Path "$report"){throw "Report already exists"}
& ./.godot/solo-dec18-tower1/tests/run_regression.ps1 -Godot $engine -Group gpu -Test $cases -TimeoutSeconds 800 -Report $report