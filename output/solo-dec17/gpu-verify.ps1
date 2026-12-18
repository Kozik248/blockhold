$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath .).Path
if ($root -ne 'D:\GoDot\blockhold') {throw 'Expected project root'}
$engine='D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
$dir='output/solo-dec17'
$old='output/solo-dec16-live'
$env:PYTHONUTF8='1'
$env:PYTHONDONTWRITEBYTECODE='1'
$OutputEncoding=[Text.UTF8Encoding]::new($false)
@'
from pathlib import Path
import sys,json
sys.path.insert(0,'tools')
from run_checkpointed_regression import sources,normalized,atomic_json
root=Path.cwd()
out=root/'output/solo-dec17'
old=root/'output/solo-dec16-live'
read=lambda p: json.loads(p.read_text('utf-8-sig'))
m=read(old/'sources-v2.json')
expected=normalized(m['source_sha256'])

from prepare_cpu_snapshot import prepare_snapshot, gpu_suite_names
from build_windows_release import import_runtime
engine=Path('D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe')
target=root/'.godot'/'solo-dec17-solo1'
alltests=sorted(p.name for p in (root/'tests').glob('*_test.gd'))
gpu=gpu_suite_names((root/'tests/run_regression.ps1').read_text('utf-8-sig'))
assert not gpu-set(alltests)
baseline=dict(source_sha256=sources(root),cpu_tests=[t for t in alltests if t not in gpu])
m=prepare_snapshot(root,baseline,target)
m['gpu_tests']=sorted(gpu)
assert sources(target)==baseline['source_sha256']
atomic_json(out/'sources-solo1.json',m)
print('frozen',len(alltests),len(gpu),flush=True)
proof=import_runtime(engine,target,target/'.godot/profiles/import',out/'import-solo1.log')
assert sources(target)==baseline['source_sha256']
atomic_json(out/'import-solo1.json',proof)
print('imported',flush=True)
'@ | python -B -
if ($LASTEXITCODE -ne 0) {throw 'Python failed'}

if($LASTEXITCODE -ne 0){throw 'snapshot'}
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath .).Path
if ($root -ne 'D:\GoDot\blockhold') {throw 'Expected project root'}
$engine='D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
$dir='output/solo-dec17'
$old='output/solo-dec16-live'
$env:PYTHONUTF8='1'
$env:PYTHONDONTWRITEBYTECODE='1'
$OutputEncoding=[Text.UTF8Encoding]::new($false)
$cases=@('blueprint_library_input_test.gd','idle_return_rearm_render_test.gd','marker_navigation_wait_physics_test.gd','map_generate_project_input_test.gd','natural_first_defender_render_test.gd')
$report=Join-Path $root "$dir/solo-gpu.json"
if(Test-Path "$report"){throw "Report already exists"}
& ./.godot/solo-dec17-solo1/tests/run_regression.ps1 -Godot $engine -Group gpu -Test $cases -TimeoutSeconds 900 -Report $report
if(!(Test-Path $report)){throw 'Missing GPU result'}
Write-Host "GPU regression $LASTEXITCODE"
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath .).Path
if ($root -ne 'D:\GoDot\blockhold') {throw 'Expected project root'}
$engine='D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
$dir='output/solo-dec17'
$old='output/solo-dec16-live'
$env:PYTHONUTF8='1'
$env:PYTHONDONTWRITEBYTECODE='1'
$OutputEncoding=[Text.UTF8Encoding]::new($false)
& python -B -X utf8 tools/run_natural_training.py --source ".godot/solo-dec17-solo1" --manifest "$dir/sources-solo1.json" --name "solo-dec17-gpu" --renderer gpu --godot $engine
Write-Host "END Training gpu exit=$LASTEXITCODE"
& python -B -X utf8 tools/build_windows_release.py --source . --manifest "$dir/sources-solo1.json" --toolchain output/reset18-reusable-release-toolchain.json --name windows-solo-landing-dec17 --smoke
Write-Host "END export $LASTEXITCODE"