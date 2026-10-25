extends RefCounted
const Economy = preload("res://scripts/economy/economy_catalog.gd")
const Equipment = preload("res://scripts/economy/equipment_catalog.gd")
const KEY := "knight.fixture_three"
static func install() -> bool:
	var economy: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Economy.SOURCE))
	for index in range(2):
		economy.resources.append({"key":["fixture_shield","fixture_helmet"][index],"legacy_id":32+index,"name":["Tarcza testowa","Hełm testowy"][index],"aliases":[32+index],"stack_group":economy.resources.size(),"kind":"equipment","collider_size":[0.3,0.3,0.3]})
	return Economy.load_data(economy) and Equipment.load_data(catalog())
static func catalog() -> Dictionary:
	return {"version":2,"equipment":[
		{"key":Equipment.KNIGHT_KEY,"name":"Rycerz z mieczem","role":"knight","legacy_role":1,"items":[{"slot":"weapon","item":"sword"}]},
		{"key":KEY,"name":"Zestaw testowy trzech przedmiotów","role":"knight","legacy_role":1,"items":[{"slot":"weapon","item":"sword"},{"slot":"off_hand","item":"fixture_shield"},{"slot":"head","item":"fixture_helmet"}]}]}
