# Run: godot --headless --path . --script res://tests/hunger_test.gd
# Uses its own folder, so it never touches real worlds.
extends SceneTree

const Worlds := preload("res://menu/worlds.gd")

var folder := "user://test_hunger_worlds" + str(OS.get_process_id())
var failed := 0
var main: Node2D


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	Worlds.current = folder + "/a.json"
	_write('{"name":"A","seed":1}')
	await _play()
	var start: Vector2 = main.player.position
	var bar: TextureProgressBar = main.inventory_screen.hunger_bar
	_check("a world without hunger starts full", main.hunger.value > 99.0 and bar.visible)
	main.hunger.value = 50.0
	main.hunger._process(60.0)
	_check("a full bar lasts 20 minutes", is_equal_approx(main.hunger.value, 45.0) and is_equal_approx(bar.value, 45.0))
	paused = true
	main.hunger._process(60.0)
	_check("stands still while paused", is_equal_approx(main.hunger.value, 45.0))
	paused = false

	# Eating.
	main.breaker.aim = Vector2(5, 5)
	for food in main.hunger.FOOD:
		main.inventory.slots.fill(null)
		main.inventory.add(food, 2)
		main.hunger.value = 30.0
		await _right_click()
		_check("a drunk bucket is kept", food != "milk bucket" or main.inventory.count("copper bucket") == 1)
		_check("eats one " + food, main.inventory.count(food) == 1 and absf(main.hunger.value - 30.0 - main.hunger.FOOD[food]) < 0.1)
	_hold_steak()
	main.hunger.value = 95.0
	await _right_click()
	var extra: float = main.inventory_screen.saturation_bar.value
	_check("what is too much becomes saturation", main.inventory.count("cooked steak") == 1 and main.hunger.value == 100.0 and absf(extra - 20.0) < 0.1)
	await _right_click()
	_check("with saturation she cannot eat", main.inventory.count("cooked steak") == 1 and main.inventory_screen.hint.text == "Too full to eat")
	main.hunger.saturation = 2.0
	main.hunger._process(12.0)
	_check("saturation is used up first", main.hunger.value == 100.0 and absf(main.hunger.saturation - 1.0) < 0.01)
	main.hunger._process(24.0)
	_check("then hunger, without a gap", main.hunger.saturation == 0.0 and absf(main.hunger.value - 99.0) < 0.01)
	main.hunger.value = 50.0
	main.inventory_screen.screen.show()
	main.inventory_screen._refresh()
	main.breaker.interact()
	_check("not while a screen is open", main.inventory.count("cooked steak") == 1)
	main.inventory_screen.close()
	main.inventory.slots.fill(null)
	main.inventory.add("stone")
	await _right_click()
	_check("stones are not food", main.inventory.count("stone") == 1 and main.hunger.value <= 50.0)
	main.inventory.slots.fill(null)
	main.inventory.add("rye")
	await _right_click()
	_check("nor is rye", main.inventory.count("rye") == 1)
	var bush := _find_bush()
	main.inventory.slots.fill(null)
	main.inventory.add("steak")
	main.player.position = Vector2(bush) * 16 + Vector2(8, 22)
	main.terrain.load_now()
	await _frames(40)
	main.breaker.aim = main.get_canvas_transform() * (Vector2(bush) * 16 + Vector2(8, 5))
	await _frames(3)
	await _right_click()
	_check("a full bush is picked first", main.inventory.count("steak") == 1 and main.inventory.slots[1] != null)
	await _right_click()
	_check("at an empty bush she eats", main.inventory.count("steak") == 0)

	# Warnings, each of them once.
	main.hunger.value = 25.01
	main.hunger._process(0.5)
	_check("says when she gets hungry", main.inventory_screen.hint.text.begins_with("Getting hungry"))
	main.inventory_screen.say("")
	main.hunger._process(0.5)
	_check("only once", main.inventory_screen.hint.text == "")
	main.hunger.value = 10.01
	main.hunger._process(0.5)
	_check("and before she faints", main.inventory_screen.hint.text.begins_with("About to faint"))

	# Fainting.
	main.inventory.slots.fill(null)
	main.inventory.add("stone", 7)
	main.player.position = start + Vector2(3000, 3000)
	main.terrain.load_now()
	main.inventory_screen.screen.show()
	main.hunger.value = 0.0
	await _frames(10)
	_check("faints: the game stands still and screens close", paused and not main.is_screen_open())
	var escape := InputEventAction.new()
	escape.action = "ui_cancel"
	escape.pressed = true
	Input.parse_input_event(escape)
	await _frames(3)
	_check("no pause menu meanwhile", not main.get_node("PauseMenu").visible and paused)
	await _wake()
	_check("wakes at the start with half a bar and her things", main.player.position.distance_to(start) < 1.0 and absf(main.hunger.value - 50.0) < 1.0 and main.inventory.count("stone") == 7)
	_check("the picture is back", not main.hunger.black.visible)

	# Health.
	main.hunger.value = 80.0
	main.hunger.health = 50.0
	main.hunger._process(30.0)
	_check("health comes back", absf(main.hunger.health - 60.0) < 0.1)
	main.hunger.value = 20.0
	main.hunger._process(30.0)
	_check("not while she is hungry", absf(main.hunger.health - 60.0) < 0.1)
	main.inventory.slots[0] = ["cooked steak", 1]
	main.hunger.eat()
	_check("food heals too", absf(main.hunger.health - 72.5) < 0.1)
	main.inventory.slots.fill(null)
	main.inventory.add("stone", 7)
	var house: Vector2i = Vector2i((start / 16).floor()) + Vector2i(60, 0)
	while not main.terrain.is_free(house) or not main.terrain.is_free(house + Vector2i(0, 1)):
		main.player.position = Vector2(house) * 16
		main.terrain.load_now()
		house.x += 1
	main.terrain.build(8, house)
	main.room.last = house
	main.player.position = start
	main.hunger.value = 90.0
	main.hunger.unhurt = 9.0
	main.hunger.hurt(500)
	await _wake()
	_check("knocked out she wakes in front of her last house with everything", main.player.position.distance_to(Vector2(house) * 16 + Vector2(8, 24)) < 40 and main.hunger.health >= 50.0 and main.hunger.value > 85.0 and main.inventory.count("stone") == 7)
	await _play()
	_check("the house and her health are saved", main.room.last == house and absf(main.hunger.health - 50.0) < 5.0)
	main.terrain.buildings.erase(house)
	main.player.position = start
	main.terrain.load_now()

	# In a house that stands on the starting point.
	var tile := Vector2i((start / 16).floor())
	main.terrain.build(0, tile)
	var chunk := Vector2i((Vector2(tile) / 32).floor())
	main.player.position = start + Vector2(0, 26)
	main.room.enter({type = "building", chunk = chunk, cell = tile - chunk * 32})
	await _frames(3)
	main.hunger.value = 0.0
	await _frames(5)
	await _wake()
	var feet := Vector2i((main.player.position / 16).floor())
	_check("wakes outside, next to a house on the starting point", not main.room.is_inside() and main.player.collision_mask == 1 and main.terrain.is_free(feet) and main.player.position.distance_to(start) < 100.0)
	_check("and can walk", not main.player.test_move(main.player.transform, Vector2.ZERO, null, 0.08, true))

	# Saving.
	main.hunger.value = 100.0
	main.hunger.saturation = 20.0
	await _play()
	_check("saturation is saved", absf(main.hunger.saturation - 20.0) < 1.0)
	main.hunger.saturation = 0.0
	main.hunger.value = 33.0
	await _play()
	_check("hunger is saved", absf(main.hunger.value - 33.0) < 1.0)
	for broken in ['"x"', '-5000', '900']:
		change_scene_to_file("res://menu/main_menu.tscn")
		await _frames(3)
		_write('{"name":"A","seed":1,"hunger":%s,"saturation":%s,"health":%s,"home":%s}' % [broken, broken, broken, broken])
		change_scene_to_file("res://main.tscn")
		await _frames(1)
		main = current_scene
		_check("damaged value %s is made usable" % broken, main.hunger.value >= 0.0 and main.hunger.value <= 100.0)
		await _wake()

	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	DirAccess.remove_absolute(Worlds.current)
	DirAccess.remove_absolute(folder)
	print("failed: ", failed)
	quit(failed)


func _write(text: String) -> void:
	FileAccess.open(Worlds.current, FileAccess.WRITE).store_string(text)


func _find_bush() -> Vector2i:
	for y in range(0, 2048):
		for x in range(0, 2048, 3):
			if main.terrain.object_at(Vector2i(x, y)).x in [6, 7]:
				return Vector2i(x, y)
	return Vector2i.ZERO


func _wake() -> void:
	await _frames(3)
	for i in 100:
		if not paused:
			break
		await create_timer(0.1).timeout
	await _frames(3)


func _play() -> void:
	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	change_scene_to_file("res://main.tscn")
	await _frames(4)
	main = current_scene


func _hold_steak() -> void:
	main.inventory.slots.fill(null)
	main.inventory.add("cooked steak", 2)


func _right_click() -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = true
	event.position = root.get_final_transform() * main.breaker.aim
	Input.parse_input_event(event)
	await _frames(3)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(what: String, ok: bool) -> void:
	failed += int(not ok)
	print("ok   " if ok else "FAIL ", what)
