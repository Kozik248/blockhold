extends SceneTree
const Contact = preload("res://scripts/combat/projectile_contacts.gd")
const Reference = preload("res://tests/projectile_contacts_reference.gd")
const Cases = preload("res://tests/projectile_contacts_test.gd")
class QueryActor extends Node3D:
 var _world: Node3D
 var faction_id := 2
 var alive := true
 func is_alive() -> bool: return alive
var checks := 0
var failures := 0
func check(ok: bool, message: String) -> void:
 checks += 1
 if not ok:
  failures += 1
  if failures < 12: printerr("FAIL: "+message)
func same(actual: Dictionary, expected: Dictionary) -> bool:
 for key: String in ["valid","hit","kind","entity_id","anchor"]:
  if actual[key] != expected[key]: return false
 return is_equal_approx(actual.t,expected.t) and actual.point.is_equal_approx(expected.point)
func compare(world: Node3D, start: Vector3, finish: Vector3, actors: Array, source: int, faction: int, allies: bool) -> void:
 var expected := Reference.trace(world,start,finish,actors,source,faction,allies)
 var snapshot := Contact.prepare(world,actors)
 var actual := Contact.trace_prepared(world,start,finish,snapshot,source,faction,allies)
 check(same(actual,expected),"prepared/original closed contact equivalence at query"+str(checks))
func _initialize() -> void: call_deferred("run")
func run() -> void:
 var world := Cases.GeometryWorld.new()
 root.add_child(world)
 var factory := Cases.new()
 var rng := RandomNumberGenerator.new()
 rng.seed = 159753
 var actors: Array = []
 for index in range(64):
  var value := QueryActor.new()
  value._world = world
  value.faction_id = 1 if index%3 == 0 else 2
  world.add_child(value)
  value.position = Vector3(rng.randf_range(2,125),rng.randf_range(2,12),rng.randf_range(2,125))
  world.registry.register(value)
  var collider := CollisionShape3D.new()
  collider.name = "CollisionShape3D"
  var capsule := CapsuleShape3D.new()
  collider.shape = capsule
  value.add_child(collider)
  capsule.radius = rng.randf_range(0.1,1.4)
  capsule.height = capsule.radius*2.0+rng.randf_range(0,2)
  # Transform the query capsule; actor physics is disabled and never stepped.
  var basis := Basis.from_euler(Vector3(rng.randf_range(-PI,PI),rng.randf_range(-PI,PI),rng.randf_range(-PI,PI)))
  basis = basis.scaled(Vector3(rng.randf_range(0.2,2.0)*(-1.0 if index%4 == 0 else 1.0),rng.randf_range(0.2,2.0),rng.randf_range(0.2,2.0)))
  basis.x += basis.y*0.3
  collider.transform = Transform3D(basis,Vector3.ZERO)
  actors.append(value)
 var identity: int = world.registry.next_id
 for index in range(1600):
  var start := Vector3(rng.randf_range(0,127.9),rng.randf_range(0,16),rng.randf_range(0,127.9))
  var finish := Vector3(rng.randf_range(-2,130),rng.randf_range(-2,18),rng.randf_range(-2,130))
  compare(world,start,finish,actors,0,1,index%2 == 0)
 for index in range(640):
  var value: Node3D = actors[index%actors.size()]
  var center: Vector3 = value.get_node("CollisionShape3D").global_position
  var axis := Vector3(rng.randf_range(-1,1),rng.randf_range(-1,1),rng.randf_range(-1,1)).normalized()*2.0
  compare(world,center-axis,center+axis,actors,world.existing_entity_id(actors[(index+1)%actors.size()]),1,index%2 == 0)
 for endpoint: Vector3 in [Vector3.ZERO,Vector3(127.99,2,5),Vector3(1,2,5),Vector3(4,2,5)]:
  compare(world,endpoint,endpoint,actors,0,1,false)
 var empty := Contact.prepare(world,[])
 check(not Contact.trace_prepared(world,Vector3(-1,2,5),Vector3(1,2,5),empty,0,1,false).valid,"outside start rejected")
 check(not Contact.trace_prepared(world,Vector3(1,2,5),Vector3(NAN,2,5),empty,0,1,false).valid,"nonfinite endpoint rejected")
 var other := Cases.GeometryWorld.new()
 root.add_child(other)
 check(not Contact.trace_prepared(other,Vector3(1,2,5),Vector3(2,2,5),empty,0,1,false).valid,"prepared data cannot cross world identity")
 var crowded: Array = []
 crowded.resize(Contact.MAX_CANDIDATES+1)
 check(not Contact.prepare(world,crowded).valid,"bounded snapshot rejects excessive raw candidates")
 var tangent := factory.actor(world,Vector3(4,2,5),2)
 var duplicate: Array = [tangent,tangent,tangent]
 compare(world,Vector3(1,2,5.5),Vector3(10,2,5.5),duplicate,0,1,false)
 compare(world,Vector3(1,2,5),Vector3(3.5,2,5),duplicate,0,1,false)
 world.boxes[Vector3i(3,2,5)] = AABB(Vector3(3.5,1.5,4.5),Vector3.ONE)
 compare(world,Vector3(1,2,5),Vector3(10,2,5),duplicate,0,1,false)
 world.boxes.clear()
 var metrics := {"candidates":0,"capsules":0}
 var snapshot := Contact.prepare(world,actors)
 Contact.trace_prepared(world,Vector3(1,1,1),Vector3(1.01,1,1),snapshot,0,1,false,metrics)
 check(metrics.candidates == 64 and metrics.capsules < 4,"broad phase avoids exact capsule solves for clearly distant actors")
 check(world.registry.next_id == identity+1,"batch query preserves registry counter after single explicit tangent registration")
 world.position = Vector3(13,4,-7)
 world.rotation.y = 0.6
 compare(world,world.to_global(Vector3(1,2,5)),world.to_global(Vector3(10,2,5)),duplicate,0,1,false)
 world.free()
 other.free()
 factory.free()
 print("%s: prepared projectile contacts (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
