extends SceneTree
const E = preload("res://scripts/economy/economy_catalog.gd")
const Equipment = preload("res://scripts/economy/equipment_catalog.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
var checks := 0
var failures := 0
func _initialize() -> void:call_deferred("run")
func check(ok:bool,message:String) -> void:
 checks += 1
 if not ok:failures += 1;printerr("FAIL: "+message)
func outward_normals(mesh:ArrayMesh) -> bool:
 for surface in range(mesh.get_surface_count()):
  var arrays := mesh.surface_get_arrays(surface)
  var vertices:PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
  var normals:PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
  var indices:PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
  var count:int = indices.size() if not indices.is_empty() else vertices.size()
  for offset in range(0,count,3):
   var a:int = indices[offset] if not indices.is_empty() else offset
   var b:int = indices[offset+1] if not indices.is_empty() else offset+1
   var c:int = indices[offset+2] if not indices.is_empty() else offset+2
   if (vertices[b]-vertices[a]).cross(vertices[c]-vertices[a]).dot(normals[a]) >= -0.0000001:return false
 return true
func check_heat_priority() -> void:
 var fixture = preload("res://tests/task_marker_fixture.gd")
 var commands = preload("res://scripts/system/game_command.gd")
 var scene:Node3D = fixture.create(self,false)
 current_scene = scene
 var world:VoxelWorldManager = scene.get_node("VoxelWorldManager")
 var oven := Vector3i(6,1,8)
 var table := Vector3i(8,1,8)
 world._register_block(oven,C.BlockType.FURNACE,0,C.BlockType.STONE)
 world._register_block(table,C.BlockType.WORKBENCH,0,C.BlockType.WOOD_PLANK)
 for x in [2,4,6,8,10,12]:world._register_block(Vector3i(x,0,12),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
 fixture.sync(world)
 for material:int in [3,3,3,3,3,3,3,3,3,3,214,214]:world.deposit_resource(material as C.BlockType)
 check(world.execute_game_command(world.make_world_command(commands.Kind.CRAFT,table,{"batches":1,"recipe_key":"workbench.kettle_hat"})).accepted == 1,"ordinary cap demand queues priority probe")
 var manager:TaskManager = world.get_task_manager()
 var parent:Dictionary = manager.tasks.filter(func(row:Dictionary):return row.get("recipe_key","") == "workbench.kettle_hat")[0]
 check(world.execute_game_command(world.make_game_command(commands.Kind.SET_INTENT_PRIORITY,[],Vector3i.ZERO,parent.intent_id,0,{"priority":9})).accepted == 1,"parent priority is set before automatic heat creation")
 manager._resolve_crafting_dependencies()
 var children:Array = manager.tasks.filter(func(row:Dictionary):return row.has("heat_dependency"))
 check(children.size() == 1 and children[0].intent_priority == 9,"new durable automatic heat inherits parent priority")
 check(world.execute_game_command(world.make_game_command(commands.Kind.SET_INTENT_PRIORITY,[],Vector3i.ZERO,parent.intent_id,0,{"priority":3})).accepted == 1 and children[0].intent_priority == 3,"later parent priority edit reaches existing paid child")
 check(preload("res://scripts/system/save_state_validator.gd").validate(world.serialize()) == OK,"priority probe retains valid durable demand ownership")
 scene.free()
func run() -> void:
 check(Equipment.key_for_role(1) == "knight.sword" and Equipment.key_for_role(3) == "halberdier.poleaxe" and Equipment.key_for_role(2).is_empty(),"normal catalog keeps knight and exposes only the physically funded additional melee class")
 var items := Equipment.items_for("halberdier.poleaxe")
 check(items == [{"slot":"weapon","item":"poleaxe"},{"slot":"head","item":"kettle_hat"}],"role requires the two real semantic equipment items")
 for i in range(2):
  var key:String = ["poleaxe","kettle_hat"][i]
  var id:int = 217+i
  var recipe := E.recipe("workbench."+key)
  check(E.material_for_key(key) == id and E.stack_group_for_material(id) == 14+i and E.resource(key).kind == "equipment","new gear has independent semantic and physical identity")
  check(recipe.version == 2 and recipe.work_units == 10 and recipe.inputs == [{"resource":"wood_plank" if i == 0 else "iron_ingot","quantity":1}] and recipe.outputs == [{"resource":key,"quantity":1}],"static one-input/work10 recipe remains distinct from runtime seconds")
  var mesh := C.resource_mesh(id as C.BlockType)
  var shape := C.resource_shape(id as C.BlockType) as BoxShape3D
  check(mesh is ArrayMesh and mesh == C.resource_mesh(id as C.BlockType) and mesh.get_aabb().size.x <= shape.size.x+0.001 and mesh.get_aabb().size.y <= shape.size.y+0.001 and mesh.get_aabb().size.z <= shape.size.z+0.001,"original horizontal stored gear fits its physical collider")
 check(E.bundle("workbench.halberdier_kit").recipes == [{"recipe_key":"workbench.poleaxe","batches":1},{"recipe_key":"workbench.kettle_hat","batches":1}],"kit expands into two independent paid production jobs")
 check(Equipment.health_bonus_for({"items":items}) == 0,"prototype class invents no reference armor or item HP number")
 check(E.material_for_key("arrow") == 0 and E.material_for_key("halberdier_kit") == 0,"neither a synthetic kit resource nor ammunition appears")
 for id:int in [214,215,216,217,218]:check(outward_normals(C.resource_mesh(id as C.BlockType) as ArrayMesh),"all new original resource triangles use outward lighting normals "+str(id))
 check_heat_priority()
 print("%s: normal halberdier kit catalog (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
