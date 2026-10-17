"""Extract scalar equipment statistics from serialized JSON as inert data.

Never instantiate CLR $type names, load a game assembly into a runtime, or
export the nested profiles/delegates. Unity parsing verifies full bytes and
an independent MonoBehaviour header through the existing metadata helper.
"""
from __future__ import annotations
import argparse,hashlib,json,math,sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'tools'))
sys.path.insert(0,str(ROOT/'.godot'/'reference-tools'))
from read_reference_characters import component_info,component_payload,DRIVER
HANDLES=('fy_SwordProp','fy_AlchemistHat','fy_HalberdierHelmet','fy_HammerProp','fy_WarlockBlast',
         'fy_HalberdierWeapon','fy_PickaxeProp','fy_MinitronHandletProp','fy_ArtificerHat','fy_AlchemistBackpack',
         'fy_ArtificerPouch','fy_ArcherCapProp','fy_ArtificerWeapon','fy_ArbalistPouch','fy_BowProp',
         'fy_KnightHelmetProp','fy_QuiverProp','fy_ShieldProp','fy_ArbalistHat','fy_ArbalistWeapon',
         'fy_AxeProp','fy_BiftronFistProp','fy_CorruptronClawProp')
APPEARANCE='Brix.Game.Semantique.Apparence'
STATISTICS={'MeleeDamage','MeleeWeight','RangeDamage','RangePrecision','VisionDistance',
            'BlockBreaking','Protection','BlockAngle','StaminaBonus','RangeAmmunition',
            'ToolSmithing','BlockRepair','MineralHarvesting','WoodCutting','Encombrement'}
MARKERS={'Sword','KnightTool','Outil','Bow','ArcherTool','Helmet','Shield','CrossbowTool','CrossbowWeapon',
         'AlchemistTool','AlchemistHelmet','HalbardTool','KettleHat','WorkerTool','Hammer','Halbard','Pickaxe',
         'GeomancerTool','GeomancerHat','AlchemistPouch','GeomancerProp','Cap','GeomancerWeapon','CrossbowProp',
         'Quiver','CrossbowHat','Axe'}
ASSEMBLY='Assembly-CSharp-firstpass'


def unique_object(pairs):
    result={}
    for key,value in pairs:
        if key in result:raise ValueError('Duplicate JSON property')
        result[key]=value
    return result


def parse_statistics(text: str) -> dict:
    if not isinstance(text,str) or len(text)>131072:raise ValueError('Missing or oversized adjective JSON')
    rows=json.loads(text,object_pairs_hook=unique_object,parse_constant=lambda s: (_ for _ in ()).throw(ValueError('Non-finite JSON constant')))
    if not isinstance(rows,list) or not rows or len(rows)>64:raise ValueError('Invalid adjective array')
    result={};seen=set()
    for row in rows:
        if not isinstance(row,dict) or not isinstance(row.get('$type'),str):raise ValueError('Missing adjective type')
        pieces=row['$type'].split(', ')
        if len(pieces)!=2 or pieces[1]!=ASSEMBLY or not pieces[0].startswith('Brix.Game.AI.'):
            raise ValueError('Unrecognized inert type tag')
        name=pieces[0].removeprefix('Brix.Game.AI.')
        if name in seen or name not in STATISTICS|MARKERS:raise ValueError('Duplicate or unsupported adjective')
        seen.add(name)
        if name not in STATISTICS:continue # Nested profession profiles are not statistics and are never executed.
        if set(row)!={'$type','_valeur','valeur'}:raise ValueError('Unsupported statistic fields')
        value=row['_valeur']
        if type(value) is not int or not 0<=value<=1000000 or type(row['valeur']) is not int or row['valeur']!=value:
            raise ValueError('Invalid or mismatched statistic quantities')
        result[name]=value
    if not result:raise ValueError('No supported scalar statistics')
    return result


def damage_consumer(rows: list[dict], ranged: bool) -> dict:
    prefix=[('ldarg.0',None),('ldsfld','Brix.Game.AI.Adjectif::'+('rangeDamage' if ranged else 'meleeDamage')),
            ('call','Brix.Game.AI.Profession::GetStatistic')]
    if not ranged:prefix += [('ldc.i4.s',12),('call','UnityEngine.Mathf::Max')]
    prefix += [('conv.r4',None),('call','Brix.Game.Rules.CombatRules::get_UnitToUnitDamageMultiplier'),('mul',None)]
    if not ranged:prefix += [('ldarg.0',None),('call','Brix.Game.AI.Profession::get_MeleeDamageLevelMultiplier'),('mul',None)]
    prefix += [('call','UnityEngine.Mathf::RoundToInt'),('ret',None)]
    if [(r['op'],r.get('value')) for r in rows]!=prefix:raise ValueError('Unsupported damage consumer')
    return {'statistic':'RangeDamage' if ranged else 'MeleeDamage','minimum_before_multipliers':None if ranged else 12,
            'unit_damage_rule_multiplier_applied':True,'melee_level_multiplier_applied':not ranged,
            'integer_rounding':'UnityEngine.Mathf.RoundToInt','effective_damage':None}


def level_multiplier(rows: list[dict]) -> dict:
    names=['ldc.r4','ldarg.0','call','ldc.i4.1','sub','ldc.i4.0','call','conv.r4','ldc.r4','mul','add','ret']
    if [r['op'] for r in rows]!=names or rows[2].get('value')!='Brix.Game.AI.Profession::get_CharacterLevel' or rows[6].get('value')!='UnityEngine.Mathf::Max':
        raise ValueError('Unsupported melee level multiplier')
    start,step=rows[0].get('value'),rows[8].get('value')
    if type(start) not in (int,float) or start!=1.0 or type(step) not in (int,float) or not math.isclose(step,0.2,rel_tol=1e-6):
        raise ValueError('Unrecognized level constants')
    return {'base':1.0,'per_level_above_one':0.2,'level_below_one_clamped':True,'runtime_level':None}


def maximum_bonus(rows: list[dict], stamina: bool) -> dict:
    owner='Brix.Game.AI.Damage.'+('BricktronDamageReceiver' if stamina else 'DamageReceiver')
    field='MaxStamina' if stamina else 'MaxHP'
    expected=[('ldarg.0',None),('call','UnityEngine.Component::GetComponent'),
              ('callvirt','Brix.External.Factories.AssetKeyHolder::get_AssetKey'),
              ('call','Brix.External.Factories.Factory::Peek'),('callvirt','UnityEngine.GameObject::GetComponent'),
              ('stloc.0',None),('ldarg.0',None),('call','UnityEngine.Component::GetComponent'),('ldarg.1',None),
              ('conv.r4',None),('ldloc.0',None),('callvirt',owner+'::get_'+field),('add',None),('ldarg.0',None),
              ('call','Brix.Game.AI.Profession::get_CharacterLevel'),('conv.r4',None),('mul',None),
              ('callvirt',owner+'::set_'+field),('ret',None)]
    if [(r['op'],r.get('value')) for r in rows]!=expected:raise ValueError('Unsupported maximum bonus calculation')
    return {'maximum':field,'formula':'(factory_template_maximum + supplied_bonus) * character_level',
            'template_source':'Factory.Peek(current AssetKey)','runtime_maximum':None}


def toolbag_bonus_links(rows: list[dict]) -> dict:
    result={}
    for statistic,setter in [('protection','SetHpBonus'),('staminaBonus','SetStaminaBonus')]:
        starts=[i-2 for i,r in enumerate(rows) if r['op']=='ldsfld' and r.get('value')=='Brix.Game.AI.Adjectif::'+statistic]
        if len(starts)!=1 or starts[0]<0:raise ValueError('Missing or ambiguous bonus source')
        block=rows[starts[0]:starts[0]+13]
        expected=['ldarg.0','ldfld','ldsfld','callvirt','stloc.s','ldloc.s','ldloc.s','brfalse','ldloc.s','callvirt','br','ldc.i4.0','callvirt']
        if [r['op'] for r in block]!=expected:raise ValueError('Unsupported toolbag bonus branch')
        if (block[1].get('value')!='Brix.Game.AI.Toolbag::_toolStatistics' or block[3].get('value')!='.Description::Get'
                or block[9].get('value')!='Brix.Game.AI.Quantite::get_valeur'
                or block[12].get('value')!='Brix.Game.AI.Profession::'+setter
                or str(block[4].get('value'))!=str(block[6].get('value')) or str(block[4].get('value'))!=str(block[8].get('value'))
                or block[7].get('value')!=block[11].get('offset') or block[10].get('value')!=block[12].get('offset')):
            raise ValueError('Bonus data flow does not match')
        result[statistic]={'consumer':setter,'missing_statistic_bonus':0,'is_armor_percentage':False if statistic=='protection' else None}
    return result


def maximum_change(rows: list[dict], stamina: bool) -> dict:
    owner='Brix.Game.AI.Damage.'+('BricktronDamageReceiver' if stamina else 'DamageReceiver')
    maximum='MaxStamina' if stamina else 'MaxHP'
    field='_maxStamina' if stamina else '_maxHP'
    current='CurrentStamina' if stamina else 'CurrentHP'
    network='set_Network_maxStamina' if stamina else 'set_Network_maxHP'
    expected=[('ldarg.0',None),('ldfld',owner+'::'+field),('ldarg.1',None),('beq','return'),
              ('ldarg.0',None),('ldfld',owner+'::'+field),('stloc.0',None),('ldarg.0',None),('ldarg.1',None),
              ('call',owner+'::'+network),('ldarg.0',None),('ldarg.0',None),('call',owner+'::get_'+current),
              ('ldarg.1',None),('ldloc.0',None),('sub',None),('add',None),('ldc.r4',1.0),('ldarg.1',None),
              ('call','UnityEngine.Mathf::Clamp'),('call',owner+'::set_'+current),('ret',None)]
    actual=[(r['op'],r.get('value')) for r in rows]
    if len(rows)!=len(expected) or rows[3].get('value')!=rows[-1].get('offset'):raise ValueError('Unsupported unchanged-maximum branch')
    actual[3]=('beq','return')
    if actual!=expected:raise ValueError('Unsupported current-value adjustment')
    return {'maximum':maximum,'when_maximum_unchanged':'no_change',
            'current_after_change':'clamp(current_before + new_maximum - old_maximum, 1, new_maximum)',
            'current_value_is_observed':False}


def fresh_health_initialization(rows: list[dict]) -> dict:
    owner='Brix.Game.AI.Damage.DamageReceiver'
    prefix=[('ldarg.0',None),('call','Brix.Components.NetworkBrixComponent::Awake'),('ldarg.0',None),
            ('ldfld',owner+'::_lastDamageTimestamp'),('brtrue','skip'),('ldarg.0',None),('ldarg.0',None),
            ('ldfld',owner+'::_maxHP'),('call',owner+'::set_Network_hp')]
    if len(rows)<10 or rows[4].get('value')!=rows[9].get('offset'):raise ValueError('Unsupported initial-health guard')
    actual=[(r['op'],r.get('value')) for r in rows[:9]];actual[4]=('brtrue','skip')
    if actual!=prefix:raise ValueError('Unsupported initial-health source')
    return {'condition':'_lastDamageTimestamp is null','requested_initial_hp_source':'_maxHP',
            'runtime_timestamp_is_observed':False,'effective_initial_hp':None}


def read_consumers(assembly: Path) -> dict:
    import dnfile
    from dncil.cil.body.reader import read_method_body_from_bytes
    from dncil.clr.token import Token
    pe=dnfile.dnPE(str(assembly));owners={};methods={}
    for typ in pe.net.mdtables.TypeDef.rows:
        owner=str(typ.TypeNamespace)+'.'+str(typ.TypeName)
        for item in [*typ.FieldList,*typ.MethodList]:owners[id(item.row)]=owner
        for item in typ.MethodList:methods.setdefault(owner+'::'+str(item.row.Name),[]).append(item.row)
    def type_name(row):
        if hasattr(row,'TypeName'):return str(row.TypeNamespace)+'.'+str(row.TypeName)
        if hasattr(row,'Signature'):
            data=row.Signature.value
            if len(data)>=3 and data[:2] in (bytes([21,18]),bytes([21,17])):
                first=data[2]
                if first<128:token=first
                elif first<192:token=((first&63)<<8)|data[3]
                else:token=((first&31)<<24)|(data[3]<<16)|(data[4]<<8)|data[5]
                table=['TypeDef','TypeRef','TypeSpec'][token&3]
                return type_name(getattr(pe.net.mdtables,table).rows[(token>>2)-1])
        return 'UnresolvedTypeSpec'
    def resolve(value):
        if not isinstance(value,Token):return value
        if value.table==43:
            row=pe.net.mdtables.MethodSpec.rows[value.rid-1].Method.row
        else:
            table={1:'TypeRef',2:'TypeDef',4:'Field',6:'MethodDef',10:'MemberRef',27:'TypeSpec'}.get(value.table)
            if table is None:raise ValueError('Unsupported consumer metadata token')
            row=getattr(pe.net.mdtables,table).rows[value.rid-1]
            if table in ('TypeRef','TypeDef','TypeSpec'):return type_name(row)
        owner=owners.get(id(row))
        if owner is None:
            cls=row.Class.row
            owner=type_name(cls)
        return owner+'::'+str(row.Name)
    result={}
    for name,ranged in [('get_MeleeDamage',False),('get_RangeDamage',True),('get_MeleeDamageLevelMultiplier',None),('SetHpBonus','hp'),('SetStaminaBonus','stamina'),('CompileToolStatistics','toolbag'),('set_MaxHP','hp_setter'),('set_MaxStamina','stamina_setter'),('Awake','health_awake')]:
        owner={'toolbag':'Brix.Game.AI.Toolbag','hp_setter':'Brix.Game.AI.Damage.DamageReceiver',
               'stamina_setter':'Brix.Game.AI.Damage.BricktronDamageReceiver','health_awake':'Brix.Game.AI.Damage.DamageReceiver'}.get(ranged,'Brix.Game.AI.Profession')
        full=owner+'::'+name
        if len(methods.get(full,[]))!=1:raise ValueError('Missing or ambiguous consumer')
        method=methods[full][0]
        rows=[{'op':i.opcode.name,'value':resolve(i.operand),'offset':i.offset} for i in read_method_body_from_bytes(pe.get_data(method.Rva)).instructions if i.opcode.name!='nop']
        if ranged=='health_awake':facts=fresh_health_initialization(rows)
        elif ranged in ('hp_setter','stamina_setter'):facts=maximum_change(rows,ranged=='stamina_setter')
        elif ranged=='toolbag':facts=toolbag_bonus_links(rows)
        elif ranged in ('hp','stamina'):facts=maximum_bonus(rows,ranged=='stamina')
        else:facts=level_multiplier(rows) if ranged is None else damage_consumer(rows,ranged)
        result[name]={'rva':method.Rva,'facts':facts}
    return result


def read_reference(installation: Path) -> dict:
    import importlib.metadata,UnityPy
    from UnityPy.helpers import TypeTreeHelper
    from UnityPy.helpers.TypeTreeGenerator import TypeTreeGenerator
    root=installation/'Castle Story_Data';source=root/'level5';assembly=root/'Managed'/(ASSEMBLY+'.dll')
    generator=TypeTreeGenerator('5.6.5f1');generator.load_local_dll_folder(str(root/'Managed'))
    environment=UnityPy.load(str(source));records=[]
    boost=TypeTreeHelper.read_typetree_boost;TypeTreeHelper.read_typetree_boost=None
    try:
        for obj in list(environment.objects):
            if obj.type.name!='GameObject':continue
            go=obj.read();components=[];handle=None
            for entry in go.m_Component:
                comp=entry.component.deref()
                if comp.type.name!='MonoBehaviour':continue
                info=component_info(comp)
                if info is None:continue
                components.append((comp,info))
                if info['typename']==DRIVER:handle=component_payload(comp,generator,info).get('Handle')
            if handle not in HANDLES:continue
            matches=[(comp,info) for comp,info in components if info['typename']==APPEARANCE]
            if len(matches)!=1:raise ValueError('Missing or duplicate semantic component')
            comp,info=matches[0];tree=component_payload(comp,generator,info)
            raw=tree['description']['_dicoAdjectifs']['adjectives']
            facts=parse_statistics(raw)
            records.append({'factory_handle':handle,'game_object_path_id':obj.path_id,'object_path_id':comp.path_id,
                            'byte_size_verified':comp.byte_size,'script_path_id':info['script_path_id'],
                            'adjective_json_sha256':hashlib.sha256(raw.encode()).hexdigest(),
                            'serialized_statistics':facts,'effective_damage':None})
        if len(records)!=len(HANDLES) or {r['factory_handle'] for r in records}!=set(HANDLES):raise ValueError('Missing or duplicate semantic templates')
        return {'schema_version':1,'origin':'installed_serialized_semantic_statistics','runtime_observed':False,
                'sources':[{'path':str(p),'sha256':hashlib.sha256(p.read_bytes()).hexdigest()} for p in [source,root/'globalgamemanagers.assets',*sorted((root/'Managed').glob('*.dll'))]],
                'reader_versions':{n:importlib.metadata.version(n) for n in ('UnityPy','TypeTreeGeneratorAPI','dnfile','dncil')},
                'equipment':records,'damage_consumers':read_consumers(assembly),
                'notes':['JSON type tags are inert strings; no object or delegate deserialization is performed.',
                         'Only whitelisted scalar statistics are exported; nested profiles and assets are excluded.',
                         'Serialized statistic is not damage after rules, levels, blocking and protection.',
                         'Projectile Power remains a separate launch parameter; it is not substituted for RangeDamage.']}
    finally:TypeTreeHelper.read_typetree_boost=boost


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True)
    a=p.parse_args();result=read_reference(a.installation)
    a.output.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print('Read',len(result['equipment']),'semantic templates; effective runtime damage remains unknown.')
if __name__=='__main__':main()
