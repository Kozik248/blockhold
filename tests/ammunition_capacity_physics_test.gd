extends "res://tests/archer_projectile_physics_test.gd"
const Capacity = preload("res://tests/ammunition_capacity_test.gd")
const Equipment = preload("res://scripts/economy/equipment_catalog.gd")
const Details = preload("res://scripts/ui/unit_selection_details.gd")
func _initialize() -> void:
 Engine.physics_ticks_per_second = 240
 Engine.time_scale = 4.0
 call_deferred("run")
func watch(worker:WorkerAI,world:VoxelWorldManager) -> void:
 worker._feedback.attack_contact.connect(func():
  if Validator.validate(world.serialize()) != OK:publication_errors += 1)
func inspect_count(scene:Node3D,worker:WorkerAI,count:int,capture:bool) -> void:
 var data := Details.capture([worker])
 check(data.text.contains("Amunicja: %d"%count) and data.tooltip.contains("Amunicja: %d"%count),"read-only inspector shows actual remaining individual rounds")
 var marker := worker.get_node_or_null("WornAmmunition") as MeshInstance3D
 check(marker != null and marker.visible == (count > 0),"worn ammunition marker stays until last actual round is spent")
 if DisplayServer.get_name() == "headless":return
 root.size = Vector2i(1280,720)
 var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
 var controller := scene.get_node("PlayerController") as PlayerController
 var hud := scene.get_node("MainHUD") as MainHUD
 var settings := root.get_node("SettingsManager")
 var original:Dictionary = settings.get_settings()
 for scale_value in [0.75,1.0,1.25,1.5]:
  var values := original.duplicate(true)
  values.ui_scale = scale_value
  check(settings.apply_settings(values,false) == OK,"native multi-round inspector scale applies")
  controller.set_selected_workers([worker])
  for frame in range(3):await process_frame
  var label:Label = hud.unit_orders_panel.details
  check(root.get_visible_rect().encloses(hud.unit_orders_panel.get_global_rect()) and label.text.contains("Amunicja: %d"%count),"selected original soldier exposes truthful capacity at every scale")
  var width:float = label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x
  check(width <= label.size.x+1.0,"ammo count at end of visible details is not clipped")
 settings.apply_settings(original,false)
 if capture:
  var camera := scene.get_node("CameraBase/CameraElevation/Camera3D") as Camera3D
  scene.get_node("CameraBase").set_process(false)
  camera.global_position = worker.global_position+Vector3(3,4,6)
  camera.look_at(worker.global_position+Vector3.UP)
  for frame in range(4):await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/ammunition-capacity.png") == OK,"GPU captures partially spent paid magazine and original airborne round")
func run() -> void:
 var scene := Fixture.create(self,true)
 current_scene = scene
 var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
 check(Data.install() and Equipment.load_data(Capacity.catalog()),"install optional v6 four-round fixture using existing authored single-round combat profile")
 var rack := world.get_weapon_rack()
 rack.cell = Vector3i(7,0,3)
 rack.set_active(true)
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.SET_RACK_LOADOUT,[],Vector3i.ZERO,world.get_entity_id(rack),0,{"key":Capacity.KEY})).accepted == 1,"ordinary rack selects exact six-item physical kit")
 for index in range(3):world._register_block(Vector3i(3+index*3,0,6),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
 Fixture.sync(world)
 var ids:Array[int] = []
 for index in range(6):
  var body := world.deposit_resource(([35,33,36,36,36,36][index]) as C.BlockType)
  check(body != null,"actual durable item or individual round enters ordinary stock")
  if body != null:ids.append(body.resource_id)
 var worker := world.get_workers()[0] as WorkerAI
 var worker_id := world.get_entity_id(worker)
 worker.move_speed = 9.0
 worker.autonomy_enabled = true
 worker.take_damage(4.75)
 rack.equipment_changed.connect(func():
  if Validator.validate(world.serialize()) != OK:publication_errors += 1)
 check(await until(func():return rack._loadout_items.size() >= 3,120.0),"native delivery supplies durable gear and first individual arrow")
 check(not rack.has_equipment() and not worker.request_rearm(rack),"partially filled magazine grants neither class nor missing rounds")
 check(await until(func():return rack.has_equipment(),120.0),"native logistics deliver all six original items")
 check(world.execute_game_command(world.make_rearm_command(worker,rack)).accepted == 1 and await until(func():return worker.role == WorkerAI.Role.ARCHER,60.0),"physical arrival equips full four-round kit")
 worker.automatic_targeting = false
 worker.set_physics_process(false)
 var initial := worker.get_equipment_loadout()
 check(initial.items.size() == 6 and worker.Loadout.ammunition_count(initial) == 4 and initial.items.all(func(item:Dictionary):return item.resource_id in ids),"equipped magazine contains exactly the six original paid identities")
 var sequence:Array[int] = []
 for slot:String in ["ammunition","ammunition_2","ammunition_3","ammunition_4"]:
  sequence.append(int(initial.items.filter(func(item:Dictionary):return item.slot == slot)[0].resource_id))
 var sorted_arrows:Array = ids.slice(2);sorted_arrows.sort()
 var ordered:Array = sequence.duplicate();ordered.sort()
 check(sorted_arrows == ordered,"all four independently supplied round IDs fill distinct slots")
 check(worker.health == 120.25 and worker.max_health == 125.0,"four consumable rounds grant no added HP or repair of missing health")
 world.get_enemy_spawner().spawn_cell = Vector3i(7,0,9)
 var enemy := world.get_enemy_spawner().spawn_enemy()
 check(enemy != null,"real hostile target exists within unchanged authored fixture range")
 if enemy == null:scene.free();quit(1);return
 enemy.set_physics_process(false)
 var enemy_id := world.get_entity_id(enemy)
 var initial_health:float = enemy.health
 watch(worker,world)
 for round_index in range(4):
  var remaining := 3-round_index
  check(world.execute_game_command(world.make_game_command(Cmd.Kind.ATTACK,[worker_id],Vector3i.ZERO,enemy_id)).accepted == 1,"ordinary Attack targets actual hostile for next paid round")
  worker.set_physics_process(true)
  var launched := await until(func():return worker.Loadout.ammunition_count(worker.get_equipment_loadout()) == remaining,12.0)
  check(launched,"real cooldown and physics launch exactly the next physical round")
  if not launched:printerr("MULTI AMMO TRACE ",worker.get_equipment_loadout(),worker.state,worker._ranged_remaining);scene.free();quit(1);return
  worker.set_physics_process(false)
  world.set_physics_process(false)
  var flying := world.serialize()
  check(flying.projectiles.size() == 1 and flying.projectiles[0].resource_id == sequence[round_index] and worker.get_equipment_loadout().items.size() == 2+remaining,"one canonical original ID leaves inventory and all other rounds remain owned")
  check(ids.all(func(id:int):return occurrences(flying,id) == 1) and Validator.validate(flying) == OK,"synchronous ownership snapshot contains every original ID exactly once")
  if round_index == 0:
   var bad := flying.duplicate(true)
   bad.workers[0].equipment_loadout.items[2].resource_id = sequence[0]
   check(Validator.validate(bad) != OK and world.deserialize(bad) != OK and world.serialize() == flying,"duplicate live-round ID is rejected before world teardown")
   check(world.execute_game_command(world.make_game_command(Cmd.Kind.RETURN_WORK,[worker_id])).accepted == 1 and world.projectiles.count() == 1,"ordinary return drops remaining five items while preserving fired round")
   check(ids.all(func(id:int):return occurrences(world.serialize(),id) == 1),"partial-magazine return preserves all six original identities")
   check(world.deserialize(flying) == OK,"restore partly spent live-flight snapshot for real death")
   worker = world.resolve_entity(worker_id) as WorkerAI
   worker.set_physics_process(false)
   var activation_budget:int = world.get_debris_pool().activations_per_frame
   world.get_debris_pool().activations_per_frame = 0
   worker.take_damage(100000.0)
   check(world.projectiles.count() == 1 and ids.all(func(id:int):return occurrences(world.serialize(),id) == 1),"death under exhausted pool drops five remaining originals without duplicating airborne ID")
   check(world.deserialize(flying) == OK,"ordinary Load restores partial magazine and original flying round")
   world.get_debris_pool().activations_per_frame = activation_budget
   worker = world.resolve_entity(worker_id) as WorkerAI
   enemy = world.resolve_entity(enemy_id) as EnemyAI
   worker.set_physics_process(false)
   enemy.set_physics_process(false)
   check(worker.Loadout.ammunition_count(worker.get_equipment_loadout()) == 3 and worker.Loadout.valid_owned(worker.get_equipment_loadout()),"partial magazine retains all durable items through Load")
   watch(worker,world)
  await inspect_count(scene,worker,remaining,round_index == 1)
  world.set_physics_process(true)
  check(await until(func():return world.projectiles.count() == 0,8.0),"real projectile completes with its own original resource ID")
  check(enemy.health == initial_health-7.5*(round_index+1),"each separately paid arrow applies one unchanged authored hit")
  check(ids.all(func(id:int):return occurrences(world.serialize(),id) == 1) and Validator.validate(world.serialize()) == OK,"spent drops and remaining magazine remain disjoint after every hit")
 worker.set_physics_process(true)
 await create_timer(0.8).timeout
 worker.set_physics_process(false)
 check(world.projectiles.count() == 0 and enemy.health == initial_health-30.0,"empty four-round magazine cannot create a fifth shot")
 check(worker.health == 120.25 and worker.max_health == 125.0 and publication_errors == 0,"ammo depletion preserves durable HP and publishes only complete valid ownership")
 enemy.despawn() # Recovery is civilian work; the live hostile correctly prevents safe collection.
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.RETURN_WORK,[worker_id])).accepted == 1,"ordinary return restores actual civilian for recovery")
 worker.move_speed = 9.0
 worker.set_physics_process(true)
 var recovered := await until(func():return world.get_weapon_rack().has_equipment(),180.0)
 check(recovered,"real recovery and logistics refill rack with all four recovered physical arrows")
 if not recovered:print("TRACE recovery state=",worker.state," cell=",worker.current_cell," rack=",world.get_weapon_rack().get_equipment_loadout()," tasks=",world.get_task_manager().tasks," pool=",world.get_debris_pool().activations_per_frame)
 if recovered:
  rack = world.get_weapon_rack()
  check(world.execute_game_command(world.make_rearm_command(worker,rack)).accepted == 1 and await until(func():return worker.role == WorkerAI.Role.ARCHER,60.0),"civilian walks to refilled rack and receives recovered magazine")
  var reloaded := worker.get_equipment_loadout()
  check(reloaded.items.size() == 6 and worker.Loadout.ammunition_count(reloaded) == 4 and reloaded.items.all(func(item:Dictionary):return item.resource_id in ids),"reloaded four-round kit uses all original IDs instead of free replacement rounds")
  worker.automatic_targeting = false
  world.get_enemy_spawner().spawn_cell = Vector3i(7,0,9)
  enemy = world.get_enemy_spawner().spawn_enemy()
  check(enemy != null,"fresh hostile appears after safe physical recovery")
  if enemy == null:scene.free();quit(1);return
  enemy.set_physics_process(false)
  enemy_id = world.get_entity_id(enemy)
  check(world.execute_game_command(world.make_game_command(Cmd.Kind.ATTACK,[worker_id],Vector3i.ZERO,enemy_id)).accepted == 1 and await until(func():return worker.Loadout.ammunition_count(worker.get_equipment_loadout()) == 3,12.0),"one actually recovered round launches again after real rearming")
  worker.set_physics_process(false)
  check(await until(func():return world.projectiles.count() == 0,8.0) and ids.all(func(id:int):return occurrences(world.serialize(),id) == 1),"second cycle retains all six paid identities after actual contact")
 scene.free()
 print("%s: paid four-round native cycle (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
