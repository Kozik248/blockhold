extends Node3D
## Render-only, bounded feedback. It never owns or changes a map draft.
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
const LIMIT=4096
var instances:MultiMeshInstance3D
var _material:StandardMaterial3D
var instance_count:int:
 get:return instances.multimesh.instance_count
func _init()->void:
 name="BrushFeedback";instances=MultiMeshInstance3D.new();add_child(instances);instances.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 _material=StandardMaterial3D.new();_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;_material.cull_mode=BaseMaterial3D.CULL_DISABLED
 var mesh:=BoxMesh.new();mesh.size=Vector3.ONE*1.025;mesh.material=_material
 var data:=MultiMesh.new();data.transform_format=MultiMesh.TRANSFORM_3D;data.mesh=mesh;instances.multimesh=data
func clear()->void:instances.multimesh.instance_count=0
func show_cells(cells:Array,color:Color)->bool:
 if cells.size()>LIMIT or not is_finite(color.r) or not is_finite(color.g) or not is_finite(color.b) or not is_finite(color.a):clear();return false
 var seen:Dictionary={}
 for value:Variant in cells:
  if not value is Vector3i or not Grid.contains(value) or seen.has(value):clear();return false
  seen[value]=true
 _material.albedo_color=color;instances.multimesh.instance_count=cells.size()
 for index:int in range(cells.size()):instances.multimesh.set_instance_transform(index,Transform3D(Basis.IDENTITY,Vector3(cells[index])+Vector3.ONE*0.5))
 return true
