"""Verify selected atlas density/empty/name CIL; no runtime renderer or pixel observations."""
from __future__ import annotations
import argparse,hashlib,json,copy
from pathlib import Path
from read_reference_combat_timing import read_reference as read_il,type_token_row
from read_reference_job_modifiers import offsets,instruction
from read_reference_column_surfaces import branch
from read_reference_atlas_lookup import field_type,DECLARATIONS as LOOKUP_DECLARATIONS
A="Brix.Engine.MondeAtlas";E="Brix.Engine.MondeAtlasEntry"
SHAPES={'Brix.Engine.MondeAtlas::IsCroute#20010208': [('ldarg.0', None, {}),
                                               ('ldarg.1', None, {}),
                                               ('call',
                                                'Brix.Engine.MondeAtlas::GetEntry',
                                                {'signature': '200112884408'}),
                                               ('ldfld', 'Brix.Engine.MondeAtlasEntry::densityLevel', {}),
                                               ('ldc.i4.1', None, {}),
                                               ('ceq', None, {}),
                                               ('stloc.0', None, {}),
                                               ('br.s', 8, {}),
                                               ('ldloc.0', None, {}),
                                               ('ret', None, {})],
 'Brix.Engine.MondeAtlas::IsCroute#2002020808': [('ldarg.0', None, {}),
                                                 ('ldarg.1', None, {}),
                                                 ('call',
                                                  'Brix.Engine.MondeAtlas::GetEntry',
                                                  {'signature': '200112884408'}),
                                                 ('ldfld', 'Brix.Engine.MondeAtlasEntry::densityLevel', {}),
                                                 ('stloc.0', None, {}),
                                                 ('ldloc.0', None, {}),
                                                 ('ldc.i4.1', None, {}),
                                                 ('ble.s', 19, {}),
                                                 ('ldarg.2', None, {}),
                                                 ('ldc.i4.0', None, {}),
                                                 ('ble.s', 17, {}),
                                                 ('ldloc.0', None, {}),
                                                 ('ldc.i4.3', None, {}),
                                                 ('cgt', None, {}),
                                                 ('ldc.i4.0', None, {}),
                                                 ('ceq', None, {}),
                                                 ('br.s', 18, {}),
                                                 ('ldc.i4.0', None, {}),
                                                 ('br.s', 20, {}),
                                                 ('ldc.i4.1', None, {}),
                                                 ('stloc.1', None, {}),
                                                 ('br.s', 22, {}),
                                                 ('ldloc.1', None, {}),
                                                 ('ret', None, {})],
 'Brix.Engine.MondeAtlas::IsCroute#2002020802': [('ldarg.0', None, {}),
                                                 ('ldarg.1', None, {}),
                                                 ('call',
                                                  'Brix.Engine.MondeAtlas::GetEntry',
                                                  {'signature': '200112884408'}),
                                                 ('ldfld', 'Brix.Engine.MondeAtlasEntry::densityLevel', {}),
                                                 ('stloc.0', None, {}),
                                                 ('ldloc.0', None, {}),
                                                 ('ldc.i4.1', None, {}),
                                                 ('ble.s', 18, {}),
                                                 ('ldarg.2', None, {}),
                                                 ('brfalse.s', 16, {}),
                                                 ('ldloc.0', None, {}),
                                                 ('ldc.i4.2', None, {}),
                                                 ('cgt', None, {}),
                                                 ('ldc.i4.0', None, {}),
                                                 ('ceq', None, {}),
                                                 ('br.s', 17, {}),
                                                 ('ldc.i4.0', None, {}),
                                                 ('br.s', 19, {}),
                                                 ('ldc.i4.1', None, {}),
                                                 ('stloc.1', None, {}),
                                                 ('br.s', 21, {}),
                                                 ('ldloc.1', None, {}),
                                                 ('ret', None, {})],
 'Brix.Engine.MondeAtlas::IsCroute#200302080208': [('ldarg.0', None, {}),
                                                   ('ldarg.1', None, {}),
                                                   ('call',
                                                    'Brix.Engine.MondeAtlas::GetEntry',
                                                    {'signature': '200112884408'}),
                                                   ('ldfld', 'Brix.Engine.MondeAtlasEntry::densityLevel', {}),
                                                   ('stloc.0', None, {}),
                                                   ('ldloc.0', None, {}),
                                                   ('ldc.i4.1', None, {}),
                                                   ('ble.s', 24, {}),
                                                   ('ldarg.2', None, {}),
                                                   ('brfalse.s', 13, {}),
                                                   ('ldloc.0', None, {}),
                                                   ('ldc.i4.2', None, {}),
                                                   ('ble.s', 24, {}),
                                                   ('ldarg.3', None, {}),
                                                   ('ldc.i4.0', None, {}),
                                                   ('ble.s', 22, {}),
                                                   ('ldloc.0', None, {}),
                                                   ('ldc.i4.3', None, {}),
                                                   ('cgt', None, {}),
                                                   ('ldc.i4.0', None, {}),
                                                   ('ceq', None, {}),
                                                   ('br.s', 23, {}),
                                                   ('ldc.i4.0', None, {}),
                                                   ('br.s', 25, {}),
                                                   ('ldc.i4.1', None, {}),
                                                   ('stloc.1', None, {}),
                                                   ('br.s', 27, {}),
                                                   ('ldloc.1', None, {}),
                                                   ('ret', None, {})],
 'Brix.Engine.MondeAtlas::IsEmpty#20010208': [('ldarg.0', None, {}),
                                              ('ldarg.1', None, {}),
                                              ('call',
                                               'Brix.Engine.MondeAtlas::GetVisuals',
                                               {'signature': '20011288d808'}),
                                              ('stloc.0', None, {}),
                                              ('ldloc.0', None, {}),
                                              ('ldarg.0', None, {}),
                                              ('ldfld', 'Brix.Engine.MondeAtlas::mapping', {}),
                                              ('ldc.i4.0', None, {}),
                                              ('ldelem.ref', None, {}),
                                              ('ldfld', 'Brix.Engine.MondeAtlasEntry::visuals', {}),
                                              ('call',
                                               'UnityEngine.Object::op_Equality',
                                               {'signature': '00020212814d12814d'}),
                                              ('stloc.1', None, {}),
                                              ('br.s', 13, {}),
                                              ('ldloc.1', None, {}),
                                              ('ret', None, {})],
 'Brix.Engine.MondeAtlas::GetTypeName#20010e08': [('ldarg.0', None, {}),
                                                  ('ldarg.1', None, {}),
                                                  ('call',
                                                   'Brix.Engine.MondeAtlas::GetVisuals',
                                                   {'signature': '20011288d808'}),
                                                  ('callvirt',
                                                   'UnityEngine.Object::get_name',
                                                   {'signature': '20000e'}),
                                                  ('stloc.0', None, {}),
                                                  ('br.s', 6, {}),
                                                  ('ldloc.0', None, {}),
                                                  ('ret', None, {})]}
SELECTORS={'Brix.Engine.MondeAtlas::IsCroute#20010208': {'name': 'Brix.Engine.MondeAtlas::IsCroute',
                                               'signature': '20010208',
                                               'rva': 403028},
 'Brix.Engine.MondeAtlas::IsCroute#2002020808': {'name': 'Brix.Engine.MondeAtlas::IsCroute',
                                                 'signature': '2002020808',
                                                 'rva': 403064},
 'Brix.Engine.MondeAtlas::IsCroute#2002020802': {'name': 'Brix.Engine.MondeAtlas::IsCroute',
                                                 'signature': '2002020802',
                                                 'rva': 403116},
 'Brix.Engine.MondeAtlas::IsCroute#200302080208': {'name': 'Brix.Engine.MondeAtlas::IsCroute',
                                                   'signature': '200302080208',
                                                   'rva': 403168},
 'Brix.Engine.MondeAtlas::IsEmpty#20010208': {'name': 'Brix.Engine.MondeAtlas::IsEmpty',
                                              'signature': '20010208',
                                              'rva': 403228},
 'Brix.Engine.MondeAtlas::GetTypeName#20010e08': {'name': 'Brix.Engine.MondeAtlas::GetTypeName',
                                                  'signature': '20010e08',
                                                  'rva': 403276}}
DECLARATIONS={key:copy.deepcopy(LOOKUP_DECLARATIONS["fields"][key]) for key in [A+"::mapping",E+"::visuals"]}
DECLARATIONS[E+"::densityLevel"]={'signature': '06118840', 'type': {'kind': 'value', 'type': 'Brix.Engine.DensityLevel'}, 'static': False}
MEANINGS={"20010208":"densityLevel == 1","2002020808":"densityLevel <= 1 OR (arg2 > 0 AND densityLevel <= 3)","2002020802":"densityLevel <= 1 OR (arg2 AND densityLevel <= 2)","200302080208":"densityLevel <= 1 OR (arg2 AND densityLevel <= 2) OR (arg3 > 0 AND densityLevel <= 3)"}
ENUM_DECLARATION={'base': 'System.Enum',
 'fields': [{'name': 'value__',
             'signature': '0608',
             'static': False,
             'literal': False,
             'special': True,
             'runtime_special': True,
             'constants': []},
            {'name': 'Empty',
             'signature': '06118840',
             'static': True,
             'literal': True,
             'special': False,
             'runtime_special': False,
             'constants': [{'type': 8, 'hex': '00000000'}]},
            {'name': 'Crust',
             'signature': '06118840',
             'static': True,
             'literal': True,
             'special': False,
             'runtime_special': False,
             'constants': [{'type': 8, 'hex': '01000000'}]},
            {'name': 'Packed',
             'signature': '06118840',
             'static': True,
             'literal': True,
             'special': False,
             'runtime_special': False,
             'constants': [{'type': 8, 'hex': '02000000'}]},
            {'name': 'Solid',
             'signature': '06118840',
             'static': True,
             'literal': True,
             'special': False,
             'runtime_special': False,
             'constants': [{'type': 8, 'hex': '03000000'}]},
            {'name': 'Core',
             'signature': '06118840',
             'static': True,
             'literal': True,
             'special': False,
             'runtime_special': False,
             'constants': [{'type': 8, 'hex': '04000000'}]}]}
def verify_enum(value):
 if not isinstance(value,dict) or set(value)!={"base","fields"} or not isinstance(value.get("fields"),list):raise ValueError("Invalid density enum declaration")
 for row in value["fields"]:
  if not isinstance(row,dict) or any(type(row.get(k)) is not bool for k in ["static","literal","special","runtime_special"]):raise ValueError("Density enum flags must be Boolean")
 if value!=ENUM_DECLARATION:raise ValueError("Density enum base, storage or constants changed")
 return {"type":"Brix.Engine.DensityLevel","underlying":"System.Int32","declared_values":{row["name"]:int.from_bytes(bytes.fromhex(row["constants"][0]["hex"]),"little",signed=True) for row in value["fields"] if row["literal"]},"runtime_values_range_validated":False}
def read_enum(pe):
 result=None
 for typ in pe.net.mdtables.TypeDef.rows:
  if str(typ.TypeNamespace)+"."+str(typ.TypeName)!="Brix.Engine.DensityLevel":continue
  if result is not None:raise ValueError("Duplicate density enum")
  result={"base":str(typ.Extends.row.TypeNamespace)+"."+str(typ.Extends.row.TypeName),"fields":[]}
  for entry in typ.FieldList:
   f=entry.row;constants=[c for c in pe.net.mdtables.Constant.rows if c.Parent.row is f]
   result["fields"].append({"name":str(f.Name),"signature":f.Signature.value.hex(),"static":bool(f.Flags.fdStatic),"literal":bool(f.Flags.fdLiteral),"special":bool(f.Flags.fdSpecialName),"runtime_special":bool(f.Flags.fdRTSpecialName),"constants":[{"type":c.Type,"hex":c.Value.value.hex()} for c in constants]})
 return result

def verify_flow(rows,key):
 offsets(rows)
 if key not in SHAPES or len(rows)!=len(SHAPES[key]):raise ValueError("Unsupported complete classification overload")
 for i,(op,value,attributes) in enumerate(SHAPES[key]):
  if branch(op):value=rows[value]["offset"]
  instruction(rows[i],op,value)
  if set(rows[i])!={"op","value","offset"}|set(attributes) or any(rows[i].get(k)!=v for k,v in attributes.items()):raise ValueError("Classification signature/metadata changed")
 name=SELECTORS[key]["name"];signature=SELECTORS[key]["signature"]
 if name.endswith("::IsCroute"):meaning=MEANINGS[signature]
 elif name.endswith("::IsEmpty"):meaning="Call UnityEngine.Object.op_Equality(GetVisuals(type), mapping[0].visuals); not type-ID, name or UV equality."
 else:meaning="Call UnityEngine.Object.get_name on GetVisuals(type)."
 return {"scope":"complete normal instruction flow; no exception handlers","flow":meaning,"active_runtime_observed":False}
def verify_declarations(value):
 if not isinstance(value,dict) or set(value)!=set(DECLARATIONS):raise ValueError("Missing/extra selected classification field")
 for row in value.values():
  if not isinstance(row,dict) or type(row.get("static")) is not bool:raise ValueError("Invalid field storage flag")
 if value!=DECLARATIONS:raise ValueError("Classification field type/storage/signature changed")
 return {"selected_fields":3,"density_storage":"DensityLevel enum instance field with System.Int32 underlying storage","complete_density_value_domain_known":False}
def read_fields(pe):
 from dncil.clr.token import Token
 def name(row):return str(row.TypeNamespace)+"."+str(row.TypeName)
 def resolve(token):return name(type_token_row(pe,Token(({0:2,1:1}[token&3]<<24)|(token>>2))))
 fields={}
 for typ in pe.net.mdtables.TypeDef.rows:
  if name(typ) not in [A,E]:continue
  for field in typ.FieldList:
   full=name(typ)+"::"+str(field.row.Name)
   if full not in DECLARATIONS:continue
   if full in fields:raise ValueError("Duplicate selected field")
   raw=field.row.Signature.value;fields[full]={"signature":raw.hex(),"type":field_type(raw,resolve),"static":bool(field.row.Flags.fdStatic)}
 return fields
def read(installation):
 methods={};source=None
 for key,selector in SELECTORS.items():
  name=selector["name"];d=read_il(Path(installation),checks={name:(lambda rows,key=key:verify_flow(rows,key))},selectors={name:{k:v for k,v in selector.items() if k!="name"}},assembly_name="Brix.Core.dll")
  if source is not None and source!=d["source"]:raise ValueError("Assembly changed across overload reads")
  source=d["source"];methods[key]={"name":name,"signature":selector["signature"],**d["methods"][name]}
 import dnfile
 from dncil.cil.body.reader import read_method_body_from_bytes
 path=Path(source["path"]);pe=dnfile.dnPE(str(path));fields=read_fields(pe);facts=verify_declarations(fields);enum=read_enum(pe);enum_facts=verify_enum(enum);wanted={m["rva"] for m in methods.values()};seen=set()
 for m in pe.net.mdtables.MethodDef.rows:
  if m.Rva in wanted:
   if read_method_body_from_bytes(pe.get_data(m.Rva)).exception_handlers:raise ValueError("Unexpected exception handler")
   seen.add(m.Rva)
 if seen!=wanted or hashlib.sha256(path.read_bytes()).hexdigest()!=source["sha256"]:raise ValueError("Selected assembly changed during read")
 return {"schema_version":1,"origin":"installed_atlas_classification_metadata","runtime_observed":False,"target_game_version_verified":False,"sources":[source],"methods":methods,"complete_methods_verified":6,"selected_fields":fields,"declaration_facts":facts,"density_enum":enum,"enum_facts":enum_facts,"active_runtime_atlas":None,"shader_program_interpreted":False,"effective_rendered_colors":None,"notes":["Four IsCroute overloads have distinct contracts: one argument tests equality1; multiple arguments admit density<=1 and selected additional ranges.","Positive integer arguments enable a fixed density<=3 branch; they are not arbitrary density thresholds. DensityLevel has signedInt32 storage and five verified declared constants; runtime values are not proven range-checked.","IsEmpty calls UnityEngine.Object.op_Equality on selected visual descriptors. Equal baseUV, a name Empty, or integer0 alone is not the checked flow.","GetTypeName calls the selected visual object's name getter. Names/density do not prove active scene execution, shader pixels or rendered colors.","No reference methods or texture pixels executed/read/exported; no Blockhold parameters changed. Target1.1.10a remains unverified."]}
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument("--installation",type=Path,required=True);p.add_argument("--output",type=Path,required=True);a=p.parse_args();d=read(a.installation);a.output.write_text(json.dumps(d,indent=2)+"\n",encoding="utf-8");print("Verified6 complete atlas classification/name/empty flows; renderer remains unobserved.")
if __name__=="__main__":main()
