extends SceneTree
const E = preload("res://scripts/economy/economy_catalog.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
 checks += 1
 if not ok:
  failures += 1
  printerr("FAIL: "+label)
func run() -> void:
 check(E.valid(JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE))),"shipped economy validates with workbench bundle")
 check(C.BlockType.CUSTOM == 15 and C.BlockType.LOOM == 200 and C.BlockType.WORKBENCH == 201,"legacy and new station identities remain disjoint")
 var ingredients := [[6,209],[6],[210]]
 for index in range(3):
  var key: String = ["bow","quiver","cap"][index]
  var id := 211+index
  check(E.material_for_key(key) == id and E.stack_group_for_material(id) == 8+index,"new item owns separate semantic identity "+key)
  var recipe := E.recipe("workbench."+key)
  check(recipe.version == 2 and recipe.work_units == 10 and not recipe.has("work_seconds"),"static work10 never promoted to runtime seconds")
  check(E.legacy_inputs(recipe) == ingredients[index] and recipe.outputs[0].quantity == 1 and recipe.outputs[0].resource == key,"exact static input/output mapping "+key)
  var mesh := C.resource_mesh(id as C.BlockType)
  var bounds := mesh.get_aabb()
  var shape := C.resource_shape(id as C.BlockType) as BoxShape3D
  check(mesh is ArrayMesh and bounds.size.length() > 0 and mesh == C.resource_mesh(id as C.BlockType),"original item geometry is cached and shared")
  check(bounds.size.x <= shape.size.x+0.001 and bounds.size.y <= shape.size.y+0.001 and bounds.size.z <= shape.size.z+0.001,"authored visual fits physical shape "+key)
 var bundle := E.bundle("workbench.archer_kit")
 check(bundle.recipes.size() == 3 and bundle.recipes.all(func(x: Dictionary): return x.batches == 1),"kit describes three separate jobs, no synthetic inventory item")
 check(C.craft_recipe_keys(C.BlockType.WORKBENCH) == ["workbench.bow","workbench.quiver","workbench.cap","workbench.poleaxe","workbench.kettle_hat"],"actual station offers all three products")
 check(E.bundles_for_station(201,"res://scenes/blocks/workbench.tscn").size() == 2,"named bundle belongs only to new station")
 check(E.material_for_key("arrow") == 0 and E.material_for_key("archer_kit") == 0,"quiver neither creates ammunition nor synthetic kit")
 check(C.build_materials(C.BlockType.WORKBENCH) == [6,6],"authored station costs exactly two physical planks")
 print("%s: normal workbench catalog (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
