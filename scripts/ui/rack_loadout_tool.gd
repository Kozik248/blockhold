extends Node
## UI reads raw owned-item state; only Apply creates a simulation command.
const Equipment = preload("res://scripts/economy/equipment_catalog.gd")
const Economy = preload("res://scripts/economy/economy_catalog.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
var world: VoxelWorldManager
var hud: MainHUD
var player: PlayerController
var panel: PanelContainer
var title: Label
var status: Label
var requirements: Label
var choices: OptionButton
var apply: Button
var pending: Array[Dictionary] = []
var _focus_check_pending := false
var _rack: WeakRef
var _keys: Array[String] = []
var _epoch := 0
var _context := ""
var _revision := 0
var _equipment_revision := 0
var _economy_revision := 0
func _ready() -> void:
	player = get_parent() as PlayerController
	world = player._world
	hud = player._hud
	panel = PanelContainer.new()
	panel.name = "RackLoadoutInspector"
	panel.custom_minimum_size = Vector2(340,0)
	panel.size = Vector2(340,300)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel",hud._box(Color(0.045,0.062,0.08,0.96),Color("42505a"),8))
	hud._root.add_child(panel)
	hud.rack_panel = panel
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",8)
	panel.add_child(column)
	title = Label.new()
	title.text = "STOJAK WYPOSAŻENIA"
	column.add_child(title)
	choices = OptionButton.new()
	choices.fit_to_longest_item = false
	choices.custom_minimum_size = Vector2(320,36)
	choices.focus_mode = Control.FOCUS_NONE
	column.add_child(choices)
	choices.item_selected.connect(func(_index: int): _refresh())
	requirements = Label.new()
	requirements.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	requirements.custom_minimum_size.x = 320
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(320,100)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	requirements.custom_minimum_size.x = 300
	requirements.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(requirements)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.x = 320
	column.add_child(status)
	apply = Button.new()
	apply.text = "Wybierz zestaw"
	apply.focus_mode = Control.FOCUS_NONE
	apply.custom_minimum_size.y = 36
	column.add_child(apply)
	apply.pressed.connect(_queue)
	var close := Button.new()
	close.text = "Zamknij panel"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(_cancel)
	column.add_child(close)
	world.world_reset.connect(_cancel)
	hud.tool_selected.connect(func(_mode: int): _cancel())
	get_window().focus_exited.connect(func():
		_focus_check_pending = true
		_finish_focus_loss.call_deferred())
	choices.get_popup().focus_exited.connect(func():
		_popup_focus_lost.call_deferred())
	var flow := world.get_node_or_null("../GameFlowManager")
	if flow != null: flow.state_changed.connect(func(_state: int): _cancel())
	panel.hide()
func _cancel() -> void:
	pending.clear()
	_rack = null
	panel.hide()
func _finish_focus_loss() -> void:
	if not _focus_check_pending: return
	_focus_check_pending = false
	if choices.get_popup().visible and choices.get_popup().has_focus(): return
	_cancel()
func _popup_focus_lost() -> void:
	if not get_window().has_focus() and not choices.get_popup().has_focus(): _cancel()
func _current() -> WeaponRack:
	var rack := _rack.get_ref() as WeaponRack if _rack != null else null
	if not is_instance_valid(rack) or not rack.is_available() or rack._world != world or rack.faction_id != Faction.Id.PLAYER: return null
	if world._command_epoch != _epoch or world._command_context != _context or Equipment.revision != _equipment_revision or Economy.revision != _economy_revision: return null
	if rack.built_block and world.get_command_target_revision(rack.cell) != _revision: return null
	return rack
func inspect_at(screen: Vector2) -> bool:
	# Actor capsules are queried geometrically because their physics layer is0.
	if player._pick_worker(screen) != null or player._pick_enemy(screen) != null: return false
	if not world._pick_weapon_rack(screen): return false
	var rack := world._picked_rack
	world._picked_rack = null
	var camera := world.get_viewport().get_camera_3d()
	var origin := camera.project_ray_origin(screen)
	var query := PhysicsRayQueryParameters3D.create(origin,origin+camera.project_ray_normal(screen)*camera.far,1|2|4|8|16)
	query.collide_with_areas = true
	var hit := world.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty(): return false
	var own_hit: bool = hit.collider.get_parent() == rack
	if not own_hit and rack.built_block and hit.collider is CollisionObject3D and (int(hit.collider.collision_layer)&2) != 0:
		own_hit = Vector3i(world.to_local(hit.position-hit.normal*0.001).floor()) == rack.cell
	return open_for(rack) if own_hit else false
func open_for(rack: WeaponRack) -> bool:
	_cancel()
	if not is_instance_valid(rack) or not rack.is_available() or rack._world != world or rack.faction_id != Faction.Id.PLAYER or not world.can_issue_orders(): return false
	_keys.clear()
	choices.clear()
	for definition: Dictionary in Equipment.all_definitions():
		_keys.append(definition.key)
		choices.add_item(definition.name)
		choices.set_item_tooltip(choices.item_count-1,definition.name)
	if not rack.loadout_key in _keys: return false
	choices.select(_keys.find(rack.loadout_key))
	_rack = weakref(rack)
	_epoch = world._command_epoch
	_context = world._command_context
	_revision = world.get_command_target_revision(rack.cell) if rack.built_block else 0
	_equipment_revision = Equipment.revision
	_economy_revision = Economy.revision
	panel.get_parent().move_child(panel,-1)
	panel.show()
	_refresh()
	return true
func _occupied(rack: WeaponRack) -> bool:
	return rack.charges > 0 or not rack._loadout_items.is_empty()
func _reserved(rack: WeaponRack) -> bool:
	return rack._equipment_owner != null and is_instance_valid(rack._equipment_owner.get_ref())
func _refresh() -> void:
	var rack := _current()
	if rack == null or player.mode != PlayerController.Mode.SELECT or not world.can_issue_orders():
		_cancel()
		return
	var key := _keys[choices.selected]
	var names: PackedStringArray = []
	for item: Dictionary in Equipment.items_for(key): names.append(Catalog.resource_name(Economy.material_for_key(item.item)))
	requirements.text = "Wymagane: "+", ".join(names)
	var delivered := rack._loadout_items.size() if rack.loadout_key != Equipment.KNIGHT_KEY else rack.charges
	var total := Equipment.items_for(rack.loadout_key).size()
	status.text = "Aktualnie: %s\nDostarczono: %d/%d" % [Equipment.definition(rack.loadout_key).name,delivered,total]
	var locked := _occupied(rack) or _reserved(rack)
	if locked: status.text += "\nZmiana wymaga pustego, niezarezerwowanego stojaka."
	choices.disabled = locked
	apply.disabled = locked or key == rack.loadout_key or not pending.is_empty()
	panel.size = Vector2(340,0)
	var available := hud._root.size
	panel.position = Vector2(maxf(0.0,(available.x-panel.size.x)*0.5),maxf(0.0,(available.y-panel.size.y)*0.5))
func _queue() -> void:
	var rack := _current()
	if rack == null or not world.can_issue_orders() or get_tree().paused or _occupied(rack) or _reserved(rack) or not pending.is_empty(): return
	var key := _keys[choices.selected]
	if key == rack.loadout_key: return
	pending.append(world.make_game_command(Cmd.Kind.SET_RACK_LOADOUT,[],Vector3i.ZERO,world.get_entity_id(rack),_revision,{"key":key}))
	_refresh()
func _physics_process(_delta: float) -> void:
	if _focus_check_pending: _finish_focus_loss()
	if not panel.visible: return
	if _current() == null or not world.can_issue_orders() or player.mode != PlayerController.Mode.SELECT:
		_cancel()
		return
	var requests := pending.duplicate(true)
	pending.clear()
	for command: Dictionary in requests:
		# Keep the captured target/context, but issue after any intervening order.
		command.id = world.make_game_command(command.kind,[],Vector3i.ZERO,command.target_id,command.target_revision,command.payload).id
		var result := world.execute_game_command(command)
		hud.set_status("Zestaw stojaka zmieniony." if result.accepted > 0 else "Stojak nie pozwala już zmienić zestawu.")
	_refresh()
