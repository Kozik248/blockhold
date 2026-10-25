"""Read serialized project gravity only; runtime Physics.gravity overrides remain unobserved."""
from __future__ import annotations
import argparse,hashlib,importlib.metadata,json,math,sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'.godot/reference-tools'))
def settings_summary(tree,path_id,class_id=55):
 if type(class_id) is not int or class_id!=55:raise ValueError('Expected PhysicsManager class55')
 if type(path_id) is not int or path_id==0 or abs(path_id)>9223372036854775807:raise ValueError('Invalid Unity path ID')
 if not isinstance(tree,dict):raise ValueError('Expected serialized settings tree')
 gravity=tree.get('m_Gravity')
 if not isinstance(gravity,dict) or set(gravity)!=set(('x','y','z')):raise ValueError('Missing exact gravity vector')
 if any(type(value) not in (int,float) or not math.isfinite(value) for value in gravity.values()):raise ValueError('Invalid gravity component')
 return {'object_type':'PhysicsManager','class_id':class_id,'path_id':path_id,'serialized_project_default_gravity':{axis:gravity[axis] for axis in ('x','y','z')},'runtime_gravity':None,'runtime_overrides_observed':False}

def read_reference(installation):
 import UnityPy
 path=Path(installation)/'Castle Story_Data'/'globalgamemanagers'
 if path.stat().st_size>32*1024*1024:raise ValueError('Settings file exceeds bound')
 before=hashlib.sha256(path.read_bytes()).hexdigest();env=UnityPy.load(str(path));settings=[]
 for obj in env.objects:
  if obj.type.name=='PhysicsManager':settings.append(settings_summary(obj.read_typetree(check_read=True),obj.path_id,obj.type.value))
 if len(settings)!=1:raise ValueError('Expected one serialized PhysicsManager')
 if hashlib.sha256(path.read_bytes()).hexdigest()!=before:raise ValueError('Settings source changed during read')
 return {'schema_version':1,'origin':'installed_serialized_physics_settings','runtime_observed':False,'source':{'path':str(path),'sha256':before},'reader_versions':{'UnityPy':importlib.metadata.version('UnityPy')},'settings':settings,'notes':['Only the serialized gravity vector and object locator are exported; no assets are copied and no game methods are executed.','This is the stored project default, not an observed runtime Physics.gravity value. Game initialization or mode logic can override it before ProjectilePhysics snapshots its Y component.','Float32 values are preserved without rounding to a convenient decimal. Prototype physics and default balance are unchanged.']}

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();report=read_reference(a.installation);a.output.write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n',encoding='utf-8');print('Verified serialized PhysicsManager gravity; runtime value remains unobserved.')
if __name__=='__main__':main()
