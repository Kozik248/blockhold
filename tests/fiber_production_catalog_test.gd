extends SceneTree
const Economy = preload("res://scripts/economy/economy_catalog.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
var checks := 0
var failures := 0
func check(ok: bool, message: String) -> void:
 checks += 1
 if not ok:
  failures += 1
  printerr("FAIL: "+message)
func _initialize() -> void: call_deferred("run")
func run() -> void:
 var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Economy.SOURCE))
 check(Economy.valid(data),"shipped economy validates")
 for index in range(3):
  var key: String = ["plant_fiber","rope","fabric"][index]
  check(Economy.material_for_key(key) == 208+index,"persistent added resource ID "+key)
  check(Economy.stack_group_for_material(208+index) == 5+index,"contiguous physical stack group "+key)
 for material: int in [208,209,210]:
  var mesh := Catalog.resource_mesh(material as Catalog.BlockType)
  var bounds := mesh.get_aabb()
  var shape := Catalog.resource_shape(material as Catalog.BlockType) as BoxShape3D
  check(mesh is ArrayMesh and mesh.get_surface_count() > 0 and bounds.size.length() > 0,"new resource uses original cached native geometry")
  check(bounds.size.x <= shape.size.x+0.001 and bounds.size.y <= shape.size.y+0.001 and bounds.size.z <= shape.size.z+0.001,"visual fits authored physical resource bounds")
  check(Catalog.resource_mesh(material as Catalog.BlockType) == mesh,"resource mesh shared by debris, transport and stockpile")
 check(Economy.material_for_key("sword") == 7 and Economy.material_for_key("wood_plank") == 6,"legacy resource IDs remain fixed")
 for pair: Array in [["loom.fabric","fabric"],["loom.rope","rope"]]:
  var recipe := Economy.recipe(pair[0])
  check(not recipe.is_empty(),"normal shipped Loom recipe "+pair[0])
  if recipe.is_empty(): continue
  check(recipe.version == 2 and recipe.work_units == 10 and not recipe.has("work_seconds"),"verified ten work units never converted to reference seconds")
  check(recipe.inputs.size() == 1 and recipe.inputs[0].resource == "plant_fiber" and recipe.inputs[0].quantity == 10,"ten physical fiber inputs")
  check(recipe.outputs.size() == 1 and recipe.outputs[0].resource == pair[1] and recipe.outputs[0].quantity == 1,"one physical product")
  check(recipe.station_block == Catalog.BlockType.LOOM and recipe.station_scene == "res://scenes/blocks/loom.tscn","both recipes belong to real Loom station")
 check(not Catalog.definition(Catalog.BlockType.LOOM).is_empty(),"Loom is registered as actual buildable content")
 check(Catalog.craft_recipe_keys(Catalog.BlockType.LOOM) == ["loom.fabric","loom.rope"],"normal station exposes both real recipes in source menu order")
 check(Catalog.craft_work_units(Catalog.BlockType.LOOM,"loom.fabric") == 10 and Catalog.craft_work_units(Catalog.BlockType.LOOM,"loom.rope") == 10,"actual station executes work-unit recipes")
 check(FileAccess.file_exists("res://scenes/blocks/loom.tscn"),"shipped Loom scene exists")
 check(FileAccess.file_exists("res://scenes/fiber_plant.tscn"),"original fiber plant scene exists")
 if FileAccess.file_exists("res://scenes/fiber_plant.tscn"):
  var plant: Node3D = load("res://scenes/fiber_plant.tscn").instantiate()
  check(plant is TreeEntity,"harvestable follows existing native forestry protocol")
  check(plant.has_method("harvest_count") and plant.call("harvest_count") == 2,"installed static plant quantity is two physical drops")
  check(plant.has_method("harvest_material") and plant.call("harvest_material") == 208,"plant drop uses actual fiber resource")
  plant.free()
 print("%s: normal fiber production catalog (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
