extends RefCounted
## Bounded authoring footprints for the current voxel-slice editor; no gameplay mutation.
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
static func cells(center:Vector3i,width:int=1,shape:String="square")->Array[Vector3i]:
 var result:Array[Vector3i]=[]
 if width not in [1,3,5,7] or shape not in ["square","circle"] or not Grid.contains(center):return result
 var radius:int=int(width/2)
 for z:int in range(-radius,radius+1):
  for x:int in range(-radius,radius+1):
   if shape=="circle" and x*x+z*z>radius*radius:continue
   var cell:Vector3i=center+Vector3i(x,0,z)
   if Grid.contains(cell):result.append(cell)
 return result

## Prototype volume footprints. Widths are editor memory/interaction bounds,
## not measurements of reference-game sculpting tools.
static func cells_3d(center:Vector3i,width:int=1,shape:String="cube")->Array[Vector3i]:
 var result:Array[Vector3i]=[]
 if width not in [1,3,5,7] or shape not in ["cube","sphere"] or not Grid.contains(center):return result
 var radius:int=int(width/2)
 for y:int in range(-radius,radius+1):
  for z:int in range(-radius,radius+1):
   for x:int in range(-radius,radius+1):
    if shape=="sphere" and x*x+y*y+z*z>radius*radius:continue
    var cell:Vector3i=center+Vector3i(x,y,z)
    if Grid.contains(cell):result.append(cell)
 return result
