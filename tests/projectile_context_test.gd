extends SceneTree
const Runtime = preload("res://scripts/combat/projectile_runtime.gd")
const Original = preload("res://tests/projectile_runtime_reference.gd")
const Registry = preload("res://scripts/system/entity_registry.gd")
const Profile = preload("res://tests/archer_fixture.gd")
class TestWorld extends Node3D:
 var _world_loading := false
 var _generation_active := false
 var _command_epoch := 1
 var registry := Registry.new()
 var workers: Array = []
 var events: Array = []
 var hook: Callable
 func existing_entity_id(value: Node) -> int: return registry.existing_id(value)
 func resolve_entity(id: int) -> Node: return registry.resolve(id)
 func get_workers(_all: bool = true) -> Array: return workers
 func get_home_crystal() -> Node3D: return null
 func get_voxel_material(_cell: Vector3i) -> int: return 0
 func get_block_state(cell: Vector3i) -> Dictionary: return {"anchor":cell}
 func get_cell_collision_boxes(_cell: Vector3i) -> Array[AABB]: return []
 func spawn_resource_with_id(material: int, point: Vector3, id: int) -> Node3D:
  events.append({"material":material,"position":point,"id":id})
  if hook.is_valid():
   var invoke := hook
   hook = Callable()
   invoke.call()
  return null
class Actor extends CharacterBody3D:
 var _world: Node3D
 var faction_id := 2
 var health := 80.0
 func is_alive() -> bool: return health > 0.0
 func take_typed_damage(amount: float, _kind: int, _attacker: Node3D) -> void: health -= amount
var checks := 0
var failures := 0
func check(ok: bool, message: String) -> void:
 checks += 1
 if not ok:
  failures += 1
  printerr("FAIL: "+message)
func actor(world: TestWorld, point: Vector3) -> Actor:
 var value := Actor.new()
 value.collision_layer = 0
 value.collision_mask = 0
 value._world = world
 var collider := CollisionShape3D.new()
 collider.name = "CollisionShape3D"
 var shape := CapsuleShape3D.new()
 shape.radius = 0.28
 shape.height = 1.7
 collider.shape = shape
 value.add_child(collider)
 world.get_node("Enemies").add_child(value)
 value.position = point
 world.registry.register(value)
 return value
func shot(id: int, position: Vector3, age: float = 0.0) -> Dictionary:
 return {"resource_id":id,"material_id":36,"material_key":"fixture_arrow","position":position,"velocity":Vector3(8,0,0),"age":age,"source_id":999,"source_faction":1,"profile":Profile.profile()}
func setup(use_original: bool) -> Dictionary:
 var world := TestWorld.new()
 root.add_child(world)
 for label: String in ["Enemies","Environment"]:
  var child := Node3D.new()
  child.name = label
  world.add_child(child)
 var runtime: Node3D = Original.new() if use_original else Runtime.new()
 world.add_child(runtime)
 runtime.configure(world)
 return {"world":world,"runtime":runtime}
func replacement(use_original: bool, change_epoch: bool) -> void:
 var setup_data := setup(use_original)
 var world: TestWorld = setup_data.world
 var runtime: Node3D = setup_data.runtime
 var target := actor(world,Vector3(4,2,5))
 var expired := shot(100,target.position,4.0)
 runtime.restore([expired,shot(101,Vector3(1,2,8))])
 var restored: Array = [shot(100,Vector3(8,2,5)),shot(101,Vector3(9,2,8))]
 world.hook = func():
  if change_epoch: world._command_epoch += 1
  runtime.restore(restored)
 await physics_frame
 runtime.advance(1.0/60.0)
 check(world.events.size() == 1,"replacement never re-finishes restored original ID; epoch="+str(change_epoch))
 check(runtime.serialize() == restored,"replacement retains complete restored shot state; epoch="+str(change_epoch))
 var visuals: Dictionary = runtime.get("_visuals")
 check(visuals.has(100) and visuals[100].global_position.is_equal_approx(world.to_global(restored[0].position)),"old iteration never overwrites restored visual; epoch="+str(change_epoch))
 check(target.health == 80.0,"stale hit never damages actor after replacing context; epoch="+str(change_epoch))
 world.free()
func mutation(use_original: bool) -> void:
 var setup_data := setup(use_original)
 var world: TestWorld = setup_data.world
 var runtime: Node3D = setup_data.runtime
 var first := actor(world,Vector3(4,2,5))
 var farther := actor(world,Vector3(7,2,8))
 var created: Array = []
 world.hook = func(): created.append(actor(world,Vector3(1.2,2,8)))
 runtime.restore([shot(100,first.position),shot(101,Vector3(1,2,8))])
 await physics_frame
 runtime.advance(1.0/60.0)
 check(created.size() == 1,"impact observer introduces actor synchronously")
 check(world.events.size() == 2 and runtime.count() == 0,"following shot sees actor added by previous impact observer in same step")
 check(created.size() == 1 and is_equal_approx(created[0].health,72.5) and farther.health == 80.0,"fresh nearest actor receives exactly one typed hit")
 world.free()
func _initialize() -> void: call_deferred("run")
func run() -> void:
 var original := "--original" in OS.get_cmdline_user_args()
 await replacement(original,true)
 await replacement(original,false)
 await mutation(original)
 print("%s: projectile context (%d checks, %d failures); original=%s."%["PASS" if failures == 0 else "FAIL",checks,failures,original])
 quit(0 if failures == 0 else 1)
