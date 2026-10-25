extends SceneTree
const E = preload("res://scripts/economy/economy_catalog.gd")
const Recipes = preload("res://tests/station_recipe_fixture.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
static func data() -> Dictionary:
	var result := Recipes.data()
	result.bundles = [{"key":"test.textiles","name":"Testowe tekstylia","recipes":[{"recipe_key":"test.loom","batches":1},{"recipe_key":"test.fabric","batches":1}]}]
	return result
func _run() -> void:
	var source := data()
	_check(E.valid(source), "a named bundle describes two separate recipes at one station")
	if not E.valid(source):
		print("FAIL: recipe bundle catalog (%d checks, %d failures)." % [checks,failures])
		quit(1)
		return
	_check(E.load_data(source), "bundle catalog installs atomically")
	# Lookup is dynamic so this acceptance test also runs against the old catalog.
	var api: Object = E.new()
	var choices: Array = api.call("bundles_for_station",46,"res://scenes/fixtures/test_loom.tscn")
	_check(choices.size() == 1 and choices[0].key == "test.textiles", "station lookup exposes its named bundle")
	_check(api.call("bundles_for_station",14,"res://scenes/blocks/forge.tscn").is_empty(), "foreign station has no textile bundle")
	choices[0].recipes[0].batches = 9
	_check(api.call("bundle","test.textiles").recipes[0].batches == 1, "bundle snapshots cannot mutate live definitions")
	for mutation: Array in [["key",""],["name"," "],["recipes",[]],["recipes",[{"recipe_key":"test.loom","batches":0}]],["recipes",[{"recipe_key":"test.loom","batches":true}]],["recipes",[{"recipe_key":"test.loom","batches":21}]],["recipes",[{"recipe_key":"missing","batches":1}]],["recipes",[{"recipe_key":"test.loom","batches":1},{"recipe_key":"forge.sword","batches":1}]],["recipes",[{"recipe_key":"test.loom","batches":1},{"recipe_key":"test.loom","batches":1}]]]:
		var bad := source.duplicate(true)
		bad.bundles[0][mutation[0]] = mutation[1]
		_check(not E.load_data(bad) and api.call("bundle","test.textiles").recipes[0].batches == 1, "invalid bundle reload preserves prior complete catalog: " + str(mutation))
	var bad := source.duplicate(true)
	bad.bundles[0].recipes[0].batches = 20
	_check(not E.valid(bad), "sum of component batches cannot exceed the command budget")
	bad = source.duplicate(true)
	bad.bundles.append(bad.bundles[0].duplicate(true))
	_check(not E.valid(bad), "duplicate bundle keys reject")
	bad = source.duplicate(true)
	bad.bundles[0].extra = true
	_check(not E.valid(bad), "bundle schema rejects undeclared fields")
	bad = source.duplicate(true)
	bad.extra = []
	_check(not E.valid(bad), "top-level schema still rejects unknown fields")
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE))
	_check(E.load_data(base) and api.call("bundle","test.textiles").is_empty(), "legacy three-field catalog clears optional bundles on reload")
	print("%s: recipe bundle catalog (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
