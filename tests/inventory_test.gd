# Run: godot --headless --path . --script res://tests/inventory_test.gd
# Uses its own folder, so it never touches real worlds.
extends SceneTree

const Worlds := preload("res://menu/worlds.gd")
const Inventory := preload("res://inventory/inventory.gd")

var folder := "user://test_inventory_worlds" + str(OS.get_process_id())
var file := folder + "/a.json"
var failed := 0


func _initialize() -> void:
	_test_rules()
	await _test_game()
	DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(folder)
	print("failed: ", failed)
	quit(failed)


func _test_rules() -> void:
	var bag := Inventory.new()
	for i in Inventory.STACK + 1:
		bag.add("flax")
	_check("a full stack starts a new one", bag.slots[0] == ["flax", 20] and bag.slots[1] == ["flax", 1])
	for item in ["rye", "flint", "stone", "quartz", "sulfur", "obsidian"]:
		bag.add(item)
	_check("full: no room for something new", not bag.add("blueberry") and bag.count("blueberry") == 0)
	_check("full: still room on a started stack", bag.add("flax") and bag.count("flax") == 22)

	bag.upgrade()
	_check("no upgrade without a sack", bag.level == 0)
	bag.slots[7] = ["sack", 1]
	bag.upgrade()
	_check("a sack is used up and adds slots", bag.level == 1 and bag.slots.size() == 16 and bag.count("sack") == 0 and bag.count("flax") == 22 and bag.count("rye") == 1)
	_check("too few flint: no upgrade", not bag.can_upgrade())
	bag.upgrade()
	_check("and nothing is taken", bag.level == 1 and bag.count("flax") == 22)
	for i in 40:
		bag.add("flax")
		bag.add("flint")
		bag.add("linen")
		bag.add("hide")
	bag.upgrade()
	bag.upgrade()
	_check("highest level", bag.level == 3 and bag.slots.size() == 32 and bag.upgrade_cost().is_empty() and not bag.can_upgrade())

	var old := Inventory.new()
	old.load_data({"level": 0.0, "slots": [["flax paper", 3.0], ["flax cloth", 2.0], ["nonsense", 1.0]]})
	_check("old worlds get linen for flax paper and flax cloth", old.slots.slice(0, 3) == [["linen", 3], ["linen", 2], null])

	var order := Inventory.new()
	order.add("flax", 25)
	order.add("rye")
	order.move(2, 5)
	order.move(0, 5)
	_check("moving to a free slot and changing places", order.slots[0] == ["rye", 1] and order.slots[5] == ["flax", 20] and order.slots[2] == null)
	order.move(5, 1)
	_check("moving onto the same item fills it up", order.slots[1] == ["flax", 20] and order.slots[5] == ["flax", 5])

	var maker := Inventory.new()
	maker.add("flint", 2)
	maker.add("wood")
	_check("missing flax: nothing made or taken", not maker.craft("flint knife") and maker.count("flint") == 2 and maker.count("wood") == 1)
	maker.add("flax")
	_check("crafting takes the ingredients and gives the tool", maker.craft("flint knife") and maker.slots.count(null) == 7 and maker.count("flint knife") == 1)
	maker.add("flint knife")
	_check("tools do not stack", maker.slots.count(null) == 6)
	maker.add("stone", 20)
	maker.add("wood", 20)
	maker.add("flax", 20)
	for i in 3:
		maker.add("stone hammer")
	var full := maker.slots.duplicate(true)
	_check("no room: nothing is taken", not maker.craft("stone hammer") and maker.slots == full)
	for item in Inventory.RECIPES:
		_check(item + " can be made from known items", Inventory.ITEMS.has(item) and Inventory.RECIPES[item].keys().all(func(part): return Inventory.ITEMS.has(part)))

	var dressed := Inventory.new()
	dressed.add("deer hoodie", 2)
	dressed.add("flax")
	dressed.wear(2)
	_check("flax can not be worn, and clothes do not stack", dressed.worn == "" and dressed.slots[2] == ["flax", 1])
	dressed.wear(0)
	_check("putting on takes it out of the bag", dressed.worn == "deer hoodie" and dressed.slots[0] == null and dressed.count("deer hoodie") == 1)
	dressed.wear(1)
	_check("putting on another one swaps them", dressed.worn == "deer hoodie" and dressed.slots[1] == ["deer hoodie", 1])
	var kept := Inventory.new()
	kept.load_data(JSON.parse_string(JSON.stringify(dressed.to_data())))
	_check("what she wears is saved", kept.worn == "deer hoodie")
	kept.load_data(JSON.parse_string('{"worn":"flax"}'))
	_check("but only clothes load", kept.worn == "")

	var copy := Inventory.new()
	copy.load_data(JSON.parse_string(JSON.stringify(bag.to_data())))
	_check("same after saving and loading", copy.level == 3 and copy.slots == bag.slots)
	var odd := Inventory.new()
	odd.load_data(JSON.parse_string('{"level":99,"slots":[["nonsense",3],["flax",-1],["flax",500],"x",[1,2],null]}'))
	_check("odd files are made safe", odd.level == 3 and odd.slots.size() == 32 and odd.slots[2] == ["flax", 20] and odd.count("flax") == 20)


func _test_game() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var out := FileAccess.open(file, FileAccess.WRITE)
	out.store_string('{"name":"A","seed":1}')
	out.close()
	await _play()
	var world: Node2D = current_scene.terrain
	var item := _find(world, true)
	world.remove(item)

	var screen: Control = current_scene.inventory_screen.screen
	await _press("inventory")
	var view: CanvasLayer = current_scene.inventory_screen
	_check("E opens the inventory, with the hotbar under it", screen.visible and view.hotbar.visible and view.grid.get_child_count() == 24)
	_check("slots that are not bought yet are locked", _locked(view) == 24)
	var backpack: TextureRect = view.get_node("%Backpack")
	_check("the backpack slot is empty and there is nothing to buy yet", backpack.texture == null and not view.upgrade_button.visible)
	current_scene.inventory.slots[0] = ["flint", 1]
	current_scene.inventory.slots[1] = ["sack", 1]
	view._refresh()
	await _drag(view.hotbar.get_child(0), backpack)
	_check("only a sack goes into it", current_scene.inventory.level == 0 and current_scene.inventory.slots[0] == ["flint", 1])
	await _drag(view.hotbar.get_child(1), backpack)
	_check("the sack stays in the slot, then the button sells more", backpack.texture == Inventory.ITEMS["sack"] and current_scene.inventory.count("sack") == 0 and view.upgrade_button.visible)
	_check("and gives 8 slots", current_scene.inventory.slots.size() == 16 and _locked(view) == 16)
	var opening := range(8, 32).filter(func(i): return view._lock(i).is_opening())
	_check("the locks of the new slots break open", opening == range(8, 16))
	view.close()
	await create_timer(2.8).timeout
	await _press("inventory")
	_check("and are gone afterwards, the others stay", range(8, 32).filter(func(i): return view._lock(i).visible) == range(16, 32))

	# With the mouse.
	var slots: Array = current_scene.inventory.slots
	slots.fill(null)
	slots[0] = ["deer hoodie", 1]
	slots[1] = ["flint", 1]
	view._refresh()
	var shirt: TextureRect = view.get_node("%Shirt")
	var clothes: Sprite2D = current_scene.player.clothes
	await _drag(view.hotbar.get_child(1), shirt)
	_check("flint does not go into the clothes slot", current_scene.inventory.worn == "" and slots[1] == ["flint", 1] and clothes.texture == null)
	await _drag(view.hotbar.get_child(0), shirt)
	_check("the hoodie is put on, and shows on her", slots[0] == null and shirt.texture != null and view.get_node("%Worn").visible and clothes.texture == Inventory.CLOTHES["deer hoodie"])
	# The lighter has one too.
	var kept: Array = slots.duplicate(true)
	var lighter: TextureRect = view.get_node("%Lighter")
	slots[0] = ["stone", 1]
	slots[2] = ["flint and pyrite", 1]
	await _drag(view.hotbar.get_child(0), lighter)
	await _drag(view.hotbar.get_child(2), shirt)
	_check("only a lighter fits in its slot, and not in the one for clothes", slots[0] == ["stone", 1] and slots[2] == ["flint and pyrite", 1] and lighter.texture == null)
	await _drag(view.hotbar.get_child(2), lighter)
	_check("there it takes no room", slots[2] == null and lighter.texture != null and current_scene.inventory.count("flint and pyrite") == 0 and current_scene.inventory.has("flint and pyrite"))
	var copy := Inventory.new()
	copy.load_data(JSON.parse_string(JSON.stringify(current_scene.inventory.to_data())))
	_check("it is saved", copy.lighter == "flint and pyrite" and copy.worn == "deer hoodie")
	copy.load_data({"lighter": "stone"})
	_check("but nothing else in a world file fits", copy.lighter == "")
	await _drag(lighter, view.hotbar.get_child(2))
	_check("and can be taken out", slots[2] == ["flint and pyrite", 1] and lighter.texture == null)
	for i in slots.size():
		slots[i] = kept[i]
	await _drag(shirt, view.hotbar.get_child(1))
	_check("it does not change places with flint", current_scene.inventory.worn == "deer hoodie" and slots[1] == ["flint", 1])
	await _drag(shirt, view.grid.get_child(20))
	_check("nor goes onto a locked slot", current_scene.inventory.worn == "deer hoodie")
	await _drag(shirt, view.grid.get_child(2))
	_check("it is taken off again", current_scene.inventory.worn == "" and slots[10] == ["deer hoodie", 1] and clothes.texture == null and not view.get_node("%Worn").visible)
	current_scene.inventory.wear(10)
	slots[0] = ["flint", 3]
	view._refresh()
	await _drag(view.hotbar.get_child(0), view.grid.get_child(2))
	_check("things can be dragged from the hotbar to the grid", slots[0] == null and slots[10] == ["flint", 3])
	await _drag(view.grid.get_child(2), view.grid.get_child(20))
	_check("not onto a locked slot", slots[10] == ["flint", 3])
	await _drag(view.grid.get_child(2), view.hotbar.get_child(5))
	_check("and back to the hotbar", slots[5] == ["flint", 3] and slots[10] == null)
	await _mouse(view.hotbar.get_child(5), MOUSE_BUTTON_LEFT, true)
	await _mouse(view.hotbar.get_child(5), MOUSE_BUTTON_LEFT, false)
	_check("a click on the hotbar selects", view.selected == 5)
	await _mouse(view.hotbar.get_child(5), MOUSE_BUTTON_RIGHT, true)
	await _mouse(view.hotbar.get_child(5), MOUSE_BUTTON_RIGHT, false)
	_check("a right click drops one", slots[5] == ["flint", 2] and current_scene.drops.list.size() == 1)
	current_scene.drops.remove(current_scene.drops.list[0])
	var first: Control = view.get_node("%Tabs").get_child(0)
	var tab: Control = view.get_node("%Tabs").get_child(1)
	_check("the first tab is the inventory", first.button_pressed and view.grid.is_visible_in_tree())
	await _mouse(tab, MOUSE_BUTTON_LEFT, true)
	await _mouse(tab, MOUSE_BUTTON_LEFT, false)
	_check("a tab shows its page", view.get_node("%Page").visible and not view.grid.is_visible_in_tree())
	await _mouse(first, MOUSE_BUTTON_LEFT, true)
	await _mouse(first, MOUSE_BUTTON_LEFT, false)
	_check("and the first one goes back", not view.get_node("%Page").visible and view.grid.is_visible_in_tree())
	tab.button_pressed = true
	view.close()
	await _press("inventory")
	_check("it opens on the inventory again", view.grid.is_visible_in_tree() and first.button_pressed and not tab.button_pressed)
	await _press("ui_cancel")
	_check("Esc closes it without pausing", not screen.visible and not paused)
	await _press("ui_cancel")
	_check("Esc then pauses", paused)
	await _press("inventory")
	_check("no inventory while paused", not screen.visible)
	paused = false

	current_scene.player.position += Vector2(3, 0)
	var spot: Vector2 = current_scene.player.position
	_check("autosave is running", not current_scene.autosave.is_stopped() and current_scene.autosave.wait_time == 30.0)
	current_scene.autosave.start(0.1)
	await create_timer(0.3).timeout
	current_scene.autosave.stop()
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	_check("autosave keeps position, items and broken things", is_equal_approx(saved.position[0], spot.x) and saved.inventory.level == 1.0 and saved.picked.size() == 1)
	_check("and leaves no temporary file", not FileAccess.file_exists(file + ".tmp"))

	var trees: Array = _trees(world)
	world.remove(trees[0])
	world.remove(trees[1])
	world.make_crafting({type = "stump", chunk = trees[1].chunk, cell = trees[1].cell})

	await _play()
	world = current_scene.terrain
	_check("stumps and crafting stumps are kept", _type(world, trees[0]) == "stump" and _type(world, trees[1]) == "crafting stump" and world.stumps.size() == 2)
	for tree in trees:  # the rest is about plants and stones
		world.picked.erase(world.tile_of(tree))
		world.stumps.erase(world.tile_of(tree))
	_check("she still wears the hoodie", current_scene.player.clothes.texture == Inventory.CLOTHES["deer hoodie"])
	_check("kept after leaving the world", current_scene.inventory.level == 1 and current_scene.inventory.slots.size() == 16)
	_check("what was broken stays gone", world.shown[item.chunk].get_node("Objects").get_cell_source_id(item.cell) == -1 and world.picked.size() == 1)

	# Plants grow back, stones do not.
	var tile: Vector2i = world.picked.keys()[0]
	_check("the time left is kept too", world.picked[tile] > 590.0 and world.picked[tile] < 610.0)
	world.clock = world.picked[tile] - 2.0
	await create_timer(1.2).timeout
	_check("a plant is not back too early", _source(world, item) == -1)
	await create_timer(2.0).timeout
	_check("a plant grows back", _source(world, item) == world.object_at(tile).x and world.picked.is_empty())
	var stones := _find(world, false)
	world.remove(stones)
	world.clock += 1e6
	await create_timer(1.2).timeout
	_check("a stone stays gone", _source(world, stones) == -1 and world.picked.size() == 1)
	await _play()
	world = current_scene.terrain
	_check("also after leaving", world.picked.values() == [INF])

	# A world saved by the first version of picking up: only tile numbers.
	var number := tile.x + tile.y * 2048
	await _leave()
	out = FileAccess.open(file, FileAccess.WRITE)
	out.store_string('{"name":"A","seed":1,"picked":[%d,"x",[1],[5,-1]]}' % number)
	out.close()
	await _play()
	world = current_scene.terrain
	_check("older and odd saves load", world.picked.size() == 2 and world.picked[tile] == 0.0 and world.picked[Vector2i(5, 0)] == INF)
	await _leave()


func _locked(view: CanvasLayer) -> int:
	return view.grid.get_children().filter(func(box): return box.tooltip_text == "Locked").size()


func _drag(from: Control, to: Control) -> void:
	await _mouse(from, MOUSE_BUTTON_LEFT, true)
	await _mouse(to, MOUSE_BUTTON_NONE, true)
	await _mouse(to, MOUSE_BUTTON_LEFT, false)


# Moves the mouse to the middle of something, and presses or lets go of a button there.
func _mouse(over: Control, button: MouseButton, pressed: bool) -> void:
	var move := InputEventMouseMotion.new()
	move.position = root.get_final_transform() * over.get_global_rect().get_center()
	move.relative = Vector2(50, 50)
	move.button_mask = MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_NONE or not pressed else 0
	Input.parse_input_event(move)
	await _frames(2)
	if button != MOUSE_BUTTON_NONE:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.position = move.position
		Input.parse_input_event(event)
		await _frames(2)


# A plant or stone away from the player.
func _find(world: Node2D, plant: bool) -> Dictionary:
	for chunk in world.shown:
		var objects = world.shown[chunk].get_node_or_null("Objects")
		if objects:
			for cell in objects.get_used_cells():
				var far: bool = world.target.position.distance_to(world.shown[chunk].position + objects.roots(cell)) > 50.0
				if far and objects.get_cell_source_id(cell) in range(6, 21) and (objects.get_cell_source_id(cell) <= 9) == plant:
					return {type = objects.type_of(cell), chunk = chunk, cell = cell}
	return {}


func _trees(world: Node2D) -> Array:
	var found := []
	for chunk in world.shown:
		var objects = world.shown[chunk].get_node_or_null("Objects")
		if objects:
			for cell in objects.get_used_cells():
				if objects.get_cell_source_id(cell) <= 5 and found.size() < 2:
					found.append({type = objects.type_of(cell), chunk = chunk, cell = cell})
	return found


func _type(world: Node2D, item: Dictionary) -> String:
	return world.shown[item.chunk].get_node("Objects").type_of(item.cell)


func _source(world: Node2D, item: Dictionary) -> int:
	return world.shown[item.chunk].get_node("Objects").get_cell_source_id(item.cell)


func _leave() -> void:
	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)


func _play() -> void:
	Worlds.current = file
	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	change_scene_to_file("res://main.tscn")
	await _frames(4)


func _press(action: String) -> void:
	for down in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)
		await _frames(2)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(what: String, ok: bool) -> void:
	failed += int(not ok)
	print("ok   " if ok else "FAIL ", what)
