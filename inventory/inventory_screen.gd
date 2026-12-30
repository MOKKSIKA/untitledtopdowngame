extends CanvasLayer
## Shows the inventory (E), the hotbar and short messages. The hotbar is the first row of the inventory.

signal thrown(item: String, amount: int)

const Inventory := preload("res://inventory/inventory.gd")
const SLOT_SIZE := Vector2(112, 112)
const HOTBAR := 8

var inventory: Inventory
var crate: Inventory  # the one that is open, or null
var message_tween: Tween
var selected := 0  # slot of the hotbar

@onready var screen: Control = $Screen
@onready var grid: GridContainer = %Slots
@onready var crate_grid: GridContainer = %CrateSlots
@onready var help: String = %Help.text
@onready var upgrade_button: Button = %Upgrade
@onready var hint: Label = $Hint
@onready var hotbar: HBoxContainer = $Hotbar


func setup(value: Inventory) -> void:
	inventory = value
	inventory.changed.connect(_refresh)
	for i in HOTBAR:
		var box := _new_slot()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hotbar.add_child(box)
	_refresh()


func open_crate(value: Inventory) -> void:
	crate = value
	crate.changed.connect(_refresh)
	screen.show()
	_refresh()


func close() -> void:
	if crate:
		crate.changed.disconnect(_refresh)
		crate = null
	screen.hide()
	_refresh()


## Shows a message at the bottom of the screen for a moment.
func say(text: String) -> void:
	hint.text = text
	hint.modulate.a = 1.0
	if message_tween:
		message_tween.kill()
	message_tween = create_tween()
	message_tween.tween_property(hint, "modulate:a", 0.0, 0.5).set_delay(1.5)


## The item in the selected slot of the hotbar, or "".
func selected_item() -> String:
	return inventory.slots[selected][0] if inventory.slots[selected] else ""


## Whether a point on the screen is on the hotbar, gaps between the slots included.
func is_on_hotbar(point: Vector2) -> bool:
	var first: Rect2 = hotbar.get_child(0).get_global_rect()
	return hotbar.visible and first.merge(hotbar.get_child(-1).get_global_rect()).has_point(point)


func _select(slot: int) -> void:
	selected = posmod(slot, HOTBAR)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.physical_keycode >= KEY_1 and event.physical_keycode < KEY_1 + HOTBAR:
		_select(event.physical_keycode - KEY_1)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_select(selected - 1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_select(selected + 1)
		elif event.button_index == MOUSE_BUTTON_LEFT and hotbar.visible:
			for i in HOTBAR:
				if hotbar.get_child(i).get_global_rect().has_point(event.position):
					_select(i)


# _input, so that Esc closes this before the pause menu gets it.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory") or (screen.visible and event.is_action_pressed("ui_cancel")):
		if screen.visible:
			close()
		else:
			screen.show()
			_refresh()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	hotbar.visible = not screen.visible
	for i in HOTBAR:
		_fill(hotbar.get_child(i), inventory, i)
	if not screen.visible:
		return
	_fill_grid(grid, inventory)
	%Crate.visible = crate != null
	%Help.text = "Drag to move things. Right-click moves one,\nShift + right-click the whole stack." if crate else help
	%Cost.visible = not crate
	upgrade_button.visible = not crate
	if crate:
		_fill_grid(crate_grid, crate)

	var cost := inventory.upgrade_cost()
	upgrade_button.disabled = not inventory.can_upgrade()
	upgrade_button.text = "Upgrade" if cost else "Fully upgraded"
	%Cost.text = "%d more slots for:  %s" % [Inventory.SLOTS[inventory.level + 1] - inventory.slots.size(), inventory.describe(cost)] if cost else ""


func _fill_grid(boxes: GridContainer, from: Inventory) -> void:
	while boxes.get_child_count() < from.slots.size():
		var index := boxes.get_child_count()
		var box := _new_slot()
		box.gui_input.connect(_on_slot_input.bind(boxes, index))
		box.set_drag_forwarding(_drag_from.bind(boxes, index), _can_drop, _drop_on.bind(boxes, index))
		boxes.add_child(box)
	for i in from.slots.size():
		_fill(boxes.get_child(i), from, i)


func _shown_in(boxes: GridContainer) -> Inventory:
	return inventory if boxes == grid else crate


func _fill(box: Control, from: Inventory, index: int) -> void:
	var slot = from.slots[index]
	box.tooltip_text = slot[0].capitalize() if slot else ""
	box.get_node("Icon").texture = Inventory.ITEMS[slot[0]] if slot else null
	box.get_node("Count").text = str(slot[1]) if slot and slot[1] > 1 else ""
	box.get_node("Selected").visible = index == selected and from == inventory


func _drag_from(_at: Vector2, boxes: GridContainer, index: int) -> Variant:
	var from := _shown_in(boxes)
	if from.slots[index] == null:
		return null
	var preview := TextureRect.new()
	preview.texture = Inventory.ITEMS[from.slots[index][0]]
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.size = SLOT_SIZE * 0.7
	boxes.get_child(index).set_drag_preview(preview)
	return [from, index]


func _can_drop(_at: Vector2, data: Variant) -> bool:
	return data is Array and data.size() == 2 and data[0] in [inventory, crate]


func _drop_on(_at: Vector2, data: Variant, boxes: GridContainer, index: int) -> void:
	data[0].move(data[1], index, _shown_in(boxes))


func _new_slot() -> Control:
	var box := Panel.new()
	box.custom_minimum_size = SLOT_SIZE
	box.add_theme_stylebox_override("panel", screen.get_theme_stylebox("pressed", "Button"))
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
	box.add_child(icon)
	var label := Label.new()
	label.name = "Count"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	label.add_theme_constant_override("outline_size", 12)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	box.add_child(label)
	var mark := Panel.new()
	mark.name = "Selected"
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.add_theme_stylebox_override("panel", screen.get_theme_stylebox("focus", "Button"))
	mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_child(mark)
	return box


func _on_slot_input(event: InputEvent, boxes: GridContainer, index: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		var from := _shown_in(boxes)
		var slot = from.slots[index]
		if slot and crate:
			from.give(index, slot[1] if event.shift_pressed else 1, inventory if from == crate else crate)
		elif slot:
			var item: String = slot[0]
			var amount: int = slot[1] if event.shift_pressed else 1
			inventory.remove_from(index, amount)
			thrown.emit(item, amount)


func _on_upgrade() -> void:
	inventory.upgrade()
