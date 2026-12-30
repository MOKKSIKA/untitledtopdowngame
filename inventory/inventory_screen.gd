extends CanvasLayer
## Shows the inventory (E), the hotbar and short messages. The first slots of the inventory are the hotbar, the grid has the rest.

signal thrown(item: String, amount: int)

const Inventory := preload("res://inventory/inventory.gd")
const Lock := preload("res://inventory/lock.gd")
const SCALE := 4  # how much bigger the pictures are shown
const SLOT_SIZE := Vector2(24, 24) * SCALE
const SELECTED_GROW := 1 * SCALE  # on each side, a whole pixel of the picture so it stays sharp
const HOTBAR := 8
const HOTBAR_EDGE := 16.0  # pixels of the back around the slots
const BACK := Rect2i(0, 0, 48, 32)  # in the picture of the slots
const SELECTED := Rect2i(84, 4, 24, 24)
const CORNER := 6
const PICTURE := preload("res://assets/sprites/ui/inventory/inventory.png")
const PICTURE_CORNER := Vector2(1, 21)  # what is drawn there is at the corner of Bag
const TABS := [12, 31, 51, 71]  # where they are in the picture, the first one is the inventory
const TAB_SIZE := Vector2(18, 24)
const TAB_OPEN := 21  # y in the picture
const TAB_CLOSED := 46
const LOCK_DELAY := 0.07  # seconds from one lock to the next, when several open
# Pixels in Bag, the crate goes over the grid.
const GRID_PLACE := Vector2(388, 184)
const GRID_PLACE_CRATE := Vector2(194, 244)
const HELP_GAP := 12.0

@export var slot_style: StyleBoxTexture
@export var selected_shine: ShaderMaterial

var inventory: Inventory
var crate: Inventory  # the one that is open, or null
var message_tween: Tween
var selected := 0  # slot of the hotbar
var selected_style: StyleBoxTexture
var tabs := ButtonGroup.new()

@onready var screen: Control = $Screen
@onready var grid: GridContainer = %Slots
@onready var crate_grid: GridContainer = %CrateSlots
@onready var help: String = %Help.text
@onready var upgrade_button: Button = %Upgrade
@onready var hint: Label = $Hint
@onready var hotbar: HBoxContainer = $Hotbar
@onready var hunger_bar: ProgressBar = $Hunger
@onready var map_page: Control = %Map


func setup(value: Inventory) -> void:
	inventory = value
	inventory.changed.connect(_refresh)
	selected_style = _enlarged(SELECTED)
	for i in HOTBAR:
		_add_slot(hotbar, i)
	for i in range(HOTBAR, Inventory.SLOTS[-1]):
		_add_slot(grid, i)
		var lock := Lock.new()
		lock.name = "Lock"
		grid.get_child(-1).add_child(lock)
	var back := _enlarged(BACK)
	%Crate.add_theme_stylebox_override("panel", back)
	%Page.add_theme_stylebox_override("panel", back)
	for x in TABS:
		_add_tab(x)
	%Tabs.get_child(0).button_pressed = true
	_refresh()


# A style box can not show a picture bigger without blurring its corners, so this enlarges the picture first.
func _enlarged(part: Rect2i) -> StyleBoxTexture:
	var image := slot_style.texture.get_image().get_region(part)
	image.resize(part.size.x * SCALE, part.size.y * SCALE, Image.INTERPOLATE_NEAREST)
	var style := StyleBoxTexture.new()
	style.texture = ImageTexture.create_from_image(image)
	style.set_texture_margin_all(CORNER * SCALE)
	style.set_content_margin_all(HOTBAR_EDGE)
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	return style


func _add_tab(x: int) -> void:
	var tab := TextureButton.new()
	tab.toggle_mode = true
	tab.button_group = tabs
	tab.focus_mode = Control.FOCUS_NONE
	tab.ignore_texture_size = true
	tab.stretch_mode = TextureButton.STRETCH_SCALE
	tab.texture_normal = _piece(Vector2(x, TAB_CLOSED))
	tab.texture_pressed = _piece(Vector2(x, TAB_OPEN))
	tab.position = (Vector2(x, TAB_CLOSED) - PICTURE_CORNER) * SCALE
	tab.size = TAB_SIZE * SCALE
	tab.toggled.connect(func(_on): _refresh())
	%Tabs.add_child(tab)


func _piece(corner: Vector2) -> AtlasTexture:
	var piece := AtlasTexture.new()
	piece.atlas = PICTURE
	piece.region = Rect2(corner, TAB_SIZE)
	return piece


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
	%Tabs.get_child(0).button_pressed = true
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


## Whether a point on the screen is on the hotbar, gaps between and around the slots included.
func is_on_hotbar(point: Vector2) -> bool:
	var first: Rect2 = hotbar.get_child(0).get_global_rect()
	return first.merge(hotbar.get_child(-1).get_global_rect()).grow(HOTBAR_EDGE).has_point(point)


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
		elif event.button_index == MOUSE_BUTTON_LEFT:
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
	for i in HOTBAR:
		_fill(hotbar.get_child(i), inventory, i)
		# While playing, clicks on it are handled in _unhandled_input.
		hotbar.get_child(i).mouse_filter = Control.MOUSE_FILTER_STOP if screen.visible else Control.MOUSE_FILTER_IGNORE
	if not screen.visible:
		return
	for i in range(HOTBAR, Inventory.SLOTS[-1]):
		_fill(grid.get_child(i - HOTBAR), inventory, i)
		var lock: Lock = _lock(i)
		lock.visible = i >= inventory.slots.size() or lock.is_opening()
	if crate:
		while crate_grid.get_child_count() < crate.slots.size():
			_add_slot(crate_grid, crate_grid.get_child_count())
		for i in crate.slots.size():
			_fill(crate_grid.get_child(i), crate, i)

	var page := not crate and tabs.get_pressed_button() != %Tabs.get_child(0)
	%Page.visible = page
	map_page.visible = tabs.get_pressed_button() == %Tabs.get_child(1)
	%Crate.visible = crate != null
	%Tabs.visible = not crate
	%Character.visible = not crate and not page
	%Grid.visible = not page
	%Grid.position = GRID_PLACE_CRATE if crate else GRID_PLACE
	%Help.visible = not page
	%Help.text = "Drag to move things. Right-click moves one, Shift + right-click the whole stack." if crate else help
	%Help.position.y = %Grid.position.y + %Grid.size.y + HELP_GAP

	var cost := inventory.upgrade_cost()
	%Upgrades.visible = not crate and not page and not cost.is_empty()
	upgrade_button.disabled = not inventory.can_upgrade()
	%Cost.text = "%d more slots for:  %s" % [Inventory.SLOTS[inventory.level + 1] - inventory.slots.size(), inventory.describe(cost)] if cost else ""


func _lock(index: int) -> Lock:
	return grid.get_child(index - HOTBAR).get_node("Lock")


func _add_slot(boxes: Container, index: int) -> void:
	var box := _new_slot()
	box.gui_input.connect(_on_slot_input.bind(boxes, index))
	box.set_drag_forwarding(_drag_from.bind(boxes, index), _can_drop.bind(boxes, index), _drop_on.bind(boxes, index))
	boxes.add_child(box)


func _shown_in(boxes: Container) -> Inventory:
	return crate if boxes == crate_grid else inventory


func _fill(box: Control, from: Inventory, index: int) -> void:
	var locked := index >= from.slots.size()
	var slot = null if locked else from.slots[index]
	box.tooltip_text = slot[0].capitalize() if slot else "Locked" if locked else ""
	box.get_node("Icon").texture = Inventory.ITEMS[slot[0]] if slot else null
	box.get_node("Count").text = str(slot[1]) if slot and slot[1] > 1 else ""
	var is_selected := index == selected and from == inventory
	box.get_node("Selected").visible = is_selected
	box.z_index = int(is_selected)  # over the slots next to it


func _drag_from(_at: Vector2, boxes: Container, index: int) -> Variant:
	var from := _shown_in(boxes)
	if index >= from.slots.size() or from.slots[index] == null:
		return null
	var preview := TextureRect.new()
	preview.texture = Inventory.ITEMS[from.slots[index][0]]
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.size = SLOT_SIZE * 0.7
	screen.set_drag_preview(preview)
	return [from, index]


func _can_drop(_at: Vector2, data: Variant, boxes: Container, index: int) -> bool:
	return index < _shown_in(boxes).slots.size() and data is Array and data.size() == 2 and data[0] in [inventory, crate]


func _drop_on(_at: Vector2, data: Variant, boxes: Container, index: int) -> void:
	data[0].move(data[1], index, _shown_in(boxes))


func _new_slot() -> Control:
	var box := Panel.new()
	box.custom_minimum_size = SLOT_SIZE
	box.add_theme_stylebox_override("panel", slot_style)
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
	var mark := Panel.new()
	mark.name = "Selected"
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.add_theme_stylebox_override("panel", selected_style)
	mark.material = selected_shine
	mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, -SELECTED_GROW)
	box.add_child(mark)  # a whole slot, so it goes behind the item
	box.add_child(icon)
	var label := Label.new()
	label.name = "Count"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	label.add_theme_constant_override("outline_size", 12)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	box.add_child(label)
	return box


func _on_slot_input(event: InputEvent, boxes: Container, index: int) -> void:
	if event is not InputEventMouseButton or not event.pressed or index >= _shown_in(boxes).slots.size():
		return
	if event.button_index == MOUSE_BUTTON_LEFT and boxes == hotbar:
		_select(index)
	elif event.button_index == MOUSE_BUTTON_RIGHT:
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
	var before := inventory.slots.size()
	inventory.upgrade()
	for i in range(before, inventory.slots.size()):
		_lock(i).open((i - before) * LOCK_DELAY)
