extends RefCounted
const Extension = preload("res://tests/economy_extensions_test.gd")
static func data() -> Dictionary:
	var result := Extension.extended()
	result.resources.append({"key":"test_fabric","name":"testowa tkanina","legacy_id":34,"aliases":[34],"stack_group":result.resources.size(),"kind":"processed","collider_size":[0.3,0.2,0.3]})
	result.recipes.append({"key":"test.fabric","version":1,"station_block":46,"station_scene":"res://scenes/fixtures/test_loom.tscn","inputs":[{"resource":"test_fiber","quantity":10}],"outputs":[{"resource":"test_fabric","quantity":1}],"work_seconds":0.75})
	return result
