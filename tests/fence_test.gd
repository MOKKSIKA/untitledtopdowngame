# Run: godot --headless --path . --script res://tests/fence_test.gd
# Uses its own folder, so it never touches real worlds.
extends SceneTree

const Worlds := preload("res://menu/worlds.gd")

var folder := "user://test_fence_worlds" + str(OS.get_process_id())
var failed := 0
var main: Node2D
var here := Vector2i.ZERO


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	Worlds.current = folder + "/a.json"
	_write('{"name":"A","seed":1}')
	await _play()
	here = Vector2i((main.player.position / 16).floor())
	main.player.position = _middle(here)
	for y in range(-14, 13):
		for x in range(-14, 15):
			var spot := here + Vector2i(x, y)
			var chunk := Vector2i((Vector2(spot) / 32).floor())
			main.terrain.shown[chunk].get_node("Objects").erase_cell(spot - chunk * 32)
	for animal in main.animals.get_children():
		main.animals.remove_child(animal)
		animal.remove()
	main.inventory.slots[0] = ["blueprint", 1]

	# Building.
	main.inventory.add("wood", 6)
	main.builder.chosen["blueprint"] = "fence"
	await _aim(here + Vector2i(-2, 1))
	await _click(MOUSE_BUTTON_LEFT)
	await _aim(here + Vector2i(-1, 1))
	await _click(MOUSE_BUTTON_LEFT)
	_check("fences cost 2 wood each and stay chosen", main.crates.get_child_count() == 2 and main.inventory.count("wood") == 2)
	_check("they join", _at(-2, 1).picture.frame == 12 and _at(-1, 1).picture.frame == 14)
	main.crates.break_open(_at(-1, 1))
	_check("alone again, and gives the wood back", _at(-2, 1).picture.frame == 20 and main.drops.list.any(func(drop): return drop.item == "wood"))
	main.crates.break_open(_at(-2, 1))
	main.drops.list.clear()

	# A pen with a gate in front and one at the side.
	for y in range(-6, -1):
		for x in range(-2, 3):
			if x in [-2, 2] or y in [-6, -2]:
				main.crates.place(main.crates.snap(_middle(here + Vector2i(x, y))), "gate" if Vector2i(x, y) in [Vector2i(0, -2), Vector2i(2, -4)] else "fence")
	var front = _at(0, -2)
	var side = _at(2, -4)
	_check("corners", _at(-2, -6).picture.frame == 0 and _at(2, -6).picture.frame == 2 and _at(-2, -2).picture.frame == 12 and _at(2, -2).picture.frame == 14)
	_check("gates turn like their fence", not front.upright and side.upright and front.picture.frame == front.FRONT and side.picture.frame == side.SIDE)
	_check("fences hold a gate", _at(-1, -2).parts[0].visible and _at(1, -2).parts[1].visible)
	_check("nothing walks through", not main.terrain.is_free(here + Vector2i(0, -2)))
	var cow = main.animals._add("cow", here + Vector2i(0, -4), Vector2i((Vector2(here) / 32).floor()), Vector3i(1, 2, 3))
	for i in 1500:
		cow.direction = Vector2.from_angle(randf() * TAU)
		cow._step(3.0)
	var pen := Rect2(_middle(here + Vector2i(-1, -5)) - Vector2(8, 8), Vector2(48, 48))
	_check("a cow stays in", pen.has_point(cow.place) and cow.place != _middle(here + Vector2i(0, -4)))
	main.player.position = _middle(here)
	_check("she cannot walk in", not await _walk_up())
	main.breaker.target = {type = "gate", crate = front}
	main.breaker.interact()
	_check("a right click opens it", front.is_open() and front.leaf.visible and main.terrain.is_free(here + Vector2i(0, -2)))
	main.animals.remove_child(cow)
	_check("now she can", await _walk_up())
	main.player.position = _middle(here + Vector2i(0, -2))
	front.use()
	_check("it does not close on her", front.is_open())
	await physics_frame
	await physics_frame
	_check("no shadow is left in the way through", not front.shadow.visible)
	main.player.position = _middle(here)
	side.use()
	_check("the other one opens too", side.is_open() and side.leaf.region_rect == side.OPEN.side[0])

	await _play()
	_check("all still there after leaving the world", main.crates.get_child_count() == 16 and _at(0, -2).is_open() and _at(-2, -6).picture.frame == 0)
	_at(0, -2).use()
	_check("and it closes", not _at(0, -2).is_open() and not main.terrain.is_free(here + Vector2i(0, -2)))

	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	DirAccess.remove_absolute(Worlds.current)
	DirAccess.remove_absolute(folder)
	print("failed: ", failed)
	quit(failed)


func _house(tile: Vector2i) -> Dictionary:
	var chunk := Vector2i((Vector2(tile) / 32).floor())
	return {type = "door", chunk = chunk, cell = tile - chunk * 32}


func _source(tile: Vector2i) -> int:
	return main.terrain.shown[_house(tile).chunk].get_node("Objects").get_cell_source_id(_house(tile).cell)


func _at(x: int, y: int) -> Node2D:
	for crate in main.crates.get_children():
		if crate.position == main.crates.snap(_middle(here + Vector2i(x, y))):
			return crate
	return null


# Whether she gets into the pen.
func _walk_up() -> bool:
	Input.action_press("move_up")
	for i in 80:
		await physics_frame
	Input.action_release("move_up")
	return main.player.position.y < _middle(here + Vector2i(0, -2)).y - 8


func _aim(tile: Vector2i) -> void:
	await _frames(4)
	main.breaker.aim = main.get_canvas_transform() * _middle(tile)
	await _frames(3)


func _click(button: MouseButton) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.position = root.get_final_transform() * main.breaker.aim
		Input.parse_input_event(event)
		await create_timer(0.05).timeout
	await _frames(2)


func _middle(tile: Vector2i) -> Vector2:
	return Vector2(tile) * 16 + Vector2(8, 8)


func _write(text: String) -> void:
	FileAccess.open(Worlds.current, FileAccess.WRITE).store_string(text)


func _play() -> void:
	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	change_scene_to_file("res://main.tscn")
	await _frames(30)
	main = current_scene


func _seconds(time: float) -> void:
	await create_timer(time).timeout


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(what: String, ok: bool) -> void:
	failed += int(not ok)
	print("ok   " if ok else "FAIL ", what)
