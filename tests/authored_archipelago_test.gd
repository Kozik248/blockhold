extends SceneTree
## Full authoring/import/start flow. External runner can separate producer/consumer profiles.
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
const Native=preload("res://tests/native_window_input.gd")
const Definition=preload("res://scripts/system/map_definition.gd")
const Preflight=preload("res://scripts/system/map_start_validator.gd")
var checks:int=0
var failures:int=0
var native:bool=false
var exchange:String
var role:String
var mode_tag:String="producer"
var played_modes:Array[String]=[]
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize()->void:
 native=DisplayServer.get_name()!="headless"
 role=OS.get_environment("BLOCKHOLD_ARCHIPELAGO_ROLE")
 exchange=OS.get_environment("BLOCKHOLD_ARCHIPELAGO_EXCHANGE")
 if exchange.is_empty():exchange="res://output/authored-archipelago-local"
 call_deferred("run")
func frames(count:int=4)->void:
 for i in range(count):await process_frame
func click(control:Control)->void:
 root.grab_focus();await frames(2)
 var target:Dictionary=Native.route(control.get_viewport(),control.get_global_rect().get_center());Native.warp(target);Native.motion(target);await process_frame
 for pressed:bool in [true,false]:Native.button(target,pressed);await process_frame;await physics_frame
 await frames()
func choose(control:OptionButton,index:int)->void:
 if not native:control.select(index);control.item_selected.emit(index);return
 await click(control)
 var popup:PopupMenu=control.get_popup();check(popup.visible,"native authoring selector opens")
 var target:Dictionary=Native.route(popup);var steps:int=0
 while popup.get_focused_item()!=index and steps<=popup.item_count:
  for pressed:bool in [true,false]:Native.key(target,KEY_DOWN,pressed);await process_frame
  steps+=1
 for pressed:bool in [true,false]:Native.key(target,KEY_ENTER,pressed);await process_frame
 check(control.selected==index,"native selector chooses requested tool")
func stroke(editor:Node,start:Vector2i,end:Vector2i)->void:
 var first:Vector2=editor.canvas.size*Vector2((start.x-48.0+0.5)/32.0,(start.y-48.0+0.5)/32.0)
 var last:Vector2=editor.canvas.size*Vector2((end.x-48.0+0.5)/32.0,(end.y-48.0+0.5)/32.0)
 if native:
  var a:Dictionary=Native.route(editor.canvas.get_viewport(),editor.canvas.get_global_rect().position+first)
  var b:Dictionary=Native.route(editor.canvas.get_viewport(),editor.canvas.get_global_rect().position+last)
  Native.warp(a);Native.motion(a);await process_frame;Native.button(a,true);await process_frame
  Native.warp(b);Native.motion(b);await process_frame;Native.button(b,false);await frames()
 else:
  var down:=InputEventMouseButton.new();down.button_index=MOUSE_BUTTON_LEFT;down.pressed=true;down.position=first;editor.canvas._gui_input(down)
  var motion:=InputEventMouseMotion.new();motion.position=last;editor.canvas._gui_input(motion)
  var up:=InputEventMouseButton.new();up.button_index=MOUSE_BUTTON_LEFT;up.position=editor.canvas.get_global_rect().position+last;editor.canvas._input(up)
func marker(editor:Node,index:int,cell:Vector2i)->void:
 await choose(editor.authoring.selector,index)
 await stroke(editor,cell,cell)
func shot(name:String)->void:
 if not native:return
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png("res://output/archipelago-"+mode_tag+"-"+name+".png")==OK,"actual authored archipelago image captured")
func menu()->Node:
 change_scene_to_file("res://scenes/main_menu.tscn");await frames(8)
 var editor:Node=current_scene.get_node("TerrainEditor");editor.open_editor();return editor
func component_sizes(raw:PackedByteArray)->Array[int]:
 var remaining:Dictionary={};var sizes:Array[int]=[]
 for x in range(128):
  for z in range(128):
   var cell:=Vector3i(x,20,z)
   if raw[Grid.index_of(cell)]!=0:remaining[cell]=true
 while not remaining.is_empty():
  var queue:Array[Vector3i]=[remaining.keys()[0]];remaining.erase(queue[0]);var index:int=0
  while index<queue.size():
   var cell:Vector3i=queue[index];index+=1
   for direction:Vector3i in [Vector3i.LEFT,Vector3i.RIGHT,Vector3i.FORWARD,Vector3i.BACK]:
    var next:Vector3i=cell+direction
    if remaining.has(next):remaining.erase(next);queue.append(next)
  sizes.append(queue.size())
 sizes.sort();return sizes
func produce(editor:Node)->void:
 check(editor.draft.snapshot().count(0)==Grid.VOLUME,"producer starts from actual blank editor")
 await choose(editor.brush_selector,5)
 for y:int in [18,19,20]:
  editor.layer.value=y;await frames()
  await stroke(editor,Vector2i(53,55),Vector2i(59,55))
  await stroke(editor,Vector2i(74,55),Vector2i(76,55))
  await stroke(editor,Vector2i(55,74),Vector2i(55,76))
 check(editor.draft.snapshot().count(2)==651,"nine editor strokes create exact three-layer islands")
 var before:PackedByteArray=editor.draft.snapshot()
 if native:await click(editor.undo_button);await click(editor.redo_button)
 else:editor.draft.undo();editor.draft.redo();editor.refresh()
 check(editor.draft.snapshot()==before,"author can undo and restore final island stroke")
 editor.authoring.name_input.text="Archipelag wymiany – trzy wyspy";editor.authoring.commit_title()
 await marker(editor,1,Vector2i(56,55))
 for item:Array in [[2,54,55],[3,58,55],[4,56,53],[5,56,57],[6,51,53],[7,61,57],[8,56,55],[8,75,55],[8,55,75],[9,61,53]]:
  await marker(editor,item[0],Vector2i(item[1],item[2]))
 var raw:PackedByteArray=editor.draft.snapshot();var metadata:Dictionary=editor.draft.definition_snapshot()
 check(component_sizes(raw)==[63,63,91],"three deliberately separated authored surfaces remain distinct")
 check(Definition.inspect(raw,metadata).valid,"author's three-island project passes structural start validation")
 await shot("editor-producer")
 var files:Node=editor.get_node("TerrainFileTool");files.open_picker(true);files.selected_file(exchange.path_join("project.json"))
 check(FileAccess.file_exists(exchange.path_join("project.json")),"production editor export writes portable project")
 check(not files.active and files.feedback.visible,"production export completes with visible feedback")
func consume(editor:Node,mode:int,profile:int)->void:
 mode_tag="sandbox" if mode==0 else ("invasion" if profile==0 else "training")
 editor.close_editor();await frames()
 await choose(current_scene._mode,mode)
 if mode==1:await choose(current_scene._profile,profile)
 editor.open_editor();await frames()
 var browser:Node=editor.get_node("MapProjectBrowser");browser.open_browser();browser.set_directory(ProjectSettings.globalize_path(exchange))
 var deadline:int=Time.get_ticks_msec()+1200000 # Only a hang guard.
 while browser.busy and Time.get_ticks_msec()<deadline:await process_frame
 check(not browser.busy and browser.entries.size()==1,"independent consumer discovers one portable map through browser")
 if browser.entries.size()!=1:return
 browser.listing.select(0);browser.select_entry(0)
 await shot("consumer-browser")
 if native:await click(browser.load_button)
 else:browser.load_selected()
 var expected:PackedByteArray=editor.draft.snapshot();var metadata:Dictionary=editor.draft.definition_snapshot()
 check(not browser.visible and not editor.draft.can_undo(),"browser import replaces blank draft and clears local history")
 check(expected.count(2)==651 and component_sizes(expected)==[63,63,91],"consumer receives exact three-island terrain without generation")
 check(metadata.title=="Archipelag wymiany – trzy wyspy" and metadata.anchors.size()==3,"Unicode title and all three authored anchors survive exchange")
 check(Definition.inspect(expected,metadata).valid,"portable markers survive strict validation")
 current_scene._seed_input.text="3817"
 if native:await click(editor.authoring.test_button)
 else:check(editor.authoring.test_map().error==OK,"consumer starts imported project through normal Test Map action")
 await frames(6)
 var world:Node=current_scene.get_node_or_null("VoxelWorldManager")
 check(world!=null,"imported archipelago enters actual game scene")
 if world==null:return
 deadline=Time.get_ticks_msec()+1200000
 while (world.is_world_generating() or world.is_world_loading()) and Time.get_ticks_msec()<deadline:await process_frame
 check(not world.is_world_generating() and not world.is_world_loading(),"real imported archipelago finishes background mesh/navigation")
 check(world.game_session.active and world.game_session.mode==mode and (mode==0 or world.game_session.rule_profile==("standard.v1" if profile==0 else "training.v1")),"real imported archipelago starts selected playable mode/profile")
 if not world.game_session.active:return
 check(world.voxels==expected and world.authored_map.definition==metadata,"runtime preserves every exported voxel and marker")
 var report:Dictionary=Preflight.inspect_start(world)
 check(report.valid and report.wood_contacts>0 and report.fiber_contacts>0,"ordinary graph grants authored civilians real wood/fiber/stone access")
 check(world.get_workers().size()==4 and world.get_trees().size()==2,"runtime instantiates only authored civilians and resource plants")
 var pf:Node=world.get_node("VoxelPathfinder")
 check(pf.find_path(world.get_workers()[0].current_cell,Vector3i(75,20,55)).is_empty(),"separate authored island has no invented navigation bridge")
 var tree_cell:=Vector3i(51,20,53)
 check(world.get_node("TaskManager").add_chop_task(world.tree_at(tree_cell))>=0,"normal task queue accepts authored tree harvest")
 var last_tick:int=Engine.get_physics_frames()+45*Engine.physics_ticks_per_second
 while world.tree_at(tree_cell)!=null and Engine.get_physics_frames()<last_tick:await physics_frame
 check(world.tree_at(tree_cell)==null,"real worker walks and completes authored tree task under ordinary physics")
 var logs:int=0
 for resource:Node in world.get_loose_resources():
  if resource.resource_type==DebrisBlock.ResourceType.WOOD_LOG:logs+=1
 check(logs==3,"real harvest produces three physical wood logs on imported island")
 var moved:bool=false
 for worker:Node in world.get_workers():
  if worker.current_cell not in [Vector3i(54,20,55),Vector3i(58,20,55),Vector3i(56,20,53),Vector3i(56,20,57)]:moved=true
 check(moved,"actual civilian movement occurred in imported runtime")
 var flow:Node=current_scene.get_node("GameFlowManager");flow.pause_game()
 if native:
  flow.get_node("PauseMenu").hide();current_scene.get_node("CameraBase").set_view(Vector3(64,20,64),40.0,-40.0,57.0,true);await frames()
 await shot("runtime-consumer")
 flow.return_to_menu();await frames(10)
 editor=current_scene.get_node("TerrainEditor")
 check(editor.visible and editor.draft.snapshot()==expected and editor.draft.definition_snapshot()==metadata,"consumer returns to same imported project after actual gameplay")
 played_modes.append(mode_tag)
func run()->void:
 root.size=Vector2i(1280,720)
 if native:
  var settings:Node=root.get_node("SettingsManager");var values:Dictionary=settings.get_settings();values.window_mode=2;values.resolution=Vector2i(1280,720);values.ui_scale=1.0;settings.apply_settings(values,false)
 check(role in ["","producer","consumer"],"exchange role is explicit or local roundtrip")
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(exchange))
 var editor:Node=await menu()
 if role!="consumer":await produce(editor)
 if role!="producer":
  if role.is_empty():editor=await menu()
  for variant:Array in [[0,0],[1,0],[1,1]]:
   await consume(editor,variant[0],variant[1]);editor=current_scene.get_node("TerrainEditor")
 var record:Dictionary={"role":role if not role.is_empty() else "local-roundtrip","user_data_dir":OS.get_user_data_dir(),"project_sha256":FileAccess.get_sha256(exchange.path_join("project.json")),"checks":checks,"failures":failures,"native":native,"played_modes":played_modes}
 var file:=FileAccess.open("res://output/archipelago-"+record.role+"-result.json",FileAccess.WRITE);file.store_string(JSON.stringify(record));file.close()
 print("%s: authored archipelago exchange (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
