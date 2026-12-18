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
target=root/'.godot'/'solo-dec18-checkgpu'
alltests=sorted(p.name for p in (root/'tests').glob('*_test.gd'))
gpu=gpu_suite_names((root/'tests/run_regression.ps1').read_text('utf-8-sig'))
assert not gpu-set(alltests)
baseline=dict(source_sha256=sources(root),cpu_tests=[t for t in alltests if t not in gpu])
m=prepare_snapshot(root,baseline,target)
m['gpu_tests']=sorted(gpu)
assert sources(target)==baseline['source_sha256']
atomic_json(out/'sources-checkgpu.json',m)
print('frozen',len(alltests),len(gpu),flush=True)
proof=import_runtime(engine,target,target/'.godot/profiles/import',out/'import-checkgpu.log')
assert sources(target)==baseline['source_sha256']
atomic_json(out/'import-checkgpu.json',proof)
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

$snap="$root/.godot/solo-dec18-checkgpu"
$m=Get-Content "$dir/sources-checkgpu.json" -Raw | ConvertFrom-Json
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

$existing=Get-Content "$dir/seed42-gpu-owner.json" -Raw|ConvertFrom-Json
$owner=Get-Process -Id $existing.Id -ErrorAction SilentlyContinue
if ($owner -and $owner.Path -eq $existing.Path -and $owner.StartTime.Ticks -eq ([datetime]$existing.StartTime).Ticks) {
 Write-Host "Waiting for existing GPU process $($owner.Id)"
 $owner.WaitForExit()
}
if (!(Test-Path "$root/.godot/solo-dec18-stand2/.godot/natural-training/solo-dec18-gpu42/output/result.json")){throw 'Training result missing'}
$focus=@('compact_unit_hud_render_test.gd','siege_map_economy_render_test.gd','siege_map_render_test.gd','ui_scale_settings_render_test.gd','multistorey_build_render_test.gd','production_policy_input_test.gd','production_queue_input_test.gd','equipping_traffic_render_test.gd','idle_return_rearm_render_test.gd','military_traffic_siding_render_test.gd')
$rest=@($m.gpu_tests|Where-Object {$_ -notin $focus})
if ($rest.Count -ne 146){throw 'Coverage changed'}
Invoke-VerifiedSoloGroup priority-gpu gpu $focus
& python -B -X utf8 tools/build_windows_release.py --source . --manifest "$dir/sources-checkgpu.json" --toolchain output/reset18-reusable-release-toolchain.json --name windows-solo-workshops-dec18 --smoke
Write-Host "END export $LASTEXITCODE"
Invoke-VerifiedSoloGroup other-gpu gpu $rest
Write-Host "DONE $(Get-Date -Format o)"