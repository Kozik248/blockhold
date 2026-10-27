extends "res://diagnostics/training-visible-focus-front.gd"
var _gpu_marks:Dictionary={}
var _gpu_capture_busy:bool=false
func _initialize()->void:
 check(DisplayServer.get_name()!="headless","full natural proof uses actual native GPU renderer")
 super._initialize()
func observe(force:bool=false)->void:
 super.observe(force)
 _sample_preparation_trace()
 if not is_instance_valid(world) or not world.game_session.active or _gpu_capture_busy:return
 if active.get("extra_army_completed",false) and live_army().size()==4 and not _gpu_marks.has("paid-army"):
  _gpu_marks["paid-army"]="queued";call_deferred("_capture_natural_stage","paid-army")
 if world.wave_director.wave_number==3 and not _gpu_marks.has("third-wave"):
  for enemy:Node3D in get_nodes_in_group("voxel_enemies"):
   if enemy.get("_world")==world and enemy.is_alive() and enemy.global_position.distance_to(world.get_home_crystal().global_position)<=12.0:
    _gpu_marks["third-wave"]="queued";call_deferred("_capture_natural_stage","third-wave");break
func _capture_natural_stage(label:String)->void:
 if _gpu_capture_busy or not is_instance_valid(world) or not is_instance_valid(current_scene):_gpu_marks.erase(label);return
 _gpu_capture_busy=true
 var scene:Node3D=current_scene
 var hud=scene.get_node("MainHUD");var info=scene.get_node("HUD")
 var hud_was:bool=hud.visible;var info_was:bool=info.visible
 var controller:PlayerController=scene.get_node("PlayerController")
 var previous:Array=controller.selected_workers.duplicate()
 controller.set_selected_workers(live_army())
 scene.get_node("CameraBase").set_view(world.to_global(Vector3(world.base_cell)+Vector3(2,1,0)),0,-55,28,true)
 hud.hide();info.hide()
 await process_frame
 await RenderingServer.frame_post_draw
 if is_instance_valid(scene) and current_scene==scene:
  check(root.get_texture().get_image().save_png("res://output/natural-training-"+label+".png")==OK,"native renderer captures actual paid formation or live third wave")
  var restored:Array[WorkerAI]=[]
  for actor in previous:
   if is_instance_valid(actor) and actor is WorkerAI:restored.append(actor)
  controller.set_selected_workers(restored);hud.visible=hud_was;info.visible=info_was
  _gpu_marks[label]="captured";active.gpu_captures=_gpu_marks.duplicate()
 else:_gpu_marks.erase(label)
 _gpu_capture_busy=false
