"""Run immutable regression manifests one suite at a time with verified checkpoints.

A manifest has root, source_sha256, cpu_tests and gpu_tests. Reports are
independent of the current checkout and retain failures. Interrupted parts are
preserved and rerun; complete parts require matching source, controller and logs.
"""
from __future__ import annotations
import argparse,contextlib,datetime,hashlib,json,os,re,subprocess,sys,time
from pathlib import Path

EXTENSIONS={'.gd','.tscn','.json','.ps1','.wav','.gdshader','.gdshaderinc'}
def digest(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()
def read(path):return json.loads(Path(path).read_text(encoding='utf-8-sig'))
def normalized(values):return {k.replace('\\','/').lower():v.lower() for k,v in values.items()}
def sources(root):
 return {p.relative_to(root).as_posix().lower():digest(p) for folder in ['scripts','scenes','data','tests','audio'] for p in (root/folder).rglob('*') if p.is_file() and p.suffix in EXTENSIONS}|{'project.godot':digest(root/'project.godot')}
def atomic_json(path,value):
 temporary=path.with_suffix(path.suffix+'.tmp')
 temporary.write_text(json.dumps(value,indent=2)+'\n',encoding='utf-8')
 # Windows readers may briefly deny delete sharing on an otherwise valid
 # report. Keep the old document intact and retry only that atomic replace.
 for attempt in range(20):
  try:
   os.replace(temporary,path)
   return
  except PermissionError as error:
   if os.name!='nt' or getattr(error,'winerror',None) not in (5,32,33) or attempt==19:
    raise
   time.sleep(min(0.025*(attempt+1),0.25))

@contextlib.contextmanager
def exclusive_lock(path):
 with path.open('a+b') as handle:
  handle.seek(0,2)
  if handle.tell()==0:handle.write(b'0');handle.flush()
  handle.seek(0)
  if os.name=='nt':
   import msvcrt
   try:msvcrt.locking(handle.fileno(),msvcrt.LK_NBLCK,1)
   except OSError as error:raise RuntimeError('Checkpoint controller already active for this group') from error
   try:yield
   finally:handle.seek(0);msvcrt.locking(handle.fileno(),msvcrt.LK_UNLCK,1)
  else:
   import fcntl
   fcntl.flock(handle,fcntl.LOCK_EX|fcntl.LOCK_NB)
   try:yield
   finally:fcntl.flock(handle,fcntl.LOCK_UN)

def validate_part(path,test,expected,root):
 d=read(path)
 if d.get('completed')!=1 or d.get('source_changed') is None:return None
 if d.get('selected')!=1 or d.get('source_changed') is not False or normalized(d.get('source_sha256',{}))!=expected:raise ValueError('Part source mismatch: '+str(path))
 rows=d.get('results',[])
 if len(rows)!=1 or rows[0].get('test')!=test:raise ValueError('Part suite mismatch: '+str(path))
 row=rows[0]
 if row.get('test_sha256','').lower()!=expected['tests/'+test.lower()]:raise ValueError('Part test hash mismatch')
 evidence={}
 for key in ['log','engine_log']:
  p=Path(row[key]).resolve();p.relative_to(root);evidence[str(p)]=digest(p)
 for image in row.get('png_artifacts',[]):
  p=Path(image['snapshot']).resolve();p.relative_to(root)
  if digest(p)!=image['sha256'].lower():raise ValueError('PNG evidence changed')
  evidence[str(p)]=digest(p)
 return {'report':str(path),'sha256':digest(path),'test':test,'passed':bool(row['passed']),'evidence_sha256':evidence,'result':row}

def run(args):
 manifest_path=Path(args.manifest).resolve();manifest=read(manifest_path);root=Path(manifest['root']).resolve();expected=normalized(manifest['source_sha256']);all_tests=manifest[('cpu' if args.group=='headless' else 'gpu')+'_tests'];tests=args.tests or all_tests
 if len(set(tests))!=len(tests) or any(test not in all_tests or re.fullmatch(r'[a-z0-9_]+_test\.gd',test) is None for test in tests):raise ValueError('Invalid or duplicate selected suites')
 if re.fullmatch(r'[a-z0-9][a-z0-9_-]{0,79}',args.name) is None:raise ValueError('Invalid report name')
 if sources(root)!=expected:raise ValueError('Project sources differ from immutable manifest; no suite started')
 out=root/'output';out.mkdir(exist_ok=True);report=out/(args.name+'-'+args.group+'.json');parts_dir=out/(args.name+'-'+args.group+'-parts');parts_dir.mkdir(exist_ok=True)
 identity={'controller_sha256':digest(__file__),'manifest_sha256':digest(manifest_path),'source_sha256':expected,'group':args.group,'tests':tests,'root':str(root),'engine_path':str(Path(args.godot).resolve()),'powershell_path':str(Path(args.powershell).resolve()),'engine_sha256':digest(args.godot),'powershell_sha256':digest(args.powershell),'timeout_seconds':args.timeout}
 with exclusive_lock(parts_dir/'controller.lock'):
  prior=read(report) if report.exists() else None
  if prior is not None and prior.get('identity')!=identity:raise ValueError('Checkpoint identity changed; use a new report name')
  audited={x['test']:x for x in prior.get('parts',[])} if prior else {}
  rows=[];parts=[];launched=0
  for index,test in enumerate(tests):
   if sources(root)!=expected:raise ValueError('Project changed between suites')
   part_path=parts_dir/(str(index+1).zfill(3)+'-'+test.removesuffix('.gd')+'.json');part=validate_part(part_path,test,expected,root) if part_path.exists() else None
   if test in audited and part!=audited[test]:raise ValueError('Previously checkpointed evidence changed: '+test)
   if part is None:
    if args.max_suites is not None and launched>=args.max_suites:break
    if part_path.exists():part_path.rename(part_path.with_suffix('.interrupted-'+datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S%f')+'.json'))
    # -File preserves literal spaces; only validated suite/report names are inserted.
    ps=parts_dir/'run-suite.ps1';quote=lambda value:"'"+str(value).replace("'","''")+"'"
    command="& './tests/run_regression.ps1' -Godot "+quote(args.godot)+' -Group '+args.group+' -Test '+quote(test)+' -TimeoutSeconds '+str(args.timeout)+' -GpuLockTimeoutSeconds 1800 -Report '+quote(part_path.relative_to(root).as_posix())+'\nexit $LASTEXITCODE\n';ps.write_text(command,encoding='utf-8-sig')
    result=subprocess.run([args.powershell,'-NoProfile','-File',str(ps)],cwd=root);launched+=1
    if sources(root)!=expected:raise ValueError('Project changed during suite')
    if not part_path.exists():raise RuntimeError('Runner stopped without a completed report; previous checkpoints remain intact')
    part=validate_part(part_path,test,expected,root)
    if part is None or result.returncode not in [0,1] or (result.returncode==0)!=part['passed']:raise RuntimeError('Runner exit/report mismatch; evidence preserved')
   parts.append(part);rows.append(part['result']);complete=len(parts)==len(tests)
   data={'identity':identity,'selected':len(tests),'completed':len(parts),'passed':sum(x['passed'] for x in parts),'failed':sum(not x['passed'] for x in parts),'source_changed':False if complete else None,'run_passed':all(x['passed'] for x in parts) if complete else None,'parts':parts,'results':rows,'checkpoint_utc':datetime.datetime.now(datetime.timezone.utc).isoformat(),'source_count':len(expected),'source_sha256':expected}
   atomic_json(report,data);print('CHECKPOINT '+args.group+' '+str(len(parts))+'/'+str(len(tests))+' '+test+' '+('PASS' if part['passed'] else 'FAIL'),flush=True)
  if len(parts)!=len(tests):return 3
  return 0 if all(x['passed'] for x in parts) else 1

def main():
 parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--manifest',required=True);parser.add_argument('--group',choices=['headless','gpu'],required=True);parser.add_argument('--name',required=True);parser.add_argument('--godot',required=True);parser.add_argument('--powershell',required=True);parser.add_argument('--tests',nargs='+');parser.add_argument('--max-suites',type=int);parser.add_argument('--timeout',type=int,default=900);args=parser.parse_args()
 if args.timeout<=0 or args.max_suites is not None and args.max_suites<=0:parser.error('Timeout and max-suites must be positive')
 try:return run(args)
 except (OSError,ValueError,KeyError,RuntimeError) as error:print('FAIL: checkpointed regression: '+str(error),file=sys.stderr);return 2
if __name__=='__main__':raise SystemExit(main())
