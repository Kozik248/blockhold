extends "res://tests/workbench_production_physics_test.gd"
const LOOM_CELL := Vector3i(11,1,9)
func initial_inputs() -> Array:
 var result: Array = [[6,4,Vector3i(2,0,12)],[6,2,Vector3i(4,0,12)]]
 for x in [6,8,10,12,14]:result.append([208,4,Vector3i(x,0,12)])
 return result
func prepare_sources() -> bool:
 check(world.execute_game_command(world.make_world_command(Cmd.Kind.BLUEPRINT,LOOM_CELL,{"block":200,"rotation":0})).accepted == 1,"full chain orders paid Loom before workshop")
 freeze_workers(false)
 var built := await until(func():return world.get_voxel_material(LOOM_CELL) == 200)
 freeze_workers(true)
 if built:world.execute_game_command(world.make_world_command(Cmd.Kind.SET_PRODUCTION_POLICY,LOOM_CELL,{"mode":0,"limit":1,"active":false}))
 check(built and stocked(208) == 20 and stocked(209) == 0 and stocked(210) == 0,"chain begins with real raw fibers, never injected rope or fabric")
 return built
func final_checks(final: Dictionary) -> void:
 check(stocked(208) == 0 and final.debris.all(func(x:Dictionary):return x.material_id != 208),"all twenty raw fibers consumed exactly once by Loom dependencies")
 check(world.get_block_state(LOOM_CELL).materials == [6,6],"upstream Loom retains separate two-plank construction receipt")
