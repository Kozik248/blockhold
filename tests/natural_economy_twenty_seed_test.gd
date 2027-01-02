extends SceneTree
## Long, default-time natural economy proof; no fixture terrain/items/work-speed overrides.
const F = preload("res://tests/natural_start_fixture.gd")
const V = preload("res://scripts/system/map_start_validator.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const I = preload("res://scripts/world/structural_integrity_manager.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const SEEDS = [1,2,17,42,12345,77777,424242,987654,2147483647,54321,891,1203,4567,76543,1729,40479,65537,999983,20261022,314159]
var world:VoxelWorldManager
var checks:int=0
var failures:int=0
var rows:Array=[]
var active:Dictionary={}
func _initialize() -> void:call_deferred("run")
func check(ok:bool,message:String) -> bool:
 checks+=1
 if not ok:
  failures+=1
  if not active.has("failure"):active["failure"]=message
  printerr("FAIL: seed %s %s" % [active.get("seed",0),message])
 return ok
func until(condition:Callable,seconds:float) -> bool:
 var last_tick:int=Engine.get_physics_frames()+ceili(seconds*Engine.physics_ticks_per_second)
 while not condition.call() and Engine.get_physics_frames()<last_tick:await physics_frame
 return condition.call()
func count(material:int) -> int:
 var total:int=0
 for body:DebrisBlock in world.get_loose_resources():
  if body.material_id==material:total+=1
 return total
func physical_count(material:int) -> int:
 var ids:Dictionary={}
 for body:DebrisBlock in world.get_node("Debris").get_children():
  if body.pool_active and not body.pool_release_pending and int(body.material_id)==material:ids[body.resource_id]=true
 for actor:WorkerAI in world.get_workers():
  if int(actor.carried_material)==material:ids[actor.carried_resource_id]=true
 return ids.size()
func checkpoint() -> void:
 var f:FileAccess=FileAccess.open("res://output/%s.json" % get_script().resource_path.get_file().get_basename(),FileAccess.WRITE)
 f.store_string(JSON.stringify({"producer":get_script().resource_path,"rows":rows,"active":active,"checks":checks,"failures":failures,"time_scale":Engine.time_scale},"  "));f.close()
func mine(actor:WorkerAI,target:Vector3i) -> bool:
 var before:int=world.get_voxel_material(target)
 if not check(world.execute_game_command(world.make_world_command(Cmd.Kind.MINE,target)).accepted==1,"Mine command accepted at %s" % target):return false
 var marker:TaskMarker3D
 for candidate:TaskMarker3D in world.get_task_markers():
  if candidate.anchor==target:marker=candidate
 if not check(is_instance_valid(marker),"ordinary mining marker exists"):return false
 if not check(world.execute_game_command(world.make_game_command(Cmd.Kind.ASSIGN_MARKER,[world.get_entity_id(actor)],Vector3i.ZERO,world.get_entity_id(marker),marker.revision)).accepted==1,"normal actor assignment accepted"):return false
 if not check(await until(func():return world.get_voxel_material(target)==C.BlockType.AIR and not actor._marker_spawn_pending,120.0),"actual Mine and asynchronous receipt finish"):return false
 active.mine_results.append({"target":target,"material_before":before,"actor_cell":actor.current_cell,"carried_material":int(actor.carried_material)})
 checkpoint()
 return true
func choose_carpenter() -> Vector3i:
 var pf:VoxelPathfinder=world.get_node("VoxelPathfinder")
 var actor:WorkerAI=world.get_workers()[0]
 var candidates:Array[Vector3i]=[]
 for id:int in pf.astar.get_point_ids():
  var support:Vector3i=I.cell_of(id)
  var cell:Vector3i=support+Vector3i.UP
  if pf.is_walkable(support) and world.can_place_blueprint(cell,C.BlockType.CHOPPING_BLOCK):candidates.append(cell)
 candidates.sort_custom(func(a:Vector3i,b:Vector3i):return Vector3(a).distance_squared_to(Vector3(world.base_cell))<Vector3(b).distance_squared_to(Vector3(world.base_cell)))
 for cell:Vector3i in candidates:
  if not pf.find_path_from_occupied_start(actor.current_cell,cell+Vector3i.DOWN).is_empty():return cell
 return Vector3i(-1,-1,-1)
func exercise(seed_value:int,map_layout:String="single.v1") -> bool:
 active={"map_layout":map_layout,"seed":seed_value,"completed":false,"stage":"generate","mine_results":[],"time_scale":Engine.time_scale}
 world=await F.start(self,seed_value,map_layout)
 if not check(is_instance_valid(world),"ordinary normal scene generation completes"):return false
 var flow:Node=current_scene.get_node("GameFlowManager")
 var pf:VoxelPathfinder=world.get_node("VoxelPathfinder")
 var report:Dictionary=V.inspect_start(world)
 if not check(report.ready and report.valid,"start validator exposes first work opportunities"):return false
 if not check(world.get_workers().size()==4 and world.block_states.is_empty() and world.get_loose_resources().is_empty(),"normal start has exactly four civilians and zero injected buildings/items"):return false
 for actor:WorkerAI in world.get_workers():
  if not check(actor.move_speed==1.5 and actor.role==WorkerAI.Role.CIVILIAN,"normal civilian speed and role preserved"):return false
 if not check(Engine.time_scale==1.0,"no simulation acceleration"):return false
 var terrain:PackedByteArray=world.voxels.duplicate()
 var tree:TreeEntity=world.resolve_entity(report.wood_contact.entity_id)
 var tree_ref:WeakRef=weakref(tree)
 active.stage="wood"
 active.tree_cell=tree.cell
 checkpoint()
 flow.resume_game()
 if not check(world.execute_game_command(world.make_game_command(Cmd.Kind.CHOP,[],Vector3i.ZERO,world.get_entity_id(tree))).accepted==1,"ordinary Chop command accepted"):return false
 if not check(await until(func():return tree_ref.get_ref()==null or not tree_ref.get_ref().is_available(),120.0),"actual natural tree is harvested"):return false
 if not check(await until(func():return count(C.BlockType.WOOD_LOG)==3,10.0),"three real loose wood items are published"):return false
 if not check(world.voxels==terrain,"wood did not require injected or edited terrain"):return false
 if not check(await until(func():return not pf._ordinary_pending,15.0),"post-harvest ordinary graph completes"):return false
 flow.pause_game()
 report=V.inspect_start(world)
 if not check(report.ready and report.valid,"post-harvest validator remains coherent"):return false
 active.stone_access=report.stone_access
 active.stage="stone"
 var targets:Array=[]
 if report.stone_access=="direct":targets=[report.stone_contact.target]
 else:targets=report.stone_excavation_plan.targets
 var actor:WorkerAI=world.get_workers()[0]
 flow.resume_game()
 for target:Vector3i in targets:
  if not await mine(actor,target):return false
 if not check(await until(func():return physical_count(C.BlockType.STONE)>=1,15.0),"actual natural stone receipt exists"):return false
 if not check(world.execute_game_command(world.make_game_command(Cmd.Kind.STOP,[world.get_entity_id(actor)])).accepted==1,"normal Stop releases completed mining assignment for construction"):return false
 # Stop is a persistent player hold, including in a one-cell excavation.
 # Use the visible normal Do pracy command before expecting automatic work/yield.
 if not check(int(actor.unit_order.kind)==2 and actor.assigned_marker()==null,"Stop preserves explicit hold and releases mining assignment"):return false
 if not check(world.execute_game_command(world.make_game_command(Cmd.Kind.RETURN_WORK,[world.get_entity_id(actor)])).accepted==1 and int(actor.unit_order.kind)==0,"ordinary Return work restores autonomy before construction traffic"):return false
 if not check(await until(func():return count(C.BlockType.STONE)>=1 and not pf._ordinary_pending,20.0),"harvested stone is physically available to builders"):return false
 active.stone_before_build=physical_count(C.BlockType.STONE)
 active.stage="carpenter"
 checkpoint()
 var station:Vector3i=choose_carpenter()
 if not check(station.x>=0,"ordinary terrain has a reachable legal carpenter placement"):return false
 active.carpenter=station
 if not check(world.execute_game_command(world.make_world_command(Cmd.Kind.BLUEPRINT,station,{"block":C.BlockType.CHOPPING_BLOCK,"rotation":0})).accepted==1,"normal carpenter blueprint accepted"):return false
 if not check(await until(func():return world.get_voxel_material(station)==C.BlockType.CHOPPING_BLOCK,180.0),"civilian collects earned stone and physically constructs first carpenter"):return false
 active.stage="plank"
 checkpoint()
 if not check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,station)).accepted==1,"normal default carpenter Craft command accepted"):return false
 if not check(await until(func():return count(C.BlockType.WOOD_PLANK)==2,180.0),"civilian delivers harvested wood, performs work and publishes first actual two-plank batch"):return false
 if not check(count(C.BlockType.WOOD_LOG)==2 and count(C.BlockType.WOOD_PLANK)==2,"paid carpentry recipe consumes one of three earned logs and yields two real planks"):return false
 if not check(physical_count(C.BlockType.STONE)==int(active.stone_before_build)-1,"carpenter consumed exactly one earned physical stone"):return false
 for worker:WorkerAI in world.get_workers():
  if not check(worker.is_alive() and worker.move_speed==1.5 and worker.role==WorkerAI.Role.CIVILIAN,"all four original civilians survive first economy at default speed"):return false
 active.completed=true
 active.stage="first_plank_batch_complete"
 active.logs=count(C.BlockType.WOOD_LOG)
 active.planks=count(C.BlockType.WOOD_PLANK)
 active.elapsed_game_seconds=world.game_session.elapsed_seconds
 return true
## BLOCKHOLD_SEED_PART="2/10" leaves every tenth seed from the second one, so parallel processes can share the list.
func selected_seeds() -> Array:
 var part:PackedStringArray=OS.get_environment("BLOCKHOLD_SEED_PART").split("/")
 if part.size()!=2:return SEEDS
 return range(int(part[0])-1,SEEDS.size(),int(part[1])).map(func(index:int):return SEEDS[index])
func run() -> void:
 var seeds:Array=selected_seeds()
 for seed_value:int in seeds:
  var success:bool=await exercise(seed_value)
  if not success and is_instance_valid(world):
   var snapshot_file:FileAccess=FileAccess.open("res://output/%s-seed-%s-failed.var" % [get_script().resource_path.get_file().get_basename(),seed_value],FileAccess.WRITE)
   snapshot_file.store_var(world.serialize());snapshot_file.close()
   active.workers=[]
   for actor:WorkerAI in world.get_workers():active.workers.append({"id":world.get_entity_id(actor),"cell":actor.current_cell,"state":actor.state,"task":str(actor.current_task),"reason":actor.last_interrupt_reason,"moving":actor.is_moving,"carried":int(actor.carried_material)})
  rows.append(active.duplicate(true))
  checkpoint()
  print("ECONOMY ",JSON.stringify(active))
  if is_instance_valid(current_scene):await F.close(self)
  world=null
  if not success:break
 check(not seeds.is_empty() and rows.size()==seeds.size() and rows.all(func(row:Dictionary):return row.completed),"all selected seeds complete the first real carpenter and plank")
 checkpoint()
 print("%s: natural twenty-seed first economy (%d of %d seeds, %d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",rows.size(),SEEDS.size(),checks,failures])
 quit(0 if failures==0 else 1)
