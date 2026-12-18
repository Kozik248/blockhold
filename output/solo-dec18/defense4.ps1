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
target=root/'.godot'/'solo-dec18-front1'
alltests=sorted(p.name for p in (root/'tests').glob('*_test.gd'))
gpu=gpu_suite_names((root/'tests/run_regression.ps1').read_text('utf-8-sig'))
assert not gpu-set(alltests)
baseline=dict(source_sha256=sources(root),cpu_tests=[t for t in alltests if t not in gpu])
m=prepare_snapshot(root,baseline,target)
m['gpu_tests']=sorted(gpu)
assert sources(target)==baseline['source_sha256']
atomic_json(out/'sources-front1.json',m)
print('frozen',len(alltests),len(gpu),flush=True)
proof=import_runtime(engine,target,target/'.godot/profiles/import',out/'import-front1.log')
assert sources(target)==baseline['source_sha256']
atomic_json(out/'import-front1.json',proof)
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

import shutil, os, subprocess, hashlib
target=root/'.godot/solo-dec18-front1'
engine=Path('D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe')
source=root/'.godot/solo-dec16-live-rally2/diagnostics'
dest=target/'diagnostics'
shutil.copytree(source,dest,ignore=shutil.ignore_patterns('*.uid'))
p=dest/'crystal-group.gd'
s=p.read_text('utf8')
t=(dest/'strategy/natural_invasion_three_knights_test.gd').read_text('utf8')
fn=t[t.index('func extra_ore_contact'):t.index('func free_civilian')].replace('extra_ore_contact','stone_contact').replace('C.BlockType.ORE:continue','C.BlockType.STONE or world.block_states.has(target):continue')
s=s.replace(' super.observe(force)',' observe_cover()\n super.observe(force)')+'\n'+fn+'\n'+"var cover_samples: Array = []\nvar last_cover_sample := -1.0\n\nfunc observe_cover() -> void:\n if not is_instance_valid(world) or not world.game_session.active or world.game_session.elapsed_seconds - last_cover_sample < 5.0: return\n last_cover_sample = world.game_session.elapsed_seconds\n var allies := []\n var attackers := []\n for a: WorkerAI in world.get_workers():\n  allies.append([world.get_entity_id(a),a.current_cell,a.health,WorkerAI.State.keys()[a.state],int(a.carried_material),a._at_anchor,a._traffic_waiting,a._traffic_resume_goal,a._path.slice(a._path_index),a._segment_to,a.last_interrupt_reason])\n for e in get_nodes_in_group(\"voxel_enemies\"):\n  if e.is_inside_tree() and e.is_alive(): attackers.append([e.current_cell,e.health])\n cover_samples.append({\"at\":last_cover_sample,\"units\":allies,\"attackers\":attackers,\"stone\":physical_count(C.BlockType.STONE),\"base\":world.base_cell})\n active.cover_samples = cover_samples\n if world.game_session.status == Session.Status.RUNNING and world.wave_director.completed_waves == 1 and not active.has(\"cover\") and physical_count(C.BlockType.STONE) >= 2:\n  active.cover = []\n  for offset: Vector3i in [Vector3i(2,1,0),Vector3i(2,1,-1),Vector3i(2,1,1),Vector3i(3,1,0),Vector3i(3,1,1)]:\n   var cell: Vector3i = world.base_cell + offset\n   if not world.can_place_blueprint(cell,C.BlockType.STONE): continue\n   if world.execute_game_command(world.make_world_command(Cmd.Kind.BLUEPRINT,cell,{\"block\":C.BlockType.STONE,\"rotation\":0})).accepted==1:\n    active.cover.append({\"cell\":cell,\"ordered\":last_cover_sample})\n   if active.cover.size()>=2: break\n  check(active.cover.size()==2,\"paid cover accepted after the first wave\")\n for row: Dictionary in active.get(\"cover\",[]):\n  if not row.has(\"seen_built\") and world.get_voxel_material(row.cell)==C.BlockType.STONE: row.seen_built = last_cover_sample\n if world.game_session.elapsed_seconds >= 350.0: checkpoint()\n\n"
s=s.replace(' candidates.sort_custom(', ' var rally := Vector3i(36,41,64)\n candidates.sort_custom(').replace('distance_squared_to(Vector3(world.base_cell))','distance_squared_to(Vector3(rally))',2).replace('"rally_on_equipment"','"meet_at_first_wave_contact"')
p.write_text(s,'utf8')
sha=lambda file:hashlib.sha256(file.read_bytes()).hexdigest()
helpers={str(file.relative_to(dest)):sha(file) for file in dest.rglob('*') if file.is_file() and file.suffix!='.uid'}
atomic_json(out/'front1-input.json',dict(helpers=helpers,origin=str(source),replay=True,source_manifest='sources-front1.json'))
env=os.environ.copy()
for key in ('APPDATA','LOCALAPPDATA'):
 d=target/'.godot/profiles/player'/key
 d.mkdir(parents=True)
 env[key]=str(d)
print('START Standard CPU',flush=True)
with (out/'front1-engine.log').open('x') as log:
 r=subprocess.run([str(engine),'--headless','--path',str(target),'--script','res://diagnostics/crystal-group.gd'],env=env,stdout=log,stderr=subprocess.STDOUT,timeout=1400)
assert sources(target)==normalized(read(out/'sources-front1.json')['source_sha256'])
assert all(sha(dest/file)==v for file,v in helpers.items())
raw=json.loads((target/'output/crystal-group.json').read_text('utf8'))
atomic_json(out/'front1-final.json',dict(exit_code=r.returncode,source_verified=True,historical_checkpoint=True,native=raw))
print('END',r.returncode,raw['checks'],raw['failures'])

'@ | python -B -
if ($LASTEXITCODE -ne 0) {throw 'Python failed'}
