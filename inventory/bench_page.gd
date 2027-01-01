extends PanelContainer
## The open campfire, crucible, mold or kiln: what lies in it, how far it is, and a button to start it.
## It takes the place of a crate in the inventory screen, see inventory_screen.gd.

const EMPTY := Color(1, 1, 1, 0.3)  # picture of what belongs in an empty slot
const BAR := Vector2(230, 24)

var bench: Node2D

@onready var slots: HBoxContainer = %BenchSlots
@onready var bars: VBoxContainer = %Bars
@onready var status: Label = %Status
@onready var start: Button = %Start
@onready var screen: CanvasLayer = owner


func _ready() -> void:
	set_drag_forwarding(Callable(), _can_drop, _drop)
	start.pressed.connect(func(): bench.start())


func open(value: Node2D) -> void:
	bench = value
	for box in [slots, bars]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	for i in bench.PARTS[bench.item].size():
		var slot: Control = screen._new_slot()
		slot.get_node("Selected").hide()
		slot.gui_input.connect(_on_slot_input.bind(i))
		slot.set_drag_forwarding(_drag.bind(i), _can_drop, _drop)
		slots.add_child(slot)
	for title in bench.progress():
		var line := HBoxContainer.new()
		line.name = title
		var label := Label.new()
		label.text = title
		label.custom_minimum_size.x = 110
		label.add_theme_font_size_override("font_size", 15)
		label.add_theme_color_override("font_color", status.get_theme_color("font_color"))
		line.add_child(label)
		var bar: ProgressBar = screen.new_bar(BAR)
		bar.name = "Bar"
		line.add_child(bar)
		bars.add_child(line)
	_refresh()


func _process(_delta: float) -> void:
	if bench and is_visible_in_tree():
		_refresh()


func _refresh() -> void:
	for i in slots.get_child_count():
		var index: int = bench.slot_of(i)
		var slot = bench.inventory.slots[index] if index >= 0 else null
		var box := slots.get_child(i)
		var item: String = slot[0] if slot else bench.PARTS[bench.item][i][0]
		box.tooltip_text = item.capitalize()
		box.get_node("Icon").texture = screen.Inventory.ITEMS[item]
		box.get_node("Icon").modulate = Color.WHITE if slot else EMPTY
		box.get_node("Count").text = str(slot[1]) if slot and slot[1] > 1 else ""
	var progress: Dictionary = bench.progress()
	for title in progress:
		bars.get_node(title + "/Bar").value = progress[title]
	status.text = bench.status()
	var needs: Array = bench.start_needs()
	start.visible = bench.item != "mold"
	start.text = {"campfire": "Light", "kiln": "Fire"}.get(bench.item, "Fire" if bench.inventory.count(bench.UNFIRED_BRICK) else "Melt")
	start.disabled = needs.is_empty() or not screen.inventory.has(needs[0])


func _on_slot_input(event: InputEvent, part: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		var index: int = bench.slot_of(part)
		if index >= 0:
			bench.take(index, bench.inventory.slots[index][1] if event.shift_pressed else 1)


func _drag(_at: Vector2, part: int) -> Variant:
	var index: int = bench.slot_of(part)
	return screen.drag(bench.inventory, index) if index >= 0 and bench.can_take(bench.inventory.slots[index][0]) else null


func _can_drop(_at: Vector2, data: Variant) -> bool:
	return data is Array and data.size() == 2 and data[0] == screen.inventory and data[0].slots[data[1]] != null and bench.room_for(data[0].slots[data[1]][0]) > 0


func _drop(_at: Vector2, data: Variant) -> void:
	bench.put(data[1], data[0].slots[data[1]][1])
