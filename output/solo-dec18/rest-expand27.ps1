$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath .).Path
if ($root -ne 'D:\GoDot\blockhold') {throw 'Expected project root'}
$engine='D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
$dir='output/solo-dec18'
$old='output/solo-dec17'
$env:PYTHONUTF8='1'
$env:PYTHONDONTWRITEBYTECODE='1'
$OutputEncoding=[Text.UTF8Encoding]::new($false)

$snap="$root/.godot/solo-dec18-expand27"
$m=Get-Content "$dir/sources-expand27.json" -Raw | ConvertFrom-Json
function Invoke-VerifiedSoloGroup([string]$tag,[string]$group,[string[]]$names,[int]$limit=900) {
 $path="$root/$dir/$tag.json"
 if (Test-Path -LiteralPath $path) {throw "Report already exists"}
 Write-Host "START $tag $($names.Count) $(Get-Date -Format o)"
 & "$snap/tests/run_regression.ps1" -Godot $engine -Group $group -Test $names -TimeoutSeconds $limit -Report $path
 $code=$LASTEXITCODE
 $r=Get-Content -LiteralPath $path -Raw | ConvertFrom-Json
 if ($r.completed -ne $names.Count -or $r.source_changed -ne $false) {throw "Incomplete or changed $tag"}
 Write-Host "END $tag passed=$($r.passed) failed=$($r.failed) exit=$code"
}

$long=@('large_world_test.gd','extreme_performance_test.gd','natural_economy_twenty_seed_test.gd','natural_archipelago_twenty_seed_test.gd','natural_first_defender_test.gd')
$long=@('natural_economy_twenty_seed_test.gd','natural_archipelago_twenty_seed_test.gd','natural_first_defender_test.gd','large_world_test.gd','extreme_performance_test.gd')
$cpu=(Get-Content "$dir/expand27-cpu.json" -Raw|ConvertFrom-Json).results.test
$gpu=(Get-Content "$dir/expand27.json" -Raw|ConvertFrom-Json).results.test
$rest=@($m.cpu_tests|Where-Object {$_ -notin $cpu -and $_ -notin $long})
$render=@($m.gpu_tests|Where-Object {$_ -notin $gpu})
if($rest.Count -ne 365 -or $render.Count -ne 154){throw 'coverage'}
Invoke-VerifiedSoloGroup expand27-long long $long 3600
Invoke-VerifiedSoloGroup expand27-rest headless $rest
while((Get-Process -Id 49056 -ErrorAction Ignore) -and (Get-Process -Id 49056 -ErrorAction Ignore).StartTime.ToString('yyyyMMddHHmmss') -eq '20261227231556'){Start-Sleep -Seconds 30}
Invoke-VerifiedSoloGroup expand27-render gpu $render
