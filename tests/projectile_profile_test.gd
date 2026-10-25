extends SceneTree
const Data = preload("res://tests/archer_fixture.gd")
const Profile = preload("res://scripts/combat/projectile_profile.gd")
const Equipment = preload("res://scripts/economy/equipment_catalog.gd")
const Loadout = preload("res://scripts/economy/equipment_loadout.gd")
const State = preload("res://scripts/combat/projectile_state.gd")
var checks := 0
var failures := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: "+message)
func _initialize() -> void:
	check(Data.install(),"optional v5 fixture installs paid bow, head gear and one physical arrow")
	check(Equipment.projectile_profile(Equipment.KNIGHT_KEY).is_empty(),"default sword gains no projectile")
	for index in range(13):
		var bad := Data.profile()
		match index:
			0: bad.version = true
			1: bad.speed = NAN
			2: bad.gravity_y = 1.0
			3: bad.min_range = bad.max_range
			4: bad.damage = -1.0
			5: bad.damage_kind = true
			6: bad.damage_kind = 7
			7: bad.allow_ally_pass = 1
			8: bad.cooldown = 0.0
			9: bad.lifetime = INF
			10: bad.extra = 1
			11: bad.erase("speed")
			12: bad.speed = true
		check(not Profile.valid(bad),"invalid authored projectile profile rejects %d"%index)
	var profile := Data.profile()
	profile.speed = 20.0
	profile.gravity_y = -9.8
	var start := Vector3(3,2,3)
	var target := Vector3(9,3,8)
	var velocity := Profile.aim_velocity(start,target,profile)
	var horizontal := Vector2(velocity.x,velocity.z).length()
	var time := Vector2(target.x-start.x,target.z-start.z).length()/horizontal
	check(absf(velocity.length()-20.0) < 0.0001,"authored ballistic solution retains requested launch speed")
	check((start+velocity*time+Vector3.UP*float(profile.gravity_y)*time*time*0.5).distance_to(target) < 0.0001,"authored lower arc reaches actual 3D target")
	profile.speed = 0.1
	check(Profile.aim_velocity(start,target,profile) == Vector3.ZERO,"unreachable ballistic target costs no shot")
	check(Profile.aim_velocity(start,start+Vector3.UP*10,profile) == Vector3.ZERO,"unreachable vertical target rejects")
	var manifest := Loadout.create(Data.KEY,[{"slot":"weapon","item":"fixture_bow","resource_id":11},{"slot":"head","item":"fixture_helmet","resource_id":12},{"slot":"ammunition","item":"fixture_arrow","resource_id":13}])
	check(Loadout.valid(manifest,true) and Loadout.valid_owned(manifest),"rack requires full original round and durable equipment")
	manifest.items.pop_back()
	check(not Loadout.valid(manifest,true) and Loadout.valid_owned(manifest),"fired round leaves valid durable owned equipment but no complete rack loadout")
	manifest.items.pop_back()
	check(not Loadout.valid_owned(manifest),"durable head gear cannot disappear as optional ammunition")
	for index in range(5):
		var bad := Data.catalog()
		match index:
			0: bad.version = 4
			1: bad.equipment[3].items.pop_back()
			2: bad.item_health.fixture_arrow = 1
			3: bad.equipment[0].projectile = Data.profile()
			4: bad.equipment[3].projectile.speed = false
		check(not Equipment.valid(bad),"invalid ranged catalog rejects %d"%index)
	var row := {"resource_id":13,"material_id":36,"material_key":"fixture_arrow","position":Vector3(4,2,4),"velocity":Vector3(8,0,0),"age":0.1,"source_id":10,"source_faction":1,"profile":Data.profile()}
	var snapshot := {"projectile_state_version":1,"projectiles":[row]}
	check(State.valid(snapshot,{"version":5,"next_id":20},{}),"pure projectile checkpoint retains original resource identity")
	check(not State.valid(snapshot,{"version":5,"next_id":20},{13:true}),"round cannot simultaneously belong to another inventory")
	for index in range(12):
		var bad: Dictionary = snapshot.duplicate(true)
		match index:
			0: bad.projectiles[0].resource_id = true
			1: bad.projectile_state_version = true
			2: bad.projectiles.append(row.duplicate(true))
			3: bad.projectiles[0].position.x = NAN
			4: bad.projectiles[0].position.x = 128.0
			5: bad.projectiles[0].velocity = Vector3(10001,0,0)
			6: bad.projectiles[0].age = 5.0
			7: bad.projectiles[0].profile.damage = INF
			8: bad.projectiles[0].material_key = "sword"
			9: bad.projectiles[0].source_id = 20
			10: bad.erase("projectile_state_version")
			11: bad.projectiles[0].extra = 1
		check(not State.valid(bad,{"version":5,"next_id":20},{}),"corrupt projectile record rejects %d"%index)
	print("%s: projectile profile (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
