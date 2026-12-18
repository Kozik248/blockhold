$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath .).Path
if ($root -ne 'D:\GoDot\blockhold') {throw 'Expected project root'}
$engine='D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
$dir='output/solo-dec18'
$old='output/solo-dec17'
$env:PYTHONUTF8='1'
$env:PYTHONDONTWRITEBYTECODE='1'
$OutputEncoding=[Text.UTF8Encoding]::new($false)
$cases=@('idle_return_rearm_render_test.gd','equipping_traffic_render_test.gd','military_traffic_siding_render_test.gd')
$report=Join-Path $root "$dir/equipment-gpu.json"
if(Test-Path "$report"){throw "Report already exists"}
& ./.godot/solo-dec18-stand2/tests/run_regression.ps1 -Godot $engine -Group gpu -Test $cases -TimeoutSeconds 700 -Report $report
if (!(Test-Path $report)) {throw 'No equipment report'}
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath .).Path
if ($root -ne 'D:\GoDot\blockhold') {throw 'Expected project root'}
$engine='D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
$dir='output/solo-dec18'
$old='output/solo-dec17'
$env:PYTHONUTF8='1'
$env:PYTHONDONTWRITEBYTECODE='1'
$OutputEncoding=[Text.UTF8Encoding]::new($false)
& python -B -X utf8 tools/run_natural_training.py --source ".godot/solo-dec18-stand2" --manifest "$dir/sources-stand2.json" --name "solo-dec18-gpu42" --renderer gpu --godot $engine --seed 42
Write-Host "END Training gpu exit=$LASTEXITCODE"