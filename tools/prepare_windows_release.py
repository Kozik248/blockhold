"""Prepare an isolated Windows export toolchain from an installed Godot editor.

Existing editor settings and installed templates are read only. The helper uses
same-volume hardlinks (or copies) in .godot and records source file hashes.
"""
from pathlib import Path
import argparse,hashlib,json,os,re,shutil,subprocess,sys

def sha(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()
def prepare(engine,output,template_dir=None):
 repo=Path(__file__).resolve().parents[1];engine=Path(engine).resolve();output=Path(output).resolve()
 if not output.is_relative_to(repo):raise ValueError('Toolchain metadata must stay in the workspace')
 version=subprocess.run([str(engine),'--version'],capture_output=True,text=True,encoding='utf-8',errors='replace',timeout=30)
 if version.returncode!=0:raise ValueError('Editor version query failed')
 match=re.match(r'^(\d+\.\d+(?:\.\d+)?)\.([a-zA-Z0-9]+)',version.stdout.strip())
 if not match:raise ValueError('Unrecognized Godot version string')
 template_version=match[1]+'.'+match[2];candidates=[Path(template_dir).resolve()] if template_dir else [engine.parent/'editor_data/export_templates'/template_version,Path(os.environ.get('APPDATA',''))/'Godot/export_templates'/template_version]
 templates=next((p for p in candidates if (p/'windows_release_x86_64.exe').is_file()),None)
 if templates is None:raise ValueError('Matching x86_64 Windows export templates not found; pass --templates')
 version_file=templates/'version.txt'
 if not version_file.is_file() or version_file.read_text().strip()!=template_version:raise ValueError('Template version differs from editor')
 root=repo/'.godot/windows-release-toolchains'/sha(engine)[:16];root.mkdir(parents=True,exist_ok=True);assert root.resolve().is_relative_to(repo.resolve())
 def link_copy(source,target):
  if target.exists():
   if sha(source)!=sha(target):raise ValueError('Existing private toolchain file differs: '+str(target))
   return
  try:os.link(source,target)
  except OSError:shutil.copy2(source,target)
  if sha(source)!=sha(target):raise ValueError('Toolchain copy hash mismatch')
 private_engine=root/engine.name;link_copy(engine,private_engine)
 for name in ['steam_api64.dll','LICENSE.txt','COPYRIGHT.txt']:
  if (engine.parent/name).is_file():link_copy(engine.parent/name,root/name)
 marker=root/'._sc_'
 if not marker.exists():marker.write_text('',encoding='utf-8')
 destination=root/'editor_data/export_templates'/template_version;destination.mkdir(parents=True,exist_ok=True);records={}
 for source in templates.iterdir():
  if source.is_file() and (source.name=='version.txt' or source.name.startswith('windows_') and 'x86_64' in source.name or source.suffix=='.dll'):
   link_copy(source,destination/source.name);records[source.name]={'source':str(source),'sha256':sha(source),'size':source.stat().st_size}
 private_version=subprocess.run([str(private_engine),'--version'],capture_output=True,text=True,encoding='utf-8',errors='replace',timeout=30)
 if private_version.returncode!=0 or private_version.stdout.strip()!=version.stdout.strip():raise ValueError('Private editor version differs')
 data={'engine':str(private_engine),'engine_source':str(engine),'engine_sha256':sha(engine),'engine_version':version.stdout.strip(),'templates':records,'source_templates_version':template_version,'self_contained_editor_settings_root':str(root/'editor_data'),'existing_installation_unchanged':True,'preparer_sha256':sha(__file__),'official_export_docs':'https://docs.godotengine.org/en/4.7/tutorials/export/exporting_projects.html','windows_docs':'https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_windows.html'};output.parent.mkdir(parents=True,exist_ok=True);temporary=output.with_suffix(output.suffix+'.tmp');temporary.write_text(json.dumps(data,indent=2)+'\n',encoding='utf-8');os.replace(temporary,output);return data

def main():
 parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--engine',required=True);parser.add_argument('--templates');parser.add_argument('--output',default='output/windows-release-toolchain.json');args=parser.parse_args()
 try:data=prepare(args.engine,args.output,args.templates);print('PASS: isolated Windows export toolchain '+data['engine_version']);return 0
 except (OSError,ValueError,subprocess.TimeoutExpired) as error:print('FAIL: export toolchain: '+str(error),file=sys.stderr);return 1
if __name__=='__main__':raise SystemExit(main())
