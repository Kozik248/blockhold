extends SceneTree
const View=preload("res://scripts/system/authored_start_view.gd")
var checks:int=0
var failures:int=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize()->void:call_deferred("run")
func run()->void:
 var screen:=Rect2(0,0,100,80);var blocks:Array[Rect2]=[Rect2(0,0,10,80),Rect2(0,50,100,30),Rect2(60,0,40,30)]
 check(View.free_rectangle(screen,blocks,0)==Rect2(10,0,50,50),"largest unobscured rectangle uses actual sidebar, lower and upper-right obstructions")
 check(View.free_rectangle(screen,[],0)==screen and not View.free_rectangle(screen,[screen]).has_area(),"empty and fully covered viewports are handled without fabricated free space")
 var free:Rect2=View.free_rectangle(screen,blocks,2);check(screen.encloses(free) and free.has_area(),"margins leave a real enclosed candidate")
 for block:Rect2 in blocks:check(not free.intersects(block.grow(2)),"chosen rectangle excludes every inflated obstacle")
 check(not View.free_rectangle(Rect2(0,0,4,4),[],8).has_area() and not View.free_rectangle(screen,[],-1).has_area(),"invalid margins and unusable tiny viewports are rejected")
 var points:Array[Vector3]=[]
 for x:float in [-5,5]:
  for y:float in [0,4]:
   for z:float in [-5,5]:points.append(Vector3(x,y,z))
 for basis:Basis in [Basis.IDENTITY,Basis.from_euler(Vector3(-0.7,0.6,0))]:
  for slopes:Rect2 in [Rect2(-0.7,-0.5,1.4,1),Rect2(-0.8,0.1,0.6,0.6),Rect2(0.1,-0.8,0.6,0.6)]:
   var result:Dictionary=View.solve(points,basis,Vector3.ZERO,slopes,0.05);check(not result.is_empty() and result.distance>=4,"finite centered and off-center frusta produce an owned view solution")
   if result.is_empty():continue
   var camera:Vector3=result.pivot+basis*Vector3(0,0,result.distance)
   for point:Vector3 in points:
    var local:Vector3=basis.inverse()*(point-camera);var projected:=Vector2(local.x/-local.z,local.y/-local.z)
    check(-local.z>=0.04999 and slopes.grow(0.00001).has_point(projected),"every 3D box corner stays in front and within the requested clear projection window")
 var empty:Array[Vector3]=[]
 for bad:Dictionary in [{"points":empty,"basis":Basis.IDENTITY,"slopes":Rect2(-1,-1,2,2),"near":0.05},{"points":points,"basis":Basis.IDENTITY,"slopes":Rect2(),"near":0.05},{"points":points,"basis":Basis.IDENTITY,"slopes":Rect2(-1,-1,2,2),"near":0.0}]:check(View.solve(bad.points,bad.basis,Vector3.ZERO,bad.slopes,bad.near).is_empty(),"invalid frustum input cannot create camera state")
 print("%s: authored starting camera math (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
