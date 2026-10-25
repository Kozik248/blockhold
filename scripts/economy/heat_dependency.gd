extends RefCounted
## Stable demand owner for a paid automatic heat receipt; no runtime task IDs.
const INTENT := 0
const POLICY := 1
const BLUEPRINT := 2
const RACK := 3
const I = preload("res://scripts/world/structural_integrity_manager.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
static func valid(value:Variant) -> bool:
 if not value is Dictionary or value.size() != 4 or not value.get("kind") is int or value.kind not in [INTENT,POLICY,BLUEPRINT,RACK] \
   or not value.get("id") is int or value.id <= 0 or value.id >= 9007199254740991 or not value.get("cell") is Vector3i \
   or not value.get("key") is String or value.key.length() > 64:return false
 if value.kind == INTENT:return value.cell == Vector3i.ZERO and value.key.is_empty()
 return I.contains(value.cell) and (not value.key.is_empty() if value.kind in [POLICY,RACK] else value.key.is_empty())
static func snapshot_root(dependency:Dictionary,data:Dictionary) -> Dictionary:
 if not valid(dependency):return {}
 match dependency.kind:
  INTENT:
   for row:Dictionary in data.get("task_intents",[]):
    if row.id == dependency.id and row.version != 5 and row.kind in [4,5,7]:return {"active":row.active}
  POLICY:
   for row:Dictionary in data.get("production_policies",[]):
    if row.cell != dependency.cell or row.target_id != dependency.id:continue
    var key:String = row.get("recipe_key","")
    if key.is_empty():
     for block:Dictionary in data.block_states:
      if block.get("construction_id",0) == row.target_id:key = str(C.definition(block.id as C.BlockType).get("recipe_key",""))
    if key == dependency.key:return {"active":row.active}
  BLUEPRINT:
   for row:Dictionary in data.blueprint_states:
    if row.anchor == dependency.cell and row.get("construction_id",0) == dependency.id:return {"active":true}
  RACK:
   for row:Dictionary in data.racks:
    if row.get("entity_id",0) == dependency.id and row.cell == dependency.cell and row.active and str(row.get("equipment_loadout",{}).get("key","knight.sword")) == dependency.key:return {"active":true}
 return {}
static func valid_snapshot(data:Dictionary) -> bool:
 for row:Dictionary in data.get("task_intents",[]):
  if row.version != 5:continue
  if not valid(row.get("heat_dependency")) or row.heat_dependency.kind == INTENT and row.heat_dependency.id == row.id:return false
  var root := snapshot_root(row.heat_dependency,data)
  if root.is_empty() or row.active != root.active:return false
 return true
