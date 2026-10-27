extends "res://tests/natural_defender_fixture.gd"
## One authored default-time strategy: a paid first knight, no extra walls.
## The observed defeat/victory is a playtest result, not a forced victory.
const Rules=preload("res://scripts/system/mode_rules.gd")
const Session=preload("res://scripts/system/game_session.gd")
const SaveValidator=preload("res://scripts/system/save_state_validator.gd")
var history:Array=[]
var startup_clock:Dictionary={}
var last_sample:float=-5.0
var wall_started:int=Time.get_ticks_msec()
func _start_natural_world(seed_value:int,map_layout:String) -> VoxelWorldManager:
 var scene:Node3D=load("res://scenes/main.tscn").instantiate()
 var candidate:VoxelWorldManager=scene.get_node("VoxelWorldManager")
 candidate.generate_on_ready=false;candidate.enable_controls=false;candidate.island_seed=seed_value;candidate.map_layout=map_layout;candidate.new_game_mode=Rules.Mode.INVASION
 root.add_child(scene);current_scene=scene
 for frame in range(5):await process_frame
 var flow:GameFlowManager=scene.get_node("GameFlowManager")
 if not flow.start_new_game():return null
 var deadline:int=Time.get_ticks_msec()+120000
 while (candidate.is_world_generating() or candidate.is_world_loading() or not candidate.game_session.active) and Time.get_ticks_msec()<deadline:await process_frame
 for frame in range(15):await physics_frame
 var pf:VoxelPathfinder=candidate.get_node("VoxelPathfinder")
 while pf._ordinary_pending and Time.get_ticks_msec()<deadline:await physics_frame
 flow.pause_game()
 startup_clock={"elapsed_game_seconds":candidate.game_session.elapsed_seconds,"preparation_remaining":candidate.wave_director.remaining,"default_preparation":Rules.INVASION_PREPARATION,"phase":candidate.wave_director.phase}
 check(candidate.game_session.mode==Rules.Mode.INVASION and candidate.wave_director.phase==0 and is_equal_approx(candidate.wave_director.remaining+candidate.game_session.elapsed_seconds,float(Rules.INVASION_PREPARATION)),"ordinary initialization frames consume only their actual game time from default preparation")
 return candidate
func observe(force:bool=false) -> void:
 if not is_instance_valid(world) or not world.game_session.active:return
 var t:float=world.game_session.elapsed_seconds
 if not force and t-last_sample<5.0:return
 last_sample=t
 var knight_count:int=0
 for actor:WorkerAI in world.get_workers():
  if actor.role==WorkerAI.Role.KNIGHT:knight_count+=1
 history.append({"game_seconds":t,"stage":active.get("stage",""),"status":world.game_session.status,"phase":world.wave_director.phase,"wave":world.wave_director.wave_number,"spawned":world.wave_director.total_spawned,"defeated":world.wave_director.total_defeated,"alive_enemies":world.get_enemy_spawner().alive_count(),"crystal_health":world.get_home_crystal().health,"alive_workers":world.get_workers().size(),"knights":knight_count})
 var progress=FileAccess.open("res://output/natural-invasion-progress.json",FileAccess.WRITE)
 progress.store_string(JSON.stringify({"startup_clock":startup_clock,"observations":history,"current":history[-1]},"  "));progress.close()

func until(condition:Callable,seconds:float) -> bool:
 var deadline:int=Time.get_ticks_msec()+int(seconds*1000)
 while not condition.call() and Time.get_ticks_msec()<deadline:
  observe()
  if is_instance_valid(world) and world.game_session.active and world.game_session.status!=Session.Status.RUNNING:return condition.call()
  await physics_frame
 observe()
 return condition.call()
func extra_ore_contact() -> Dictionary:
 var pf:VoxelPathfinder=world.get_node("VoxelPathfinder")
 var supports:Array[Vector3i]=[]
 for point:int in pf.astar.get_point_ids():supports.append(I.cell_of(point))
 supports.sort_custom(func(a:Vector3i,b:Vector3i):return Vector3(a).distance_squared_to(Vector3(world.base_cell))<Vector3(b).distance_squared_to(Vector3(world.base_cell)))
 for stand:Vector3i in supports:
  for direction:Vector3i in VoxelPathfinder.CARDINAL:
   for dy:int in range(3):
    var target:Vector3i=stand+direction+Vector3i.UP*dy
    if world.get_voxel_material(target)!=C.BlockType.ORE:continue
    for actor:WorkerAI in world.get_workers():
     if actor.role!=WorkerAI.Role.CIVILIAN or actor.carried_material!=C.BlockType.AIR or not actor.current_task.is_empty():continue
     if actor._block_work_cell({"type":TaskManager.TaskType.MINE,"target_cell":target},stand)==target and not pf.find_path_from_occupied_start(actor.current_cell,stand).is_empty():return {"actor":actor,"target":target}
 return {}

func free_civilian() -> WorkerAI:
 for actor:WorkerAI in world.get_workers():
  if actor.role==WorkerAI.Role.CIVILIAN and actor.carried_material==C.BlockType.AIR and actor.current_task.is_empty():return actor
 return null

func arm_two_more() -> bool:
 active.stage="two_more_paid_knights";active.army_target=3;active.reinforcements_started_at=world.game_session.elapsed_seconds;checkpoint()
 for entry:Dictionary in active.stockpiles:
  if not check(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_STOCKPILE_FILTER,entry.cell,{"material_key":entry.material_key,"max_count":2})).accepted==1,"normal filter edit makes physical room for two incoming ingredients"):return false
  entry.max_count=2
 if not check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,active.carpenter)).accepted==1,"remaining original natural log funds another two-plank batch"):return false
 if not check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,active.forge,{"recipe_key":"forge.sword","batches":2})).accepted==2,"two normal paid sword jobs are queued without granting equipment"):return false
 for index:int in range(2):
  var pf:VoxelPathfinder=world.get_node("VoxelPathfinder")
  if not check(await until(func():return not pf._ordinary_pending and free_civilian()!=null,60.0),"ordinary free civilian and coherent graph available for extra ore"):return false
  var contact:Dictionary=extra_ore_contact()
  if not check(not contact.is_empty(),"next actual natural ore contact exists for civilian miner"):return false
  var miner:WorkerAI=contact.actor
  if not await mine(miner,contact.target):return false
  check(world.execute_game_command(world.make_game_command(Cmd.Kind.STOP,[world.get_entity_id(miner)])).accepted==1,"normal Stop releases extra completed mining")
  check(world.execute_game_command(world.make_game_command(Cmd.Kind.RETURN_WORK,[world.get_entity_id(miner)])).accepted==1,"normal Return work restores extra miner autonomy")
 var rack=world.get_rack_at(active.rack)
 var paid_ids:Array[int]=[int(active.sword_resource_id)]
 for index:int in range(2):
  if not check(await until(func():return rack.has_equipment() and free_civilian()!=null,180.0),"actual Forge and transport supply next paid rack sword"):return false
  var paid_id:int=int(rack.get_equipment_loadout().items[0].resource_id)
  var actor:WorkerAI=free_civilian()
  if not check(world.execute_game_command(world.make_rearm_command(actor,rack)).accepted==1,"ordinary Rearm selects another original civilian"):return false
  if not check(await until(func():return actor.role==WorkerAI.Role.KNIGHT,120.0),"reinforcement physically equips its paid sword"):return false
  if not check(paid_id>0 and paid_id not in paid_ids and int(actor.get_equipment_loadout().items[0].resource_id)==paid_id,"reinforcement retains distinct original paid sword identity"):return false
  paid_ids.append(paid_id)
 active.paid_army_sword_ids=paid_ids;active.reinforcements_ready_at=world.game_session.elapsed_seconds;checkpoint()
 return true

func guard_all() -> bool:
 var count:int=0
 for actor:WorkerAI in world.get_workers():
  if actor.role==WorkerAI.Role.KNIGHT:
   if world.execute_game_command(world.make_game_command(Cmd.Kind.DEFEND,[world.get_entity_id(actor)],actor.current_cell)).accepted==1:count+=1
 return count>0

func finish_probe(ok:bool) -> void:
 if not is_instance_valid(world):
  print("FAIL: natural Invasion world unavailable");quit(1);return
 observe(true)
 active.first_defender_completed=ok;active.first_defender_game_seconds=world.game_session.elapsed_seconds
 active.startup_clock=startup_clock
 check(Engine.time_scale==1.0 and world.game_session.mode==Rules.Mode.INVASION,"natural playtest retains ordinary time and Invasion mode")
 if ok and world.game_session.status==Session.Status.RUNNING:
  active.extra_army_completed=await arm_two_more()
 if ok and world.game_session.status==Session.Status.RUNNING:
  check(guard_all(),"ordinary group guard remains active for actual default waves")
  active.stage="three_knights_no_extra_walls_defense";checkpoint()
 var ended:bool=await until(func():return world.game_session.status!=Session.Status.RUNNING,1200.0)
 check(ended,"actual default-time hostile waves produce a natural match result")
 observe(true)
 check(world.game_session.status==Session.Status.VICTORY and world.wave_director.completed_waves==3 and world.wave_director.total_defeated==12,"all three ordinary default waves are actually defeated without debug grants")
 active.outcome=Session.Status.keys()[world.game_session.status]
 active.elapsed_game_seconds=world.game_session.elapsed_seconds
 active.wall_seconds=float(Time.get_ticks_msec()-wall_started)/1000.0
 active.phase_history=history
 active.default_preparation=Rules.INVASION_PREPARATION
 active.default_break=Rules.INVASION_BREAK
 active.default_wave_counts=Rules.WAVE_COUNTS
 active.crystal_health=world.get_home_crystal().health
 active.total_spawned=world.wave_director.total_spawned;active.total_defeated=world.wave_director.total_defeated
 active.completed_waves=world.wave_director.completed_waves
 var flow:GameFlowManager=current_scene.get_node("GameFlowManager")
 if ended:check(flow.state==GameFlowManager.State.GAME_OVER and flow._game_over.visible,"actual natural match result exposes the ordinary result screen")
 var saved:Dictionary=world.serialize()
 var validation:Error=SaveValidator.validate(saved)
 check(validation==OK,"actual natural end state validates with deaths, paid gear and live wave receipts")
 var f=FileAccess.open("res://output/natural-invasion-final.var",FileAccess.WRITE);f.store_var(saved);f.close()
 if validation==OK:
  check(world.deserialize(saved)==OK,"actual natural result restores without inventing gear or waves")
  var deadline:int=Time.get_ticks_msec()+60000
  while world.is_world_loading() and Time.get_ticks_msec()<deadline:await process_frame
  check(world.game_session.status==saved.game_session.status and world.wave_director.total_spawned==active.total_spawned,"Load preserves the observed natural match outcome and actual issued enemies")
 rows.append(active.duplicate(true));checkpoint();await F.close(self)
 print("%s: natural Invasion three-knight playtest (%d checks,%d failures; outcome=%s; first_defender=%s)" % ["PASS" if failures==0 else "FAIL",checks,failures,active.outcome,ok]);quit(0 if failures==0 else 1)
