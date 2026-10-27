extends "res://diagnostics/strategy/natural_invasion_crystal_guard_test.gd"
## Strategy experiment: keep later stations separated, then guard the crystal.
## Same natural first-economy chooser, default time, rules and earned inputs.
func station_site(block:int) -> Vector3i:
 var pf:VoxelPathfinder=world.get_node("VoxelPathfinder")
 var supports:Array[Vector3i]=[]
 for point:int in pf.astar.get_point_ids():supports.append(I.cell_of(point))
 supports.sort_custom(func(a:Vector3i,b:Vector3i):return Vector3(a).distance_squared_to(Vector3(world.base_cell))<Vector3(b).distance_squared_to(Vector3(world.base_cell)))
 for support:Vector3i in supports:
  var cell:Vector3i=support+Vector3i.UP
  if not world.can_place_blueprint(cell,block as C.BlockType):continue
  # This authored placement strategy leaves a three-cell horizontal gap
  # from every previous station/blueprint; it never edits natural terrain.
  var separated:bool=true
  for other:Vector3i in world.block_states:
   if absi(cell.x-other.x)<3 and absi(cell.z-other.z)<3:separated=false;break
  if separated:
   for other:Vector3i in world.blueprint_states:
    if absi(cell.x-other.x)<3 and absi(cell.z-other.z)<3:separated=false;break
  if not separated:continue
  var blocked:Array[Vector3i]=[cell,cell+Vector3i.DOWN,cell+Vector3i.DOWN*2]
  for direction:Vector3i in VoxelPathfinder.CARDINAL:
   for dy:int in [-1,0]:
    var stand:Vector3i=cell+direction+Vector3i.UP*dy
    if not pf.is_walkable(stand):continue
    for actor:WorkerAI in world.get_workers():
     if actor._can_reach_position(stand,Vector3(cell)+Vector3.ONE*0.5,cell) and not pf.find_path_avoiding_cells(actor.current_cell,stand,blocked).is_empty():return cell
 return Vector3i(-1,-1,-1)

func arm_two_more() -> bool:
 var saved:Dictionary=world.serialize()
 if not check(SaveValidator.validate(saved)==OK,"actual paid first-knight checkpoint validates before strategy orders"):return false
 var f=FileAccess.open("res://output/natural-defender-before-guard.var",FileAccess.WRITE)
 f.store_var(saved);f.close()
 active.placement_strategy="three_cell_horizontal_separation_from_prior_blocks_and_plans"
 active.before_guard_checkpoint="output/natural-defender-before-guard.var"
 checkpoint()
 return await super.arm_two_more()
