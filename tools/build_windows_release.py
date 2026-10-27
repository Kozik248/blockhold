"""Create a local Windows release and separately instrumented runtime smoke pack.

The production pack contains runtime folders only. Editor data, test profiles,
export logs and smoke instrumentation stay in dedicated workspace directories.
"""
from __future__ import annotations
import argparse,contextlib,ctypes,datetime,hashlib,json,os,re,shutil,subprocess,sys,time,zipfile
from pathlib import Path
EXT={'.gd','.tscn','.json','.ps1','.wav','.gdshader','.gdshaderinc'}
def sha(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()
def read(path):return json.loads(Path(path).read_text(encoding='utf-8-sig'))
def atomic(path,value):
 temporary=path.with_suffix(path.suffix+'.tmp');temporary.write_text(json.dumps(value,indent=2)+'\n',encoding='utf-8');os.replace(temporary,path)
def normalized(values):return {k.replace('\\','/').lower():v.lower() for k,v in values.items()}
def source_map(root):return {p.relative_to(root).as_posix().lower():sha(p) for d in ['scripts','scenes','data','tests','audio'] for p in (root/d).rglob('*') if p.is_file() and p.suffix in EXT}|{'project.godot':sha(root/'project.godot')}
def runtime_map(root):
 files=[p for d in ['scripts','scenes','data','audio'] for p in (root/d).rglob('*') if p.is_file() and p.suffix not in ['.uid','.import','.md','.py','.pyc','.ps1']];files += [root/'project.godot',root/'icon.svg'];return {p.relative_to(root).as_posix().lower():sha(p) for p in files}
def copy_runtime(source,target):
 target.mkdir(parents=True,exist_ok=False)
 for d in ['scripts','scenes','data','audio']:
  if any(p.is_symlink() for p in (source/d).rglob('*')):raise ValueError('Runtime snapshot cannot follow a source symlink')
  shutil.copytree(source/d,target/d,ignore=shutil.ignore_patterns('__pycache__','*.pyc','*.md','*.py','*.ps1'))
 for name in ['project.godot','icon.svg']:shutil.copy2(source/name,target/name)
 (target/'.godot').mkdir()
 if (source/'.godot/imported').exists():shutil.copytree(source/'.godot/imported',target/'.godot/imported')
@contextlib.contextmanager
def desktop_lock(enabled):
 if not enabled:yield;return
 k=ctypes.WinDLL('kernel32',use_last_error=True);k.CreateMutexW.argtypes=[ctypes.c_void_p,ctypes.c_int,ctypes.c_wchar_p];k.CreateMutexW.restype=ctypes.c_void_p;k.WaitForSingleObject.argtypes=[ctypes.c_void_p,ctypes.c_ulong];k.ReleaseMutex.argtypes=[ctypes.c_void_p];k.CloseHandle.argtypes=[ctypes.c_void_p];handle=k.CreateMutexW(None,0,r'Local\Blockhold.Regression.DesktopGpu.v1');acquired=False
 if not handle:raise ctypes.WinError(ctypes.get_last_error())
 try:
  acquired=k.WaitForSingleObject(handle,1800000) in [0,128]
  if not acquired:raise RuntimeError('Shared GPU desktop remains busy; no native export process started')
  yield
 finally:
  if acquired:k.ReleaseMutex(handle)
  k.CloseHandle(handle)
def command(arguments,cwd,profile,log,timeout=900,engine_log=None):
 profile.mkdir(parents=True,exist_ok=True);env=os.environ.copy();env['APPDATA']=str(profile);env['LOCALAPPDATA']=str(profile)
 # Capture both pipes without blocking on a verbose import/export process.
 result=subprocess.run([str(x) for x in arguments],cwd=cwd,env=env,capture_output=True,text=True,encoding='utf-8',errors='replace',timeout=timeout);text=result.stdout+'\n'+result.stderr;log.write_text(text,encoding='utf-8')
 diagnostics=text
 if engine_log is not None and engine_log.exists():diagnostics+='\n'+engine_log.read_text(encoding='utf-8',errors='replace')
 if result.returncode!=0 or re.search(r'SCRIPT ERROR|(?m:^\s*(?:ERROR|Parse Error|Compile Error):)',diagnostics):raise RuntimeError('Export command failed; see '+str(log))
 return text


def import_runtime(engine,snapshot,profile,log):
 # A clean checkout may scan the music autoload before its WAV import metadata
 # is available. Retry only this observed bootstrap signature, never arbitrary
 # script/data failures, and require a completely clean second editor pass.
 wavs=list((snapshot/'audio').glob('*.wav'))
 cold=any(not Path(str(p)+'.import').exists() for p in wavs)
 args=[engine,'--headless','--editor','--path',snapshot,'--import']
 try:
  command(args,snapshot,profile,log)
  return {'first_pass_clean':True,'known_cold_audio_retry':False,'log_sha256':sha(log)}
 except RuntimeError:
  text=log.read_text(encoding='utf-8',errors='replace') if log.exists() else ''
  diagnostic=[line.strip() for line in text.splitlines() if re.match(r'^\s*(?:SCRIPT ERROR|ERROR|Parse Error|Compile Error)',line)]
  preload=re.compile(r'^SCRIPT ERROR: Parse Error: Preload file "res://audio/([a-z0-9_-]+\.wav)" has no resource loaders \(unrecognized file extension\)\.$')
  names=[];other=[]
  for line in diagnostic:
   match=preload.fullmatch(line)
   if match:names.append(match.group(1))
   else:other.append(line)
  expected=['ERROR: Failed to load script "res://scripts/system/music_director.gd" with error "Parse error".',"ERROR: Failed to create an autoload, script 'res://scripts/system/music_director.gd' is not compiling."]
  if not cold or not names or other!=expected:raise
  metadata=[]
  for name in names:
   original=snapshot/'audio'/name;import_file=Path(str(original)+'.import')
   if not original.is_file() or not import_file.is_file():raise RuntimeError('Cold audio import did not create expected metadata; see '+str(log))
   remap=re.search(r'(?m)^path="res://([^"\r\n]+)"$',import_file.read_text(encoding='utf-8-sig'))
   if not remap:raise RuntimeError('Cold audio remap missing; see '+str(import_file))
   artifact=(snapshot/remap.group(1)).resolve()
   if not artifact.is_relative_to((snapshot/'.godot/imported').resolve()) or not artifact.is_file() or artifact.stat().st_size==0:raise RuntimeError('Cold audio cache incomplete; see '+str(import_file))
   metadata.append({'source':str(original.relative_to(snapshot)),'source_sha256':sha(original),'metadata_sha256':sha(import_file),'imported':str(artifact.relative_to(snapshot)),'imported_sha256':sha(artifact)})
  strict=log.with_name(log.stem+'-clean-retry.log')
  print('BUILD observed cold WAV bootstrap; preserved first diagnostics and requiring one clean editor retry.',flush=True)
  command(args,snapshot,profile,strict)
  return {'first_pass_clean':False,'known_cold_audio_retry':True,'first_log':str(log),'first_log_sha256':sha(log),'strict_retry_log':str(strict),'strict_retry_sha256':sha(strict),'validated_imported_audio':metadata}

def build(args):
 repo=Path(__file__).resolve().parents[1];source=Path(args.source).resolve();context_path=Path(args.manifest).resolve();context=read(context_path);expected=normalized(context['source_sha256'])
 if source_map(source)!=expected:raise ValueError('Input source tree differs from recorded manifest')
 if re.fullmatch(r'[a-z0-9][a-z0-9_-]{0,63}',args.name) is None:raise ValueError('Invalid build name')
 toolchain_path=Path(args.toolchain).resolve();toolchain=read(toolchain_path);engine=Path(toolchain['engine']);assert sha(engine)==toolchain['engine_sha256'];preset=repo/'export_presets.cfg';output=repo/'output/builds/windows'/args.name;snapshot=repo/'.godot/release-snapshots'/args.name
 if not output.resolve().is_relative_to(repo.resolve()) or not snapshot.resolve().is_relative_to(repo.resolve()):raise ValueError('Build paths leave the workspace')
 output.mkdir(parents=True,exist_ok=False);evidence=output/'evidence';evidence.mkdir();profiles=output/'profiles';profiles.mkdir();game=output/'game';game.mkdir();manifest_path=output/'build-manifest.json';frozen_context=evidence/'source-context.json';atomic(frozen_context,context);inputs=runtime_map(source);copy_runtime(source,snapshot);shutil.copy2(preset,snapshot/'export_presets.cfg');assert runtime_map(snapshot)==inputs
 manifest={'schema_version':1,'created_at_utc':datetime.datetime.now(datetime.timezone.utc).isoformat(),'build_name':args.name,'source_root':str(source),'source_context':str(frozen_context),'source_context_sha256':sha(frozen_context),'full_source_count':len(expected),'full_source_sha256':expected,'runtime_source_sha256':inputs,'preset_sha256':sha(preset),'builder_sha256':sha(__file__),'inspector_sha256':sha(repo/'tools/inspect_release_pack.gd'),'toolchain':toolchain,'normal_snapshot':str(snapshot),'normal_game_dir':str(game),'state':'snapshot_prepared','published':False,'clean_second_computer_tested':False};atomic(manifest_path,manifest)
 version_match=re.search(r'(?m)^config/version="([^"\r\n]*)"$',(snapshot/'project.godot').read_text(encoding='utf-8-sig'))
 manifest['application_version']=version_match.group(1) if version_match else ''
 atomic(manifest_path,manifest)
 print('BUILD snapshot prepared; importing runtime resources.',flush=True)
 manifest['runtime_import']=import_runtime(engine,snapshot,profiles/'exporter',evidence/'import.log');atomic(manifest_path,manifest)
 if runtime_map(snapshot)!=inputs:raise RuntimeError('Editor changed monitored runtime inputs during import; evidence retained')
 print('BUILD exporting actual Windows release template.',flush=True)
 command([engine,'--headless','--path',snapshot,'--export-release','Windows Desktop',game/'Blockhold.exe'],snapshot,profiles/'exporter',evidence/'export-release.log')
 assert runtime_map(snapshot)==inputs and source_map(source)==expected
 if not (game/'Blockhold.exe').is_file() or not (game/'Blockhold.pck').is_file():raise RuntimeError('Exporter did not create executable and PCK')
 manifest['normal_export_files']={p.relative_to(game).as_posix():{'sha256':sha(p),'bytes':p.stat().st_size} for p in game.rglob('*') if p.is_file()};manifest['state']='normal_exported';atomic(manifest_path,manifest)
 inspector=output/'inspection-project';inspector.mkdir();(inspector/'project.godot').write_text('config_version=5\n[application]\nconfig/name="Blockhold Export Inspector"\n',encoding='utf-8')
 command([engine,'--headless','--path',inspector,'--script',repo/'tools/inspect_release_pack.gd','--',game/'Blockhold.pck',evidence/'pack-audit.json'],inspector,profiles/'inspector',evidence/'pack-audit.log',120)
 audit=read(evidence/'pack-audit.json');assert audit['passed'] and not audit['forbidden'];manifest['normal_pack_audit']={'path':str(evidence/'pack-audit.json'),'sha256':sha(evidence/'pack-audit.json'),'entry_count':audit['entry_count']}
 notices=game/'ThirdParty';notices.mkdir()
 for name in ['LICENSE.txt','COPYRIGHT.txt']:
  p=engine.parent/name
  if p.exists():shutil.copy2(p,notices/('Godot-'+name))
 if (source/'audio/PROVENANCE.md').exists():shutil.copy2(source/'audio/PROVENANCE.md',game/'AUDIO_PROVENANCE.md')
 cl = source/'docs/project/CHANGELOG.md' if (source/'docs/project/CHANGELOG.md').is_file() else source/'CHANGELOG.md'
 if manifest['application_version'] and cl.is_file():
  shutil.copy2(cl,game/'CHANGELOG.md')
  manifest['change_notes']={'path':str(game/'CHANGELOG.md'),'sha256':sha(game/'CHANGELOG.md')}
 if not args.smoke:
  manifest['state']='normal_export_audited';atomic(manifest_path,manifest);print('BUILD normal release exported and pack audited.',flush=True);return manifest_path
 smoke_snapshot=repo/'.godot/release-snapshots'/(args.name+'-smoke');copy_runtime(snapshot,smoke_snapshot);shutil.copy2(preset,smoke_snapshot/'export_presets.cfg');(smoke_snapshot/'diagnostics').mkdir();shutil.copy2(repo/'tools/release_smoke.gd',smoke_snapshot/'diagnostics/export_smoke.gd');cfg=(smoke_snapshot/'project.godot').read_text(encoding='utf-8-sig');assert cfg.count('[autoload]')==1;cfg=cfg.replace('[autoload]','[autoload]\n\nExportSmoke="*res://diagnostics/export_smoke.gd"',1);(smoke_snapshot/'project.godot').write_text(cfg,encoding='utf-8');cfg=(smoke_snapshot/'export_presets.cfg').read_text(encoding='utf-8-sig').replace('custom_features=""','custom_features="blockhold_export_smoke"',1);(smoke_snapshot/'export_presets.cfg').write_text(cfg,encoding='utf-8');smoke=output/'instrumented-smoke';smoke.mkdir()
 print('BUILD preparing separate instrumented release pack.',flush=True)
 manifest['smoke_runtime_import']=import_runtime(engine,smoke_snapshot,profiles/'exporter',evidence/'smoke-import.log');atomic(manifest_path,manifest)
 command([engine,'--headless','--path',smoke_snapshot,'--export-release','Windows Desktop',smoke/'Blockhold.exe'],smoke_snapshot,profiles/'exporter',evidence/'smoke-export.log')
 assert sha(smoke/'Blockhold.exe')==sha(game/'Blockhold.exe'),'Instrumented run must use identical release executable'
 manifest['smoke_harness_sha256']=sha(repo/'tools/release_smoke.gd');manifest['smoke_snapshot']=str(smoke_snapshot);manifest['instrumented_pack_sha256']=sha(smoke/'Blockhold.pck');manifest['smoke_only_project_config_sha256']=sha(smoke_snapshot/'project.godot');atomic(manifest_path,manifest)
 for group in ['headless','gpu']:
  sample=evidence/('smoke-'+group);sample.mkdir();profile=profiles/('smoke-'+group);report=sample/'result.json';engine_log=sample/'engine.log';arguments=[smoke/'Blockhold.exe','--audio-driver','Dummy','--log-file',engine_log]
  if group=='headless':arguments.append('--headless')
  arguments += ['--','--smoke-profile',profile,'--smoke-report',report]
  print('BUILD running real release smoke '+group+'.',flush=True)
  with desktop_lock(group=='gpu'):command(arguments,smoke,profile,sample/'process.log',600,engine_log)
  data=read(report);assert data['passed'] and not data['facts']['editor_feature'];manifest['smoke_'+group]={'report':str(report),'sha256':sha(report),'checks':data['checks'],'facts':data['facts']};atomic(manifest_path,manifest)
 print('BUILD capturing normal release startup.',flush=True)
 normal_boot=evidence/'normal-boot';normal_boot.mkdir();engine_log=normal_boot/'engine.log'
 with desktop_lock(True):command([game/'Blockhold.exe','--audio-driver','Dummy','--log-file',engine_log,'--write-movie',normal_boot/'frame.png','--quit-after','12'],game,profiles/'normal-boot',normal_boot/'process.log',120,engine_log)
 frames=sorted(normal_boot.glob('*.png'));assert frames,'Normal release did not record startup frames';manifest['normal_boot_frames']=[{'path':str(p),'sha256':sha(p)} for p in frames]
 assert runtime_map(snapshot)==inputs and source_map(source)==expected
 assert sha(Path(toolchain['engine_source']))==toolchain['engine_sha256']
 assert all(sha(Path(value['source']))==value['sha256'] for value in toolchain['templates'].values())
 manifest['installed_engine_and_templates_unchanged']=True
 manifest['normal_export_files']={p.relative_to(game).as_posix():{'sha256':sha(p),'bytes':p.stat().st_size} for p in game.rglob('*') if p.is_file()};bundle=output/(args.name+'.zip')
 with zipfile.ZipFile(bundle,'x',zipfile.ZIP_DEFLATED) as archive:
  for p in game.rglob('*'):
   if p.is_file():archive.write(p,Path('Blockhold')/p.relative_to(game))
 manifest.update(state='export_and_runtime_smoke_passed',normal_bundle={'path':str(bundle),'sha256':sha(bundle),'bytes':bundle.stat().st_size},normal_and_instrumented_binaries_identical=True,normal_snapshot_still_matches_inputs=True,normal_pack_contains_smoke_harness=False);atomic(manifest_path,manifest);print('PASS: local Windows release exported, audited and exercised without editor; '+str(manifest_path),flush=True);return manifest_path

def main():
 parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--source',required=True);parser.add_argument('--manifest',required=True);parser.add_argument('--toolchain',required=True);parser.add_argument('--name',required=True);parser.add_argument('--smoke',action='store_true');args=parser.parse_args()
 if os.name!='nt':parser.error('This preset and runtime validation target Windows')
 try:build(args);return 0
 except (OSError,ValueError,KeyError,AssertionError,RuntimeError,subprocess.TimeoutExpired) as error:print('FAIL: Windows release: '+str(error),file=sys.stderr);return 1
if __name__=='__main__':raise SystemExit(main())
