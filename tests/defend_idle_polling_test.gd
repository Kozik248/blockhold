extends SceneTree
## Idle defense should retain its half-second scan budget at normal physics ticks.
## Count actual target scans over4 physics seconds, never infer FPS from the count.
const F=preload("res://tests/task_marker_fixture.gd")
const RF=preload("res://tests/rack_fixture.gd")
const Cmd=preload("res://scripts/system/game_command.gd")
const Orders=preload("res://scripts/combat/unit_order.gd")
var checks:int=0
var failures:int=0
func _initialize() -> void:call_deferred("run")
func check(ok:bool,text:String) -> bool:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+text)
 return ok
func until(condition:Callable,seconds:float) -> bool:
 # Physics ticks, not wall time: a busy computer gets the same budget, it only takes longer.
 var last_tick:int=Engine.get_physics_frames()+ceili(seconds*Engine.physics_ticks_per_second)
 while not condition.call() and Engine.get_physics_frames()<last_tick:await physics_frame
 return condition.call()
func run() -> void:
 var scene=F.create(self);current_scene=scene
 var world:VoxelWorldManager=scene.get_node("VoxelWorldManager");var worker:WorkerAI=world.get_workers()[0];var rack=world.get_weapon_rack()
 rack.set_active(true)
 check(RF.supply(world,rack),"idle scan fixture pays original sword through normal ownership")
 worker.reset_to(rack.get_access_cell(worker.current_cell));worker.autonomy_enabled=true;worker.set_physics_process(true)
 check(world.execute_game_command(world.make_rearm_command(worker,rack)).accepted==1,"normal paid Rearm accepted")
 check(await until(func():return worker.role==WorkerAI.Role.KNIGHT,12.0),"actual military role and positive original paid identity established")
 var paid_id:int=worker.get_equipment_resource_id();var anchor:Vector3i=worker.current_cell
 check(paid_id>0 and world.get_enemy_spawner().alive_count()==0,"empty defense has real positive equipment identity and zero hostiles")
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.DEFEND,[world.get_entity_id(worker)],anchor)).accepted==1,"ordinary Defend anchors paid knight at current support")
 for frame in range(30):await physics_frame
 var before:int=worker.polling_metrics.knight_scans
 var ticks:int=Engine.physics_ticks_per_second*4
 for frame in range(ticks):await physics_frame
 var scans:int=int(worker.polling_metrics.knight_scans)-before
 check(scans>0 and scans<=9,"idle Defend retains at most nine target scans over four physics seconds")
 check(worker.current_cell==anchor and worker.unit_order.kind==Orders.Kind.DEFEND and worker.unit_order.cell==anchor and worker.get_equipment_resource_id()==paid_id,"scan budget keeps same guard destination and original paid sword")
 var facts={"checks":checks,"failures":failures,"physics_ticks":ticks,"physics_seconds":4,"physics_ticks_per_second":Engine.physics_ticks_per_second,"target_scans":scans,"maximum_scans":9,"same_guard":worker.current_cell==anchor,"paid_sword_id":paid_id}
 var f=FileAccess.open("res://output/defend-idle-polling.json",FileAccess.WRITE);f.store_string(JSON.stringify(facts,"  "));f.close()
 current_scene=null;scene.free();await process_frame
 print("%s: idle defense polling (%d checks,%d failures;scans=%d)" % ["PASS" if failures==0 else "FAIL",checks,failures,scans]);quit(0 if failures==0 else 1)
