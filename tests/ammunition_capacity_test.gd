extends SceneTree
const Data = preload("res://tests/archer_fixture.gd")
const Equipment = preload("res://scripts/economy/equipment_catalog.gd")
const Loadout = preload("res://scripts/economy/equipment_loadout.gd")
const KEY := "archer.fixture_four_rounds"
var checks := 0
var failures := 0
func check(ok:bool,message:String) -> void:
 checks += 1
 if not ok:failures += 1;printerr("FAIL: "+message)
static func catalog() -> Dictionary:
 var value := Data.catalog()
 value.version = 6
 var row:Dictionary = value.equipment.filter(func(entry:Dictionary):return entry.key == Data.KEY)[0].duplicate(true)
 row.key = KEY
 row.name = "Testowy komplet czterech strzał"
 for slot:String in ["ammunition_2","ammunition_3","ammunition_4"]:row.items.append({"slot":slot,"item":"fixture_arrow"})
 value.equipment.append(row)
 return value
func _initialize() -> void:
 check(Data.install(),"legacy paid single-round v5 fixture remains valid")
 var value := catalog()
 check(Equipment.valid(value),"explicit v6 can require four separately paid physical rounds")
 var old := value.duplicate(true)
 old.version = 5
 check(not Equipment.valid(old),"v5 never silently gains additional magazine slots")
 var installed := Equipment.load_data(value)
 check(installed,"complete four-round definition installs atomically")
 if installed:
  var items:Array = []
  var id := 101
  for item:Dictionary in Equipment.items_for(KEY):
   items.append({"slot":item.slot,"item":item.item,"resource_id":id})
   id += 1
  var manifest := Loadout.create(KEY,items)
  check(Loadout.valid(manifest,true) and Loadout.valid_owned(manifest),"rack requires two durable originals and all four individual ammunition IDs")
  check(Loadout.ammunition_count(manifest) == 4 and Loadout.next_ammunition(manifest).resource_id == 103,"all four IDs count and canonical primary slot launches first")
  var reversed := manifest.duplicate(true)
  reversed.items.reverse()
  check(Loadout.next_ammunition(reversed).resource_id == 103,"saved item ordering cannot change the selected round")
  var before := manifest.duplicate(true)
  var selected := Loadout.next_ammunition(manifest)
  selected.resource_id = 999
  check(manifest == before,"read-only selection returns a detached value and never edits ownership")
  for remaining in range(3,-1,-1):
   manifest.items.pop_back()
   check(not Loadout.valid(manifest,true) and Loadout.valid_owned(manifest),"owned equipment remains valid with spent rounds and intact durable items "+str(remaining))
   check(Loadout.ammunition_count(manifest) == remaining,"visible capacity matches every separately removed physical round")
  manifest.items.pop_back()
  check(not Loadout.valid_owned(manifest),"missing durable head gear still rejects after magazine empties")
  var bad := value.duplicate(true)
  bad.item_health.fixture_arrow = 1
  check(not Equipment.valid(bad),"every ammunition slot must remain free of durable HP bonuses")
  bad = value.duplicate(true)
  bad.equipment.back().items.back().slot = "ammunition_5"
  check(not Equipment.valid(bad),"unsupported extra magazine slot fails closed")
 print("%s: paid ammunition capacity (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
