extends Control
var editor:Variant
var _pending:Dictionary={}
var _material:int=2
var _last:=Vector3i(-1,-1,-1)
const SIDE=32
const COLORS={0:Color("101c25"),1:Color("786849"),2:Color("9bb3c5"),3:Color("be8954"),4:Color("e5c25a"),214:Color("ee8b45"),225:Color("e19d37")}
func _ready()->void:
 mouse_filter=Control.MOUSE_FILTER_STOP
 resized.connect(queue_redraw)
func _cell(point:Vector2)->Vector3i:
 if not Rect2(Vector2.ZERO,size).has_point(point) or size.x<=0 or size.y<=0:return Vector3i(-1,-1,-1)
 return Vector3i(int(editor.origin_x.value)+int(point.x/size.x*SIDE),int(editor.layer.value),int(editor.origin_z.value)+int(point.y/size.y*SIDE))
func _add(cell:Vector3i)->void:
 if cell.x<0:return
 if _last.x>=0:
  var steps:int=maxi(absi(cell.x-_last.x),absi(cell.z-_last.z))
  for index in range(1,steps+1):
   var t:float=float(index)/float(steps)
   var item:=Vector3i(roundi(lerpf(_last.x,cell.x,t)),cell.y,roundi(lerpf(_last.z,cell.z,t)))
   _paint_center(item)
 _paint_center(cell);_last=cell;queue_redraw()
func _gui_input(event:InputEvent)->void:
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
  if is_instance_valid(editor.authoring) and editor.authoring.kind!="terrain":
   editor.authoring.place(_cell(event.position));accept_event();return
  _pending.clear();_last=Vector3i(-1,-1,-1);_material=editor.selected_material;_add(_cell(event.position));accept_event()
 elif event is InputEventMouseMotion and not _pending.is_empty():_add(_cell(event.position));accept_event()
func _input(event:InputEvent)->void:
 if not is_visible_in_tree() or _pending.is_empty():return
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
  var endpoint:Vector2=get_global_transform_with_canvas().affine_inverse()*event.position
  _add(_cell(endpoint))
  var result:Dictionary=editor.draft.apply_cells(_pending.values())
  cancel_stroke();editor.refresh()
  if not result.accepted:editor.status.text="Nie udało się zastosować pociągnięcia."
func cancel_stroke()->void:
 _pending.clear();_last=Vector3i(-1,-1,-1);queue_redraw()
func _draw()->void:
 if editor==null:return
 var unit:Vector2=size/float(SIDE)
 var markers:Dictionary=editor.authoring.markers() if is_instance_valid(editor.authoring) else {}
 var font:Font=get_theme_default_font()
 for z in range(SIDE):
  for x in range(SIDE):
   var cell:=Vector3i(int(editor.origin_x.value)+x,int(editor.layer.value),int(editor.origin_z.value)+z)
   var material:int=_material if _pending.has(cell) else editor.draft.material_at(cell)
   var color:Color=_cell_color(cell,material)
   draw_rect(Rect2(Vector2(x,z)*unit,unit),color)
   draw_rect(Rect2(Vector2(x,z)*unit,unit),Color(1,1,1,0.1),false,1.0)
   if markers.has(cell):
    var marker:Dictionary=markers[cell];var origin:Vector2=Vector2(x,z)*unit
    var items:Array=marker.items
    var strip:Vector2=Vector2(unit.x/float(items.size()),unit.y)
    for index:int in range(items.size()):
     var item:Dictionary=items[index];var offset:Vector2=origin+Vector2(strip.x*index,0)
     draw_rect(Rect2(offset+strip*0.1,strip*0.8),item.color)
     var font_size:int=maxi(5,mini(12,int(minf(strip.x,strip.y)*0.8)))
     draw_string(font,offset+Vector2(0,unit.y*0.78),item.text,HORIZONTAL_ALIGNMENT_CENTER,strip.x,font_size,Color("07111b"))

func _paint_center(cell:Vector3i)->void:
 for item:Vector3i in preload("res://scripts/system/terrain_brush.gd").cells(cell,editor.brush_size,editor.brush_shape):_pending[item]={"cell":item,"material":_material}

func _cell_color(cell:Vector3i,material:int)->Color:
 var biome:String=editor.draft.biome_snapshot()
 if material==1 and biome!="summer.v1":
  var above:Vector3i=cell+Vector3i.UP
  var exposed:bool=above.y>=preload("res://scripts/world/structural_integrity_manager.gd").SIZE_Y
  if not exposed:exposed=(_material if _pending.has(above) else editor.draft.material_at(above))==0
  if exposed:return preload("res://scripts/system/map_biome.gd").top_color(biome)
 return COLORS.get(material,Color.MAGENTA)
