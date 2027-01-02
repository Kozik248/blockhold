extends SceneTree
const I = preload("res://scripts/world/structural_integrity_manager.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const F = preload("res://tests/natural_start_fixture.gd")
const V = preload("res://scripts/system/map_start_validator.gd")
const SEEDS = [1,2,17,42,12345,77777,424242,987654,2147483647,54321,891,1203,4567,76543,1729,40479,65537,999983,20261022,314159]
var rows:Array = []
var checks:int = 0
var failures:int = 0
func check(ok:bool,message:String) -> void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+message)
func _initialize() -> void:call_deferred("run")
func run() -> void:
 var scene:Node3D = load("res://scenes/main.tscn").instantiate()
 var world:VoxelWorldManager = scene.get_node("VoxelWorldManager")
 world.generate_on_ready = false
 world.enable_controls = false
 world.map_layout = "siege.v1"
 root.add_child(scene)
 current_scene = scene
 for frame in range(5):await process_frame
 var flow:Node = scene.get_node("GameFlowManager")
 var seeds:Array=F.selected_seeds(SEEDS)
 for seed_value in seeds:
  world.island_seed = seed_value
  check(world.map_layout=="siege.v1","actual authored siege profile retained for each generated seed")
  var started:bool = flow.start_new_game()
  var deadline := Time.get_ticks_msec()+1200000
  while (world.is_world_generating() or not world.game_session.active) and Time.get_ticks_msec()<deadline:await process_frame
  for frame in range(15):await physics_frame
  var pf:VoxelPathfinder = world.get_node("VoxelPathfinder")
  while pf._ordinary_pending and Time.get_ticks_msec()<deadline:await physics_frame
  flow.pause_game()
  var validation_start:int = Time.get_ticks_usec()
  var validation:Dictionary = V.inspect_start(world)
  var validation_msec:float = (Time.get_ticks_usec()-validation_start)/1000.0
  check(validation.ready and validation.valid,"seed %s ordinary start validates: %s" % [seed_value,validation.issues])
  check(validation.wood_contacts>0 and validation.fiber_contacts>0 and (not validation.stone_contact.is_empty() or not validation.stone_excavation_plan.is_empty()),"seed %s wood/fiber have real work contacts; stone has a direct contact or bounded three-mine excavation witness" % seed_value)
  var workers := world.get_workers()
  var row := {"map_layout":world.map_layout,"seed":seed_value,"started":started,"ready":not world.is_world_generating() and not pf._ordinary_pending,"worker_count":workers.size(),"spawn_cells":[],"all_spawns_walkable":true,"unique_spawns":true,"same_component":true,"reachable_trees":0,"reachable_fiber":0,"trees":0,"fiber":0,"moves":[]}
  var seen:Dictionary = {}
  var component:Dictionary = {}
  if not workers.is_empty():
   var start_id:int = I.index_of(workers[0].current_cell)
   var queue:Array[int] = [start_id]
   component[start_id]=true
   var index := 0
   while index<queue.size():
    var point_id:int=queue[index]
    index+=1
    if not pf.astar.has_point(point_id):continue
    for other in pf.astar.get_point_connections(point_id):
     if not component.has(other) and not pf.astar.is_point_disabled(other):component[other]=true;queue.append(other)
  row.validation_msec=validation_msec
  row.validation=validation
  row.component_size=component.size()
  for worker in workers:
   var cell:Vector3i=worker.current_cell
   row.spawn_cells.append([cell.x,cell.y,cell.z])
   row.unique_spawns = row.unique_spawns and not seen.has(cell)
   seen[cell]=true
   row.all_spawns_walkable = row.all_spawns_walkable and pf.is_walkable(cell)
   row.same_component = row.same_component and component.has(I.index_of(cell))
  for tree in world.get_trees():
   var kind:String = "fiber" if tree.harvest_kind=="fiber_plant" else "trees"
   row[kind]+=1
   for direction:Vector3i in VoxelPathfinder.CARDINAL:
    var found:=false
    for dy in range(-1,2):
     var cell:Vector3i=tree.cell+direction+Vector3i.UP*dy
     if pf.is_walkable(cell) and component.has(I.index_of(cell)):found=true;break
    if found:row["reachable_"+kind]+=1;break
  var attack_spawn:Vector3i=world._island_enemy_spawn()
  var attack_route:Array[Vector3i]=pf.find_path_from_occupied_start(attack_spawn,world.base_cell)
  check(attack_spawn.x>80 and attack_route.any(func(cell:Vector3i):return cell.x==64 and cell.z>=60 and cell.z<=67),"natural eastern enemy approach crosses the actual narrow passage")
  var terrain_hash := world.voxels.hex_encode().sha256_text()
  for worker in workers:
   var from_cell:Vector3i=worker.current_cell
   var target:=Vector3i(-1,-1,-1)
   for next_id in pf.astar.get_point_connections(I.index_of(from_cell)):
    var pos:Vector3=pf.astar.get_point_position(next_id)
    var cell:=Vector3i(pos.floor())
    # AStar positions are surface centres; use actual ID decoding instead.
    cell=I.cell_of(next_id)
    if pf.is_walkable(cell) and not seen.has(cell) and not pf.astar.is_point_disabled(next_id):target=cell;break
   var move:Dictionary={"entity_id":world.get_entity_id(worker),"speed":worker.move_speed,"from":[from_cell.x,from_cell.y,from_cell.z],"target":[target.x,target.y,target.z],"accepted":false,"arrived":false}
   if target.x>=0:
    flow.resume_game()
    move.accepted=worker.move_to(target)
    var last_tick:=Engine.get_physics_frames()+12*Engine.physics_ticks_per_second
    while worker.is_moving and Engine.get_physics_frames()<last_tick:await physics_frame
    move.arrived=worker.current_cell==target and not worker.is_moving
    flow.pause_game()
    seen.erase(from_cell);seen[worker.current_cell]=true
   row.moves.append(move)
  row.terrain_unchanged=terrain_hash==world.voxels.hex_encode().sha256_text()
  check(row.ready and row.worker_count==4 and row.unique_spawns and row.all_spawns_walkable and row.same_component,"seed %s has four unique supported civilians in one ordinary component" % seed_value)
  check(row.reachable_trees>0 and row.reachable_fiber>0,"seed %s independently surveyed natural wood/fiber access" % seed_value)
  for move in row.moves:check(move.accepted and move.arrived and move.speed==1.5,"seed %s actual default-speed Jolt movement for civilian %s" % [seed_value,move.entity_id])
  check(row.terrain_unchanged and Engine.time_scale==1.0,"seed %s needs no injected terrain or accelerated simulation for spawn egress" % seed_value)
  rows.append(row)
  var f:=FileAccess.open("res://output/siege-starts.json",FileAccess.WRITE)
  f.store_string(JSON.stringify({"rows":rows,"time_scale":Engine.time_scale,"seed_count":rows.size()},"  "));f.close()
  print("SURVEY ",JSON.stringify(row))
 check(not seeds.is_empty() and rows.size()==seeds.size(),"all distinct selected natural seeds completed")
 await F.close(self)
 print("%s: siege map starts (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures])
 quit(0 if failures==0 else 1)
