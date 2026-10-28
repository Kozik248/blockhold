extends SceneTree
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
var checks:int=0
var failures:int=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize()->void:call_deferred("run")
func run()->void:
 var path:String="res://scripts/system/map_definition.gd"
 check(ResourceLoader.exists(path),"explicit custom map metadata service exists")
 if not ResourceLoader.exists(path):finish();return
 var service:Script=load(path)
 var raw:=PackedByteArray();raw.resize(Grid.VOLUME)
 for x in range(48,57):
  for z in range(48,57):raw[Grid.index_of(Vector3i(x,20,z))]=2
 var definition:Dictionary={"title":"Wyspa próbna","crystal":[52,20,52],"spawns":[[51,20,52],[53,20,52],[52,20,51],[52,20,53]],"trees":[[49,20,49]],"fiber_plants":[[55,20,49]],"anchors":[[52,20,52]],"enemy_spawn":[55,20,55]}
 check(service.inspect(raw,definition).valid,"supported exact metadata is accepted")
 for field:String in definition:
  var bad:Dictionary=definition.duplicate(true);bad.erase(field)
  check(not service.inspect(raw,bad).valid,"every metadata field is required")
 for pair:Array in [["workers",[]],["inventory",{}],["script","evil"],["title",""],["title","   "],["title","a".repeat(65)],["title",true],["crystal",[128,20,52]],["crystal",[-1,20,52]],["crystal",[52,64,52]],["crystal",[52.5,20,52]],["crystal",[true,20,52]],["crystal",[52,20]],["crystal","52,20,52"],["spawns",[[51,20,52]]],["spawns",[[51,20,52],[51,20,52],[52,20,51],[52,20,53]]],["trees",[[49,20,49],[49,20,49]]],["trees",[[52,20,52]]],["fiber_plants",[[49,20,49]]],["enemy_spawn",[51,20,52]],["enemy_spawn",[40,20,40]],["anchors",[]],["anchors",[[0,0,0]]]]:
  var bad:Dictionary=definition.duplicate(true);bad[pair[0]]=pair[1]
  check(not service.inspect(raw,bad).valid,"invalid authority/type/bounds/occupancy metadata is rejected")
 for obstruction:Vector3i in [Vector3i(51,22,52),Vector3i(49,23,49),Vector3i(55,21,49)]:
  var bad:PackedByteArray=raw.duplicate();bad[Grid.index_of(obstruction)]=2
  check(not service.inspect(bad,definition).valid,"authored markers require physical headroom")
 check(not service.inspect(PackedByteArray([2]),definition).valid,"wrong-size terrain is rejected")
 var bad:PackedByteArray=raw.duplicate();bad[0]=10
 check(not service.inspect(bad,definition).valid,"station bytes cannot enter custom terrain")
 for coordinate:Array in [[4294967348,20,52],[52,4294967316,52],[52,20,4294967348],[1.0e100,20,52]]:
  var overflow:Dictionary=definition.duplicate(true);overflow.crystal=coordinate
  check(not service.inspect(raw,overflow).valid,"wide numeric coordinates cannot wrap into valid Vector3i cells")
 var excessive:Dictionary=definition.duplicate(true);excessive.anchors=[]
 for i in range(4097):excessive.anchors.append([52,20,52])
 check(not service.inspect(raw,excessive).valid,"authored collection count is bounded before instantiation")
 var first:PackedByteArray=raw.duplicate();var metadata:Dictionary=definition.duplicate(true)
 service.inspect(raw,definition)
 check(raw==first and definition==metadata,"validation leaves exact caller terrain and metadata untouched")
 finish()
func finish()->void:
 print("%s: map definition metadata (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
