extends SceneTree
const E = preload("res://scripts/economy/economy_catalog.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
static func extended() -> Dictionary:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE))
	data.resources.append({"key":"test_fiber","name":"testowe włókno","legacy_id":32,"aliases":[32],"stack_group":data.resources.size(),"kind":"raw","collider_size":[0.3,0.2,0.3]})
	data.resources.append({"key":"test_rope","name":"testowa lina","legacy_id":33,"aliases":[33],"stack_group":data.resources.size(),"kind":"processed","collider_size":[0.3,0.2,0.3]})
	data.recipes.append({"key":"test.loom","version":1,"station_block":46,"station_scene":"res://scenes/fixtures/test_loom.tscn","inputs":[{"resource":"test_fiber","quantity":3},{"resource":"wood_plank","quantity":1}],"outputs":[{"resource":"test_rope","quantity":2}],"work_seconds":0.5})
	return data
func _run() -> void:
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE))
	var data := extended()
	_check(E.valid(data),"named resource extensions coexist with the five stable core materials")
	var installed := E.load_data(data)
	_check(installed,"valid extension installs new logical definitions atomically")
	if not installed:
		print("FAIL: economy extensions (%d checks, %d failures)." % [checks,failures])
		quit(1)
		return
	_check(E.material_for_key("test_fiber") == 32 and E.material_for_key("test_rope") == 33,"new semantic keys map to distinct persistent material IDs")
	_check(E.stack_group_for_material(32) == base.resources.size() and E.key_for_group(base.resources.size()+1) == "test_rope","extended stack groups never reuse core inventory groups")
	_check(E.legacy_inputs(E.recipe("test.loom")) == [32,32,32,6],"generic recipe resolves actual quantities through named resources")
	_check(E.resource("test_fiber").collider_size == Vector3(0.3,0.2,0.3),"new physical shape comes from its resource definition")
	_check(E.valid_material_key(33,"test_rope") and not E.valid_material_key(33,"wood_plank"),"extended save key cannot be mistaken for another material")
	var reordered := data.duplicate(true)
	reordered.resources.reverse()
	_check(E.load_data(reordered) and E.key_for_group(0) == "stone" and E.key_for_group(base.resources.size()) == "test_fiber","resource file ordering does not change stable groups")
	for mutation: Array in [["legacy_id",8],["stack_group",2],["stack_group",base.resources.size()+4],["aliases",[2]],["kind","unknown"],["key",""]]:
		var bad := data.duplicate(true)
		bad.resources[base.resources.size()][mutation[0]] = mutation[1]
		_check(not E.valid(bad) and not E.load_data(bad),"invalid extension rejects without replacing live definitions: %s" % str(mutation))
	_check(E.key_for_group(base.resources.size()+1) == "test_rope","failed reload preserves full previous extension")
	var missing := data.duplicate(true)
	missing.resources.remove_at(0)
	_check(not E.valid(missing),"extension never removes required core material bindings")
	_check(E.load_data(base) and E.material_for_key("test_fiber") == 0,"return to core catalogue removes obsolete extension mappings")
	print("%s: economy extensions (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
