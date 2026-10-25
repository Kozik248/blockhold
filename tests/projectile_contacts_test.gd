extends SceneTree
const Contact = preload("res://scripts/combat/projectile_contacts.gd")
const Registry = preload("res://scripts/system/entity_registry.gd")
class GeometryWorld extends Node3D:
	var registry := Registry.new()
	var boxes: Dictionary = {}
	func existing_entity_id(actor: Node) -> int: return registry.existing_id(actor)
	func get_voxel_material(cell: Vector3i) -> int: return 2 if boxes.has(cell) else 0
	func get_block_state(cell: Vector3i) -> Dictionary: return {"anchor":cell}
	func get_cell_collision_boxes(cell: Vector3i) -> Array[AABB]:
		var result: Array[AABB] = []
		if boxes.has(cell): result.append(boxes[cell])
		return result
class Actor extends CharacterBody3D:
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
		printerr("FAIL: "+message)
func actor(world: GeometryWorld, point: Vector3, faction: int) -> Actor:
	var result := Actor.new()
	result.collision_layer = 0
	result.collision_mask = 0
	result._world = world
	result.faction_id = faction
	var collider := CollisionShape3D.new()
	collider.name = "CollisionShape3D"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.5
	capsule.height = 2.0
	collider.shape = capsule
	result.add_child(collider)
	world.add_child(result)
	result.position = point
	world.registry.register(result)
	return result
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var world := GeometryWorld.new()
	root.add_child(world)
	var shooter := actor(world,Vector3(1,2,5),1)
	var near := actor(world,Vector3(4,2,5),2)
	var far := actor(world,Vector3(7,2,5),2)
	var source := world.existing_entity_id(shooter)
	var near_id := world.existing_entity_id(near)
	var far_id := world.existing_entity_id(far)
	var next_id := world.registry.next_id
	var start := Vector3(1,2,5)
	var finish := Vector3(10,2,5)
	var hit := Contact.trace(world,start,finish,[far,shooter,near,near],source,1,false)
	check(hit.valid and hit.kind == "actor" and hit.entity_id == near_id and is_equal_approx(hit.t,2.5/9.0),"closest mask-zero capsule wins independently of candidate order and duplicate entries")
	check(Contact.trace(world,start,finish,[near,far,shooter],source,1,false).entity_id == near_id,"reordered candidates retain same nearest actor")
	near.faction_id = 1
	check(Contact.trace(world,start,finish,[near,far,shooter],source,1,false).entity_id == near_id,"friendly actor physically blocks when ally-pass disabled")
	check(Contact.trace(world,start,finish,[near,far,shooter],source,1,true).entity_id == far_id,"explicit ally-pass reaches hostile beyond friendly actor")
	near.faction_id = 0
	check(Contact.trace(world,start,finish,[near,far],source,1,true).entity_id == near_id,"neutral actor remains a physical blocker")
	near.alive = false
	check(Contact.trace(world,start,finish,[near,far],source,1,false).entity_id == far_id,"dead actor does not absorb a new projectile")
	near.alive = true
	near.get_node("CollisionShape3D").disabled = true
	check(Contact.trace(world,start,finish,[near,far],source,1,false).entity_id == far_id,"disabled capsule is excluded")
	near.get_node("CollisionShape3D").disabled = false
	world.boxes[Vector3i(6,2,5)] = AABB(Vector3(6,1.5,4.5),Vector3.ONE)
	check(Contact.trace(world,start,finish,[near,far],source,1,false).entity_id == near_id,"near actor wins before later terrain")
	near.position.x = 9.0
	hit = Contact.trace(world,start,finish,[near,far],source,1,false)
	check(hit.kind == "terrain" and hit.anchor == Vector3i(6,2,5) and is_equal_approx(hit.t,5.0/9.0),"nearest terrain wins before both farther actors")
	far.position.x = 6.5
	check(Contact.trace(world,start,finish,[far],source,1,false).kind == "terrain","terrain wins exact capsule-face tie")
	world.boxes.clear()
	near.position = far.position
	hit = Contact.trace(world,start,finish,[far,near],source,1,false)
	check(hit.entity_id == mini(near_id,far_id),"equal actor contacts use stable existing ID")
	check(Contact.trace(world,start,Vector3(3,2,5),[near,far],source,1,false).kind == "none","finite segment excludes capsules beyond its endpoint")
	check(Contact.trace(world,far.position,far.position,[far],source,1,false).t == 0.0,"point beginning inside another actor contacts at zero")
	check(Contact.trace(world,start,start,[shooter],source,1,false).kind == "none","stationary round ignores its original shooter")
	var unregistered := Actor.new()
	unregistered._world = world
	world.add_child(unregistered)
	check(world.existing_entity_id(unregistered) == 0,"pure ID lookup never registers an unregistered actor")
	var other := GeometryWorld.new()
	root.add_child(other)
	var foreign := actor(other,Vector3(2,2,5),2)
	check(Contact.trace(world,start,finish,[foreign,unregistered],source,1,false).kind == "none","foreign world and unregistered actors are excluded")
	hit = Contact.trace(world,Vector3(127,2,5),Vector3(130,2,5),[],source,1,false)
	check(hit.valid and hit.kind == "boundary" and hit.point.x < 128.0 and hit.point.x > 127.99 and hit.t > 0.3 and hit.t < 0.34,"outgoing segment clips to finite upper world boundary")
	hit = Contact.trace(world,Vector3(1,2,5),Vector3(-2,2,5),[],source,1,false)
	check(hit.valid and hit.kind == "boundary" and hit.point.x == 0.0 and is_equal_approx(hit.t,1.0/3.0),"outgoing negative segment clips at lower boundary")
	check(not Contact.trace(world,Vector3(-1,2,5),finish,[],source,1,false).valid,"outside start rejects without scanning")
	check(not Contact.trace(world,start,Vector3(NAN,2,5),[],source,1,false).valid,"nonfinite finish rejects")
	var crowded: Array = []
	crowded.resize(Contact.MAX_CANDIDATES+1)
	check(not Contact.trace(world,start,finish,crowded,source,1,false).valid,"candidate count is explicitly bounded")
	world.position = Vector3(13,4,-7)
	world.rotation.y = 0.6
	hit = Contact.trace(world,world.to_global(start),world.to_global(finish),[far,near,shooter],source,1,false)
	check(hit.valid and hit.kind == "actor" and hit.entity_id == near_id and hit.point.is_equal_approx(world.to_global(start.lerp(finish,hit.t))),"translated rotated world retains nearest contact and global point")
	for index in range(100): Contact.trace(world,world.to_global(start),world.to_global(finish),[near,far],source,1,false)
	check(world.registry.next_id == next_id,"repeated mixed queries preserve identity counter, including unregistered actor")
	other.free()
	world.free()
	print("%s: projectile contacts (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
