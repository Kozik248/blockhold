"""Prove editor map exchange using two isolated local Godot profiles.

Run against an imported immutable snapshot. This demonstrates separate local
profiles, never another computer, operating-system account, or multiplayer.
GPU serialization and per-suite profile isolation belong to the native runner.
Failed attempts are retained; choose a new --name for a new attempt.
"""
from __future__ import annotations
import argparse,datetime,os,re,subprocess,sys
from pathlib import Path
from run_checkpointed_regression import read,atomic_json,digest,sources,normalized,validate_part

def run(args):
 mp=Path(args.manifest).resolve();manifest=read(mp);root=Path(manifest['root']).resolve()
 expected=normalized(manifest['source_sha256'])
 if sources(root)!=expected:raise ValueError('Snapshot differs from manifest')
 if not re.fullmatch(r'[a-z0-9][a-z0-9_-]{0,49}',args.name):raise ValueError('Invalid evidence name')
 test='authored_archipelago'+('_input' if args.group=='gpu' else '')+'_test.gd'
 if test not in manifest[('gpu' if args.group=='gpu' else 'cpu')+'_tests']:raise ValueError('Suite absent from selected manifest group')
 out=root/'output'/(args.name+'-exchange');out.mkdir(exist_ok=False)
 share=out/'shared-project';share.mkdir()
 result={'completed':False,'passed':False,'group':args.group,'manifest':str(mp),'manifest_sha256':digest(mp),'source_count':len(expected),'controller_sha256':digest(__file__),'scope':'Separate local private profiles on one computer; authored editor project, not seeded generation. No multiplayer or second-computer claim.','stages':[]}
 rp=out/'result.json';atomic_json(rp,result)
 for role in ['producer','consumer']:
  env=os.environ.copy();env['BLOCKHOLD_ARCHIPELAGO_ROLE']=role;env['BLOCKHOLD_ARCHIPELAGO_EXCHANGE']=str(share)
  name=args.name+'-'+role
  command=[sys.executable,'-X','utf8','-B',str(Path(__file__).with_name('run_checkpointed_regression.py')),'--manifest',str(mp),'--group',args.group,'--name',name,'--godot',args.godot,'--powershell',args.powershell,'--tests',test,'--timeout','300']
  code=subprocess.call(command,cwd=root,env=env)
  report=root/'output'/(name+'-'+args.group+'.json');d=read(report)
  assert code==0 and d['run_passed'] and not d['source_changed']
  assert d['selected']==d['completed']==d['passed']==1 and d['failed']==0
  for part in d['parts']:assert validate_part(Path(part['report']),test,expected,root)==part
  identity=read(root/'output'/('archipelago-'+role+'-result.json'))
  assert identity['role']==role and identity['failures']==0 and identity['checks']>0 and identity['native']==(args.group=='gpu')
  assert identity['project_sha256']==digest(share/'project.json')
  assert identity['played_modes']==([] if role=='producer' else ['sandbox','invasion','training'])
  profile=Path(identity['user_data_dir']).resolve();profile.relative_to(root/'.godot/regression')
  assert profile.is_dir()
  atomic_json(out/(role+'.json'),identity)
  result['stages'].append({'role':role,'report':str(report),'report_sha256':digest(report),'identity':identity,'identity_sha256':digest(out/(role+'.json'))})
  atomic_json(rp,result)
 producer,consumer=[x['identity'] for x in result['stages']]
 assert Path(producer['user_data_dir']).resolve()!=Path(consumer['user_data_dir']).resolve()
 assert producer['project_sha256']==consumer['project_sha256']==digest(share/'project.json')
 assert sources(root)==expected
 result.update(completed=True,passed=True,independent_profiles=True,only_shared_payload='project.json',project_sha256=digest(share/'project.json'),finished_utc=datetime.datetime.now(datetime.timezone.utc).isoformat())
 atomic_json(rp,result);print('PASS: two private profiles exchanged and started authored archipelago',flush=True)
 return 0

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--manifest',required=True);p.add_argument('--godot',required=True);p.add_argument('--powershell',required=True);p.add_argument('--group',choices=['headless','gpu'],required=True);p.add_argument('--name',required=True)
 try:return run(p.parse_args())
 except (OSError,ValueError,KeyError,AssertionError) as error:print('FAIL: authored archipelago exchange: '+str(error),file=sys.stderr);return 1
if __name__=='__main__':raise SystemExit(main())
