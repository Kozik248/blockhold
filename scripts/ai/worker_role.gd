class_name WorkerRole
extends RefCounted
## Centralized definition and helpers for worker roles and classes.
## Extensible for future combat classes (Archer, Halberdier, etc.) without breaking binary save roles.

enum Id {
	CIVILIAN = 0,
	KNIGHT = 1,
	ARCHER = 2,
	HALBERDIER = 3,
	ARBALIST = 4,
	ALCHEMIST = 5,
	ARTIFICER = 6
}

const CIVILIAN := Id.CIVILIAN
const KNIGHT := Id.KNIGHT
const ARCHER := Id.ARCHER
const HALBERDIER := Id.HALBERDIER
const ARBALIST := Id.ARBALIST
const ALCHEMIST := Id.ALCHEMIST
const ARTIFICER := Id.ARTIFICER

static func is_military(role_id: int) -> bool:
	return role_id >= Id.KNIGHT and role_id <= Id.ARTIFICER

static func is_civilian(role_id: int) -> bool:
	return role_id == Id.CIVILIAN

static func is_ranged(role_id: int) -> bool:
	return role_id in [Id.ARCHER, Id.ARBALIST]

static func role_name(role_id: int) -> String:
	match role_id:
		Id.KNIGHT: return "Rycerz"
		Id.ARCHER: return "Łucznik"
		Id.HALBERDIER: return "Halabardnik"
		Id.ARBALIST: return "Kusznik"
		Id.ALCHEMIST: return "Alchemik"
		Id.ARTIFICER: return "Rzemieślnik"
		_: return "Cywil"

static func valid_role(role_id: int) -> bool:
	return role_id >= Id.CIVILIAN and role_id <= Id.ARTIFICER

## Only implemented classes may enter new catalog definitions/checkpoints.
static func is_equippable(role_id: int) -> bool:
	return role_id in [Id.KNIGHT, Id.ARCHER, Id.HALBERDIER, Id.ARBALIST]

static func semantic_key(role_id: int) -> String:
	match role_id:
		Id.KNIGHT: return "knight"
		Id.ARCHER: return "archer"
		Id.HALBERDIER: return "halberdier"
		Id.ARBALIST: return "arbalist"
		_: return ""
