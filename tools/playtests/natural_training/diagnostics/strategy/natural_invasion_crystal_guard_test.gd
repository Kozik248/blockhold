extends "res://diagnostics/strategy/natural_invasion_three_knights_test.gd"
## Measured strategy variant: guard the home crystal before producing reinforcements.
## No game rules, enemies, health, terrain, resources or time scale are changed.
func arm_two_more() -> bool:
 var pf:VoxelPathfinder=world.get_node("VoxelPathfinder")
 if not check(await until(func():return not pf._ordinary_pending,15.0),"coherent ordinary graph available for crystal guard order"):return false
 var knight:WorkerAI=null
 for actor:WorkerAI in world.get_workers():
  if actor.role==WorkerAI.Role.KNIGHT:knight=actor;break
 if not check(knight!=null,"actual first paid knight is alive before crystal guard order"):return false
 var guard:=Vector3i(-1,-1,-1)
 var distance:float=INF
 for point:int in pf.astar.get_point_ids():
  var cell:Vector3i=I.cell_of(point)
  var score:float=Vector3(cell).distance_squared_to(Vector3(world.base_cell))
  if score>=distance or pf.find_path_from_occupied_start(knight.current_cell,cell).is_empty():continue
  guard=cell;distance=score
 if not check(guard.x>=0,"reachable ordinary guard cell nearest home crystal exists"):return false
 active.guard_cell=guard;active.guard_order_game_seconds=world.game_session.elapsed_seconds
 if not check(world.execute_game_command(world.make_game_command(Cmd.Kind.DEFEND,[world.get_entity_id(knight)],guard)).accepted==1,"first paid knight receives actual crystal guard order before further mining"):return false
 checkpoint()
 return await super.arm_two_more()
