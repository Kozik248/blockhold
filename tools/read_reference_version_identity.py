"""Bind selected serialized release metadata to complete version-tracker CIL, never execute it."""
from __future__ import annotations
import argparse,hashlib,json,re,copy
from pathlib import Path
from read_reference_combat_timing import read_reference as read_il,type_token_row
from read_reference_job_modifiers import offsets,instruction
from read_reference_column_surfaces import branch
from read_reference_atlas_lookup import field_type
from read_reference_characters import component_info,component_payload
A="Brix.NewUI.VersionDisplay.VersionTracker"
V=".Version"
VERSION_FIELDS=("data","date","major","minor","release","release_name","rev","protocol_version","save_version")
SHAPES={'Brix.NewUI.VersionDisplay.VersionTracker::get_version': [('ldarg.0', None, {}),
                                                           ('ldfld',
                                                            'Brix.NewUI.VersionDisplay.VersionTracker::_version',
                                                            {}),
                                                           ('dup', None, {}),
                                                           ('brtrue', 13, {}),
                                                           ('pop', None, {}),
                                                           ('ldarg.0', None, {}),
                                                           ('ldarg.0', None, {}),
                                                           ('ldfld',
                                                            'Brix.NewUI.VersionDisplay.VersionTracker::textAsset',
                                                            {}),
                                                           ('call',
                                                            '.Version::CreateFromText',
                                                            {'signature': '000112c00049cc128389'}),
                                                           ('dup', None, {}),
                                                           ('stloc.0', None, {}),
                                                           ('stfld',
                                                            'Brix.NewUI.VersionDisplay.VersionTracker::_version',
                                                            {}),
                                                           ('ldloc.0', None, {}),
                                                           ('ret', None, {})],
 'Brix.NewUI.VersionDisplay.VersionTracker::get_DisplayVersion': [('ldarg.0', None, {}),
                                                                  ('call',
                                                                   'Brix.NewUI.VersionDisplay.VersionTracker::get_version',
                                                                   {'signature': '200012c00049cc'}),
                                                                  ('callvirt',
                                                                   '.Version::GetDisplayVersion',
                                                                   {'signature': '20000e'}),
                                                                  ('ret', None, {})],
 'Brix.NewUI.VersionDisplay.VersionTracker::get_SemanticVersion': [('ldarg.0', None, {}),
                                                                   ('call',
                                                                    'Brix.NewUI.VersionDisplay.VersionTracker::get_version',
                                                                    {'signature': '200012c00049cc'}),
                                                                   ('callvirt',
                                                                    '.Version::GetSemanticVersion',
                                                                    {'signature': '20000e'}),
                                                                   ('ret', None, {})],
 'Brix.NewUI.VersionDisplay.VersionTracker::get_SaveVersion': [('ldarg.0', None, {}),
                                                               ('call',
                                                                'Brix.NewUI.VersionDisplay.VersionTracker::get_version',
                                                                {'signature': '200012c00049cc'}),
                                                               ('ldfld', '.Version::save_version', {}),
                                                               ('ret', None, {})],
 'Brix.NewUI.VersionDisplay.VersionTracker::get_ProtocolVersion': [('ldarg.0', None, {}),
                                                                   ('call',
                                                                    'Brix.NewUI.VersionDisplay.VersionTracker::get_version',
                                                                    {'signature': '200012c00049cc'}),
                                                                   ('ldfld',
                                                                    '.Version::protocol_version',
                                                                    {}),
                                                                   ('ret', None, {})],
 '.Version::GetDisplayVersion': [('ldc.i4.s', 18, {}),
                                 ('newarr', 'System.String', {}),
                                 ('dup', None, {}),
                                 ('ldc.i4.0', None, {}),
                                 ('ldarg.0', None, {}),
                                 ('ldfld', '.Version::release_name', {}),
                                 ('stelem.ref', None, {}),
                                 ('dup', None, {}),
                                 ('ldc.i4.1', None, {}),
                                 ('ldstr', ' ', {}),
                                 ('stelem.ref', None, {}),
                                 ('dup', None, {}),
                                 ('ldc.i4.2', None, {}),
                                 ('ldarg.0', None, {}),
                                 ('ldfld', '.Version::date', {}),
                                 ('stelem.ref', None, {}),
                                 ('dup', None, {}),
                                 ('ldc.i4.3', None, {}),
                                 ('ldstr', ' ', {}),
                                 ('stelem.ref', None, {}),
                                 ('dup', None, {}),
                                 ('ldc.i4.4', None, {}),
                                 ('ldarg.0', None, {}),
                                 ('ldfld', '.Version::release', {}),
                                 ('stelem.ref', None, {}),
                                 ('dup', None, {}),
                                 ('ldc.i4.5', None, {}),
                                 ('ldstr', '.', {}),
                                 ('stelem.ref', None, {}),
                                 ('dup', None, {}),
                                 ('ldc.i4.6', None, {}),
                                 ('ldarg.0', None, {}),
                                 ('ldfld', '.Version::major', {}),
                                 ('stelem.ref', None, {}),
                                 ('dup', None, {}),
                                 ('ldc.i4.7', None, {}),
                                 ('ldstr', '.', {}),
                                 ('stelem.ref', None, {}),
                                 ('dup', None, {}),
                                 ('ldc.i4.8', None, {}),
                                 ('ldarg.0', None, {}),
                                 ('ldfld', '.Version::minor', {}),
                                 ('stelem.ref', None, {}),
                                 ('dup', None, {}),
                                 ('ldc.i4.s', 9, {}),
                                 ('ldstr', '.', {}),
                                 ('stelem.ref', None, {}),
                                 ('dup', None, {}),
                                 ('ldc.i4.s', 10, {}),
                                 ('ldarg.0', None, {}),
                                 ('ldfld', '.Version::rev', {}),
                                 ('stelem.ref', None, {}),
                                 ('dup', None, {}),
                                 ('ldc.i4.s', 11, {}),
                                 ('ldstr', ' (', {}),
                                 ('stelem.ref', None, {}),
                                 ('dup', None, {}),
                                 ('ldc.i4.s', 12, {}),
                                 ('ldarg.0', None, {}),
                                 ('ldfld', '.Version::data', {}),
                                 ('stelem.ref', None, {}),
                                 ('dup', None, {}),
                                 ('ldc.i4.s', 13, {}),
                                 ('ldstr', ', ', {}),
                                 ('stelem.ref', None, {}),
                                 ('dup', None, {}),
                                 ('ldc.i4.s', 14, {}),
                                 ('ldarg.0', None, {}),
                                 ('ldfld', '.Version::save_version', {}),
                                 ('stelem.ref', None, {}),
                                 ('dup', None, {}),
                                 ('ldc.i4.s', 15, {}),
                                 ('ldstr', ', ', {}),
                                 ('stelem.ref', None, {}),
                                 ('dup', None, {}),
                                 ('ldc.i4.s', 16, {}),
                                 ('ldarg.0', None, {}),
                                 ('ldfld', '.Version::protocol_version', {}),
                                 ('stelem.ref', None, {}),
                                 ('dup', None, {}),
                                 ('ldc.i4.s', 17, {}),
                                 ('ldstr', ')', {}),
                                 ('stelem.ref', None, {}),
                                 ('call', 'System.String::Concat', {'signature': '00010e1d0e'}),
                                 ('ret', None, {})],
 '.Version::GetSemanticVersion': [('ldstr', '{0}.{1}.{2}.{3}', {}),
                                  ('ldc.i4.4', None, {}),
                                  ('newarr', 'System.Object', {}),
                                  ('dup', None, {}),
                                  ('ldc.i4.0', None, {}),
                                  ('ldarg.0', None, {}),
                                  ('ldfld', '.Version::release', {}),
                                  ('stelem.ref', None, {}),
                                  ('dup', None, {}),
                                  ('ldc.i4.1', None, {}),
                                  ('ldarg.0', None, {}),
                                  ('ldfld', '.Version::major', {}),
                                  ('stelem.ref', None, {}),
                                  ('dup', None, {}),
                                  ('ldc.i4.2', None, {}),
                                  ('ldarg.0', None, {}),
                                  ('ldfld', '.Version::minor', {}),
                                  ('stelem.ref', None, {}),
                                  ('dup', None, {}),
                                  ('ldc.i4.3', None, {}),
                                  ('ldarg.0', None, {}),
                                  ('ldfld', '.Version::rev', {}),
                                  ('stelem.ref', None, {}),
                                  ('call', 'System.String::Format', {'signature': '00020e0e1d1c'}),
                                  ('ret', None, {})],
 '.Version::CreateFromText': [('ldsfld', 'Brix.NewUI.VersionDisplay.VersionTracker::logger', {}),
                              ('ldstr', 'version.txt : ', {}),
                              ('ldarg.0', None, {}),
                              ('callvirt', 'UnityEngine.TextAsset::get_text', {'signature': '20000e'}),
                              ('call', 'System.String::Concat', {'signature': '00020e0e0e'}),
                              ('callvirt', 'Brix.Utils.Logging.BrixLogger::Info', {'signature': '2001011c'}),
                              ('ldarg.0', None, {}),
                              ('callvirt', 'UnityEngine.TextAsset::get_text', {'signature': '20000e'}),
                              ('call',
                               'Newtonsoft.Json.JsonConvert::DeserializeObject',
                               {'signature': '1001011e000e',
                                'generic_signature': '0a0112c00049cc',
                                'generic_type': '.Version'}),
                              ('ret', None, {})],
 '.Version::.ctor': [('ldarg.0', None, {}),
                     ('ldsfld', 'System.String::Empty', {}),
                     ('stfld', '.Version::data', {}),
                     ('ldarg.0', None, {}),
                     ('ldsfld', 'System.String::Empty', {}),
                     ('stfld', '.Version::date', {}),
                     ('ldarg.0', None, {}),
                     ('ldsfld', 'System.String::Empty', {}),
                     ('stfld', '.Version::major', {}),
                     ('ldarg.0', None, {}),
                     ('ldsfld', 'System.String::Empty', {}),
                     ('stfld', '.Version::minor', {}),
                     ('ldarg.0', None, {}),
                     ('ldsfld', 'System.String::Empty', {}),
                     ('stfld', '.Version::release', {}),
                     ('ldarg.0', None, {}),
                     ('ldsfld', 'System.String::Empty', {}),
                     ('stfld', '.Version::release_name', {}),
                     ('ldarg.0', None, {}),
                     ('ldsfld', 'System.String::Empty', {}),
                     ('stfld', '.Version::rev', {}),
                     ('ldarg.0', None, {}),
                     ('ldsfld', 'System.String::Empty', {}),
                     ('stfld', '.Version::protocol_version', {}),
                     ('ldarg.0', None, {}),
                     ('ldsfld', 'System.String::Empty', {}),
                     ('stfld', '.Version::save_version', {}),
                     ('ldarg.0', None, {}),
                     ('call', 'System.Object::.ctor', {'signature': '200001'}),
                     ('ret', None, {})],
 'Brix.NewUI.VersionDisplay.VersionTracker::.ctor': [('ldarg.0', None, {}),
                                                     ('call',
                                                      'UnityEngine.MonoBehaviour::.ctor',
                                                      {'signature': '200001'}),
                                                     ('ret', None, {})]}
DECLARATIONS={'fields': {'Brix.NewUI.VersionDisplay.VersionTracker::logger': {'signature': '061287d1',
                                                                 'type': {'kind': 'class',
                                                                          'type': 'Brix.Utils.Logging.BrixLogger'},
                                                                 'static': True},
            'Brix.NewUI.VersionDisplay.VersionTracker::textAsset': {'signature': '06128389',
                                                                    'type': {'kind': 'class',
                                                                             'type': 'UnityEngine.TextAsset'},
                                                                    'static': False},
            'Brix.NewUI.VersionDisplay.VersionTracker::_version': {'signature': '0612c00049cc',
                                                                   'type': {'kind': 'class',
                                                                            'type': '.Version'},
                                                                   'static': False},
            '.Version::data': {'signature': '060e',
                               'type': {'kind': 'primitive', 'type': 'System.String'},
                               'static': False},
            '.Version::date': {'signature': '060e',
                               'type': {'kind': 'primitive', 'type': 'System.String'},
                               'static': False},
            '.Version::major': {'signature': '060e',
                                'type': {'kind': 'primitive', 'type': 'System.String'},
                                'static': False},
            '.Version::minor': {'signature': '060e',
                                'type': {'kind': 'primitive', 'type': 'System.String'},
                                'static': False},
            '.Version::release': {'signature': '060e',
                                  'type': {'kind': 'primitive', 'type': 'System.String'},
                                  'static': False},
            '.Version::release_name': {'signature': '060e',
                                       'type': {'kind': 'primitive', 'type': 'System.String'},
                                       'static': False},
            '.Version::rev': {'signature': '060e',
                              'type': {'kind': 'primitive', 'type': 'System.String'},
                              'static': False},
            '.Version::protocol_version': {'signature': '060e',
                                           'type': {'kind': 'primitive', 'type': 'System.String'},
                                           'static': False},
            '.Version::save_version': {'signature': '060e',
                                       'type': {'kind': 'primitive', 'type': 'System.String'},
                                       'static': False}},
 'version_parents': ['Brix.NewUI.VersionDisplay.VersionTracker'],
 'methods': {'Brix.NewUI.VersionDisplay.VersionTracker::.ctor': {'signature': '200001', 'rva': 2089396},
             'Brix.NewUI.VersionDisplay.VersionTracker::get_SaveVersion': {'signature': '20000e',
                                                                           'rva': 2089404},
             'Brix.NewUI.VersionDisplay.VersionTracker::get_ProtocolVersion': {'signature': '20000e',
                                                                               'rva': 2089420},
             'Brix.NewUI.VersionDisplay.VersionTracker::get_DisplayVersion': {'signature': '20000e',
                                                                              'rva': 2089436},
             'Brix.NewUI.VersionDisplay.VersionTracker::get_SemanticVersion': {'signature': '20000e',
                                                                               'rva': 2089452},
             'Brix.NewUI.VersionDisplay.VersionTracker::get_version': {'signature': '200012c00049cc',
                                                                       'rva': 2089468},
             '.Version::.ctor': {'signature': '200001', 'rva': 2089544},
             '.Version::GetSemanticVersion': {'signature': '20000e', 'rva': 2089664},
             '.Version::GetDisplayVersion': {'signature': '20000e', 'rva': 2089720},
             '.Version::CreateFromText': {'signature': '000112c00049cc128389', 'rva': 2089908}}}

def read_declarations(pe):
 from dncil.clr.token import Token
 def name(t):return str(t.TypeNamespace)+"."+str(t.TypeName)
 def resolve(encoded):
  if encoded&3 not in [0,1] or encoded>>2<1:raise ValueError("Unsupported version field type token")
  return name(type_token_row(pe,Token(({0:2,1:1}[encoded&3]<<24)|(encoded>>2))))
 fields={};parents=[];selected={}
 for typ in pe.net.mdtables.TypeDef.rows:
  n=name(typ)
  if n not in [A,V]:continue
  if n in selected:raise ValueError("Ambiguous version declaring type")
  selected[n]=typ
  for f in typ.FieldList:
   raw=f.row.Signature.value;fields[n+"::"+str(f.row.Name)]={"signature":raw.hex(),"type":field_type(raw,resolve),"static":bool(f.row.Flags.fdStatic)}
 for row in pe.net.mdtables.NestedClass.rows:
  if name(row.NestedClass.row)==V:parents.append(name(row.EnclosingClass.row))
 methods={}
 for n,t in selected.items():
  for method in t.MethodList:
   full=n+"::"+str(method.row.Name)
   if full not in SHAPES:continue
   if full in methods:raise ValueError("Ambiguous selected version method")
   methods[full]={"signature":method.row.Signature.value.hex(),"rva":method.row.Rva}
 return {"fields":fields,"version_parents":parents,"methods":methods}

def verify_declarations(value):
 if not isinstance(value,dict) or value!=DECLARATIONS:raise ValueError("Selected version fields, storage, methods or nested parent changed")
 for row in value["fields"].values():
  if type(row.get("static")) is not bool:raise ValueError("Version storage flag must be Boolean")
 return {"selected_fields":len(value["fields"]),"nested_version_parent":A,"all_version_members_are_instance_strings":True}

def verify_flow(rows,name):
 offsets(rows)
 if name not in SHAPES or len(rows)!=len(SHAPES[name]):raise ValueError("Incomplete or unsupported version flow")
 for i,(op,value,attributes) in enumerate(SHAPES[name]):
  if branch(op):value=rows[value]["offset"]
  instruction(rows[i],op,value)
  if set(rows[i])!={"op","value","offset"}|set(attributes) or any(rows[i].get(k)!=v for k,v in attributes.items()):raise ValueError("Version call signature, generic argument or metadata changed")
 return {"scope":"complete normal flow; no exception handlers","runtime_observed":False,"json_generic_target_verified":name==V+"::CreateFromText","string_defaults_verified":name==V+"::.ctor"}

def pointer(value):
 if not isinstance(value,dict) or set(value)!={"m_FileID","m_PathID"} or any(type(v) is not int for v in value.values()) or not 0<=value["m_FileID"]<=32 or not 1<=value["m_PathID"]<=0x7fffffffffffffff:raise ValueError("Invalid version object pointer")
 return dict(value)

def tracker(value):
 expected={"m_GameObject":{"m_FileID":0,"m_PathID":27},"m_Enabled":1,"m_Script":{"m_FileID":1,"m_PathID":1716},"m_Name":"","textAsset":{"m_FileID":3,"m_PathID":37}}
 if not isinstance(value,dict) or set(value)!=set(expected) or type(value.get("m_Enabled")) is not int or value!=expected:raise ValueError("Selected complete version tracker/header changed")
 for key in ["m_GameObject","m_Script","textAsset"]:pointer(value[key])
 return {"owner":pointer(value["m_GameObject"]),"script":pointer(value["m_Script"]),"text_asset":pointer(value["textAsset"])}

def unique(pairs):
 result={}
 for k,v in pairs:
  if k in result:raise ValueError("Duplicate release JSON property")
  result[k]=v
 return result

def identity(text):
 if not isinstance(text,str) or not 1<=len(text)<=4096:raise ValueError("Invalid release JSON size/type")
 try:value=json.loads(text,object_pairs_hook=unique,parse_constant=lambda x:(_ for _ in ()).throw(ValueError("Invalid JSON constant")))
 except (TypeError,UnicodeError) as e:raise ValueError("Invalid release JSON") from e
 required=set(VERSION_FIELDS)-{"date"}
 if not isinstance(value,dict) or not required<=set(value)<=set(VERSION_FIELDS) or any(not isinstance(v,str) or len(v)>128 for v in value.values()):raise ValueError("Unsupported selected version JSON schema/types")
 for k in ["release","major","data","protocol_version","save_version"]:
  if re.fullmatch(r"[0-9]{1,12}",value[k]) is None:raise ValueError("Invalid numeric release metadata string")
 if re.fullmatch(r"[0-9]{1,6}[A-Za-z]?",value["minor"]) is None or re.fullmatch(r"[A-Za-z0-9]{1,32}",value["rev"]) is None or any(ord(c)<32 or ord(c)>126 for k in ["release_name","date"] for c in value.get(k,"")):raise ValueError("Invalid bounded release metadata label")
 fields={k:value.get(k,"") for k in VERSION_FIELDS};family=".".join(fields[k] for k in ["release","major","minor"]);semantic=".".join(fields[k] for k in ["release","major","minor","rev"])
 return {"serialized_fields":dict(value),"constructor_default_date_used":"date" not in value,"release_major_minor_label":family,"computed_static_semantic_label":semantic,"target_release":"1.1.10a","target_release_static_fields_match":family=="1.1.10a","runtime_observed":False,"target_game_version_runtime_confirmed":False,"revision_interpretation":None,"save_protocol_data_units_interpreted":False}

def text_asset(value,native_name,native_text):
 if not isinstance(value,dict) or set(value)!={"m_Name","m_Script","m_PathName"} or any(not isinstance(v,str) for v in value.values()) or value["m_Name"]!="version" or value["m_PathName"]!="" or native_name!="version":raise ValueError("Unexpected complete release TextAsset schema/name/path")
 if isinstance(native_text,bytes):native_text=native_text.decode("utf-8-sig")
 if value["m_Script"]!=native_text:raise ValueError("Independent TextAsset reads disagree")
 return value["m_Script"]

def read(installation):
 import dnfile,UnityPy
 from dncil.cil.body.reader import read_method_body_from_bytes
 from UnityPy.helpers import TypeTreeHelper
 from UnityPy.helpers.TypeTreeGenerator import TypeTreeGenerator
 from UnityPy.classes import PPtr
 B=Path(installation)/"Castle Story_Data";assembly=B/"Managed/Assembly-CSharp-firstpass.dll";before={assembly:hashlib.sha256(assembly.read_bytes()).hexdigest()};pe=dnfile.dnPE(str(assembly))
 declarations=read_declarations(pe);facts=verify_declarations(declarations);methods={}
 for name in SHAPES:
  selector=DECLARATIONS["methods"][name];d=read_il(Path(installation),checks={name:lambda rows,name=name:verify_flow(rows,name)},selectors={name:selector});methods[name]=d["methods"][name]
  if d["source"]["sha256"]!=before[assembly]:raise ValueError("Version assembly changed between reads")
 wanted={v["rva"] for v in DECLARATIONS["methods"].values()};seen=set()
 for m in pe.net.mdtables.MethodDef.rows:
  if m.Rva in wanted:
   if read_method_body_from_bytes(pe.get_data(m.Rva)).exception_handlers:raise ValueError("Unexpected version exception handler")
   seen.add(m.Rva)
 if seen!=wanted:raise ValueError("Missing selected version methods")
 pe.close();source=B/"level3";before[source]=hashlib.sha256(source.read_bytes()).hexdigest();g=TypeTreeGenerator("5.6.5f1");g.load_local_dll_folder(str(B/"Managed"));inputs={B/"globalgamemanagers.assets",*sorted((B/"Managed").glob("*.dll"))}
 for p in inputs:before[p]=hashlib.sha256(p.read_bytes()).hexdigest()
 env=UnityPy.load(str(source));original=TypeTreeHelper.read_typetree_boost;TypeTreeHelper.read_typetree_boost=None
 try:
  matches=[]
  for obj in list(env.objects):
   if obj.type.name!="MonoBehaviour" or Path(obj.assets_file.name).name!="level3":continue
   info=component_info(obj)
   if info and info["typename"]==A:matches.append((obj,info))
  if len(matches)!=1:raise ValueError("Missing or ambiguous selected version tracker")
  comp,info=matches[0]
  if comp.path_id!=152 or comp.byte_size!=44 or info["script_path_id"]!=1716:raise ValueError("Version tracker locator/size changed")
  tree=component_payload(comp,g,info);binding=tracker(tree);ref=binding["text_asset"];asset=PPtr(m_FileID=ref["m_FileID"],m_PathID=ref["m_PathID"],assetsfile=comp.assets_file).deref();file=B/Path(asset.assets_file.name).name
  if file.name!="sharedassets3.assets" or asset.type.name!="TextAsset" or asset.path_id!=37 or asset.byte_size!=172:raise ValueError("Selected release text asset type/locator/size changed")
  before[file]=hashlib.sha256(file.read_bytes()).hexdigest();native=asset.read();raw=asset.read_typetree(check_read=True)
  text=text_asset(raw,str(native.m_Name),native.m_Script)
  value=identity(text)
 finally:TypeTreeHelper.read_typetree_boost=original
 for p,h in before.items():
  if hashlib.sha256(p.read_bytes()).hexdigest()!=h:raise ValueError("Installed source changed during version read")
 return {"schema_version":1,"origin":"installed_serialized_release_identity","runtime_observed":False,"target_game_version_verified":False,"sources":[{"path":str(p),"sha256":before[p]} for p in sorted(before)],"methods":methods,"complete_methods_verified":10,"declarations":declarations,"declaration_facts":facts,"selected_tracker":{"source":str(source),"path_id":152,"bytes_verified":44,"binding":binding},"selected_text_asset":{"source":str(file),"path_id":37,"bytes_verified":172,"name":"version","content_sha256":hashlib.sha256(text.encode("utf-8")).hexdigest()},"identity":value,"active_runtime_version_label":None,"notes":["Selected level3 tracker binds one sharedassets3 TextAsset, not the unrelated loose version file.","Complete lazy-cache, typed JsonConvert DeserializeObject<Version>, constructor defaults and formatting flows checked. No game methods executed.","Static release/major/minor fields match1.1.10a and the full formatter composes1.1.10a.98ca; this is selected serialized metadata, not an observed UI/runtime label or proof every scene has the same binding.","Date absent from JSON receives verified constructor String.Empty. Data17, save14, protocol2 and revision98ca remain literal strings without invented units or build-date/hash interpretation.","No game parameters, balance, save schema or Blockhold runtime changed."]}

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument("--installation",type=Path,required=True);p.add_argument("--output",type=Path,required=True);a=p.parse_args()
 if a.output.exists():raise ValueError("Version report already exists; preserve original")
 d=read(a.installation);a.output.write_text(json.dumps(d,indent=2)+"\n",encoding="utf-8");print("Verified selected serialized release identity",d["identity"]["computed_static_semantic_label"],"runtime unobserved")
if __name__=="__main__":main()
