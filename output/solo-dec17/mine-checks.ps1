$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath .).Path
if ($root -ne 'D:\GoDot\blockhold') {throw 'Expected project root'}
$engine='D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
$dir='output/solo-dec17'
$old='output/solo-dec16-live'
$env:PYTHONUTF8='1'
$env:PYTHONDONTWRITEBYTECODE='1'
$OutputEncoding=[Text.UTF8Encoding]::new($false)
$cases=@('agent_gravity_test.gd','marker_activity_test.gd','marker_command_test.gd','marker_crew_checkpoint_test.gd','marker_crew_checkpoint_physics_test.gd','marker_filter_test.gd','marker_navigation_wait_test.gd','marker_staffing_test.gd','marker_worker_limit_test.gd','task_marker_assignment_test.gd','task_marker_worker_test.gd','game_command_test.gd','save_entities_test.gd','marker_activity_physics_test.gd','marker_filter_physics_test.gd','marker_staffing_physics_test.gd','marker_worker_limit_physics_test.gd')
$report=Join-Path $root "$dir/marker-regression.json"
if(Test-Path "$report"){throw "Report already exists"}
& ./.godot/solo-dec17-mine1/tests/run_regression.ps1 -Godot $engine -Group headless -Test $cases -TimeoutSeconds 500 -Report $report