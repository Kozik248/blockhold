extends RefCounted
## Player map seed, not a deterministic replay of the whole simulation.
const Stream = preload("res://scripts/system/session_rng.gd")
static func parse(text:String) -> Dictionary:
 var value := text.strip_edges()
 if value.is_empty():return {"valid":true,"seed":0}
 if value.length() > 10:return {"valid":false,"seed":0}
 for index in range(value.length()):
  var code := value.unicode_at(index)
  if code < 48 or code > 57:return {"valid":false,"seed":0}
 var seed_value := value.to_int()
 return {"valid":seed_value >= 1 and seed_value <= Stream.MAX_SEED,"seed":seed_value}
