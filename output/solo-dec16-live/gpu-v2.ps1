$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath .).Path
if ($root -ne 'D:\GoDot\blockhold') {throw 'Expected project root'}
$engine='D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
$dir='output/solo-dec16-live'
$manifest="$root/$dir/sources-v2.json"
$m=Get-Content -LiteralPath $manifest -Raw | ConvertFrom-Json
$env:PYTHONDONTWRITEBYTECODE='1'
$env:PYTHONUTF8='1'
function Invoke-SoloSuites([string]$tag,[string]$group,[string[]]$names,[int]$limit=900) {
 $path="$root/$dir/$tag.json"
 if ((Test-Path -LiteralPath $path) -or $names.Count -lt 1) {throw "Invalid run $tag"}
 Write-Host "START $tag $($names.Count) $(Get-Date -Format o)"
 & "$snap/tests/run_regression.ps1" -Godot $engine -Group $group -Test $names -TimeoutSeconds $limit -Report $path
 $code=$LASTEXITCODE
 $r=Get-Content -LiteralPath $path -Raw | ConvertFrom-Json
 if ($r.completed -ne $names.Count -or $r.source_changed -ne $false) { throw "Incomplete run or changed inputs $tag" }
 Write-Host "END $tag passed=$($r.passed) failed=$($r.failed) exit=$code"
}
function Invoke-SoloTraining([string]$kind) {
 Write-Host "TRAINING $kind $(Get-Date -Format o)"
 & python -B -X utf8 tools/run_natural_training.py --source . --manifest $manifest --name "solo-dec16-v2-$kind" --renderer $kind --godot $engine
 Write-Host "END Training $kind exit=$LASTEXITCODE"
}
$snap="$root/.godot/solo-dec16-live-v2"
$focus=@('production_policy_input_test.gd','first_game_help_input_test.gd')
$rest=@($m.gpu_tests | Where-Object {$_ -notin $focus})
if ($focus.Count+$rest.Count -ne $m.gpu_tests.Count) {throw 'Coverage mismatch'}
$until=(Get-Date).AddMinutes(6)
do {
 $r=Get-Content "$dir/focused-gpu-v2.json" -Raw | ConvertFrom-Json
 if ($r.completed -eq $r.selected) {break}
 Start-Sleep -Seconds 5
} while ((Get-Date) -lt $until)
if ($r.completed -ne 3 -or $r.source_changed -ne $false -or @($r.results | Where-Object test -in $focus).Count -ne 2) {throw 'Incomplete focused GPU run'}
Write-Host "WINDOWS EXPORT $(Get-Date -Format o)"
& python -B -X utf8 tools/build_windows_release.py --source . --manifest $manifest --toolchain output/reset18-reusable-release-toolchain.json --name windows-solo-stock-defense-dec16 --smoke
Write-Host "END Windows exit=$LASTEXITCODE"
Invoke-SoloTraining gpu
Invoke-SoloSuites remaining-gpu-v2 gpu $rest
Write-Host "DONE GPU $(Get-Date -Format o)"
