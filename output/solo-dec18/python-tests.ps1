$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath .).Path
if ($root -ne 'D:\GoDot\blockhold') {throw 'Expected project root'}
$engine='D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
$dir='output/solo-dec18'
$old='output/solo-dec17'
$env:PYTHONUTF8='1'
$env:PYTHONDONTWRITEBYTECODE='1'
$OutputEncoding=[Text.UTF8Encoding]::new($false)
& python -B -X utf8 -m unittest discover -s tests -p 'test_*.py'
Write-Host "Python exit=$LASTEXITCODE"
exit $LASTEXITCODE