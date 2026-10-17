"""Check runner PNG preservation with real isolated Godot processes."""
from __future__ import annotations
import argparse,datetime,hashlib,json,shutil,struct,subprocess,zlib
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def png(color):
 def chunk(kind,data):return struct.pack('>I',len(data))+kind+data+struct.pack('>I',zlib.crc32(kind+data)&0xffffffff)
 return b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',1,1,8,6,0,0,0))+chunk(b'IDAT',zlib.compress(b'\x00'+bytes(color)))+chunk(b'IEND',b'')
def sha(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()
def main():
 parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--godot',type=Path,required=True);parser.add_argument('--harness',type=Path,required=True);parser.add_argument('--output',type=Path,required=True)
 args=parser.parse_args();stamp=datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%d-%H%M%S-%f');workspace=(ROOT/'.godot'/('png-artifact-probe-'+stamp)).resolve()
 if ROOT.resolve() not in workspace.parents:raise ValueError('Fixture escapes workspace')
 for name in ('scripts','scenes','data','tests','output'):(workspace/name).mkdir(parents=True,exist_ok=True)
 (workspace/'project.godot').write_text('config_version=5\n[application]\nconfig/name="PngArtifactFixture"\n',encoding='utf-8')
 for name in ('run_regression.ps1','regression_artifacts.ps1'):shutil.copy2(args.harness.with_name(name),workspace/'tests'/name)
 originals={'capture.png':png((0,0,255,255)),'removed.png':png((0,255,0,255)),'unchanged.png':png((255,255,0,255))}
 for name,data in originals.items():(workspace/'output'/name).write_bytes(data)
 def source(body):return 'extends SceneTree\nfunc _initialize() -> void: call_deferred("_run")\nfunc _run() -> void:\n'+body
 scenarios={
 'keep':source(' print("PASS: keep original PNGs")\n quit(0)\n'),
 'change':source(' var image := Image.create(1,1,false,Image.FORMAT_RGBA8)\n image.fill(Color.RED)\n image.save_png("res://output/capture.png")\n image.fill(Color.BLUE)\n image.save_png("res://output/new.png")\n DirAccess.remove_absolute(ProjectSettings.globalize_path("res://output/removed.png"))\n print("PASS: real PNG replacement and addition")\n quit(0)\n'),
 'script_error':source(' var image := Image.create(1,1,false,Image.FORMAT_RGBA8)\n image.fill(Color.WHITE)\n image.save_png("res://output/before-error.png")\n print("PASS: followed by intentional runtime failure")\n var value: Variant = null\n value.missing()\n'),
 'capture_error':source(' var blocker := FileAccess.open(OS.get_environment("APPDATA").path_join("artifacts"),FileAccess.WRITE)\n blocker.store_string("owned fixture blocks artifact directory")\n blocker.close()\n var image := Image.create(1,1,false,Image.FORMAT_RGBA8)\n image.fill(Color.BLACK)\n image.save_png("res://output/capture-error.png")\n print("PASS: game logic before intentional copy failure")\n quit(0)\n')}
 for name,text in scenarios.items():(workspace/'tests'/(name+'_test.gd')).write_text(text,encoding='utf-8')
 shell=shutil.which('pwsh') or shutil.which('powershell');results=[]
 for name in scenarios:
  report=workspace/'output'/(name+'-report.json')
  run=subprocess.run([shell,'-NoProfile','-ExecutionPolicy','Bypass','-File',str(workspace/'tests/run_regression.ps1'),'-Godot',str(args.godot),'-Test',name+'_test.gd','-TimeoutSeconds','15','-Report',str(report)],cwd=workspace,text=True,capture_output=True,timeout=35)
  (workspace/'output'/(name+'-console.log')).write_text(run.stdout+'\n'+run.stderr,encoding='utf-8')
  data=json.loads(report.read_text(encoding='utf-8-sig'));profile=data['results'][0];prior=json.loads(Path(data['prior_png_snapshot']).read_text(encoding='utf-8-sig'));previous={row['name']:row for row in prior['files']};changed={row['name']:row for row in profile['png_artifacts']}
  checks={'coherent_sources':data['source_changed'] is False,'unchanged_png_not_copied_per_suite':'unchanged.png' not in changed,'prior_bytes_preserved':all(sha(row['snapshot']).lower()==row['sha256'].lower() for row in prior['files']),'captured_bytes_match':all(sha(row['snapshot']).lower()==row['sha256'].lower() for row in changed.values())}
  if name=='keep':checks.update(profile_pass=profile['passed'] and run.returncode==0,all_prior_preserved=all(Path(previous[file]['snapshot']).read_bytes()==raw for file,raw in originals.items()),no_changed_pngs=not changed,root_untouched=all((workspace/'output'/file).read_bytes()==raw for file,raw in originals.items()))
  elif name=='change':checks.update(profile_pass=profile['passed'] and run.returncode==0,old_version_preserved=Path(previous['capture.png']['snapshot']).read_bytes()==originals['capture.png'],new_versions_captured=set(changed)=={'capture.png','new.png'},removed_recorded=profile['removed_pngs']==['removed.png'],removed_version_preserved=Path(previous['removed.png']['snapshot']).read_bytes()==originals['removed.png'],root_latest_preserved=all(sha(workspace/'output'/file).lower()==row['sha256'].lower() for file,row in changed.items()))
  elif name=='script_error':checks.update(failure_not_hidden=not profile['passed'] and run.returncode==1 and bool(profile['script_errors']),png_before_error_preserved='before-error.png' in changed,no_artifact_error=not profile['artifact_capture_errors'])
  else:checks.update(copy_failure_fails_profile=not profile['passed'] and run.returncode==1 and profile['exit_code']==0,copy_error_reported=bool(profile['artifact_capture_errors']),no_script_error=not profile['script_errors'])
  results.append({'case':name,'passed':all(checks.values()),'checks':checks,'report':str(report)})
  print(('PASS' if results[-1]['passed'] else 'FAIL')+': artifact preservation '+name,flush=True)
 result={'schema_version':1,'scope':'four isolated real-Godot runner artifact cases; no user project outputs modified','fixture':str(workspace),'passed':all(row['passed'] for row in results),'cases':results,'source_sha256':{str(path):sha(path) for path in (Path(__file__),args.harness,args.harness.with_name('regression_artifacts.ps1'))}}
 args.output.write_text(json.dumps(result,indent=2)+'\n',encoding='utf-8')
 if not result['passed']:raise SystemExit(1)
if __name__=='__main__':main()
