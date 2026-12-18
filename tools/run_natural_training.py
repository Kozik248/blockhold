"""Run the preserved paid Training strategy in a new immutable CPU or GPU snapshot.
Every invocation needs a fresh name. No user saves or previous test roots are reused.
"""
from __future__ import annotations
import argparse,hashlib,json,os,re,shutil,subprocess,time
from contextlib import nullcontext
from pathlib import Path
from prepare_cpu_snapshot import prepare_snapshot,sources,auxiliary,validate_uids,verify_snapshot
from build_windows_release import import_runtime,desktop_lock
from run_checkpointed_regression import atomic_json
REPO=Path(__file__).resolve().parents[1]
PACK=REPO/'tools/playtests/natural_training'
NAME=re.compile(r'[a-z0-9][a-z0-9-]{0,63}\Z')

def digest(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()

def scenario_files(pack=PACK):
 pack=Path(pack).resolve();d=json.loads((pack/'scenario.json').read_text(encoding='utf8'))
 if d.get('schema_version')!=1 or d.get('id')!='training.front-visible-attack.v1':raise ValueError('Unsupported scenario pack')
 files=d.get('helper_sha256')
 if not isinstance(files,dict) or len(files)!=8:raise ValueError('Incomplete scenario pack')
 for name,sha in files.items():
  rel=Path(name)
  if not isinstance(name,str) or not name.startswith('diagnostics/') or rel.is_absolute() or '..' in rel.parts or rel.suffix!='.gd' or '\\' in name:raise ValueError('Unsafe scenario helper path')
  p=pack/rel
  if p.is_symlink() or not p.resolve().is_relative_to(pack) or not isinstance(sha,str) or re.fullmatch('[0-9a-f]{64}',sha) is None or digest(p)!=sha:raise ValueError('Scenario helper changed or escaped pack')
 return d

def prepare(source,baseline,name,renderer,pack=PACK,*,seed=12345):
 if type(seed) is not int or not 1<=seed<=2147483647:raise ValueError('Expected fixed map seed 1..2147483647')
 if not NAME.fullmatch(name) or renderer not in ('cpu','gpu'):raise ValueError('Invalid isolated run name or renderer')
 source=Path(source).resolve();target=source/'.godot/natural-training'/name
 if target.exists():raise ValueError('Run already exists; preserve original results and choose another name')
 d=scenario_files(pack)
 m=prepare_snapshot(source,baseline,target)
 for rel in d['helper_sha256']:
  dst=target/rel;dst.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(Path(pack)/rel,dst)
 proof={'renderer':renderer,'seed':seed,'scenario':d,'scenario_manifest_sha256':digest(Path(pack)/'scenario.json'),'snapshot':m,'runner_sha256':digest(__file__),'scope':'Fresh full natural Training trial. Prepared is not PASS; CPU is not visual acceptance.'}
 atomic_json(target/'output/natural-training-prepared.json',proof);verify(target,proof)
 return target,proof

def verify(target,proof):
 m=proof['snapshot'];verify_snapshot(target,m)
 for rel,sha in proof['scenario']['helper_sha256'].items():
  if digest(Path(target)/rel)!=sha:raise ValueError('Private strategy helper changed')

def outcome(native,exit_code,seed=12345):
 a=native.get('active',{})
 if a.get('map_layout')!='siege.v1' or any(type(a.get(k)) is not int or a[k]!=seed for k in ('seed','session_seed')):return False
 return exit_code==0 and type(native.get('checks')) is int and native['checks']>0 and type(native.get('failures')) is int and native['failures']==0 and a.get('outcome')=='VICTORY' and a.get('total_spawned')==a.get('total_defeated')==6 and a.get('completed_waves')==3 and a.get('default_preparation')==900.0 and a.get('default_break')==90.0 and a.get('default_wave_counts')==[1,2,3] and type(a.get('time_scale')) in (int,float) and a['time_scale']==1.0

def execute(target,proof,engine,timeout=3000):
 target=Path(target);engine=Path(engine).resolve();verify(target,proof)
 if not engine.is_file():raise ValueError('Godot executable does not exist')
 if timeout<1500:raise ValueError('Natural time1 match needs at least1500 seconds before timeout')
 out=target/'output';import_proof=import_runtime(engine,target,target/'.godot/import-user',out/'import.log');atomic_json(out/'import-proof.json',import_proof);verify(target,proof)
 env=os.environ.copy()
 for key in ('APPDATA','LOCALAPPDATA'):
  env[key]=str(target/'.godot/private-user'/key);Path(env[key]).mkdir(parents=True,exist_ok=True)
 gpu=proof['renderer']=='gpu';script='training-visible-front-gpu.gd' if gpu else 'training-visible-focus-front.gd'
 args=[str(engine),*(['--audio-driver','Dummy'] if gpu else ['--headless']),'--path',str(target),'--script','res://diagnostics/'+script,'--','--seed',str(proof['seed'])]
 atomic_json(out/'waiting.json',{'renderer':proof['renderer'],'mutex':'Local\\Blockhold.Regression.DesktopGpu.v1' if gpu else None,'native_started':False})
 try:
  with desktop_lock(True) if gpu else nullcontext():
   start=time.monotonic();atomic_json(out/'native-started.json',{'renderer':proof['renderer'],'started_unix':time.time()})
   with (out/'playtest.log').open('x') as log:r=subprocess.run(args,env=env,stdout=log,stderr=subprocess.STDOUT,timeout=timeout)
  verify(target,proof)
  native_path=out/('training-visible-front-gpu.json' if gpu else 'training-visible-focus-front.json')
  native=json.loads(native_path.read_text());passed=outcome(native,r.returncode,proof['seed'])
  result={'passed':passed,'requested_seed':proof['seed'],'exit_code':r.returncode,'checks':native.get('checks'),'failures':native.get('failures'),'active':native.get('active'),'wall_seconds':time.monotonic()-start,'renderer':proof['renderer'],'native_report_sha256':digest(native_path),'native_log_sha256':digest(out/'playtest.log'),'source_count':len(proof['snapshot']['source_sha256']),'source_and_helpers_verified':True,'visual_review_pending':gpu,'whole_plan_completed':False}
  atomic_json(out/'result.json',result);return result
 except Exception as error:
  atomic_json(out/'controller-error.json',{'error':str(error),'passed':False,'partial_results_preserved':True});raise

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--source',type=Path,default=REPO);p.add_argument('--manifest',type=Path,required=True);p.add_argument('--name',required=True);p.add_argument('--renderer',choices=('cpu','gpu'),default='cpu');p.add_argument('--godot',type=Path);p.add_argument('--seed',type=int,default=12345);p.add_argument('--prepare-only',action='store_true');p.add_argument('--timeout',type=int,default=3000);a=p.parse_args()
 if not 1<=a.seed<=2147483647:p.error('--seed must be in 1..2147483647')
 if not a.prepare_only and (a.godot is None or not a.godot.is_file()):p.error('--godot must name an existing executable unless --prepare-only')
 target,proof=prepare(a.source,json.loads(a.manifest.read_text(encoding='utf-8-sig')),a.name,a.renderer,seed=a.seed)
 print('PREPARED='+str(target),flush=True)
 if a.prepare_only:return
 result=execute(target,proof,a.godot,a.timeout);print('RESULT='+str(target/'output/result.json'),flush=True)
 if not result['passed']:raise SystemExit(1)
if __name__=='__main__':main()
