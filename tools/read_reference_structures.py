"""Read scalar damage-receiver facts for factory-identified structure prefabs."""
from __future__ import annotations
import argparse,hashlib,json,sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'tools'));sys.path.insert(0,str(ROOT/'.godot/reference-tools'))
from read_reference_characters import component_info,component_payload,number,flag,DRIVER
DAMAGE='Brix.Game.AI.Damage.ObjectDamageReceiver'
FACTORIES={'Catapulte': 'fy_Catapult', 'BanishingWard': 'fy_BanishingWard', 'LanternWard': 'fy_LanternWard', 'Toolrack': 'fy_Toolrack', 'LanternWall': 'fy_LanternWallWard', 'KnightStatue': 'fy_KnightStatue', 'Baril': 'fy_Barrel', 'SingleToolrack': 'fy_Toolrack', 'Workbench': 'fy_Workbench', 'PaintingBig': 'fy_PaintingBig', 'Palette': 'fy_Stockpile', 'PylonGround': 'fy_PylonWard', 'Window': 'fy_Window', 'ShakyDoor': 'fy_ShakyDoor', 'Loom': 'fy_Loom', 'CrystalPatch': 'fy_CrystalPatch', 'PylonWard': 'fy_PylonWard', 'Forge': 'fy_Anvil', 'Chest': 'fy_Chest', 'MachineShop': 'fy_MachineShop', 'PaintingTall': 'fy_PaintingTall', 'HeavyDoor': 'fy_HeavyDoor', 'Porte': 'fy_Door', 'Furnace': 'fy_Furnace', 'CaptureWard': 'fy_CaptureWard', 'SoulWard': 'fy_SoulWard', 'PylonWall': 'fy_PylonWallWard', 'DoubleWindow': 'fy_DoubleWindow', 'PaintingSmall': 'fy_PaintingSmall', 'ChoppingBlock': 'fy_PrimitiveWorkbench', 'Altar': 'fy_Altar', 'PaintingWide': 'fy_PaintingWide', 'HealingWard': 'fy_HealingWard', 'Lab': 'fy_Laboratory', 'BearTrap': 'fy_BearTrap', 'PumpkinPatch': 'fy_PumpkinPatch', 'SentinelWard': 'fy_SentinelWard'}
RESISTANCES=('_meleeResistance','_piercingResistance','_magicResistance','_explosiveResistance','_siegeResistance')
NUMBERS=('_maxHP','_hp','_overkillThreshold','_regenPerSecond','_delayBeforeRegenPops')
def structure_summary(name,components):
    if name not in FACTORIES or DRIVER not in components or components[DRIVER].get('Handle')!=FACTORIES[name]:raise ValueError('Unknown or mismatched structure factory: '+str(name)+' / '+str(components.get(DRIVER,{}).get('Handle')))
    if DAMAGE not in components:raise ValueError('Missing object damage receiver')
    data=components[DAMAGE]
    fields={key:number(data[key],1 if key=='_maxHP' else 0) for key in NUMBERS}
    resistances={key:number(data[key],0) for key in RESISTANCES}
    if any(value>1 for value in resistances.values()):raise ValueError('Unsupported serialized resistance range')
    return {'object_name':name,'factory_handle':FACTORIES[name],'serialized_damage_receiver':fields,
            'serialized_resistance_fields':resistances,'serialized_flags':{'Invincible':flag(data['Invincible']),
            '_corruptronDmgReductionEnabled':flag(data['_corruptronDmgReductionEnabled']),
            'component_enabled':flag(data['m_Enabled'])},'effective_initial_hp':None,'effective_damage_reduction':None}

def read_reference(installation: Path):
    import importlib.metadata,UnityPy
    from UnityPy.helpers import TypeTreeHelper
    from UnityPy.helpers.TypeTreeGenerator import TypeTreeGenerator
    base=installation/'Castle Story_Data';source=base/'level6'
    generator=TypeTreeGenerator('5.6.5f1');generator.load_local_dll_folder(str(base/'Managed'))
    env=UnityPy.load(str(source));boost=TypeTreeHelper.read_typetree_boost;TypeTreeHelper.read_typetree_boost=None
    records=[]
    try:
        for obj in list(env.objects):
            if obj.type.name!='GameObject':continue
            go=obj.read()
            if go.m_Name not in FACTORIES:continue
            components={};locators={}
            for entry in go.m_Component:
                comp=entry.component.deref()
                if comp.type.name!='MonoBehaviour':continue
                info=component_info(comp)
                if info is None or info['typename'] not in (DRIVER,DAMAGE):continue
                typename=info['typename']
                if typename in components:raise ValueError('Duplicate structure component')
                components[typename]=component_payload(comp,generator,info)
                locators[typename]={'object_path_id':comp.path_id,'byte_size_verified':comp.byte_size,
                    'script_path_id':info['script_path_id'],'script_assembly':info['script'].m_AssemblyName}
            if DAMAGE not in components:continue # Blueprint/mesh objects can share the factory root name.
            record=structure_summary(go.m_Name,components)
            record.update(game_object_path_id=obj.path_id,component_locators=locators);records.append(record)
        if len(records)!=len(FACTORIES) or {row['object_name'] for row in records}!=set(FACTORIES):raise ValueError('Missing or duplicate structure prefabs')
        return {'schema_version':1,'origin':'installed_serialized_structure_prefabs','runtime_observed':False,
            'sources':[{'path':str(p),'sha256':hashlib.sha256(p.read_bytes()).hexdigest()} for p in
                [source,base/'globalgamemanagers.assets',*sorted((base/'Managed').glob('*.dll'))]],
            'reader_versions':{name:importlib.metadata.version(name) for name in ('UnityPy','TypeTreeGeneratorAPI')},
            'header_validation':'independent Unity header, corrected Enabled alignment, complete byte consumption',
            'structures':records,'distinct_factory_handle_count':len(set(FACTORIES.values())),
            'factory_variants':{handle:sorted(name for name,value in FACTORIES.items() if value==handle) for handle in sorted(set(FACTORIES.values())) if list(FACTORIES.values()).count(handle)>1},
            'notes':['Only scalar prefab facts, factory keys and locators are exported; no game assets or code execution.',
                'Serialized _hp is not observed initial HP. Resistances are raw fields, not verified damage-reduction formulas.',
                'Scope is 37 factory-identified level6 objects; no inference for terrain blocks, other prefabs, runtime upgrades or effective health.',
                'SoulStone had no unique Lua factory driver in this scene and is intentionally excluded.',
                '37 named prefabs share35 distinct handles. Toolrack/SingleToolrack and PylonGround/PylonWard are separate variants; a handle alone does not select runtime HP.']}
    finally:TypeTreeHelper.read_typetree_boost=boost

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True)
    args=p.parse_args();result=read_reference(args.installation)
    args.output.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print('Verified',len(result['structures']),'factory structure prefabs; effective HP/resistance formulas remain unknown.')
if __name__=='__main__':main()
