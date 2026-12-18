$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath .).Path
if ($root -ne 'D:\GoDot\blockhold') {throw 'Expected project root'}
$engine='D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
$dir='output/solo-dec17'
$old='output/solo-dec16-live'
$env:PYTHONUTF8='1'
$env:PYTHONDONTWRITEBYTECODE='1'
$OutputEncoding=[Text.UTF8Encoding]::new($false)
& python -B -X utf8 tools/run_natural_training.py --source ".godot/solo-dec17-mine1" --manifest "$dir/sources-mine1.json" --name "solo-dec17-gpu" --renderer gpu --godot $engine
Write-Host "END Training gpu exit=$LASTEXITCODE"