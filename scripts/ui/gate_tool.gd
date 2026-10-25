extends Node
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
var world: VoxelWorldManager
var hud: MainHUD
var player: PlayerController
var panel: PanelContainer
var title: Label
var action: Button
var cell := Vector3i.ZERO
var construction_id := 0
var pending: Array[Dictionary] = []
func _ready() -> void:
	player = get_parent() as PlayerController
	world = player._world
	hud = player._hud
	panel = PanelContainer.new()
	panel.name = "GateInspector"
	panel.position = Vector2(108, 80)
	panel.custom_minimum_size = Vector2(240, 110)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", hud._box(Color(0.045, 0.062, 0.08, 0.96), Color("42505a"), 8))
	hud._root.add_child(panel)
	hud.gate_panel = panel
	var column := VBoxContainer.new()
	panel.add_child(column)
	title = Label.new()
	title.add_theme_color_override("font_color", Color("f2cf58"))
	column.add_child(title)
	action = Button.new()
	action.focus_mode = Control.FOCUS_NONE
	action.custom_minimum_size.y = 36
	column.add_child(action)
	action.pressed.connect(func():
		if world.can_issue_orders() and construction_id == world.get_construction_id(cell):
			pending.append(world.make_world_command(Cmd.Kind.SET_GATE_OPEN, cell, {"open": world.get_voxel_material(cell) == C.BlockType.GATE})))
	var close := Button.new()
	close.text = "Zamknij panel"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(panel.hide)
	column.add_child(close)
	world.world_reset.connect(_cancel)
	var flow := world.get_node_or_null("../GameFlowManager")
	if flow != null: flow.state_changed.connect(func(_state: int): _cancel())
	panel.hide()
func _cancel() -> void:
	pending.clear()
	panel.hide()
func inspect_at(screen: Vector2) -> bool:
	var picked := world.pick_mine_cell(screen)
	if picked == world.NO_BUILD_HIT: return false
	var state := world.get_block_state(picked)
	if not preload("res://scripts/world/gate_state.gd").is_gate(int(state.id)) or not world.block_states.has(state.anchor): return false
	cell = state.anchor
	construction_id = world.get_construction_id(cell)
	panel.show()
	_refresh()
	return true
func _refresh() -> void:
	if construction_id != world.get_construction_id(cell) or not preload("res://scripts/world/gate_state.gd").is_gate(world.get_voxel_material(cell)):
		panel.hide()
		return
	var opened := world.get_voxel_material(cell) == C.BlockType.GATE_OPEN
	title.text = "BRAMA • %s" % ("OTWARTA" if opened else "ZAMKNIĘTA")
	action.text = "Zamknij bramę" if opened else "Otwórz bramę"
	action.tooltip_text = "Zamknięcie wymaga wolnego przejścia dla jednostek i towarów."
func _physics_process(_delta: float) -> void:
	var requests := pending.duplicate(true)
	pending.clear()
	for command: Dictionary in requests:
		var result := world.execute_game_command(command)
		hud.set_status("Stan bramy zmieniony." if result.accepted > 0 else ("Przejście zajęte — odsuń jednostki i towary." if result.reason == "occupied" else "Brama jest już niedostępna."))
	if panel.visible: _refresh()
