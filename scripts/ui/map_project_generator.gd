extends Control
## Modal authoring generation; the previous draft survives until a successful owned handoff.
const Source=preload("res://scripts/system/generated_map_project.gd")
const Seed=preload("res://scripts/ui/world_seed_input.gd")
const Stream=preload("res://scripts/system/session_rng.gd")
const Layouts=preload("res://scripts/world/world_map_layout.gd")
var editor:Control
var button:Button
var confirmation:ConfirmationDialog
var cancel_button:Button
var label:Label
var busy:bool=false
var pending:Dictionary={}
var thread:Thread
var source:RefCounted
var _target:RefCounted
var _revision:int=-1
var _cancel_requested:bool=false
func _ready()->void:
 editor=get_parent();set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);hide()
 var row:HBoxContainer=editor.undo_button.get_parent();button=editor._button(row,"Generuj z ziarna");row.move_child(button,3);button.pressed.connect(request_generation)
 button.tooltip_text="Utwórz edytowalny teren i znaczniki z ziarna oraz układu w menu. Przed zastąpieniem projektu pojawi się potwierdzenie."
 var shade:=ColorRect.new();shade.color=Color(0.03,0.06,0.09,0.96);shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(shade)
 var center:=CenterContainer.new();center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(center);var column:=VBoxContainer.new();column.add_theme_constant_override("separation",20);center.add_child(column)
 label=Label.new();label.text="Tworzenie projektu mapy…";label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;column.add_child(label)
 cancel_button=editor._button(column,"Anuluj generowanie");cancel_button.pressed.connect(cancel_generation)
 confirmation=ConfirmationDialog.new();confirmation.title="Generuj nowy projekt mapy";confirmation.ok_button_text="Generuj projekt";confirmation.cancel_button_text="Zachowaj bieżący";confirmation.exclusive=true;confirmation.transient=true;add_child(confirmation);confirmation.confirmed.connect(_confirm);confirmation.canceled.connect(_dismiss)
 confirmation.get_label().autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
func _message(text:String,failed:bool)->void:editor.get_node("TerrainFileTool").message(text,failed)
func request_generation()->void:
 if busy or confirmation.visible or not editor.visible or editor.host._switching:return
 if editor.get_node("TerrainFileTool").active or editor.get_node("MapProjectBrowser").visible or editor.get_node("MapPreview").visible:return
 var parsed:Dictionary=Seed.parse(editor.host._seed_input.text);var layout:Variant=editor.host._layout.get_item_metadata(editor.host._layout.selected)
 if not parsed.valid:_message("Wpisz poprawne ziarno w menu gry albo pozostaw je puste. Projekt zachowano.",true);return
 if not Layouts.valid(layout):_message("Wybrany układ mapy jest nieobsługiwany. Projekt zachowano.",true);return
 pending={"seed":Stream.new().choose_map_seed(parsed.seed),"layout":layout};editor.canvas.cancel_stroke()
 confirmation.dialog_text="Układ: "+Layouts.title(layout)+"\nZiarno: "+str(pending.seed)+"\n\nPowstanie pełny teren, roślinność i znaczniki startowe. Udane generowanie zastąpi bieżący projekt i wyczyści historię cofania. Anulowanie zachowa szkic."
 var bounds:Vector2i=Vector2i(editor.get_viewport().get_visible_rect().size);confirmation.popup_centered(Vector2i(mini(650,bounds.x-48),mini(320,bounds.y-64)))
func _dismiss()->void:pending.clear();confirmation.hide()
func _confirm()->void:
 if busy or pending.is_empty():return
 confirmation.hide()
 if not editor.visible or editor.host._switching:pending.clear();return
 source=Source.new()
 if source.configure(pending.seed,pending.layout)!=OK:pending.clear();_message("Nie można przygotować generatora. Projekt zachowano.",true);return
 pending.clear();_target=editor.draft;_revision=editor.draft.revision;_cancel_requested=false;busy=true;cancel_button.disabled=false;label.text="Tworzenie projektu mapy…";show();move_to_front();thread=Thread.new()
 var error:Error=thread.start(source.run)
 if error!=OK:thread=null;busy=false;hide();_message("Nie można uruchomić generatora. Projekt zachowano.",true)
func cancel_generation()->void:
 if not busy:_dismiss();return
 _cancel_requested=true;source.cancel();cancel_button.disabled=true;label.text="Anulowanie. Bieżący projekt pozostanie zachowany…"
func _process(_delta:float)->void:
 if not busy or thread==null or thread.is_alive():return
 var result:Dictionary=thread.wait_to_finish();thread=null;busy=false;hide()
 if _cancel_requested or result.error==ERR_SKIP:_message("Anulowano generowanie. Bieżący projekt i historię zachowano.",false);return
 if result.error!=OK:_message("Nie udało się przygotować kompletnej mapy. Bieżący projekt zachowano.",true);return
 if not editor.visible or editor.host._switching or editor.draft!=_target or editor.draft.revision!=_revision:_message("Projekt zmienił się podczas generowania. Nowy wynik pominięto; bieżący szkic zachowano.",true);return
 if editor.draft.configure(result.terrain,result.definition)!=OK:_message("Wynik generowania jest niepoprawny. Bieżący projekt zachowano.",true);return
 var cell:Vector3i=preload("res://scripts/system/map_definition.gd")._cell(result.definition.crystal)
 editor.layer.value=cell.y;editor.origin_x.value=clampi(cell.x-16,0,96);editor.origin_z.value=clampi(cell.z-16,0,96);editor.refresh();button.grab_focus()
 _message("Utworzono projekt: "+str(result.definition.title)+". Możesz go edytować i zapisać. Testuj mapę sprawdzi rzeczywisty start.",false)
func _input(event:InputEvent)->void:
 if busy and (event is InputEventKey or event is InputEventAction):
  if event.is_action_pressed("ui_cancel"):cancel_generation()
  get_viewport().set_input_as_handled()
func _exit_tree()->void:
 if thread!=null and thread.is_started():source.cancel();thread.wait_to_finish()
