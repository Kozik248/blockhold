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
target=root/'.godot'/'solo-dec18-assign42b'
alltests=sorted(p.name for p in (root/'tests').glob('*_test.gd'))
gpu=gpu_suite_names((root/'tests/run_regression.ps1').read_text('utf-8-sig'))
assert not gpu-set(alltests)
baseline=dict(source_sha256=sources(root),cpu_tests=[t for t in alltests if t not in gpu])
m=prepare_snapshot(root,baseline,target)
m['gpu_tests']=sorted(gpu)
assert sources(target)==baseline['source_sha256']
atomic_json(out/'sources-assign42b.json',m)
print('frozen',len(alltests),len(gpu),flush=True)
proof=import_runtime(engine,target,target/'.godot/profiles/import',out/'import-assign42b.log')
assert sources(target)==baseline['source_sha256']
atomic_json(out/'import-assign42b.json',proof)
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
target=root/'.godot/solo-dec18-assign42b'
dest=target/'diagnostics'
shutil.copytree(root/'tools/playtests/natural_training/diagnostics',dest,ignore=shutil.ignore_patterns('*.uid'))
(dest/'probe.gd').write_text("extends \"res://diagnostics/training-visible-focus-front.gd\"\nfunc mine(actor:WorkerAI,target:Vector3i) -> bool:\n var before:int=world.get_voxel_material(target)\n if not check(world.execute_game_command(world.make_world_command(Cmd.Kind.MINE,target)).accepted==1,\"Mine command accepted at %s\" % target):return false\n var marker:TaskMarker3D\n for candidate:TaskMarker3D in world.get_task_markers():\n  if candidate.anchor==target:marker=candidate\n if not check(is_instance_valid(marker),\"ordinary mining marker exists\"):return false\n var before_state:String=WorkerAI.State.keys()[actor.state]\n var reply:Dictionary=world.execute_game_command(world.make_game_command(Cmd.Kind.ASSIGN_MARKER,[world.get_entity_id(actor)],Vector3i.ZERO,world.get_entity_id(marker),marker.revision))\n print(\"ASSIGN \", target, \" actor \", world.get_entity_id(actor), \" at \",actor.current_cell,\" state \",before_state,\" accepted \",reply.accepted,\" reason \", reply.get(\"reason\",\"?\"))\n if not check(reply.accepted==1,\"normal actor assignment accepted\"):return false\n if not check(await until(func():return world.get_voxel_material(target)==C.BlockType.AIR and not actor._marker_spawn_pending,120.0),\"actual Mine and asynchronous receipt finish\"):return false\n active.mine_results.append({\"target\":target,\"material_before\":before,\"actor_cell\":actor.current_cell,\"carried_material\":int(actor.carried_material)})\n checkpoint()\n return true\n\nfunc finish_probe(ok:bool) -> void:\n print(\"Probe end \", ok)\n await process_frame\n quit(0)\n\n",'utf8')
env=os.environ.copy()
for key in ('APPDATA','LOCALAPPDATA'):
 d=target/'.godot/profiles/player'/key
 d.mkdir(parents=True)
 env[key]=str(d)
(target/'output').mkdir(exist_ok=True)
with (out/'assign42b-engine.log').open('x') as log:
 r=subprocess.run(['D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe','--headless','--path',str(target),'--script','res://diagnostics/probe.gd','--','--seed','42'],env=env,stdout=log,stderr=subprocess.STDOUT,timeout=700)
print(r.returncode)

'@ | python -B -
if ($LASTEXITCODE -ne 0) {throw 'Python failed'}
