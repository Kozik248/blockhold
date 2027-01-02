extends SceneTree
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
const Native=preload("res://tests/native_window_input.gd")
const Preflight=preload("res://scripts/system/map_start_validator.gd")
var checks:int=0
var failures:int=0
var capture:bool=false
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize()->void:capture=DisplayServer.get_name()!="headless";call_deferred("run")
func wait_ready(world:Node)->void:
 for i in range(4):await process_frame
 var deadline:int=Time.get_ticks_msec()+1200000 # Only a hang guard.
 while (world.is_world_generating() or world.is_world_loading()) and Time.get_ticks_msec()<deadline:await process_frame
 check(not world.is_world_generating() and not world.is_world_loading(),"authored scene finishes ordinary background handoff")
func shot(name:String)->void:
 if capture:
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/"+name+".png")==OK,"actual custom map image saved")
func run()->void:
 var scene:Node=load("res://scenes/main.tscn").instantiate();var world:Node=scene.get_node("VoxelWorldManager")
 check(world.has_method("configure_authored_map"),"world exposes validated pre-tree custom map configuration")
 if not world.has_method("configure_authored_map"):scene.free();finish();return
 var raw:=PackedByteArray();raw.resize(Grid.VOLUME)
 for x in range(48,57):
  for z in range(48,57):raw[Grid.index_of(Vector3i(x,20,z))]=2
 var definition:Dictionary={"title":"Wyspa próbna","crystal":[52,20,52],"spawns":[[50,20,52],[54,20,52],[52,20,50],[52,20,54]],"trees":[[49,20,49]],"fiber_plants":[[55,20,49]],"anchors":[[52,20,52]],"enemy_spawn":[55,20,55]}
 var terrain:PackedByteArray=raw.duplicate();var original:Dictionary=definition.duplicate(true)
 check(world.configure_authored_map(raw,definition)==OK,"valid terrain and exact map markers configure before scene attachment")
 raw.fill(0);definition.spawns.clear();world.island_seed=77;world.enable_controls=false
 change_scene_to_node(scene)
 await wait_ready(world)
 var flow:Node=scene.get_node("GameFlowManager")
 check(world.game_session.active and flow.state==flow.State.RUNNING,"actual generation completion starts a normal validated session")
 if not world.game_session.active:await shot("custom-map-start-failed");finish();return
 flow.pause_game()
 var threat_status := scene.get_node("HUD/Panel/Text/ThreatStatus") as Label
 var worker_status := scene.get_node("HUD/Panel/Text/WorkerStatus") as Label
 check(threat_status.text.contains("Mapa autorska · Wyspa próbna") and not worker_status.text.contains("seed "),"actual authored HUD displays the map title without a procedural seed")
 var crystal:Node=world.get_home_crystal()
 check(crystal.get_node_or_null("CrystalTop") is MeshInstance3D and crystal.get_node("CrystalTop").is_visible_in_tree() and crystal.get_node("CrystalBottom").is_visible_in_tree() and crystal.get_node("GoldBase").is_visible_in_tree(),"actual authored scene displays existing crystal meshes at startup")
 check(crystal.global_position==world.to_global(Vector3(world.base_cell)+Vector3(0.5,1.0,0.5)),"visible crystal is placed at authored home location")
 check(world.voxels==terrain and world.base_cell==Vector3i(52,20,52),"caller mutations cannot alter authored runtime terrain or crystal")
 var cells:Array=[]
 for worker:Node in world.get_workers():cells.append(worker.current_cell)
 check(cells.size()==4 and cells.has(Vector3i(50,20,52)) and cells.has(Vector3i(54,20,52)) and cells.has(Vector3i(52,20,50)) and cells.has(Vector3i(52,20,54)),"four real workers occupy exact authored starts instead of procedural neighbors")
 check(world.get_trees().size()==2 and world.get_enemy_spawner().spawn_cell==Vector3i(55,20,55),"only authored tree/fiber and enemy entry are instantiated")
 check(Preflight.inspect_start(world).valid,"real runtime graph proves normal civilian and first-resource access")
 check(world.configure_authored_map(terrain,original)!=OK,"attached scene cannot replace authoring source outside startup transaction")
 if capture:
  flow.get_node("PauseMenu").hide()
  var camera:Node=scene.get_node("CameraBase")
  camera.set_view(world.to_global(Vector3(world.base_cell)+Vector3(0.5,0,0.5)),40.0,-40.0,32.0,true)
  for i in range(4):await process_frame
 await shot("custom-map-runtime")
 if capture:flow.get_node("PauseMenu").show()
 var manager:Node=root.get_node("SaveManager")
 check(manager.select_slot(2) and manager.save_game(world)==OK,"actual isolated compressed Save accepts authored map")
 var saved:Dictionary=manager.read_save().data.world
 check(saved.has("authored_map") and saved.authored_map.terrain==terrain and saved.authored_map.definition==original,"checkpoint stores original authoring source separately from mutable current world")
 var summary:Dictionary=manager.slot_summary(2)
 check(summary.error==OK and summary.get("authored_map_title")==original.title,"validated save summary identifies the original authored map")
 flow.save_options.open_details()
 for i in range(2):await process_frame
 var details:String=flow.save_options.details_label.text
 check(details.contains("Sandbox ·") and details.contains("Mapa autorska · Wyspa próbna") and not details.contains("seed "),"actual Sandbox save details identify the authored map without a procedural seed label")
 await shot("custom-map-save-details")
 flow.save_options.close_details()
 var actor:Node=world.get_workers()[0]
 for key:String in ["version","terrain","definition"]:
  var broken:Dictionary=saved.duplicate(true);broken.authored_map[key]=false
  check(world.deserialize(broken)==ERR_FILE_CORRUPT and is_instance_valid(actor) and world.voxels==terrain,"corrupt original map source is rejected before live world teardown")
 world.authored_map={}
 world._show_threat_status()
 check(not threat_status.text.contains("Mapa autorska"),"HUD without authored source omits the map title")
 check(manager.load_game(world)==OK,"ordinary compressed Load restores authored map session")
 while world.is_world_loading():await process_frame
 check(world.authored_map.terrain==terrain and world.authored_map.definition==original,"Load retains original source needed by restart")
 check(threat_status.text.contains("Mapa autorska · Wyspa próbna"),"compressed Load publishes the restored authored map title in the paused HUD")
 check(world.get_home_crystal().get_node("CrystalTop").is_visible_in_tree(),"compressed Load retains visible home crystal instance")
 world.get_home_crystal().take_damage(10000)
 check(flow.state==flow.State.GAME_OVER,"authored crystal defeat exposes ordinary Restart")
 flow.restart_game()
 for i in range(4):await process_frame
 world=current_scene.get_node("VoxelWorldManager");await wait_ready(world)
 check(world.game_session.active and world.voxels==terrain and world.authored_map.definition==original,"actual scene restart reproduces authored source rather than procedural island")
 check(world.get_home_crystal().get_node("CrystalTop").is_visible_in_tree(),"actual restart retains visible home crystal instance")
 current_scene.get_node("GameFlowManager").pause_game()
 var legacy:Dictionary=world.serialize();legacy.erase("authored_map")
 check(world.deserialize(legacy)==OK and world.authored_map.is_empty(),"legacy checkpoint without optional authoring source remains loadable")
 paused=false;current_scene.queue_free();current_scene=null
 for i in range(3):await process_frame
 var invalid_scene:Node=load("res://scenes/main.tscn").instantiate();var invalid_world:Node=invalid_scene.get_node("VoxelWorldManager")
 var barren:Dictionary=original.duplicate(true);barren.trees=[];barren.fiber_plants=[]
 check(invalid_world.configure_authored_map(terrain,barren)==OK,"structurally sound barren map reaches real resource preflight")
 change_scene_to_node(invalid_scene);await wait_ready(invalid_world)
 var invalid_flow:Node=invalid_scene.get_node("GameFlowManager")
 check(not invalid_world.game_session.active and invalid_flow.state==invalid_flow.State.LOADING and invalid_flow.get_node("LoadingScreen/Center/Content/MainMenu").visible,"unplayable authored start remains blocked with an exit")
 await shot("custom-map-preflight-error")
 if capture:
  var settings:Node=root.get_node("SettingsManager");var previous:Dictionary=settings.get_settings()
  for factor:float in [0.75,1.0,1.25,1.5]:
   var values:Dictionary=previous.duplicate(true);values.ui_scale=factor
   check(settings.apply_settings(values,false)==OK,"supported failed-map loading scale applies")
   for i in range(4):await process_frame
   for name:String in ["Title","Status","MainMenu"]:
    var control:Control=invalid_flow.get_node("LoadingScreen/Center/Content/"+name)
    check(root.get_visible_rect().encloses(control.get_global_rect()),"failed-map text and exit fit supported viewport scale")
   await shot("custom-map-error-"+str(int(factor*100)))
  var button:Button=invalid_flow.get_node("LoadingScreen/Center/Content/MainMenu")
  root.grab_focus();await process_frame
  var target:Dictionary=Native.route(button.get_viewport(),button.get_global_rect().get_center())
  Native.warp(target);Native.motion(target);await process_frame
  for pressed:bool in [true,false]:Native.button(target,pressed);await process_frame;await physics_frame
  settings.apply_settings(previous,false)
 else:invalid_flow.return_to_menu()
 for i in range(4):await process_frame
 check(current_scene.scene_file_path=="res://scenes/main_menu.tscn" and not paused,"failed custom map returns to usable menu")
 finish()
func finish()->void:
 paused=false
 print("%s: authored map runtime session (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
