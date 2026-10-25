extends SceneTree
const E = preload("res://scripts/economy/economy_catalog.gd")
const Equipment = preload("res://scripts/economy/equipment_catalog.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Reference = preload("res://scripts/system/reference_catalog.gd")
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
func run() -> void:
 C.reload_defaults()
 check(C.dimensions(C.BlockType.ANVIL) == Vector3i.ONE and C.is_functional(C.BlockType.ANVIL) and C.navigation_obstacle(C.BlockType.ANVIL),"new original anvil has actual functional one-cell geometry")
 check(C.build_materials(C.BlockType.ANVIL) == [2,2,215],"authored station cost is paid stone and processed iron")
 check(C.craft_recipe_keys(C.BlockType.ANVIL) == ["anvil.sword","anvil.shield","anvil.helmet","anvil.cog"],"new station has four named recipes")
 for index in range(4):
  var key:String = ["sword","shield","helmet","cog"][index]
  var recipe := E.recipe("anvil."+key)
  check(recipe.version == 2 and recipe.inputs == [{"resource":"iron_ingot","quantity":2 if index < 2 else 1}] and recipe.outputs == [{"resource":key,"quantity":1}] and recipe.work_units == (6 if index == 3 else 10),"static recipe proportions are distinct from runtime seconds "+key)
 for index in range(3):
  var key:String = ["shield","helmet","cog"][index]
  var id:int = 219+index
  check(E.material_for_key(key) == id and E.stack_group_for_material(id) == 16+index,"new item has independent identity and stack group "+key)
  var mesh := C.resource_mesh(id as C.BlockType) as ArrayMesh
  var shape := C.resource_shape(id as C.BlockType) as BoxShape3D
  check(mesh != null and mesh == C.resource_mesh(id as C.BlockType) and mesh.get_aabb().size.x <= shape.size.x+0.001 and mesh.get_aabb().size.y <= shape.size.y+0.001 and mesh.get_aabb().size.z <= shape.size.z+0.001,"authored stored model is cached and fits collider "+key)
 for id:int in [219,220,221]:check(outward_normals(C.resource_mesh(id as C.BlockType) as ArrayMesh),"all new original product models have outward lighting normals "+str(id))
 check(Equipment.items_for("knight.complete") == [{"slot":"weapon","item":"sword"},{"slot":"off_hand","item":"shield"},{"slot":"head","item":"helmet"}],"complete knight requires every real item")
 check(Equipment.key_for_role(1) == "knight.sword" and Equipment.items_for("knight.sword") == [{"slot":"weapon","item":"sword"}],"historical default knight remains the exact one-sword migration")
 check(Equipment.health_bonus_for({"items":Equipment.items_for("knight.complete")}) == 0,"no unmeasured item armor or HP is invented")
 check(C.craft_inputs(C.BlockType.FORGE) == [3,6] and C.craft_seconds(C.BlockType.FORGE) == 2.0,"historical forge recipe remains compatible")
 check(E.bundle("anvil.knight_kit").recipes == [{"recipe_key":"anvil.sword","batches":1},{"recipe_key":"anvil.shield","batches":1},{"recipe_key":"anvil.helmet","batches":1}],"kit is three ordinary production jobs")
 check(Reference.build().records.size() == 92,"export includes original station, products and complete paid equipment variant")
 print("%s: normal anvil catalog (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
