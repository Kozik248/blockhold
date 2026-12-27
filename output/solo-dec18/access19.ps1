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
target=root/'.godot'/'solo-dec18-access19'
alltests=sorted(p.name for p in (root/'tests').glob('*_test.gd'))
gpu=gpu_suite_names((root/'tests/run_regression.ps1').read_text('utf-8-sig'))
assert not gpu-set(alltests)
baseline=dict(source_sha256=sources(root),cpu_tests=[t for t in alltests if t not in gpu])
m=prepare_snapshot(root,baseline,target)
m['gpu_tests']=sorted(gpu)
assert sources(target)==baseline['source_sha256']
atomic_json(out/'sources-access19.json',m)
print('frozen',len(alltests),len(gpu),flush=True)
proof=import_runtime(engine,target,target/'.godot/profiles/import',out/'import-access19.log')
assert sources(target)==baseline['source_sha256']
atomic_json(out/'import-access19.json',proof)
print('imported',flush=True)
'@ | python -B -
if ($LASTEXITCODE -ne 0) {throw 'Python failed'}
& .godot/solo-dec18-access19/tests/run_regression.ps1 -Godot $engine -Group headless -Test @('warehouse_occupied_delivery_physics_test.gd','warehouse_stack_test.gd','stockpile_navigation_test.gd','stockpile_reroute_test.gd','stockpile_integration_test.gd') -Report "$PWD/output/solo-dec18/access19-cpu.json"
if($LASTEXITCODE){throw 'CPU'}
& .godot/solo-dec18-access19/tests/run_regression.ps1 -Godot $engine -Group gpu -Test @('warehouse_occupied_delivery_render_test.gd','warehouse_stack_render_test.gd') -Report "$PWD/output/solo-dec18/access19-gpu.json"
$engine='D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
foreach($kind in 'cpu','gpu'){
 python -B -X utf8 tools/run_natural_training.py --source ".godot/solo-dec18-access19" --manifest "output/solo-dec18/sources-access19.json" --name "solo-dec18-access19-$kind" --renderer $kind --godot $engine --seed 42
 Write-Host "$kind exit=$LASTEXITCODE"
}

