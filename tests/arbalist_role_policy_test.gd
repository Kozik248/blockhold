extends SceneTree
const Data=preload("res://tests/arbalist_fixture.gd")
const Archer=preload("res://tests/archer_fixture.gd")
const E=preload("res://scripts/economy/equipment_catalog.gd")
var checks:int=0
var failures:int=0
func check(ok:bool,text:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+text)
func _initialize()->void:
 check(E.key_for_role(WorkerRole.ARBALIST).is_empty(),"default catalog grants no Arbalist product or authored projectile statistics")
 check(Data.install(),"explicit opt-in Arbalist catalog requires real equipment and a projectile profile")
 for id:int in range(-2,10):
  check(WorkerRole.is_ranged(id)==(id in [2,4]),"only Archer and Arbalist share ranged execution %d"%id)
  check(WorkerRole.is_equippable(id)==(id in [1,2,3,4]),"unimplemented future classes stay excluded %d"%id)
 check(WorkerRole.semantic_key(4)=="arbalist" and WorkerRole.semantic_key(2)=="archer","stable semantic identities do not collapse to common ranged category")
 for index:int in range(7):
  var bad:Dictionary=Data.catalog()
  match index:
   0:bad.equipment[3].erase("projectile")
   1:bad.equipment[3].role="archer"
   2:bad.equipment[3].legacy_role=5
   3:bad.equipment[3].items[2].slot="off_hand"
   4:bad.item_health.fixture_bolt=1
   5:bad.version=4
   6:bad.equipment[0].projectile=Data.profile()
  check(not E.load_data(bad) and E.definition(Data.KEY).legacy_role==4,"malformed optional ranged catalog rejects atomically %d"%index)
 var mixed:Dictionary=Archer.catalog();mixed.equipment.append(Data.catalog().equipment[3])
 check(E.valid(mixed) and E.load_data(mixed),"two different ranged classes can coexist with independent named kits")
 check(E.key_for_role(2)==Archer.KEY and E.key_for_role(4)==Data.KEY,"role-to-loadout mapping preserves both class identities")
 check(E.projectile_profile(Archer.KEY)==E.projectile_profile(Data.KEY),"engineering fixtures explicitly reuse existing authored values, no invented reference statistics")
 print("%s: Arbalist role policy (%d checks,%d failures)."%["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
