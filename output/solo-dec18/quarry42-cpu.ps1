$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath .).Path
if ($root -ne 'D:\GoDot\blockhold') {throw 'Expected project root'}
$engine='D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
$dir='output/solo-dec18'
$old='output/solo-dec17'
$env:PYTHONUTF8='1'
$env:PYTHONDONTWRITEBYTECODE='1'
$OutputEncoding=[Text.UTF8Encoding]::new($false)
& python -B -X utf8 tools/run_natural_training.py --source ".godot/solo-dec18-quarry1" --manifest "$dir/sources-quarry1.json" --name "solo-dec18-cpu42" --renderer cpu --godot $engine --seed 42
Write-Host "END Training cpu exit=$LASTEXITCODE"