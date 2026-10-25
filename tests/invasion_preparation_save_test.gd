extends SceneTree
const F=preload("res://tests/task_marker_fixture.gd")
const Rules=preload("res://scripts/system/mode_rules.gd")
const V=preload("res://scripts/system/save_state_validator.gd")
var checks:int=0
var failures:int=0
func _initialize() -> void:call_deferred("run")
func check(ok:bool,message:String) -> void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+message)
func run() -> void:
 var scene:Node3D=F.create(self);current_scene=scene
 var world:VoxelWorldManager=scene.get_node("VoxelWorldManager")
 world.preset=7;world.last_island_seed=12345;world.new_game_mode=Rules.Mode.INVASION
 world.start_game_session()
 var saved:Dictionary=world.serialize();var bytes:PackedByteArray=var_to_bytes(saved)
 check(saved.wave_director.remaining==Rules.INVASION_PREPARATION and saved.spawner.seconds_remaining==saved.wave_director.remaining,"ordinary wave snapshot retains exact authored preparation projection")
 var validation:Error=V.validate(saved)
 check(validation==OK,"ordinary wave preparation snapshot obeys its actual authored rule bound")
 var f=FileAccess.open("res://output/invasion-preparation-save.json",FileAccess.WRITE);f.store_string(JSON.stringify({"preparation":Rules.INVASION_PREPARATION,"interval":saved.spawner.spawn_interval,"remaining":saved.spawner.seconds_remaining,"validation":validation},"  "));f.close()
 if validation==OK:
  check(world.deserialize(saved)==OK,"normal Load accepts preparation snapshot")
  check(world.wave_director.remaining==saved.wave_director.remaining and world.get_enemy_spawner().serialize()==saved.spawner,"normal Load retains exact wave projection and legacy fields")
  check(var_to_bytes(saved)==bytes,"normal Load leaves caller checkpoint unchanged")
  var desync:Dictionary=saved.duplicate(true);desync.spawner.seconds_remaining-=0.5
  check(V.validate(desync)==ERR_FILE_CORRUPT,"independent tampering still rejects mismatched wave projection")
  var excessive:Dictionary=saved.duplicate(true);excessive.spawner.spawn_interval=maxf(300.0,Rules.INVASION_PREPARATION)+0.1
  check(V.validate(excessive)==ERR_FILE_CORRUPT,"wave timer remains bounded by actual authored rule rather than unbounded acceptance")
 var legacy:Dictionary=saved.duplicate(true);legacy.erase("wave_director");legacy.game_session.version=1;legacy.game_session.rules_version=1;legacy.spawner.spawn_interval=300.0;legacy.spawner.seconds_remaining=300.0
 check(V.validate(legacy)==OK and world.deserialize(legacy)==OK,"earlier valid300-second version-one timer remains loadable without fabricated waves")
 check(world.wave_director==null and world.get_enemy_spawner().spawn_interval==300.0,"old timer retains exact value and format")
 legacy.spawner.spawn_interval=300.1
 check(V.validate(legacy)==ERR_FILE_CORRUPT,"legacy version-one timer still rejects anything above300")
 var sandbox:Dictionary=saved.duplicate(true);sandbox.erase("wave_director");sandbox.game_session.mode=Rules.Mode.SANDBOX;sandbox.spawner.spawning_enabled=false;sandbox.spawner.spawn_interval=300.1;sandbox.spawner.seconds_remaining=0.0
 check(V.validate(sandbox)==ERR_FILE_CORRUPT,"Sandbox cannot borrow the wave-specific larger bound")
 scene.free()
 print("%s: authored preparation save bound (%d checks,%d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
