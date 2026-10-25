extends SceneTree
const F=preload("res://tests/task_marker_fixture.gd")
const Session=preload("res://scripts/system/game_session.gd")
const Wave=preload("res://scripts/combat/wave_director.gd")
const Rules=preload("res://scripts/system/mode_rules.gd")
const V=preload("res://scripts/system/save_state_validator.gd")
var checks:int=0
var failures:int=0
func _initialize() -> void:call_deferred("run")
func check(ok:bool,message:String) -> bool:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+message)
 return ok
func until(condition:Callable,seconds:float) -> bool:
 var deadline:int=Time.get_ticks_msec()+int(seconds*1000)
 while not condition.call() and Time.get_ticks_msec()<deadline:await process_frame
 return condition.call()
func finish(scene:Node) -> void:
 current_scene=null;scene.free();await process_frame
 print("%s: profiled world save contract (%d checks,%d failures)."%["PASS"if failures==0 else"FAIL",checks,failures]);quit(0 if failures==0 else 1)
func run() -> void:
 var scene:Node3D=F.create(self);current_scene=scene
 var world:VoxelWorldManager=scene.get_node("VoxelWorldManager");world.preset=7;world.last_island_seed=42;world.new_game_mode=Rules.Mode.INVASION;world.start_game_session()
 var standard:Dictionary=world.serialize()
 if not check(V.validate(standard)==OK,"controlled standard world with old session2/director1 is valid before profile extension"):await finish(scene);return
 var session=Session.new();session.call("start",Rules.Mode.INVASION,42,"training.v1")
 var director=Wave.new();director.call("start","training.v1")
 var training:Dictionary=standard.duplicate(true);training.game_session=session.serialize();training.wave_director=director.serialize();training.spawner.spawn_interval=900.0;training.spawner.seconds_remaining=900.0
 if not check(V.validate(training)==OK,"registered training session/director and legacy900s projection validate together"):await finish(scene);return
 var caller:PackedByteArray=var_to_bytes(training)
 check(world.deserialize(training)==OK,"normal Load accepts correctly registered training world")
 check(await until(func():return not world.is_world_loading(),45.0),"training world completes ordinary restoration")
 check(var_to_bytes(training)==caller and world.game_session.get("rule_profile")=="training.v1" and world.wave_director.get("rule_profile")=="training.v1","Load preserves caller bytes and exact session/director profile")
 check(world.get("new_game_rule_profile")=="training.v1","restored profile becomes next restart configuration")
 var live:Dictionary=world.serialize();var live_bytes:PackedByteArray=var_to_bytes(live)
 var actor:WorkerAI=world.get_workers()[0]
 var mismatch:Dictionary=training.duplicate(true);mismatch.wave_director=standard.wave_director.duplicate(true);mismatch.spawner.spawn_interval=300.0;mismatch.spawner.seconds_remaining=300.0
 check(Session.valid(mismatch.game_session) and Wave.valid(mismatch.wave_director),"mismatch components are individually valid before outer coupling check")
 check(world.deserialize(mismatch)==ERR_FILE_CORRUPT and is_instance_valid(actor) and var_to_bytes(world.serialize())==live_bytes,"valid components with different profiles reject before tearing down live state")
 mismatch=training.duplicate(true);mismatch.game_session=standard.game_session.duplicate(true)
 check(world.deserialize(mismatch)==ERR_FILE_CORRUPT and is_instance_valid(actor),"old standard session cannot carry training director")
 mismatch=training.duplicate(true);mismatch.spawner.seconds_remaining-=1.0
 check(world.deserialize(mismatch)==ERR_FILE_CORRUPT and is_instance_valid(actor),"registered profile retains exact timer projection equality")
 mismatch=training.duplicate(true);mismatch.spawner.spawn_interval=901.0;mismatch.spawner.seconds_remaining=901.0;mismatch.wave_director.remaining=901.0
 check(world.deserialize(mismatch)==ERR_FILE_CORRUPT and is_instance_valid(actor),"registered training cap cannot be expanded by raw saved numbers")
 mismatch=training.duplicate(true);mismatch.game_session.rule_profile="future.v1";mismatch.wave_director.rule_profile="future.v1"
 check(world.deserialize(mismatch)==ERR_FILE_CORRUPT and is_instance_valid(actor),"unknown matched profile IDs reject before mutation")
 check(world.deserialize(standard)==OK and await until(func():return not world.is_world_loading(),45.0),"normal Load still accepts original old standard snapshot")
 check(world.game_session.serialize().version==2 and world.wave_director.serialize().version==1 and world.get("new_game_rule_profile")=="standard.v1","loading old standard clears previous training restart selection")
 check(world.serialize().game_session==standard.game_session and world.serialize().wave_director==standard.wave_director,"standard DTO shapes and original300s remain exact")
 world.set("new_game_rule_profile","training.v1");world.start_game_session()
 check(world.game_session.get("rule_profile")=="training.v1" and world.wave_director.remaining==900.0 and world.get_enemy_spawner().spawn_interval==900.0,"configured new session selects training registry and matching projection")
 check(V.validate(world.serialize())==OK,"configured training start produces coherent ordinary save")
 await finish(scene)
