extends Node3D
## Static art only. Read Mesh resources from scene state; never instantiate actor scenes.
const Draft=preload("res://scripts/system/map_draft.gd")
const Definition=preload("res://scripts/system/map_definition.gd")
const Rig=preload("res://scripts/system/humanoid_visual_rig.gd")
const SCENES={"trees":"res://scenes/tree.tscn","fiber_plants":"res://scenes/fiber_plant.tscn","crystal":"res://scenes/home_crystal.tscn","spawns":"res://scenes/worker.tscn"}
var _cache:Dictionary={}
var object_count:int=0
var mesh_instance_count:int=0
var bounds:AABB
var has_bounds:bool=false
func _init()->void:name="MapObjectPreview"
func _prototypes(kind:String)->Array:
 if _cache.has(kind):return _cache[kind]
 var result:Array=_scene_parts(load(SCENES[kind]))
 if kind=="spawns":
  var original:ArrayMesh=Rig._make_mesh("civilian");var arrays:Array=original.surface_get_arrays(0);arrays[Mesh.ARRAY_BONES]=null;arrays[Mesh.ARRAY_WEIGHTS]=null
  var rest:=ArrayMesh.new();rest.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);rest.surface_set_material(0,original.surface_get_material(0))
  result.append({"mesh":rest,"local":Transform3D(Basis.IDENTITY,Vector3(0,0.85,0))})
 _cache[kind]=result;return result
func clear()->void:
 for child:Node in get_children():child.free()
 object_count=0;mesh_instance_count=0;has_bounds=false;bounds=AABB()
func rebuild(definition:Dictionary)->bool:
 clear()
 if not Draft.valid_definition(definition):return false
 for kind:String in SCENES:
  var values:Array=[definition[kind]] if kind=="crystal" else definition[kind];var coordinates:Array=[]
  for value:Variant in values:
   if value!=null:coordinates.append(Definition._cell(value))
  if coordinates.is_empty():continue
  var parts:Array=_prototypes(kind)
  if parts.is_empty():clear();return false
  object_count+=coordinates.size()
  for part:Dictionary in parts:
   var data:=MultiMesh.new();data.transform_format=MultiMesh.TRANSFORM_3D;data.mesh=part.mesh;data.instance_count=coordinates.size()
   for index:int in range(coordinates.size()):
    var transform:Transform3D=Transform3D(Basis.IDENTITY,Vector3(coordinates[index])+Vector3(0.5,1.0,0.5))*part.local
    data.set_instance_transform(index,transform);var box:AABB=transform*part.mesh.get_aabb()
    bounds=bounds.merge(box) if has_bounds else box;has_bounds=true
   var group:=MultiMeshInstance3D.new();group.multimesh=data;add_child(group);mesh_instance_count+=coordinates.size()
 return true

## Exported binary scenes may store Node3D transform instead of position/rotation/scale.
## Preserve that complete transform without instantiating gameplay nodes.
func _scene_parts(scene:PackedScene)->Array:
 var result:Array=[];var state:SceneState=scene.get_state()
 for index:int in range(state.get_node_count()):
  if state.get_node_type(index)!=&"MeshInstance3D" or str(state.get_node_path(index,true))!=".":continue
  var mesh:Mesh;var position:=Vector3.ZERO;var rotation:=Vector3.ZERO;var scale:=Vector3.ONE;var shown:bool=true;var packed_transform:=Transform3D.IDENTITY;var has_transform:bool=false
  for property:int in range(state.get_node_property_count(index)):
   var value:Variant=state.get_node_property_value(index,property)
   match str(state.get_node_property_name(index,property)):
    "transform":packed_transform=value;has_transform=true
    "mesh":mesh=value
    "position":position=value
    "rotation":rotation=value
    "scale":scale=value
    "visible":shown=value
  if shown and mesh!=null:result.append({"mesh":mesh,"local":packed_transform if has_transform else Transform3D(Basis.from_euler(rotation).scaled(scale),position)})
 return result
