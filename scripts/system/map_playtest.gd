extends RefCounted
## Ephemeral in-process draft handoff. No Nodes or saved games are stored here.
const Definition=preload("res://scripts/system/map_definition.gd")
const Seed=preload("res://scripts/ui/world_seed_input.gd")
const ACTIVE="_blockhold_editor_playtest"
const RETURN_KEY="_blockhold_editor_return"
static func _error(message:String,error:Error=ERR_INVALID_DATA)->Dictionary:return {"error":error,"message":message}
static func _issue(reason:String)->String:
 match reason:
  "TITLE":return "Nadaj mapie nazwę."
  "CRYSTAL":return "Ustaw kryształ na podpartym polu z wolnym miejscem nad nim."
  "ENEMY_SPAWN":return "Ustaw wejście wrogów na podpartym, wolnym polu."
  "SPAWN_COUNT","CELL_SPAWNS","CLEARANCE_SPAWNS":return "Rozmieść cztery starty cywilów na wolnych, podpartych polach."
  "ANCHORS","ANCHOR_SUPPORT","CELL_ANCHORS":return "Dodaj podporę wyspy w zajętej komórce terenu."
  "OVERLAP":return "Rozsuń nakładające się znaczniki."
  "CLEARANCE_TREES","CLEARANCE_FIBER_PLANTS":return "Zostaw wolne miejsce nad drzewami i roślinami."
  _:return "Popraw teren i znaczniki przed uruchomieniem próby."
static func start(editor:Node)->Dictionary:
 if not editor.is_inside_tree() or not editor.visible or editor.host._switching:return _error("Zmiana ekranu jest w toku.",ERR_BUSY)
 var tree:SceneTree=editor.get_tree()
 if tree.has_meta(RETURN_KEY):return _error("Próba mapy jest już w toku.",ERR_BUSY)
 var raw:PackedByteArray=editor.draft.snapshot();var metadata:Dictionary=editor.draft.definition_snapshot()
 var report:Dictionary=Definition.inspect(raw,metadata)
 if not report.valid:return _error(_issue(str(report.issues[0])))
 var seed:Dictionary=Seed.parse(editor.host._seed_input.text)
 if not seed.valid:return _error("Wpisz poprawne ziarno w menu gry lub pozostaw pole puste.")
 var packed:PackedScene=load(editor.host.game_scene) as PackedScene
 if packed==null:return _error("Nie można otworzyć sceny próby.",ERR_CANT_CREATE)
 var scene:Node=packed.instantiate();var world:Node=scene.get_node_or_null("VoxelWorldManager")
 if world==null or world.configure_authored_map(raw,metadata,editor.draft.biome_snapshot())!=OK:
  scene.free();return _error("Nie można przygotować tej mapy.")
 world.set_meta(ACTIVE,true);world.island_seed=seed.seed
 world.new_game_mode=editor.host._mode.get_selected_id();world.new_game_rule_profile=str(editor.host._profile.get_item_metadata(editor.host._profile.selected))
 var chosen_rules:Variant=editor.draft.playtest_rules_snapshot()
 if chosen_rules!=null:world.new_game_mode=chosen_rules.mode;world.new_game_rule_profile=chosen_rules.profile
 var bundle:Dictionary={"draft":editor.draft,"layer":editor.layer.value,"x":editor.origin_x.value,"z":editor.origin_z.value,"brush":editor.brush_selector.selected,"material":editor.selected_material,"tool":editor.authoring.selector.selected,"seed":editor.host._seed_input.text,"mode":editor.host._mode.selected,"profile":editor.host._profile.selected,"layout":editor.host._layout.selected}
 tree.set_meta(RETURN_KEY,bundle);editor.get_node("TerrainFileTool").cancel();editor.host._set_switching(true)
 var manager:Node=editor.host._save_manager()
 if manager!=null:manager.clear_pending_load()
 var error:Error=tree.change_scene_to_node(scene)
 if error!=OK:
  tree.remove_meta(RETURN_KEY);scene.free();editor.host._set_switching(false);return _error("Nie można uruchomić próby. Projekt zachowano.",error)
 return {"error":OK}
static func restore(menu:Node)->void:
 if not menu.is_inside_tree() or not menu.get_tree().has_meta(RETURN_KEY):return
 var bundle:Dictionary=menu.get_tree().get_meta(RETURN_KEY);menu.get_tree().remove_meta(RETURN_KEY)
 var editor:Node=menu.get_node("TerrainEditor");editor.draft=bundle.draft
 menu._seed_input.text=bundle.seed;menu._mode.select(bundle.mode);menu._profile.select(bundle.profile);menu._layout.select(bundle.layout);menu._update_mode_description(bundle.mode)
 editor.layer.value=bundle.layer;editor.origin_x.value=bundle.x;editor.origin_z.value=bundle.z
 editor.brush_selector.select(int(bundle.get("brush",0)));editor._select_brush(int(bundle.get("brush",0)))
 var material:int=int(bundle.get("material",2))
 if not editor.material_buttons.has(material):material=2
 editor.material_buttons[material].button_pressed=true;editor._select(material)
 editor.authoring.selector.select(bundle.tool);editor.authoring._select(bundle.tool)
 editor.refresh();editor.open_editor()
