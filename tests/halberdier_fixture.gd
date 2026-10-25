extends RefCounted
const Economy = preload("res://scripts/economy/economy_catalog.gd")
const Equipment = preload("res://scripts/economy/equipment_catalog.gd")
const Kit = preload("res://tests/equipment_loadout_fixture.gd")
const KEY := "halberdier.fixture"
static func catalog() -> Dictionary:
	var data := Kit.catalog()
	data.version = 4
	data.item_health = {"fixture_helmet":25}
	data.equipment.append({"key":KEY,"name":"Halabardnik testowy","role":"halberdier","legacy_role":3,"items":[{"slot":"weapon","item":"fixture_polearm"},{"slot":"head","item":"fixture_helmet"}]})
	return data
static func install() -> bool:
	var economy: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Economy.SOURCE))
	for index in range(3):
		economy.resources.append({"key":["fixture_shield","fixture_helmet","fixture_polearm"][index],"legacy_id":32+index,"name":["Tarcza testowa","Hełm testowy","Halabarda testowa"][index],"aliases":[32+index],"stack_group":economy.resources.size(),"kind":"equipment","collider_size":[0.3,0.3,0.3]})
	return Economy.load_data(economy) and Equipment.load_data(catalog())
