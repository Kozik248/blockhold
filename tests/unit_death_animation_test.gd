extends "res://tests/station_recipe_physics_test.gd"
const RackFixture = preload("res://tests/rack_fixture.gd")
func _ghosts() -> Array:
 return world.get_node("Effects").get_children().filter(func(child): return child.name.begins_with("UnitDeathVisual") or child.get_script() == preload("res://scripts/combat/unit_death_visual.gd"))
func _run() -> void:
 var scene := Fixture.create(self,true)
 current_scene = scene
 world = scene.get_node("VoxelWorldManager")
 world.visual_feedback_enabled = true
 world._feedback_budget = 20
 var worker := world.get_workers()[0] as WorkerAI
 worker.set_physics_process(false)
 var rack := world.get_weapon_rack()
 rack.set_active(true)
 _check(RackFixture.supply(world,rack),"fixture supplies a physical sword")
 worker.reset_to(rack.get_access_cell(worker.current_cell))
 worker.autonomy_enabled = true
 _check(rack.request_equip(worker) and rack.equip(worker),"knight owns a paid original item")
 var item_id := worker.equipment_resource_id
 var next_id: int = world._entity_registry.next_id
 _check(world.spawn_unit_death_feedback(worker) == null,"living actor cannot create a misleading death effect")
 worker.take_damage(10000)
 var ghosts := _ghosts()
 _check(worker.state == WorkerAI.State.DEAD and not worker.is_alive() and not worker.visible and ghosts.size() == 1,"worker dies immediately while one separate cosmetic figure remains")
 var ghost := ghosts[0] as Node3D
 _check(ghost.find_children("*","CollisionObject3D",true,false).is_empty() and not ghost.is_in_group("voxel_workers") and not ghost.is_in_group("voxel_enemies"),"death copy has no collider, navigation actor or battle membership")
 _check(ghost.has_node("MeshInstance3D/HumanoidRig/Skeleton3D") and ghost.has_node("Sword") and ghost.has_node("Shield"),"copy preserves original articulated silhouette and visible equipment")
 _check(world._entity_registry.next_id == next_id,"death visual never allocates a persistent identity")
 worker.take_damage(10000)
 _check(_ghosts().size() == 1,"repeat lethal damage cannot duplicate a death copy")
 var saved := world.serialize()
 var swords: Array = saved.debris.filter(func(item: Dictionary): return item.resource_id == item_id)
 _check(swords.size() == 1 and saved.workers.is_empty() and not saved.has("death_visuals"),"logical death and one original dropped sword are independent of cosmetic lifetime")
 paused = true
 var transform := ghost.transform
 for frame in range(5): await process_frame
 _check(ghost.transform.is_equal_approx(transform),"pause freezes the detached death animation")
 paused = false
 if DisplayServer.get_name() != "headless":
  root.size = Vector2i(1280,800)
  scene.get_node("MainHUD").hide()
  scene.get_node("HUD").hide()
  scene.get_node("CameraBase").set_view(ghost.global_position+Vector3.UP*0.7,25,-25,5,true)
  await create_timer(0.2).timeout
  await RenderingServer.frame_post_draw
  _check(root.get_texture().get_image().save_png("res://output/unit-death-animation.png") == OK,"GPU captures a cosmetic fallen model while the soldier is already dead")
 var ghost_ref: WeakRef = weakref(ghost)
 _check(await _until(func(): return ghost_ref.get_ref() == null,3.0),"copy retires automatically after its short authored animation")
 world.get_enemy_spawner().spawn_cell = Vector3i(8,0,3)
 var enemy: EnemyAI = world.get_enemy_spawner().spawn_enemy()
 enemy.set_physics_process(false)
 var events := [0]
 enemy.removed_from_battle.connect(func(defeat: bool):
  if defeat: events[0] += 1)
 enemy.take_damage(10000)
 _check(not enemy.is_alive() and events[0] == 1 and _ghosts().size() == 1,"enemy defeat is reported immediately once, independent of its cosmetic copy")
 await process_frame
 _check(not is_instance_valid(enemy) and _ghosts().size() == 1,"dead enemy can be freed without freeing or driving the detached animation")
 var snap := world.serialize()
 _check(world.deserialize(snap) == OK,"ordinary snapshot restores while a death animation is active")
 await process_frame
 _check(_ghosts().is_empty(),"Load retires old-world visuals rather than replaying deaths")
 world.visual_feedback_enabled = false
 var extra := Fixture.extra_worker(world,Vector3i(6,0,4))
 extra.take_damage(10000)
 _check(_ghosts().is_empty(),"visual-feedback setting suppresses death copies without suppressing logical death")
 world.visual_feedback_enabled = true
 world.max_feedback_effects = 1
 for effect in world.get_node("Effects").get_children(): effect.free()
 world._feedback_budget = 20
 for cell in [Vector3i(7,0,4),Vector3i(9,0,4)]:
  var victim := Fixture.extra_worker(world,cell)
  victim.health = 0
  world.spawn_unit_death_feedback(victim)
 _check(world.get_node("Effects").get_child_count() == 1,"death visuals share the global active-effect cap")
 for effect in world.get_node("Effects").get_children(): effect.free()
 world._feedback_budget = 0
 var budget_victim := Fixture.extra_worker(world,Vector3i(10,0,4))
 budget_victim.health = 0
 _check(world.spawn_unit_death_feedback(budget_victim) == null,"death copy respects the common per-tick cosmetic budget")
 scene.free()
 await process_frame
 print("%s: unit death animation (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
