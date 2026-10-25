extends RefCounted
const E = preload("res://scripts/economy/economy_catalog.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const STATION: C.BlockType = 231 as C.BlockType
const SCENE := "res://scenes/fixtures/heat_furnace.tscn"
static func data() -> Dictionary:
 var result: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE))
 for index in range(3):
  result.resources.append({"key":["test_fuel","test_iron","test_glass"][index],"name":["paliwo testowe","żelazo testowe","szkło testowe"][index],"legacy_id":32+index,"aliases":[32+index],"stack_group":result.resources.size(),"kind":"raw" if index == 0 else "processed","collider_size":[0.25,0.2,0.25]})
 for index in range(2):
  var fuel := 2 if index == 0 else 5
  result.recipes.append({"key":"test.heat_iron" if index == 0 else "test.heat_glass","version":3,"station_block":STATION,"station_scene":SCENE,"inputs":[{"resource":"ore" if index == 0 else "stone","quantity":10},{"resource":"test_fuel","quantity":fuel}],"outputs":[{"resource":"test_iron" if index == 0 else "test_glass","quantity":1}],"processing":{"kind":"heat","fuel_resource":"test_fuel","units":fuel,"seconds_per_unit":0.6}})
 return result
static func install() -> bool:
 return E.load_data(data()) and C.register_scene(load(SCENE))
