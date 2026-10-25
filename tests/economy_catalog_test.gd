extends SceneTree
const E = preload("res://scripts/economy/economy_catalog.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
var checks := 0
var failures := 0
func _initialize() -> void:
	_run()
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _run() -> void:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE))
	_check(E.valid(raw) and E.load_data(raw), "independent JSON catalog loads core, fiber and workbench resources with seven recipes")
	for pair: Array in [["stone", 2, 0], ["ore", 3, 1], ["wood_log", 5, 2], ["wood_plank", 6, 3], ["sword", 7, 4]]:
		_check(E.material_for_key(pair[0]) == pair[1] and E.key_for_material(pair[1]) == pair[0]
			and E.stack_group_for_material(pair[1]) == pair[2], "material bridge retains legacy ID/group: %s" % pair[0])
	_check(E.key_for_material(1) == "stone" and E.key_for_material(4) == "ore", "PoC dirt/gold aliases survive with canonical semantic keys")
	_check(E.key_for_material(0).is_empty() and E.key_for_material(14).is_empty(), "air and forge voxels are not inventory items")
	_check(E.resource("sword").kind == "equipment" and E.resource("wood_plank").kind == "processed", "equipment and resource definitions are independent of voxel roles")
	var resource := E.resource("stone")
	resource.legacy_id = 99
	resource.aliases.clear()
	_check(E.material_for_key("stone") == 2 and E.resource("stone").aliases.size() == 2, "resource definitions are immutable caller snapshots")
	var recipe := E.recipe("forge.sword")
	recipe.inputs[0].quantity = 99
	_check(E.legacy_inputs(E.recipe("forge.sword")) == [3, 6], "recipe snapshot cannot mutate global quantities or delivery order")
	_check(C.reload_defaults(), "prefab registry loads data-backed standard recipes")
	_check(C.definition(C.BlockType.FORGE).get("recipe_key") == "forge.sword"
		and C.definition(C.BlockType.CHOPPING_BLOCK).get("recipe_key") == "carpentry.planks", "core stations bind stable recipe keys")
	_check(C.craft_inputs(C.BlockType.FORGE) == [3, 6] and C.craft_output_count(C.BlockType.FORGE) == 1
		and C.craft_seconds(C.BlockType.FORGE) == 2.0, "forge behavior is preserved")
	_check(C.craft_inputs(C.BlockType.CHOPPING_BLOCK) == [5] and C.craft_output_count(C.BlockType.CHOPPING_BLOCK) == 2,
		"carpenter behavior is preserved")
	_check((C.resource_shape(C.BlockType.STONE) as BoxShape3D).size == Vector3.ONE * 0.4
		and (C.resource_shape(C.BlockType.WOOD_LOG) as BoxShape3D).size == Vector3(0.38, 0.24, 0.38)
		and (C.resource_shape(C.BlockType.SWORD) as BoxShape3D).size == Vector3(0.38, 0.12, 0.38), "physical shapes retain original sizes")
	for mutation: Array in [["version", 2], ["version", true], ["resources", []], ["recipes", []]]:
		var bad := raw.duplicate(true)
		bad[mutation[0]] = mutation[1]
		_check(not E.valid(bad), "malformed catalog envelope rejects %s" % str(mutation[0]))
	var bad := raw.duplicate(true)
	bad.resources[0].aliases = [1, 3]
	_check(not E.valid(bad), "overlapping/missing aliases reject")
	bad = raw.duplicate(true)
	bad.resources[0].collider_size[0] = NAN
	_check(not E.valid(bad), "nonfinite body shape rejects")
	bad = raw.duplicate(true)
	bad.resources[1].stack_group = 0
	_check(not E.valid(bad), "resource stack groups cannot accidentally merge")
	bad = raw.duplicate(true)
	bad.recipes[0].inputs[0].quantity = 1.5
	_check(not E.valid(bad), "fractional item quantities reject")
	bad = raw.duplicate(true)
	bad.recipes[1].inputs[0].resource = "unknown"
	_check(not E.valid(bad), "unknown recipe item rejects")
	bad = raw.duplicate(true)
	bad.recipes[1].outputs[0].quantity = 2
	_check(not E.valid(bad) and not E.load_data(bad), "first migration cannot silently rebalance the original recipe")
	_check(E.recipe("forge.sword").outputs[0].quantity == 1, "failed catalog reload preserves complete previous definitions")
	bad = raw.duplicate(true)
	bad.resources[4].kind = "raw"
	_check(not E.valid(bad) and not E.load_data(bad) and E.resource("sword").kind == "equipment",
		"reload cannot reclassify currently supported equipment into raw stock")
	_check(E.valid_header(E.header()) and not E.valid_header({"version": true}) and not E.valid_header({"version": 2}),
		"save catalog header uses strict supported integer version")
	_check(E.valid_material_key(4, "ore") and not E.valid_material_key(3, "stone") and not E.valid_material_key(true, "stone"),
		"saved semantic keys match actual integer material, including legacy aliases")
	print("%s: economy catalog (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
