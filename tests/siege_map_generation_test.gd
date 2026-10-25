extends "res://tests/map_layout_generation_test.gd"
func run() -> void:
 var layout:String="siege.v1"
 check(L.valid(layout),"authored siege profile has a stable validated identifier")
 check(L.title(layout)=="Przesmyk - obrona przejścia","normal selector exposes the distinct authored siege map")
 var rows:Array=[]
 if L.valid(layout):
  for seed_value:int in [1,2,424242,2147483647]:
   var job:G=G.new();job.map_layout=layout;job.seed_value=seed_value
   job.fuel_enabled=true;job.orange_enabled=true;job.fiber_enabled=true
   job._generate_island_thread()
   var data:Dictionary=job.take_result()
   var islands:Array[int]=masses(data.solid_ids)
   check(islands.size()==1 and islands[0]>2500,"two substantial plateaus remain one joined physical landmass")
   check(data.anchors.size()==12,"two plateau cores and real central passage have twelve solid anchors")
   check(I.compute_detached(data.voxels,data.anchors,false).is_empty(),"siege terrain has no unsupported detached body")
   check(Vector2(data.base.x-32,data.base.z-64).length()<10.0,"normal settlement starts on western plateau rather than the bottleneck")
   var waist:Array=[]
   for z:int in range(128):
    if job.get_voxel_material(Vector3i(64,40,z))!=0:waist.append(z)
   check(waist.size()>=6 and waist.size()<=8 and 63 in waist and 64 in waist,"central passage is a continuous narrow authored cut through the map")
   check(not data.trees.is_empty() and data.fiber_plants.size()==24 and not data.chunks.is_empty(),"ordinary resource planning and meshing remain active")
   rows.append({"seed":seed_value,"footprints":islands,"waist":waist,"base":data.base,"anchors":data.anchors.size(),"trees":data.trees.size()})
 var f:FileAccess=FileAccess.open("res://output/siege-map-generation.json",FileAccess.WRITE);f.store_string(JSON.stringify(rows,"  "));f.close()
 print("%s: authored siege map (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures])
 quit(0 if failures==0 else 1)
