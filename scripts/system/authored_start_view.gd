extends RefCounted
## Frame the authored starting neighborhood inside space not occupied by the HUD.
## Pure rectangle/frustum math; no renderer readback or reference camera tuning.
static func free_rectangle(screen:Rect2,obstacles:Array[Rect2],margin:float=8.0)->Rect2:
 if not screen.position.is_finite() or not screen.size.is_finite() or screen.size.x<=margin*2 or screen.size.y<=margin*2 or not is_finite(margin) or margin<0:return Rect2()
 var frame:Rect2=screen.grow(-margin);var blocks:Array[Rect2]=[];var edges:Array[float]=[frame.position.x,frame.end.x]
 for obstacle:Rect2 in obstacles:
  if not obstacle.position.is_finite() or not obstacle.size.is_finite() or not obstacle.has_area():continue
  var clipped:Rect2=obstacle.grow(margin).intersection(frame)
  if not clipped.has_area():continue
  blocks.append(clipped)
  for x:float in [clipped.position.x,clipped.end.x]:
   if not edges.has(x):edges.append(x)
 edges.sort();var best:=Rect2()
 for left:int in range(edges.size()-1):
  for right:int in range(left+1,edges.size()):
   var spans:Array[Rect2]=[]
   for obstacle:Rect2 in blocks:
    if obstacle.position.x<edges[right] and obstacle.end.x>edges[left]:spans.append(obstacle)
   spans.sort_custom(func(a:Rect2,b:Rect2)->bool:return a.position.y<b.position.y)
   var top:float=frame.position.y
   for obstacle:Rect2 in spans:
    if obstacle.position.y>top:
     var candidate:=Rect2(edges[left],top,edges[right]-edges[left],obstacle.position.y-top)
     if candidate.get_area()>best.get_area():best=candidate
    top=maxf(top,obstacle.end.y)
   if top<frame.end.y:
    var candidate:=Rect2(edges[left],top,edges[right]-edges[left],frame.end.y-top)
    if candidate.get_area()>best.get_area():best=candidate
 return best
static func solve(points:Array[Vector3],basis:Basis,pivot:Vector3,slopes:Rect2,near:float)->Dictionary:
 if points.is_empty() or not pivot.is_finite() or not basis.is_finite() or absf(basis.determinant())<0.000001 or not slopes.position.is_finite() or not slopes.size.is_finite() or not slopes.has_area() or not is_finite(near) or near<=0:return {}
 var center:Vector2=slopes.get_center();var half:Vector2=slopes.size*0.5;var distance:float=4.0;var inverse:Basis=basis.inverse()
 for point:Vector3 in points:
  if not point.is_finite():return {}
  var q:Vector3=inverse*(point-pivot)
  distance=maxf(distance,q.z+near)
  distance=maxf(distance,(q.x+slopes.end.x*q.z)/half.x)
  distance=maxf(distance,(-q.x-slopes.position.x*q.z)/half.x)
  distance=maxf(distance,(q.y+slopes.end.y*q.z)/half.y)
  distance=maxf(distance,(-q.y-slopes.position.y*q.z)/half.y)
 if not is_finite(distance):return {}
 return {"distance":distance,"pivot":pivot-basis*Vector3(center.x*distance,center.y*distance,0)}
static func starting_points(world:Node3D)->Array[Vector3]:
 var points:Array[Vector3]=[];var base:Vector3=Vector3(world.base_cell)+Vector3(0.5,0,0.5)
 for x:float in [-4.5,4.5]:
  for z:float in [-4.5,4.5]:
   for y:float in [0.0,4.5]:points.append(world.to_global(base+Vector3(x,y,z)))
 for value:Variant in world.authored_map.definition.spawns:
  var cell:Vector3i=preload("res://scripts/system/map_definition.gd")._cell(value)
  for x:float in [-0.6,0.6]:
   for z:float in [-0.6,0.6]:
    for y:float in [0.0,3.5]:points.append(world.to_global(Vector3(cell)+Vector3(0.5+x,y,0.5+z)))
 return points
static func apply(world:Node3D)->Dictionary:
 if world.authored_map.is_empty() or not world.is_inside_tree():return {}
 var rig:Node3D=world.get_node_or_null("../CameraBase");var hud:Node=world.get_node_or_null("../MainHUD")
 if rig==null or hud==null or not hud.has_method("initial_view_obstacles"):return {}
 var camera:Camera3D=rig.get_node("CameraElevation/Camera3D");var frame:Rect2=free_rectangle(camera.get_viewport().get_visible_rect(),hud.initial_view_obstacles())
 if frame.size.x<48 or frame.size.y<48:return {}
 var inset:float=minf(frame.size.x,frame.size.y)*0.08;frame=frame.grow(-inset)
 var low:Vector3=camera.project_local_ray_normal(Vector2(frame.position.x,frame.end.y));var high:Vector3=camera.project_local_ray_normal(Vector2(frame.end.x,frame.position.y))
 if low.z>=-0.000001 or high.z>=-0.000001:return {}
 var bottom_left:=Vector2(low.x/-low.z,low.y/-low.z);var top_right:=Vector2(high.x/-high.z,high.y/-high.z)
 var points:Array[Vector3]=starting_points(world);var pivot:Vector3=world.to_global(Vector3(world.base_cell)+Vector3(0.5,0,0.5));var result:Dictionary=solve(points,camera.global_basis,pivot,Rect2(bottom_left,top_right-bottom_left),camera.near)
 if result.is_empty():return {}
 rig.max_zoom=maxf(rig.max_zoom,result.distance);rig.set_view(result.pivot,rad_to_deg(rig._target_yaw),rad_to_deg(rig._target_pitch),result.distance,true)
 result.frame=frame;result.points=points
 return result
