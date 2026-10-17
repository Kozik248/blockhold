"""Exercise regression-harness failure handling in an isolated disposable Godot project."""
from __future__ import annotations
import argparse,datetime,hashlib,json,shutil,subprocess,time
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
SCENARIOS={
 'ok':('extends SceneTree\nfunc _initialize() -> void:\n print("PASS: isolated fixture")\n quit(0)\n',False,False,True),
 'parse':('extends SceneTree\nfunc _initialize() -> void:\n this is intentionally invalid ???\n',True,False,False),
 'inherited_parse':('extends "res://scripts/broken_base.gd"\n',True,False,False),
 'runtime':('extends SceneTree\nfunc _initialize() -> void: call_deferred("_run")\nfunc _run() -> void:\n var value: Variant = null\n value.missing()\n',True,False,False),
 'false_green':('extends SceneTree\nfunc _initialize() -> void:\n call_deferred("_run")\n create_timer(0.1).timeout.connect(func(): quit(0))\nfunc _run() -> void:\n print("PASS: intentionally followed by script failure")\n var value: Variant = null\n value.missing()\n',True,False,False),
 'data_error':('extends SceneTree\nfunc _initialize() -> void:\n printerr("ERROR: ConfigFile parse error: intentional malformed fixture")\n print("PASS: intentional data error")\n quit(0)\n',False,False,True),
 'timeout':('extends SceneTree\nfunc _initialize() -> void: pass\n',False,True,False),
}
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--godot',type=Path,required=True);p.add_argument('--harness',type=Path,default=ROOT/'tests/run_regression.ps1');p.add_argument('--output',type=Path,required=True)
 args=p.parse_args();stamp=datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%d-%H%M%S-%f')
 workspace=(ROOT/'.godot'/('regression-harness-check-'+stamp)).resolve()
 if ROOT.resolve() not in workspace.parents:raise ValueError('Fixture escapes project workspace')
 for name in ('scripts','scenes','data','tests','output'):(workspace/name).mkdir(parents=True,exist_ok=True)
 (workspace/'project.godot').write_text('config_version=5\n[application]\nconfig/name="RegressionHarnessFixture"\n',encoding='utf-8')
 target=workspace/'tests/run_regression.ps1';shutil.copyfile(args.harness,target)
 support=args.harness.with_name('regression_artifacts.ps1')
 if support.exists():shutil.copyfile(support,workspace/'tests/regression_artifacts.ps1')
 (workspace/'scripts/broken_base.gd').write_text('extends SceneTree\nfunc broken() -> void:\n this is intentionally invalid ???\n',encoding='utf-8')
 for name,(source,*_) in SCENARIOS.items():(workspace/'tests'/(name+'_test.gd')).write_text(source,encoding='utf-8')
 shell=shutil.which('pwsh') or shutil.which('powershell')
 if not shell:raise RuntimeError('PowerShell is unavailable')
 results=[]
 for name,(_,expect_script,expect_timeout,expect_pass) in SCENARIOS.items():
  report=workspace/'output'/(name+'.json');allowance=2 if expect_timeout else 20
  start=time.monotonic()
  run=subprocess.run([shell,'-NoProfile','-ExecutionPolicy','Bypass','-File',str(target),'-Godot',str(args.godot),'-Test',name+'_test.gd','-TimeoutSeconds',str(allowance),'-Report',str(report)],cwd=workspace,text=True,capture_output=True,timeout=35)
  elapsed=time.monotonic()-start
  (workspace/'output'/(name+'.log')).write_text(run.stdout+'\n'+run.stderr,encoding='utf-8')
  data=json.loads(report.read_text(encoding='utf-8-sig'));profile=data['results'][0]
  ok=(profile['passed']==expect_pass and profile['timed_out']==expect_timeout and (profile.get('terminated_on_script_error',False)==expect_script or (name in ('parse','inherited_parse','false_green') and len(profile['script_errors'])>0)) and run.returncode==(0 if expect_pass else 1) and data['source_changed'] is False and (not expect_script or profile['seconds']<5))
  results.append({'case':name,'passed':ok,'wall_seconds':round(elapsed,3),'profile':profile,'report':str(report)})
  print(('PASS' if ok else 'FAIL')+': harness '+name,flush=True)
 result={'schema_version':1,'scope':'isolated Godot project; not game feature acceptance','harness':str(args.harness),'harness_sha256':hashlib.sha256(args.harness.read_bytes()).hexdigest(),'fixture':str(workspace),'passed':all(row['passed'] for row in results),'cases':results}
 args.output.write_text(json.dumps(result,indent=2)+'\n',encoding='utf-8')
 if not result['passed']:raise SystemExit(1)
if __name__=='__main__':main()
