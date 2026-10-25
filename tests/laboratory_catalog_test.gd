extends "res://tests/machine_shop_catalog_test.gd"
func run() -> void:
 C.reload_defaults()
 check(C.is_buildable(206 as C.BlockType) and C.is_functional(206 as C.BlockType) and C.navigation_obstacle(206 as C.BlockType) and C.dimensions(206 as C.BlockType) == Vector3i.ONE,"laboratory is a real one-cell paid station")
 check(C.build_materials(206 as C.BlockType) == [2,2,2,2,216],"authored station cost is four stones and one actual glass ingot")
 check(C.craft_recipe_keys(206 as C.BlockType) == ["laboratory.backpack","laboratory.bonnet"],"both installed alchemist components have ordinary named recipes")
 check(C.craft_inputs(206 as C.BlockType,"laboratory.backpack") == [210,210,216,216,216]+repeated(225,30) and C.craft_work_units(206 as C.BlockType,"laboratory.backpack") == 21,"backpack has exactly2fabric3glass30orange/work21 from static cookbook")
 check(C.craft_inputs(206 as C.BlockType,"laboratory.bonnet") == [210] and C.craft_work_units(206 as C.BlockType,"laboratory.bonnet") == 10,"bonnet is one fabric/work10 with no invented reference seconds")
 for i in range(3):
  var key: String = ["orange_crystal","alchemist_backpack","alchemist_bonnet"][i]
  var id := 225+i
  check(E.material_for_key(key) == id and E.stack_group_for_material(id) == 22+i,"separate persistent resource and physical stack group "+key)
  var mesh := C.resource_mesh(id as C.BlockType) as ArrayMesh
  var shape := C.resource_shape(id as C.BlockType) as BoxShape3D
  check(mesh != null and shape != null and mesh == C.resource_mesh(id as C.BlockType) and mesh.get_aabb().size.x <= shape.size.x+0.001 and mesh.get_aabb().size.y <= shape.size.y+0.001 and mesh.get_aabb().size.z <= shape.size.z+0.001,"original cached resource mesh fits real collider "+key)
  check(outward_normals(mesh),"original model keeps outward triangle normals "+key)
 check(E.bundle("laboratory.alchemist_kit").get("recipes") == [{"recipe_key":"laboratory.backpack","batches":1},{"recipe_key":"laboratory.bonnet","batches":1}],"bundle is two separately paid ordinary jobs")
 check(E.material_for_key("fuel_crystal") == 214 and E.material_for_key("orange_crystal") != 214,"orange recipe input never reinterprets an existing authored furnace fuel ID")
 check(Equipment.key_for_role(5).is_empty() and E.material_for_key("bomb") == 0,"production items grant no free unimplemented class or explosive behavior")
 check(Reference.build().records.size() == 92,"current export includes only the real new station recipes and resources")
 print("%s: normal laboratory catalog (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
func repeated(material: int, count: int) -> Array[int]:
 var result: Array[int] = []
 for i in range(count):result.append(material)
 return result
