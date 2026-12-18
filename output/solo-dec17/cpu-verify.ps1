$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath .).Path
if ($root -ne 'D:\GoDot\blockhold') {throw 'Expected project root'}
$engine='D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
$dir='output/solo-dec17'
$old='output/solo-dec16-live'
$env:PYTHONUTF8='1'
$env:PYTHONDONTWRITEBYTECODE='1'
$OutputEncoding=[Text.UTF8Encoding]::new($false)
$cases=@('agent_gravity_test.gd','marker_crew_checkpoint_physics_test.gd','task_marker_assignment_test.gd','map_generate_project_test.gd','stockpile_reroute_test.gd','blueprint_library_physics_test.gd','construction_loose_resource_physics_test.gd','deconstruction_test.gd','warehouse_occupied_delivery_physics_test.gd','marker_worker_limit_physics_test.gd','idle_return_rearm_physics_test.gd','group_planning_budget_physics_test.gd')
$report=Join-Path $root "$dir/solo-cpu.json"
if(Test-Path "$report"){throw "Report already exists"}
& ./.godot/solo-dec17-ore2/tests/run_regression.ps1 -Godot $engine -Group headless -Test $cases -TimeoutSeconds 700 -Report $report
if(!(Test-Path $report)){throw 'Missing CPU result'}
Write-Host "CPU regression $LASTEXITCODE"
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath .).Path
if ($root -ne 'D:\GoDot\blockhold') {throw 'Expected project root'}
$engine='D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
$dir='output/solo-dec17'
$old='output/solo-dec16-live'
$env:PYTHONUTF8='1'
$env:PYTHONDONTWRITEBYTECODE='1'
$OutputEncoding=[Text.UTF8Encoding]::new($false)
& python -B -X utf8 tools/run_natural_training.py --source ".godot/solo-dec17-solo1" --manifest "$dir/sources-solo1.json" --name "solo-dec17-cpu" --renderer cpu --godot $engine
Write-Host "END Training cpu exit=$LASTEXITCODE"