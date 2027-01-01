extends CanvasLayer
## Lists what can be made at a crafting stump, more at a crafting table, of metal at an anvil, cloth and clothes at a loom, flour at a mill, or jugs at a pottery table.
## Making something takes a while and is paid when it is ordered. It goes on while she is away, and then lies next to the workbench.

const Inventory := preload("res://inventory/inventory.gd")
const REACH := 60.0  # pixels, closes when the player walks further away. Closer than this, what is made goes into her bag
const TALLEST := 700.0  # the list scrolls when it is longer. Not a whole number of rows, so it shows that there are more

var place := Vector2.ZERO
var station := ""  # where she crafts: "stump", "crafting table", "stone anvil", "loom" or one of Inventory.ONLY_AT
var bench = null  # the workbench, or the tile of a stump
var jobs := {}  # such a bench -> [item, how many are left, clock time when the current one was begun]
var group: String = Inventory.RECIPE_GROUPS.keys()[0]

@onready var list: VBoxContainer = %List
@onready var tabs: HBoxContainer = %Tabs
@onready var main := get_parent()


func _ready() -> void:
	list.minimum_size_changed.connect(func(): %Scroll.custom_minimum_size.y = minf(list.get_combined_minimum_size().y, TALLEST))


func open(at: Vector2, where := "stump", key = null) -> void:
	place = at
	station = where
	bench = main.terrain.inside(Vector2i((at / main.terrain.TILE).floor())) if key == null else key
	%Title.text = "Crafting Stump" if station == "stump" else station.capitalize()
	show()
	_refresh()
	%Scroll.scroll_vertical = 0


func _process(_delta: float) -> void:
	for key in jobs.keys():
		_work(key)
	if not visible:
		return
	if main.player.position.distance_to(place) > REACH:
		hide()
		return
	if jobs.has(bench):
		var job: Array = jobs[bench]
		_bar(job[0]).value = (main.terrain.clock - job[2]) / Inventory.craft_time(job[0])


func _work(key: Variant) -> void:
	var job: Array = jobs[key]
	var time := Inventory.craft_time(job[0])
	while job[1] > 0 and main.terrain.clock - job[2] >= time:
		job[1] -= 1
		job[2] += time
		if job[1] == 0:
			jobs.erase(key)
		_deliver(key, job[0], job[1] == 0)
		_refresh()


# To her if she is there and has room for it, otherwise onto the ground.
func _deliver(key: Variant, item: String, is_last: bool) -> void:
	var foot: Vector2 = (Vector2(key) + Vector2(0.5, 1)) * main.terrain.TILE if key is Vector2i else key.position
	var home: Vector2i = main.room.OUTSIDE if key is Vector2i else key.home
	var size := float(main.terrain.Generator.SIZE * main.terrain.TILE)
	foot -= ((foot - main.player.position) / size).round() * size  # the world repeats
	if home == main.room.home and foot.distance_to(main.player.position) < REACH and main.inventory.add(item):
		main.inventory_screen.say("+1 " + item)
		return
	main.drops._add(item, 1, foot, foot + Vector2(randf_range(-10, 10), 2), false, home)
	if is_last:
		main.inventory_screen.say("The %s is ready, next to the %s" % [item, _station(key)])


## Something broke: gives back what was paid for what is not made yet.
func cancel(key: Variant, at: Vector2) -> void:
	if not jobs.has(key):
		return
	var job: Array = jobs[key]
	jobs.erase(key)
	var cost: Dictionary = Inventory.RECIPES[job[0]]
	for part in cost:
		var amount: int = cost[part] * job[1]
		while amount > 0:
			var stack := mini(amount, Inventory.stack_size(part))
			main.drops.spill([[part, stack]], at)
			amount -= stack


func _station(key: Variant) -> String:
	return "stump" if key is Vector2i else key.item


## Those at stumps, crates.gd keeps those of the workbenches.
func to_data() -> Array:
	return jobs.keys().filter(func(key): return key is Vector2i).map(func(key): return [key.x + key.y * main.terrain.Generator.SIZE, jobs[key]])


func load_data(data: Variant) -> void:
	if data is not Array:
		return
	for entry in data:
		if entry is Array and entry.size() == 2 and entry[0] is float and main.terrain.stumps.get(main._tile(entry[0])) == main.terrain.CRAFTING:
			load_job(main._tile(entry[0]), entry[1])


func load_job(key: Variant, job: Variant) -> void:
	if job is Array and job.size() == 3:
		job[0] = Inventory.RENAMED.get(job[0], job[0])
	if job is Array and job.size() == 3 and job[0] is String and Inventory.RECIPES.has(job[0]) and job[1] is float and job[1] >= 1 and job[2] is float:
		jobs[key] = [job[0], int(job[1]), minf(job[2], main.terrain.clock)]


# _input, so that E and Esc close this before the inventory and the pause menu get them.
func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("inventory") or event.is_action_pressed("ui_cancel")):
		hide()
		get_viewport().set_input_as_handled()


# At the end of the list the wheel would change the slot of the hotbar.
func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	if not visible:
		return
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
			tab.add_theme_font_size_override("font_size", 20)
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
	var making: String = jobs[bench][0] if jobs.has(bench) else ""
	for item in Inventory.RECIPES:
		var row := list.get_node(item)
		row.visible = item in Inventory.RECIPE_GROUPS[group] and _is_made_here(item)
		var cost: Dictionary = Inventory.RECIPES[item]
		row.get_node("Middle/Cost").text = main.inventory.describe(cost)
		var tool: String = Inventory.STUMP_TOOLS.get(item, "") if station == "stump" else ""
		if tool:
			row.get_node("Middle/Cost").text += ",  %s (you keep it)" % main.inventory.describe({tool: 1})
		var ordered: int = jobs[bench][1] if item == making else 0
		var make: Button = row.get_node("Make")
		make.text = "Craft (%d)" % ordered if ordered else "Craft"
		make.disabled = making not in ["", item] or not main.inventory.can_pay(cost) or (tool and main.inventory.count(tool) == 0)
		_bar(item).modulate.a = 1.0 if ordered else 0.0  # hidden ones keep their place


func _is_made_here(item: String) -> bool:
	if station == "stump":
		return item in Inventory.STUMP_RECIPES
	if station == "loom":
		return item in Inventory.LOOM_RECIPES
	if Inventory.ONLY_AT.has(station):
		return item in Inventory.ONLY_AT[station]
	return item not in Inventory.LOOM_ONLY and not Inventory.ONLY_AT.values().any(func(items): return item in items) and (item in Inventory.ANVIL_RECIPES) == (station == "stone anvil")


func _bar(item: String) -> ProgressBar:
	return list.get_node(item + "/Middle/Bar")


func _on_tab(title: String) -> void:
	group = title
	_refresh()
	%Scroll.scroll_vertical = 0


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
	var middle := VBoxContainer.new()
	middle.name = "Middle"
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.custom_minimum_size.x = 660
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL  # keeps the buttons in one column
	row.add_child(middle)
	var cost := Label.new()
	cost.name = "Cost"
	cost.add_theme_font_size_override("font_size", 15)
	cost.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	middle.add_child(cost)
	var bar: ProgressBar = main.inventory_screen.new_bar(Vector2(0, 20))
	bar.name = "Bar"
	middle.add_child(bar)
	var make := Button.new()
	make.name = "Make"
	make.text = "Craft"
	make.add_theme_font_size_override("font_size", 20)
	make.custom_minimum_size = Vector2(200, 80)
	make.pressed.connect(_on_make.bind(item))
	row.add_child(make)
	return row


# Again while she makes it: one more.
func _on_make(item: String) -> void:
	if not jobs.has(bench):
		jobs[bench] = [item, 0, main.terrain.clock]
		_bar(item).value = 0.0
	jobs[bench][1] += 1
	main.inventory.pay(Inventory.RECIPES[item])
	_refresh()
