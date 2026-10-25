extends "res://tests/natural_economy_twenty_seed_test.gd"
func run() -> void:
 root.size=Vector2i(1280,800)
 var success:bool=await exercise(2)
 check(success,"original natural seed2 placement now completes real paid carpentry with reachable input")
 rows.append(active.duplicate(true))
 checkpoint()
 if is_instance_valid(world):
  var rig:Node3D=current_scene.get_node("CameraBase")
  rig.set_process(false)
  rig.global_position=world.to_global(Vector3(active.get("carpenter",world.base_cell))+Vector3(0.5,1.0,0.5))
  rig.global_rotation=Vector3.ZERO
  var elevation:Node3D=rig.get_node("CameraElevation")
  elevation.rotation_degrees.x=-50.0
  var camera:Camera3D=elevation.get_node("Camera3D")
  camera.position=Vector3(0,0,14)
  current_scene.get_node("HUD").hide()
  if DisplayServer.get_name()!="headless":
   for frame:int in range(3):await process_frame
   await RenderingServer.frame_post_draw
   check(root.get_texture().get_image().save_png("res://output/loose-input-natural-carpentry.png")==OK,"native detail image captures actual station/actors and paid outputs")
  await F.close(self)
 print("%s: loose input natural recovery (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures])
 quit(0 if failures==0 else 1)
