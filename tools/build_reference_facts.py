"""Build a named static-facts dataset without promoting metadata to runtime measurements."""
from __future__ import annotations
import argparse,copy,hashlib,json
from pathlib import Path
import build_reference_evidence_index as evidence
SPECS={row[0]:row for row in evidence.SPECS}
MAX_BYTES=8*1024*1024

def whole(value,low,high):return type(value) is int and low<=value<=high

def load(path):
 raw=Path(path).read_bytes()
 if len(raw)>MAX_BYTES:raise ValueError('Reference JSON exceeds bound')
 return raw,json.loads(raw.decode('utf-8-sig'),object_pairs_hook=evidence.unique_object,parse_constant=evidence.nonfinite)

def digest(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()

def pointer(*parts):return "/"+"/".join(str(part).replace("~","~0").replace("/","~1") for part in parts)

def build(index,report_dir):
 if not isinstance(index,dict) or not whole(index.get('schema_version'),1,1) or index.get('origin')!='installed_reference_evidence_index' or index.get('runtime_observed') is not False or index.get('target_game_version_verified') is not False or index.get('sources_currently_match') is not True:
  raise ValueError('Static verified index required')
 reports=index.get('reports');sources=index.get('sources')
 if not isinstance(reports,list) or not whole(index.get('report_count'),1,32) or index['report_count']!=len(reports) or not isinstance(sources,list) or not whole(index.get('source_count'),1,512) or index['source_count']!=len(sources):raise ValueError('Invalid index counts')
 installation=index.get('installation_root')
 if not isinstance(installation,str) or not installation:raise ValueError('Missing installation root')
 installation=Path(installation).resolve();report_dir=Path(report_dir).resolve();source_map={}
 for source in sources:
  if not isinstance(source,dict) or not isinstance(source.get('path'),str) or not isinstance(source.get('sha256'),str) or not evidence.SHA.fullmatch(source['sha256']):raise ValueError('Malformed source provenance')
  path=Path(source['path']).resolve();key=str(path).casefold()
  if installation not in path.parents or key in source_map or digest(path)!=source['sha256']:raise ValueError('Installed source escaped, duplicated or changed')
  source_map[key]=source['sha256']
 assemblies=[value for key,value in source_map.items() if Path(key).name.casefold()=='assembly-csharp-firstpass.dll']
 if len(assemblies)!=1 or assemblies[0]!=index.get('assembly_sha256'):raise ValueError('Authoritative assembly mismatch')
 entries=[];ids=set();domains=[]
 for row in reports:
  if not isinstance(row,dict) or not isinstance(row.get('id'),str) or row['id'] not in SPECS or row['id'] in ids:raise ValueError('Unknown or duplicate report domain')
  ids.add(row['id']);spec=SPECS[row['id']];_,filename,origin,collection,subject_key,runtime_flag=spec
  if row.get('origin')!=origin or row.get('runtime_observed') is not False or not isinstance(row.get('report'),str):raise ValueError('Unexpected static report origin')
  path=Path(row['report']).resolve()
  if path.parent!=report_dir or path.name!=filename:raise ValueError('Report escapes its named directory/domain')
  raw,report=load(path)
  if hashlib.sha256(raw).hexdigest()!=row.get('report_sha256'):raise ValueError('Report fingerprint changed')
  if not isinstance(report,dict) or not whole(report.get('schema_version'),1,1) or report.get('origin')!=origin or report.get(runtime_flag) is not False:raise ValueError('Report is not unobserved static evidence')
  subjects=evidence.subject_names(report,collection,subject_key)
  if not whole(row.get('subject_count'),1,4096) or row['subject_count']!=len(subjects) or row.get('subjects')!=subjects:raise ValueError('Index subjects do not match report')
  local=set()
  for source,sha in evidence.source_pairs(report):
   if not isinstance(source,str):raise ValueError('Malformed report source')
   key=str(Path(source).resolve()).casefold()
   if source_map.get(key)!=sha:raise ValueError('Report source is not bound to index')
   local.add(key)
  if not local or not whole(row.get('source_count'),1,512) or row['source_count']!=len(local):raise ValueError('Report source count mismatch')
  if collection is None:
   records=[(name,pointer(name),report[name]) for name in subjects]
  elif subject_key is None:
   records=[(name,pointer(collection,name),report[collection][name]) for name in subjects]
  else:
   records=sorted([(item[subject_key],pointer(collection,i),item) for i,item in enumerate(report[collection])],key=lambda item:item[0])
  for name,locator,value in records:
   entries.append({'id':row['id']+'::'+name,'domain':row['id'],'subject':name,'origin':origin,'report':filename,'report_sha256':row['report_sha256'],'locator':locator,'installed_static':copy.deepcopy(value),'runtime_measurement':{'status':'unobserved','value':None,'evidence':[]}})
   if len(entries)>4096:raise ValueError('Static dataset exceeds entry bound')
  domains.append({'id':row['id'],'report':filename,'subjects':len(records),'origin':origin})
 return {'schema_version':1,'origin':'installed_static_reference_facts','target_game_version_verified':False,'runtime_observed':False,'source_count':len(source_map),'report_count':len(domains),'entry_count':len(entries),'index_semantic_sha256':hashlib.sha256(json.dumps(index,sort_keys=True,separators=(',',':'),allow_nan=False).encode('utf-8')).hexdigest(),'domains':sorted(domains,key=lambda row:row['id']),'entries':sorted(entries,key=lambda row:row['id']),'notes':['Named installed-static facts are preserved with report hashes and JSON locators; no runtime observation is filled.','Domain subjects include methods, templates and presets, and are not a count of unique game entities or plan completion.','Factory capacities are not automatically physical build costs; work/tick fields are not converted into seconds; template maxima are not starting HP.','No assets are copied and no game code, account state or user saves are executed/read. Default game catalogs and balance are unchanged.']}

def markdown(catalog):
 lines=['# Named installed-static reference facts','',f"Reports: {catalog['report_count']}; verified installed sources: {catalog['source_count']}; domain entries: {catalog['entry_count']}.",'Runtime observations and target semantic game version remain unverified. Entry counts are not unique entities or a completion percentage.','','| Domain | Subjects | Static report |','| --- | ---: | --- |']
 for row in catalog['domains']:lines.append(f"| {row['id']} | {row['subjects']} | [{row['report']}]({row['report']}) |")
 lines+=['','Each JSON entry preserves the original static subtree, report SHA-256 and locator beside an explicitly unobserved runtime field. No numeric value is transferred into gameplay configuration.','']
 return '\n'.join(lines)

def main():
 parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--index',type=Path,required=True);parser.add_argument('--output-prefix',type=Path,required=True);args=parser.parse_args();_,index=load(args.index);catalog=build(index,args.index.parent)
 for suffix,text in [('json',json.dumps(catalog,ensure_ascii=False,indent=2)+'\n'),('md',markdown(catalog))]:
  path=args.output_prefix.with_suffix('.'+suffix);temporary=path.with_suffix(path.suffix+'.tmp');temporary.write_text(text,encoding='utf-8');temporary.replace(path)
 print('Built',catalog['entry_count'],'named static entries from',catalog['report_count'],'reports; all runtime measurements remain unobserved.')
if __name__=='__main__':main()
