extends RefCounted
## Historical achievements from committed player work; UI progress shares the DTO.
enum Goal { HARVEST = 1, DELIVERY = 2, STOCKPILE = 4, CHOPPING = 8, FORGE = 16,
	PLANK = 32, SWORD = 64, RACK = 128, EQUIPPED = 256, DEFENSE = 512 }
const ALL := 1023
var flags := 0
var step := 0
var collapsed := false

func mark(goal: int) -> void:
	if goal > 0 and goal <= ALL and (goal & (goal - 1)) == 0:
		flags |= goal

func achieved(goals: int) -> bool:
	return (flags & goals) == goals

func step_complete(index: int) -> bool:
	match index:
		0: return achieved(Goal.HARVEST)
		1: return achieved(Goal.CHOPPING | Goal.STOCKPILE | Goal.DELIVERY)
		2: return achieved(Goal.FORGE | Goal.PLANK | Goal.SWORD)
		3: return achieved(Goal.RACK | Goal.EQUIPPED)
		4: return achieved(Goal.DEFENSE)
	return false

func serialize() -> Dictionary:
	return {"version": 1, "flags": flags, "step": step, "collapsed": collapsed}

static func valid(data: Variant) -> bool:
	return data is Dictionary and data.size() == 4 and data.get("version") is int and data.version == 1 \
		and data.get("flags") is int and data.flags >= 0 and data.flags <= ALL \
		and data.get("step") is int and data.step >= 0 and data.step <= 4 and data.get("collapsed") is bool

func restore(data: Dictionary) -> void:
	assert(valid(data))
	flags = data.flags
	step = data.step
	collapsed = data.collapsed
