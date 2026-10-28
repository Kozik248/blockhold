extends Control
const Draft=preload("res://scripts/system/terrain_draft.gd")
const Canvas=preload("res://scripts/ui/terrain_editor_canvas.gd")
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
var host:Control
var draft:RefCounted=Draft.new()
var open_button:Button
var close_button:Button
var undo_button:Button
var redo_button:Button
var layer:SpinBox
var origin_x:SpinBox
var origin_z:SpinBox
var canvas:Control
var status:Label
var material_buttons:Dictionary={}
var selected_material:int=2
func _ready()->void:
 host=get_parent();set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);hide()
 var blank:=PackedByteArray();blank.resize(Grid.VOLUME);draft.configure(blank)
 open_button=Button.new();open_button.name="TerrainEditorButton";open_button.text="Edytor"
 open_button.add_theme_font_size_override("font_size",14);open_button.custom_minimum_size.y=32
 open_button.tooltip_text="Otwórz osobny szkic terenu. Ziarno i ustawienia nowej partii pozostają zachowane."
 host.get_node("Center/Card/Content/Spacer/WorldSeed").add_child(open_button);open_button.pressed.connect(open_editor)
 var background:=ColorRect.new();background.color=Color("0b151e");background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(background)
 var margin:=MarginContainer.new();margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 for edge:String in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+edge,16)
 add_child(margin)
 var column:=VBoxContainer.new();column.add_theme_constant_override("separation",8);margin.add_child(column)
 var heading:=HBoxContainer.new();column.add_child(heading)
 var title:=Label.new();title.text="Szkic terenu";title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;title.add_theme_font_size_override("font_size",22);heading.add_child(title)
 close_button=_button(heading,"Wróć do menu");close_button.pressed.connect(close_editor)
 var coordinates:=HFlowContainer.new();column.add_child(coordinates)
 layer=_spin(coordinates,"Warstwa Y",63,20)
 origin_x=_spin(coordinates,"Początek X",96,48)
 origin_z=_spin(coordinates,"Początek Z",96,48)
 var palette:=HFlowContainer.new();column.add_child(palette)
 var group:=ButtonGroup.new()
 for item:Array in [[0,"Usuń"],[1,"Ziemia"],[2,"Kamień"],[3,"Ruda"],[4,"Podłoże"],[214,"Kryształ paliwowy"],[225,"Pomarańczowy kryształ"]]:
  var button:=_button(palette,item[1]);button.toggle_mode=true;button.button_group=group;button.button_pressed=item[0]==2
  material_buttons[item[0]]=button;button.pressed.connect(_select.bind(item[0]))
 var hint:=Label.new();hint.text="LPM i przeciąganie: jedno pociągnięcie. Zmień warstwę Y i początek widoku, aby edytować dalszy teren."
 hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;hint.add_theme_font_size_override("font_size",14);column.add_child(hint)
 var aspect:=AspectRatioContainer.new();aspect.ratio=1.0;aspect.stretch_mode=AspectRatioContainer.STRETCH_FIT;aspect.size_flags_vertical=Control.SIZE_EXPAND_FILL;column.add_child(aspect)
 canvas=Canvas.new();canvas.editor=self;canvas.custom_minimum_size=Vector2(64,64);aspect.add_child(canvas)
 var history:=HBoxContainer.new();column.add_child(history)
 undo_button=_button(history,"Cofnij");redo_button=_button(history,"Ponów")
 undo_button.pressed.connect(func():canvas.cancel_stroke();draft.undo();refresh())
 redo_button.pressed.connect(func():canvas.cancel_stroke();draft.redo();refresh())
 status=Label.new();status.size_flags_horizontal=Control.SIZE_EXPAND_FILL;status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;status.add_theme_font_size_override("font_size",14);history.add_child(status)
 var files:Node=preload("res://scripts/ui/terrain_file_tool.gd").new();files.name="TerrainFileTool";add_child(files)
 refresh()
func _button(parent:Node,text:String)->Button:
 var button:=Button.new();button.text=text;button.custom_minimum_size.y=32;button.add_theme_font_size_override("font_size",14);parent.add_child(button);return button
func _spin(parent:Node,text:String,maximum:int,value:int)->SpinBox:
 var label:=Label.new();label.text=text;label.add_theme_font_size_override("font_size",14);parent.add_child(label)
 var spin:=SpinBox.new();spin.min_value=0;spin.max_value=maximum;spin.step=1;spin.value=value;spin.custom_minimum_size.x=76;spin.add_theme_font_size_override("font_size",14);parent.add_child(spin)
 spin.value_changed.connect(_view_changed);return spin
func _view_changed(_value:float)->void:
 if is_instance_valid(canvas):canvas.cancel_stroke();refresh()
func _select(material:int)->void:selected_material=material
func refresh()->void:
 if not is_instance_valid(canvas):return
 canvas.queue_redraw();undo_button.disabled=not draft.can_undo();redo_button.disabled=not draft.can_redo()
 status.text="Warstwa %d · X %d–%d · Z %d–%d" % [int(layer.value),int(origin_x.value),int(origin_x.value)+31,int(origin_z.value),int(origin_z.value)+31]
func open_editor()->void:
 if host._switching or host._settings.visible:return
 host.get_node("MapPresetTool").cancel();host._center.hide();show();refresh()
func close_editor()->void:
 canvas.cancel_stroke();hide();host._center.show();host._fit_menu.call_deferred();open_button.grab_focus.call_deferred()
func _unhandled_key_input(event:InputEvent)->void:
 if visible and event.is_action_pressed("ui_cancel"):
  close_editor();get_viewport().set_input_as_handled()
