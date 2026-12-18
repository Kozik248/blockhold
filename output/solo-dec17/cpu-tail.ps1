$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath .).Path
if ($root -ne 'D:\GoDot\blockhold') {throw 'Expected project root'}
$engine='D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
$dir='output/solo-dec17'
$old='output/solo-dec16-live'
$env:PYTHONUTF8='1'
$env:PYTHONDONTWRITEBYTECODE='1'
$OutputEncoding=[Text.UTF8Encoding]::new($false)
$snap="$root/.godot/solo-dec16-live-cpu2"
$m=Get-Content "$old/sources-v2.json" -Raw | ConvertFrom-Json
$long=@('large_world_test.gd','extreme_performance_test.gd','natural_economy_twenty_seed_test.gd','natural_archipelago_twenty_seed_test.gd','natural_first_defender_test.gd')
$done=foreach($name in 'focused-cpu-v2','remaining-cpu-v2'){(Get-Content "$old/$name.json" -Raw|ConvertFrom-Json).results.test}
$rest=@($m.cpu_tests|Where-Object {$_ -notin $done -and $_ -notin $long})
if ($rest.Count -ne 107 -or $done.Count -ne 260 -or (Test-Path "$old/long-v2.json")) {throw 'Coverage changed'}
function Invoke-SoloSuites([string]$tag,[string]$group,[string[]]$names,[int]$limit=900) {
 $path="$root/$dir/$tag.json"
 if (Test-Path -LiteralPath $path) {throw "Report already exists"}
 Write-Host "START $tag $($names.Count) $(Get-Date -Format o)"
 & "$snap/tests/run_regression.ps1" -Godot $engine -Group $group -Test $names -TimeoutSeconds $limit -Report $path
 $code=$LASTEXITCODE
 $r=Get-Content -LiteralPath $path -Raw | ConvertFrom-Json
 if ($r.completed -ne $names.Count -or $r.source_changed -ne $false) {throw "Incomplete or changed $tag"}
 Write-Host "END $tag passed=$($r.passed) failed=$($r.failed) exit=$code"
}
Invoke-SoloSuites continued-cpu headless $rest
Invoke-SoloSuites continued-long long $long 3600
Write-Host "DONE $(Get-Date -Format o)"
