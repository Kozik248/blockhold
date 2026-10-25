extends SceneTree
const C = preload("res://scripts/economy/block_catalog.gd")
const E = preload("res://scripts/economy/economy_catalog.gd")
const Catalog = preload("res://scripts/system/reference_catalog.gd")
var checks := 0
var failures := 0
func _initialize() -> void:call_deferred("run")
func check(ok:bool,message:String) -> void:
 checks += 1
 if not ok:failures += 1;printerr("FAIL: "+message)
func run() -> void:
 check(E.valid(JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE))),"normal heat economy is valid")
 check(C.BlockType.CUSTOM == 15 and C.BlockType.LOOM == 200 and C.BlockType.WORKBENCH == 201 and C.BlockType.FURNACE == 202,"no historical workstation is renumbered")
 check(C.build_materials(C.BlockType.FURNACE) == [2,2,2,2] and C.dimensions(C.BlockType.FURNACE) == Vector3i.ONE and C.is_functional(C.BlockType.FURNACE) and C.navigation_obstacle(C.BlockType.FURNACE),"original physical furnace costs four stones and blocks navigation")
 check(C.craft_recipe_keys(C.BlockType.FURNACE) == ["furnace.iron_ingot","furnace.glass_ingot"],"normal furnace offers both heat recipes")
 for index in range(2):
  var key: String = ["iron_ingot","glass_ingot"][index]
  var units: int = [2,5][index]
  var recipe := E.recipe("furnace."+key)
  check(recipe.version == 3 and not recipe.has("work_units") and not recipe.has("work_seconds") and recipe.processing.units == units,"heat quantity stays distinct from manual work "+key)
  check(recipe.inputs[0].resource == ["ore","stone"][index] and recipe.inputs[0].quantity == 10 and recipe.inputs[1].resource == "fuel_crystal" and recipe.inputs[1].quantity == units and recipe.outputs[0].resource == key and recipe.outputs[0].quantity == 1,"explicit ore/stone bridges preserve static ten-to-one quantities "+key)
  check(C.craft_heat_fuel(C.BlockType.FURNACE,"furnace."+key) == C.BlockType.FUEL_CRYSTAL and C.craft_heat_profile(C.BlockType.FURNACE,"furnace."+key).seconds_per_unit == 2.0 and C.craft_work_units(C.BlockType.FURNACE,"furnace."+key) == 0,"authored two-second heat profile never becomes hammer work "+key)
 for index in range(3):
  var id := 214+index
  check(E.material_for_key(["fuel_crystal","iron_ingot","glass_ingot"][index]) == id and E.stack_group_for_material(id) == 11+index,"physical resource has independent identity and stack group")
  var mesh := C.resource_mesh(id as C.BlockType)
  var shape := C.resource_shape(id as C.BlockType) as BoxShape3D
  check(mesh is ArrayMesh and mesh == C.resource_mesh(id as C.BlockType) and mesh.get_aabb().size.x <= shape.size.x+0.001 and mesh.get_aabb().size.y <= shape.size.y+0.001 and mesh.get_aabb().size.z <= shape.size.z+0.001,"original cached resource visual fits physical collider")
 var catalog := Catalog.build()
 check(Catalog.validate(catalog) and catalog.records.size() == 92,"prototype export covers furnace and all physical products")
 var heat_records: Array = catalog.records.filter(func(row:Dictionary):return row.id.begins_with("BH-RECIPE-202"))
 check(heat_records.size() == 2 and heat_records.all(func(row:Dictionary):return row.blockhold.values.processing.duration_origin == "authored_prototype" and row.blockhold.values.processing.requires_operator and row.reference.measurements.seconds.value == null),"export names prototype cadence and operator requirement without fabricating reference timing")
 check(E.recipe("carpentry.planks").outputs[0].quantity == 2 and E.recipe("forge.sword").inputs[0].quantity == 1,"old prototype recipes retain exact economics")
 print("%s: normal furnace catalog (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
