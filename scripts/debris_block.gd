class_name DebrisBlock
extends RigidBody3D
## Tworzony tylko dla odłączonego voxela. Mesh i Shape są współdzielone.

var _quiet_time := 0.0


func configure(block_mesh: BoxMesh, block_shape: BoxShape3D) -> void:
	mass = 2.0
	can_sleep = true
	sleeping = false # Nowy gruz ma najpierw SPAŚĆ.
	continuous_cd = true
	linear_damp = 0.1
	angular_damp = 0.3
	collision_layer = 4 # Warstwa 3: gruz.
	collision_mask = 1 | 2 | 4 # Podłoże, chunk, pozostały gruz.
	max_contacts_reported = 4
	var visual := MeshInstance3D.new()
	visual.name = "MeshInstance3D"
	visual.mesh = block_mesh
	add_child(visual)
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	collision.shape = block_shape
	add_child(collision)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	# Jolt również usypia automatycznie. Ten warunek jawnie ustawia sleep,
	# ale dopiero po stabilnym kontakcie, nigdy w apogeum lotu.
	var quiet := state.get_contact_count() > 0 \
		and state.linear_velocity.length_squared() < 0.0025 \
		and state.angular_velocity.length_squared() < 0.0025
	_quiet_time = _quiet_time + state.step if quiet else 0.0
	if _quiet_time >= 0.5:
		state.sleeping = true # Nie freeze: uderzenie może obudzić gruz.
	if state.transform.origin.y < -30.0:
		queue_free.call_deferred() # Kill-Z, poza callbackiem solvera.
