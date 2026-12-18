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
 await smoke_map_presets(menu)
 await smoke_terrain_editor(menu)
 await smoke_brush(menu)
 await smoke_spatial_sculpt(menu)
 await smoke_spatial_markers(menu)
 await smoke_spatial_brush_feedback(menu)
 await smoke_spatial_object_preview(menu)
 await smoke_map_history_shortcuts(menu)
 await smoke_material_sampler(menu)
 await smoke_map_browser(menu)
 await smoke_editor_playtest(menu)
 await smoke_authored_failure_feedback(tree.current_scene)
 await smoke_project_rules(tree.current_scene)
 await smoke_generated_project(tree.current_scene)
 await smoke_biome_project(tree.current_scene)
 await smoke_authored_start_view(tree.current_scene)
 menu=tree.current_scene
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
 smoke_library(world)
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
  var pause_was_visible:bool=flow._pause_menu.visible
  flow._pause_menu.hide()
  tree.current_scene.get_node("MainHUD").hide();tree.current_scene.get_node("HUD").hide()
  for frame:int in range(4):await tree.process_frame
  await RenderingServer.frame_post_draw
  check(not flow._pause_menu.visible and not tree.current_scene.get_node("MainHUD").visible and not tree.current_scene.get_node("HUD").visible,"standalone map capture explicitly hides pause and HUD overlays")
  check(tree.root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-siege.png")==OK,"standalone renderer captures actual connected plateaus and bottleneck")
  tree.current_scene.get_node("MainHUD").show();tree.current_scene.get_node("HUD").show()
  flow._pause_menu.visible=pause_was_visible
 world.get_home_crystal().take_damage(10000)
 check(flow.state==flow.State.GAME_OVER,"real crystal defeat exposes exported siege restart")
 var result_load:=flow.get_node("GameOverScreen/Center/Card/Content/Load") as Button
 check(result_load.is_visible_in_tree() and not result_load.disabled,"exported result offers the selected checkpoint")
 result_load.pressed.emit()
 check(flow.state==flow.State.PAUSED and world.game_session.status==0 and tree.paused,"exported result restores active checkpoint into pause")
 load_deadline=Time.get_ticks_msec()+120000
 while world.is_world_loading() and Time.get_ticks_msec()<load_deadline:await tree.process_frame
 check(not world.is_world_loading() and world.voxels==siege_terrain,"result-screen load restores the exported terrain")
 world.get_home_crystal().take_damage(10000)
 check(flow.state==flow.State.GAME_OVER,"restored siege can end again and exposes restart")
 flow.restart_game()
 world=await wait_world()
 if world==null:finish();return
 check(world.map_layout=="siege.v1" and world.last_island_seed==12345 and world.voxels==siege_terrain,"actual release restart reproduces complete siege profile and terrain")
 flow=tree.current_scene.get_node("GameFlowManager")
 flow.return_to_menu()
 for frame:int in range(4):await tree.process_frame
 menu=tree.current_scene
 menu._mode.select(1);menu._mode.item_selected.emit(1)
 var training:OptionButton=menu.get_node("Center/Card/Content/InvasionProfile")
 if not check(training.visible and training.item_count==2,"actual exported Invasion menu exposes registered profiles"):finish();return
 training.select(1);training.item_selected.emit(1)
 check(training.get_item_metadata(training.selected)=="training.v1" and menu._mode_description.text.contains("15"),"standalone Training selection describes own fifteen-minute preparation")
 menu._layout.select(2);menu._seed_input.text="12345"
 if DisplayServer.get_name()!="headless":
  for frame:int in range(3):await tree.process_frame
  await RenderingServer.frame_post_draw
  check(tree.root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-training-menu.png")==OK,"actual standalone Training chooser captured")
 menu.start_game();world=await wait_world()
 if world==null:finish();return
 check(world.game_session.mode==1 and world.game_session.rule_profile=="training.v1" and world.wave_director.rule_profile=="training.v1","actual release Start transfers Training to both session and waves")
 check(is_equal_approx(world.game_session.elapsed_seconds+world.wave_director.remaining,900.0),"release Training uses coherent registered preparation")
 check(world.new_game_rule_profile=="training.v1" and world.map_layout=="siege.v1" and world.last_island_seed==12345,"release new-game identity keeps profile, map and seed")
 facts.training_start_profile=world.game_session.rule_profile
 var original_ids:Array[int]=[]
 for actor in world.get_workers():original_ids.append(world.get_entity_id(actor))
 original_ids.sort()
 flow=tree.current_scene.get_node("GameFlowManager")
 check(flow.pause_game() and manager.select_slot(3),"release pauses Training and selects separate isolated slot")
 check(manager.save_game(world)==OK and manager.slot_summary(3).get("rule_profile")=="training.v1","actual compressed Training slot preserves verified profile")
 flow.save_options.open_details();await tree.process_frame
 check(flow.save_options.details_label.text.contains("Profil: Trening\nFala 1/3 za ")
  and flow.save_options.details_label.text.contains("liczba wrogów: 1"),"standalone slot details show Training and the saved first wave forecast")
 if DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw
  check(tree.root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-training-details.png")==OK,"actual standalone Training details captured")
 flow.save_options.close_details();flow.return_to_menu()
 for frame:int in range(4):await tree.process_frame
 menu=tree.current_scene
 check(menu._mode.selected==0 and not menu._profile.visible,"standalone returned menu defaults to Sandbox")
 menu.load_game();world=await wait_world()
 if world==null:finish();return
 var restored_ids:Array[int]=[]
 for actor in world.get_workers():restored_ids.append(world.get_entity_id(actor))
 restored_ids.sort()
 check(restored_ids==original_ids,"release menu Load preserves exact saved civilian identities")
 check(world.game_session.rule_profile=="training.v1" and world.new_game_rule_profile=="training.v1" and world.map_layout=="siege.v1" and world.last_island_seed==12345,"standalone menu Load restores Training independently of default menu mode")
 check(not manager.has_pending_load(),"release consumes pending Training slot exactly once")
 facts.training_loaded_profile=world.game_session.rule_profile
 var guide = tree.current_scene.get_node("MainHUD").first_game_panel
 var previous_step: int = world.tutorial_progress.step
 var previous_collapsed: bool = world.tutorial_progress.collapsed
 world.tutorial_progress.step = 4
 world.tutorial_progress.collapsed = false
 guide.refresh(world)
 check(guide.instruction.is_visible_in_tree() and guide.instruction.text.contains("Trening · Wrogowie w kolejnych falach: 1 / 2 / 3"),
  "standalone guide shows the restored Training wave counts")
 if DisplayServer.get_name() != "headless":
  for frame in range(3): await tree.process_frame
  await RenderingServer.frame_post_draw
  check(tree.root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-training-guide.png")==OK,
   "capture the Training guide after loading the packaged game")
 world.tutorial_progress.step = previous_step
 world.tutorial_progress.collapsed = previous_collapsed
 guide.refresh(world)
 flow=tree.current_scene.get_node("GameFlowManager")
 flow.restart_game();world=await wait_world()
 if world==null:finish();return
 check(world.game_session.rule_profile=="training.v1" and world.map_layout=="siege.v1" and world.last_island_seed==12345,"standalone Restart after Load retains Training identity")
 check(is_equal_approx(world.game_session.elapsed_seconds+world.wave_director.remaining,900.0),"release restarted Training owns fresh coherent clock")
 world._show_threat_status()
 check(tree.current_scene.get_node("HUD/Panel/Text/ThreatStatus").text.contains("Invasion / Trening"),"actual standalone HUD identifies Training")
 facts.training_restarted_profile=world.game_session.rule_profile
 facts.training_preparation=world.game_session.invasion_profile().preparation
 await smoke_group_movement()
 finish()
func smoke_map_presets(menu:Node) -> void:
 if not check(menu.has_node("MapPresetTool") and menu.get_node("MapPresetTool").import_button.tooltip_text.contains("mapę") and menu.get_node("MapPresetTool").export_button.tooltip_text.contains("mapę"),"compiled normal menu exposes portable map preset controls"):return
 var preset=load("res://scripts/system/map_preset.gd")
 var data:Dictionary=preset.make(12345,"siege.v1")
 check(preset.decode(data).error==OK and data.generator=="blockhold.terrain.v1","compiled preset retains versioned generator, seed and layout")
 var path:String=report_path.get_base_dir().path_join("map-preset.json")
 check(preset.write_file(data,path)==OK,"compiled preset exports into smoke-owned evidence directory")
 check(preset.read_file(path).get("preset")==data,"compiled preset reads exact exported generator identity")
 check(preset.write_file(data,"user://map-preset-denied.json")==ERR_UNAUTHORIZED and not FileAccess.file_exists("user://map-preset-denied.json"),"compiled map export cannot write active save profile")
 var incompatible:Dictionary=data.duplicate(true);incompatible.generator="unknown.terrain.v2"
 check(preset.decode(incompatible).error==ERR_INVALID_DATA and preset.decode(incompatible).get("reason")=="GENERATOR","compiled preset rejects unsupported generator with exact reason")
 var original_seed:String=menu._seed_input.text
 var original_layout:int=menu._layout.selected
 var original_mode:int=menu._mode.selected
 var original_profile:int=menu._profile.selected
 var original_slot:int=get_tree().root.get_node("SaveManager").active_slot
 var tool:Node=menu.get_node("MapPresetTool")
 var palette=load("res://scripts/ui/game_menu_theme.gd")
 tool.open_picker(false);tool.selected_file(path) # Compiled controller call, not a native-input claim.
 for frame:int in range(3):await get_tree().process_frame
 var applied:bool=menu._seed_input.text=="12345" and menu._layout.get_item_metadata(menu._layout.selected)=="siege.v1" and menu._mode.selected==original_mode and menu._profile.selected==original_profile and get_tree().root.get_node("SaveManager").active_slot==original_slot and menu._status.get_theme_color("font_color")==palette.GOLD
 check(applied,"compiled import controller applies map, preserves mode/profile/slot and confirms completion with ordinary accent")
 if DisplayServer.get_name()!="headless":
  menu.get_node("Center/Card").ensure_control_visible(menu._status)
  for frame:int in range(3):await get_tree().process_frame
  await RenderingServer.frame_post_draw
  check(get_tree().root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-map-preset.png")==OK,"actual standalone renderer captures map import confirmation")
 menu._seed_input.text=original_seed;menu._layout.select(original_layout);menu._status.hide()
 for frame:int in range(3):await get_tree().process_frame
 facts.map_preset={"generator":data.generator,"seed":data.seed,"layout":data.layout,"active_profile_protected":true,"controller_confirmation_verified":applied,"scope":"compiled controller via direct calls and production services; native input tested separately"}
func smoke_library(world:Node) -> void:
 var library=load("res://scripts/system/blueprint_library.gd")
 var exchange=load("res://scripts/system/blueprint_exchange.gd")
 var catalog=load("res://scripts/economy/block_catalog.gd")
 var original:Dictionary={"name":"Mur Żółty","entries":[{"cell":Vector3i.ZERO,"block":int(catalog.BlockType.STONE),"rotation":0}]}
 var designs:Array=[original]
 var world_before:PackedByteArray=var_to_bytes(world.serialize())
 var next_id:int=world._entity_registry.next_id
 check(not FileAccess.file_exists(library.PATH) and not FileAccess.file_exists(library.PATH+".tmp"),"fresh isolated release profile owns no prior blueprint library")
 check(library.write_file(designs)==OK,"compiled release writes portable project library")
 check(library.read_file().designs==designs,"compiled release reads exact Unicode name and layout")
 var renamed:Dictionary=library.renamed(designs,original,"Wariant Łąki")
 if not check(renamed.error==OK and renamed.designs[0].entries==original.entries,"compiled rename preserves portable layout"):return
 check(library.write_file(renamed.designs)==OK,"compiled rename persists through production transaction")
 designs=library.read_file().designs
 var copy:Dictionary=exchange.duplicate_saved(designs,designs[0])
 if not check(copy.error==OK and copy.copied_name=="Wariant Łąki (2)","compiled duplicate chooses unused Unicode name"):return
 check(library.write_file(copy.designs)==OK and library.read_file().designs.size()==2,"compiled duplicate persists independent second project")
 var copied:Array=library.read_file().designs
 copied[1].entries[0].rotation=2
 check(copied[0].entries[0].rotation==0,"compiled copied layout does not share nested values")
 var before:PackedByteArray=FileAccess.get_file_as_bytes(library.PATH)
 var temporary:String=library.PATH+".tmp"
 var file:=FileAccess.open(temporary,FileAccess.WRITE)
 if not check(file!=null,"isolated release creates its own recovery fixture"):return
 file.store_string("recovery bytes retained");file.close()
 var recovery:PackedByteArray=FileAccess.get_file_as_bytes(temporary)
 check(library.write_file(copied)==ERR_ALREADY_EXISTS and FileAccess.get_file_as_bytes(library.PATH)==before and FileAccess.get_file_as_bytes(temporary)==recovery,"compiled write refuses to overwrite existing recovery bytes")
 check(DirAccess.remove_absolute(temporary)==OK and library.write_file(copied)==OK,"compiled write retries after removing only smoke-owned recovery fixture")
 var stale:Dictionary=exchange.duplicate_saved(copied,original)
 check(stale.error==ERR_DOES_NOT_EXIST,"compiled duplicate rejects changed or removed snapshot")
 var full:Array=[]
 for index:int in range(library.MAX_DESIGNS):
  var item:Dictionary=original.duplicate(true);item.name="Projekt "+str(index);full.append(item)
 check(exchange.duplicate_saved(full,full[0]).error==ERR_OUT_OF_MEMORY,"compiled duplicate enforces64 project capacity")
 check(library.renamed(copied,copied[0],copied[1].name).error==ERR_ALREADY_EXISTS,"compiled rename rejects duplicate captions")
 check(var_to_bytes(world.serialize())==world_before and world._entity_registry.next_id==next_id,"compiled library editing changes no world resources, entities or IDs")
 facts.blueprint_library={"projects":library.read_file().designs.size(),"unicode_round_trip":true,"recovery_guard":true,"stale_snapshot_guard":true,"world_unchanged":true,"scope":"compiled production services; native editor UI tested separately"}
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

func smoke_terrain_editor(menu:Node)->void:
 var editor:Node=menu.get_node_or_null("TerrainEditor")
 if not check(editor!=null,"compiled ordinary menu contains terrain editor"):return
 var a:=Vector3i(50,20,50);var b:=Vector3i(51,20,50)
 var seed:String=menu._seed_input.text
 check(editor.open_button.get_parent()==menu.get_node("Center/Card/Content/Spacer/WorldSeed") and editor.draft.material_at(a)==0,"compiled editor starts separate blank draft beside seed controls")
 editor.open_editor()
 for frame in range(3):await get_tree().process_frame
 check(editor.visible and not menu._center.visible,"compiled editor controller opens separate authoring panel")
 var applied:Dictionary=editor.draft.apply_cells([{"cell":a,"material":2},{"cell":b,"material":2}]);editor.refresh()
 check(applied.accepted and applied.changed==2 and editor.draft.material_at(a)==2 and editor.draft.material_at(b)==2,"compiled terrain draft applies exact two-cell stroke")
 editor.draft.undo();editor.refresh()
 check(editor.draft.material_at(a)==0 and editor.draft.material_at(b)==0,"compiled authoring Undo reverses complete stroke")
 editor.draft.redo();editor.refresh()
 check(editor.draft.material_at(a)==2 and editor.draft.material_at(b)==2,"compiled authoring Redo restores complete stroke")
 if DisplayServer.get_name()!="headless":
  for frame in range(3):await get_tree().process_frame
  await RenderingServer.frame_post_draw
  check(get_viewport().get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-terrain-editor.png")==OK,"actual compiled terrain editor image saved")
 editor.close_editor()
 for frame in range(3):await get_tree().process_frame
 check(not editor.visible and menu._center.visible and menu._seed_input.text==seed,"compiled editor close preserves ordinary menu configuration")
 facts.terrain_editor={"cells":2,"history_verified":true,"scope":"compiled controller and draft via direct calls; native input tested separately","persistent_map_document":false}

func smoke_editor_playtest(menu:Node)->void:
 var tree:=get_tree()
 var editor:Node=menu.get_node("TerrainEditor")
 var seed:String=menu._seed_input.text
 var brush_index:int=editor.brush_selector.selected
 var mode:int=menu._mode.selected;var profile_index:int=menu._profile.selected
 var grid:Script=load("res://scripts/world/structural_integrity_manager.gd")
 var codec:Script=load("res://scripts/system/map_project.gd")
 var play:Script=load("res://scripts/system/map_playtest.gd")
 var raw:=PackedByteArray();raw.resize(grid.VOLUME)
 for x in range(48,57):
  for z in range(48,57):raw[grid.index_of(Vector3i(x,20,z))]=2
 var definition:Dictionary={"title":"Próba eksportu","crystal":[52,20,52],"spawns":[[50,20,52],[54,20,52],[52,20,50],[52,20,54]],"trees":[[49,20,49]],"fiber_plants":[[55,20,49]],"anchors":[[52,20,52]],"enemy_spawn":[55,20,55]}
 var decoded:Dictionary=codec.decode(JSON.parse_string(JSON.stringify(codec.make(raw,definition))))
 check(decoded.error==OK and decoded.terrain==raw and decoded.definition==definition,"compiled full map project JSON preserves exact terrain and marker metadata")
 editor.draft.configure(raw,definition);editor.draft.set_title("Historia próby eksportu");editor.refresh();editor.open_editor()
 editor.material_buttons[3].button_pressed=true;editor._select(3)
 var draft:RefCounted=editor.draft
 var metadata:Dictionary=draft.definition_snapshot()
 menu._seed_input.text="77";menu._mode.select(0)
 var response:Dictionary=editor.authoring.test_map()
 if not check(response.error==OK,"compiled editor Test Map starts real authored session"):editor.close_editor();return
 var world:Node=await wait_world()
 if world==null:return
 check(bool(world.get_meta(play.ACTIVE,false)) and world.voxels==raw and world.authored_map.definition==metadata and world.get_workers().size()==4,"compiled trial uses exact authored source and four real workers")
 var saves:Node=tree.root.get_node("SaveManager")
 var exists:bool=FileAccess.file_exists(saves.save_path)
 var bytes:PackedByteArray=FileAccess.get_file_as_bytes(saves.save_path) if exists else PackedByteArray()
 check(saves.save_game(world)==ERR_UNAVAILABLE and saves.load_game(world)==ERR_UNAVAILABLE,"compiled trial refuses ordinary manual Save and Load")
 saves.tick_autosave(saves.AUTOSAVE_SECONDS+1.0,world)
 check(FileAccess.file_exists(saves.save_path)==exists and (not exists or FileAccess.get_file_as_bytes(saves.save_path)==bytes),"compiled trial preserves private existing save bytes")
 if DisplayServer.get_name()!="headless":
  tree.current_scene.get_node("CameraBase").set_view(world.to_global(Vector3(world.base_cell)+Vector3(0.5,0,0.5)),40.0,-40.0,32.0,true)
  for frame in range(4):await tree.process_frame
  await RenderingServer.frame_post_draw
  check(tree.root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-editor-playtest.png")==OK,"compiled trial renderer image saved")
 var flow:Node=tree.current_scene.get_node("GameFlowManager");flow.pause_game();flow.return_to_menu()
 for frame in range(8):await tree.process_frame
 menu=tree.current_scene;editor=menu.get_node("TerrainEditor")
 check(editor.visible and editor.draft==draft and draft.snapshot()==raw and draft.definition_snapshot()==metadata and draft.can_undo() and editor.brush_selector.selected==brush_index,"compiled trial return restores same draft and authoring history")
 check(editor.selected_material==3 and editor.material_buttons[3].button_pressed,"compiled trial return preserves selected Ruda material")
 draft.undo();editor.refresh()
 check(draft.definition_snapshot().title==definition.title,"compiled authoring Undo works after real scene roundtrip")
 if DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw
  check(tree.root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-editor-return.png")==OK,"compiled returned editor image saved")
 editor.close_editor();menu._seed_input.text=seed;menu._mode.select(mode);menu._profile.select(profile_index);menu._update_mode_description(mode)
 facts.editor_playtest={"project_json":true,"same_draft_history":true,"selected_material":true,"save_isolation":true,"scope":"compiled controller calls; native clicks verified separately"}
 facts.terrain_editor.persistent_map_document=true

func smoke_brush(menu:Node)->void:
 var editor:Node=menu.get_node("TerrainEditor");var grid:Script=load("res://scripts/world/structural_integrity_manager.gd");var brush:Script=load("res://scripts/system/terrain_brush.gd")
 var blank:=PackedByteArray();blank.resize(grid.VOLUME);editor.draft.configure(blank);editor.open_editor();editor.brush_selector.select(4);editor._select_brush(4)
 var edits:Array=[]
 for cell:Vector3i in brush.cells(Vector3i(55,20,55),5,"circle"):edits.append({"cell":cell,"material":2})
 var result:Dictionary=editor.draft.apply_cells(edits);editor.refresh()
 check(result.accepted and result.changed==13 and editor.brush_size==5 and editor.brush_shape=="circle","compiled round brush produces exact13cell footprint and setting")
 editor.draft.undo();check(editor.draft.snapshot()==blank,"compiled brush Undo reverses full footprint")
 editor.draft.redo();editor.refresh();check(editor.draft.snapshot().count(2)==13,"compiled brush Redo restores full footprint")
 if DisplayServer.get_name()!="headless":
  for frame in range(3):await get_tree().process_frame
  await RenderingServer.frame_post_draw
  check(get_viewport().get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-terrain-brush.png")==OK,"compiled brush renderer evidence saved")
 editor.close_editor();facts.terrain_brush={"cells":13,"undo_redo":true,"reference_dimensions_measured":false}
func wait_browser(browser:Node)->void:
 var deadline:int=Time.get_ticks_msec()+30000
 while browser.busy and Time.get_ticks_msec()<deadline:await get_tree().process_frame
 check(not browser.busy,"compiled browser background scan completes")
func smoke_map_browser(menu:Node)->void:
 var editor:Node=menu.get_node("TerrainEditor");var browser:Node=editor.get_node("MapProjectBrowser");var codec:Script=load("res://scripts/system/map_project.gd");var draft_type:Script=load("res://scripts/system/map_draft.gd");var grid:Script=load("res://scripts/world/structural_integrity_manager.gd")
 var folder:String=report_path.get_base_dir()+"/map-browser-fixtures";DirAccess.make_dir_recursive_absolute(folder)
 for index:int in range(32):
  var file:=FileAccess.open(folder.path_join("%02d.json" % index),FileAccess.WRITE);file.store_string("{bad");file.close()
 var raw:=PackedByteArray();raw.resize(grid.VOLUME);raw[0]=2;var definition:Dictionary=draft_type.blank_definition();definition.title="Projekt eksportu Łódź";var path:String=folder.path_join("zz-map.json")
 check(codec.write_file(raw,definition,path)==OK,"compiled map project fixture writes validated JSON")
 editor.open_editor();browser.open_browser();browser.set_directory(folder);await wait_browser(browser)
 check(browser.entries.is_empty() and not browser.next_button.disabled and browser.offset==0,"compiled browser reports invalid firstpage and retains access to later maps")
 browser.go_page(1);await wait_browser(browser)
 check(browser.entries.size()==1 and browser.offset==32 and browser.next_button.disabled,"compiled browser secondpage resolves actual project")
 browser.select_entry(0)
 check(browser.status.text.contains(definition.title) and not browser.load_button.disabled,"compiled browser selected title survives release export")
 if DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw
  check(get_viewport().get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-map-browser.png")==OK,"compiled map browser renderer evidence saved")
 var before:PackedByteArray=editor.draft.snapshot();definition.title="Odświeżony projekt";check(codec.write_file(raw,definition,path)==OK,"compiled external project replacement prepared")
 browser.load_selected();check(browser.visible and browser.load_button.disabled and editor.draft.snapshot()==before,"compiled stale selection refuses changed file and preserves draft")
 browser.refresh_list();await wait_browser(browser);browser.select_entry(0);browser.load_selected()
 check(not browser.visible and editor.draft.snapshot()==raw and editor.draft.definition_snapshot()==definition and not editor.draft.can_undo(),"compiled refresh and explicit selection load exact new project")
 editor.close_editor();facts.map_browser={"pagination":true,"stale_file_guard":true,"background_scan":true,"scope":"compiled controller calls; native four-scale clicks tested separately"}

func wait_spatial_preview(preview:Node)->void:
 var deadline:int=Time.get_ticks_msec()+45000
 while (preview.busy or preview._rebuild_requested) and Time.get_ticks_msec()<deadline:await get_tree().process_frame
 check(not preview.busy and not preview._rebuild_requested,"compiled committed gestures and coalesced spatial geometry finish")
 for frame in range(2):await get_tree().physics_frame
func smoke_spatial_sculpt(menu:Node)->void:
 var tree:SceneTree=get_tree();var editor:Node=menu.get_node("TerrainEditor");var grid:Script=load("res://scripts/world/structural_integrity_manager.gd");var model:Script=load("res://scripts/system/map_draft.gd");var codec:Script=load("res://scripts/system/map_project.gd")
 editor.open_editor();check(editor.has_node("MapPreview"),"compiled release includes spatial authoring view")
 if not editor.has_node("MapPreview"):return
 var raw:=PackedByteArray();raw.resize(grid.VOLUME)
 for x:int in range(48,61):
  for z:int in range(48,61):raw[grid.index_of(Vector3i(x,20,z))]=2
 for x:int in range(53,56):
  for z:int in range(53,56):raw[grid.index_of(Vector3i(x,21,z))]=1
 var metadata:Dictionary=model.blank_definition();metadata.title="Przestrzenny eksport"
 editor.draft.configure(raw,metadata);editor.refresh();editor.brush_selector.select(0);editor._select_brush(0);editor._select(2)
 var preview:Node=editor.get_node("MapPreview");check(preview.open_preview()==OK,"compiled spatial view opens from actual editor");await wait_spatial_preview(preview)
 check(preview._ray_snapshot==raw and preview.viewport.find_world_3d()!=tree.root.find_world_3d(),"compiled sculpt picks exact displayed grid in independent render world")
 if DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw
  check(tree.root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-spatial-preview.png")==OK,"compiled spatial preview renderer evidence saved")
 preview.sculpt_mode.select(1);preview._choose_mode(1)
 var point:Vector2=preview.camera.unproject_position(Vector3(54.5,22,54.5))*preview.surface.size/Vector2(preview.viewport.size)
 var down:=InputEventMouseButton.new();down.button_index=MOUSE_BUTTON_LEFT;down.pressed=true;down.position=point;preview._view_input(down)
 check(editor.draft.snapshot()==raw,"compiled held gesture preserves committed project")
 var up:=InputEventMouseButton.new();up.button_index=MOUSE_BUTTON_LEFT;preview._input(up);await wait_spatial_preview(preview)
 check(editor.draft.material_at(Vector3i(54,22,54))==2 and editor.draft.snapshot().count(2)==raw.count(2)+1,"compiled camera grid ray adds exact adjacent voxel")
 preview._history(false);await wait_spatial_preview(preview);check(editor.draft.snapshot()==raw,"compiled spatial Undo restores source")
 preview._history(true);await wait_spatial_preview(preview);check(editor.draft.material_at(Vector3i(54,22,54))==2,"compiled spatial Redo restores added voxel")
 preview._history(false);await wait_spatial_preview(preview);check(editor.draft.snapshot()==raw,"compiled rapid-gesture fixture returns to original terrain")
 for x:int in [53,55]:
  var quick:=InputEventMouseButton.new();quick.button_index=MOUSE_BUTTON_LEFT;quick.pressed=true;quick.position=preview.camera.unproject_position(Vector3(x+0.5,22,54.5))*preview.surface.size/Vector2(preview.viewport.size);preview._view_input(quick)
  var released:=InputEventMouseButton.new();released.button_index=MOUSE_BUTTON_LEFT;preview._input(released)
 check(editor.draft.material_at(Vector3i(53,22,54))==2 and editor.draft.material_at(Vector3i(55,22,54))==2,"compiled two complete same-frame gestures commit immediately")
 await wait_spatial_preview(preview)
 preview._history(false);await wait_spatial_preview(preview);check(editor.draft.material_at(Vector3i(53,22,54))==2 and editor.draft.material_at(Vector3i(55,22,54))==0,"compiled Undo removes only second rapid gesture")
 preview._history(false);await wait_spatial_preview(preview);check(editor.draft.snapshot()==raw,"compiled second Undo removes first rapid gesture")
 preview._history(true);await wait_spatial_preview(preview);preview._history(true);await wait_spatial_preview(preview)
 check(editor.draft.material_at(Vector3i(53,22,54))==2 and editor.draft.material_at(Vector3i(55,22,54))==2,"compiled Redo preserves both separate rapid gestures")
 var decoded:Dictionary=codec.decode(codec.make(editor.draft.snapshot(),editor.draft.definition_snapshot()))
 check(decoded.error==OK and decoded.terrain==editor.draft.snapshot() and decoded.definition==metadata,"compiled sculpt remains portable in existing map project format")
 var old_center:Vector3=preview.center
 var pan_down:=InputEventMouseButton.new();pan_down.button_index=MOUSE_BUTTON_MIDDLE;pan_down.pressed=true;preview._view_input(pan_down)
 var motion:=InputEventMouseMotion.new();motion.relative=Vector2(60,-20);preview._view_input(motion)
 var pan_up:=InputEventMouseButton.new();pan_up.button_index=MOUSE_BUTTON_MIDDLE;preview._input(pan_up)
 check(preview.center.distance_to(old_center)>0.1 and not preview.panning,"compiled camera pan changes view without changing terrain")
 preview.fit_map();var contained:bool=true
 for index:int in range(8):contained=contained and Rect2(Vector2(-2,-2),Vector2(preview.viewport.size)+Vector2(4,4)).has_point(preview.camera.unproject_position(preview._fit_bounds.get_endpoint(index)))
 check(contained,"compiled camera fit includes all actual terrain corners")
 if DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw
  check(tree.root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-spatial-sculpt.png")==OK,"compiled spatial sculpt renderer evidence saved")
 preview.close_preview();editor.close_editor()
 facts.spatial_sculpt={"private_render_world":true,"displayed_grid_pick":true,"synchronous_gestures":true,"shared_history":true,"project_roundtrip":true,"pan":true,"fit":true,"scope":"Compiled production controller calls; actual native gestures separately verified at four UI scales."}

func smoke_spatial_markers(menu:Node)->void:
 var tree:SceneTree=get_tree();var editor:Node=menu.get_node("TerrainEditor");var grid:Script=load("res://scripts/world/structural_integrity_manager.gd");var model:Script=load("res://scripts/system/map_draft.gd");var codec:Script=load("res://scripts/system/map_project.gd")
 var raw:=PackedByteArray();raw.resize(grid.VOLUME)
 for x:int in range(48,57):
  for z:int in range(48,57):raw[grid.index_of(Vector3i(x,20,z))]=2
 var metadata:Dictionary=model.blank_definition();metadata.title="Znaczniki przestrzenne"
 editor.open_editor();editor.draft.configure(raw,metadata);editor.refresh();var preview:Node=editor.get_node("MapPreview")
 check(preview.open_preview()==OK,"compiled marker editor opens");await wait_spatial_preview(preview)
 preview.center=Vector3(52.5,20,52.5);preview.distance=14;preview._update_camera();preview.sculpt_mode.select(4);preview._choose_mode(4)
 for index:int in range(9):
  preview.marker_selector.select(index);var cell:=Vector3i(51+index%3,20,51+index/3);var coordinate:Array=[cell.x,cell.y,cell.z]
  var point:Vector2=preview.camera.unproject_position(Vector3(cell)+Vector3(0.5,1,0.5))*preview.surface.size/Vector2(preview.viewport.size)
  var before:Dictionary=editor.draft.definition_snapshot();var down:=InputEventMouseButton.new();down.button_index=MOUSE_BUTTON_LEFT;down.pressed=true;down.position=point;preview._view_input(down)
  check(editor.draft.definition_snapshot()==before,"compiled held marker gesture preserves metadata "+str(index))
  var up:=InputEventMouseButton.new();up.button_index=MOUSE_BUTTON_LEFT;preview._input(up);await wait_spatial_preview(preview)
  var next:Dictionary=editor.draft.definition_snapshot();var key:String=preview.MARKER_KINDS[index]
  check((next.spawns[index-1]==coordinate if key=="spawns" else (next[key].has(coordinate) if next[key] is Array and key not in ["crystal","enemy_spawn"] else next[key]==coordinate)),"compiled marker ray places exact kind and slot "+str(index))
 check(editor.draft.snapshot()==raw,"compiled all marker tools preserve terrain bytes")
 var complete:Dictionary=editor.draft.definition_snapshot();preview._history(false);await wait_spatial_preview(preview);check(editor.draft.definition_snapshot().enemy_spawn==null,"compiled marker Undo restores previous metadata")
 preview._history(true);await wait_spatial_preview(preview);check(editor.draft.definition_snapshot()==complete,"compiled marker Redo restores exact metadata")
 var decoded:Dictionary=codec.decode(codec.make(raw,complete));check(decoded.error==OK and decoded.definition==complete and decoded.terrain==raw,"compiled marker project roundtrip uses existing format")
 if DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw
  check(tree.root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-spatial-markers.png")==OK,"compiled spatial marker renderer evidence saved")
 preview.close_preview();editor.close_editor()
 facts.spatial_markers={"all_kinds":true,"four_civilian_slots":true,"top_face_ray":true,"shared_history":true,"terrain_preserved":true,"project_roundtrip":true,"scope":"Compiled controller calls. Colored marker pins, not full object models; native four-scale input has separate acceptance."}

func smoke_spatial_brush_feedback(menu:Node)->void:
 var tree:SceneTree=get_tree();var editor:Node=menu.get_node("TerrainEditor");var grid:Script=load("res://scripts/world/structural_integrity_manager.gd");var model:Script=load("res://scripts/system/map_draft.gd")
 var raw:=PackedByteArray();raw.resize(grid.VOLUME)
 for x:int in range(48,57):
  for z:int in range(48,57):raw[grid.index_of(Vector3i(x,20,z))]=2
 for x:int in range(50,55):
  for z:int in range(50,55):raw[grid.index_of(Vector3i(x,21,z))]=1
 var metadata:Dictionary=model.blank_definition();metadata.title="Podgląd pędzla"
 editor.open_editor();editor.draft.configure(raw,metadata);editor.refresh();editor._select(2);var preview:Node=editor.get_node("MapPreview")
 check(preview.open_preview()==OK,"compiled brush feedback editor opens");await wait_spatial_preview(preview)
 preview.center=Vector3(52.5,21,52.5);preview.distance=14;preview._update_camera();preview.sculpt_mode.select(1);preview._choose_mode(1);preview.volume_brush.select(0);preview._choose_volume(0)
 var feedback:Node=preview.feedback;check(feedback.get_world_3d()==preview.viewport.find_world_3d() and feedback.find_children("*","CollisionObject3D",true,false).is_empty(),"compiled feedback is render-only in private editor world")
 var point:Vector2=preview.camera.unproject_position(Vector3(52.5,22,52.5))*preview.surface.size/Vector2(preview.viewport.size)
 var motion:=InputEventMouseMotion.new();motion.position=point;preview._view_input(motion)
 check(feedback.instance_count==1 and preview._pending.is_empty() and editor.draft.snapshot()==raw,"compiled hover previews exact candidate without history or terrain edits")
 var down:=InputEventMouseButton.new();down.button_index=MOUSE_BUTTON_LEFT;down.pressed=true;down.position=point;preview._view_input(down)
 check(feedback.instance_count==1 and editor.draft.snapshot()==raw,"compiled held stroke displays pending voxel before release")
 var up:=InputEventMouseButton.new();up.button_index=MOUSE_BUTTON_LEFT;preview._input(up);await wait_spatial_preview(preview)
 check(feedback.instance_count==0 and editor.draft.material_at(Vector3i(52,22,52))==2,"compiled release clears feedback and commits shown voxel")
 preview._history(false);await wait_spatial_preview(preview);check(editor.draft.snapshot()==raw,"compiled feedback stroke remains one shared Undo action")
 preview.volume_brush.select(2);preview._choose_volume(2);preview._view_input(motion)
 check(feedback.instance_count==6 and editor.draft.snapshot()==raw,"compiled sphere hover shows six air changes without touching solid support")
 if DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw
  check(tree.root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-brush-feedback.png")==OK,"compiled brush feedback renderer evidence saved")
 preview.close_preview();check(feedback.instance_count==0 and editor.draft.definition_snapshot()==metadata,"compiled close removes feedback without changing markers")
 editor.close_editor();facts.spatial_brush_feedback={"hover":true,"held":true,"exact_cells":true,"render_only":true,"cleared_after_commit_or_close":true,"scope":"Compiled controller calls; native four-scale hover/held/release/Escape separately verified."}

func smoke_spatial_object_preview(menu:Node)->void:
 var tree:SceneTree=get_tree();var editor:Node=menu.get_node("TerrainEditor");var grid:Script=load("res://scripts/world/structural_integrity_manager.gd");var model:Script=load("res://scripts/system/map_draft.gd")
 var raw:=PackedByteArray();raw.resize(grid.VOLUME)
 for x:int in range(48,57):
  for z:int in range(48,57):raw[grid.index_of(Vector3i(x,20,z))]=2
 var metadata:Dictionary=model.blank_definition();metadata.title="Modele projektu";metadata.crystal=[52,20,52];metadata.spawns=[[50,20,52],[54,20,52],[52,20,50],[52,20,54]];metadata.trees=[[49,20,49]];metadata.fiber_plants=[[55,20,49]];metadata.anchors=[[52,20,52]];metadata.enemy_spawn=[55,20,55]
 editor.open_editor();editor.draft.configure(raw,metadata);editor.refresh();var before_groups:int=tree.get_nodes_in_group("voxel_trees").size();var revision:int=editor.draft.revision;var preview:Node=editor.get_node("MapPreview")
 check(preview.open_preview()==OK,"compiled object-art preview opens");await wait_spatial_preview(preview);preview.sculpt_mode.select(0);preview._choose_mode(0);preview.model_toggle.button_pressed=true
 var objects:Node=preview.objects
 check(objects.visible and objects.object_count==7 and objects.mesh_instance_count==18 and objects.get_child_count()==12,"compiled static art shows seven authored objects in twelve shared mesh groups")
 var inert:bool=objects.find_children("*","CollisionObject3D",true,false).is_empty()
 for child:Node in objects.get_children():inert=inert and child is MultiMeshInstance3D and child.get_script()==null
 check(inert and tree.get_nodes_in_group("voxel_trees").size()==before_groups,"compiled object art creates no actors, colliders or resource entities")
 check(preview.markers.multimesh.visible_instance_count==2 and preview._annotation_count==2,"compiled orbit hides redundant object pins and retains entry/support annotations")
 var corners_inside:bool=true
 for index:int in range(8):corners_inside=corners_inside and Rect2(Vector2(-2,-2),Vector2(preview.viewport.size)+Vector2(4,4)).has_point(preview.camera.unproject_position(objects.bounds.get_endpoint(index)))
 facts.object_bounds_diagnostic={"has_bounds":objects.has_bounds,"model_top_y":objects.bounds.end.y,"fit_top_y":preview._fit_bounds.end.y,"strict_enclosure":preview._fit_bounds.encloses(objects.bounds),"all_model_corners_in_camera":corners_inside,"model_position":[objects.bounds.position.x,objects.bounds.position.y,objects.bounds.position.z],"model_size":[objects.bounds.size.x,objects.bounds.size.y,objects.bounds.size.z],"fit_position":[preview._fit_bounds.position.x,preview._fit_bounds.position.y,preview._fit_bounds.position.z],"fit_size":[preview._fit_bounds.size.x,preview._fit_bounds.size.y,preview._fit_bounds.size.z]}
 var prototype_diagnostic:Array=[]
 for kind:String in objects.SCENES:
  var packed:PackedScene=load(objects.SCENES[kind]);var state:SceneState=packed.get_state()
  for node_index:int in range(state.get_node_count()):
   if state.get_node_type(node_index)!=&"MeshInstance3D":continue
   var properties:Dictionary={}
   for property_index:int in range(state.get_node_property_count(node_index)):
    var value:Variant=state.get_node_property_value(node_index,property_index)
    properties[str(state.get_node_property_name(node_index,property_index))]=str(value)
   prototype_diagnostic.append({"kind":kind,"node":str(state.get_node_path(node_index)),"properties":properties})
 facts.object_scene_state_diagnostic=prototype_diagnostic
 print("RELEASE_OBJECT_BOUNDS model=",objects.bounds," fit=",preview._fit_bounds," strict=",preview._fit_bounds.encloses(objects.bounds)," all_corners=",corners_inside)
 print("RELEASE_OBJECT_EXACT modelY=%.12f fitY=%.12f" % [objects.bounds.end.y,preview._fit_bounds.end.y])
 check(objects.has_bounds and objects.bounds.end.y>23.8 and preview._fit_bounds.encloses(objects.bounds),"compiled fit includes full existing art extents")
 check(corners_inside,"compiled camera contains all eight full model bounds corners")
 check(editor.draft.snapshot()==raw and editor.draft.definition_snapshot()==metadata and editor.draft.revision==revision,"compiled object viewing never changes source or history")
 preview.model_toggle.button_pressed=false;check(not objects.visible and preview.markers.multimesh.visible_instance_count==-1,"compiled art toggle restores every metadata pin")
 preview.model_toggle.button_pressed=true;preview.sculpt_mode.select(4);preview._choose_mode(4)
 check(not objects.visible and preview.model_toggle.disabled,"compiled edit mode leaves unobscured marker controls")
 preview.sculpt_mode.select(0);preview._choose_mode(0);check(objects.visible and not preview.model_toggle.disabled,"compiled orbit restores static object art")
 editor.draft.set_marker("enemy_spawn",Vector3i(100,30,100));editor.refresh();preview._request_rebuild();await wait_spatial_preview(preview)
 check(preview._fit_bounds.end.x>=100.5 and preview._fit_bounds.end.z>=100.5 and preview._fit_bounds.end.y>32.0,"compiled fit uses logical distant marker positions without renderer readback")
 preview._history(false);await wait_spatial_preview(preview);check(editor.draft.definition_snapshot()==metadata and editor.draft.snapshot()==raw,"compiled distant marker Undo restores exact authored source")
 preview.center=Vector3(52.5,21,52.5);preview.distance=17;preview._update_camera()
 if DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw
  check(tree.root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-object-preview.png")==OK,"compiled existing object-art renderer evidence saved")
 preview.close_preview();editor.close_editor()
 facts.spatial_object_preview={"existing_own_art":true,"scene_state_only":true,"no_actor_or_physics_nodes":true,"orbit_toggle":true,"logical_marker_bounds":true,"draft_unchanged":true,"scope":"Static Blockhold meshes and civilian rest pose, not simulation or measured reference art. Native four-scale input separately accepted."}

func smoke_history_key(editor:Node,code:Key,shift:bool=false)->bool:
 var event:=InputEventKey.new();event.keycode=code;event.pressed=true;event.ctrl_pressed=true;event.shift_pressed=shift
 return editor._history_shortcut(event)
func smoke_map_history_shortcuts(menu:Node)->void:
 var editor:Node=menu.get_node("TerrainEditor");var grid:Script=load("res://scripts/world/structural_integrity_manager.gd");var model:Script=load("res://scripts/system/map_draft.gd");var raw:=PackedByteArray();raw.resize(grid.VOLUME)
 for x:int in range(48,57):
  for z:int in range(48,57):raw[grid.index_of(Vector3i(x,20,z))]=2
 editor.open_editor();editor.draft.configure(raw,model.blank_definition());editor.refresh();editor.draft.apply_cells([{"cell":Vector3i(52,21,52),"material":1}]);editor.refresh();editor.undo_button.grab_focus();var edited:PackedByteArray=editor.draft.snapshot()
 check(smoke_history_key(editor,KEY_Z) and editor.draft.snapshot()==raw,"compiled CtrlZ shares layer history")
 check(smoke_history_key(editor,KEY_Y) and editor.draft.snapshot()==edited,"compiled CtrlY restores layer history")
 smoke_history_key(editor,KEY_Z);check(smoke_history_key(editor,KEY_Z,true) and editor.draft.snapshot()==edited,"compiled CtrlShiftZ restores layer history")
 editor.authoring.name_input.grab_focus();check(not smoke_history_key(editor,KEY_Z) and editor.draft.snapshot()==edited,"compiled text focus protects map history")
 editor.undo_button.grab_focus();var files:Node=editor.get_node("TerrainFileTool");files.active=true;check(not smoke_history_key(editor,KEY_Z) and editor.draft.snapshot()==edited,"compiled file operation protects map history");files.cancel()
 var preview:Node=editor.get_node("MapPreview");preview.open_preview();await wait_spatial_preview(preview);preview.undo_button.grab_focus()
 check(smoke_history_key(editor,KEY_Z),"compiled3D accepts shared Undo");await wait_spatial_preview(preview);check(editor.draft.snapshot()==raw and preview._ray_snapshot==raw,"compiled3D Undo refreshes exact displayed snapshot")
 check(smoke_history_key(editor,KEY_Z,true),"compiled3D accepts shared Redo");await wait_spatial_preview(preview);check(editor.draft.snapshot()==edited and preview._ray_snapshot==edited,"compiled3D Redo refreshes exact displayed snapshot")
 preview._pending[Vector3i(53,21,52)]={"cell":Vector3i(53,21,52),"material":2};preview._stroke_active=true
 smoke_history_key(editor,KEY_Z);await wait_spatial_preview(preview);var release:=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_LEFT;preview._input(release)
 check(editor.draft.snapshot()==raw and preview._pending.is_empty() and not preview._stroke_active,"compiled held gesture canceled before Undo cannot commit on later release")
 smoke_history_key(editor,KEY_Y);await wait_spatial_preview(preview);check(editor.draft.snapshot()==edited,"compiled canceled gesture preserves Redo history")
 if DisplayServer.get_name()!="headless":
  preview.center=Vector3(52.5,21,52.5);preview.distance=17;preview._update_camera();await RenderingServer.frame_post_draw
  check(get_tree().root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-map-history-shortcuts.png")==OK,"compiled shortcut-restored editor image saved")
 preview.close_preview();editor.close_editor();check(not smoke_history_key(editor,KEY_Z),"compiled hidden editor rejects shortcut")
 facts.map_history_shortcuts={"layer_undo_redo":true,"spatial_undo_redo":true,"text_focus_guard":true,"file_guard":true,"held_gesture_canceled":true,"late_release_safe":true,"hidden_guard":true,"scope":"Compiled controller calls; native keyboard pipeline and four UI scales separately accepted."}

func smoke_sample_at(preview:Node,point:Vector3)->void:
 var down:=InputEventMouseButton.new();down.button_index=MOUSE_BUTTON_LEFT;down.pressed=true;down.position=preview.camera.unproject_position(point)*preview.surface.size/Vector2(preview.viewport.size);preview._view_input(down)
 var up:=InputEventMouseButton.new();up.button_index=MOUSE_BUTTON_LEFT;preview._input(up)
func smoke_material_sampler(menu:Node)->void:
 var editor:Node=menu.get_node("TerrainEditor");var grid:Script=load("res://scripts/world/structural_integrity_manager.gd");var model:Script=load("res://scripts/system/map_draft.gd");var raw:=PackedByteArray();raw.resize(grid.VOLUME)
 for x:int in range(48,57):
  for z:int in range(48,57):raw[grid.index_of(Vector3i(x,20,z))]=2
 raw[grid.index_of(Vector3i(52,21,52))]=1;raw[grid.index_of(Vector3i(75,20,75))]=3
 editor.open_editor();editor.draft.configure(raw,model.blank_definition());editor.draft.set_title("Redo do zachowania");editor.draft.undo();editor.refresh();var revision:int=editor.draft.revision;var metadata:Dictionary=editor.draft.definition_snapshot();var preview:Node=editor.get_node("MapPreview")
 preview.open_preview();await wait_spatial_preview(preview);preview.sculpt_mode.select(5);preview._choose_mode(5);preview.material_selector.select(1);preview._choose_material(1);preview.center=Vector3(52.5,21,52.5);preview.distance=17;preview._update_camera()
 check(preview.sculpt_mode.item_count==6 and not preview.volume_brush.visible and not preview.objects.visible,"compiled material sampler exposes a dedicated non-volume terrain tool")
 var down:=InputEventMouseButton.new();down.button_index=MOUSE_BUTTON_LEFT;down.pressed=true;down.position=preview.camera.unproject_position(Vector3(52.5,22,52.5))*preview.surface.size/Vector2(preview.viewport.size);preview._view_input(down)
 check(editor.selected_material==2 and preview._sample_pending==1,"compiled held material sample captures displayed dirt without selecting early")
 var up:=InputEventMouseButton.new();up.button_index=MOUSE_BUTTON_LEFT;preview._input(up)
 check(editor.selected_material==1 and preview.material_selector.selected==0 and editor.material_buttons[1].button_pressed,"compiled release synchronizes sampled dirt across both palettes")
 preview.center=Vector3(75.5,20,75.5);preview.distance=8;preview._update_camera();smoke_sample_at(preview,Vector3(75.5,21,75.5))
 check(editor.selected_material==3 and preview.material_selector.selected==2,"compiled ray samples exact separate ore material")
 check(editor.draft.snapshot()==raw and editor.draft.definition_snapshot()==metadata and editor.draft.revision==revision and editor.draft.can_redo(),"compiled sampling preserves full source and pre-existing Redo")
 check(preview._sample_hit(Vector2(-1,-1))==0 and preview._sample_hit(Vector2(NAN,0))==0,"compiled outside and nonfinite sampling is harmless")
 preview.center=Vector3(52.5,21,52.5);preview.distance=17;preview._update_camera()
 if DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw
  check(get_tree().root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-material-sampler.png")==OK,"compiled sampled material renderer evidence saved")
 preview.sculpt_mode.select(3);preview._choose_mode(3);smoke_sample_at(preview,Vector3(52.5,22,52.5));await wait_spatial_preview(preview)
 check(editor.draft.material_at(Vector3i(52,21,52))==3,"compiled sampled material drives a real paint gesture")
 preview._history(false);await wait_spatial_preview(preview);check(editor.draft.snapshot()==raw,"compiled paint after sampling remains one shared Undo")
 preview.sculpt_mode.select(5);preview._choose_mode(5);down.position=preview.camera.unproject_position(Vector3(52.5,22,52.5))*preview.surface.size/Vector2(preview.viewport.size);preview._view_input(down)
 var cancel:=InputEventAction.new();cancel.action="ui_cancel";cancel.pressed=true;preview._input(cancel);preview._input(up)
 check(not preview.visible and editor.visible and editor.selected_material==3 and editor.draft.snapshot()==raw,"compiled Escape cancels sample and late release without changing selection or source")
 editor.close_editor();facts.material_sampler={"displayed_snapshot":true,"palette_sync":true,"select_on_release":true,"history_preserved":true,"paint_uses_sample":true,"escape_safe":true,"scope":"Compiled controller ray/release calls; real native input at four scales separately verified."}
func smoke_authored_failure_feedback(menu:Node)->void:
 var tree:SceneTree=get_tree();var original:Dictionary={"seed":menu._seed_input.text,"mode":menu._mode.selected,"profile":menu._profile.selected};var grid:Script=load("res://scripts/world/structural_integrity_manager.gd");var messages:Dictionary={}
 for kind:String in ["wood","split"]:
  var editor:Node=menu.get_node("TerrainEditor");var raw:=PackedByteArray();raw.resize(grid.VOLUME)
  for x:int in range(48,57):
   for z:int in range(48,57):raw[grid.index_of(Vector3i(x,20,z))]=2
  var metadata:Dictionary={"title":"Próba błędu "+kind,"crystal":[52,20,52],"spawns":[[50,20,52],[54,20,52],[52,20,50],[52,20,54]],"trees":[],"fiber_plants":[],"anchors":[[52,20,52]],"enemy_spawn":[55,20,55]}
  if kind=="split":
   metadata.trees=[[49,20,49]];metadata.spawns[3]=[90,20,90];metadata.anchors.append([90,20,90])
   for x:int in range(89,92):
    for z:int in range(89,92):raw[grid.index_of(Vector3i(x,20,z))]=2
  editor.open_editor();editor.draft.configure(raw,metadata);editor.draft.set_title("Do poprawy "+kind);editor.refresh();menu._seed_input.text="77";menu._mode.select(0);var draft:RefCounted=editor.draft;var definition:Dictionary=draft.definition_snapshot();var manager:Node=tree.root.get_node("SaveManager");var slot:int=manager.active_slot
  check(editor.authoring.test_map().error==OK,"compiled invalid-resource fixture passes structural authoring checks before real navigation")
  for i:int in range(5):await tree.process_frame
  var world:Node=tree.current_scene.get_node("VoxelWorldManager");var deadline:int=Time.get_ticks_msec()+120000
  while (world.is_world_generating() or world.is_world_loading()) and Time.get_ticks_msec()<deadline:await tree.process_frame
  var flow:Node=tree.current_scene.get_node("GameFlowManager");check(not world.is_world_generating() and not world.is_world_loading() and not world.game_session.active and flow.state==flow.State.LOADING,"compiled actual failed preflight blocks game start")
  var label:Label=flow.get_node("LoadingScreen/Center/Content/Status");var back:Button=flow.get_node("LoadingScreen/Center/Content/MainMenu");messages[kind]=label.text
  check(label.text.contains("drzewo") if kind=="wood" else label.text.contains("Połącz"),"compiled preflight reports the exact required repair")
  check(not tree.current_scene.get_node("MainHUD").visible and not flow.get_node("LoadingScreen/Center/Content/Spinner").visible and back.text.contains("edytora"),"compiled failure isolates gameplay HUD and offers editor return")
  check(manager.save_game(world)==ERR_UNAVAILABLE and manager.active_slot==slot,"compiled failed trial preserves normal save isolation")
  for i:int in range(4):await tree.process_frame
  for control:Control in [label,back]:check(tree.root.get_visible_rect().encloses(control.get_global_rect()),"compiled failure controls fit viewport")
  if DisplayServer.get_name()!="headless":
   await RenderingServer.frame_post_draw
   check(tree.root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-start-failure-"+kind+".png")==OK,"compiled actual failed map renderer evidence saved")
  flow.return_to_menu()
  for i:int in range(8):await tree.process_frame
  menu=tree.current_scene;editor=menu.get_node("TerrainEditor");check(editor.visible and editor.draft==draft and editor.draft.snapshot()==raw and editor.draft.definition_snapshot()==definition and editor.draft.can_undo(),"compiled failed map returns exact editable source and usable history")
  editor.close_editor()
 menu._seed_input.text=original.seed;menu._mode.select(original.mode);menu._profile.select(original.profile);menu._update_mode_description(original.mode)
 facts.authored_start_failure={"actual_navigation_preflight":true,"missing_wood":messages.wood,"disconnected_spawns":messages.split,"hud_isolated":true,"return_exact_draft":true,"save_isolation":true,"scope":"Two actual authored-world failures; full economy and whole-match playability remain separate."}

func smoke_project_rules(menu:Node)->void:
 var tree:SceneTree=get_tree();var original:Dictionary={"seed":menu._seed_input.text,"mode":menu._mode.selected,"profile":menu._profile.selected};var grid:Script=load("res://scripts/world/structural_integrity_manager.gd");var project:Script=load("res://scripts/system/map_project.gd")
 for index:int in [3,1]:
  menu=tree.current_scene;var editor:Node=menu.get_node("TerrainEditor");var raw:=PackedByteArray();raw.resize(grid.VOLUME)
  for x:int in range(48,57):
   for z:int in range(48,57):raw[grid.index_of(Vector3i(x,20,z))]=2
  var definition:Dictionary={"title":"Reguly projektu","crystal":[52,20,52],"spawns":[[50,20,52],[54,20,52],[52,20,50],[52,20,54]],"trees":[[49,20,49]],"fiber_plants":[],"anchors":[[52,20,52]],"enemy_spawn":[55,20,55]}
  editor.open_editor();editor.draft.configure(raw,definition);editor.refresh();var legacy:Dictionary=project.make(raw,definition)
  check(legacy.version==1 and legacy.size()==4 and not legacy.has("rules"),"compiled default map project retains exact version1 schema")
  editor.authoring.rules_selector.select(index);editor.authoring.rules_selector.item_selected.emit(index);var chosen:Dictionary=editor.draft.playtest_rules_snapshot()
  check(chosen==editor.authoring.RULE_OPTIONS[index] and editor.draft.can_undo(),"compiled project rule choice is undoable shared history")
  var folder:String=report_path.get_base_dir()+"/map-project-proof-"+str(index);DirAccess.make_dir_recursive_absolute(folder);var path:String=folder+"/map.json";var files:Node=editor.get_node("TerrainFileTool");files.dialog.current_dir=folder;files.open_picker(true);editor.draft.set_playtest_rules(null);editor.refresh();files.selected_file(path)
  var decoded:Dictionary=project.read_file(path)
  if not check(decoded.error==OK and decoded.get("rules")==chosen,"compiled delayed save freezes version2 rules and JSON numbers decode correctly"):return
  if index==3:files.open_picker(false);files.selected_file(path)
  else:
   var browser:Node=editor.get_node("MapProjectBrowser");browser.open_browser();browser.set_directory(folder);var deadline:int=Time.get_ticks_msec()+30000
   while browser.busy and Time.get_ticks_msec()<deadline:await tree.process_frame
   if not check(not browser.busy and browser.entries.size()==1,"compiled browser discovers version2 project"):return
   browser.listing.select(0);browser.select_entry(0);browser.load_selected()
  check(editor.draft.playtest_rules_snapshot()==chosen and editor.authoring.rules_selector.selected==index and not editor.draft.can_undo(),"compiled project load restores explicit rule selector and resets old history")
  editor.draft.set_title("Importowane reguly");editor.refresh();var draft:RefCounted=editor.draft;definition=draft.definition_snapshot();menu._seed_input.text="77";menu._mode.select(0 if index==3 else 1);menu._profile.select(0 if index==3 else 1);menu._update_mode_description(menu._mode.selected);var menu_mode:int=menu._mode.selected;var menu_profile:int=menu._profile.selected
  if DisplayServer.get_name()!="headless":
   await RenderingServer.frame_post_draw
   check(tree.root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-project-rules-editor-"+str(index)+".png")==OK,"compiled project rule editor evidence saved")
  if not check(editor.authoring.test_map().error==OK,"compiled project profile starts actual authored map"):return
  var world:Node=await wait_world()
  if world==null:return
  check(world.game_session.mode==chosen.mode and world.game_session.rule_profile==chosen.profile,"compiled project profile overrides opposite menu choice")
  if chosen.mode==1:check(world.wave_director.rule_profile=="training.v1" and world.wave_director.remaining>850,"compiled training profile controls actual director countdown")
  else:check(not world.game_session.uses_waves(),"compiled explicit Sandbox has no waves despite Invasion menu preference")
  check(tree.root.get_node("SaveManager").save_game(world)==ERR_UNAVAILABLE,"compiled profiled trial cannot write normal saves")
  var flow:Node=tree.current_scene.get_node("GameFlowManager");flow.return_to_menu()
  for i:int in range(8):await tree.process_frame
  menu=tree.current_scene;editor=menu.get_node("TerrainEditor")
  check(editor.visible and editor.draft==draft and draft.snapshot()==raw and draft.definition_snapshot()==definition and draft.playtest_rules_snapshot()==chosen and draft.can_undo(),"compiled return restores exact profiled draft and history")
  check(menu._mode.selected==menu_mode and menu._profile.selected==menu_profile,"compiled project override preserves ordinary menu preferences");editor.close_editor()
 menu._seed_input.text=original.seed;menu._mode.select(original.mode);menu._profile.select(original.profile);menu._update_mode_description(original.mode)
 facts.project_rules={"legacy_version1":true,"explicit_version2":true,"frozen_save":true,"file_and_browser_load":true,"training_and_sandbox":true,"menu_preferences_preserved":true,"return_history":true,"save_isolation":true,"scope":"Two actual compiled authored-world trials, controller callbacks; native four-scale input verified separately."}

func wait_project_generator(tool:Node)->void:
 var tree:SceneTree=get_tree();var deadline:int=Time.get_ticks_msec()+120000;var frames:int=0
 while tool.busy and Time.get_ticks_msec()<deadline:frames+=1;await tree.process_frame
 check(not tool.busy and frames>0,"compiled authoring generator completes in background while frames advance")
func smoke_generated_project(menu:Node)->void:
 var tree:SceneTree=get_tree();var original:Dictionary={"seed":menu._seed_input.text,"layout":menu._layout.selected,"mode":menu._mode.selected,"profile":menu._profile.selected};var editor:Node=menu.get_node("TerrainEditor");var model:Script=load("res://scripts/system/map_draft.gd");var grid:Script=load("res://scripts/world/structural_integrity_manager.gd");var raw:=PackedByteArray();raw.resize(grid.VOLUME);raw[0]=2
 editor.open_editor();editor.draft.configure(raw,model.blank_definition(),{"mode":1,"profile":"training.v1"});editor.draft.set_title("Chroniony poprzedni szkic");editor.draft.undo();editor.refresh();var previous:Dictionary={"terrain":editor.draft.snapshot(),"definition":editor.draft.definition_snapshot(),"rules":editor.draft.playtest_rules_snapshot(),"revision":editor.draft.revision};var tool:Node=editor.get_node("MapProjectGenerator")
 menu._seed_input.text="12345";menu._layout.select(1);tool.request_generation();check(tool.confirmation.visible and tool.pending.seed==12345 and tool.pending.layout=="archipelago.v1","compiled generator confirms frozen explicit seed and procedural shape");tool._dismiss()
 check(editor.draft.snapshot()==previous.terrain and editor.draft.definition_snapshot()==previous.definition and editor.draft.playtest_rules_snapshot()==previous.rules and editor.draft.revision==previous.revision and editor.draft.can_redo(),"compiled declined generation preserves exact source rules and Redo")
 tool.request_generation();tool._confirm();tool.cancel_generation();await wait_project_generator(tool)
 check(editor.draft.snapshot()==previous.terrain and editor.draft.revision==previous.revision and editor.draft.can_redo(),"compiled canceled worker cannot replace previous draft")
 tool.request_generation();menu._seed_input.text="424242";menu._layout.select(2);tool._confirm();check(tool.busy and tool.visible,"compiled real worker uses modal progress without switching game scene")
 if DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw
  check(tree.root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-project-generation-progress.png")==OK,"compiled background generation progress evidence saved")
 await wait_project_generator(tool)
 raw=editor.draft.snapshot();var definition:Dictionary=editor.draft.definition_snapshot();var inspector:Script=load("res://scripts/system/map_definition.gd")
 if not check(inspector.inspect(raw,definition).valid and definition.anchors.size()>=5 and definition.title.contains("12345"),"compiled generated archipelago contains complete supported terrain and markers"):return
 check(not editor.draft.can_undo() and not editor.draft.can_redo() and editor.draft.playtest_rules_snapshot()==null,"compiled generated source clears replaced history and explicit rules")
 check(menu._seed_input.text=="424242" and menu._layout.selected==2 and editor.layer.value==definition.crystal[1],"compiled frozen generation preserves changed ordinary menu configuration and shows start layer")
 if DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw
  check(tree.root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-generated-project-editor.png")==OK,"compiled generated source editor evidence saved")
 var files:Node=editor.get_node("TerrainFileTool");var path:String=report_path.get_base_dir()+"/generated-archipelago.json";files.open_picker(true);files.selected_file(path);editor.draft.configure(previous.terrain,previous.definition,previous.rules);editor.refresh();files.open_picker(false);files.selected_file(path)
 check(editor.draft.snapshot()==raw and editor.draft.definition_snapshot()==definition and editor.draft.playtest_rules_snapshot()==null,"compiled portable file roundtrip preserves generated exact map")
 var preview:Node=editor.get_node("MapPreview");preview.open_preview();await wait_spatial_preview(preview);check(preview._ray_snapshot==raw and preview.marker_count>0,"compiled generated full archipelago renders exact private snapshot and markers")
 if DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw
  check(tree.root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-generated-project-preview.png")==OK,"compiled generated3D source evidence saved")
 preview.close_preview();editor.draft.set_title("Wygenerowany archipelag eksportu");editor.refresh();definition=editor.draft.definition_snapshot();var draft:RefCounted=editor.draft;menu._mode.select(0);menu._profile.select(0);menu._update_mode_description(0)
 if not check(editor.authoring.test_map().error==OK,"compiled generated project starts its actual authored trial"):return
 var world:Node=await wait_world()
 if world==null:return
 check(world.voxels==raw and world.get_workers().size()==4 and world.game_session.active,"compiled trial uses exact generated terrain and all four authored civilians")
 var manager:Node=tree.root.get_node("SaveManager");check(manager.save_game(world)==ERR_UNAVAILABLE,"compiled generated trial keeps normal save isolation")
 if DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw
  check(tree.root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-generated-project-trial.png")==OK,"compiled generated actual trial evidence saved")
 tree.current_scene.get_node("GameFlowManager").return_to_menu()
 for i:int in range(8):await tree.process_frame
 menu=tree.current_scene;editor=menu.get_node("TerrainEditor");check(editor.visible and editor.draft==draft and draft.snapshot()==raw and draft.definition_snapshot()==definition and draft.can_undo(),"compiled generated trial returns exact portable draft and new history");check(menu._seed_input.text=="424242" and menu._layout.selected==2,"compiled trial preserves newer menu source selection");editor.close_editor()
 menu._seed_input.text=original.seed;menu._layout.select(original.layout);menu._mode.select(original.mode);menu._profile.select(original.profile);menu._update_mode_description(original.mode)
 facts.generated_project={"existing_procedural_pipeline":true,"frozen_confirmation":true,"cancel_preserves_redo":true,"background_frames":true,"full_portable_roundtrip":true,"exact_3d_source":true,"actual_authored_trial":true,"four_civilians":true,"return_history":true,"save_isolation":true,"scope":"Existing seed12345 archipelago is materialized as editable source. No procedural/reference parameter retuning, full-party or second-computer claim."}

func biome_shot(name:String)->void:
 if DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 check(get_tree().root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-biome-"+name+".png")==OK,"compiled biome renderer image saved")
func smoke_biome_project(menu:Node)->void:
 var tree:SceneTree=get_tree();var palettes:Script=load("res://scripts/system/map_biome.gd");var project:Script=load("res://scripts/system/map_project.gd");var grid:Script=load("res://scripts/world/structural_integrity_manager.gd");var old_seed:String=menu._seed_input.text;menu._seed_input.text="77"
 for index:int in [1,2]:
  var editor:Node=tree.current_scene.get_node("TerrainEditor");var raw:=PackedByteArray();raw.resize(grid.VOLUME)
  for x:int in range(48,57):
   for z:int in range(48,57):raw[grid.index_of(Vector3i(x,20,z))]=2
  raw[grid.index_of(Vector3i(48,20,48))]=1
  for x:int in range(49,56):
   for z:int in range(49,56):raw[grid.index_of(Vector3i(x,20,z))]=1
  var definition:Dictionary={"title":"Paleta projektu","crystal":[52,20,52],"spawns":[[50,20,52],[54,20,52],[52,20,50],[52,20,54]],"trees":[[49,20,49]],"fiber_plants":[],"anchors":[[52,20,52]],"enemy_spawn":[55,20,55]}
  editor.open_editor();editor.draft.configure(raw,definition);editor.layer.value=20;editor.origin_x.value=44;editor.origin_z.value=44;editor.refresh();editor.authoring.biome_selector.select(index);editor.authoring.biome_selector.item_selected.emit(index);var biome:String=palettes.IDS[index]
  check(editor.draft.biome_snapshot()==biome and editor.draft.can_undo(),"compiled biome choice creates shared history");editor.draft.undo();check(editor.draft.biome_snapshot()==palettes.DEFAULT,"compiled biome Undo restores summer");editor.draft.redo();editor.refresh()
  var folder:String=report_path.get_base_dir()+"/biome-project-"+str(index);DirAccess.make_dir_recursive_absolute(folder);var path:String=folder+"/map.json";var files:Node=editor.get_node("TerrainFileTool");files.dialog.current_dir=folder;files.open_picker(true);editor.draft.set_biome(palettes.DEFAULT);editor.refresh();files.selected_file(path)
  var decoded:Dictionary=project.read_file(path)
  if not check(decoded.error==OK and decoded.get("biome")==biome,"compiled deferred export freezes version3 biome"):return
  files.open_picker(false);files.selected_file(path);check(editor.draft.biome_snapshot()==biome and editor.authoring.biome_selector.selected==index and not editor.draft.can_undo(),"compiled import restores version3 selector and clears history");await biome_shot("editor-"+str(index))
  var preview:Node=editor.get_node("MapPreview");preview.open_preview();await wait_spatial_preview(preview)
  if not check(preview.terrain.mesh!=null and preview._ray_snapshot==raw,"compiled biome preview uses exact private terrain"):return
  var colors:PackedColorArray=preview.terrain.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR];check(colors.has(palettes.top_color(biome)),"compiled uploaded mesh contains original upper Dirt palette");await biome_shot("preview-"+str(index));preview.close_preview();editor.draft.set_title("Przenosna paleta");editor.refresh();var draft:RefCounted=editor.draft
  if not check(editor.authoring.test_map().error==OK,"compiled biome project starts real trial"):return
  var world:Node=await wait_world()
  if world==null:return
  check(world.voxels==raw and world.map_biome==biome and world.authored_map.version==2 and world.authored_map.biome==biome,"compiled initial generation preserves exact geometry and authored sourcev2 biome");check(world._snapshot_rotations(false).get("__biome")==biome,"compiled later remeshing receives same palette");check(tree.root.get_node("SaveManager").save_game(world)==ERR_UNAVAILABLE,"compiled biome trial retains normal save isolation");await biome_shot("trial-"+str(index));tree.current_scene.get_node("GameFlowManager").return_to_menu()
  for frame:int in range(8):await tree.process_frame
  editor=tree.current_scene.get_node("TerrainEditor");check(editor.visible and editor.draft==draft and draft.biome_snapshot()==biome and draft.can_undo(),"compiled return restores exact draft, palette and history");editor.close_editor()
 tree.current_scene._seed_input.text=old_seed
 facts.biome_project={"own_blockhold_colors":true,"upper_dirt_only":true,"version3_project":true,"version2_authored_source":true,"frozen_file_roundtrip":true,"actual_uploaded_mesh":true,"real_trial_and_return":true,"save_isolation":true,"scope":"Two original prototype cap palettes. No reference pixel match, vegetation biome, texture/shader replication or whole-plan claim."}

func smoke_authored_start_view(menu:Node)->void:
 var tree:SceneTree=get_tree();var settings:Node=tree.root.get_node("SettingsManager");var previous:Dictionary=settings.get_settings();var seed:String=menu._seed_input.text;var grid:Script=load("res://scripts/world/structural_integrity_manager.gd");var seen:Array=[]
 for factor:float in [0.75,1.0,1.25,1.5]:
  var values:Dictionary=previous.duplicate(true);values.window_mode=2;values.resolution=Vector2i(1280,720);values.ui_scale=factor;settings.apply_settings(values,false)
  for i:int in range(4):await tree.process_frame
  menu=tree.current_scene;menu._seed_input.text="77";var editor:Node=menu.get_node("TerrainEditor");var raw:=PackedByteArray();raw.resize(grid.VOLUME)
  for x:int in range(48,57):
   for z:int in range(48,57):raw[grid.index_of(Vector3i(x,20,z))]=2
  for x:int in range(49,56):
   for z:int in range(49,56):raw[grid.index_of(Vector3i(x,20,z))]=1
  var definition:Dictionary={"title":"Czytelny start eksportu","crystal":[52,20,52],"spawns":[[50,20,52],[54,20,52],[52,20,50],[52,20,54]],"trees":[[49,20,49]],"fiber_plants":[],"anchors":[[52,20,52]],"enemy_spawn":[55,20,55]}
  editor.open_editor();editor.draft.configure(raw,definition,null,"winter.v1");editor.draft.set_title("Start eksportu");editor.refresh();var draft:RefCounted=editor.draft
  if not check(editor.authoring.test_map().error==OK,"compiled camera fixture starts actual authored trial"):return
  var world:Node=await wait_world()
  if world==null:return
  for i:int in range(8):await tree.process_frame
  var proof:Dictionary=world.get_meta("_authored_start_view",{})
  if not check(not proof.is_empty(),"compiled authored view waits for actual HUD layout and frames starter area"):return
  var rig:Node=tree.current_scene.get_node("CameraBase");var camera:Camera3D=rig.get_node("CameraElevation/Camera3D");var minimum:=Vector2(INF,INF);var maximum:=Vector2(-INF,-INF)
  for point:Vector3 in proof.points:
   var projected:Vector2=camera.unproject_position(point);minimum=minimum.min(projected);maximum=maximum.max(projected);check(not camera.is_position_behind(point) and proof.frame.grow(0.1).has_point(projected),"compiled actual camera keeps every starter corner in clear region")
  check(Rect2(minimum,maximum-minimum).get_area()>proof.frame.get_area()*0.15 and rig._target_zoom<128,"compiled tiny map starts at a legible distance")
  for obstacle:Rect2 in tree.current_scene.get_node("MainHUD").initial_view_obstacles():check(not proof.frame.intersects(obstacle),"compiled startup framing excludes actual visible HUD panels")
  check(world.voxels==raw and world.get_workers().size()==4 and world.map_biome=="winter.v1","compiled framing keeps source geometry, civilians and palette intact")
  check(tree.root.get_node("SaveManager").save_game(world)==ERR_UNAVAILABLE,"compiled camera trial retains normal save isolation")
  if DisplayServer.get_name()!="headless":
   await RenderingServer.frame_post_draw
   check(tree.root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-authored-start-view-"+str(int(factor*100))+".png")==OK,"compiled clear startup view evidence saved")
  var flow:Node=tree.current_scene.get_node("GameFlowManager");flow._focus_authored_start.call_deferred();await tree.process_frame;var requested:Vector3=rig._target_position+Vector3(3,0,1);rig.set_view(requested,12,-55,36,true)
  for i:int in range(5):await tree.process_frame
  check(rig._target_position.is_equal_approx(requested) and is_equal_approx(rig._target_zoom,36),"compiled manual view wins over delayed automatic camera")
  flow.return_to_menu()
  for i:int in range(8):await tree.process_frame
  editor=tree.current_scene.get_node("TerrainEditor");check(editor.visible and editor.draft==draft and draft.can_undo() and draft.biome_snapshot()=="winter.v1","compiled auto framing preserves exact editor handoff and history");editor.close_editor();seen.append(factor)
 settings.apply_settings(previous,false)
 for i:int in range(4):await tree.process_frame
 tree.current_scene._seed_input.text=seed
 facts.authored_start_view={"scales":seen,"actual_free_hud_region":true,"all_starter_corners_in_frame":true,"legible_small_map":true,"manual_override_respected":true,"geometry_and_save_isolation":true,"scope":"Initial authored starter neighborhood only; procedural overview and later manual camera controls remain separate. Original Blockhold UX, not reference camera measurements."}


func group_wait(world:Node, condition:Callable, deadline:int)->Dictionary:
 var peak:int=0
 var access_peak:int=0
 while not condition.call() and Time.get_ticks_msec()<deadline:
  await get_tree().physics_frame
  peak=maxi(peak,int(world.group_orders.last_advance_searches))
  access_peak=maxi(access_peak,int(world.group_orders.last_advance_access_nodes))
 return {"ready":condition.call(),"peak":peak,"access_peak":access_peak}

func smoke_group_movement()->void:
 var tree:SceneTree=get_tree()
 var previous:Node=tree.current_scene
 if previous!=null and previous.has_node("GameFlowManager"):
  previous.get_node("GameFlowManager").return_to_menu()
  for frame:int in range(4):await tree.process_frame
  previous=tree.current_scene
 var scene:Node3D=load("res://scenes/main.tscn").instantiate() as Node3D
 var world:Node=scene.get_node("VoxelWorldManager")
 world.generate_on_ready=false;world.enable_controls=false;world.visual_feedback_enabled=false;world.threaded_chunk_updates=false;world.preset=3
 tree.root.add_child(scene);tree.current_scene=scene
 if previous!=null:previous.queue_free()
 scene.get_node("PlayerController").set_physics_process(false);scene.get_node("CameraBase").controls_enabled=false
 world.get_enemy_spawner().spawning_enabled=false;world.get_home_crystal().set_physics_process(false);world.get_warehouse().set_physics_process(true);world.set_physics_process(true)
 var grid:Script=load("res://scripts/world/structural_integrity_manager.gd")
 var catalog:Script=load("res://scripts/economy/block_catalog.gd")
 var commands:Script=load("res://scripts/system/game_command.gd")
 var orders:Script=load("res://scripts/combat/unit_order.gd")
 for z:int in range(1,25):
  for x:int in range(1,25):world.voxels[grid.index_of(Vector3i(x,0,z))]=catalog.BlockType.DIRT
 world.base_cell=Vector3i(12,0,12);world.get_home_crystal().cell=world.base_cell;world.get_home_crystal().reset_crystal(true)
 world._rebuild_static();world.flush_chunk_updates();world.get_node("VoxelPathfinder").rebuild(world.voxels)
 var actors:Array=[];actors.append(world.get_workers()[0]);actors[0].reset_to(Vector3i(2,0,2));actors[0].set_physics_process(true)
 for index:int in range(1,50):
  var actor:Node=load("res://scenes/worker.tscn").instantiate()
  if not check(world.initialize_worker(actor,Vector3i(2+index%8,0,2+index/8)),"compiled group uses production initialization for every extra physical worker"):actor.free();return
  actor.set_physics_process(true);actors.append(actor)
 var ids:Array[int]=[]
 for actor:Node in actors:actor.autonomy_enabled=true;ids.append(world.get_entity_id(actor))
 for frame:int in range(5):await tree.physics_frame
 if not check(actors.size()==50 and actors.all(func(a:Node):return a.is_alive() and a._at_anchor),"compiled group starts50 real capsules at supported distinct anchors"):return
 var nav:Node=world.get_node("VoxelPathfinder");var before:int=nav.ordinary_path_search_count
 var result:Dictionary=world.execute_game_command(world.make_game_command(commands.Kind.MOVE,ids,Vector3i(18,0,18)))
 check(result.accepted==50 and nav.ordinary_path_search_count-before<=8,"compiled50actor input yields without synchronous AStar burst")
 for frame:int in range(3):await tree.physics_frame
 check(world.group_orders.requests.size()==1 and actors.all(func(a:Node):return a.unit_order.kind!=orders.Kind.MOVE),"compiled group remains atomic during unfinished preparation")
 var manager:Node=tree.root.get_node("SaveManager")
 if not check(manager.select_slot(1) and manager.save_game(world)==OK,"compiled pending group writes real compressed isolated save"):return
 if not check(manager.load_game(world)==OK,"compiled pending group reads production checksum/validator/restore transaction"):return
 actors.clear()
 for id:int in ids:actors.append(world.resolve_entity(id))
 var peak:int=0;var access_peak:int=0;var prepared:Dictionary=await group_wait(world,func():return world.group_orders.requests.is_empty(),Time.get_ticks_msec()+10000);peak=maxi(peak,prepared.peak);access_peak=maxi(access_peak,prepared.access_peak)
 if not check(prepared.ready and actors.all(func(a:Node):return a.unit_order.kind==orders.Kind.MOVE),"compiled pending restore republishes complete50actor Move cohort"):return
 var goals:Dictionary={};var distinct:Dictionary={}
 for actor:Node in actors:goals[world.get_entity_id(actor)]=actor.unit_order.cell;distinct[actor.unit_order.cell]=true
 check(distinct.size()==50,"compiled cohort owns50 distinct fixed slots")
 var started:int=Time.get_ticks_msec();var physics_started:int=Engine.get_physics_frames()
 for frame:int in range(180):await tree.physics_frame;peak=maxi(peak,int(world.group_orders.last_advance_searches))
 var moving:Dictionary=world.serialize()
 check(moving.pending_group_orders.size()==1 and moving.pending_group_orders[0].version==4 and moving.pending_group_orders[0].destinations==goals,"compiled moving save contains exact version4 access forest without paths")
 var positions:Dictionary={}
 for actor:Node in actors:positions[world.get_entity_id(actor)]=actor.global_position
 if not check(manager.save_game(world)==OK and manager.load_game(world)==OK,"compiled moving group survives actual compressed file SaveLoad"):return
 actors.clear()
 for id:int in ids:actors.append(world.resolve_entity(id))
 check(actors.all(func(a:Node):return a.is_alive() and a.global_position.is_equal_approx(positions[world.get_entity_id(a)])),"compiled moving Load preserves exact physical positions and identities")
 var saved:Dictionary=world.serialize()
 check(saved.pending_group_orders.size()==1 and saved.pending_group_orders[0].destinations==goals,"compiled moving Load never reassigns destinations")
 prepared=await group_wait(world,func():return world.group_orders.requests.is_empty(),mini(started+90000,Time.get_ticks_msec()+10000));peak=maxi(peak,prepared.peak);access_peak=maxi(access_peak,prepared.access_peak)
 check(prepared.ready,"compiled moving routes reconstruct under the same global query cap")
 var arrival:Dictionary=await group_wait(world,func():return actors.all(func(a:Node):return a.current_cell==goals[world.get_entity_id(a)] and a._at_anchor and not a.is_moving),started+90000);peak=maxi(peak,arrival.peak);access_peak=maxi(access_peak,arrival.access_peak)
 var elapsed:int=Time.get_ticks_msec()-started;var arrived_count:int=0
 var unfinished: Array[Dictionary] = []
 for actor: Node in actors:
  var id: int = world.get_entity_id(actor)
  if actor.current_cell == goals[id] and actor._at_anchor and not actor.is_moving:
   arrived_count += 1
  else:
   unfinished.append({"id": id, "cell": str(actor.current_cell), "goal": str(goals[id]),
    "at_anchor": actor._at_anchor, "moving": actor.is_moving, "state": actor.state,
    "order": actor.unit_order.kind, "traffic_waiting": actor._traffic_waiting,
    "segment_to": str(actor._segment_to), "path_remaining": actor._path.size(),
    "group_reason": world.group_orders.reason_for(id)})
 check(arrival.ready and arrived_count==50,"compiled50 real capsules arrive at original slots within unchanged90s at time1")
 check(access_peak>0 and access_peak<=128,"compiled approach discovery respects globally128 visited nodes per step")
 check(peak<=8 and is_equal_approx(Engine.time_scale,1.0),"compiled preparation respects8-query cap without time scaling")
 if arrival.ready:
  for frame:int in range(3):await tree.physics_frame
  check(world.group_orders._formations.is_empty() and actors.all(func(a:Node):return a.unit_order.kind==orders.Kind.AUTO),"compiled entire completed cohort returns to ordinary autonomy")
 if DisplayServer.get_name()!="headless":
  tree.root.size=Vector2i(1280,800);scene.get_node("CameraBase").set_view(world.to_global(Vector3(18,1,18)),45,-65,28,true)
  for frame:int in range(4):await tree.process_frame
  await RenderingServer.frame_post_draw
  check(tree.root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-group50-arrival.png")==OK,"compiled renderer captures actual50actor arrival after both file checkpoints")
  var hud:Node=scene.get_node("HUD");var main_hud:Node=scene.get_node("MainHUD")
  var hud_visible:bool=hud.visible;var main_visible:bool=main_hud.visible
  hud.hide();main_hud.hide()
  for frame:int in range(4):await tree.process_frame
  await RenderingServer.frame_post_draw
  check(not hud.visible and not main_hud.visible and tree.root.get_texture().get_image().save_png(report_path.get_base_dir()+"/exported-group50-arrival-world.png")==OK,"compiled unobstructed renderer captures all50 completed actors without HUD overlays")
  hud.visible=hud_visible;main_hud.visible=main_visible
 facts.group_movement={"actors":50,"arrived":arrived_count,"unfinished":unfinished,"wall_msec":elapsed,"physics_frames":Engine.get_physics_frames()-physics_started,"peak_group_queries":peak,"peak_access_nodes":access_peak,"time_scale":Engine.time_scale,"pending_and_moving_file_save_load":true,"exact_ids_and_positions":true,"scope":"Controlled runtime flat24x24 scene with production capsules, commands, file SaveLoad and actual movement. No funding, battle, reference balance or full M7 FPS acceptance."}
