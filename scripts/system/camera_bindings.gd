extends RefCounted
## Physical letter keys; arrows remain a stable alternative to horizontal pan.
const DEFAULTS := {"forward": KEY_W, "back": KEY_S, "left": KEY_A,
    "right": KEY_D, "down": KEY_Q, "up": KEY_E}
const LABELS := {"forward": "Kamera do przodu", "back": "Kamera do tyłu",
    "left": "Kamera w lewo", "right": "Kamera w prawo",
    "down": "Kamera w dół", "up": "Kamera w górę"}
const ALTERNATIVES := {"forward": KEY_UP, "back": KEY_DOWN, "left": KEY_LEFT, "right": KEY_RIGHT}

static func allowed(key: Variant) -> bool:
    # R rotates construction; digits address selection groups. Escape always cancels.
    return typeof(key) == TYPE_INT and key >= KEY_A and key <= KEY_Z and key != KEY_R

static func normalize(value: Variant) -> Dictionary:
    var result := DEFAULTS.duplicate()
    if not value is Dictionary: return result
    for action: String in DEFAULTS:
        if allowed(value.get(action)): result[action] = value[action]
    # Never silently leave two directions on the same key after a damaged config.
    var used: Array[int] = []
    for key: int in result.values():
        if key in used: return DEFAULTS.duplicate()
        used.append(key)
    return result

static func apply_mapping(bindings: Dictionary) -> void:
    for action: String in DEFAULTS:
        var name := StringName("camera_" + action)
        if not InputMap.has_action(name): InputMap.add_action(name)
        Input.action_release(name)
        InputMap.action_erase_events(name)
        var keys: Array[int] = [bindings[action]]
        if ALTERNATIVES.has(action): keys.append(ALTERNATIVES[action])
        for key: int in keys:
            var event := InputEventKey.new()
            event.physical_keycode = key as Key
            InputMap.action_add_event(name,event)

static func pressed(action: String) -> bool:
    return Input.is_action_pressed(StringName("camera_" + action))
