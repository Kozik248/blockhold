extends SceneTree
var checks:int=0
var failures:int=0
func _initialize() -> void:call_deferred("run")
func check(ok:bool,message:String) -> void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+message)
func run() -> void:
 var manager=root.get_node("SettingsManager")
 var original:Dictionary=manager.get_settings()
 var version:String=str(ProjectSettings.get_setting("application/config/version",""))
 check(version=="0.1.0-dev","authored development version is present in ordinary project settings")
 for scale_value:float in [0.75,1.0,1.25,1.5]:
  var settings:Dictionary=original.duplicate(true);settings.ui_scale=scale_value
  check(manager.apply_settings(settings,false)==OK,"UI scale applies without writing user preferences")
  root.size=Vector2i(1280,800)
  await change_scene_to_file("res://scenes/main_menu.tscn")
  for frame in range(5):await process_frame
  var label:Label=current_scene.get_node_or_null("Center/Card/Content/Version")
  check(label!=null,"ordinary menu exposes its actual version")
  if label!=null:
   check(label.text=="Wersja "+version,"menu reads version from project metadata")
   var card:ScrollContainer=current_scene.get_node("Center/Card")
   card.ensure_control_visible(label)
   for frame in range(4):await process_frame
   check(card.get_global_rect().encloses(label.get_global_rect()) and root.get_visible_rect().encloses(label.get_global_rect()),"visible version fits the viewport at each supported scale")
   check(label.mouse_filter==Control.MOUSE_FILTER_IGNORE,"version label does not intercept menu input")
 if DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/menu-version.png")==OK,"actual native version menu captured")
 manager.apply_settings(original,false)
 print("%s: visible development version (%d checks,%d failures)" % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
