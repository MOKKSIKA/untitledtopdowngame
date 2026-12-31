# Run: godot --headless --path . --script res://tests/build_test.gd
# Uses its own folder, so it never touches real worlds.
extends SceneTree

const Worlds := preload("res://menu/worlds.gd")
const Inventory := preload("res://inventory/inventory.gd")
const SHEET := "primitive blueprint sheet"

var folder := "user://test_build_worlds" + str(OS.get_process_id())
var failed := 0
var main: Node2D


func _initialize() -> void:
	var bag := Inventory.new()
	bag.add("flax", 60)
	bag.add("stone")
	_check("rope from 3 flax and 1 stone", bag.craft("rope") and bag.count("flax") == 57 and bag.count("stone") == 0)
	for i in 6:
		bag.craft("flax cloth")
	_check("flax cloth from 6 flax", bag.count("flax cloth") == 6 and bag.count("flax") == 21)
	_check("blueprint sheet from 2 flax cloth, and they stack", bag.craft(SHEET) and bag.craft(SHEET) and bag.count("flax cloth") == 2 and bag.slots.has([SHEET, 2]))
	var grouped := []
	for group in Inventory.RECIPE_GROUPS.values():
		grouped.append_array(group)
	grouped.sort()
	var recipes := Inventory.RECIPES.keys()
	recipes.sort()
	_check("every recipe is in exactly one group", grouped == recipes)

	DirAccess.make_dir_recursive_absolute(folder)
	Worlds.current = folder + "/a.json"
	FileAccess.open(Worlds.current, FileAccess.WRITE).store_string('{"name":"A","seed":1}')
	await _play()
	main.crafting_screen.open(main.player.position, "crafting table")
	main.crafting_screen.tabs.get_node("Tools").pressed.emit()
	var shown_rows: Array = main.crafting_screen.list.get_children().filter(func(row): return row.visible).map(func(row): return str(row.name))
	_check("a tab shows only its own recipes", shown_rows == Inventory.RECIPE_GROUPS.Tools.filter(func(item): return item not in Inventory.ANVIL_RECIPES))
	main.crafting_screen.hide()

	# Clear ground around the player.
	var here := Vector2i((main.player.position / 16).floor())
	for y in range(-12, 13):
		for x in range(-14, 15):
			var spot := here + Vector2i(x, y)
			var chunk := Vector2i((Vector2(spot) / 32).floor())
			main.terrain.shown[chunk].get_node("Objects").erase_cell(spot - chunk * 32)
	var place := here + Vector2i(0, -2)
	_check("not on top of the player", not main.terrain.can_build(0, here))
	_check("fits on free ground", main.terrain.can_build(0, place))
	main.inventory.add("blueprint")
	main.builder.chosen["blueprint"] = "small stone house"
	await _aim(place)
	_check("the building is shown at the mouse", main.builder.visible and main.builder.fits and main.builder.tile == place)
	var camera: Camera2D = main.player.get_node("Camera2D")
	camera.position.y -= 70  # brings free ground within reach behind the hotbar
	await _frames(30)
	for slot in [4, 0]:  # the sheet is in slot 0
		await _click_slot(slot)
		_check("clicking slot %d of the hotbar selects it" % (slot + 1), main.inventory_screen.selected == slot)
	_check("without building behind it", main.builder.fits and main.terrain.buildings.is_empty())
	camera.position.y += 70
	await _aim(place)
	Input.action_press("hit")
	await _frames(3)
	Input.action_release("hit")
	_check("without materials it is only a plan", main.terrain.buildings.is_empty() and main.plans.get_child_count() == 1 and main.terrain.can_build(0, place))
	await _play()
	main.player.position = Vector2(here) * 16 + Vector2(8, 8)
	for y in range(-12, 13):
		for x in range(-14, 15):
			var spot := here + Vector2i(x, y)
			var chunk := Vector2i((Vector2(spot) / 32).floor())
			main.terrain.shown[chunk].get_node("Objects").erase_cell(spot - chunk * 32)
	_check("still planned after leaving the world", main.plans.get_child_count() == 1 and main.plans.get_child(0).what == "small stone house")
	await _aim(place)
	_check("it can be pointed at", main.plans.pointed != null)
	await _press(MOUSE_BUTTON_RIGHT)
	_check("a right click does not build it without materials", main.terrain.buildings.is_empty() and main.plans.get_child_count() == 1)
	main.inventory_screen._select(1)
	await _frames(2)
	await _press(MOUSE_BUTTON_LEFT)
	_check("a click takes it away", main.plans.get_child_count() == 0)

	# The primitive blueprint is used up by a plan.
	main.inventory.slots[1] = [SHEET, 1]
	main.builder.chosen[SHEET] = "crafting table"
	await _aim(place)
	await _press(MOUSE_BUTTON_LEFT)
	_check("a plan takes the primitive blueprint and stays", main.plans.get_child_count() == 1 and main.inventory.count(SHEET) == 0)
	await _press(MOUSE_BUTTON_LEFT)
	_check("removing it gives that back", main.plans.get_child_count() == 0 and main.inventory.count(SHEET) == 1)
	await _press(MOUSE_BUTTON_LEFT)
	main.inventory.add("wood", 10)
	await _frames(2)
	await _press(MOUSE_BUTTON_RIGHT)
	_check("with materials a right click builds it", main.plans.get_child_count() == 0 and main.crates.get_child_count() == 1 and main.inventory.slots.count(null) == 7)
	main.crates.remove(main.crates.get_child(0))
	main.inventory_screen._select(0)
	main.builder.chosen["blueprint"] = "small stone house"
	await _aim(place)
	await _press(MOUSE_BUTTON_LEFT)
	main.inventory.add("wood", 25)
	main.inventory.add("stone", 20)
	await _frames(2)
	Input.action_press("hit")
	await _frames(3)
	_check("a click builds it from materials, the blueprint stays", main.terrain.buildings.size() == 1 and main.inventory.count("blueprint") == 1 and main.inventory.count("wood") == 5 and main.inventory.count("stone") == 0 and main.plans.get_child_count() == 0)
	_check("nothing fits on top of it", not main.terrain.can_build(0, place + Vector2i(3, 0)) and main.terrain.can_build(0, place + Vector2i(5, 0)))
	await _frames(3)
	Input.action_release("hit")
	_check("holding does not build another", main.terrain.buildings.size() == 1)
	await _aim(place + Vector2i(40, 0))
	_check("too far away does not fit", not main.builder.fits)

	# The walls stop her.
	main.player.position = Vector2(place) * 16 + Vector2(-8, 30)
	Input.action_press("move_up")
	for i in 60:
		await physics_frame
	Input.action_release("move_up")
	_check("walls are solid", main.player.position.y > place.y * 16 + 8 and main.player.position.y < place.y * 16 + 20)

	await _play()
	_check("still there after leaving the world", main.terrain.buildings.values() == [0] and not main.terrain.can_build(0, place))
	main.player.position = Vector2(place) * 16 + Vector2(8, 34)
	for item in ["wood", "stone shovel"]:
		main.inventory.slots[7] = [item, 1]
		main.inventory_screen._select(7)
		await _aim(place + Vector2i(0, -1))
		Input.action_press("hit")
		await create_timer(0.8).timeout
		Input.action_release("hit")
		_check("houses cannot be broken with %s" % item, main.breaker.target.get("type", "door") == "door" and main.terrain.buildings.size() == 1 and main.terrain.damaged.is_empty() and main.terrain.dug.is_empty())

	# Items where a house is built come out in front of it.
	var second := place
	for i in 400:
		second = place + Vector2i(i % 20 - 10, i / 20 - 10)
		main.player.position = Vector2(second) * 16 + Vector2(8, 60)
		if main.terrain.can_build(0, second):
			break
	_check("found room for a second house", main.terrain.can_build(0, second))
	main.drops._add("flint", 1, Vector2(second) * 16, Vector2(second) * 16)
	await create_timer(1.0).timeout
	main.inventory_screen._select(main.inventory.slots.find(["blueprint", 1]))
	main.builder.chosen["blueprint"] = "small stone house"
	main.inventory.add("wood", 20)
	main.inventory.add("stone", 20)
	await _aim(second)
	Input.action_press("hit")
	await _frames(3)
	Input.action_release("hit")
	_check("items do not get stuck under a house", main.terrain.buildings.size() == 2 and main.drops.list[0].place.y > (second.y + 1) * 16)

	var water := Vector2i(100, 100)
	while main.terrain.generator.get_tile(water.x, water.y).x > 2:
		water.x += 1
	main.player.position = Vector2(water) * 16 + Vector2(0, 80)
	main.terrain.load_now()
	_check("not on water", main.terrain.shown.has(water / 32) and not main.terrain.can_build(0, water))

	# A house in an older world, where the generator now puts something.
	var taken := Vector2i(200, 200)
	while main.terrain.object_at(taken).x < 0:
		taken.x += 1
	main.terrain.buildings[taken + Vector2i(1, 1)] = 0
	main.player.position = Vector2(taken) * 16 + Vector2(0, 80)
	await _play()
	_check("nothing grows through a house", main.terrain.shown[taken / 32].get_node("Objects").get_cell_source_id(taken % 32) == -1 and main.terrain.buildings.size() == 3)
	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	DirAccess.remove_absolute(Worlds.current)
	DirAccess.remove_absolute(folder)
	print("failed: ", failed)
	quit(failed)


func _play() -> void:
	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	change_scene_to_file("res://main.tscn")
	await _frames(4)
	main = current_scene


func _press(button: MouseButton) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.position = root.get_final_transform() * main.breaker.aim
		Input.parse_input_event(event)
		await create_timer(0.05).timeout
	await _frames(2)


func _click_slot(slot: int) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = root.get_final_transform() * main.inventory_screen.hotbar.get_child(slot).get_global_rect().get_center()
		Input.parse_input_event(event)
		await _frames(3)


func _aim(tile: Vector2i) -> void:
	await _frames(20)
	main.breaker.aim = main.get_canvas_transform() * ((Vector2(tile) + Vector2(0.5, 0.5)) * 16)
	await _frames(2)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(what: String, ok: bool) -> void:
	failed += int(not ok)
	print("ok   " if ok else "FAIL ", what)
