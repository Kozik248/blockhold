extends SceneTree
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
const Definition=preload("res://scripts/system/map_definition.gd")
const Job=preload("res://scripts/world/voxel_generation_job.gd")
const Layout=preload("res://scripts/world/world_map_layout.gd")
var checks:int=0
var failures:int=0
func check(value:bool,label:String)->void:
 checks+=1
 if not value:failures+=1;printerr("FAIL: "+label)
func _initialize()->void:call_deferred("run")
func run()->void:
 check(ResourceLoader.exists("res://scripts/system/generated_map_project.gd"),"existing procedural layouts can become independently editable portable map projects")
 if not ResourceLoader.exists("res://scripts/system/generated_map_project.gd"):finish();return
 var source:Script=load("res://scripts/system/generated_map_project.gd");var maker:RefCounted=source.new()
 for bad:Variant in [null,true,0,-1,1.5,1.0,2147483648,"1"]:check(maker.configure(bad,Layout.SINGLE)!=OK,"generator rejects invalid explicit seed without coercion")
 check(maker.configure(12345,"unknown")!=OK,"generator rejects unsupported layout")
 check(maker.configure(12345,Layout.ARCHIPELAGO)==OK,"generator accepts frozen supported configuration")
 check(maker.configure(0,Layout.SINGLE)!=OK,"invalid replacement cannot overwrite valid configuration")
 var first:Dictionary=maker.run()
 check(first.error==OK and first.seed==12345 and first.layout==Layout.ARCHIPELAGO,"owned generation uses frozen original seed and layout")
 if first.error!=OK:finish();return
 check(Definition.inspect(first.terrain,first.definition).valid,"generated archipelago has a structurally valid full authored source")
 check(first.definition.spawns.size()==4 and first.definition.anchors.size()>=5 and first.definition.trees.size()>0 and first.definition.fiber_plants.size()>0,"project preserves real island anchors, vegetation and four distinct start markers")
 check(not first.has("chunks") and not first.has("world") and first.terrain.size()==Grid.VOLUME,"authoring job returns private bytes and metadata rather than scene/mesh/runtime state")
 check(maker.configure(77,Layout.SINGLE)==ERR_BUSY and maker.run().error==ERR_BUSY,"finished worker cannot be reconfigured or executed twice")
 var again:RefCounted=source.new();again.configure(12345,Layout.ARCHIPELAGO);var repeated:Dictionary=again.run()
 check(repeated.error==OK and repeated.terrain==first.terrain and repeated.definition==first.definition,"same explicit seed and shape produce identical complete portable project")
 for id:String in [Layout.SINGLE,Layout.SIEGE]:
  var next:RefCounted=source.new();next.configure(424242,id);var result:Dictionary=next.run();check(result.error==OK and Definition.inspect(result.terrain,result.definition).valid,"each supported procedural layout becomes a structurally valid map")
  var job:RefCounted=Job.new();job.map_layout=id;job.seed_value=424242;job.orange_enabled=true;job.fuel_enabled=true;job.fiber_enabled=true;job.generate_island(424242);job._plan_trees_and_base();job._plan_fuel_outcrops();job._plan_orange_outcrops()
  check(result.terrain==job.voxels and Definition._cell(result.definition.crystal)==job.base_cell,"generated project reuses exact existing terrain and resource pipeline without retuning parameters")
 var canceled:RefCounted=source.new();canceled.configure(77,Layout.SINGLE);canceled.cancel();check(canceled.run().error==ERR_SKIP,"pre-canceled generation never supplies a partial replacement")
 var cancel_late:RefCounted=source.new();check(cancel_late.run().error==ERR_UNCONFIGURED,"unconfigured worker cannot generate an implicit map")
 finish()
func finish()->void:
 print("%s: generated portable map source (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
