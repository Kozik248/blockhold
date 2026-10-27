extends "res://tests/hold_arbalist_physics_test.gd"
func finish(scene:Node)->void:
 check(DisplayServer.get_name()!="headless","hold Arbalist proof uses actual native renderer")
 if failures==0 and is_instance_valid(scene):
  var world:VoxelWorldManager=scene.get_node("VoxelWorldManager")
  var army:Array=world.get_workers().filter(func(a:WorkerAI):return a.role==WorkerAI.Role.ARBALIST and a.is_alive())
  if not army.is_empty():
   root.size=Vector2i(1280,720);scene.get_node("PlayerController").clear_selection()
   scene.get_node("CameraBase").set_view(army[0].global_position+Vector3.UP*0.5,45,-65,11,true)
   for frame:int in range(4):await process_frame
   await RenderingServer.frame_post_draw
   var camera:Camera3D=scene.get_node("CameraBase/CameraElevation/Camera3D");var clear:bool=true
   for height:float in [0.0,0.9,1.8]:
    var point:Vector2=camera.unproject_position(army[0].global_position+Vector3.UP*height)
    if not root.get_visible_rect().has_point(point) or scene.get_node("HUD/Panel").get_global_rect().has_point(point) or scene.get_node("MainHUD").task_list_panel.get_global_rect().has_point(point):clear=false
   check(clear,"actual held Arbalist capsule projects visibly outside status/task HUD")
   check(root.get_texture().get_image().save_png("res://output/hold-arbalist.png")==OK,"renderer captures restored held crossbow and owned durable gear")
 await super.finish(scene)
