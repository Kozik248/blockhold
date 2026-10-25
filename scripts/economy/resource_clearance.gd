extends RefCounted
## Preserve earned small loose items when construction or an old save encloses them.
## Planning is read-only. The successful commit moves the same pooled body/ID.
const C=preload("res://scripts/economy/block_catalog.gd")
static func _half(material:int) -> Vector3:
 return (C.resource_shape(material as C.BlockType) as BoxShape3D).size*0.5+Vector3.ONE*0.01
static func _supported_clear_point(world,point:Vector3,half:Vector3,forbidden:Array[AABB]) -> bool:
 if not point.is_finite():return false
 var local:Vector3=world.to_local(point)
 var box:=AABB(local-half,half*2.0)
 for other:AABB in forbidden:
  if box.intersects(other):return false
 var warehouse=world.get_warehouse()
 if warehouse._overlaps_voxels(local,world.voxels,half) or warehouse._overlaps_voxels(local,world.pending_voxels,half):return false
 # Accept an actual connected support selected by the existing refund planner;
 # its fallback above a blocked column must not become a construction clearance.
 var pf:VoxelPathfinder=world.get_node("VoxelPathfinder")
 var cell:=Vector3i(local.floor())
 for dy:int in [-2,-1,0]:
  var support:Vector3i=cell+Vector3i.UP*dy
  if pf.is_walkable(support) and (pf.surface_position(support)+Vector3.UP*(half.y+0.05)).distance_to(local)<0.001:return true
 return false
static func plan_build(world,anchor:Vector3i,state:Dictionary) -> Dictionary:
 var construction:Array[AABB]=[]
 var placement:Transform3D=C.placement_transform(int(state.id) as C.BlockType,int(state.rotation),anchor)
 for box:AABB in C.geometry_boxes(int(state.id) as C.BlockType):construction.append(placement*box)
 var bodies:Array[DebrisBlock]=[]
 var materials:Array=[]
 var original:Array=[]
 for body:DebrisBlock in world.get_loose_resources():
  if body._full_size_geometry or not C.is_resource_material(body.material_id):continue
  var half:Vector3=world.get_warehouse()._body_half_extents(body)
  var center:Vector3=world.to_local(body.global_position)
  var bounds:=AABB(center-half+Vector3.ONE*0.0001,half*2.0-Vector3.ONE*0.0002)
  var overlaps:bool=false
  for box:AABB in construction:
   if box.intersects(bounds):overlaps=true;break
  if overlaps:
   bodies.append(body);materials.append(int(body.material_id));original.append(body.global_position)
 if bodies.is_empty():return {"ready":true,"moves":[]}
 if bodies.size()>64:return {"ready":false,"moves":[]}
 var reserved:Array[AABB]=[];reserved.assign(construction)
 var positions:Array[Vector3]=world.plan_refund_positions(materials,original,reserved)
 if positions.size()!=bodies.size():return {"ready":false,"moves":[]}
 var moves:Array=[]
 var validated:Array[AABB]=[];validated.assign(construction)
 for index:int in range(bodies.size()):
  var half:Vector3=_half(materials[index])
  if not _supported_clear_point(world,positions[index],half,validated):return {"ready":false,"moves":[]}
  validated.append(AABB(world.to_local(positions[index])-half,half*2.0))
  moves.append({"body":bodies[index],"resource_id":bodies[index].resource_id,"position":positions[index]})
 return {"ready":true,"moves":moves}
static func apply_build(world,moves:Array) -> void:
 for move:Dictionary in moves:
  var body:DebrisBlock=move.body
  if not is_instance_valid(body) or not body.pool_active or body.picked_up or body.resource_id!=int(move.resource_id):continue
  body.global_transform=Transform3D(world.global_basis,move.position)
  body.release_from_stockpile()
  body.angular_velocity=Vector3.ZERO
static func prepare_saved(world,records:Array) -> Array[Dictionary]:
 var result:Array[Dictionary]=[]
 var reserved:Array[AABB]=[]
 # Retain the positions of later records too, before any body has been spawned.
 for record:Dictionary in records:
  var half:Vector3=Vector3.ONE*0.5 if bool(record.get("full_size",false)) else _half(int(record.material_id))
  var saved_transform:Transform3D=record.get("transform",Transform3D(world.global_basis,record.position))
  var local_basis:Basis=world.global_basis.inverse()*saved_transform.basis
  var transform:=Transform3D(local_basis,world.to_local(record.position))
  reserved.append((transform*AABB(-half,half*2.0)).grow(0.01))
 for record:Dictionary in records:
  var adjusted:Dictionary=record
  if not bool(record.get("stored",false)) and not bool(record.get("full_size",false)) and C.is_resource_material(int(record.material_id) as C.BlockType):
   var center:Vector3=world.to_local(record.position)
   var buried:bool=false
   for box:AABB in world.get_cell_collision_boxes(Vector3i(center.floor())):
    if box.grow(-0.0001).has_point(center):buried=true;break
   if buried:
    var reservation_copy:Array[AABB]=[];reservation_copy.assign(reserved)
    var points:Array[Vector3]=world.plan_refund_positions([int(record.material_id)],[record.position],reservation_copy)
    var half:Vector3=_half(int(record.material_id))
    if points.size()==1 and _supported_clear_point(world,points[0],half,reserved):
     adjusted=record.duplicate(true)
     adjusted.position=points[0]
     adjusted.transform=Transform3D(world.global_basis,points[0])
     adjusted.linear_velocity=Vector3.ZERO;adjusted.angular_velocity=Vector3.ZERO;adjusted.sleeping=false
     reserved.append(AABB(world.to_local(points[0])-half,half*2.0))
  result.append(adjusted)
 return result
