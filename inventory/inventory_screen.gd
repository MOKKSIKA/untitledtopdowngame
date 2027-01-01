extends CanvasLayer
## Shows the inventory (E), the hotbar, what is in the container at the mouse, and short messages. The first slots of the inventory are the hotbar, the grid has the rest.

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
const BARS := preload("res://assets/sprites/ui/bars.png")  # one below the other, full on the left and empty on the right
const BAR := Vector2i(16, 16)  # each one there: a cap, a middle to stretch and a cap, with an empty row between them
const BAR_CAP := 6
const BAR_MIDDLE := 7  # row
const BAR_EDGE := 3  # frame around the color
const BAR_LENGTH := 70  # pixels of the picture
const TO_YELLOW := 0.05  # from the hue of the hunger bar
const LOCK_DELAY := 0.07  # seconds from one lock to the next, when several open
# Pixels in Bag, the crate goes over the grid.
const GRID_PLACE := Vector2(388, 184)
const GRID_PLACE_CRATE := Vector2(194, 244)
const HELP_GAP := 12.0
const CONTENTS_TOP := 40.0  # pixels above its text, its upper edge is outside of the screen
const PLACES := [["worn"], ["lighter"], ["lantern"]]  # what is dragged out of the slots for those, see wear in inventory.gd

@export var slot_style: StyleBoxTexture
@export var selected_shine: ShaderMaterial
@export var bar_back: StyleBox  # of progress bars
@export var bar_fill: StyleBox

var inventory: Inventory
var crate: Inventory  # the one that is open, or null
var bench: Node2D  # the workbench it belongs to, or null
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
@onready var hunger_bar: TextureProgressBar = $Hunger  # mana and energy are only pictures so far, always full
@onready var health_bar: TextureProgressBar = $Health
@onready var saturation_bar: TextureProgressBar = $Saturation  # lies over the hunger
@onready var map_page: Control = %Map
@onready var bench_page: PanelContainer = %Bench
@onready var contents: PanelContainer = %Contents


func setup(value: Inventory) -> void:
	inventory = value
	inventory.changed.connect(_refresh)
	selected_style = _enlarged(SELECTED)
	var bars := [hunger_bar, health_bar, $Mana, $Energy]
	for i in bars.size():
		_draw_bar(bars[i], i)
	_draw_saturation_bar()
	for i in HOTBAR:
		_add_slot(hotbar, i)
	for i in range(HOTBAR, Inventory.SLOTS[-1]):
		_add_slot(grid, i)
		var lock := Lock.new()
		lock.name = "Lock"
		grid.get_child(-1).add_child(lock)
	var back := _enlarged(BACK)
	%Crate.add_theme_stylebox_override("panel", back)
	bench_page.add_theme_stylebox_override("panel", back)
	%Page.add_theme_stylebox_override("panel", back)
	var tab: StyleBoxTexture = back.duplicate()
	tab.content_margin_top = CONTENTS_TOP
	contents.add_theme_stylebox_override("panel", tab)
	for x in TABS:
		_add_tab(x)
	%Tabs.get_child(0).button_pressed = true
	%Backpack.set_drag_forwarding(Callable(), _can_wear, _wear)
	%Shirt.set_drag_forwarding(_drag_worn.bind("worn"), _can_dress.bind("worn"), _dress.bind("worn"))
	%Lighter.set_drag_forwarding(_drag_worn.bind("lighter"), _can_dress.bind("lighter"), _dress.bind("lighter"))
	%Lantern.set_drag_forwarding(_drag_worn.bind("lantern"), _can_dress.bind("lantern"), _dress.bind("lantern"))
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


func _draw_bar(bar: TextureProgressBar, row: int) -> void:
	var color := Rect2i(BAR_EDGE, BAR_EDGE, BAR.x - 2 * BAR_EDGE, BAR_LENGTH - 2 * BAR_EDGE)
	bar.texture_under = ImageTexture.create_from_image(_long_bar(Vector2i(BAR.x, row * BAR.y)))
	bar.texture_progress = ImageTexture.create_from_image(_long_bar(Vector2i(0, row * BAR.y)).get_region(color))
	bar.texture_progress_offset = color.position


# The color of the hunger bar again, but yellow.
func _draw_saturation_bar() -> void:
	var color := hunger_bar.texture_progress.get_image()
	for y in color.get_height():
		for x in color.get_width():
			var pixel := color.get_pixel(x, y)
			color.set_pixel(x, y, Color.from_hsv(pixel.h + TO_YELLOW, pixel.s * 0.8, minf(pixel.v * 1.1, 1.0), pixel.a))
	saturation_bar.texture_progress = ImageTexture.create_from_image(color)
	saturation_bar.texture_progress_offset = hunger_bar.texture_progress_offset


func _long_bar(corner: Vector2i) -> Image:
	var picture := BARS.get_image()
	var long := Image.create(BAR.x, BAR_LENGTH, false, picture.get_format())
	for y in BAR_LENGTH:
		var from := y if y < BAR_CAP else BAR_MIDDLE if y < BAR_LENGTH - BAR_CAP else y - BAR_LENGTH + BAR.y
		long.blit_rect(picture, Rect2i(corner + Vector2i(0, from), Vector2i(BAR.x, 1)), Vector2i(0, y))
	return long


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


func open_crate(value: Inventory, of: Node2D = null) -> void:
	crate = value
	bench = of
	if bench:
		bench_page.open(bench)
	crate.changed.connect(_refresh)
	screen.show()
	_refresh()


func close() -> void:
	if crate:
		crate.changed.disconnect(_refresh)
		crate = null
		bench = null
	screen.hide()
	%Tabs.get_child(0).button_pressed = true
	_refresh()


## Shows what is in a container at the top of the screen, or nothing for null and for what holds nothing.
func show_contents(of: Node2D) -> void:
	contents.visible = of != null and of.is_container()
	if not contents.visible:
		return
	var items: GridContainer = contents.get_node("Lines/Items")
	while items.get_child_count() < of.inventory.slots.size():
		var box := _new_slot()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		items.add_child(box)
	for i in items.get_child_count():
		_fill(items.get_child(i), of.inventory, i)
		items.get_child(i).visible = of.inventory.slots[i] != null
	items.visible = of.inventory.slots.any(func(slot): return slot != null)
	contents.get_node("Lines/Title").text = of.item.capitalize() + ("" if items.visible else ":  " + of.amount())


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
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_L:
		var problem := inventory.switch_lantern()
		if problem:
			say(problem)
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
	if crate and not bench:
		while crate_grid.get_child_count() < crate.slots.size():
			_add_slot(crate_grid, crate_grid.get_child_count())
		for i in crate.slots.size():
			_fill(crate_grid.get_child(i), crate, i)

	var page := not crate and tabs.get_pressed_button() != %Tabs.get_child(0)
	%Page.visible = page
	map_page.visible = tabs.get_pressed_button() == %Tabs.get_child(1)
	%Crate.visible = crate != null and not bench
	bench_page.visible = bench != null
	%Tabs.visible = not crate
	%Character.visible = not crate and not page
	%Grid.visible = not page
	%Grid.position = GRID_PLACE_CRATE if crate else GRID_PLACE
	%Help.visible = not page
	%Help.text = "Drag to move things. Right-click moves one, Shift + right-click the whole stack." if crate else help
	%Help.position.y = %Grid.position.y + %Grid.size.y + HELP_GAP

	var cost := inventory.upgrade_cost()
	%Upgrades.visible = not crate and not page and not cost.is_empty()
	%Backpack.texture = Inventory.ITEMS["sack"] if inventory.level else null
	%Shirt.texture = Inventory.ITEMS[inventory.worn] if inventory.worn else null
	%Shirt.tooltip_text = inventory.worn.capitalize() if inventory.worn else "Clothes"
	%Lighter.texture = Inventory.ITEMS[inventory.lighter] if inventory.lighter else null
	%Lighter.tooltip_text = inventory.lighter.capitalize() if inventory.lighter else "Lighter"
	%Lantern.texture = inventory.lantern_picture()
	%OnHip.texture = inventory.lantern_picture()
	%Lantern.tooltip_text = inventory.lantern.capitalize() + ", L to light it or put it out" if inventory.lantern else "Lantern"
	%Worn.visible = inventory.worn != ""
	if inventory.worn:
		%Worn.texture.atlas = Inventory.CLOTHES[inventory.worn]
	upgrade_button.visible = inventory.level > 0  # before that it takes a sack
	upgrade_button.disabled = not inventory.can_upgrade()
	if inventory.level == 0:
		%Cost.text = "Put a sack in the backpack slot for more room"
	else:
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
	return drag(from, index)


## Shows the stack at the mouse, and returns it as what is being dragged.
func drag(from: Inventory, index: int) -> Array:
	_show_dragged(from.slots[index][0])
	return [from, index]


func _show_dragged(item: String) -> void:
	var preview := TextureRect.new()
	preview.texture = Inventory.ITEMS[item]
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.size = SLOT_SIZE * 0.7
	screen.set_drag_preview(preview)


func _can_drop(_at: Vector2, data: Variant, boxes: Container, index: int) -> bool:
	if data in PLACES:
		return _shown_in(boxes) == inventory and index < inventory.slots.size() and inventory.can_wear(index, data[0])
	return index < _shown_in(boxes).slots.size() and data is Array and data.size() == 2 and data[0] in [inventory, crate]


func _drop_on(_at: Vector2, data: Variant, boxes: Container, index: int) -> void:
	if data in PLACES:
		inventory.wear(index, data[0])
		return
	if bench and data[0] == crate:
		bench.take(data[1], data[0].slots[data[1]][1])  # changing places would put anything into it
		return
	data[0].move(data[1], index, _shown_in(boxes))


func _can_wear(_at: Vector2, data: Variant) -> bool:
	return inventory.level == 0 and data is Array and data.size() == 2 and data[0] == inventory and inventory.slots[data[1]] != null and inventory.slots[data[1]][0] == "sack"


# It stays there, what is in the new slots would have nowhere to go.
func _wear(_at: Vector2, _data: Variant) -> void:
	_on_upgrade()


func _drag_worn(_at: Vector2, place: String) -> Variant:
	if not inventory.get(place):
		return null
	_show_dragged(inventory.get(place))
	return [place]


func _can_dress(_at: Vector2, data: Variant, place: String) -> bool:
	return data is Array and data.size() == 2 and data[0] == inventory and inventory.slots[data[1]] != null and inventory.can_wear(data[1], place)


func _dress(_at: Vector2, data: Variant, place: String) -> void:
	inventory.wear(data[1], place)


## A progress bar from 0 to 1.
func new_bar(least: Vector2) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.add_theme_stylebox_override("background", bar_back)
	bar.add_theme_stylebox_override("fill", bar_fill)
	bar.max_value = 1.0
	bar.step = 0.0
	bar.show_percentage = false
	bar.custom_minimum_size = least
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bar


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
		if slot and bench:
			bench.put(index, slot[1] if event.shift_pressed else 1)
		elif slot and crate:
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
