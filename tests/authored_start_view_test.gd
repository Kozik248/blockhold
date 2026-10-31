extends "res://tests/map_biome_playtest_test.gd"
func run()->void:
 root.size=Vector2i(1280,720);var settings:Node=root.get_node("SettingsManager");var previous:Dictionary=settings.get_settings();var cursor:Vector2i=DisplayServer.mouse_get_position() if capture else Vector2i.ZERO
 change_scene_to_file("res://scenes/main_menu.tscn");await frames(8)
 var factors:Array=[0.75,1.0,1.25,1.5] if capture else [1.0]
 for factor:float in factors:
  if capture:
   var values:Dictionary=previous.duplicate(true);values.window_mode=2;values.resolution=Vector2i(1280,720);values.ui_scale=factor;settings.apply_settings(values,false);await frames(4)
  var menu:Node=current_scene;var editor:Node=menu.get_node("TerrainEditor");var data:Dictionary=Models.model_fixture()
  for x:int in range(49,56):
   for z:int in range(49,56):data.raw[Grid.index_of(Vector3i(x,20,z))]=1
  editor.open_editor();editor.draft.configure(data.raw,data.metadata,null,Biome.WINTER);editor.draft.set_title("Czytelny start");editor.refresh();var draft:RefCounted=editor.draft;menu._seed_input.text="77"
  if capture:await click(editor.authoring.test_button)
  else:editor.authoring.test_map()
  var world:Node=await wait_world();await frames(8);var proof:Dictionary=world.get_meta("_authored_start_view",{})
  check(world.game_session.active and not proof.is_empty(),"actual authored trial applies initial framing after successful preflight and HUD layout")
  if proof.is_empty():finish();return
  var rig:Node=current_scene.get_node("CameraBase");var camera:Camera3D=rig.get_node("CameraElevation/Camera3D");var minimum:=Vector2(INF,INF);var maximum:=Vector2(-INF,-INF)
  for point:Vector3 in proof.points:
   var projected:Vector2=camera.unproject_position(point);minimum=minimum.min(projected);maximum=maximum.max(projected)
   check(not camera.is_position_behind(point) and proof.frame.grow(0.1).has_point(projected),"actual camera projects every starter corner inside the unobscured viewport region")
  var visible:=Rect2(minimum,maximum-minimum);check(visible.get_area()>proof.frame.get_area()*0.15 and rig._target_zoom<128,"small authored starting area is legible rather than a distant whole-grid overview")
  var hud:Node=current_scene.get_node("MainHUD")
  for obstruction:Rect2 in hud.initial_view_obstacles():check(not proof.frame.intersects(obstruction),"actual world view excludes all initial visible gameplay panels")
  check(world.voxels==data.raw and world.map_biome==Biome.WINTER and world.get_workers().size()==4,"camera framing never changes geometry, palette or authored actor starts")
  if capture:await shot("authored-start-view-"+str(int(factor*100)))
  # A later explicit target during the deferred layout wait must win.
  var flow:Node=current_scene.get_node("GameFlowManager");flow._focus_authored_start.call_deferred();await frames(1)
  var requested:Vector3=rig._target_position+Vector3(3,0,1);rig.set_view(requested,12,-55,36,true);await frames(5)
  check(rig._target_position.is_equal_approx(requested) and is_equal_approx(rig._target_zoom,36),"intervening explicit camera input wins over delayed automatic framing")
  flow.return_to_menu();await frames(8);editor=current_scene.get_node("TerrainEditor");check(editor.visible and editor.draft==draft and draft.can_undo() and draft.biome_snapshot()==Biome.WINTER,"camera-only change retains exact editor handoff and history")
 if capture:settings.apply_settings(previous,false);DisplayServer.warp_mouse(cursor)
 finish()
func finish()->void:
 paused=false;print("%s: unobscured authored starting view (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
