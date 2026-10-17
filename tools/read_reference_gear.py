"""Read serialized weapon-template facts without treating components as runtime abilities."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import sys
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'tools'))
sys.path.insert(0,str(ROOT/'.godot'/'reference-tools'))
from read_reference_characters import component_info,component_payload,number,flag,DRIVER
HANDLES=('fy_SwordProp','fy_ShieldProp','fy_KnightHelmetProp','fy_BowProp','fy_ArbalistWeapon',
         'fy_MinitronHandletProp','fy_BiftronFistProp','fy_CorruptronClawProp')
MELEE='.MeleeWeapon'
PROJECTILE='Brix.Game.AI.ProjectileWeapon'
TOOL='.Tool'


def gear_summary(handle: str,components: dict[str,dict],allowed_handles=HANDLES) -> dict:
    if handle not in allowed_handles or components.get(DRIVER,{}).get('Handle')!=handle:
        raise ValueError('Unknown or mismatched equipment factory')
    result={'factory_handle':handle,'effective_damage':None,'runtime_projectile_enabled':None}
    if MELEE in components:
        data=components[MELEE]
        result['serialized_melee']={'Range':number(data['Range'],0),'CanStrike':flag(data['CanStrike'])}
    if PROJECTILE in components:
        data=components[PROJECTILE]
        result['serialized_projectile']={key:number(data[key],0) for key in ('Power','PreferredAngle','MinRange','MaxRange','AmmoCount','StaminaCost')}
        if data['MinRange']>data['MaxRange'] or type(data['AmmoCount']) is not int:raise ValueError('Invalid projectile range or ammo')
        ammo=data['ammoAssetKey']
        if any(not isinstance(ammo.get(key),str) or not ammo[key] for key in ('Factory','Name')):raise ValueError('Unknown projectile asset key')
        result['serialized_projectile']['ammo_asset_key']={key:ammo[key] for key in ('Factory','Name')}
    if TOOL in components:result['serialized_tool_archetype']=number(components[TOOL]['archetype'],0)
    if not any(key in result for key in ('serialized_melee','serialized_projectile','serialized_tool_archetype')):
        raise ValueError('Missing equipment definition')
    return result


def read_reference(installation: Path,all_equipment: bool=False) -> dict:
    import importlib.metadata
    import UnityPy
    from read_reference_semantics import HANDLES as EXPANDED_HANDLES
    handles=EXPANDED_HANDLES if all_equipment else HANDLES
    from UnityPy.helpers import TypeTreeHelper
    from UnityPy.helpers.TypeTreeGenerator import TypeTreeGenerator
    root=installation/'Castle Story_Data';source=root/'level5'
    generator=TypeTreeGenerator('5.6.5f1');generator.load_local_dll_folder(str(root/'Managed'))
    environment=UnityPy.load(str(source))
    boost=TypeTreeHelper.read_typetree_boost;TypeTreeHelper.read_typetree_boost=None
    records=[]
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
            if handle not in handles:continue
            selected={};locators={}
            for comp,info in components:
                name=info['typename']
                if name not in (DRIVER,MELEE,PROJECTILE,TOOL):continue
                if name in selected:raise ValueError('Duplicate gear component')
                selected[name]=component_payload(comp,generator,info)
                locators[name]={'object_path_id':comp.path_id,'byte_size_verified':comp.byte_size,'script_path_id':info['script_path_id']}
            summary=gear_summary(handle,selected,handles)
            summary.update({'game_object_path_id':obj.path_id,'component_locators':locators})
            records.append(summary)
        if len(records)!=len(handles) or {r['factory_handle'] for r in records}!=set(handles):
            raise ValueError('Missing or duplicate equipment templates')
        return {'schema_version':1,'origin':'installed_serialized_gear_templates','runtime_observed':False,
                'sources':[{'path':str(p),'sha256':hashlib.sha256(p.read_bytes()).hexdigest()} for p in
                           [source,root/'globalgamemanagers.assets',*sorted((root/'Managed').glob('*.dll'))]],
                'reader_versions':{n:importlib.metadata.version(n) for n in ('UnityPy','TypeTreeGeneratorAPI')},
                'equipment':records,
                'notes':['Full byte count and independent Unity header verified for every reported component.',
                         'Power is kept as a serialized field; it is not claimed to be damage.',
                         'A projectile component on an enemy template does not prove an enabled runtime ranged attack.',
                         'Semantic factory setup, profession rules and equipment modifiers remain to be measured.']}
    finally:TypeTreeHelper.read_typetree_boost=boost


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--installation',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    parser.add_argument('--all-equipment',action='store_true',help='Include the 23 verified tool and equipment factory handles')
    args=parser.parse_args();result=read_reference(args.installation,args.all_equipment)
    args.output.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print(json.dumps({'equipment_templates':len(result['equipment']),'handles':[r['factory_handle'] for r in result['equipment']]}))

if __name__=='__main__':main()
