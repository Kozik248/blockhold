extends "res://tests/map_sculpt_test.gd"
const Objects=preload("res://scripts/ui/map_object_preview.gd")
func run()->void:
 var objects:Node3D=Objects.new()
 check(objects.has_method("_scene_parts"),"static mesh extraction supports exported SceneState transform properties")
 if not objects.has_method("_scene_parts"):objects.free();finish();return
 var root_node:=Node3D.new();var mesh:=BoxMesh.new();mesh.size=Vector3(2,3,4)
 var expected:=Transform3D(Basis.from_euler(Vector3(0.2,0.7,-0.1)).scaled(Vector3(2,0.5,1.5)),Vector3(3,9,-4))
 var shown:=MeshInstance3D.new();shown.mesh=mesh;shown.transform=expected;root_node.add_child(shown);shown.owner=root_node
 var hidden:=MeshInstance3D.new();hidden.mesh=mesh;hidden.visible=false;root_node.add_child(hidden);hidden.owner=root_node
 var container:=Node3D.new();root_node.add_child(container);container.owner=root_node
 var nested:=MeshInstance3D.new();nested.mesh=mesh;container.add_child(nested);nested.owner=root_node
 var packed:=PackedScene.new();check(packed.pack(root_node)==OK,"transformed static fixture packs without actor scenes")
 var state:SceneState=packed.get_state();var has_transform:bool=false
 for index:int in range(state.get_node_property_count(1)):
  if str(state.get_node_property_name(1,index))=="transform":has_transform=true
 check(has_transform,"fixture exercises actual packed transform serialization")
 var parts:Array=objects._scene_parts(packed)
 check(parts.size()==1,"only visible direct mesh children are extracted")
 if parts.size()==1:
  check(parts[0].mesh==mesh,"static extraction shares the original mesh resource")
  check(parts[0].local.is_equal_approx(expected),"packed transform preserves translation rotation and nonuniform scale")
  var actual:AABB=parts[0].local*parts[0].mesh.get_aabb();var wanted:AABB=expected*mesh.get_aabb()
  check(actual.is_equal_approx(wanted),"packed transform produces exact full mesh bounds")
 root_node.free();objects.free();finish()
