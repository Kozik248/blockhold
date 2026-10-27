extends "res://tests/natural_defender_fixture.gd"
## Controlled two-level quarry: mining the only middle step strands earned stone.
const TF=preload("res://tests/task_marker_fixture.gd")
var _png_name:String="mining-return-contact.png"
func done(scene:Node)->void:
 if DisplayServer.get_name()!="headless":
  scene.get_node("CameraBase").set_view(world.to_global(Vector3(5,1,4)),35,-55,15,true)
  var hud=scene.get_node("MainHUD");var info=scene.get_node("HUD");hud.hide();info.hide()
  await process_frame;await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/"+_png_name)==OK,"native frame shows actual quarry and preserved middle exit")
 current_scene=null;scene.free();await process_frame
 print("%s: mining return contact (%d checks,%d failures)."%["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
func run()->void:
 active={"seed":0,"mine_results":[]};var scene:Node3D=TF.create(self,true);current_scene=scene;world=scene.get_node("VoxelWorldManager")
 var ground:StaticBody3D=scene.get_node("Ground");ground.collision_layer=0;ground.collision_mask=0;ground.get_node("CollisionShape3D").disabled=true
 var voxels=PackedByteArray();voxels.resize(I.VOLUME);voxels.fill(C.BlockType.AIR)
 for x:int in range(2,5):
  for z:int in range(3,6):voxels[I.index_of(Vector3i(x,0,z))]=C.BlockType.DIRT
 for x:int in range(5,9):
  for z:int in range(3,8):
   for y:int in range(3):voxels[I.index_of(Vector3i(x,y,z))]=C.BlockType.DIRT
 var unsafe:=Vector3i(4,1,4);var safe:=Vector3i(7,2,6);voxels[I.index_of(unsafe)]=C.BlockType.STONE;voxels[I.index_of(safe)]=C.BlockType.STONE
 world.island_anchors.clear();world._integrity.set_anchors([],true);world.voxels=voxels;world.base_cell=Vector3i(2,0,3);world.get_home_crystal().cell=world.base_cell;world.get_home_crystal().reset_crystal(true);TF.sync(world)
 var actor:WorkerAI=world.get_workers()[0];actor.autonomy_enabled=false;check(actor.reset_to(Vector3i(3,0,4)),"real miner starts in lower quarry")
 var peer:WorkerAI=TF.extra_worker(world,Vector3i(7,2,4),true);peer.autonomy_enabled=false
 check(peer.command_stop(),"upper settlement worker retains ordinary Stop")
 if not check(await until(func():return actor.is_on_floor() and peer.is_on_floor(),5.0),"both native capsules establish actual supported floors"):await done(scene);return
 var pf:VoxelPathfinder=world.get_node("VoxelPathfinder");var removed:Array[Vector3i]=[unsafe]
 check(not pf.find_path(actor.current_cell,peer.current_cell).is_empty(),"current quarry has a real route through middle step")
 check(pf.find_path_avoiding_cells(actor.current_cell,peer.current_cell,removed).is_empty(),"removing middle step would sever every legal return route")
 var before:PackedByteArray=var_to_bytes(world.serialize());var contact:Dictionary=mine_contact(C.BlockType.STONE)
 check(var_to_bytes(world.serialize())==before,"survey allocates no commands, resources, IDs or terrain edits")
 if not check(not contact.is_empty(),"safe real stone remains reachable via existing middle step"):await done(scene);return
 check(contact.target!=unsafe,"contact selection refuses to mine the only return step")
 var selected_stand:Vector3i=contact.get("stand",contact.actor.current_cell);removed.assign([contact.target])
 check(not pf.find_path_avoiding_cells(selected_stand,peer.current_cell,removed).is_empty(),"selected stand retains path to actual settlement after chosen target removal")
 if contact.target==unsafe:await done(scene);return
 var miner:WorkerAI=contact.actor;var id:int=world.get_entity_id(miner)
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,[id],selected_stand)).accepted==1,"ordinary Move selects surveyed safe contact")
 if not check(await until(func():return not miner.is_moving and miner.current_cell==selected_stand,20.0),"native motor reaches safe quarry contact without teleport"):await done(scene);return
 if not await mine(miner,contact.target):await done(scene);return
 check(await until(func():return not pf._ordinary_pending,10.0),"live graph settles after actual paid mining")
 check(world.get_voxel_material(unsafe)==C.BlockType.STONE,"original middle return step remains physically intact")
 check(world.get_home_crystal().health>0 and world.can_issue_orders(),"controlled crystal remains physically supported and ordinary orders stay available after excavation")
 check(not pf.find_path(miner.current_cell,peer.current_cell).is_empty(),"actual post-mining graph still reaches settlement")
 var debug=FileAccess.open("res://output/mining-return-before-final-move.json",FileAccess.WRITE);debug.store_string(JSON.stringify({"can_issue_orders":world.can_issue_orders(),"crystal_health":world.get_home_crystal().health,"crystal_cell":world.get_home_crystal().cell,"base":world.base_cell,"actor_cell":miner.current_cell,"actor_state":WorkerAI.State.keys()[miner.state],"actor_health":miner.health,"path_to_return":pf.find_path(miner.current_cell,Vector3i(6,2,4))},"  "));debug.close()
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,[id],Vector3i(6,2,4))).accepted==1,"ordinary return Move accepted with earned stone left intact")
 check(await until(func():return not miner.is_moving and miner.current_cell==Vector3i(6,2,4),20.0),"real miner returns to upper settlement after excavation")
 await done(scene)
