extends "res://diagnostics/training-visible-focus.gd"
## Authored front formation six cells forward; ordinary explicit Attack handles visible targets outside the guard area.
func guard_all() -> bool:
 var pf:VoxelPathfinder=world.get_node("VoxelPathfinder");var ids:Array[int]=[]
 var knight:WorkerAI=null
 for actor:WorkerAI in world.get_workers():
  if actor.role==WorkerAI.Role.KNIGHT:ids.append(world.get_entity_id(actor));knight=actor
 if ids.is_empty():return false
 var cell:Vector3i=Vector3i(-1,-1,-1);var score:float=INF
 for point:int in pf.astar.get_point_ids():
  var candidate:Vector3i=I.cell_of(point);var d:float=Vector3(candidate).distance_squared_to(Vector3(world.base_cell+Vector3i(6,0,0)))
  if d<score and not pf.find_path_from_occupied_start(knight.current_cell,candidate).is_empty():cell=candidate;score=d
 if cell.x<0:return false
 if not check(world.execute_game_command(world.make_game_command(Cmd.Kind.DEFEND,ids,cell)).accepted==ids.size(),"ordinary group Defend places actual paid army near crystal"):return false
 var cells:Dictionary={}
 for actor:WorkerAI in world.get_workers():
  if actor.role==WorkerAI.Role.KNIGHT:cells[actor.unit_order.cell]=true
 active.group_guard_cells=cells.keys();active.front_guard_goal=cell;active.defense_strategy="six_cell_frontline_plus_explicit_visible_group_Attack"
 active.frontline_crystal_distances=[]
 for stand:Vector3i in cells:active.frontline_crystal_distances.append(world.to_global(pf.surface_position(stand)).distance_to(world.get_home_crystal().global_position))
 checkpoint()
 return check(cells.size()==ids.size(),"ordinary group planner gives distinct actual guard destinations")
