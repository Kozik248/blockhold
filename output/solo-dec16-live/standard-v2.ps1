$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath .).Path
if ($root -ne 'D:\GoDot\blockhold') {throw 'Expected project root'}
$engine='D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
$dir='output/solo-dec16-live'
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
target=root/'.godot'/'solo-dec16-live-rally2'
alltests=sorted(p.name for p in (root/'tests').glob('*_test.gd'))
gpu=gpu_suite_names((root/'tests/run_regression.ps1').read_text('utf-8-sig'))
assert not gpu-set(alltests)
baseline=dict(source_sha256=sources(root),cpu_tests=[t for t in alltests if t not in gpu])
m=prepare_snapshot(root,baseline,target)
m['gpu_tests']=sorted(gpu)
assert sources(target)==baseline['source_sha256']
atomic_json(out/'sources-rally2.json',m)
print('frozen',len(alltests),len(gpu),flush=True)
import shutil, os, subprocess, hashlib
assert baseline['source_sha256']==json.loads((out/'sources-v2.json').read_text('utf-8-sig'))['source_sha256']
source=root/'.godot/standard-crystal-focus-dec16/diagnostics'
dest=target/'diagnostics'
dest.mkdir()
for name in ['before-guard.var','replay-input.json','standard-tactics-replay.gd','crystal-group.gd']:
 shutil.copy2(source/name,dest/name)
shutil.copytree(source/'strategy',dest/'strategy')
p=dest/'crystal-group.gd'
s=p.read_text('utf-8')
assert 'return army.size() == 3 and orders.size() == 3' in s
s=s.replace('func guard_all() -> bool:', '''var rallied := {}
var guard_history: Array = []

func observe(force: bool = false) -> void:
 if is_instance_valid(world) and world.game_session.active and world.game_session.status == Session.Status.RUNNING and active.get("stage","") == "two_more_paid_knights":
  for actor: WorkerAI in world.get_workers():
   if actor.is_alive() and actor.role == WorkerAI.Role.KNIGHT and not rallied.has(world.get_entity_id(actor)):
    rallied[world.get_entity_id(actor)] = true
    issue_guard("early")
    break
 super.observe(force)

func guard_all() -> bool:
 return issue_guard("required")

func issue_guard(trigger: String) -> bool:''')
s=s.replace(' for actor: WorkerAI in army:', ''' var record := {"trigger":trigger,"time":world.game_session.elapsed_seconds,"living":army.size(),"accepted":orders,"unplaced":[]}
 guard_history.append(record)
 active.guard_history = guard_history
 active.tactic = "rally_on_equipment"
 for actor: WorkerAI in army:''').replace('  if not placed: return false','  if not placed: record.unplaced.append(world.get_entity_id(actor))')
p.write_text(s,'utf-8')
sha=lambda file:hashlib.sha256(file.read_bytes()).hexdigest()
helpers={str(file.relative_to(dest)):sha(file) for file in dest.rglob('*') if file.is_file() and file.suffix!='.uid'}
atomic_json(out/'rally2-input.json',dict(helpers=helpers,origin=str(source),replay=True,source_manifest='sources-rally2.json'))
proof=import_runtime(engine,target,target/'.godot/profiles/import',out/'import-rally2.log')
atomic_json(out/'import-rally2.json',proof)
env=os.environ.copy()
for key in ('APPDATA','LOCALAPPDATA'):
 d=target/'.godot/profiles/player'/key
 d.mkdir(parents=True)
 env[key]=str(d)
print('START early rally CPU',flush=True)
with (out/'rally2-engine.log').open('x') as log:
 r=subprocess.run([str(engine),'--headless','--path',str(target),'--script','res://diagnostics/crystal-group.gd'],env=env,stdout=log,stderr=subprocess.STDOUT,timeout=1400)
assert sources(target)==baseline['source_sha256']
assert all(sha(dest/file)==v for file,v in helpers.items())
raw=json.loads((target/'output/crystal-group.json').read_text('utf8'))
atomic_json(out/'rally2-final.json',dict(exit_code=r.returncode,source_verified=True,historical_checkpoint=True,native=raw))
print('END',r.returncode,raw['checks'],raw['failures'])
sys.exit(r.returncode)
'@ | python -
if ($LASTEXITCODE -ne 0) {throw 'Python failed'}