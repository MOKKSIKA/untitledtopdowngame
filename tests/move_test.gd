# Run: godot --headless --path . --script res://tests/move_test.gd
# Uses its own folder, so it never touches real worlds.
extends SceneTree

const Worlds := preload("res://menu/worlds.gd")

var folder := "user://test_move_worlds" + str(OS.get_process_id())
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

	# A house with a crate and a loose item in it.
	var old := here + Vector2i(0, -2)
	var next := here + Vector2i(1, -2)  # overlaps where it stood
	main.terrain.build(0, old)
	main.room.enter(_house(old))
	var foot: Vector2 = main.crates.snap(main.room.position + Vector2(-30, -30))
	main.crates.place(foot).inventory.add("clay", 7)
	main.drops._add("flint", 1, foot + Vector2(40, 0), foot + Vector2(40, 0), true, main.room.home)
	var crate = main.crates.get_child(0)
	var in_room: Vector2 = crate.position - main.room.position
	main.room.leave()
	main.player.position = _middle(here)
	await _aim(old)
	_check("a house can be pointed at", main.builder.pointed.get("kind") == 0)
	await _click(MOUSE_BUTTON_RIGHT)
	_check("a right click picks it up, no menu", main.builder.moving.has("tile") and not main.build_menu.visible and main.terrain.buildings.has(old))
	await _click(MOUSE_BUTTON_RIGHT)
	_check("another one cancels", main.builder.moving.is_empty() and main.terrain.buildings.has(old) and not main.terrain.can_build(0, next))
	await _click(MOUSE_BUTTON_RIGHT)
	await _aim(next)
	_check("it is not in its own way", main.builder.visible and main.builder.fits)
	await _click(MOUSE_BUTTON_LEFT)
	_check("a click moves it for free", main.terrain.buildings == {next: 0} and main.inventory.count("blueprint") == 1 and main.builder.moving.is_empty())
	_check("only the new one is drawn", _source(old) == -1 and _source(next) >= 0)
	await _play()
	main.player.position = _middle(here)
	crate = main.crates.get_child(0)
	_check("still there after leaving the world", main.terrain.buildings == {next: 0})
	main.room.enter(_house(next))
	await _frames(3)
	_check("its crate stands where it stood in the room, still full", crate.visible and (crate.position - main.room.position).is_equal_approx(in_room) and crate.inventory.count("clay") == 7)
	_check("and so does the loose item", main.drops.list.size() == 1 and main.drops.list[0].home == next and absf(main.drops.list[0].place.x - crate.position.x - 40) < 1)
	main.room.leave()

	# A workbench.
	main.player.position = _middle(here)
	for animal in main.animals.get_children():
		main.animals.remove_child(animal)
		animal.remove()
	for part in main.animals.herds:
		main.animals.herds[part] = []
	var bench = main.crates.place(main.crates.snap(_middle(here + Vector2i(-2, 1)), "crucible"), "crucible")
	bench.inventory.add("malachite")
	await _aim(here + Vector2i(-2, 1))
	await _click(MOUSE_BUTTON_RIGHT)
	_check("a workbench can be picked up", main.builder.moving.get("crate") == bench)
	main.inventory_screen._select(1)
	await _frames(2)
	_check("not with something else in hand", main.builder.moving.is_empty())
	main.inventory_screen._select(0)
	await _frames(2)
	await _click(MOUSE_BUTTON_RIGHT)
	await _aim(here + Vector2i(-3, 1))
	await _click(MOUSE_BUTTON_LEFT)
	_check("and moved by a single tile, with what is in it", bench.position == main.crates.snap(_middle(here + Vector2i(-3, 1)), "crucible") and bench.inventory.count("malachite") == 1)
	_check("the old place is free", main.terrain.is_free(here + Vector2i(-1, 1)) and not main.terrain.is_free(here + Vector2i(-3, 1)))
	await _aim(here + Vector2i(3, 3))
	await _click(MOUSE_BUTTON_RIGHT)
	_check("elsewhere a right click opens the menu", main.build_menu.visible)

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
