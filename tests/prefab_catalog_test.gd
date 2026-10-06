extends SceneTree
## Scene authoring, cache isolation and invalid definitions fail-closed.
const Catalog = preload("res://scripts/block_catalog.gd")
const Definition = preload("res://scripts/block_definition.gd")
var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + label)


func _run() -> void:
	_defaults()
	_custom_editor_data()
	_functional_recipe_and_material()
	_authored_rendering_details()
	_validation()
	Catalog.reload_defaults()
	print("%s: prefab catalogue (%d checks)." % ["PASS" if _failures == 0 else "FAIL", _checks])
	quit(0 if _failures == 0 else 1)


func _defaults() -> void:
	_check(Catalog.buildable_ids().size() == 7, "autoload reads seven PackedScene entries")
	for id: int in Catalog.buildable_ids():
		_check(Catalog.get_scene(id) != null, "every buildable ID retains its PackedScene")
		var instance := Catalog.get_scene(id).instantiate()
		_check(instance is Definition, "each scene root uses exported definition")
		_check(instance.block_id == id and instance.block_name == Catalog.display_name(id), "identity/name come from scene exports")
		_check(instance.build_cost.has(0) or instance.build_cost.has(3), "editor recipe uses ResourceType enum keys")
		_check(Catalog.is_functional(id) == instance.is_functional_entity, "functional classification is editor data")
		instance.free()
	_check(Catalog.craft_inputs(13) == [5] and Catalog.craft_inputs(14) == [3, 6], "editor recipes translate enum to material IDs")
	_check(Catalog.definition(14).scene_name == "Forge", "prefab root name remains stable for the UI")
	_check(Catalog.navigation_obstacle(14) and not Catalog.navigation_obstacle(10), "navigation flags come from prefab exports")


func _custom_editor_data() -> void:
	var root := _cube(42)
	root.block_name = "Edytowalny mur"
	root.build_cost = {1: 2, 3: 1}
	root.greedy_cube = true
	root.nav_obstacle = false
	var parent := Node3D.new()
	parent.name = "AuthoredOffset"
	parent.position = Vector3(4, 2, 3)
	root.add_child(parent)
	var visual := root.get_node("MeshInstance3D")
	var body := root.get_node("StaticBody3D")
	root.remove_child(visual)
	root.remove_child(body)
	parent.add_child(visual)
	parent.add_child(body)
	var scene := _pack(root)
	var revision := Catalog.registry_revision
	_check(Catalog.register_scene(scene), "custom scene registers without a hardcoded ID list")
	_check(Catalog.registry_revision == revision + 1, "registration increments snapshot revision")
	_check(Catalog.display_name(42) == "Edytowalny mur", "custom exported name is used")
	_check(not Catalog.navigation_obstacle(42), "structural bridge respects its authored passable navigation flag")
	_check(Catalog.build_cost(42) == {3: 2, 6: 1}, "cost quantities and exact types are scene data")
	_check(Catalog.dimensions(42) == Vector3i(2, 1, 1), "footprint dimensions derive from CollisionShape3D")
	_check(Catalog.definition(42).anchor_offset == Vector3(-4, -2, -3), "nested authoring transform is normalized")
	_check(Catalog.create_mesh(42).get_aabb().is_equal_approx(AABB(Vector3.ZERO, Vector3(2, 1, 1))), "nested mesh transforms bake into normalized cache")
	_check(Catalog.footprint(42, 1) == [Vector3i.BACK, Vector3i.ZERO], "quarter rotation preserves two cells")
	var preview := Catalog.instantiate_preview(42)
	preview.transform = Catalog.placement_transform(42, 0, Vector3i(8, 5, 9))
	var child := preview.get_child(0)
	var mesh_node := child.find_child("MeshInstance3D", true, false) as MeshInstance3D
	_check(preview.transform * child.transform * parent.transform * mesh_node.transform * Vector3(-1, -.5, -.5) == Vector3(8, 5, 9), "preview wrapper keeps normalization after placement")
	_check(child.get_script() == null and child.process_mode == Node.PROCESS_MODE_DISABLED, "hologram root has no gameplay script")
	preview.free()
	var snapshot := Catalog.snapshot_mesher_definitions()
	_check(_pure(snapshot), "worker snapshot contains no Node, Mesh, Material or other Object")
	var old_vertex: Vector3 = snapshot[42].surfaces[0].arrays[Mesh.ARRAY_VERTEX][0]
	snapshot[42].surfaces[0].arrays[Mesh.ARRAY_VERTEX][0] = Vector3(99, 99, 99)
	var next := Catalog.snapshot_mesher_definitions()
	_check(next[42].surfaces[0].arrays[Mesh.ARRAY_VERTEX][0] == old_vertex, "worker snapshots cannot mutate registry mesh arrays")
	var copy := Catalog.buildable_ids()
	copy.clear()
	_check(Catalog.is_buildable(42), "mutable caller ID list cannot alter cache")
	root.free()


func _functional_recipe_and_material() -> void:
	var root := _cube(45)
	root.block_name = "Pracownia ze sceny"
	root.is_functional_entity = true
	root.craft_inputs = {1: 2, 3: 1}
	root.craft_output = 4
	root.craft_output_count = 3
	root.craft_seconds = 4.5
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.2, 0.4, 0.7, 1)
	material.metallic = 0.7
	material.roughness = 0.27
	root.get_node("MeshInstance3D").material_override = material
	var scene := _pack(root)
	_check(Catalog.register_scene(scene), "custom station registers from prefab metadata")
	_check(Catalog.craft_inputs(45) == [3, 3, 6], "multi-ingredient recipe comes from exported Dictionary")
	_check(Catalog.craft_output_material(45) == 7 and Catalog.craft_output_count(45) == 3 and Catalog.craft_seconds(45) == 4.5, "output and duration are data-driven")
	var cached := Catalog.mesh_material(45, 0) as StandardMaterial3D
	_check(cached != material and cached.metallic == material.metallic and cached.roughness == material.roughness, "baked mesh keeps source material properties without mutating assets")
	_check(material.albedo_color == Color(0.2, 0.4, 0.7, 1) and not material.vertex_color_use_as_albedo, "source material stays editor-authored")
	_check(Catalog.navigation_obstacle(45), "functional default blocks agent occupancy")
	root.free()


func _authored_rendering_details() -> void:
	var root := _cube(46)
	var visual := root.get_node("MeshInstance3D") as MeshInstance3D
	var primitive := BoxMesh.new()
	primitive.size = Vector3.ONE * 0.5
	var arrays: Array = primitive.get_mesh_arrays()
	var source_uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var source_uv2 := PackedVector2Array()
	for uv: Vector2 in source_uv:
		source_uv2.append(uv * 0.5 + Vector2(0.1, 0.2))
	arrays[Mesh.ARRAY_TEX_UV2] = source_uv2
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	visual.mesh = mesh
	visual.rotation.y = PI * 0.5
	visual.scale = Vector3(-0.7, 1.2, 0.7)
	var image := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.5, 0.5, 1.0))
	var texture := ImageTexture.create_from_image(image)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.3, 0.6, 0.8, 0.7)
	material.roughness = 0.9
	material.normal_enabled = true
	material.normal_texture = texture
	material.normal_scale = 0.4
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.uv1_scale = Vector3(2, 3, 1)
	material.uv1_offset = Vector3(0.1, 0.2, 0)
	material.ao_enabled = true
	material.ao_on_uv2 = true
	material.ao_texture = texture
	visual.material_override = material
	var hidden := MeshInstance3D.new()
	hidden.name = "HiddenDetail"
	hidden.visible = false
	hidden.mesh = BoxMesh.new()
	hidden.position = Vector3(50, 0, 0) # Must not affect bounds or cached triangles.
	root.add_child(hidden)
	var hidden_parent := Node3D.new()
	hidden_parent.name = "HiddenBranch"
	hidden_parent.visible = false
	root.add_child(hidden_parent)
	var hidden_child := MeshInstance3D.new()
	hidden_child.name = "HiddenByAncestor"
	hidden_child.mesh = BoxMesh.new()
	hidden_child.position = Vector3(70, 0, 0)
	hidden_parent.add_child(hidden_child)
	var scene := _pack(root)
	_check(Catalog.register_scene(scene), "normal mapped transparent prefab and hidden details register")
	var cached_material := Catalog.mesh_material(46, 0) as StandardMaterial3D
	var properties_preserved := true
	for property: Dictionary in material.get_property_list():
		var name: String = str(property.name)
		if (int(property.usage) & PROPERTY_USAGE_STORAGE) != 0 and not name.begins_with("resource_") and name != "script":
			properties_preserved = properties_preserved and material.get(name) == cached_material.get(name)
	_check(properties_preserved, "all authored StandardMaterial3D rendering properties survive extraction")
	_check(not cached_material.vertex_color_use_as_albedo and cached_material.normal_texture == texture, "normal maps keep vertex-color flags and shared texture")
	var baked: Array = Catalog.create_mesh(46).surface_get_arrays(0)
	_check(baked[Mesh.ARRAY_VERTEX].size() == primitive.get_faces().size(), "hidden mesh and hidden ancestor do not bake into structural chunks")
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var first_index: int = indices[2] # Mirrored child reverses triangle corners.
	_check(baked[Mesh.ARRAY_TEX_UV2][0].is_equal_approx(source_uv2[first_index]), "secondary UV coordinates survive deindexing")
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	var source_tangent := Vector3(tangents[first_index * 4], tangents[first_index * 4 + 1], tangents[first_index * 4 + 2])
	var expected_tangent := visual.basis * source_tangent
	var normal: Vector3 = baked[Mesh.ARRAY_NORMAL][0]
	expected_tangent = (expected_tangent - normal * normal.dot(expected_tangent)).normalized()
	var actual: PackedFloat32Array = baked[Mesh.ARRAY_TANGENT]
	# ArrayMesh packs tangent directions; one quantization unit is ~3e-5.
	_check(Vector3(actual[0], actual[1], actual[2]).distance_to(expected_tangent) < 0.0001, "tangents transform with rotated scaled child mesh")
	_check(is_equal_approx(actual[3], -tangents[first_index * 4 + 3]), "mirrored child corrects tangent handedness")
	var before: PackedFloat32Array = Catalog.snapshot_mesher_definitions()[46].surfaces[0].arrays[Mesh.ARRAY_TANGENT]
	var snapshot := Catalog.snapshot_mesher_definitions()
	snapshot[46].surfaces[0].arrays[Mesh.ARRAY_TANGENT][0] = 100.0
	_check(Catalog.snapshot_mesher_definitions()[46].surfaces[0].arrays[Mesh.ARRAY_TANGENT] == before, "caller tangent edits cannot mutate cached source arrays")
	_check(material.albedo_color == Color(0.3, 0.6, 0.8, 0.7) and material.uv1_scale == Vector3(2, 3, 1), "extraction leaves authored source material untouched")
	root.free()
	var greedy := _cube(47)
	greedy.greedy_cube = true
	greedy.get_node("MeshInstance3D").material_override = material
	_check(not Catalog.register_scene(_pack(greedy)), "non-default PBR material cannot be silently simplified into greedy cubes")
	greedy.free()


func _validation() -> void:
	var good_revision := Catalog.registry_revision
	var duplicate := _pack(_cube(42), true)
	_check(not Catalog.register_scene(duplicate) and Catalog.registry_revision == good_revision, "duplicate ID fails closed and preserves snapshot revision")
	var fixtures: Array[Node3D] = []
	var reserved := _cube(7)
	fixtures.append(reserved)
	var cost := _cube(50)
	cost.build_cost = {5: 1}
	fixtures.append(cost)
	var quantity := _cube(51)
	quantity.build_cost = {0: 0}
	fixtures.append(quantity)
	var missing := _cube(52)
	missing.get_node("MeshInstance3D").free()
	fixtures.append(missing)
	var alignment := _cube(53)
	alignment.get_node("StaticBody3D/CollisionShape3D").position.x += 0.25
	fixtures.append(alignment)
	var root_transform := _cube(54)
	root_transform.position = Vector3.RIGHT
	fixtures.append(root_transform)
	var nonstatic := _cube(55)
	nonstatic.get_node("StaticBody3D/CollisionShape3D").disabled = false
	fixtures.append(nonstatic)
	var functional := _cube(56)
	functional.is_functional_entity = true
	functional.get_node("StaticBody3D/PhysicalCollision").free()
	fixtures.append(functional)
	var bad_craft := _cube(57)
	bad_craft.is_functional_entity = true
	bad_craft.craft_output = 4
	bad_craft.craft_output_count = 1
	fixtures.append(bad_craft)
	var top := _cube(58)
	top.get_node("MeshInstance3D").top_level = true
	fixtures.append(top)
	var cube_hint := _cube(59)
	cube_hint.greedy_cube = true
	cube_hint.get_node("MeshInstance3D").scale.x = 0.5
	fixtures.append(cube_hint)
	for root: Node3D in fixtures:
		var scene := _pack(root)
		_check(not Catalog.register_scene(scene), "invalid editor definition rejected")
		_check(not Catalog.last_errors.is_empty(), "invalid definition exposes a useful error")
		root.free()
	var scenes: Array[PackedScene] = [Catalog.get_scene(2), duplicate]
	scenes.append(duplicate)
	_check(not Catalog.rebuild_registry(scenes), "invalid catalogue replacement is atomic")
	_check(Catalog.is_buildable(14) and Catalog.is_buildable(45), "failed replacement preserves known-good registry")


func _cube(id: int) -> Node3D:
	var root := Definition.new()
	root.name = "CustomBlock"
	root.block_id = id
	var visual := MeshInstance3D.new()
	visual.name = "MeshInstance3D"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(2, 1, 1)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.3, 0.5, 0.7, 1)
	material.roughness = 0.9
	mesh.material = material
	visual.mesh = mesh
	visual.position = Vector3(1, .5, .5)
	root.add_child(visual)
	var body := StaticBody3D.new()
	body.name = "StaticBody3D"
	root.add_child(body)
	var footprint := CollisionShape3D.new()
	footprint.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = Vector3(2, 1, 1)
	footprint.shape = shape
	footprint.position = Vector3(1, .5, .5)
	footprint.disabled = true
	footprint.set_meta("footprint", true)
	body.add_child(footprint)
	var physical := CollisionShape3D.new()
	physical.name = "PhysicalCollision"
	physical.shape = shape
	physical.position = footprint.position
	body.add_child(physical)
	return root


func _pack(root: Node3D, free_root: bool = false) -> PackedScene:
	for node: Node in root.find_children("*", "", true, false):
		node.owner = root
	var scene := PackedScene.new()
	_check(scene.pack(root) == OK, "authored fixture packs successfully")
	if free_root:
		root.free()
	return scene


func _pure(value: Variant) -> bool:
	if value is Object:
		return false
	if value is Dictionary:
		for key: Variant in value:
			if not _pure(key) or not _pure(value[key]):
				return false
	if value is Array:
		for item: Variant in value:
			if not _pure(item):
				return false
	return true
