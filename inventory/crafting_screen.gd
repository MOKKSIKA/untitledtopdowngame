extends CanvasLayer
## Lists what can be made at a crafting stump, more at a crafting table, or of metal at an anvil.

const Inventory := preload("res://inventory/inventory.gd")
const REACH := 60.0  # pixels, closes when the player walks further away

var place := Vector2.ZERO
var station := ""  # where she crafts: "stump", "crafting table" or "stone anvil"
var group: String = Inventory.RECIPE_GROUPS.keys()[0]

@onready var list: VBoxContainer = %List
@onready var tabs: HBoxContainer = %Tabs
@onready var main := get_parent()


func open(at: Vector2, where := "stump") -> void:
	place = at
	station = where
	show()
	_refresh()


func _process(_delta: float) -> void:
	if visible and main.player.position.distance_to(place) > REACH:
		hide()


# _input, so that E and Esc close this before the inventory and the pause menu get them.
func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("inventory") or event.is_action_pressed("ui_cancel")):
		hide()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	if list.get_child_count() == 0:
		main.inventory.changed.connect(_refresh)
		var together := ButtonGroup.new()
		for title in Inventory.RECIPE_GROUPS:
			var tab := Button.new()
			tab.name = title
			tab.text = title
			tab.toggle_mode = true
			tab.button_group = together
			tab.button_pressed = title == group
			tab.custom_minimum_size = Vector2(300, 80)
			tab.pressed.connect(_on_tab.bind(title))
			tabs.add_child(tab)
			for item in Inventory.RECIPE_GROUPS[title]:
				list.add_child(_new_row(item))
	for title in Inventory.RECIPE_GROUPS:
		tabs.get_node(title).visible = Inventory.RECIPE_GROUPS[title].any(_is_made_here)
	if not tabs.get_node(group).visible:
		group = Inventory.RECIPE_GROUPS.keys().filter(func(title): return tabs.get_node(title).visible)[0]
	tabs.get_node(group).button_pressed = true
	for item in Inventory.RECIPES:
		var row := list.get_node(item)
		row.visible = item in Inventory.RECIPE_GROUPS[group] and _is_made_here(item)
		var cost: Dictionary = Inventory.RECIPES[item]
		row.get_node("Cost").text = main.inventory.describe(cost)
		row.get_node("Make").disabled = not main.inventory.can_pay(cost)


func _is_made_here(item: String) -> bool:
	if station == "stump":
		return item in Inventory.STUMP_RECIPES
	return (item in Inventory.ANVIL_RECIPES) == (station == "stone anvil")


func _on_tab(title: String) -> void:
	group = title
	_refresh()


func _new_row(item: String) -> Control:
	var row := HBoxContainer.new()
	row.name = item
	row.add_theme_constant_override("separation", 24)
	var icon := TextureRect.new()
	icon.texture = Inventory.ITEMS[item]
	icon.custom_minimum_size = Vector2(80, 80)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)
	var title := Label.new()
	title.text = item.capitalize()
	title.custom_minimum_size.x = 460
	row.add_child(title)
	var cost := Label.new()
	cost.name = "Cost"
	cost.custom_minimum_size.x = 660
	cost.size_flags_horizontal = Control.SIZE_EXPAND_FILL  # keeps the buttons in one column
	row.add_child(cost)
	var make := Button.new()
	make.name = "Make"
	make.text = "Craft"
	make.custom_minimum_size = Vector2(200, 80)
	make.pressed.connect(_on_make.bind(item))
	row.add_child(make)
	return row


func _on_make(item: String) -> void:
	main.inventory_screen.say("+1 " + item if main.inventory.craft(item) else "No room for " + item)
