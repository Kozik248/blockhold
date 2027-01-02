extends SceneTree
const F=preload("res://tests/task_marker_fixture.gd")
const Data=preload("res://tests/archer_fixture.gd")
var _fixture:Variant=Data
var _ranged_role:int=WorkerAI.Role.ARCHER
var _paid_materials:Array[int]=[35,33,36]
const C=preload("res://scripts/economy/block_catalog.gd")
const Cmd=preload("res://scripts/system/game_command.gd")
const V=preload("res://scripts/system/save_state_validator.gd")
var checks:int=0
var failures:int=0
func _initialize() -> void:call_deferred("run")
func check(ok:bool,message:String) -> bool:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+message)
 return ok
func until(condition:Callable,seconds:float) -> bool:
 var last_tick:int=Engine.get_physics_frames()+ceili(seconds*Engine.physics_ticks_per_second)
 while not condition.call() and Engine.get_physics_frames()<last_tick:await physics_frame
 return condition.call()
func finish(scene:Node) -> void:
 current_scene=null;scene.free();await process_frame
 print("%s: hold ranged physical round (%d checks,%d failures)."%["PASS"if failures==0 else"FAIL",checks,failures]);quit(0 if failures==0 else 1)
func run() -> void:
 var scene:Node3D=F.create(self,true);current_scene=scene
 var world:VoxelWorldManager=scene.get_node("VoxelWorldManager")
 check(_fixture.install(),"optional authored ranged fixture installs; shipped data unchanged")
 var rack:WeaponRack=world.get_weapon_rack();rack.cell=Vector3i(7,0,3);rack.set_active(true)
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.SET_RACK_LOADOUT,[],Vector3i.ZERO,world.get_entity_id(rack),0,{"key":_fixture.KEY})).accepted==1,"ordinary command selects authored single physical round kit")
 var materials:Array[int]=_paid_materials.duplicate();var paid:Array[int]=[]
 for index:int in range(3):
  var cell:Vector3i=Vector3i(3+index*3,0,6);world._register_block(cell,C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
 F.sync(world)
 for index:int in range(3):
  var body:Node3D=world.deposit_resource(materials[index] as C.BlockType,Vector3i(3+index*3,0,6));paid.append(body.resource_id)
 var actor:WorkerAI=world.get_workers()[0];actor.autonomy_enabled=true
 if not check(await until(func():return rack.has_equipment(),40.0),"real logistics supplies three original physical parts"):await finish(scene);return
 check(world.execute_game_command(world.make_rearm_command(actor,rack)).accepted==1,"ordinary Rearm reserves actual ranged kit")
 if not check(await until(func():return actor.role==_ranged_role,25.0),"native actor physically equips paid bow/head/arrow"):await finish(scene);return
 var id:int=world.get_entity_id(actor);var spot:Vector3i=Vector3i(5,0,7)
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,[id],spot)).accepted==1,"ordinary Move stages paid ranged class")
 if not check(await until(func():return actor.current_cell==spot and not actor.is_moving,20.0),"actual ranged hold position reached"):await finish(scene);return
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.HOLD_POSITION,[id])).accepted==1,"ordinary Hold accepts implemented ranged military")
 var origin:Vector3=actor.global_position
 var spawner:EnemySpawner=world.get_enemy_spawner();spawner.spawn_cell=Vector3i(15,0,7)
 var far:EnemyAI=spawner.spawn_enemy();far.set_physics_process(false)
 for frame:int in range(100):await physics_frame
 check(not actor.is_moving and actor.global_position.distance_to(origin)<0.04 and world.projectiles.count()==0 and actor.Loadout.ammunition_count(actor._equipment_loadout)==1,"Hold does not pursue out-of-range target or allocate a free arrow")
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.SET_AUTOMATIC_TARGETING,[id],Vector3i.ZERO,0,0,{"enabled":false})).accepted==1,"ordinary preference suppresses new held acquisition")
 spawner.spawn_cell=Vector3i(10,0,7);var near:EnemyAI=spawner.spawn_enemy();near.set_physics_process(false)
 for frame:int in range(90):await physics_frame
 check(actor.Loadout.ammunition_count(actor._equipment_loadout)==1 and world.projectiles.count()==0 and near.health==near.max_health,"disabled new targets keeps adjacent-range held ranged actor loaded")
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.SET_AUTOMATIC_TARGETING,[id],Vector3i.ZERO,0,0,{"enabled":true})).accepted==1,"ordinary preference reenables held acquisition")
 if not check(await until(func():return world.projectiles.count()==1,4.0),"Hold fires the actually delivered round inside current weapon range"):await finish(scene);return
 var projectile:Dictionary=world.projectiles.serialize()[0]
 check(projectile.resource_id==paid[2] and actor.Loadout.ammunition_count(actor._equipment_loadout)==0,"one original round transfers from held actor to flight")
 check(actor.global_position.distance_to(origin)<0.04 and not actor.is_moving,"real launch leaves held capsule at original physical anchor")
 check(await until(func():return world.projectiles.count()==0,5.0) and is_equal_approx(near.health,72.5),"normal authored projectile applies7.5 once without a melee grant")
 for frame:int in range(70):await physics_frame
 check(actor.unit_order.kind==6 and actor.role==_ranged_role and not actor.is_moving and far.health==far.max_health,"empty ammunition preserves held class without pursuing other target")
 var saved:Dictionary=world.serialize();var bytes:PackedByteArray=var_to_bytes(saved)
 check(V.validate(saved)==OK and world.deserialize(saved)==OK and var_to_bytes(saved)==bytes,"empty held ranged state roundtrips without refilling or caller mutation")
 actor=world.resolve_entity(id)
 check(actor.unit_order.kind==6 and actor.Loadout.ammunition_count(actor._equipment_loadout)==0 and actor.get_equipment_loadout().items.size()==2,"Load restores Hold plus only original durable gear")
 await finish(scene)
