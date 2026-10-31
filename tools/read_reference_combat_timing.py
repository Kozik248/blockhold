"""Read attack cooldown units and level scaling as metadata, never execute game code."""
from __future__ import annotations
import argparse,hashlib,json,math,sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'.godot'/'reference-tools'))
PROF='Brix.Game.AI.Profession'
INFO='Brix.Game.AI.Nodes.AttackInfo'

def variable_index(value):
    if type(value) is not int or not 0<=value<=65535:raise ValueError("Invalid CIL variable index")
    return value

def generic_parameter_name(data):
    """Decode only a complete canonical VAR/MVAR TypeSpec, not a concrete CLR type."""
    if not isinstance(data,bytes) or len(data)<2 or data[0] not in (0x13,0x1e):
        raise ValueError('Expected generic parameter TypeSpec')
    first=data[1]
    if first<0x80:size=1;value=first
    elif first<0xc0:size=2;value=first&0x3f
    elif first<0xe0:size=4;value=first&0x1f
    else:raise ValueError('Invalid compressed generic parameter index')
    if len(data)!=size+1:raise ValueError('Truncated or trailing generic parameter TypeSpec')
    if size>1:
        for byte in data[2:]:value=(value<<8)|byte
        if value<(0x80 if size==2 else 0x4000):raise ValueError('Noncanonical generic parameter index')
    if value>65535:raise ValueError('Generic parameter position exceeds metadata domain')
    return ('!!' if data[0]==0x1e else '!')+str(value)

def type_token_row(pe,token):
    table_name={1:'TypeRef',2:'TypeDef',27:'TypeSpec'}.get(token.table)
    if table_name is None:raise ValueError('Unsupported type metadata token')
    table=getattr(pe.net.mdtables,table_name,None)
    if table is None or type(token.rid) is not int or token.rid<1 or token.rid>len(table.rows):
        raise ValueError('Type metadata token is out of range')
    return table.rows[token.rid-1]

def user_string_value(pe,token):
    if token.table!=0x70 or type(token.rid) is not int or not 1<=token.rid<=0xffffff:
        raise ValueError('Invalid CIL user-string token')
    heap=getattr(pe.net,'user_strings',None)
    if heap is None:raise ValueError('Missing CIL user-string heap')
    try:item=heap.get(token.rid)
    except (IndexError,ValueError,UnicodeError) as error:raise ValueError('Invalid CIL user-string entry') from error
    if item is None or not isinstance(item.value,str) or len(item.value)>65536 or type(item.flag) is not int or item.flag not in (0,1):
        raise ValueError('Malformed or oversized CIL user string')
    return item.value

def exact(rows,expected):
    if [(r['op'],r.get('value')) for r in rows]!=expected:raise ValueError('Unsupported cooldown dataflow')

def randomized(rows):
    exact(rows,[('ldarg.0',None),('ldfld',PROF+'::AttackCooldown'),('ldarg.0',None),
        ('ldfld',PROF+'::AttackCooldownRandomness'),('neg',None),('ldarg.0',None),
        ('ldfld',PROF+'::AttackCooldownRandomness'),('call','UnityEngine.Random::Range'),('add',None),('ret',None)])
    if rows[7].get('signature')!='0002080808':raise ValueError('Random.Range is not verified Int32 overload')
    return {'expression':'AttackCooldown + Random.Range(-AttackCooldownRandomness, AttackCooldownRandomness)',
            'random_overload':'Int32 Range(Int32, Int32)','runtime_random_result':None}

def next_frame(rows):
    exact(rows,[('ldarg.0',None),('dup',None),('ldfld',INFO+'::CurrentFrame'),('ldc.i4.1',None),
                ('add',None),('stfld',INFO+'::CurrentFrame'),('ret',None)])
    return {'counter':'CurrentFrame','increment_per_call':1,'seconds_per_increment':None}

def wait_ticks(rows):
    exact(rows,[('ldarg.0',None),('callvirt','Brix.Game.AI.Labor::get_Occupation'),
        ('callvirt','Brix.Game.AI.Occupation::get_Profession'),('callvirt',PROF+'::get_RandomizedAttackCooldown'),
        ('call','Motus.Behavior.Node::WaitForTicks'),('ret',None)])
    return {'cooldown_consumed_by':'Motus.Behavior.Node.WaitForTicks','unit':'behavior_ticks','seconds':None}

def strike(rows):
    exact(rows,[('ldarg.0',None),('call',INFO+'::get_Locomotion'),('ldarg.0',None),('ldfld',INFO+'::MeleeTarget'),
        ('callvirt','UnityEngine.GameObject::GetComponent'),('ldarg.0',None),('ldflda',INFO+'::WantStrikeFrom'),
        ('call','Brix.Engine.XYZ::ToVector3'),('callvirt','Brix.Game.AI.Locomotion4::DoStrike'),('pop',None),
        ('ldarg.0',None),('ldarg.0',None),('ldfld',INFO+'::CurrentFrame'),('ldarg.0',None),
        ('ldfld',INFO+'::Attacker'),('callvirt','Brix.Game.AI.Labor::get_Profession'),
        ('callvirt',PROF+'::get_RandomizedAttackCooldown'),('add',None),('stfld',INFO+'::NextAttackFrame'),('ret',None)])
    return {'next_attack_frame':'CurrentFrame + RandomizedAttackCooldown','unit':'behavior_ticks',
            'calls_DoStrike_before_scheduling':True,'DoStrike_result_discarded':True,'actual_hit_observed':False}

def speed_multiplier(rows):
    if len(rows)!=12 or not math.isclose(rows[8].get('value',float('inf')),0.3,abs_tol=1e-6):raise ValueError('Unsupported attack level factor')
    normalized=[dict(x) for x in rows];normalized[8]['value']=0.3
    exact(normalized,[('ldc.r4',1.0),('ldarg.0',None),('call',PROF+'::get_CharacterLevel'),('ldc.i4.1',None),
        ('sub',None),('ldc.i4.0',None),('call','UnityEngine.Mathf::Max'),('conv.r4',None),
        ('ldc.r4',0.3),('mul',None),('add',None),('ret',None)])
    return {'expression':'1 + max(CharacterLevel - 1, 0) * 0.3','effective_runtime_level':None}

def level_cooldown(rows):
    # Full prefix has appearance/movement branches. Only this final closed dataflow is interpreted.
    tail=[('ldarg.0',None),('callvirt','Brix.Network.NetworkGameComponent::get_AssetKey'),
          ('call','Brix.External.Factories.Factory::Peek'),('callvirt','UnityEngine.GameObject::GetComponent'),
          ('stloc.2',None),('ldarg.0',None),('ldloc.2',None),('ldfld',PROF+'::AttackCooldown'),('conv.r4',None),
          ('ldarg.0',None),('call',PROF+'::get_AttackSpeedLevelMultiplier'),('div',None),
          ('call','UnityEngine.Mathf::RoundToInt'),('stfld',PROF+'::AttackCooldown'),('ret',None)]
    if len(rows)<len(tail):raise ValueError('Missing level cooldown tail')
    exact(rows[-len(tail):],tail)
    # Reject any branch into the interpreted tail: its first instruction must be the only entry.
    target_offsets={r['offset'] for r in rows[-len(tail)+1:]}
    for row in rows[:-len(tail)]:
        if row['op'].startswith(('br','bge','ble','bgt','blt','beq','bne','leave')) and row.get('value') in target_offsets:
            raise ValueError('Branch enters level cooldown dataflow')
        if row['op']=='switch' and any(v in target_offsets for v in row.get('value',[])):
            raise ValueError('Switch enters level cooldown dataflow')
    return {'expression':'RoundToInt(factory_template.AttackCooldown / AttackSpeedLevelMultiplier)',
            'base_is_factory_template':True,'repeated_level_setter_compounds_previous_cooldown':False,'effective_runtime_cooldown':None}

CHECKS={PROF+'::get_RandomizedAttackCooldown':randomized,INFO+'::NextFrame':next_frame,
        'Brix.Game.AI.Nodes.CombatNodes::<AttackLoop>m__3':wait_ticks,INFO+'::Strike':strike,
        PROF+'::get_AttackSpeedLevelMultiplier':speed_multiplier,PROF+'::set_CharacterLevel':level_cooldown}

def select_method(candidates, selector):
    if isinstance(selector,str):
        return [method for method in candidates if method.Signature.value.hex()==selector]
    if not isinstance(selector,dict) or set(selector)!={'signature','rva'}:
        raise ValueError('Unsupported method selector')
    signature=selector['signature'];rva=selector['rva']
    if not isinstance(signature,str) or not signature or len(signature)>2048 or len(signature)%2 or any(c not in '0123456789abcdef' for c in signature) or type(rva) is not int or not 0<rva<=0xffffffff:
        raise ValueError('Invalid anchored method selector')
    return [method for method in candidates if method.Signature.value.hex()==signature and method.Rva==rva]

def read_reference(installation: Path, checks=None, selectors=None, assembly_name="Assembly-CSharp-firstpass.dll"):
    if assembly_name not in ("Assembly-CSharp-firstpass.dll","Brix.Core.dll"):raise ValueError("Unsupported metadata assembly")
    checks=CHECKS if checks is None else checks
    import dnfile
    from dncil.cil.body.reader import read_method_body_from_bytes
    from dncil.clr.token import Token
    from dncil.clr.local import Local
    from dncil.clr.argument import Argument
    assembly=installation/'Castle Story_Data'/'Managed'/assembly_name
    before=hashlib.sha256(assembly.read_bytes()).hexdigest()
    pe=dnfile.dnPE(str(assembly));owners={};methods={}
    for typ in pe.net.mdtables.TypeDef.rows:
        owner=str(typ.TypeNamespace)+'.'+str(typ.TypeName)
        for entry in [*typ.FieldList,*typ.MethodList]:owners[id(entry.row)]=owner
        for entry in typ.MethodList:methods.setdefault(owner+'::'+str(entry.row.Name),[]).append(entry.row)
    def row_for(value):
        if value.table==43:return pe.net.mdtables.MethodSpec.rows[value.rid-1].Method.row
        table={4:'Field',6:'MethodDef',10:'MemberRef'}.get(value.table)
        if table is None:raise ValueError('Unsupported metadata token')
        return getattr(pe.net.mdtables,table).rows[value.rid-1]
    def type_name(row):
        if hasattr(row,'TypeName'):return str(row.TypeNamespace)+'.'+str(row.TypeName)
        if hasattr(row,'Signature'):
            data=row.Signature.value
            if data[:1] in (b"\x13",b"\x1e"):return generic_parameter_name(data)
            if data[:2] in (bytes([21,18]),bytes([21,17])):
                first=data[2]
                if first<128:token=first
                elif first<192:token=((first&63)<<8)|data[3]
                else:token=((first&31)<<24)|(data[3]<<16)|(data[4]<<8)|data[5]
                tag=token&3
                if tag>2:raise ValueError('Unsupported generic metadata tag')
                table=('TypeDef','TypeRef','TypeSpec')[tag]
                return type_name(getattr(pe.net.mdtables,table).rows[(token>>2)-1])
        raise ValueError('Unsupported metadata owner')
    def resolve(value):
        if isinstance(value,(Local,Argument)):return variable_index(value.index)
        if not isinstance(value,Token):return value
        if value.table==0x70:return user_string_value(pe,value)
        if value.table in (1,2,27):return type_name(type_token_row(pe,value))
        row=row_for(value);owner=owners.get(id(row))
        if owner is None:
            cls=row.Class.row
            owner=type_name(cls)
        return owner+'::'+str(row.Name)
    facts={}
    for full,check in checks.items():
        candidates=methods.get(full,[])
        if selectors and full in selectors:candidates=select_method(candidates,selectors[full])
        if len(candidates)!=1:raise ValueError('Missing or ambiguous method: '+full)
        method=candidates[0];rows=[]
        for ins in read_method_body_from_bytes(pe.get_data(method.Rva)).instructions:
            if ins.opcode.name=='nop':continue
            row={'op':ins.opcode.name,'value':resolve(ins.operand),'offset':ins.offset}
            if isinstance(ins.operand,Token) and ins.opcode.name in ('call','callvirt','ldftn','newobj'):
                member=row_for(ins.operand)
                if hasattr(member,'Signature'):row['signature']=member.Signature.value.hex()
                if ins.operand.table==43:
                    blob=pe.net.mdtables.MethodSpec.rows[ins.operand.rid-1].Instantiation.value
                    if not isinstance(blob,bytes) or not 2<=len(blob)<=2048 or blob[0]!=10:raise ValueError('Invalid generic method instantiation')
                    row['generic_signature']=blob.hex()
                    if blob[:3] in (b'\x0a\x01\x12',b'\x0a\x01\x11'):
                        suffix=blob[3:]
                        if not suffix:raise ValueError('Missing generic type token')
                        first=suffix[0]
                        size=1 if first<128 else 2 if first<192 else 4 if first<224 else 0
                        if len(suffix)!=size or size==0:raise ValueError('Invalid generic type token')
                        encoded=first if size==1 else ((first&63)<<8)|suffix[1] if size==2 else ((first&31)<<24)|(suffix[1]<<16)|(suffix[2]<<8)|suffix[3]
                        table={0:2,1:1,2:27}.get(encoded&3)
                        if table is None or encoded>>2==0:raise ValueError('Invalid generic type reference')
                        row['generic_type']=resolve(Token((table<<24)|(encoded>>2)))
                if ins.opcode.name=='ldftn' and hasattr(member,'Rva'):row['target_rva']=member.Rva
            rows.append(row)
        facts[full]={'rva':method.Rva,'facts':check(rows)}
    if hashlib.sha256(assembly.read_bytes()).hexdigest()!=before:raise ValueError('Assembly changed during metadata read')
    return {'schema_version':1,'origin':'installed_combat_clock_metadata','runtime_observed':False,
            'source':{'path':str(assembly),'sha256':before},
            'methods':facts,'cooldown_seconds':None,'behavior_ticks_per_second':None,
            'notes':['Only verified dataflow facts and method locators are exported; no game method bodies or assets.',
                     'Behavior tick units are established; runtime frequency and actual attack intervals are not observed.',
                     'Existing prototype combat timing is unchanged.']}

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True)
    args=p.parse_args();result=read_reference(args.installation)
    args.output.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print('Verified',len(result['methods']),'combat clock methods; elapsed seconds remain unknown.')
if __name__=='__main__':main()
