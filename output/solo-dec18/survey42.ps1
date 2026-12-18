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
target=root/'.godot'/'solo-dec18-survey42'
alltests=sorted(p.name for p in (root/'tests').glob('*_test.gd'))
gpu=gpu_suite_names((root/'tests/run_regression.ps1').read_text('utf-8-sig'))
assert not gpu-set(alltests)
baseline=dict(source_sha256=sources(root),cpu_tests=[t for t in alltests if t not in gpu])
m=prepare_snapshot(root,baseline,target)
m['gpu_tests']=sorted(gpu)
assert sources(target)==baseline['source_sha256']
atomic_json(out/'sources-survey42.json',m)
print('frozen',len(alltests),len(gpu),flush=True)
proof=import_runtime(engine,target,target/'.godot/profiles/import',out/'import-survey42.log')
assert sources(target)==baseline['source_sha256']
atomic_json(out/'import-survey42.json',proof)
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

import shutil, os, subprocess
target=root/'.godot/solo-dec18-survey42'
dest=target/'diagnostics'
shutil.copytree(root/'tools/playtests/natural_training/diagnostics',dest,ignore=shutil.ignore_patterns('*.uid'))
(dest/'probe.gd').write_text("extends \"res://diagnostics/training-visible-focus-front.gd\"\nfunc mine_contact(material:int) -> Dictionary:\n var c:Dictionary=super.mine_contact(material)\n print(\"Mining \",material, \" \", c)\n if c.is_empty():\n  var pf:VoxelPathfinder=world.get_node(\"VoxelPathfinder\")\n  var report:Dictionary=V.inspect_start(world)\n  print(\"Survey \", report)\n  for peer:WorkerAI in world.get_workers():\n   print(\"Peer \",peer.current_cell,\" \",pf.is_walkable(peer.current_cell),\" \",peer.state)\n return c\n\nfunc finish_probe(ok:bool) -> void:\n print(\"Probe end \", ok)\n await process_frame\n quit(0)\n",'utf8')
env=os.environ.copy()
for key in ('APPDATA','LOCALAPPDATA'):
 d=target/'.godot/profiles/player'/key
 d.mkdir(parents=True)
 env[key]=str(d)
(target/'output').mkdir(exist_ok=True)
with (out/'survey42-engine.log').open('x') as log:
 r=subprocess.run(['D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe','--headless','--path',str(target),'--script','res://diagnostics/probe.gd','--','--seed','42'],env=env,stdout=log,stderr=subprocess.STDOUT,timeout=700)
print(r.returncode)

'@ | python -B -
if ($LASTEXITCODE -ne 0) {throw 'Python failed'}
