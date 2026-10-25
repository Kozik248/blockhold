extends Node
## Autoload used only by the separate instrumented export pack.
var checks := 0
var failures := 0
var report_path := ""
var profile := ""
var facts:Dictionary = {}
func check(value:bool,text:String) -> bool:
 checks += 1
 if not value:
  failures += 1
  printerr("FAIL: "+text)
 return value
func _ready() -> void:
 process_mode = Node.PROCESS_MODE_ALWAYS
 var args := OS.get_cmdline_user_args()
 for index in range(args.size()-1):
  if args[index] == "--smoke-profile":profile = args[index+1]
  if args[index] == "--smoke-report":report_path = args[index+1]
 var expected := profile.replace("\\","/").trim_suffix("/").to_lower()
 var actual := OS.get_user_data_dir().replace("\\","/").to_lower()
 if expected.is_empty() or report_path.is_empty() or not actual.begins_with(expected+"/"):
  printerr("FAIL: exported smoke requires its isolated user-data profile")
  get_tree().quit(2)
  return
 facts.user_data_dir = OS.get_user_data_dir()
 facts.engine_version = Engine.get_version_info().string
 facts.editor_feature = OS.has_feature("editor")
 facts.display_driver = DisplayServer.get_name()
 facts.rendering_method = RenderingServer.get_current_rendering_method()
 facts.application_version = str(ProjectSettings.get_setting("application/config/version",""))
 call_deferred("run")
func wait_world() -> Node:
 var tree := get_tree()
 for frame in range(3):await tree.process_frame
 var scene := tree.current_scene
 if not check(scene != null and scene.has_node("VoxelWorldManager"),"exported Start loads actual game scene"):return null
 var world := scene.get_node("VoxelWorldManager")
 var deadline := Time.get_ticks_msec()+120000
 while (world.is_world_generating() or world.is_world_loading() or not world.game_session.active) and Time.get_ticks_msec() < deadline:await tree.process_frame
 if not check(world.game_session.active and not world.is_world_generating() and not world.is_world_loading(),"exported background generation and navigation complete"):return null
 await tree.physics_frame
 await tree.process_frame
 return world
func run() -> void:
 var tree := get_tree()
 for frame in range(4):await tree.process_frame
 check(not OS.has_feature("editor") and not Engine.is_editor_hint(),"actual release template runs without editor")
 check(OS.has_feature("blockhold_export_smoke"),"instrumentation is confined to the smoke export feature")
 check(not DirAccess.dir_exists_absolute("res://tests") and not DirAccess.dir_exists_absolute("res://tools") and not DirAccess.dir_exists_absolute("res://output"),"runtime pack contains no test tree, authoring tools or workspace outputs")
 var economy:Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/economy_catalog.json"))
 if not check(economy is Dictionary and economy.resources.size() == 25 and economy.recipes.size() == 20,"actual plain JSON economy survives export filters"):
  finish();return
 facts.resources = economy.resources.size()
 facts.recipes = economy.recipes.size()
 var menu := tree.current_scene
 if not check(menu != null and menu.has_node("Center/Card/Content/Spacer/WorldSeed/Input"),"exported normal menu includes current seed controls"):
  finish();return
 var input:LineEdit = menu.get_node("Center/Card/Content/Spacer/WorldSeed/Input")
 if not facts.application_version.is_empty():
  check(menu.has_node("Center/Card/Content/Version") and menu.get_node("Center/Card/Content/Version").text=="Wersja "+facts.application_version,"actual release menu displays its packaged application version")
 input.text = "0"
 menu.start_game()
 check(tree.current_scene == menu and not menu._switching and menu.get_node("Center/Card/Content/Spacer/Error").visible,"release code rejects invalid seed without switching")
 if not check(menu.has_node("Center/Card/Content/MapLayout"),"actual release menu includes packaged map profiles"):
  finish();return
 var layout:OptionButton=menu.get_node("Center/Card/Content/MapLayout")
 check(layout.item_count==3 and layout.get_item_metadata(layout.selected)=="single.v1","release defaults to the preserved single-island layout")
 layout.select(1)
 input.text = "424242"
 menu.start_game()
 var world := await wait_world()
 if world == null:finish();return
 check(world.last_island_seed == 424242 and world.game_session.seed_value == 424242 and world.game_session.mode == 0,"actual exported new game uses selected seed and Sandbox")
 check(world.get_workers().size() == 4 and world.get_home_crystal() != null,"exported scenes create real civilians and crystal")
 check(world.map_layout=="archipelago.v1" and world.island_anchors.size()==20,"packaged authored profile generates five anchored islands")
 facts.map_layout=world.map_layout
 facts.map_anchors=world.island_anchors.size()
 if DisplayServer.get_name()!="headless":
  tree.current_scene.get_node("CameraBase").set_view(world.to_global(Vector3(64,30,64)),0,-55,170,true)
  tree.current_scene.get_node("MainHUD").hide();tree.current_scene.get_node("HUD").hide()
  for frame:int in range(4):await tree.process_frame
  await RenderingServer.frame_post_draw
  check(tree.root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-archipelago.png")==OK,"actual standalone renderer captures unobstructed five-island world")
  tree.current_scene.get_node("MainHUD").show();tree.current_scene.get_node("HUD").show()
 facts.seed = world.last_island_seed
 facts.workers = world.get_workers().size()
 var flow := tree.current_scene.get_node("GameFlowManager")
 check(flow.pause_game() and tree.paused,"normal exported flow pauses actual world")
 var manager := tree.root.get_node("SaveManager")
 flow.save_options.slot_option.select(2)
 flow.save_options.slot_option.item_selected.emit(2)
 check(manager.active_slot == 2 and manager.set_slot_name(2,"Zamek eksportowy") == OK,"exported slot control persists real selection and name")
 var original_health:int = world.get_workers()[0].health
 var error:int
 if DisplayServer.get_name() == "headless":flow.save_game()
 else:await flow.save_game_with_preview()
 error = manager.last_error
 check(error == OK and manager.has_save(),"exported save action writes through production flow and transaction")
 check(not flow._load.disabled and flow.save_options.slot_option.selected == 2,"exported save flow refreshes real slot and Load availability")
 facts.slot = manager.active_slot
 var summary:Dictionary = manager.slot_summary(2)
 check(summary.error == OK and summary.seed == 424242 and summary.map_layout=="archipelago.v1" and summary.name == "Zamek eksportowy","exported saved details validate actual checkpoint")
 if DisplayServer.get_name() != "headless":
  check(not summary.preview_png.is_empty(),"real exported renderer captures world thumbnail")
  await RenderingServer.frame_post_draw
  check(tree.root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-game.png") == OK,"actual release renderer evidence captured")
 world.get_workers()[0].health = 47
 world.map_layout="single.v1"
 check(manager.load_game(world) == OK and world.get_workers()[0].health == original_health and world.last_island_seed == 424242 and world.map_layout=="archipelago.v1","exported Load restores actual civilians, seed and map profile")
 var before := FileAccess.get_file_as_bytes(manager.PREFERENCES)
 manager._autosave_elapsed = 17.0
 var enabled:bool = manager.autosave_enabled
 check(DirAccess.make_dir_absolute(manager.PREFERENCES+".tmp") == OK,"isolated real temporary preference destination blocked")
 error = manager.set_autosave(not enabled)
 check(error != OK and manager.autosave_enabled == enabled and manager._autosave_elapsed == 17.0 and FileAccess.get_file_as_bytes(manager.PREFERENCES) == before,"release runtime preserves original preferences and timer on actual write failure")
 check(DirAccess.remove_absolute(manager.PREFERENCES+".tmp") == OK and manager.set_autosave(not enabled) == OK,"release runtime retries successfully after destination recovers")
 flow.return_to_menu()
 for frame in range(4):await tree.process_frame
 check(not tree.paused and tree.current_scene.has_node("Center/Card/Content/Spacer/WorldSeed/Input"),"exported game returns to playable normal menu")
 menu=tree.current_scene
 if not check(menu.has_node("Center/Card/Content/MapLayout"),"returned release menu retains map selector"):
  finish();return
 layout=menu.get_node("Center/Card/Content/MapLayout")
 check(layout.get_item_metadata(layout.selected)=="single.v1","new normal title retains original default layout")
 menu.get_node("Center/Card/Content/Spacer/WorldSeed/Input").text="12345"
 menu.start_game()
 world=await wait_world()
 if world==null:finish();return
 check(world.map_layout=="single.v1" and world.last_island_seed==12345 and world.island_anchors.size()==4,"same release also generates actual unchanged single-island branch")
 facts.legacy_layout=world.map_layout
 facts.legacy_seed=world.last_island_seed
 facts.legacy_anchors=world.island_anchors.size()
 flow=tree.current_scene.get_node("GameFlowManager")
 flow.return_to_menu()
 for frame:int in range(4):await tree.process_frame
 menu=tree.current_scene
 layout=menu.get_node("Center/Card/Content/MapLayout")
 check(layout.item_count==3 and layout.get_item_metadata(2)=="siege.v1","actual packaged menu exposes third siege profile")
 layout.select(2)
 menu.get_node("Center/Card/Content/Spacer/WorldSeed/Input").text="12345"
 menu.start_game()
 world=await wait_world()
 if world==null:finish();return
 check(world.map_layout=="siege.v1" and world.last_island_seed==12345 and world.island_anchors.size()==12 and world.base_cell.x<48,"same executable generates actual western siege settlement and twelve anchors")
 facts.siege_layout=world.map_layout
 facts.siege_seed=world.last_island_seed
 facts.siege_anchors=world.island_anchors.size()
 var siege_terrain:PackedByteArray=world.voxels.duplicate()
 flow=tree.current_scene.get_node("GameFlowManager")
 check(flow.pause_game(),"actual siege session pauses through normal flow")
 check(manager.select_slot(1),"separate isolated manual slot selected for siege checkpoint")
 check(manager.save_game(world)==OK and manager.slot_summary(1).map_layout=="siege.v1","release compressed save validates actual siege identity")
 world.map_layout="single.v1"
 check(manager.load_game(world)==OK and world.map_layout=="siege.v1","release Load restores selected siege profile")
 var load_deadline:int=Time.get_ticks_msec()+120000
 while world.is_world_loading() and Time.get_ticks_msec()<load_deadline:await tree.process_frame
 check(not world.is_world_loading() and world.voxels==siege_terrain,"release Load preserves complete siege terrain and collision loading")
 if DisplayServer.get_name()!="headless":
  tree.current_scene.get_node("CameraBase").set_view(world.to_global(Vector3(64,30,64)),0,-55,170,true)
  tree.current_scene.get_node("MainHUD").hide();tree.current_scene.get_node("HUD").hide()
  for frame:int in range(4):await tree.process_frame
  await RenderingServer.frame_post_draw
  check(tree.root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-siege.png")==OK,"standalone renderer captures actual connected plateaus and bottleneck")
 world.get_home_crystal().take_damage(10000)
 check(flow.state==flow.State.GAME_OVER,"real crystal defeat exposes exported siege restart")
 flow.restart_game()
 world=await wait_world()
 if world==null:finish();return
 check(world.map_layout=="siege.v1" and world.last_island_seed==12345 and world.voxels==siege_terrain,"actual release restart reproduces complete siege profile and terrain")
 finish()
func finish() -> void:
 var result := {"passed":failures == 0,"checks":checks,"failures":failures,"facts":facts,"instrumented_pack_only":true}
 var file := FileAccess.open(report_path,FileAccess.WRITE)
 if file == null:
  printerr("FAIL: cannot write exported runtime smoke evidence")
  get_tree().quit(2);return
 file.store_string(JSON.stringify(result,"\t"))
 file.flush()
 var error := file.get_error()
 file.close()
 if error != OK:
  printerr("FAIL: exported smoke evidence flush failed")
  get_tree().quit(2);return
 print("%s: exported runtime smoke (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
 get_tree().quit(0 if failures == 0 else 1)
