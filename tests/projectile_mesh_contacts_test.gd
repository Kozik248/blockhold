extends SceneTree
const Contact = preload("res://scripts/combat/projectile_mesh_contacts.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: "+message)
func run() -> void:
	var visual := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.17
	mesh.bottom_radius = 0.23
	mesh.height = 1.8
	mesh.radial_segments = 8
	visual.mesh = mesh
	root.add_child(visual)
	check(Contact.entry(Vector3(-1,0,0),Vector3(1,0,0),visual) > 0.3,"authored octagonal trunk has finite actual surface contact")
	check(Contact.entry(Vector3.ZERO,Vector3.ZERO,visual) == 0.0,"closed convex trunk contains stationary starting point")
	check(Contact.entry(Vector3(-1,0.7,0.22),Vector3(1,0.7,0.22),visual) < 0.0,"wide click box or broad AABB cannot falsely thicken tapered upper trunk")
	var before := Contact.entry(Vector3(-1,0,0),Vector3(1,0,0),visual)
	visual.transform = Transform3D(Basis(Vector3.UP,0.3),Vector3(5,2,-3))
	check(absf(Contact.entry(visual.to_global(Vector3(-1,0,0)),visual.to_global(Vector3(1,0,0)),visual)-before) < 0.00001,"authored surface contact retains fraction after rigid transform")
	visual.hide()
	check(Contact.entry(Vector3(-1,0,0),Vector3(1,0,0),visual) < 0.0,"hidden removed cover is ignored")
	visual.free()
	print("%s: projectile mesh contacts (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
