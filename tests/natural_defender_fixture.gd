extends "res://tests/natural_economy_twenty_seed_test.gd"
var automatic_plank_producer_seen:bool=false
var automatic_sword_producer_seen:bool=false

func mine_contact(material:int) -> Dictionary:
 var pf:VoxelPathfinder=world.get_node("VoxelPathfinder")
 var supports:Array[Vector3i]=[]
 for point:int in pf.astar.get_point_ids():supports.append(I.cell_of(point))
 supports.sort_custom(func(a:Vector3i,b:Vector3i):return Vector3(a).distance_squared_to(Vector3(world.base_cell))<Vector3(b).distance_squared_to(Vector3(world.base_cell)))
 for stand:Vector3i in supports:
  for direction:Vector3i in VoxelPathfinder.CARDINAL:
   for dy:int in range(3):
    var target:Vector3i=stand+direction+Vector3i.UP*dy
    if world.get_voxel_material(target)!=material:continue
    var task:Dictionary={"type":TaskManager.TaskType.MINE,"target_cell":target}
    for actor:WorkerAI in world.get_workers():
     if actor._block_work_cell(task,stand)!=target or pf.find_path(actor.current_cell,stand).is_empty():continue
     # Single-cell mining can erase the only stair out of an earned quarry.
     # This authored strategy preserves a real route to every original peer.
     var removed:Array[Vector3i]=[target]
     var return_available:bool=true
     var return_cell:Vector3i=actor.current_cell
     for peer:WorkerAI in world.get_workers():
      if pf.find_path_avoiding_cells(stand,peer.current_cell,removed).is_empty():
       return_available=false;break
      if peer!=actor:return_cell=peer.current_cell
     if return_available:return {"actor":actor,"target":target,"stand":stand,"return_cell":return_cell}
 return {}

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


func stockpile_site() -> Vector3i:
 var pf:VoxelPathfinder=world.get_node("VoxelPathfinder")
 var supports:Array[Vector3i]=[]
 for point:int in pf.astar.get_point_ids():supports.append(I.cell_of(point))
 supports.sort_custom(func(a:Vector3i,b:Vector3i):return Vector3(a).distance_squared_to(Vector3(world.base_cell))<Vector3(b).distance_squared_to(Vector3(world.base_cell)))
 for support:Vector3i in supports:
  var cell:Vector3i=support+Vector3i.UP
  if not world.can_place_blueprint(cell,C.BlockType.STOCKPILE):continue
  if absi(cell.x-world.base_cell.x)<=2 and absi(cell.z-world.base_cell.z)<=2:continue
  var separated:bool=true
  for other:Vector3i in world.block_states:
   if absi(cell.x-other.x)<3 and absi(cell.z-other.z)<3:separated=false;break
  if not separated:continue
  var contacts:int=0
  for direction:Vector3i in VoxelPathfinder.CARDINAL:
   if pf.can_step(support,support+direction):contacts+=1
  if contacts>=3:return cell
 return Vector3i(-1,-1,-1)

func paid_stockpile(key:String) -> bool:
 var pf:VoxelPathfinder=world.get_node("VoxelPathfinder")
 if not check(await until(func():return not pf._ordinary_pending,15.0),"ordinary graph settles before open stockpile site selection"):return false
 var cell:Vector3i=stockpile_site()
 if not check(cell.x>=0,"ordinary open stockpile site stays clear of station contacts"):return false
 if not check(world.execute_game_command(world.make_world_command(Cmd.Kind.BLUEPRINT,cell,{"block":C.BlockType.STOCKPILE,"rotation":0})).accepted==1,"ordinary paid stockpile blueprint accepted"):return false
 if not check(await until(func():return world.get_voxel_material(cell)==C.BlockType.STOCKPILE,180.0),"real civilian builds stockpile with one earned plank"):return false
 if not check(world.get_block_state(cell).materials==[C.BlockType.WOOD_PLANK],"stockpile receipt consumes one original physical plank"):return false
 if not check(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_STOCKPILE_FILTER,cell,{"material_key":key,"max_count":1})).accepted==1,"normal stockpile filter reserves one space for "+key):return false
 if not active.has("stockpiles"):active.stockpiles=[]
 active.stockpiles.append({"cell":cell,"material_key":key,"max_count":1});checkpoint()
 return true

func prepare_sword_warehouse() -> bool:
 active.stage="first_defender_warehouse";checkpoint()
 # The rack used one first-batch plank; use its remaining sibling to build
 # the ore pallet before asking the Carpenter to publish another two planks.
 if not await paid_stockpile("ore"):return false
 var carpenter:Vector3i=active.carpenter
 active.production_strategy="ordinary_rack_demand_without_duplicate_manual_sword_or_plank_batches"
 if not check(await until(func():return automatic_plank_producer_seen or physical_count(C.BlockType.WOOD_PLANK)>=2,15.0),"ordinary asynchronous rack dependency activates paid plank production"):return false
 if not check(await until(func():return physical_count(C.BlockType.WOOD_PLANK)==2,180.0),"one further original natural log becomes exactly two new planks"):return false
 if not await paid_stockpile("wood_plank"):return false
 return true

func finish_probe(ok:bool) -> void:
 active.first_defender_completed=ok
 active.first_defender_game_seconds=world.game_session.elapsed_seconds
 rows.append(active.duplicate(true));checkpoint()
 var f=FileAccess.open("res://output/natural-first-defender-final.var",FileAccess.WRITE);f.store_var(world.serialize());f.close()
 await F.close(self)
 print("%s: natural first defender (%d checks,%d failures)" % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)

func run() -> void:
 if not await exercise(12345,"siege.v1"):
  await finish_probe(false);return
 active.initial_remaining_log_ids=[]
 for body:DebrisBlock in world.get_loose_resources():
  if body.material_id==C.BlockType.WOOD_LOG:active.initial_remaining_log_ids.append(body.resource_id)
 active.first_plank_game_seconds=active.elapsed_game_seconds
 active.stage="first_defender_mining"
 for material:int in [C.BlockType.STONE,C.BlockType.STONE,C.BlockType.ORE]:
  var pf:VoxelPathfinder=world.get_node("VoxelPathfinder")
  if not check(await until(func():return not pf._ordinary_pending,15.0),"ordinary graph settles before additional resource survey"):
   await finish_probe(false);return
  var contact:Dictionary=mine_contact(material)
  var miner:WorkerAI
  var targets:Array[Vector3i]=[]
  if not contact.is_empty():
   miner=contact.actor;targets.append(contact.target)
  elif material==C.BlockType.STONE:
   var report:Dictionary=V.inspect_start(world)
   var plan:Dictionary=report.stone_excavation_plan
   if not plan.is_empty():targets.assign(plan.targets);miner=world.get_workers()[0]
  if not check(not targets.is_empty(),"ordinary material%s has direct work or an actual return-preserving excavation plan" % material):
   await finish_probe(false);return
  if contact.has("stand"):
   if not check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,[world.get_entity_id(miner)],contact.stand)).accepted==1,"ordinary Move chooses surveyed return-preserving mining contact"):
    await finish_probe(false);return
   if not check(await until(func():return not miner.is_moving and miner.current_cell==contact.stand,120.0),"real miner reaches safe contact before removing its chosen resource"):
    await finish_probe(false);return
   if not active.has("safe_mining_contacts"):active.safe_mining_contacts=[]
   active.safe_mining_contacts.append({"target":contact.target,"stand":contact.stand,"return_cell":contact.return_cell})
  for target:Vector3i in targets:
   if not await mine(miner,target):
    await finish_probe(false);return
  if contact.has("return_cell"):
   if not check(await until(func():return not pf._ordinary_pending,15.0),"actual graph settles before checking preserved quarry exit"):
    await finish_probe(false);return
   if not check(not pf.find_path(miner.current_cell,contact.return_cell).is_empty(),"actual post-mining route still connects miner and settlement"):
    await finish_probe(false);return
  check(world.execute_game_command(world.make_game_command(Cmd.Kind.STOP,[world.get_entity_id(miner)])).accepted==1,"normal Stop releases completed extra mining")
  check(world.execute_game_command(world.make_game_command(Cmd.Kind.RETURN_WORK,[world.get_entity_id(miner)])).accepted==1,"normal Return work restores extra miner autonomy")
 if not check(await until(func():return physical_count(C.BlockType.STONE)==2 and physical_count(C.BlockType.ORE)==1,20.0),"real ordinary excavations publish exactly two stone and one ore"):
  await finish_probe(false);return
 active.stage="first_defender_stations";checkpoint()
 var forge:Vector3i=station_site(C.BlockType.FORGE)
 if not check(forge.x>=0,"reachable ordinary Forge site exists"):
  await finish_probe(false);return
 check(world.execute_game_command(world.make_world_command(Cmd.Kind.BLUEPRINT,forge,{"block":C.BlockType.FORGE,"rotation":0})).accepted==1,"ordinary paid Forge blueprint accepted")
 var rack_cell:Vector3i=station_site(C.BlockType.WEAPON_RACK)
 if not check(rack_cell.x>=0,"reachable ordinary rack site exists"):
  await finish_probe(false);return
 check(world.execute_game_command(world.make_world_command(Cmd.Kind.BLUEPRINT,rack_cell,{"block":C.BlockType.WEAPON_RACK,"rotation":0})).accepted==1,"ordinary paid rack blueprint accepted")
 active.forge=forge;active.rack=rack_cell
 if not check(await until(func():return world.get_voxel_material(forge)==C.BlockType.FORGE and world.get_voxel_material(rack_cell)==C.BlockType.WEAPON_RACK,180.0),"earned stone and planks fund actual Forge and rack"):
  await finish_probe(false);return
 var tm:TaskManager=world.get_task_manager()
 if not check(await until(func():return tm.tasks.any(func(task:Dictionary):return task.type==TaskManager.TaskType.SUPPLY_RACK and task.target_cell==rack_cell),5.0),"ordinary completed rack creates actual pending sword demand"):await finish_probe(false);return
 var diagnostics=preload("res://scripts/ui/work_diagnostics.gd")
 var snapshot:Dictionary=diagnostics.capture(tm);var missing_sword:bool=false
 for task:Dictionary in tm.tasks:
  if task.type==TaskManager.TaskType.SUPPLY_RACK and task.target_cell==rack_cell:missing_sword=int(diagnostics.task_reason(tm,task,snapshot).missing.get(C.BlockType.SWORD,0))==1
 check(missing_sword,"actual rack diagnostic requires one paid sword before warehouse bootstrap")
 if not await prepare_sword_warehouse():
  await finish_probe(false);return
 active.stage="first_defender_supply";checkpoint()
 if not check(await until(func():var rack=world.get_rack_at(rack_cell);return rack!=null and rack.has_equipment(),180.0),"ordinary rack demand produces and supplies paid sword from natural ore and plank"):
  await finish_probe(false);return
 var rack=world.get_rack_at(rack_cell)
 var paid_id:int=int(rack.get_equipment_loadout().items[0].resource_id)
 active.sword_resource_id=paid_id
 var actor:WorkerAI=world.get_workers()[0]
 check(world.execute_game_command(world.make_rearm_command(actor,rack)).accepted==1,"normal Rearm accepts paid natural rack")
 var equipped:bool=await until(func():return actor.role==WorkerAI.Role.KNIGHT and not actor.get_equipment_loadout().is_empty(),120.0)
 check(equipped,"original civilian physically reaches rack and becomes paid first knight")
 if equipped:check(int(actor.get_equipment_loadout().items[0].resource_id)==paid_id,"equipped knight owns the exact paid rack sword ID")
 active.stage="first_defender_complete" if equipped else "first_defender_failed"
 await finish_probe(equipped)

func _start_natural_world(seed_value:int,map_layout:String) -> VoxelWorldManager:
 return await F.start(self,seed_value,map_layout)

func exercise(seed_value:int,map_layout:String="single.v1") -> bool:
 active={"map_layout":map_layout,"seed":seed_value,"completed":false,"stage":"generate","mine_results":[],"time_scale":Engine.time_scale}
 world=await _start_natural_world(seed_value,map_layout)
 if not check(is_instance_valid(world),"ordinary normal scene generation completes"):return false
 var flow:Node=current_scene.get_node("GameFlowManager")
 var pf:VoxelPathfinder=world.get_node("VoxelPathfinder")
 var report:Dictionary=V.inspect_start(world)
 if not check(report.ready and report.valid,"start validator exposes first work opportunities"):return false
 if not check(world.get_workers().size()==4 and world.block_states.is_empty() and world.get_loose_resources().is_empty(),"normal start has exactly four civilians and zero injected buildings/items"):return false
 for actor:WorkerAI in world.get_workers():
  if not check(actor.move_speed==1.5 and actor.role==WorkerAI.Role.CIVILIAN,"normal civilian speed and role preserved"):return false
 if not check(Engine.time_scale==1.0,"no simulation acceleration"):return false
 var terrain:PackedByteArray=world.voxels.duplicate()
 var tree:TreeEntity=world.resolve_entity(report.wood_contact.entity_id)
 var tree_ref:WeakRef=weakref(tree)
 active.stage="wood"
 active.tree_cell=tree.cell
 checkpoint()
 flow.resume_game()
 if not check(world.execute_game_command(world.make_game_command(Cmd.Kind.CHOP,[],Vector3i.ZERO,world.get_entity_id(tree))).accepted==1,"ordinary Chop command accepted"):return false
 if not check(await until(func():return tree_ref.get_ref()==null or not tree_ref.get_ref().is_available(),120.0),"actual natural tree is harvested"):return false
 if not check(await until(func():return count(C.BlockType.WOOD_LOG)==3,10.0),"three real loose wood items are published"):return false
 if not check(world.voxels==terrain,"wood did not require injected or edited terrain"):return false
 if not check(await until(func():return not pf._ordinary_pending,15.0),"post-harvest ordinary graph completes"):return false
 flow.pause_game()
 report=V.inspect_start(world)
 if not check(report.ready and report.valid,"post-harvest validator remains coherent"):return false
 active.stone_access=report.stone_access
 active.stage="stone"
 var targets:Array=[]
 if report.stone_access=="direct":targets=[report.stone_contact.target]
 else:targets=report.stone_excavation_plan.targets
 var actor:WorkerAI=world.get_workers()[0]
 flow.resume_game()
 for target:Vector3i in targets:
  if not await mine(actor,target):return false
 if not check(await until(func():return physical_count(C.BlockType.STONE)>=1,15.0),"actual natural stone receipt exists"):return false
 if not check(world.execute_game_command(world.make_game_command(Cmd.Kind.STOP,[world.get_entity_id(actor)])).accepted==1,"normal Stop releases completed mining assignment for construction"):return false
 # Stop is a persistent player hold, including in a one-cell excavation.
 # Use the visible normal Do pracy command before expecting automatic work/yield.
 if not check(int(actor.unit_order.kind)==2 and actor.assigned_marker()==null,"Stop preserves explicit hold and releases mining assignment"):return false
 if not check(world.execute_game_command(world.make_game_command(Cmd.Kind.RETURN_WORK,[world.get_entity_id(actor)])).accepted==1 and int(actor.unit_order.kind)==0,"ordinary Return work restores autonomy before construction traffic"):return false
 if not check(await until(func():return count(C.BlockType.STONE)>=1 and not pf._ordinary_pending,20.0),"harvested stone is physically available to builders"):return false
 active.stone_before_build=physical_count(C.BlockType.STONE)
 active.stage="carpenter"
 checkpoint()
 var station:Vector3i=choose_carpenter()
 if not check(station.x>=0,"ordinary terrain has a reachable legal carpenter placement"):return false
 active.carpenter=station
 if not check(world.execute_game_command(world.make_world_command(Cmd.Kind.BLUEPRINT,station,{"block":C.BlockType.CHOPPING_BLOCK,"rotation":0})).accepted==1,"normal carpenter blueprint accepted"):return false
 if not check(await until(func():return world.get_voxel_material(station)==C.BlockType.CHOPPING_BLOCK,180.0),"civilian collects earned stone and physically constructs first carpenter"):return false
 active.stage="plank"
 checkpoint()
 if not check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,station)).accepted==1,"normal default carpenter Craft command accepted"):return false
 if not check(await until(func():return count(C.BlockType.WOOD_PLANK)==2,180.0),"civilian delivers harvested wood, performs work and publishes first actual two-plank batch"):return false
 if not check(count(C.BlockType.WOOD_LOG)==2 and count(C.BlockType.WOOD_PLANK)==2,"paid carpentry recipe consumes one of three earned logs and yields two real planks"):return false
 if not check(physical_count(C.BlockType.STONE)==int(active.stone_before_build)-1,"carpenter consumed exactly one earned physical stone"):return false
 for worker:WorkerAI in world.get_workers():
  if not check(worker.is_alive() and worker.move_speed==1.5 and worker.role==WorkerAI.Role.CIVILIAN,"all four original civilians survive first economy at default speed"):return false
 active.completed=true
 active.stage="first_plank_batch_complete"
 active.logs=count(C.BlockType.WOOD_LOG)
 active.planks=count(C.BlockType.WOOD_PLANK)
 active.elapsed_game_seconds=world.game_session.elapsed_seconds
 return true

func physical_count(material:int) -> int:
 var ids:Dictionary={}
 for body:Node3D in world.get_node("Debris").get_children():
  if body is DebrisBlock and (not body.pool_active or body.pool_release_pending):continue
  if not (body is DebrisBlock or body is StoredResource):continue
  if int(body.material_id)==material:ids[body.resource_id]=true
 for actor:WorkerAI in world.get_workers():
  if int(actor.carried_material)==material:ids[actor.carried_resource_id]=true
 return ids.size()
