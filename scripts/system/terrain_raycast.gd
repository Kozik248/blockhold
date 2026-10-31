extends RefCounted
## Read-only voxel-grid ray traversal for the editor's natural cube palette.
## Numerical tolerance is an implementation bound, not a reference-game parameter.
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
const EPSILON=0.000001
static func first_solid(raw:PackedByteArray,origin:Vector3,direction:Vector3,max_distance:float=1000.0)->Dictionary:
 if raw.size()!=Grid.VOLUME or not origin.is_finite() or not direction.is_finite() or direction.length_squared()<0.000000000001 or not is_finite(max_distance) or max_distance<=0:return {}
 var ray:Vector3=direction.normalized();var enter:float=0.0;var leave:float=INF;var normal:=Vector3i.ZERO
 for axis:int in range(3):
  if absf(ray[axis])<0.000000000001:
   if origin[axis]<0 or origin[axis]>=Grid.DIMENSIONS[axis]:return {}
  else:
   var first:float=(0.0-origin[axis])/ray[axis];var last:float=(float(Grid.DIMENSIONS[axis])-origin[axis])/ray[axis]
   var low:float=minf(first,last);var high:float=maxf(first,last)
   if low>enter or (low>=0.0 and absf(low-enter)<=EPSILON and normal==Vector3i.ZERO):
    enter=low;normal=Vector3i.ZERO;normal[axis]=-1 if ray[axis]>0 else 1
   leave=minf(leave,high)
   if leave<enter:return {}
 if enter<0 or enter>max_distance or leave<=enter:return {}
 var point:Vector3=origin+ray*enter
 var cell:=Vector3i(floori(point.x),floori(point.y),floori(point.z))
 for axis:int in range(3):
  # Float32 coordinates near128 cannot represent a tiny inward epsilon.
  # Select the inward cell explicitly when starting exactly on a face.
  if ray[axis]<0.0 and point[axis]==float(cell[axis]):cell[axis]-=1
  cell[axis]=clampi(cell[axis],0,Grid.DIMENSIONS[axis]-1)
 if enter==0.0 and normal==Vector3i.ZERO:
  for axis:int in range(3):
   if origin[axis]==roundf(origin[axis]) and absf(ray[axis])>EPSILON:normal[axis]=-1 if ray[axis]>0 else 1;break
 var step:=Vector3i.ZERO;var boundary:=Vector3(INF,INF,INF);var delta:=Vector3(INF,INF,INF)
 for axis:int in range(3):
  if absf(ray[axis])>=0.000000000001:
   step[axis]=1 if ray[axis]>0 else -1
   boundary[axis]=(float(cell[axis]+(1 if step[axis]>0 else 0))-origin[axis])/ray[axis]
   delta[axis]=absf(1.0/ray[axis])
 var distance:float=enter
 for iteration:int in range(Grid.SIZE_X+Grid.SIZE_Y+Grid.SIZE_Z+3):
  if raw[Grid.index_of(cell)]!=0:return {"cell":cell,"normal":normal,"distance":distance}
  var next:float=minf(boundary.x,minf(boundary.y,boundary.z))
  if next>leave or next>max_distance:return {}
  normal=Vector3i.ZERO;var crossed:bool=false
  # Cross simultaneous faces together, avoiding false hits on cells merely
  # touched along a diagonal edge. Tied normals choose X, then Y, then Z.
  for axis:int in range(3):
   if absf(boundary[axis]-next)<=EPSILON:
    cell[axis]+=step[axis];boundary[axis]+=delta[axis]
    if not crossed:normal[axis]=-step[axis];crossed=true
  if not crossed or not Grid.contains(cell):return {}
  distance=next
 return {}
