"""Read serialized character prefab numbers, without executing game assemblies or exporting assets."""
from __future__ import annotations
import argparse
import hashlib
import json
import math
from pathlib import Path
import sys
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/".godot"/"reference-tools"))
ACTORS=("Bricktron","Biftron","Minitron","Corruptron","Magitron")
PROFESSIONS={name:"Brix.Game.AI."+("Builder" if name=="Bricktron" else name) for name in ACTORS}
DAMAGE="Brix.Game.AI.Damage.BricktronDamageReceiver"
MOVEMENT="Brix.Game.AI.Locomotion4"
DRIVER="Brix.Lua.LuaDriver"


def number(value,minimum=None):
    if type(value) not in (int,float) or not math.isfinite(value) or minimum is not None and value<minimum:
        raise ValueError("Invalid serialized number")
    return value


def flag(value):
    if type(value) not in (int,bool) or value not in (0,1):raise ValueError("Invalid serialized flag")
    return bool(value)


def validate_header(header: dict,tree: dict) -> None:
    keys=("m_GameObject","m_Enabled","m_Script","m_Name")
    if any(key not in header or key not in tree or header[key]!=tree[key] for key in keys):
        raise ValueError("Independent Unity header mismatch")


def character_summary(actor: str,components: dict[str,dict]) -> dict:
    if actor not in ACTORS:raise ValueError("Unknown actor")
    required=(DRIVER,DAMAGE,MOVEMENT,PROFESSIONS[actor])
    if any(key not in components for key in required):raise ValueError("Missing character component")
    if components[DRIVER].get('Handle')!='fy_'+actor:raise ValueError("Factory handle mismatch")
    health=components[DAMAGE];movement=components[MOVEMENT];profession=components[PROFESSIONS[actor]]
    walking=movement['States']['Movement']['Walking']
    running=movement['States']['Movement']['Running']
    return {"actor":actor,"factory_handle":"fy_"+actor,
            "serialized_damage_receiver":{key:number(health[key],0) for key in
                ('_maxHP','_hp','_regenPerSecond','_delayBeforeRegenPops','_maxStamina','StaminaRegenPerSecond')},
            "serialized_locomotion":{"WalkSpeedMperS":number(walking['WalkSpeedMperS'],0),
                "RunSpeedMperS":number(running['RunSpeedMperS'],0),"NoRun":flag(movement['NoRun'])},
            "serialized_profession":{"BaseAggroRange":number(profession['BaseAggroRange'],0),
                "AttackCooldown":number(profession['AttackCooldown'],0),"AttackCooldownRandomness":number(profession['AttackCooldownRandomness'],0)},
            "effective_runtime_max_hp":None,"attack_cooldown_seconds":None}


def component_info(comp):
    header=comp.read_typetree(check_read=False)
    data=comp.read(check_read=False)
    if not data.m_Script.m_PathID:return None
    script=data.m_Script.deref_parse_as_object()
    return {"header":header,"script":script,"typename":script.m_Namespace+'.'+script.m_ClassName,
            "script_path_id":data.m_Script.m_PathID}


def component_payload(comp,generator,info):
    script=info['script']
    node=generator.get_nodes_up(script.m_AssemblyName,info['typename'])
    if [c.m_Name for c in node.m_Children[:4]]!=['m_GameObject','m_Enabled','m_Script','m_Name']:
        raise ValueError("Unsupported generated MonoBehaviour header")
    for child in node.m_Children:
        if child.m_Name=='m_Enabled':child.m_MetaFlag=int(child.m_MetaFlag or 0)|16384
    tree=comp.read_typetree(nodes=node,check_read=True)
    validate_header(info['header'],tree)
    return tree


def read_reference(installation: Path) -> dict:
    import importlib.metadata
    import UnityPy
    from UnityPy.helpers import TypeTreeHelper
    from UnityPy.helpers.TypeTreeGenerator import TypeTreeGenerator
    root=installation/'Castle Story_Data'
    source=root/'level7'
    generator=TypeTreeGenerator('5.6.5f1')
    generator.load_local_dll_folder(str(root/'Managed'))
    environment=UnityPy.load(str(source))
    original_boost=TypeTreeHelper.read_typetree_boost
    TypeTreeHelper.read_typetree_boost=None
    candidates=[]
    try:
        for obj in list(environment.objects):
            if obj.type.name!='GameObject':continue
            go=obj.read()
            if go.m_Name not in ACTORS:continue
            components={};locators={}
            wanted={DRIVER,DAMAGE,MOVEMENT,PROFESSIONS[go.m_Name]}
            for entry in go.m_Component:
                comp=entry.component.deref()
                if comp.type.name!='MonoBehaviour':continue
                info=component_info(comp)
                if info is None:continue
                script=info['script'];typename=info['typename']
                if typename not in wanted:continue
                if typename in components:raise ValueError("Duplicate character component")
                tree=component_payload(comp,generator,info)
                components[typename]=tree
                locators[typename]={"object_path_id":comp.path_id,"byte_size_verified":comp.byte_size,
                                     "script_path_id":info["script_path_id"],"script_assembly":script.m_AssemblyName}
            if not components:continue
            summary=character_summary(go.m_Name,components)
            summary['game_object_path_id']=obj.path_id
            summary['component_locators']=locators
            candidates.append(summary)
        if len(candidates)!=len(ACTORS) or {r['actor'] for r in candidates}!=set(ACTORS):
            raise ValueError("Missing or duplicate character prefabs")
        return {"schema_version":1,"origin":"installed_serialized_character_prefabs","runtime_observed":False,
                "sources":[{"path":str(path),"sha256":hashlib.sha256(path.read_bytes()).hexdigest()} for path in
                    [source,root/'globalgamemanagers.assets',*sorted((root/'Managed').glob('*.dll'))]],
                "reader_versions":{name:importlib.metadata.version(name) for name in ('UnityPy','TypeTreeGeneratorAPI')},
                "unity_schema_version":"5.6.5f1","header_validation":"independent Unity header, corrected Enabled alignment, complete byte consumption",
                "characters":candidates,
                "notes":["Only scalar prefab facts and locators are exported; no game assets or method bodies are copied.",
                         "Assemblies are read as metadata by the generator, not executed as game code.",
                         "Serialized _hp is not observed starting health. Runtime initialization, equipment and levels can modify stats.",
                         "Cooldown units and effective runtime HP remain unresolved, never guessed from serialized numbers."]}
    finally:TypeTreeHelper.read_typetree_boost=original_boost


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--installation',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    args=parser.parse_args()
    result=read_reference(args.installation)
    args.output.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print(json.dumps({"characters":len(result['characters']),"serialized_max_hp":{c['actor']:c['serialized_damage_receiver']['_maxHP'] for c in result['characters']}}))

if __name__=='__main__':main()
