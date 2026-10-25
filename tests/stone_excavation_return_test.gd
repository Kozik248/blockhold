extends "res://tests/natural_economy_twenty_seed_test.gd"
func run() -> void:
 active={"seed":77777,"stage":"excavation_return_preflight"}
 world=await F.start(self,77777,"archipelago.v1")
 check(is_instance_valid(world),"actual archipelago generation completes")
 var report:Dictionary=V.inspect_start(world)
 var tree:TreeEntity=world.resolve_entity(report.wood_contact.entity_id)
 var ref:WeakRef=weakref(tree)
 current_scene.get_node("GameFlowManager").resume_game()
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.CHOP,[],Vector3i.ZERO,world.get_entity_id(tree))).accepted==1,"ordinary initial Chop accepted")
 check(await until(func():return ref.get_ref()==null or not ref.get_ref().is_available(),120.0),"ordinary initial Chop completes")
 var pf:VoxelPathfinder=world.get_node("VoxelPathfinder")
 check(await until(func():return count(C.BlockType.WOOD_LOG)==3 and not pf._ordinary_pending,15.0),"three earned logs and stable graph")
 current_scene.get_node("GameFlowManager").pause_game()
 report=V.inspect_start(world)
 check(report.stone_access=="excavation_required","actual case needs excavation")
 var plan:Dictionary=report.stone_excavation_plan
 check(plan.get("targets",[]).size()==3,"bounded ordinary three-mine plan exists")
 var blocked:Array[Vector3i]=[]
 if not plan.is_empty():
  blocked.assign([plan.targets[0],plan.targets[1]])
  for actor:WorkerAI in world.get_workers():
   check(not pf.find_path_avoiding_cells(plan.first_stand,actor.current_cell,blocked).is_empty(),"planned return stand still reaches each original civilian after removing the two soil supports")
 active.plan=plan;active.checks=checks;checkpoint()
 await F.close(self)
 print("%s: excavation return preflight (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
