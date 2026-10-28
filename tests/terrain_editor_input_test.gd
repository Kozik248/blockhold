extends SceneTree
const Native=preload("res://tests/native_window_input.gd")
var checks:int=0
var failures:int=0
var menu:Node
var diagnostic_scale:float=1.0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL scale=",diagnostic_scale,": ",label)
func click(control:Control)->void:
 if menu.get_node("Center/Card").is_ancestor_of(control):menu.get_node("Center/Card").ensure_control_visible(control)
 for frame in range(3):await process_frame
 root.grab_focus();await process_frame
 var target:Dictionary=Native.route(control.get_viewport(),control.get_global_rect().get_center())
 Native.warp(target);Native.motion(target);await process_frame
 for pressed:bool in [true,false]:Native.button(target,pressed);await process_frame;await physics_frame
 for frame in range(3):await process_frame
func number(spin:SpinBox,value:String)->void:
 var line:LineEdit=spin.get_line_edit();await click(line)
 var target:Dictionary=Native.route(line.get_viewport())
 for pressed:bool in [true,false]:Native.key(target,KEY_A,pressed,true);await process_frame
 for letter:String in value:
  for pressed:bool in [true,false]:Native.key(target,letter.unicode_at(0) as Key,pressed,false,letter.unicode_at(0));await process_frame
 for pressed:bool in [true,false]:Native.key(target,KEY_ENTER,pressed);await process_frame
 for frame in range(3):await process_frame
func stroke(canvas:Control)->void:
 var rect:Rect2=canvas.get_global_rect()
 var first:Vector2=rect.position+rect.size*Vector2(2.5/32.0,2.5/32.0)
 var last:Vector2=rect.position+rect.size*Vector2(3.5/32.0,2.5/32.0)
 var a:Dictionary=Native.route(canvas.get_viewport(),first)
 var b:Dictionary=Native.route(canvas.get_viewport(),last)
 Native.warp(a);Native.motion(a);await process_frame;Native.button(a,true);await process_frame
 Native.warp(b);Native.motion(b);await process_frame;Native.button(b,false)
 for frame in range(4):await process_frame;await physics_frame
func run()->void:
 root.size=Vector2i(1280,720)
 var settings:Node=root.get_node("SettingsManager");var original:Dictionary=settings.get_settings()
 change_scene_to_file("res://scenes/main_menu.tscn")
 for frame in range(5):await process_frame
 menu=current_scene
 var editor:Node=menu.get_node_or_null("TerrainEditor")
 check(editor!=null,"ordinary menu exposes terrain authoring editor")
 if editor==null:finish();return
 menu._seed_input.text="42"
 var a:=Vector3i(50,20,50);var b:=Vector3i(51,20,50)
 for factor:float in [0.75,1.0,1.25,1.5]:
  diagnostic_scale=factor
  var values:Dictionary=original.duplicate(true);values.ui_scale=factor
  check(settings.apply_settings(values,false)==OK,"supported editor scale applies without persisting preferences")
  await click(editor.open_button)
  check(editor.visible and not menu._center.visible,"native menu editor click opens separate draft")
  check(root.get_visible_rect().encloses(editor.canvas.get_global_rect()) and editor.canvas.size.x>80 and absf(editor.canvas.size.x-editor.canvas.size.y)<2,"terrain slice remains square and inside logical viewport")
  check(editor.layer.value==20 and editor.origin_x.value==48 and editor.origin_z.value==48,"layer and navigable region are explicit controls")
  for button:Button in editor.material_buttons.values():check(root.get_visible_rect().encloses(button.get_global_rect()),"terrain material button fits supported scale")
  await stroke(editor.canvas)
  var painted:Array=[]
  for z in range(48,80):
   for x in range(48,80):
    var cell:=Vector3i(x,20,z)
    if editor.draft.material_at(cell)!=0:painted.append({"cell":str(cell),"material":editor.draft.material_at(cell)})
  print("EDITOR_STROKE_DIAGNOSTIC scale=",factor," canvas=",editor.canvas.get_global_rect()," revision=",editor.draft.revision," cells=",painted)
  check(editor.draft.material_at(a)==2 and editor.draft.material_at(b)==2,"native drag paints two exact voxels on selected layer")
  await click(editor.undo_button)
  check(editor.draft.material_at(a)==0 and editor.draft.material_at(b)==0,"one real Undo reverses complete native stroke")
  await click(editor.redo_button)
  check(editor.draft.material_at(a)==2 and editor.draft.material_at(b)==2,"one real Redo restores complete stroke")
  if factor==1.0:
   await RenderingServer.frame_post_draw
   check(root.get_texture().get_image().save_png("res://output/terrain-editor-painted.png")==OK,"actual painted stroke image saved before undo")
  await click(editor.material_buttons[0]);await stroke(editor.canvas)
  check(editor.draft.material_at(a)==0 and editor.draft.material_at(b)==0,"native erase material sculpts same cells to air")
  await click(editor.undo_button)
  check(editor.draft.material_at(a)==2 and editor.draft.material_at(b)==2,"erase is reversible as one stroke")
  await click(editor.undo_button)
  check(editor.draft.material_at(a)==0 and editor.draft.material_at(b)==0,"history restores initial empty draft")
  await click(editor.material_buttons[2])
  await number(editor.layer,"21")
  check(editor.layer.value==21,"native numeric input selects another terrain layer")
  await stroke(editor.canvas)
  check(editor.draft.material_at(Vector3i(50,21,50))==2 and editor.draft.material_at(Vector3i(51,21,50))==2 and editor.draft.material_at(a)==0,"native painting edits only selected layer")
  await click(editor.undo_button)
  check(editor.draft.material_at(Vector3i(50,21,50))==0 and editor.draft.material_at(Vector3i(51,21,50))==0,"undo reverses stroke on another layer")
  await number(editor.layer,"20")
  await number(editor.origin_x,"49")
  check(editor.origin_x.value==49,"native numeric input pans visible terrain region")
  await stroke(editor.canvas)
  check(editor.draft.material_at(Vector3i(51,20,50))==2 and editor.draft.material_at(Vector3i(52,20,50))==2 and editor.draft.material_at(a)==0,"native panned painting preserves absolute cell coordinates")
  await click(editor.undo_button)
  check(editor.draft.material_at(Vector3i(51,20,50))==0 and editor.draft.material_at(Vector3i(52,20,50))==0,"panned stroke remains one reversible transaction")
  await number(editor.origin_x,"48")
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/terrain-editor-"+str(int(factor*100))+".png")==OK,"native terrain editor capture saved")
  await click(editor.close_button)
  check(not editor.visible and menu._center.visible and menu._seed_input.text=="42","closing editor preserves ordinary menu configuration")
 settings.apply_settings(original,false)
 finish()
func finish()->void:
 print("%s: terrain editor native input (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
