extends RefCounted
## Authored opt-in engineering data; no Castle Story HP/damage/cost claim.
const Archer=preload("res://tests/archer_fixture.gd")
const Economy=preload("res://scripts/economy/economy_catalog.gd")
const Equipment=preload("res://scripts/economy/equipment_catalog.gd")
const KEY="arbalist.fixture_single_round"
static func profile()->Dictionary:return Archer.profile()
static func catalog()->Dictionary:
 var data:Dictionary=Archer.catalog()
 data.equipment[3].key=KEY;data.equipment[3].name="Kusznik testowy";data.equipment[3].role="arbalist";data.equipment[3].legacy_role=4
 data.equipment[3].items[0].item="fixture_crossbow";data.equipment[3].items[2].item="fixture_bolt"
 return data
static func install()->bool:
 if not Archer.install():return false
 var economy:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Economy.SOURCE))
 var keys:Array[String]=["fixture_shield","fixture_helmet","fixture_polearm","fixture_bow","fixture_arrow","fixture_crossbow","fixture_bolt"]
 for index:int in range(keys.size()):
  economy.resources.append({"key":keys[index],"legacy_id":32+index,"name":keys[index],"aliases":[32+index],"stack_group":economy.resources.size(),"kind":"equipment","collider_size":[0.15,0.15,0.3] if index in [4,6] else [0.3,0.3,0.3]})
 return Economy.load_data(economy) and Equipment.load_data(catalog())
