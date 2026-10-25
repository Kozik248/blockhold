from pathlib import Path
import json,hashlib,zipfile,time,datetime,re
R=Path('D:/GoDot/blockhold');read=lambda p:json.loads(p.read_text(encoding='utf-8-sig'));sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
M=R/'output/reset23-coherent579-prepared.json';m=read(M);P=Path(m['root']);expected=m['source_sha256'];A=R/'output/resume-2026-10-23-reset23-coherent579-full-acceptance.json'
assert not A.exists()
started=time.monotonic()
while True:
 try:
  reports={g:read(P/f'output/reset23-current579-full-{g}.json') for g in ['headless','gpu']}
  if all(d.get('completed')==d.get('selected') and d.get('source_changed') is False for d in reports.values()):break
 except (OSError,ValueError):pass
 assert time.monotonic()-started<28800,'Full579 still incomplete after8hours; checkpoints preserved'
 time.sleep(20)
assert all(sha(P/k)==h for k,h in expected.items()) and len(expected)==573
files=[M];groups={};reviews={};evidence_count=0
contexts={'blueprint_library_test.gd':('tests/blueprint_library_test.gd:102','failed library read preserves exact corrupt bytes for recovery',38),'prefab_catalog_test.gd':('tests/prefab_catalog_test.gd:263','failed replacement preserves known-good registry',150),'settings_manager_test.gd':('tests/settings_manager_test.gd:128','syntactically broken cfg',63)}
for g,n in [('headless',285),('gpu',110)]:
 d=reports[g];assert d['selected']==d['completed']==n and d['source_changed'] is False
 assert {k.lower():v.lower() for k,v in d['source_sha256'].items()}==expected
 groups[g]={k:d[k] for k in ['selected','completed','passed','failed','run_passed','source_changed']};files.append(P/f'output/reset23-current579-full-{g}.json')
 for part in d['parts']:
  f=Path(part['report']);assert sha(f)==part['sha256'];files.append(f)
  pd=read(f);assert pd['selected']==pd['completed']==1 and pd['source_changed'] is False
  assert {k.lower():v.lower() for k,v in pd['source_sha256'].items()}==expected
  for key,h in part['evidence_sha256'].items():
   f=Path(key);assert sha(f)==h;files.append(f);evidence_count+=1
  row=part['result'];assert not row['script_errors']
  assert row['test_sha256'].lower()==expected['tests/'+row['test'].lower()]
  logs='\n'.join(Path(row[key]).read_text(encoding='utf-8',errors='replace') for key in ['log','engine_log'])
  assert not re.search(r'SCRIPT ERROR|Parse Error|Compile Error',logs)
  if re.search(r'(?m:^\s*ERROR:)',logs):
   assert row['test'] in contexts,'Unexpected engine diagnostic: '+row['test']
   stack,contract,checks=contexts[row['test']]
   assert stack in logs and contract in (P/'tests'/row['test']).read_text(encoding='utf-8')
   reviews[row['test']]={'verified_backtrace':stack,'assertion_contract':contract,'checks':checks,'unexpected_script_errors':False}
all_passed=all(d['run_passed'] and d['failed']==0 and d['passed']==d['selected'] for d in reports.values())
assert set(reviews)==set(contexts),'Review changed intentional diagnostic contexts before acceptance'
archive=R/'output/reset23-coherent579-full-evidence.zip'
with zipfile.ZipFile(archive,'x',zipfile.ZIP_DEFLATED) as z:
 for f in sorted(set(files)):z.write(f,f.relative_to(R))
verification={'created_at_utc':datetime.datetime.now(datetime.timezone.utc).isoformat(),'source_count':579,'source_sha256':expected,'groups':groups,'all395_passed':all_passed,'evidence_hashes_rechecked':evidence_count,'diagnostic_review':reviews,'evidence_archive':{'path':str(archive.relative_to(R)),'sha256':sha(archive)},'whole_plan_completed':False}
vf=R/'output/reset23-coherent579-full-verification.json';vf.write_text(json.dumps(verification,indent=2)+'\n')
assert all_passed,'Completed full579 contains failed suites; all evidence preserved, no acceptance'
parent=read(R/'output/resume-2026-10-23-reset23-minimum-defender-acceptance.json');assert parent['source_sha256']==expected
sa=m['source_archive'];assert sha(R/sa['path'])==sa['sha256']
with zipfile.ZipFile(R/sa['path']) as z:
 for k,h in expected.items():assert hashlib.sha256(z.read(k)).hexdigest()==h
acceptance=dict(verification,stage='M0/M11 full395 coherent standard regression on frozen579',standard_suites_passed=395,previous_acceptance='output/resume-2026-10-23-reset23-minimum-defender-acceptance.json',prototype_catalog=parent['prototype_catalog'],source_archive=sa,verification=str(vf.relative_to(R)),limitations=['Exact frozen579:285CPU110GPU; five long suites excluded and separately measured.','Three engine diagnostics are deliberate corrupt-input/duplicate-ID fixtures; their backtraces and preserved-data assertions reviewed. No SCRIPT ERROR.','Private575 natural Invasion strategy has separate scope; whole plan remains open.'])
A.write_text(json.dumps(acceptance,indent=2)+'\n');sf=R/'output/autonomous-resume-state.json';s=read(sf);s['last_full_acceptance_report']=str(A.relative_to(R));s.setdefault('current_validation_reports',{})['completed_frozen579_reset23']={'source_count':579,**groups,'acceptance':str(A.relative_to(R))};sf.write_text(json.dumps(s,indent=2)+'\n');print('ACCEPTED395',evidence_count,'evidence hashes',flush=True)
