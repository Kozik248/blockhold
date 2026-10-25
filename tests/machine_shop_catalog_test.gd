extends SceneTree
const E = preload("res://scripts/economy/economy_catalog.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Equipment = preload("res://scripts/economy/equipment_catalog.gd")
const Reference = preload("res://scripts/system/reference_catalog.gd")
var checks := 0
var failures := 0
func _initialize() -> void:call_deferred("run")
func check(ok:bool,message:String) -> void:
 checks += 1
 if not ok:failures += 1;printerr("FAIL: "+message)
func run() -> void:
 C.reload_defaults()
 check(C.is_buildable(204 as C.BlockType) and C.is_functional(204 as C.BlockType) and C.navigation_obstacle(204 as C.BlockType) and C.dimensions(204 as C.BlockType) == Vector3i.ONE,"original machine shop is a real one-cell functional station")
 check(C.build_materials(204 as C.BlockType) == [6,6,215,215],"authored station receipt requires two planks and two processed iron")
 check(C.craft_recipe_keys(204 as C.BlockType) == ["machine_shop.crossbow","machine_shop.crossbow_pouch","machine_shop.crossbow_kepi"],"all three static kit components have named production orders")
 var inputs:Array = [[{"resource":"cog","quantity":2},{"resource":"rope","quantity":1},{"resource":"iron_ingot","quantity":1}],[{"resource":"iron_ingot","quantity":1}],[{"resource":"fabric","quantity":1}]]
 for i in range(3):
  var key:String = ["crossbow","crossbow_pouch","crossbow_kepi"][i]
  var id:int = 222+i
  check(E.material_for_key(key) == id and E.stack_group_for_material(id) == 19+i,"separate persistent product and inventory group "+key)
  var recipe := E.recipe("machine_shop."+key)
  check(recipe.get("inputs") == inputs[i] and recipe.get("outputs") == [{"resource":key,"quantity":1}] and recipe.get("work_units") == 10,"verified static proportions/work10 do not infer seconds "+key)
  var mesh := C.resource_mesh(id as C.BlockType) as ArrayMesh
  var shape := C.resource_shape(id as C.BlockType) as BoxShape3D
  check(mesh != null and shape != null and mesh.get_surface_count() > 0 and mesh == C.resource_mesh(id as C.BlockType) and mesh.get_aabb().size.x <= shape.size.x+0.001 and mesh.get_aabb().size.y <= shape.size.y+0.001 and mesh.get_aabb().size.z <= shape.size.z+0.001,"cached original stored product fits its real collider "+key)
  check(mesh != null and mesh.get_surface_count() > 0 and outward_normals(mesh),"original model has outward normals "+key)
 check(E.bundle("machine_shop.arbalist_kit").get("recipes") == [{"recipe_key":"machine_shop.crossbow","batches":1},{"recipe_key":"machine_shop.crossbow_pouch","batches":1},{"recipe_key":"machine_shop.crossbow_kepi","batches":1}],"kit is three normal separately paid jobs")
 check(Equipment.key_for_role(2).is_empty() and Equipment.key_for_role(4).is_empty() and E.material_for_key("arrow") == 0,"products grant neither an unpaid class nor unmeasured ammunition")
 check(C.craft_inputs(14 as C.BlockType) == [3,6] and Equipment.key_for_role(1) == "knight.sword","legacy forge and knight migrations stay intact")
 check(Reference.build().records.size() == 92,"all new actual station and product data are exported")
 print("%s: normal machine shop catalog (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)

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
