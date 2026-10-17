extends "res://tests/station_recipe_physics_test.gd"
const RackFixture = preload("res://tests/rack_fixture.gd")
func _run() -> void:
 var scene := Fixture.create(self,true)
 current_scene = scene
 world = scene.get_node("VoxelWorldManager")
 var worker := world.get_workers()[0] as WorkerAI
 worker.set_physics_process(false)
 var rack := world.get_weapon_rack()
 rack.set_active(true)
 _check(RackFixture.supply(world,rack),"fixture supplies one original physical sword")
 worker.reset_to(rack.get_access_cell(worker.current_cell))
 worker.autonomy_enabled = true
 _check(rack.request_equip(worker) and rack.equip(worker),"real rack equips the original sword")
 # Arrange adjacent actors; native physics is enabled separately below.
 worker.current_cell = Vector3i(3,0,3)
 worker.global_position = world.to_global(world.get_node("VoxelPathfinder").surface_position(worker.current_cell))
 world.get_enemy_spawner().spawn_cell = Vector3i(4,0,3)
 var enemy: EnemyAI = world.get_enemy_spawner().spawn_enemy()
 _check(enemy != null,"native hostile exists at valid adjacent contact")
 if enemy == null:
  scene.free()
  quit(1)
  return
 enemy.set_physics_process(false)
 var contacts := [0,0]
 worker._feedback.attack_contact.connect(func(): contacts[0] += 1)
 enemy._feedback.attack_contact.connect(func(): contacts[1] += 1)
 var rig: Node3D = worker.get_node("MeshInstance3D/HumanoidRig")
 var enemy_rig: Node3D = enemy.get_node("MeshInstance3D/HumanoidRig")
 var collider: Transform3D = worker.get_node("CollisionShape3D").transform
 worker.command_attack(enemy)
 var hp := enemy.health
 worker._feedback.begin_tick()
 worker._tick_knight(worker.knight_attack_seconds * 0.5)
 worker._feedback.update_motion(false,0.0)
 var sword := worker.get_node("Sword") as MeshInstance3D
 var windup := sword.transform
 _check(enemy.health == hp and contacts[0] == 0,"wind-up applies no early or speculative damage/contact")
 _check(rig.skeleton.get_bone_pose_rotation(3).get_euler().x > 0.0 and is_equal_approx(worker._feedback._facing,PI*0.5),"actual combat clock raises striking arm and faces the current opponent")
 var logical := worker.serialize()
 worker._feedback.set_combat(enemy.global_position,1.0)
 worker._feedback.update_motion(false,0.0)
 _check(not sword.transform.is_equal_approx(windup) and rig.skeleton.get_bone_pose_rotation(3).get_euler().x < -1.2,"public Sword mesh follows the bone through the actual contact pose")
 _check(worker.serialize() == logical and enemy.health == hp and contacts[0] == 0 and worker.get_node("CollisionShape3D").transform == collider,"visual progress cannot advance clocks, hit, transfer inventory or move the collider")
 worker._tick_knight(worker.knight_attack_seconds * 0.5)
 worker._feedback.update_motion(false,0.0)
 _check(enemy.health == hp-worker.knight_damage and contacts[0] == 1 and worker._combat_time == 0.0,"one real cooldown completion confirms exactly one hit on the contact tick")
 _check(is_equal_approx(worker._feedback._attack_progress,1.0),"committed hit keeps the contact pose even though the gameplay clock resets")
 var whp := worker.health
 enemy._combat_target = worker
 enemy._feedback.begin_tick()
 enemy._tick_combat(enemy.melee_attack_seconds * 0.5)
 enemy._feedback.update_motion(false,0.0)
 _check(worker.health == whp and contacts[1] == 0 and enemy_rig.skeleton.get_bone_pose_rotation(3).get_euler().x > 0.0,"hostile uses its own wind-up without early damage")
 enemy._tick_combat(enemy.melee_attack_seconds * 0.5)
 enemy._feedback.update_motion(false,0.0)
 _check(worker.health == whp-enemy.melee_damage and contacts[1] == 1 and is_equal_approx(enemy._feedback._attack_progress,1.0),"hostile contact is synchronized with its actual damage callback")
 _check(rig.skeleton.get_bone_pose_rotation(1).get_euler().x < -0.3,"real damage adds a local head recoil")
 var hurt: float = worker._feedback._hurt
 paused = true
 for frame in range(4): await process_frame
 _check(is_equal_approx(worker._feedback._hurt,hurt) and contacts == [1,1],"pause freezes recoil and emits no delayed attacks")
 paused = false
 await create_timer(0.3).timeout
 _check(is_zero_approx(worker._feedback._hurt) and rig.skeleton.get_bone_pose_rotation(1).is_equal_approx(Quaternion.IDENTITY),"recoil returns to rest without healing or repeating damage")
 worker.abort_task("visual test interrupt")
 _check(worker._feedback._attack_progress < 0.0 and is_zero_approx(worker._feedback._hurt),"interrupt clears derived combat and hurt pose")
 var saved := world.serialize()
 var worker_id := world.get_entity_id(worker)
 _check(world.deserialize(saved) == OK,"snapshot with paid equipment and partial combat health restores")
 worker = world.resolve_entity(worker_id)
 worker.set_physics_process(false)
 _check(worker._feedback._attack_progress < 0.0 and not saved.workers[0].has("attack_progress") and worker.equipment_resource_id > 0,"load reconstructs resting visuals while preserving physical equipment")
 # Panic visual responds to the actual civilian state, then disappears on state change.
 var civilian := Fixture.extra_worker(world,Vector3i(6,0,4))
 civilian.set_physics_process(false)
 civilian.state = WorkerAI.State.FLEEING
 civilian._update_visual_feedback(0.1,false)
 var civilian_rig: Node3D = civilian.get_node("MeshInstance3D/HumanoidRig")
 _check(civilian_rig.skeleton.get_bone_pose_rotation(2).get_euler().x < -2.0,"actual fleeing state has a readable raised-arm panic pose even when the route is blocked")
 civilian.state = WorkerAI.State.IDLE
 civilian._update_visual_feedback(0.0,false)
 _check(civilian_rig.skeleton.get_bone_pose_rotation(2).is_equal_approx(Quaternion.IDENTITY),"leaving panic returns civilian arms to rest")
 # Native Jolt/AI loop: one real hit, then explicit STOP must clear the next wind-up.
 enemy = null
 for candidate in get_nodes_in_group("voxel_enemies"):
  if candidate is EnemyAI and candidate.get("_world") == world: enemy = candidate
 _check(enemy != null,"restored hostile is available for native Jolt combat")
 if enemy != null:
  enemy.set_physics_process(false)
  enemy.health = 1000
  enemy.max_health = 1000
  var before_native := enemy.health
  worker.autonomy_enabled = true
  worker.automatic_targeting = false
  worker.set_physics_process(true)
  _check(worker.command_attack(enemy),"native explicit attack accepts the restored opponent")
  _check(await _until(func(): return enemy.health < before_native,8.0),"native physics lands a real synchronized hit")
  _check(enemy.health == before_native-worker.knight_damage,"first native contact deals one ordinary hit")
  worker.command_stop()
  await physics_frame
  await process_frame
  _check(worker._feedback._attack_progress < 0.0,"STOP clears stale combat pose on the simulation boundary")
  worker.set_physics_process(false)
  if DisplayServer.get_name() != "headless":
   root.size = Vector2i(1280,800)
   scene.get_node("MainHUD").hide()
   scene.get_node("HUD").hide()
   worker._feedback.set_combat(enemy.global_position,0.6)
   worker._feedback.update_motion(false,0.0)
   enemy._feedback.set_combat(worker.global_position,1.0)
   enemy._feedback.update_motion(false,0.0)
   civilian.state = WorkerAI.State.FLEEING
   civilian._update_visual_feedback(0.1,false)
   scene.get_node("CameraBase").set_view(world.to_global(Vector3(4.5,0.8,3.5)),20,-25,7,true)
   await process_frame
   await process_frame
   await RenderingServer.frame_post_draw
   _check(root.get_texture().get_image().save_png("res://output/combat-animation.png") == OK,"GPU captures real combat bones, arm-bound weapons and panic pose")
 scene.free()
 await process_frame
 print("%s: combat animation (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
