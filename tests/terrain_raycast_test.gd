extends SceneTree
const Ray=preload("res://scripts/system/terrain_raycast.gd")
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
var checks:int=0
var failures:int=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize()->void:call_deferred("run")
func hit(raw:PackedByteArray,origin:Vector3,direction:Vector3,cell:Vector3i,normal:Vector3i,distance:float)->void:
 var result:Dictionary=Ray.first_solid(raw,origin,direction)
 check(not result.is_empty(),"ray finds intended solid")
 if result.is_empty():return
 check(result.cell==cell and result.normal==normal,"ray returns exact cell and outward face")
 check(is_equal_approx(result.distance,distance),"ray distance uses world units")
func run()->void:
 var raw:=PackedByteArray();raw.resize(Grid.VOLUME);var cell:=Vector3i(5,2,2);raw[Grid.index_of(cell)]=2
 hit(raw,Vector3(-3,2.5,2.5),Vector3.RIGHT,cell,Vector3i.LEFT,8.0)
 hit(raw,Vector3(130,2.5,2.5),Vector3.LEFT,cell,Vector3i.RIGHT,124.0)
 hit(raw,Vector3(5.5,70,2.5),Vector3.DOWN,cell,Vector3i.UP,67.0)
 hit(raw,Vector3(5.5,-3,2.5),Vector3.UP,cell,Vector3i.DOWN,5.0)
 hit(raw,Vector3(5.5,2.5,-3),Vector3.BACK,cell,Vector3i.FORWARD,5.0)
 hit(raw,Vector3(5.5,2.5,130),Vector3.FORWARD,cell,Vector3i.BACK,127.0)
 hit(raw,Vector3(0.0000001,2.5,2.5),Vector3.RIGHT,cell,Vector3i.LEFT,4.9999999)
 hit(raw,Vector3(-3,2.5,2.5),Vector3(9,0,0),cell,Vector3i.LEFT,8.0)
 hit(raw,Vector3(5.5,2.5,2.5),Vector3.RIGHT,cell,Vector3i.ZERO,0.0)
 hit(raw,Vector3(5,2.5,2.5),Vector3.RIGHT,cell,Vector3i.LEFT,0.0)
 check(Ray.first_solid(raw,Vector3(-3,2.5,2.5),Vector3.RIGHT,7.99).is_empty(),"distance limit excludes farther voxel")
 check(not Ray.first_solid(raw,Vector3(-3,2.5,2.5),Vector3.RIGHT,8.0).is_empty(),"distance limit includes exact face")
 check(Ray.first_solid(raw,Vector3(-3,2.5,2.5),Vector3.LEFT).is_empty(),"ray pointing away never enters grid")
 check(Ray.first_solid(raw,Vector3(128,0,0),Vector3.UP).is_empty(),"parallel ray on excluded outer boundary cannot wrap")
 var original:PackedByteArray=raw.duplicate();Ray.first_solid(raw,Vector3(-3,2.5,2.5),Vector3.RIGHT);check(raw==original,"picking never changes terrain")
 for direction:Vector3 in [Vector3.ZERO,Vector3(NAN,0,0),Vector3(INF,0,0)]:check(Ray.first_solid(raw,Vector3.ZERO,direction).is_empty(),"invalid ray direction rejected")
 for distance:float in [0.0,-1.0,INF,NAN]:check(Ray.first_solid(raw,Vector3.ZERO,Vector3.RIGHT,distance).is_empty(),"invalid distance rejected")
 check(Ray.first_solid(PackedByteArray(),Vector3.ZERO,Vector3.RIGHT).is_empty() and Ray.first_solid(raw,Vector3(NAN,0,0),Vector3.RIGHT).is_empty(),"invalid buffer and origin rejected")
 raw.fill(0);raw[Grid.index_of(Vector3i(127,63,127))]=225
 hit(raw,Vector3(129,63.5,127.5),Vector3.LEFT,Vector3i(127,63,127),Vector3i.RIGHT,1.0)
 check(Ray.first_solid(raw,Vector3(128,63.5,127.5),Vector3.RIGHT).is_empty(),"outward ray on upper boundary cannot select inward solid")
 check(not Ray.first_solid(raw,Vector3(129,63.5,127.5),Vector3.LEFT,1.0).is_empty(),"upper-boundary entry at exact distance remains selectable")
 raw.fill(0);raw[Grid.index_of(Vector3i(1,0,0))]=2;raw[Grid.index_of(Vector3i(2,2,0))]=3
 hit(raw,Vector3(0.5,0.5,0.5),Vector3(1,1,0),Vector3i(2,2,0),Vector3i.LEFT,sqrt(4.5))
 raw.fill(0);check(Ray.first_solid(raw,Vector3(-100,20.5,50.5),Vector3.RIGHT).is_empty(),"long empty traversal terminates without phantom hit")
 print("%s: editor voxel ray traversal (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
