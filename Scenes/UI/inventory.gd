extends Control

const ITEMS = preload("res://Assets/Scripts/inventory_data.gd")
const POTION_ICON = preload("res://Assets/images/items/hp_potion.svg")
const PAPER = preload("res://Assets/Scripts/parchment_ui.gd")

var player: Node
var slot_buttons: Array[Button] = []
var slot_counts: Array[Label] = []
@onready var panel: PanelContainer = $Center/Panel
@onready var grid: GridContainer = $Center/Panel/Margin/Content/Grid
@onready var title: Label = $Center/Panel/Margin/Content/Header/Title
@onready var close_button: Button = $Center/Panel/Margin/Content/Header/Close
@onready var hint: Label = $Center/Panel/Margin/Content/Hint

func _ready() -> void:
	PAPER.panel(panel)
	PAPER.label(title)
	PAPER.label(hint)
	PAPER.button(close_button, false)
	close_button.pressed.connect(close)
	for index in range(ITEMS.CAPACITY):
		var button := Button.new()
		button.name = "Slot%d" % (index + 1)
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		PAPER.button(button, false)
		button.pressed.connect(_use_slot.bind(index))
		grid.add_child(button)
		var count := Label.new()
		count.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		count.offset_right = -5
		count.offset_bottom = -2
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		count.add_theme_font_size_override("font_size", 14)
		PAPER.label(count)
		count.add_theme_constant_override("shadow_offset_x", 1)
		count.add_theme_constant_override("shadow_offset_y", 1)
		count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(count)
		slot_buttons.append(button)
		slot_counts.append(count)
	resized.connect(_resize_grid)
	_resize_grid()

func setup(owner_player: Node) -> void:
	player = owner_player
	if not player.inventory.changed.is_connected(refresh):
		player.inventory.changed.connect(refresh)
	refresh()

func _translate(text: String) -> String:
	return player._localize(text) if is_instance_valid(player) else text

func _resize_grid() -> void:
	# Reserve header, padding and two translated hint lines on short screens.
	var cell := floorf(clampf(minf((size.x - 78) / 4, (size.y - 190) / 5), 32, 68))
	for button in slot_buttons:
		button.custom_minimum_size = Vector2(cell, cell)
	panel.custom_minimum_size.x = cell * 4 + 42

func refresh() -> void:
	if not is_instance_valid(player):
		return
	title.text = _translate("Inventory")
	close_button.text = "×"
	close_button.tooltip_text = _translate("Close Inventory")
	hint.text = _translate("Tap a potion to restore %d HP.") % ITEMS.HEAL_AMOUNT
	if is_instance_valid(player) and not player.mobile_mode:
		hint.text += "\n" + _translate("Press H to use an HP potion.")
	for index in range(slot_buttons.size()):
		var slot: Dictionary = player.inventory.slots[index]
		var occupied := not slot.is_empty()
		slot_buttons[index].icon = POTION_ICON if occupied else null
		slot_buttons[index].tooltip_text = (_translate("HP Potion") + " (+%d HP)" % ITEMS.HEAL_AMOUNT) if occupied else _translate("Empty")
		slot_counts[index].text = str(slot.get("quantity", ""))

func open() -> void:
	refresh()
	show()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	close_button.grab_focus()

func close() -> void:
	hide()
	if is_instance_valid(player) and player.GAME_STARTED and not player.is_dead:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if player.mobile_mode else Input.MOUSE_MODE_CAPTURED)

func _use_slot(index: int) -> void:
	if not is_instance_valid(player) or player.is_dead:
		return
	if player.use_inventory_potion(index):
		refresh()
	elif not player.inventory.slots[index].is_empty():
		hint.text = _translate("Health is already full.")
