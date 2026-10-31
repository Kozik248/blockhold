extends Node
const Biome=preload("res://scripts/system/map_biome.gd")
const Definition=preload("res://scripts/system/map_definition.gd")
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
const OPTIONS=[["Teren","terrain",0],["Kryształ (K)","crystal",0],["Start 1","spawns",0],["Start 2","spawns",1],["Start 3","spawns",2],["Start 4","spawns",3],["Drzewo (D)","trees",0],["Roślina (R)","fiber_plants",0],["Podpora wyspy (P)","anchors",0],["Wejście wrogów (W)","enemy_spawn",0],["Usuń znaczniki","clear",0]]
var editor:Control
var selector:OptionButton
var biome_selector:OptionButton
var rules_selector:OptionButton
const RULE_OPTIONS=[null,{"mode":0,"profile":"standard.v1"},{"mode":1,"profile":"standard.v1"},{"mode":1,"profile":"training.v1"}]
var name_input:LineEdit
var test_button:Button
var kind:String="terrain"
var slot:int=0
func _ready()->void:
 editor=get_parent()
 var heading:HBoxContainer=editor.close_button.get_parent()
 test_button=editor._button(heading,"Testuj mapę");heading.move_child(test_button,1);test_button.pressed.connect(test_map)
 test_button.tooltip_text="Uruchom próbę z bieżącym trybem gry. Powrót zachowa projekt; zapisy rozgrywki są wyłączone."
 var row:HFlowContainer=editor.layer.get_parent()
 var tool_row:=HBoxContainer.new();row.add_child(tool_row)
 var label:=Label.new();label.text="Narzędzie";label.add_theme_font_size_override("font_size",14);tool_row.add_child(label)
 selector=OptionButton.new();selector.custom_minimum_size=Vector2(170,32);selector.add_theme_font_size_override("font_size",14)
 for item:Array in OPTIONS:selector.add_item(item[0])
 tool_row.add_child(selector);selector.item_selected.connect(_select)
 var name_row:=HBoxContainer.new();row.add_child(name_row)
 label=Label.new();label.text="Nazwa";label.add_theme_font_size_override("font_size",14);name_row.add_child(label)
 name_input=LineEdit.new();name_input.max_length=64;name_input.custom_minimum_size=Vector2(180,32);name_input.add_theme_font_size_override("font_size",14);name_row.add_child(name_input)
 name_input.text_submitted.connect(commit_title);name_input.focus_exited.connect(commit_title)
 var rules_row:=HBoxContainer.new();row.add_child(rules_row)
 label=Label.new();label.text="Reguły próby";label.add_theme_font_size_override("font_size",14);rules_row.add_child(label)
 rules_selector=OptionButton.new();rules_selector.custom_minimum_size=Vector2(180,32);rules_selector.add_theme_font_size_override("font_size",14);rules_row.add_child(rules_selector)
 for text:String in ["Z menu gry","Sandbox","Invasion / Standard","Invasion / Trening"]:rules_selector.add_item(text)
 rules_selector.tooltip_text="Wybrany tryb i profil próby zapisują się z projektem. Z menu gry używa bieżącego wyboru w menu."
 rules_selector.item_selected.connect(_select_rules)
 var biome_row:=HBoxContainer.new();row.add_child(biome_row)
 label=Label.new();label.text="Paleta biomu";label.add_theme_font_size_override("font_size",14);biome_row.add_child(label)
 biome_selector=OptionButton.new();biome_selector.custom_minimum_size=Vector2(115,32);biome_selector.add_theme_font_size_override("font_size",14);biome_row.add_child(biome_selector)
 for title:String in Biome.TITLES:biome_selector.add_item(title)
 biome_selector.tooltip_text="Paleta górnych powierzchni ziemi. Nie zmienia terenu, surowców ani roślin."
 biome_selector.item_selected.connect(_select_biome)
 refresh()
func _select(index:int)->void:
 if index<0 or index>=OPTIONS.size():return
 kind=OPTIONS[index][1];slot=OPTIONS[index][2];editor.canvas.cancel_stroke()
 if kind=="terrain":editor.hint.text="LPM i przeciąganie: jedno pociągnięcie. Zmień warstwę Y i początek widoku, aby edytować dalszy teren."
 elif kind=="clear":editor.hint.text="Kliknij komórkę, aby usunąć jej znaczniki. Teren pozostanie zachowany."
 else:editor.hint.text="LPM umieszcza znacznik. Drugi klik usuwa drzewo, roślinę lub podporę."
func commit_title(_text:String="")->void:
 editor.draft.set_title(name_input.text)
func refresh()->void:
 biome_selector.select(Biome.IDS.find(editor.draft.biome_snapshot()))
 var chosen:Variant=editor.draft.playtest_rules_snapshot();var index:int=0
 for i:int in range(RULE_OPTIONS.size()):
  if RULE_OPTIONS[i]==chosen:index=i;break
 rules_selector.select(index)
 if not name_input.has_focus():name_input.text=str(editor.draft.definition_snapshot().get("title",""))
func place(cell:Vector3i)->void:
 if not Grid.contains(cell) or kind=="terrain":return
 var result:Dictionary=editor.draft.clear_markers_at(cell) if kind=="clear" else editor.draft.set_marker(kind,cell,slot)
 editor.refresh()
 if not result.accepted:editor.status.text="Nie udało się zmienić znacznika."
func _put(result:Dictionary,value:Variant,label:String,color:Color)->void:
 if value==null:return
 var cell:Vector3i=Definition._cell(value)
 if cell.y!=int(editor.layer.value) or cell.x<int(editor.origin_x.value) or cell.x>=int(editor.origin_x.value)+32 or cell.z<int(editor.origin_z.value) or cell.z>=int(editor.origin_z.value)+32:return
 if not result.has(cell):result[cell]={"text":label,"color":color,"items":[]}
 result[cell].items.append({"text":label,"color":color})
func markers()->Dictionary:
 var result:Dictionary={};var data:Dictionary=editor.draft.definition_snapshot()
 _put(result,data.crystal,"K",Color("55c9ff"));_put(result,data.enemy_spawn,"W",Color("ff6b64"))
 for index:int in range(4):_put(result,data.spawns[index],str(index+1),Color("f4f2df"))
 for value:Variant in data.trees:_put(result,value,"D",Color("69c86f"))
 for value:Variant in data.fiber_plants:_put(result,value,"R",Color("b1dc70"))
 for value:Variant in data.anchors:_put(result,value,"P",Color("edc76a"))
 return result

func test_map()->Dictionary:
 commit_title()
 var result:Dictionary=preload("res://scripts/system/map_playtest.gd").start(editor)
 if result.error!=OK:editor.get_node("TerrainFileTool").message(result.message,true)
 return result

func _select_rules(index:int)->void:
 if index<0 or index>=RULE_OPTIONS.size() or editor.host._switching:return
 editor.canvas.cancel_stroke();editor.draft.set_playtest_rules(RULE_OPTIONS[index]);editor.refresh()

func _select_biome(index:int)->void:
 if index<0 or index>=Biome.IDS.size() or editor.host._switching:return
 editor.canvas.cancel_stroke();editor.draft.set_biome(Biome.IDS[index]);editor.refresh()
