extends "res://tests/natural_economy_twenty_seed_test.gd"
func run() -> void:
 root.size=Vector2i(1280,800)
 for seed_value:int in [12345,424242]:
  var success:bool=await exercise(seed_value,"archipelago.v1")
  check(success,"authored archipelago completes normal paid first carpentry")
  rows.append(active.duplicate(true));checkpoint()
  if is_instance_valid(world):
   if not success:
    var file:FileAccess=FileAccess.open("res://output/map-layout-native-economy-%s-failed.var" % seed_value,FileAccess.WRITE);file.store_var(world.serialize());file.close()
   else:
    check(world.map_layout=="archipelago.v1" and world.island_anchors.size()==20,"actual five-island profile is used for paid first economy")
    current_scene.get_node("CameraBase").set_view(world.to_global(Vector3(active.carpenter)+Vector3(0.5,1,0.5)),30,-50,14,true)
    current_scene.get_node("MainHUD").hide();current_scene.get_node("HUD").hide()
    if DisplayServer.get_name()!="headless":
     for frame:int in range(4):await process_frame
     await RenderingServer.frame_post_draw
     check(root.get_texture().get_image().save_png("res://output/map-layout-native-economy-%s.png" % seed_value)==OK,"native real station and paid outputs captured")
   await F.close(self)
  world=null
  if not success:break
 check(rows.size()==2 and rows.all(func(row:Dictionary):return row.completed),"both measured natural access cases complete")
 print("%s: archipelago natural economy (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures])
 quit(0 if failures==0 else 1)
