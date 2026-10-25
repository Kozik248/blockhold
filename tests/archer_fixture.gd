extends RefCounted
const Economy = preload("res://scripts/economy/economy_catalog.gd")
const Equipment = preload("res://scripts/economy/equipment_catalog.gd")
const Halberdier = preload("res://tests/halberdier_fixture.gd")
const KEY := "archer.fixture_single_round"
## Authored test data; none of these values claim Castle Story runtime parity.
static func profile() -> Dictionary:
	return {"version":1,"speed":8.0,"gravity_y":0.0,"min_range":0.0,"max_range":8.0,"cooldown":0.5,"damage":7.5,"damage_kind":1,"allow_ally_pass":false,"lifetime":4.0}
static func catalog() -> Dictionary:
	var value := Halberdier.catalog()
	value.version = 5
	value.equipment.append({"key":KEY,"name":"Łucznik testowy","role":"archer","legacy_role":2,"items":[{"slot":"weapon","item":"fixture_bow"},{"slot":"head","item":"fixture_helmet"},{"slot":"ammunition","item":"fixture_arrow"}],"projectile":profile()})
	return value
static func install() -> bool:
	if not Halberdier.install(): return false
	var economy: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Economy.SOURCE))
	for index in range(5):
		economy.resources.append({"key":["fixture_shield","fixture_helmet","fixture_polearm","fixture_bow","fixture_arrow"][index],"legacy_id":32+index,"name":["Tarcza testowa","Hełm testowy","Halabarda testowa","Łuk testowy","Strzała testowa"][index],"aliases":[32+index],"stack_group":economy.resources.size(),"kind":"equipment","collider_size":[0.15,0.15,0.3] if index == 4 else [0.3,0.3,0.3]})
	return Economy.load_data(economy) and Equipment.load_data(catalog())
