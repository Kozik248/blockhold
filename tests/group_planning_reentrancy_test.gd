extends SceneTree
const F=preload("res://tests/task_marker_fixture.gd")
const Cmd=preload("res://scripts/system/game_command.gd")
const Orders=preload("res://scripts/combat/unit_order.gd")
const Planner=preload("res://scripts/system/group_destinations.gd")
var checks:int=0
var failures:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,message:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+message)
func fixture(start:bool=true)->Dictionary:
 var scene:Node3D=F.create(self)
 var world:VoxelWorldManager=scene.get_node("VoxelWorldManager")
 var actors:Array[WorkerAI]=[world.get_workers()[0]];actors[0].reset_to(Vector3i(2,0,3))
 for index:int in range(1,9):actors.append(F.extra_worker(world,Vector3i(2+index%5,0,3+index/5)))
 var ids:Array[int]=[]
 for actor:WorkerAI in actors:ids.append(world.get_entity_id(actor))
 if start:check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,ids,Vector3i(12,0,12))).accepted==9,"nine eligible actors enter deferred intent")
 return {"scene":scene,"world":world,"actors":actors,"ids":ids}
func drain(world:VoxelWorldManager)->bool:
 for frame:int in range(150):
  if world.group_orders.requests.is_empty():return true
  world.group_orders.advance(1.0)
 return false
func run()->void:
 var row:Dictionary=fixture();var world:VoxelWorldManager=row.world
 var first:WorkerAI=row.actors[0];var victim:WorkerAI=row.actors[8];var victim_id:int=row.ids[8]
 var fired:Array[bool]=[false]
 first.status_changed.connect(func(message:String):
  if not fired[0] and message.begins_with("Rozkaz gracza"):
   fired[0]=true
   var node:Node=world.resolve_entity(victim_id)
   if node!=null:node.free())
 check(drain(world) and fired[0],"node deletion during first commit notification does not interrupt retained intent")
 check(world.resolve_entity(victim_id)==null and world.get_workers().size()==8,"removed member keeps no registry ownership")
 check(world.get_workers().all(func(a:WorkerAI):return a.unit_order.kind==Orders.Kind.MOVE),"other eight actors receive only their still-current prepared goals")
 row.scene.free()
 row=fixture();world=row.world;first=row.actors[0]
 var stopped_id:int=row.ids[0];fired=[false]
 first.status_changed.connect(func(message:String):
  if not fired[0] and message.begins_with("Rozkaz gracza"):
   fired[0]=true
   world.execute_game_command(world.make_game_command(Cmd.Kind.STOP,[stopped_id])))
 check(drain(world) and fired[0],"same-actor superseding command during commit is handled")
 check(first.unit_order.kind==Orders.Kind.STOP,"old prepared command cannot overwrite latest Stop from notification")
 check(world.get_workers().filter(func(a:WorkerAI):return world.get_entity_id(a)!=stopped_id).all(func(a:WorkerAI):return a.unit_order.kind==Orders.Kind.MOVE),"remaining eight actors still finish after reentrant Stop")
 row.scene.free()
 # A later callback replaces an actor whose earlier route was already applied.
 row=fixture();world=row.world
 var replacement:Array[int]=[row.ids[0],row.ids[2],row.ids[3],row.ids[4],row.ids[5]]
 var replacement_workers:Array[WorkerAI]=[]
 for id:int in replacement:replacement_workers.append(world.resolve_entity(id) as WorkerAI)
 var expected_new:Dictionary=Planner.plan(world,replacement_workers,Vector3i(6,0,12)).cells
 var expected_old:Dictionary=Planner.plan(world,row.actors,Vector3i(12,0,12)).cells
 var newest:Array[Dictionary]=[];fired=[false]
 var later:WorkerAI=row.actors[1]
 later.status_changed.connect(func(message:String):
  if not fired[0] and message.begins_with("Rozkaz gracza"):
   fired[0]=true
   var command:Dictionary=world.make_game_command(Cmd.Kind.MOVE,replacement,Vector3i(6,0,12))
   newest.append(command)
   world.execute_game_command(command))
 check(drain(world) and fired[0],"new queued group issued during later commit survives original cleanup")
 check(replacement_workers.all(func(a:WorkerAI):return a.unit_order.kind==Orders.Kind.MOVE and a.unit_order.cell==expected_new[world.get_entity_id(a)]),"already-applied actor and future members retain exact latest queued targets")
 check(world.get_workers().filter(func(a:WorkerAI):return world.get_entity_id(a) not in replacement).all(func(a:WorkerAI):return a.unit_order.cell==expected_old[world.get_entity_id(a)]),"unreplaced actors retain original exact targets")
 check(newest.size()==1 and world.execute_game_command(newest[0]).reason=="duplicate","latest accepted nested command remains deduplicated")
 var snapshot:Dictionary=world.serialize()
 check(world.deserialize(snapshot)==OK and drain(world),"reentrant cohorts save and restore without duplicate actor ownership")
 row.scene.free()
 # A newer command can also arrive while the outer enqueue emits its Stop.
 row=fixture(false);world=row.world;first=row.actors[0];stopped_id=row.ids[0];fired=[false];newest=[]
 first.status_changed.connect(func(message:String):
  if not fired[0] and message.begins_with("Rozkaz gracza"):
   fired[0]=true
   var command:Dictionary=world.make_game_command(Cmd.Kind.STOP,[stopped_id])
   newest.append(command)
   world.execute_game_command(command))
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,row.ids,Vector3i(12,0,12))).accepted==9 and fired[0],"enqueue callback can supersede one actor with a newer Stop")
 check(drain(world) and first.unit_order.kind==Orders.Kind.STOP,"outer enqueue never overwrites nested Stop")
 check(newest.size()==1 and world._last_command_id>=newest[0].id and world.execute_game_command(newest[0]).reason=="duplicate","outer accepted command cannot regress the newer command ID")
 row.scene.free()
 row=fixture(false);world=row.world
 var attackers:Array[WorkerAI]=[row.actors[0],row.actors[1]]
 var attack_ids:Array[int]=[row.ids[0],row.ids[1]]
 for actor:WorkerAI in attackers:actor.role=WorkerAI.Role.KNIGHT
 var spawner:=world.get_enemy_spawner()
 spawner.spawn_cell=Vector3i(10,0,7)
 var enemy:=spawner.spawn_enemy()
 var target_id:int=world.get_entity_id(enemy)
 var removed:Array[bool]=[false]
 attackers[0].status_changed.connect(func(message:String):
  if not removed[0] and message.begins_with("STOP:"):
   removed[0]=true
   enemy.free())
 var reply:Dictionary=world.execute_game_command(world.make_game_command(Cmd.Kind.ATTACK,attack_ids,Vector3i.ZERO,target_id))
 check(removed[0] and reply.get("accepted",-1)==0 and world.resolve_entity(target_id)==null,"removing the target during Stop returns a valid zero-acceptance reply")
 check(attackers[0].unit_order.kind==Orders.Kind.STOP and attackers[1].unit_order.kind==Orders.Kind.AUTO,"no stale target is published and later attackers keep their previous orders")
 row.scene.free()
 row=fixture(false);world=row.world
 attackers=[row.actors[0],row.actors[1],row.actors[2]]
 attack_ids=[row.ids[0],row.ids[1],row.ids[2]]
 for actor:WorkerAI in attackers:actor.role=WorkerAI.Role.KNIGHT
 spawner=world.get_enemy_spawner()
 spawner.spawn_cell=Vector3i(10,0,7)
 enemy=spawner.spawn_enemy()
 target_id=world.get_entity_id(enemy)
 removed=[false]
 var removed_id:int=attack_ids[1]
 attackers[0].status_changed.connect(func(message:String):
  if not removed[0] and message.begins_with("STOP:"):
   removed[0]=true
   world.resolve_entity(removed_id).free())
 reply=world.execute_game_command(world.make_game_command(Cmd.Kind.ATTACK,attack_ids,Vector3i.ZERO,target_id))
 check(removed[0] and reply.get("accepted",-1)==2 and world.resolve_entity(removed_id)==null,"a removed group member is skipped and the reply counts both survivors")
 check(attackers[0].unit_order.target_id==target_id and attackers[2].unit_order.target_id==target_id,"later surviving attacker still receives the same target")
 row.scene.free()
 print("%s: group planning reentrancy (%d checks,%d failures)."%["PASS" if failures==0 else "FAIL",checks,failures])
 quit(0 if failures==0 else 1)
