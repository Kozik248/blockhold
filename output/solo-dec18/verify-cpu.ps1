$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath .).Path
if ($root -ne 'D:\GoDot\blockhold') {throw 'Expected project root'}
$engine='D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
$dir='output/solo-dec18'
$old='output/solo-dec17'
$env:PYTHONUTF8='1'
$env:PYTHONDONTWRITEBYTECODE='1'
$OutputEncoding=[Text.UTF8Encoding]::new($false)
@'
from pathlib import Path
import sys,json
sys.path.insert(0,'tools')
from run_checkpointed_regression import sources,normalized,atomic_json
root=Path.cwd()
out=root/'output/solo-dec18'
old=root/'output/solo-dec17'
read=lambda p: json.loads(p.read_text('utf-8-sig'))
m=read(old/'sources-solo1.json')
expected=normalized(m['source_sha256'])

from prepare_cpu_snapshot import prepare_snapshot, gpu_suite_names
from build_windows_release import import_runtime
engine=Path('D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe')
target=root/'.godot'/'solo-dec18-checkcpu'
alltests=sorted(p.name for p in (root/'tests').glob('*_test.gd'))
gpu=gpu_suite_names((root/'tests/run_regression.ps1').read_text('utf-8-sig'))
assert not gpu-set(alltests)
baseline=dict(source_sha256=sources(root),cpu_tests=[t for t in alltests if t not in gpu])
m=prepare_snapshot(root,baseline,target)
m['gpu_tests']=sorted(gpu)
assert sources(target)==baseline['source_sha256']
atomic_json(out/'sources-checkcpu.json',m)
print('frozen',len(alltests),len(gpu),flush=True)
proof=import_runtime(engine,target,target/'.godot/profiles/import',out/'import-checkcpu.log')
assert sources(target)==baseline['source_sha256']
atomic_json(out/'import-checkcpu.json',proof)
print('imported',flush=True)
'@ | python -B -
if ($LASTEXITCODE -ne 0) {throw 'Python failed'}
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath .).Path
if ($root -ne 'D:\GoDot\blockhold') {throw 'Expected project root'}
$engine='D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
$dir='output/solo-dec18'
$old='output/solo-dec17'
$env:PYTHONUTF8='1'
$env:PYTHONDONTWRITEBYTECODE='1'
$OutputEncoding=[Text.UTF8Encoding]::new($false)

$snap="$root/.godot/solo-dec18-checkcpu"
$m=Get-Content "$dir/sources-checkcpu.json" -Raw | ConvertFrom-Json
$q=Get-Content "$dir/sources-quarry1.json" -Raw|ConvertFrom-Json
foreach($e in $q.source_sha256.PSObject.Properties){if ($m.source_sha256.($e.Name) -ne $e.Value){throw "Different source: $($e.Name)"}}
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
$doneReport=Get-Content "$dir/quarry1.json" -Raw|ConvertFrom-Json
if (!$doneReport.run_passed -or $doneReport.source_changed -or $doneReport.completed -ne 2){throw 'Missing quarry baseline'}
$done=$doneReport.results.test
$focus=@('combat_poc_test.gd','threat_poc_test.gd','wave_director_test.gd','siege_pathfinder_test.gd','melee_hostile_transit_physics_test.gd','equipping_traffic_physics_test.gd','idle_return_rearm_physics_test.gd','military_traffic_siding_physics_test.gd','multistorey_build_physics_test.gd','invasion_waves_test.gd','hold_position_physics_test.gd','hold_ranged_physics_test.gd')
$rest=@($m.cpu_tests|Where-Object {$_ -notin $done -and $_ -notin $long -and $_ -notin $focus})
if ($rest.Count -ne 353){throw 'Coverage changed'}
Invoke-VerifiedSoloGroup priority-cpu headless $focus
Invoke-VerifiedSoloGroup all-long long $long 3600
Invoke-VerifiedSoloGroup other-cpu headless $rest
Write-Host "DONE $(Get-Date -Format o)"