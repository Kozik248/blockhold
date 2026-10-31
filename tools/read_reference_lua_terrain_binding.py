"""Verify the TerrainType assignment in LuaLibs.BigLib; no Lua or game code is executed."""
from __future__ import annotations
import argparse,hashlib,json
from pathlib import Path
from read_reference_combat_timing import read_reference as read_il
from read_reference_job_modifiers import offsets,instruction
from read_reference_biome_selection import verify_enum
OWNER='Brix.Lua.LuaLibs';ENUM='Brix.Engine.VoxelTerrainType';DESCRIPTOR='MoonSharp.Interpreter.Interop.LuaEnumDescriptor`1'
SELECTORS={OWNER+'::BigLib':'0001011287fd',OWNER+'::.cctor':'000001'}
SHAPES={'BigLib': [('ldarg.0', None, None, None, None),
            ('call', 'Brix.Lua.LuaTimer::RegisterClass', '0001011287fd', None, None),
            ('ldarg.0', None, None, None, None),
            ('call', 'Brix.Lua.LuaMarker::RegisterClass', '0001011287fd', None, None),
            ('ldarg.0', None, None, None, None),
            ('call', 'Brix.Lua.LuaTexture::RegisterClass', '0001011287fd', None, None),
            ('ldarg.0', None, None, None, None),
            ('call', 'Brix.Lua.LuaMaterial::RegisterClass', '0001011287fd', None, None),
            ('ldarg.0', None, None, None, None),
            ('call', 'Brix.Lua.LuaMesh::RegisterClass', '0001011287fd', None, None),
            ('ldarg.0', None, None, None, None),
            ('call', 'Brix.Lua.LuaCrafting::Register', '0001011287fd', None, None),
            ('ldarg.0', None, None, None, None),
            ('call', 'Brix.Game.Components.CraftingStation::LuaRegister', '0001011287fd', None, None),
            ('ldarg.0', None, None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Script::get_Globals', '2000128801', None, None),
            ('ldstr', 'Occupations', None, None, None),
            ('ldsfld', 'Brix.Lua.LuaLibs::_enumOccupationType', None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Interop.LuaEnumDescriptor`1::CreateDynValue', '2000118809', None, None),
            ('box', 'MoonSharp.Interpreter.DynValue', None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Table::set_Item', '2002011c1c', None, None),
            ('ldarg.0', None, None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Script::get_Globals', '2000128801', None, None),
            ('ldstr', 'Jobs', None, None, None),
            ('ldsfld', 'Brix.Lua.LuaLibs::_enumOccupationJob', None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Interop.LuaEnumDescriptor`1::CreateDynValue', '2000118809', None, None),
            ('box', 'MoonSharp.Interpreter.DynValue', None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Table::set_Item', '2002011c1c', None, None),
            ('ldarg.0', None, None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Script::get_Globals', '2000128801', None, None),
            ('ldstr', 'Diggables', None, None, None),
            ('ldsfld', 'Brix.Lua.LuaLibs::_enumDiggables', None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Interop.LuaEnumDescriptor`1::CreateDynValue', '2000118809', None, None),
            ('box', 'MoonSharp.Interpreter.DynValue', None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Table::set_Item', '2002011c1c', None, None),
            ('ldarg.0', None, None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Script::get_Globals', '2000128801', None, None),
            ('ldstr', 'TaskType', None, None, None),
            ('ldsfld', 'Brix.Lua.LuaLibs::_enumTaskType', None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Interop.LuaEnumDescriptor`1::CreateDynValue', '2000118809', None, None),
            ('box', 'MoonSharp.Interpreter.DynValue', None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Table::set_Item', '2002011c1c', None, None),
            ('ldarg.0', None, None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Script::get_Globals', '2000128801', None, None),
            ('ldstr', 'Relation', None, None, None),
            ('ldsfld', 'Brix.Lua.LuaLibs::_enumRelations', None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Interop.LuaEnumDescriptor`1::CreateDynValue', '2000118809', None, None),
            ('box', 'MoonSharp.Interpreter.DynValue', None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Table::set_Item', '2002011c1c', None, None),
            ('ldarg.0', None, None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Script::get_Globals', '2000128801', None, None),
            ('ldstr', 'DamageType', None, None, None),
            ('ldsfld', 'Brix.Lua.LuaLibs::_enumDamageType', None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Interop.LuaEnumDescriptor`1::CreateDynValue', '2000118809', None, None),
            ('box', 'MoonSharp.Interpreter.DynValue', None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Table::set_Item', '2002011c1c', None, None),
            ('ldarg.0', None, None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Script::get_Globals', '2000128801', None, None),
            ('ldstr', 'SelectionType', None, None, None),
            ('ldsfld', 'Brix.Lua.LuaLibs::_enumSelectionType', None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Interop.LuaEnumDescriptor`1::CreateDynValue', '2000118809', None, None),
            ('box', 'MoonSharp.Interpreter.DynValue', None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Table::set_Item', '2002011c1c', None, None),
            ('ldarg.0', None, None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Script::get_Globals', '2000128801', None, None),
            ('ldstr', 'DriverTag', None, None, None),
            ('ldsfld', 'Brix.Lua.LuaDriver::descLuaDriverTag', None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Interop.LuaEnumDescriptor`1::CreateDynValue', '2000118809', None, None),
            ('box', 'MoonSharp.Interpreter.DynValue', None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Table::set_Item', '2002011c1c', None, None),
            ('ldarg.0', None, None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Script::get_Globals', '2000128801', None, None),
            ('ldstr', 'NatureType', None, None, None),
            ('ldsfld', 'Brix.Lua.LuaLibs::_enumNatureType', None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Interop.LuaEnumDescriptor`1::CreateDynValue', '2000118809', None, None),
            ('box', 'MoonSharp.Interpreter.DynValue', None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Table::set_Item', '2002011c1c', None, None),
            ('ldarg.0', None, None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Script::get_Globals', '2000128801', None, None),
            ('ldstr', 'TerrainType', None, None, None),
            ('ldsfld', 'Brix.Lua.LuaLibs::_enumTerrainType', None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Interop.LuaEnumDescriptor`1::CreateDynValue', '2000118809', None, None),
            ('box', 'MoonSharp.Interpreter.DynValue', None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Table::set_Item', '2002011c1c', None, None),
            ('ldarg.0', None, None, None, None),
            ('call', 'Brix.Lua.LuaLibs::RegisterHooks', '0001011287fd', None, None),
            ('ldarg.0', None, None, None, None),
            ('call', 'Brix.Lua.LuaLibs::RegisterPerf', '0001011287fd', None, None),
            ('ldarg.0', None, None, None, None),
            ('call', 'Brix.Lua.LuaLibs::RegisterUnity', '0001011287fd', None, None),
            ('ldarg.0', None, None, None, None),
            ('call', 'Brix.Lua.LuaLibs::RegisterInputs', '0001011287fd', None, None),
            ('ldarg.0', None, None, None, None),
            ('call', 'Brix.Lua.LuaLibs::RegisterUI', '0001011287fd', None, None),
            ('ldarg.0', None, None, None, None),
            ('call', 'Brix.Lua.LuaLibs::RegisterLoading', '0001011287fd', None, None),
            ('ldarg.0', None, None, None, None),
            ('call', 'Brix.Lua.LuaLibs::RegisterHacks', '0001011287fd', None, None),
            ('ldarg.0', None, None, None, None),
            ('call', 'Brix.Lua.LuaDriver::RegisterClass', '0001011287fd', None, None),
            ('ldarg.0', None, None, None, None),
            ('call', 'Brix.Lua.LuaStaticDriver::RegisterClass', '0001011287fd', None, None),
            ('ldarg.0', None, None, None, None),
            ('ldstr', 'Coroutines/Yielders.lua', None, None, None),
            ('ldnull', None, None, None, None),
            ('ldnull', None, None, None, None),
            ('callvirt', 'MoonSharp.Interpreter.Script::DoFile', '20031188090e1288010e', None, None),
            ('pop', None, None, None, None),
            ('ret', None, None, None, None)],
 '.cctor': [('ldtoken', 'Brix.Lua.LuaLibs', None, None, None),
            ('call', 'System.Type::GetTypeFromHandle', '000112812911812d', None, None),
            ('callvirt', 'System.Type::get_FullName', '20000e', None, None),
            ('newobj', 'Brix.Utils.Logging.BrixLogger::.ctor', '2001010e', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::logger', None, None, None),
            ('newobj', 'System.Collections.Generic.List`1::.ctor', '200001', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::_userDataRegistered', None, None, None),
            ('newobj', 'System.Collections.Generic.List`1::.ctor', '200001', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::_scriptToClrRegistered', None, None, None),
            ('newobj', 'System.Collections.Generic.List`1::.ctor', '200001', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::_clrToScriptRegistered', None, None, None),
            ('newobj', 'Brix.External.Signals.Signal::.ctor', '200001', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::_OnSceneChanged', None, None, None),
            ('newobj', 'MoonSharp.Interpreter.Interop.LuaEnumDescriptor`1::.ctor', '200001', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::_enumOccupationType', None, None, None),
            ('newobj', 'MoonSharp.Interpreter.Interop.LuaEnumDescriptor`1::.ctor', '200001', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::_enumOccupationJob', None, None, None),
            ('newobj', 'MoonSharp.Interpreter.Interop.LuaEnumDescriptor`1::.ctor', '200001', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::_enumDiggables', None, None, None),
            ('newobj', 'MoonSharp.Interpreter.Interop.LuaEnumDescriptor`1::.ctor', '200001', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::_enumTaskType', None, None, None),
            ('newobj', 'MoonSharp.Interpreter.Interop.LuaEnumDescriptor`1::.ctor', '200001', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::_enumRelations', None, None, None),
            ('newobj', 'MoonSharp.Interpreter.Interop.LuaEnumDescriptor`1::.ctor', '200001', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::_enumDamageType', None, None, None),
            ('newobj', 'MoonSharp.Interpreter.Interop.LuaEnumDescriptor`1::.ctor', '200001', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::_enumSelectionType', None, None, None),
            ('newobj', 'MoonSharp.Interpreter.Interop.LuaEnumDescriptor`1::.ctor', '200001', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::_enumNatureType', None, None, None),
            ('newobj', 'MoonSharp.Interpreter.Interop.LuaEnumDescriptor`1::.ctor', '200001', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::_enumTerrainType', None, None, None),
            ('ldnull', None, None, None, None),
            ('newobj', 'Brix.Lua.LuaObjectDescriptor`1::.ctor', '200101128129', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::spriteDesc', None, None, None),
            ('ldnull', None, None, None, None),
            ('ldftn', 'Brix.Lua.LuaLibs::<_BeginSample>m__0', '00021188091188cd1188c9', None, None),
            ('newobj', 'System.Func`3::.ctor', '2002011c18', None, None),
            ('ldnull', None, None, None, None),
            ('call', 'MoonSharp.Interpreter.DynValue::NewCallback', '000211880915128969031188cd1188c91188090e', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::_BeginSample', None, None, None),
            ('ldnull', None, None, None, None),
            ('ldftn', 'Brix.Lua.LuaLibs::<_EndSample>m__1', '00021188091188cd1188c9', None, None),
            ('newobj', 'System.Func`3::.ctor', '2002011c18', None, None),
            ('ldnull', None, None, None, None),
            ('call', 'MoonSharp.Interpreter.DynValue::NewCallback', '000211880915128969031188cd1188c91188090e', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::_EndSample', None, None, None),
            ('ldsfld', 'Brix.Lua.LuaLibs::<>f__mg$cache0', None, None, None),
            ('brtrue.s', 52, None, None, None),
            ('ldnull', None, None, None, None),
            ('ldftn', 'Brix.Lua.LuaLibs::_IsNilOrReleased', '00021188091188cd1188c9', None, None),
            ('newobj', 'System.Func`3::.ctor', '2002011c18', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::<>f__mg$cache0', None, None, None),
            ('ldsfld', 'Brix.Lua.LuaLibs::<>f__mg$cache0', None, None, None),
            ('ldnull', None, None, None, None),
            ('call', 'MoonSharp.Interpreter.DynValue::NewCallback', '000211880915128969031188cd1188c91188090e', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::IsNilOrReleased', None, None, None),
            ('ldsfld', 'Brix.Lua.LuaLibs::<>f__mg$cache1', None, None, None),
            ('brtrue.s', 62, None, None, None),
            ('ldnull', None, None, None, None),
            ('ldftn', 'Brix.Lua.LuaLibs::_DisplayStartDialog', '00021188091188cd1188c9', None, None),
            ('newobj', 'System.Func`3::.ctor', '2002011c18', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::<>f__mg$cache1', None, None, None),
            ('ldsfld', 'Brix.Lua.LuaLibs::<>f__mg$cache1', None, None, None),
            ('ldnull', None, None, None, None),
            ('call', 'MoonSharp.Interpreter.DynValue::NewCallback', '000211880915128969031188cd1188c91188090e', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::DisplayStartDialog', None, None, None),
            ('ldsfld', 'Brix.Lua.LuaLibs::<>f__mg$cache2', None, None, None),
            ('brtrue.s', 72, None, None, None),
            ('ldnull', None, None, None, None),
            ('ldftn', 'Brix.Lua.LuaLibs::_DisplayDialog', '00021188091188cd1188c9', None, None),
            ('newobj', 'System.Func`3::.ctor', '2002011c18', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::<>f__mg$cache2', None, None, None),
            ('ldsfld', 'Brix.Lua.LuaLibs::<>f__mg$cache2', None, None, None),
            ('ldnull', None, None, None, None),
            ('call', 'MoonSharp.Interpreter.DynValue::NewCallback', '000211880915128969031188cd1188c91188090e', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::DisplayDialog', None, None, None),
            ('ldsfld', 'Brix.Lua.LuaLibs::<>f__mg$cache3', None, None, None),
            ('brtrue.s', 82, None, None, None),
            ('ldnull', None, None, None, None),
            ('ldftn', 'Brix.Lua.LuaLibs::_DisplayOkDialog', '00021188091188cd1188c9', None, None),
            ('newobj', 'System.Func`3::.ctor', '2002011c18', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::<>f__mg$cache3', None, None, None),
            ('ldsfld', 'Brix.Lua.LuaLibs::<>f__mg$cache3', None, None, None),
            ('ldnull', None, None, None, None),
            ('call', 'MoonSharp.Interpreter.DynValue::NewCallback', '000211880915128969031188cd1188c91188090e', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::DisplayOkDialog', None, None, None),
            ('ldsfld', 'Brix.Lua.LuaLibs::<>f__mg$cache4', None, None, None),
            ('brtrue.s', 92, None, None, None),
            ('ldnull', None, None, None, None),
            ('ldftn', 'Brix.Lua.LuaLibs::_LuaPrint', '00021188091188cd1188c9', None, None),
            ('newobj', 'System.Func`3::.ctor', '2002011c18', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::<>f__mg$cache4', None, None, None),
            ('ldsfld', 'Brix.Lua.LuaLibs::<>f__mg$cache4', None, None, None),
            ('ldnull', None, None, None, None),
            ('call', 'MoonSharp.Interpreter.DynValue::NewCallback', '000211880915128969031188cd1188c91188090e', None, None),
            ('stsfld', 'Brix.Lua.LuaLibs::LuaPrint', None, None, None),
            ('ldnull', None, None, None, None),
            ('ldftn', 'Brix.Lua.LuaLibs::<LuaLibs>m__2', '0002011181e11181e1', None, None),
            ('newobj', 'UnityEngine.Events.UnityAction`2::.ctor', '2002011c18', None, None),
            ('call', 'UnityEngine.SceneManagement.SceneManager::add_activeSceneChanged', '000101151281dd021181e11181e1', None, None),
            ('ret', None, None, None, None)]}

def verify_flow(rows,name):
 offsets(rows)
 if name not in SHAPES or len(rows)!=len(SHAPES[name]):raise ValueError('Unsupported complete Lua library flow')
 for index,(op,value,signature,generic_signature,generic_type) in enumerate(SHAPES[name]):
  if op.startswith('br'):value=rows[value]['offset']
  instruction(rows[index],op,value,signature)
  if generic_signature is not None and (rows[index].get('generic_signature')!=generic_signature or rows[index].get('generic_type')!=generic_type):raise ValueError('Lua library generic method changed')
 return {'BigLib':{'assignment':'script.Globals[TerrainType] = _enumTerrainType.CreateDynValue()','target_table':'MoonSharp.Interpreter.Script.get_Globals','runtime_observed':False},'.cctor':{'descriptor_field':OWNER+'::_enumTerrainType','runtime_observed':False}}[name]

def uint(data,position):
 if type(position) is not int or position<0 or position>=len(data):raise ValueError('Truncated compressed signature integer')
 first=data[position];position+=1
 if first<128:return first,position
 count=1 if first<192 else 3 if first<224 else -1
 if count<0 or position+count>len(data):raise ValueError('Invalid compressed signature integer')
 value=first&(63 if count==1 else 31)
 for byte in data[position:position+count]:value=(value<<8)|byte
 if value<(128 if count==1 else 16384):raise ValueError('Noncanonical compressed signature integer')
 return value,position+count

def verify_generic(signature,resolver,field=False):
 if not isinstance(signature,str):raise ValueError('Missing descriptor signature')
 try:data=bytes.fromhex(signature)
 except ValueError:raise ValueError('Malformed descriptor signature') from None
 prefix=bytes([6,21,18]) if field else bytes([21,18])
 if not data.startswith(prefix):raise ValueError('Descriptor is not generic class instantiation')
 token,pos=uint(data,len(prefix))
 if token&3 not in [0,1] or token>>2==0:raise ValueError('Invalid descriptor owner token')
 descriptor=resolver(token&3,token>>2)
 if pos+2>len(data) or data[pos:pos+2]!=bytes([1,17]):raise ValueError('Descriptor must have one value-type argument')
 token,pos=uint(data,pos+2)
 if token&3 not in [0,1] or token>>2==0 or pos!=len(data):raise ValueError('Invalid enum argument or extra signature bytes')
 enum=resolver(token&3,token>>2)
 if descriptor!=DESCRIPTOR or enum!=ENUM:raise ValueError('TerrainType descriptor targets a different enum')
 return {'descriptor':descriptor,'enum':enum}

def read(installation):
 installation=Path(installation);report=read_il(installation,checks={OWNER+'::'+name:(lambda rows,name=name:verify_flow(rows,name)) for name in SHAPES},selectors=SELECTORS)
 source=report.pop('source');path=Path(source['path']);before=hashlib.sha256(path.read_bytes()).hexdigest()
 if before!=source['sha256']:raise ValueError('Assembly changed between reads')
 import dnfile
 from dncil.cil.body.reader import read_method_body_from_bytes
 pe=dnfile.dnPE(str(path));types=pe.net.mdtables.TypeDef.rows
 def resolve(tag,rid):
  table=types if tag==0 else pe.net.mdtables.TypeRef.rows
  if not 1<=rid<=len(table):raise ValueError('Signature token outside metadata')
  row=table[rid-1];return str(row.TypeNamespace)+'.'+str(row.TypeName)
 owners=[t for t in types if str(t.TypeNamespace)+'.'+str(t.TypeName)==OWNER]
 if len(owners)!=1:raise ValueError('Missing or duplicate LuaLibs type')
 fields=[e.row for e in owners[0].FieldList if str(e.row.Name)=='_enumTerrainType']
 if len(fields)!=1:raise ValueError('Missing or duplicate TerrainType descriptor field')
 bindings={'field':verify_generic(fields[0].Signature.value.hex(),resolve,True)}
 for name,delta,label in [('.cctor',-1,'constructor'),('BigLib',1,'value_creation')]:
  methods=[e.row for e in owners[0].MethodList if str(e.row.Name)==name and e.row.Signature.value.hex()==SELECTORS[OWNER+'::'+name]]
  if len(methods)!=1:raise ValueError('Method overload changed')
  instructions=[i for i in read_method_body_from_bytes(pe.get_data(methods[0].Rva)).instructions if i.opcode.name!='nop']
  positions=[i for i,row in enumerate(SHAPES[name]) if row[1]==OWNER+'::_enumTerrainType']
  if len(positions)!=1:raise ValueError('Ambiguous TerrainType descriptor block')
  token=instructions[positions[0]+delta].operand
  if token.table!=10:raise ValueError('Expected descriptor MemberRef')
  member=pe.net.mdtables.MemberRef.rows[token.rid-1]
  if member.Class.table.name!='TypeSpec':raise ValueError('Descriptor member lacks generic class type')
  bindings[label]=verify_generic(member.Class.row.Signature.value.hex(),resolve)
 enum_types=[t for t in types if str(t.TypeNamespace)+'.'+str(t.TypeName)==ENUM]
 if len(enum_types)!=1:raise ValueError('Missing enum type')
 constants={id(c.Parent.row):c for c in pe.net.mdtables.Constant.rows};enum_rows=[]
 for field in enum_types[0].FieldList:
  if str(field.row.Name)=='value__':
   if field.row.Signature.value!=bytes([6,8]):raise ValueError('Enum backing type changed')
   continue
  c=constants.get(id(field.row))
  if c is None:raise ValueError('Missing enum literal')
  enum_rows.append({'name':str(field.row.Name),'type':c.Type,'blob':c.Value.value.hex()})
 values=verify_enum(enum_rows,ENUM)
 if hashlib.sha256(path.read_bytes()).hexdigest()!=before:raise ValueError('Assembly changed during generic metadata read')
 report.pop('cooldown_seconds',None);report.pop('behavior_ticks_per_second',None)
 report.update(origin='installed_lua_terrain_enum_binding_metadata',sources=[source],generic_bindings=bindings,enum_values=values,target_game_version_verified=False,all_lua_instances_use_biglib=None,later_global_overrides=None,enum_to_rendered_uv_mapping=None,notes=['Complete BigLib and initializer flows verified, plus three independent generic type signatures and all enum constants.','This proves the assignment present in BigLib and its descriptor enum; no Lua/script/game methods were run.','Does not establish that every script uses BigLib, later globals are unchanged, or enum values map to a rendered atlas tile.'])
 return report

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();d=read(a.installation);a.output.write_text(json.dumps(d,indent=2)+'\n',encoding='utf-8');print('Verified TerrainType assignment to VoxelTerrainType descriptor; runtime remains unobserved.')
if __name__=='__main__':main()
