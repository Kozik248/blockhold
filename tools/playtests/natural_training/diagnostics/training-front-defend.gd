extends "res://diagnostics/training-first-scenario.gd"
## Fresh actual economy; ordinary group Defend on open ground six cells toward
## the authored siege approach. No map edits, damage/HP/rule/time changes.
var front_defenders:Dictionary={}
var front_coverage_checked:bool=false
func focus_visible_target() -> void:
 for actor:WorkerAI in live_army():
  var id:int=world.get_entity_id(actor)
  if not front_defenders.has(id) and actor.unit_order.kind==3:
   check(actor.automatic_targeting,"ordinary front Defend retains enabled target acquisition")
   front_defenders[id]=actor.get_equipment_resource_id()
 active.front_defenders_verified=front_defenders.duplicate()
func observe(force:bool=false) -> void:
 super.observe(force)
 if is_instance_valid(world) and world.game_session.active and world.game_session.status!=Session.Status.RUNNING and not front_coverage_checked:
  front_coverage_checked=true
  check(front_defenders.size()==4,"all four originally paid defenders were verified in ordinary Defend before terminal result")
func guard_all() -> bool:
 var pf:VoxelPathfinder=world.get_node("VoxelPathfinder")
 var ids:Array[int]=[];var actors:Array[WorkerAI]=[]
 for actor:WorkerAI in world.get_workers():
  if actor.role==WorkerAI.Role.KNIGHT:ids.append(world.get_entity_id(actor));actors.append(actor)
 if ids.is_empty():return false
 var crystal:Vector3=world.get_home_crystal().global_position
 var desired:Vector3=Vector3(world.base_cell+Vector3i(4,0,0))
 var radius:float=preload("res://scripts/combat/unit_order.gd").DEFEND_RADIUS
 var chosen:Vector3i=Vector3i(-1,-1,-1);var score:float=INF
 for point:int in pf.astar.get_point_ids():
  var candidate:Vector3i=I.cell_of(point);var cost:float=Vector3(candidate).distance_squared_to(desired)
  if cost>=score or world.to_global(pf.surface_position(candidate)).distance_to(crystal)>radius-1.5:continue
  var plan:Dictionary=preload("res://scripts/system/group_destinations.gd").plan(world,actors,candidate,actors.size()>1)
  if plan.reason!="":continue
  var covers:bool=true
  for cell:Vector3i in plan.cells.values():
   if world.to_global(pf.surface_position(cell)).distance_to(crystal)>radius-1.5:covers=false;break
  if covers:chosen=candidate;score=cost
 if not check(chosen.x>=0,"own-terrain group preview finds reachable distinct guards covering crystal within actual radius"):return false
 if not check(world.execute_game_command(world.make_game_command(Cmd.Kind.DEFEND,ids,chosen)).accepted==ids.size(),"ordinary group Defend accepts coverage-aware front point"):return false
 var cells:Dictionary={};var coverage:Dictionary={}
 for actor:WorkerAI in actors:
  cells[actor.unit_order.cell]=true
  var distance:float=world.to_global(pf.surface_position(actor.unit_order.cell)).distance_to(crystal)
  coverage[world.get_entity_id(actor)]={"cell":actor.unit_order.cell,"distance_to_crystal":distance,"sword_id":actor.get_equipment_resource_id()}
  check(distance<=radius-1.5,"actual assigned guard covers crystal with geometric margin under unchanged six-unit rule")
 active.group_guard_cells=cells.keys();active.front_guard_goal=chosen;active.defense_strategy="ordinary_front_defend_with_crystal_coverage";active.guard_coverage=coverage;active.guard_radius=radius;checkpoint()
 return check(cells.size()==ids.size(),"ordinary group planner preserves distinct covered destinations")
