extends RefCounted
## Authored map shapes; IDs remain stable in saves. Not measured reference parameters.
const SINGLE := "single.v1"
const ARCHIPELAGO := "archipelago.v1"
const SIEGE := "siege.v1"
const IDS := [SINGLE, ARCHIPELAGO, SIEGE]
static func valid(value:Variant) -> bool:
 return value is String and value in IDS
static func title(value:String) -> String:
 if value==SIEGE:return "Przesmyk - obrona przejścia"
 return "Archipelag - 5 wysp" if value==ARCHIPELAGO else "Jedna wyspa"
static func lobes(value:String) -> Array[Vector3]:
 if value==SIEGE:return [Vector3(0.25,0.5,0.18),Vector3(0.75,0.5,0.18)]
 if value!=ARCHIPELAGO:return []
 # Normalized center X/Z and radius. The central start remains at 0.5/0.5.
 return [Vector3(0.5,0.5,0.18),Vector3(0.1875,0.1875,0.125),Vector3(0.8125,0.1875,0.125),Vector3(0.1875,0.8125,0.125),Vector3(0.8125,0.8125,0.125)]
