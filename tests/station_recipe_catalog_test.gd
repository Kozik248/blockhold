extends SceneTree
const E = preload("res://scripts/economy/economy_catalog.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Fixture = preload("res://tests/station_recipe_fixture.gd")
const STATION = 46 as C.BlockType
const PATH = "res://scenes/fixtures/test_loom.tscn"
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _run() -> void:
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE))
	var data := Fixture.data()
	# Synthetic timing remains independent of the reference's unmeasured seconds.
	_check(E.valid(data) and E.load_data(data), "two distinct recipes share one physical station")
	var choices := E.recipes_for_station(46,PATH)
	_check(choices.size() == 2 and choices[0].key == "test.loom" and choices[1].key == "test.fabric", "ordered recipe choices preserve the existing default")
	_check(E.recipe_for_station(46,PATH).key == "test.loom", "legacy single lookup remains deterministic")
	_check(E.recipes_for_station(46,"res://scenes/blocks/forge.tscn").is_empty(), "scene identity is part of station lookup")
	choices[0].inputs[0].quantity = 16
	choices.clear()
	_check(E.recipe("test.loom").inputs[0].quantity == 3 and E.recipes_for_station(46,PATH).size() == 2, "choice snapshots cannot change the catalog")
	var bad := data.duplicate(true)
	bad.recipes[-1].station_scene = "res://scenes/blocks/forge.tscn"
	_check(not E.valid(bad) and not E.load_data(bad), "a shared byte ID cannot name conflicting physical prefabs")
	bad = data.duplicate(true)
	bad.recipes[-1].key = "test.loom"
	_check(not E.valid(bad), "recipe keys remain unique across a station")
	_check(E.recipe("test.fabric").outputs[0].resource == "test_fabric", "failed reload preserves both live choices")
	_check(C.reload_defaults() and C.register_scene(load(PATH)), "station prefab registers both catalog recipes")
	_check(C.craft_recipe_keys(STATION) == ["test.loom","test.fabric"], "prefab exposes stable recipe keys")
	_check(C.craft_inputs(STATION) == [32,32,32,6] and C.craft_output_material(STATION) == 33 and C.craft_seconds(STATION) == 0.5, "existing callers retain all default recipe fields")
	_check(C.craft_inputs(STATION,"test.fabric") == [32,32,32,32,32,32,32,32,32,32], "chosen recipe expands exactly ten actual ingredient units")
	_check(C.craft_output_material(STATION,"test.fabric") == 34 and C.craft_output_count(STATION,"test.fabric") == 1 and C.craft_seconds(STATION,"test.fabric") == 0.75, "chosen output/count/time come from the same recipe")
	_check(C.craft_text(STATION,"test.fabric").contains("10") and C.craft_text(STATION,"test.fabric").contains("testowa tkanina"), "display text follows the explicit product")
	for key: String in ["unknown", "forge.sword"]:
		_check(C.craft_inputs(STATION,key).is_empty() and C.craft_output_material(STATION,key) == C.BlockType.AIR and C.craft_output_count(STATION,key) == 0 and C.craft_seconds(STATION,key) == 0.0 and C.craft_text(STATION,key) == "Brak receptury", "unknown or foreign keys never produce the default: " + key)
	var definition := C.definition(STATION)
	definition.craft_recipes[1].inputs[0].quantity = 1
	_check(C.craft_inputs(STATION,"test.fabric").size() == 10, "prefab definition snapshots cannot mutate live recipe choices")
	_check(C.craft_recipe_keys(C.BlockType.FORGE) == ["forge.sword"] and C.craft_inputs(C.BlockType.FORGE,"forge.sword") == [3,6], "core explicit and legacy recipe interfaces agree")
	_check(E.load_data(base) and C.reload_defaults(), "fixture restores the five-resource production catalog")
	print("%s: station recipe catalog (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
