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
$snap="$root/.godot/solo-dec16-live-cpu2"
$ErrorActionPreference='Stop'
$env:PYTHONUTF8='1'
$OutputEncoding=[Text.UTF8Encoding]::new($false)
@'
import sys,json
from pathlib import Path
sys.dont_write_bytecode=True
sys.path.insert(0,'tools')
from prepare_cpu_snapshot import prepare_snapshot, sources, gpu_suite_names
from build_windows_release import import_runtime
from run_checkpointed_regression import atomic_json
root=Path.cwd()
engine=Path('D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe')
out=root/'output/solo-dec16-live'
target=root/'.godot'/'solo-dec16-live-cpu2'
alltests=sorted(p.name for p in (root/'tests').glob('*_test.gd'))
gpu=gpu_suite_names((root/'tests/run_regression.ps1').read_text('utf-8-sig'))
assert not gpu-set(alltests)
baseline=dict(source_sha256=sources(root),cpu_tests=[t for t in alltests if t not in gpu])
m=prepare_snapshot(root,baseline,target)
m['gpu_tests']=sorted(gpu)
assert sources(target)==baseline['source_sha256']==json.loads((out/'sources-v2.json').read_text('utf-8-sig'))['source_sha256']
atomic_json(out/'sources-cpu2.json',m)
print('frozen',len(alltests),len(gpu),flush=True)
proof=import_runtime(engine,target,target/'.godot/profiles/import',out/'import-cpu2.log')
assert sources(target)==baseline['source_sha256']
atomic_json(out/'import-cpu2.json',proof)
print('imported',flush=True)
'@ | python -
if ($LASTEXITCODE -ne 0) {throw 'Python failed'}
$focus=@('first_game_help_test.gd','production_policy_physics_test.gd','production_queue_hints_test.gd','tutorial_progress_test.gd','invasion_profile_values_test.gd','wave_director_test.gd','production_policy_test.gd','invasion_waves_test.gd','invasion_preparation_save_test.gd','invasion_profile_flow_test.gd','invasion_profile_world_test.gd')
$long=@('large_world_test.gd','extreme_performance_test.gd','natural_economy_twenty_seed_test.gd','natural_archipelago_twenty_seed_test.gd','natural_first_defender_test.gd')
$rest=@($m.cpu_tests | Where-Object {$_ -notin $focus -and $_ -notin $long})
if ($focus.Count+$rest.Count+$long.Count -ne $m.cpu_tests.Count) {throw 'Coverage mismatch'}
Invoke-SoloSuites focused-cpu-v2 headless $focus
Invoke-SoloTraining cpu
Invoke-SoloSuites remaining-cpu-v2 headless $rest
Invoke-SoloSuites long-v2 long $long 3600
Write-Host "DONE CPU $(Get-Date -Format o)"
