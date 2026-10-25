extends "res://tests/combat_group_contact_physics_test.gd"
const Indexer=preload("res://scripts/world/structural_integrity_manager.gd")
func finish(scene:Node) -> void:
 current_scene=null;scene.free();await process_frame
 print("%s: hostile transit melee route CPU (%d checks,%d failures)" % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
func run() -> void:
 var scene:Node3D=F.create(self,true);current_scene=scene
 var world:VoxelWorldManager=scene.get_node("VoxelWorldManager")
 world._register_block(Vector3i(5,0,3),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK);F.sync(world)
 var fighters:Array[WorkerAI]=[world.get_workers()[0],F.extra_worker(world,Vector3i(3,0,5),true)]
 var raw_ids:Array[int]=[]
 for index in range(2):
  var body:Node3D=world.deposit_resource(C.BlockType.SWORD,Vector3i(5,0,3))
  if not check(body!=null,"physical controlled sword stock exists"):await finish(scene);return
  raw_ids.append(body.resource_id)
 var rack:WeaponRack=world.get_weapon_rack();rack.cell=Vector3i(7,0,3);rack.set_active(true)
 for index in range(2):
  var actor:WorkerAI=fighters[index];actor.autonomy_enabled=true;actor.set_physics_process(true)
  if not check(await until(func():return rack.has_equipment(),25.0),"ordinary hauling supplies actual funded rack"):await finish(scene);return
  check(world.execute_game_command(world.make_rearm_command(actor,rack)).accepted==1,"ordinary Rearm reserves paid item")
  if not check(await until(func():return actor.role==WorkerAI.Role.KNIGHT,25.0),"native actor physically equips funded sword"):await finish(scene);return
  var point:Vector3i=Vector3i(7+index*2,0,7)
  check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,[world.get_entity_id(actor)],point)).accepted==1,"ordinary Move stages controlled approach")
  if not check(await until(func():return actor.current_cell==point and not actor.is_moving,20.0),"real capsule reaches staged cell"):await finish(scene);return
  check(world.execute_game_command(world.make_game_command(Cmd.Kind.STOP,[world.get_entity_id(actor)])).accepted==1,"explicit Stop fixes friendly contact stand")
 for z:int in [6,8]:
  for y:int in [1,2]:world._register_block(Vector3i(10,y,z),C.BlockType.STONE,0,C.BlockType.STONE)
 F.sync(world)
 for frame in range(3):await physics_frame
 var spawner:EnemySpawner=world.get_enemy_spawner();spawner.spawn_cell=Vector3i(10,0,7)
 var enemy:EnemyAI=spawner.spawn_enemy()
 if not check(enemy!=null,"real stationary hostile occupies controlled transit cell"):await finish(scene);return
 enemy.max_health=1000.0;enemy.health=1000.0;enemy.set_physics_process(false)
 var actor:WorkerAI=fighters[0];var buddy:WorkerAI=fighters[1];var pf:VoxelPathfinder=world.get_node("VoxelPathfinder")
 check(buddy.current_cell==Vector3i(9,0,7) and buddy.unit_order.kind==Orders.Kind.STOP,"other friendly real capsule owns west contact without yielding")
 var goal:Vector3i=actor._find_intercept_cell(enemy)
 check(goal==Vector3i(11,0,7),"east stand is the only free reachable actual melee contact")
 var alternative:Array[Vector3i]=pf.find_path_avoiding_cells(actor.current_cell,goal,[enemy.current_cell])
 check(not alternative.is_empty() and enemy.current_cell not in alternative,"native graph has a route around the target body")
 var blocked_escape:Vector3i=Vector3i(6,0,3)
 var escape:Array[Vector3i]=pf.find_path_from_occupied_start(Vector3i(5,0,3),Vector3i(7,0,3),[blocked_escape])
 check(not escape.is_empty(),"occupied stockpile start retains an escape around excluded first neighbor")
 check(blocked_escape not in escape,"occupied-start escape never enters excluded first neighbor")
 var disabled:bool=pf.astar.is_point_disabled(Indexer.index_of(enemy.current_cell))
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.ATTACK,[world.get_entity_id(actor)],Vector3i.ZERO,world.get_entity_id(enemy))).accepted==1,"ordinary explicit Attack accepts real hostile")
 check(await until(func():return actor.is_moving and not actor._path.is_empty(),5.0),"ordinary melee pursuit publishes real motor path")
 var planned:Array[Vector3i]=actor._path.duplicate()
 check(enemy.current_cell not in planned,"melee pursuit never plans transit through the target capsule when a free alternative exists")
 check(pf.astar.is_point_disabled(Indexer.index_of(enemy.current_cell))==disabled,"contact query restores the shared graph point flags")
 var contacts:bool=await until(func():return CombatRules.can_melee(actor,enemy),20.0)
 check(contacts,"real Jolt actor physically reaches valid contact around occupied target")
 check(await until(func():return enemy.health<enemy.max_health,4.0),"ordinary cooldown damages actual hostile after physical approach")
 check(buddy.current_cell==Vector3i(9,0,7) and buddy.unit_order.kind==Orders.Kind.STOP,"route preserves other friendly Stop ownership")
 var saved:Dictionary=world.serialize();var bytes:PackedByteArray=var_to_bytes(saved)
 check(V.validate(saved)==OK and world.deserialize(saved)==OK,"actual combat state validates and loads")
 check(var_to_bytes(saved)==bytes,"Load preserves caller bytes")
 var restored:Array[int]=[]
 for unit:WorkerAI in world.get_workers():restored.append(unit.get_equipment_resource_id())
 check(raw_ids.all(func(id:int):return restored.count(id)==1),"each original funded sword survives exactly once")
 var output=FileAccess.open("res://output/hostile-transit-route.json",FileAccess.WRITE)
 output.store_string(JSON.stringify({"goal":goal,"planned":planned,"alternative":alternative,"enemy_cell":enemy.current_cell if is_instance_valid(enemy) else Vector3i(10,0,7),"contacts":contacts,"checks":checks,"failures":failures,"scope":"Controlled flat fixture, two paid knights, stationary1000HP diagnostic hostile only. No natural-loss causal claim or reference parameter."},"  "));output.close()
 await finish(scene)
