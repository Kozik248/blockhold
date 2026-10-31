extends Control
## Isolated 3D authoring view. Default orbit is read-only; sculpting uses the shared draft history.
const Mesher=preload("res://scripts/world/voxel_chunk_mesher.gd")
const Raycast=preload("res://scripts/system/terrain_raycast.gd")
const Brush=preload("res://scripts/system/terrain_brush.gd")
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
const Definition=preload("res://scripts/system/map_definition.gd")
var editor:Control
var open_button:Button
var close_button:Button
var fit_button:Button
var status:Label
var surface:SubViewportContainer
var viewport:SubViewport
var terrain:MeshInstance3D
var objects:Node3D
var model_toggle:CheckButton
var _marker_kinds:Array[String]=[]
var _marker_points:Array[Vector3]=[]
var _annotation_count:int=0
var feedback:Node3D
var markers:MultiMeshInstance3D
var camera:Camera3D
var thread:Thread
var busy:bool=false
var snapshot_revision:int=-1
var center:=Vector3(64,20,64)
var distance:float=70.0
var fitted_distance:float=70.0
var yaw:float=0.7
var pitch:float=-0.6
var dragging:bool=false
var panning:bool=false
var _fit_bounds:AABB
var _has_fit_bounds:bool=false
var marker_count:int=0
var sculpt_mode:OptionButton
var volume_brush:OptionButton
var marker_selector:OptionButton
var _marker_pending:=Vector3i(-1,-1,-1)
var _sample_pending:int=0
const MARKER_KINDS=["crystal","spawns","spawns","spawns","spawns","trees","fiber_plants","anchors","enemy_spawn","clear"]
var material_selector:OptionButton
var undo_button:Button
var redo_button:Button
var fitted_center:=Vector3(64,20,64)
var _preserve_view:bool=false
var _pending:Dictionary={}
var _stroke_overflow:bool=false
var _last_cell:=Vector3i(-1,-1,-1)
var _stroke_material:int=2
var _ray_snapshot:=PackedByteArray()
var _building_snapshot:=PackedByteArray()
var _building_definition:Dictionary={}
var _rebuild_requested:bool=false
var _stroke_active:bool=false
const MATERIALS=[1,2,3,4,214,225]
func _ready()->void:
 editor=get_parent();set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);hide()
 open_button=editor._button(editor.material_buttons[0].get_parent(),"Podgląd 3D");open_button.pressed.connect(open_preview)
 open_button.tooltip_text="Obejrzyj i rzeźb teren przestrzennie bez uruchamiania rozgrywki."
 var bg:=ColorRect.new();bg.color=Color("0b151e");bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(bg)
 var margin:=MarginContainer.new();margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 for edge:String in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+edge,16)
 add_child(margin);var column:=VBoxContainer.new();column.add_theme_constant_override("separation",8);margin.add_child(column)
 var row:=HFlowContainer.new();column.add_child(row)
 var title:=Label.new();title.text="Podgląd terenu 3D";title.add_theme_font_size_override("font_size",22);row.add_child(title)
 fit_button=editor._button(row,"Cała mapa");fit_button.pressed.connect(fit_map)
 close_button=editor._button(row,"Wróć do projektu");close_button.pressed.connect(close_preview)
 model_toggle=CheckButton.new();model_toggle.text="Modele obiektów";model_toggle.tooltip_text="W trybie Obracaj zobaczysz wygląd obiektów Blockhold. Edycja pokazuje ich znaczniki.";model_toggle.button_pressed=true;row.add_child(model_toggle);model_toggle.toggled.connect(_update_models)
 var hint:=Label.new();hint.text="LPM: wybrany tryb · PPM: obrót · ŚPM: przesuwanie · kółko: przybliżenie · Esc: powrót. Kolorowe punkty to znaczniki.";hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;hint.add_theme_font_size_override("font_size",14);column.add_child(hint)
 var tools:=HFlowContainer.new();column.add_child(tools)
 sculpt_mode=OptionButton.new();tools.add_child(sculpt_mode)
 for text:String in ["Obracaj","Dodaj teren","Usuń teren","Maluj materiał","Znaczniki","Pobierz materiał"]:sculpt_mode.add_item(text)
 sculpt_mode.item_selected.connect(_choose_mode)
 volume_brush=OptionButton.new();tools.add_child(volume_brush)
 for text:String in ["1 komórka","Sześcian 3","Kula 3","Sześcian 5","Kula 5","Sześcian 7","Kula 7"]:volume_brush.add_item(text)
 volume_brush.item_selected.connect(_choose_volume)
 material_selector=OptionButton.new();tools.add_child(material_selector)
 for id:int in MATERIALS:material_selector.add_item(editor.material_buttons[id].text)
 material_selector.item_selected.connect(_choose_material)
 marker_selector=OptionButton.new();tools.add_child(marker_selector);marker_selector.hide()
 for text:String in ["Kryształ","Start cywila 1","Start cywila 2","Start cywila 3","Start cywila 4","Drzewo","Roślina włóknista","Kotwa","Wejście wrogów","Usuń znaczniki"]:marker_selector.add_item(text)
 marker_selector.tooltip_text="Kliknij górną ścianę terenu. Jeden gest umieszcza jeden znacznik; ponowne kliknięcie przełącza drzewo, roślinę lub kotwę."
 marker_selector.item_selected.connect(func(_index:int):_cancel_pending())
 undo_button=editor._button(tools,"Cofnij");undo_button.pressed.connect(_history.bind(false))
 redo_button=editor._button(tools,"Ponów");redo_button.pressed.connect(_history.bind(true))
 for control:Control in [sculpt_mode,volume_brush,material_selector,marker_selector]:control.add_theme_font_size_override("font_size",14);control.custom_minimum_size.y=32
 status=Label.new();status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;column.add_child(status)
 surface=SubViewportContainer.new();surface.stretch=true;surface.size_flags_vertical=Control.SIZE_EXPAND_FILL;surface.custom_minimum_size=Vector2(64,64);column.add_child(surface);surface.gui_input.connect(_view_input)
 viewport=SubViewport.new();viewport.own_world_3d=true;viewport.transparent_bg=false;viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED;surface.add_child(viewport)
 var space:=Node3D.new();viewport.add_child(space)
 var environment:=WorldEnvironment.new();var settings:=Environment.new();settings.background_mode=Environment.BG_COLOR;settings.background_color=Color("162733");settings.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;settings.ambient_light_color=Color.WHITE;settings.ambient_light_energy=0.6;environment.environment=settings;space.add_child(environment)
 var light:=DirectionalLight3D.new();light.rotation_degrees=Vector3(-50,-35,0);light.light_energy=1.0;space.add_child(light)
 terrain=MeshInstance3D.new();space.add_child(terrain)
 feedback=preload("res://scripts/ui/map_brush_feedback.gd").new();space.add_child(feedback)
 objects=preload("res://scripts/ui/map_object_preview.gd").new();space.add_child(objects);_update_models()
 surface.mouse_exited.connect(func():
  if not _stroke_active:feedback.clear())
 markers=MultiMeshInstance3D.new();space.add_child(markers)
 camera=Camera3D.new();camera.current=true;camera.far=1000;camera.keep_aspect=Camera3D.KEEP_HEIGHT;space.add_child(camera)
 editor.visibility_changed.connect(func():
  if not editor.visible:close_preview())
func open_preview(keep_view:bool=false)->Error:
 if busy:return ERR_BUSY
 if not editor.visible or editor.host._switching:return ERR_UNAVAILABLE
 editor.authoring.commit_title();editor.canvas.cancel_stroke();editor.get_node("TerrainFileTool").cancel();editor.get_node("MapProjectBrowser").close_browser()
 _cancel_pending();volume_brush.select(editor.brush_selector.selected);material_selector.select(maxi(0,MATERIALS.find(editor.selected_material)));_rebuild_requested=false
 if not keep_view:terrain.mesh=null;_ray_snapshot=PackedByteArray()
 show();move_to_front();viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS;close_button.grab_focus()
 return _start_build(keep_view)
func _start_build(keep_view:bool)->Error:
 _preserve_view=keep_view;snapshot_revision=editor.draft.revision
 _building_snapshot=editor.draft.snapshot();_building_definition=editor.draft.definition_snapshot()
 status.text="Przygotowywanie podglądu…";busy=true;open_button.disabled=true;fit_button.disabled=true;_refresh_buttons()
 thread=Thread.new();var error:Error=thread.start(Mesher.build_arrays.bind(_building_snapshot,preload("res://scripts/system/map_biome.gd").render_snapshot(editor.draft.biome_snapshot()),{}))
 if error!=OK:thread=null;busy=false;open_button.disabled=false;_refresh_buttons();status.text="Nie można przygotować podglądu. Projekt zachowano."
 return error
func _request_rebuild()->void:
 # Completed gestures commit immediately. Keep the last displayed mesh and its
 # exact immutable picking snapshot while coalescing background rebuilds.
 if busy:_rebuild_requested=true
 else:_start_build(true)
func close_preview()->void:
 _cancel_pending();hide()
 if is_instance_valid(viewport):viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
func _make_markers(definition:Dictionary)->void:
 _marker_kinds.clear();_marker_points.clear();_annotation_count=0
 var points:Array[Vector3]=[];var colors:Array[Color]=[]
 var groups:Array=[["anchors",Color("edc76a"),4],["enemy_spawn",Color("ff6b64"),5],["crystal",Color("55c9ff"),0],["spawns",Color("f4f2df"),1],["trees",Color("69c86f"),2],["fiber_plants",Color("b1dc70"),3]]
 for index:int in range(groups.size()):
  var key:String=groups[index][0];var values:Array=definition[key] if definition[key] is Array and key not in ["crystal","enemy_spawn"] else [definition[key]]
  for value:Variant in values:
   if value==null:continue
   var cell:Vector3i=Definition._cell(value)
   if cell.x<0:continue
   points.append(Vector3(cell)+Vector3(0.5,1.2+int(groups[index][2])*0.18,0.5));colors.append(groups[index][1]);_marker_kinds.append(key)
   if key in ["anchors","enemy_spawn"]:_annotation_count+=1
 var instances:=MultiMesh.new();instances.transform_format=MultiMesh.TRANSFORM_3D;instances.use_colors=true
 var sphere:=SphereMesh.new();sphere.radius=0.45;sphere.height=0.9;sphere.radial_segments=8;sphere.rings=4
 var material:=StandardMaterial3D.new();material.vertex_color_use_as_albedo=true;material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;sphere.material=material
 instances.mesh=sphere;instances.instance_count=points.size()
 for index:int in range(points.size()):instances.set_instance_transform(index,Transform3D(Basis.IDENTITY,points[index]));instances.set_instance_color(index,colors[index])
 markers.multimesh=instances;marker_count=points.size();_marker_points=points
func _process(_delta:float)->void:
 if thread==null or thread.is_alive():return
 var arrays:Array=thread.wait_to_finish();thread=null;busy=false;open_button.disabled=false;fit_button.disabled=false
 if _rebuild_requested:
  _rebuild_requested=false
  if is_visible_in_tree():_start_build(true)
  else:_refresh_buttons()
  return
 var mesh:=ArrayMesh.new();var material:=StandardMaterial3D.new();material.vertex_color_use_as_albedo=true;material.roughness=1.0
 for item:Dictionary in arrays:
  mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,item.arrays);mesh.surface_set_material(mesh.get_surface_count()-1,material)
 terrain.mesh=mesh;_ray_snapshot=_building_snapshot;_make_markers(_building_definition);objects.rebuild(_building_definition);_update_models()
 var bounds:AABB=mesh.get_aabb();var has_bounds:bool=not arrays.is_empty()
 for point:Vector3 in _marker_points:
  if has_bounds:bounds=bounds.expand(point)
  else:bounds=AABB(point,Vector3.ONE);has_bounds=true
 if objects.has_bounds:bounds=bounds.merge(objects.bounds) if has_bounds else objects.bounds;has_bounds=true
 fitted_center=bounds.get_center() if has_bounds else Vector3(64,20,64)
 _fit_bounds=bounds;_has_fit_bounds=has_bounds
 if _preserve_view:_update_camera()
 else:fit_map()
 _refresh_buttons();status.text="Edytuj teren lub ustaw znaczniki na jego górnej ścianie. Cofnij i Ponów są wspólne z widokiem warstwy." if has_bounds else "Projekt jest pusty. Wróć i dodaj pierwszą warstwę terenu."
func fit_map()->void:
 center=fitted_center;yaw=0.7;pitch=-0.6
 fitted_distance=_fitted_camera_distance();distance=fitted_distance;_update_camera()
func _fitted_camera_distance()->float:
 if not _has_fit_bounds:return 70.0
 var direction:=Vector3(sin(0.7)*cos(-0.6),-sin(-0.6),cos(0.7)*cos(-0.6))
 var right:Vector3=Vector3.UP.cross(direction).normalized();var up:Vector3=direction.cross(right).normalized()
 var vertical:float=tan(deg_to_rad(camera.fov)*0.5)
 var horizontal:float=vertical*float(maxi(1,viewport.size.x))/float(maxi(1,viewport.size.y))
 var required:float=0.0
 for index:int in range(8):
  var point:Vector3=_fit_bounds.get_endpoint(index)-fitted_center
  required=maxf(required,point.dot(direction)+maxf(absf(point.dot(right))/horizontal,absf(point.dot(up))/vertical))
 return clampf((required+1.0)*1.12,8.0,400.0)
func _update_camera()->void:
 camera.position=center+Vector3(sin(yaw)*cos(pitch),-sin(pitch),cos(yaw)*cos(pitch))*distance;camera.look_at(center)
func _update_models(_pressed:bool=false)->void:
 if not is_instance_valid(objects):return
 model_toggle.disabled=sculpt_mode.selected!=0;objects.visible=sculpt_mode.selected==0 and model_toggle.button_pressed
 if is_instance_valid(markers) and markers.multimesh!=null:
  markers.multimesh.visible_instance_count=_annotation_count if objects.visible else -1
func _choose_mode(index:int)->void:
 _cancel_pending()
 marker_selector.visible=index==4;volume_brush.visible=index not in [4,5];material_selector.visible=index!=4;_update_models()
 if index==5:status.text="Kliknij teren, aby pobrać jego materiał. Projekt i historia pozostaną zachowane."
 if index in [1,3] and editor.selected_material==0:_choose_material(material_selector.selected)
func _choose_volume(index:int)->void:
 if index<0 or index>=editor.BRUSHES.size():return
 _cancel_pending();editor.brush_selector.select(index);editor._select_brush(index)
func _choose_material(index:int)->void:
 if index<0 or index>=MATERIALS.size():return
 _cancel_pending();editor.material_buttons[MATERIALS[index]].button_pressed=true;editor._select(MATERIALS[index])
func _refresh_buttons()->void:
 undo_button.tooltip_text="Cofnij zmianę projektu (Ctrl+Z).";redo_button.tooltip_text="Ponów zmianę (Ctrl+Y lub Ctrl+Shift+Z)."
 undo_button.disabled=busy or not editor.draft.can_undo();redo_button.disabled=busy or not editor.draft.can_redo()
 for control:BaseButton in [sculpt_mode,volume_brush,material_selector,marker_selector]:control.disabled=busy
func _history(forward:bool)->void:
 if busy:return
 _cancel_pending()
 var result:Dictionary=editor.draft.redo() if forward else editor.draft.undo()
 if result.accepted:editor.refresh();_request_rebuild()
func _cancel_pending()->void:
 if is_instance_valid(feedback):feedback.clear()
 dragging=false;panning=false;_pending.clear();_stroke_overflow=false;_last_cell=Vector3i(-1,-1,-1);_stroke_active=false;_marker_pending=Vector3i(-1,-1,-1);_sample_pending=0
func _ray_cell(point:Vector2)->Vector3i:
 if surface.size.x<=0 or surface.size.y<=0 or _ray_snapshot.size()!=Grid.VOLUME:return Vector3i(-1,-1,-1)
 var pixel:Vector2=point*Vector2(viewport.size)/surface.size
 var hit:Dictionary=Raycast.first_solid(_ray_snapshot,camera.project_ray_origin(pixel),camera.project_ray_normal(pixel))
 if hit.is_empty() or (sculpt_mode.selected==1 and hit.normal==Vector3i.ZERO):return Vector3i(-1,-1,-1)
 var cell:Vector3i=hit.cell+(hit.normal if sculpt_mode.selected==1 else Vector3i.ZERO)
 return cell if Grid.contains(cell) else Vector3i(-1,-1,-1)
func _marker_target(point:Vector2)->Vector3i:
 if surface.size.x<=0 or surface.size.y<=0 or _ray_snapshot.size()!=Grid.VOLUME:return Vector3i(-1,-1,-1)
 var pixel:Vector2=point*Vector2(viewport.size)/surface.size
 var hit:Dictionary=Raycast.first_solid(_ray_snapshot,camera.project_ray_origin(pixel),camera.project_ray_normal(pixel))
 if hit.is_empty() or hit.normal!=Vector3i.UP or editor.draft.material_at(hit.cell)==0:return Vector3i(-1,-1,-1)
 return hit.cell
func _commit_marker()->void:
 var cell:Vector3i=_marker_pending;var index:int=marker_selector.selected;_cancel_pending()
 if not Grid.contains(cell):status.text="Kliknij górną ścianę terenu, aby ustawić znacznik.";return
 var kind:String=MARKER_KINDS[index]
 var result:Dictionary=editor.draft.clear_markers_at(cell) if kind=="clear" else editor.draft.set_marker(kind,cell,index-1 if kind=="spawns" else 0)
 if result.accepted and result.changed>0:editor.refresh();_request_rebuild()
 elif not result.accepted:status.text="Nie można ustawić znacznika. Projekt zachowano."
func _brush_changes(cell:Vector3i,material:int)->Array:
 var result:Array=[]
 var shape:String="sphere" if editor.brush_shape=="circle" else "cube"
 for item:Vector3i in Brush.cells_3d(cell,editor.brush_size,shape):
  var previous:int=editor.draft.material_at(item)
  if sculpt_mode.selected==1 and previous!=0:continue
  if sculpt_mode.selected in [2,3] and previous==0:continue
  if previous!=material:result.append({"cell":item,"material":material})
 return result
func _feedback_color()->Color:
 return Color(1.0,0.2,0.2,0.35) if sculpt_mode.selected==2 else (Color(1.0,0.8,0.2,0.35) if sculpt_mode.selected==3 else Color(0.2,0.9,0.4,0.35))
func _show_hover(point:Vector2)->void:
 var cell:Vector3i=_ray_cell(point)
 if cell.x<0:feedback.clear();return
 var cells:Array=[]
 for change:Dictionary in _brush_changes(cell,0 if sculpt_mode.selected==2 else editor.selected_material):cells.append(change.cell)
 feedback.show_cells(cells,_feedback_color())
func _paint_center(cell:Vector3i)->void:
 for item:Dictionary in _brush_changes(cell,_stroke_material):
  _pending[item.cell]=item
  if _pending.size()>4096:_pending.clear();_stroke_overflow=true;feedback.clear();return
func _append_target(cell:Vector3i)->void:
 if cell.x<0 or _stroke_overflow:return
 if _last_cell.x>=0:
  var steps:int=maxi(absi(cell.x-_last_cell.x),maxi(absi(cell.y-_last_cell.y),absi(cell.z-_last_cell.z)))
  for index:int in range(1,steps+1):
   var point:Vector3=Vector3(_last_cell).lerp(Vector3(cell),float(index)/float(steps));_paint_center(Vector3i(roundi(point.x),roundi(point.y),roundi(point.z)))
   if _stroke_overflow:return
 _paint_center(cell);_last_cell=cell
 if not _stroke_overflow:feedback.show_cells(_pending.keys(),_feedback_color())
func _commit_pending()->void:
 if _stroke_overflow:_cancel_pending();status.text="Pociągnięcie jest zbyt duże. Użyj krótszego ruchu; projekt zachowano.";return
 var edits:Array=_pending.values();_cancel_pending()
 if edits.is_empty():return
 var result:Dictionary=editor.draft.apply_cells(edits)
 if not result.accepted:status.text="Nie można zastosować pociągnięcia. Projekt zachowano.";return
 if result.changed>0:editor.refresh();_request_rebuild()
func _view_input(event:InputEvent)->void:
 if terrain.mesh==null:return
 if event is InputEventMouseButton:
  if event.pressed and event.button_index in [MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:feedback.clear()
  if event.button_index==MOUSE_BUTTON_MIDDLE:panning=event.pressed
  elif event.button_index==MOUSE_BUTTON_RIGHT:dragging=event.pressed
  elif event.button_index==MOUSE_BUTTON_LEFT:
   if sculpt_mode.selected==0:dragging=event.pressed
   elif event.pressed and sculpt_mode.selected==5:
    if busy:return
    _cancel_pending();_stroke_active=true;_sample_pending=_sample_hit(event.position)
   elif event.pressed and sculpt_mode.selected==4:
    _cancel_pending();_stroke_active=true;_marker_pending=_marker_target(event.position)
   elif event.pressed:
    _cancel_pending();_stroke_active=true;_stroke_material=0 if sculpt_mode.selected==2 else editor.selected_material;_append_target(_ray_cell(event.position))
  elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:distance=clampf(distance*(0.85 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.0/0.85),3.0,400.0);_update_camera()
 elif event is InputEventMouseMotion:
  if panning:
   var delta:Vector2=event.relative*Vector2(viewport.size)/surface.size
   var units:float=2.0*distance*tan(deg_to_rad(camera.fov)*0.5)/float(maxi(1,viewport.size.y))
   center-=camera.global_transform.basis.x*delta.x*units;center+=camera.global_transform.basis.y*delta.y*units;_update_camera()
  elif dragging:yaw-=event.relative.x*0.008;pitch=clampf(pitch+event.relative.y*0.008,-1.35,-0.1);_update_camera()
  elif sculpt_mode.selected==5 and _stroke_active:_sample_pending=_sample_hit(event.position)
  elif sculpt_mode.selected==4 and _stroke_active:_marker_pending=_marker_target(event.position)
  elif sculpt_mode.selected!=0 and _stroke_active:_append_target(_ray_cell(event.position))
  elif sculpt_mode.selected in [1,2,3]:_show_hover(event.position)
func _input(event:InputEvent)->void:
 if not is_visible_in_tree():return
 if event is InputEventMouseButton and not event.pressed:
  if event.button_index==MOUSE_BUTTON_MIDDLE:panning=false
  if event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:dragging=false
  if event.button_index==MOUSE_BUTTON_LEFT and (_stroke_active or not _pending.is_empty() or _stroke_overflow):
   if sculpt_mode.selected==5:_commit_sample()
   elif sculpt_mode.selected==4:_commit_marker()
   else:_commit_pending()
 if event.is_action_pressed("ui_cancel"):close_preview();get_viewport().set_input_as_handled()
func _exit_tree()->void:
 if thread!=null and thread.is_started():thread.wait_to_finish()

func _sample_hit(point:Vector2)->int:
 if not point.is_finite() or surface.size.x<=0 or surface.size.y<=0 or point.x<0 or point.y<0 or point.x>=surface.size.x or point.y>=surface.size.y or _ray_snapshot.size()!=Grid.VOLUME:return 0
 var pixel:Vector2=point*Vector2(viewport.size)/surface.size
 var hit:Dictionary=Raycast.first_solid(_ray_snapshot,camera.project_ray_origin(pixel),camera.project_ray_normal(pixel))
 if hit.is_empty():return 0
 var material:int=_ray_snapshot[Grid.index_of(hit.cell)]
 return material if MATERIALS.has(material) else 0
func _commit_sample()->void:
 var material:int=_sample_pending;_cancel_pending()
 if not MATERIALS.has(material):status.text="Kliknij widoczną ścianę terenu, aby pobrać materiał.";return
 material_selector.select(MATERIALS.find(material));_choose_material(material_selector.selected)
 status.text="Wybrano: "+editor.material_buttons[material].text+". Wybierz Dodaj teren lub Maluj materiał, aby go użyć."
