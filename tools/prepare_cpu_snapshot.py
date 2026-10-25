"""Prepare immutable CPU snapshots including Godot UID sidecars, without starting tests."""
from __future__ import annotations
import argparse,hashlib,json,re,shutil
from pathlib import Path
from run_checkpointed_regression import sources,normalized,atomic_json
FOLDERS=('scripts','scenes','data','tests','audio')
UID=re.compile(r'uid://[a-z0-9]+\Z')
def digest(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def auxiliary(root):
 result={}
 for folder in FOLDERS:
  for p in (root/folder).rglob('*.uid'):
   if p.is_symlink():raise ValueError('UID snapshot cannot follow symlink')
   result[p.relative_to(root).as_posix().lower()]=digest(p)
 if (root/'icon.svg').is_file():result['icon.svg']=digest(root/'icon.svg')
 return result

def validate_uids(root):
 seen={};count=0
 for folder in FOLDERS:
  for p in (root/folder).rglob('*.uid'):
   value=p.read_text(encoding='utf-8-sig').strip()
   if not UID.fullmatch(value):raise ValueError('Malformed UID sidecar: '+str(p))
   if value in seen:raise ValueError('Duplicate resource UID: '+str(p)+' and '+str(seen[value]))
   seen[value]=p
 for p in (root/'scenes').rglob('*.tscn'):
  for tag in re.findall(r'\[ext_resource\s+[^\]]+\]',p.read_text(encoding='utf-8-sig')):
   values=dict(re.findall(r'(\w+)="([^"]*)"',tag))
   if values.get('type')!='Script' or 'uid' not in values:continue
   resource=values.get('path','')
   if not resource.startswith('res://') or '..' in Path(resource[6:]).parts:raise ValueError('Unsupported scene script path')
   target=root/resource[6:];sidecar=Path(str(target)+'.uid')
   if not target.is_file() or not sidecar.is_file() or sidecar.read_text(encoding='utf-8-sig').strip()!=values['uid']:
    raise ValueError('Scene script UID mismatch: '+str(p)+' -> '+resource)
   count+=1
 return count

def gpu_suite_names(script):
 # Read only the literal GPU registry used by the native PowerShell runner.
 # A changed/computed registry is rejected rather than guessed.
 statements=list(re.finditer(r'(?m)^[ \t]*\$gpuTests\b',script))
 pattern=r"(?m)^[ \t]*\$gpuTests[ \t]*(\+?=)[ \t]*(@\([^)]*\)|'[a-z0-9_]+_test\.gd')[ \t]*\r?$"
 declarations=list(re.finditer(pattern,script))
 if not statements or len(statements)!=len(declarations):raise ValueError('Unsupported GPU registry syntax')
 initialized=False;names=set()
 for match in declarations:
  operator,expression=match.groups()
  if operator=='=':
   if initialized:raise ValueError('Repeated GPU registry initialization')
   initialized=True
  elif not initialized:raise ValueError('GPU registry append before initialization')
  body=expression[2:-1] if expression.startswith('@(') else expression
  values=re.findall(r"'([a-z0-9_]+_test\.gd)'",body)
  residue=re.sub(r"'[a-z0-9_]+_test\.gd'",'',body)
  if re.sub(r'[\s,]','',residue):raise ValueError('Nonliteral GPU registry entry')
  names.update(values)
 return names

def ensure_cpu_tests(root,selected):
 if not isinstance(selected,list) or not selected or len(selected)!=len(set(selected)) or any(not isinstance(t,str) or re.fullmatch(r'[a-z0-9_]+_test\.gd',t) is None for t in selected):raise ValueError('Invalid CPU test selection')
 gpu=gpu_suite_names((root/'tests/run_regression.ps1').read_text(encoding='utf-8-sig'))
 forbidden=gpu.intersection(selected)
 if forbidden:raise ValueError('GPU suite listed as CPU: '+', '.join(sorted(forbidden)))

def verify_snapshot(root,manifest):
 root=Path(root).resolve()
 if manifest.get('gpu_tests')!=[]:raise ValueError('GPU-enabled manifest is not CPU-only')
 ensure_cpu_tests(root,manifest['cpu_tests'])
 if sources(root)!=normalized(manifest['source_sha256']):raise ValueError('Snapshot monitored sources changed')
 if auxiliary(root)!=manifest['auxiliary_sha256']:raise ValueError('Snapshot UID/icon metadata changed')
 return validate_uids(root)

def prepare_snapshot(source,baseline,target,tests=None):
 source=Path(source).resolve();target=Path(target).resolve()
 workspace=source/'.godot'
 if target==workspace or not target.is_relative_to(workspace):raise ValueError('Snapshot target must be a new directory inside source/.godot')
 if target.exists():raise ValueError('Snapshot target already exists; original files preserved')
 expected=normalized(baseline['source_sha256'])
 if sources(source)!=expected:raise ValueError('Main sources changed; no snapshot created')
 selected=list(baseline['cpu_tests'] if tests is None else tests)
 if not selected or len(selected)!=len(set(selected)) or any(t not in baseline['cpu_tests'] or re.fullmatch(r'[a-z0-9_]+_test\.gd',t) is None for t in selected):raise ValueError('Select distinct CPU tests from baseline only')
 ensure_cpu_tests(source,selected)
 aux=auxiliary(source);references=validate_uids(source)
 for name in [*expected,*aux]:
  p=source/name
  if p.is_symlink() or not p.resolve().is_relative_to(source):raise ValueError('Snapshot source leaves workspace')
 target.mkdir(parents=True,exist_ok=False)
 for name in [*expected,*aux]:
  dest=target/name;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(source/name,dest)
 (target/'output').mkdir()
 manifest={'root':str(target),'source_count':len(expected),'source_sha256':expected,'auxiliary_count':len(aux),'auxiliary_sha256':aux,
  'scene_script_uid_references':references,'cpu_tests':selected,'gpu_tests':[],
  'scope':'Prepared CPU-only snapshot, not a completed test result. UID sidecars and icon separately fingerprinted; generated import/cache files excluded.'}
 verify_snapshot(target,manifest)
 atomic_json(target/'output/snapshot-manifest.json',manifest)
 return manifest

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--source',type=Path,required=True);p.add_argument('--baseline',type=Path,required=True);p.add_argument('--destination',type=Path,required=True);p.add_argument('--test',action='append');args=p.parse_args()
 baseline=json.loads(args.baseline.read_text(encoding='utf-8-sig'));m=prepare_snapshot(args.source,baseline,args.destination,args.test)
 print(json.dumps({'root':m['root'],'sources':m['source_count'],'auxiliary':m['auxiliary_count'],'cpu_suites':len(m['cpu_tests']),'tests_started':False}))
if __name__=='__main__':main()
