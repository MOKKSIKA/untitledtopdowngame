# Run: godot --headless --path . --script res://tests/dig_test.gd
# Uses its own folder, so it never touches real worlds.
extends SceneTree

const Worlds := preload("res://menu/worlds.gd")
const Generator := preload("res://world/world_generator.gd")
const Ground := preload("res://world/ground.gd")
const CLAY := Generator.SOIL + Generator.Soil.CLAY

var folder := "user://test_dig_worlds" + str(OS.get_process_id())
var failed := 0
var main: Node2D


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	Worlds.current = folder + "/a.json"
	FileAccess.open(Worlds.current, FileAccess.WRITE).store_string('{"name":"A","seed":1}')
	await _play()
	for part in main.Inventory.RECIPES["stone shovel"]:
		main.inventory.add(part, main.Inventory.RECIPES["stone shovel"][part])
	_check("the shovel can be made", main.inventory.craft("stone shovel") and main.inventory.slots[0] == ["stone shovel", 1])

	var grass := _find(func(code): return code.x >= Generator.GRASS and code.y == Generator.NONE)
	var sand := _find(func(code): return code.x == Generator.SAND and code.y == Generator.NONE)
	var red := _find(func(code): return code.x == Generator.SAND + Generator.Sand.RED and code.y == Generator.NONE)
	var white := _find(func(code): return code.x == Generator.SAND + Generator.Sand.WHITE)
	var wet := _find(func(code): return code.x == Ground.WET_SAND)
	var stone := _find(func(code): return code.y != Generator.NONE)
	var clay := _find(func(code): return code.x == CLAY and code.y == Generator.NONE)
	var water := _find(func(code): return code.x < Generator.SOIL)

	for pair in [[grass, "grass"], [sand, "sand"], [wet, "sand"], [clay, "soil"], [stone, "soil"]]:
		main.player.position = Vector2(pair[0]) * 16 + Vector2(8, 8)
		main.player._step()
		_check("%s steps on %s" % [pair[1], main.terrain._code_at(pair[0])], main.player.footstep.stream in main.player.STEPS[pair[1]] and main.player.footstep.playing)
	for tile in [wet, stone, water]:
		await _go_to(tile)
		_check("cannot dig %s" % main.terrain._code_at(tile), main.breaker.target.is_empty())

	await _go_to(grass)
	_check("the grass tile is marked", main.breaker.visible and main.breaker.target.get("type") == "ground" and main.breaker.frame.size == Vector2(20, 20))
	main.inventory_screen._select(1)
	await _frames(2)
	_check("not without the shovel", main.breaker.target.is_empty())
	main.inventory_screen._select(0)
	Input.action_press("hit")
	await create_timer(1.3).timeout
	Input.action_release("hit")
	_check("holding the button digs it up", main.terrain.dug.keys() == [grass] and main.terrain._code_at(grass).x == CLAY)
	await create_timer(1.6).timeout
	_check("and gives clay", main.inventory.count("clay") == 1)
	_check("digging is heard", main.breaker.dig.stream in main.breaker.DIGS)
	_check("a dug tile sounds like soil", main.terrain.step_sound_at(Vector2(grass) * 16 + Vector2(8, 8)) == "soil")
	_check("not twice", main.breaker.target.is_empty())
	var full := Vector2i(12, 0) + Ground.SHAPES[15]
	_check("soil under all four drawn tiles", _around(grass).all(func(cell): return _drawn(cell).has([1, full])))
	_check("the grass has the edge of a hole", _around(grass).map(func(cell): return _shape(cell, 4)) == [Ground.SHAPES[7], Ground.SHAPES[11], Ground.SHAPES[13], Ground.SHAPES[14]])

	for pair in [[sand, Ground.WET_SAND], [red, Generator.SAND + Generator.Sand.WET_RED], [white, Generator.SAND + Generator.Sand.WET_WHITE], [clay, Generator.DUG_SOIL + Generator.Soil.CLAY]]:
		_dig(pair[0])
		_check("%s uncovers %s" % [main.terrain.codes[pair[0]].x, pair[1]], main.terrain._code_at(pair[0]).x == pair[1])

	_check("dug soil is drawn from the same picture, under the soil around it", _around(clay).all(func(cell): return _drawn(cell)[0] == [5, full] and _shape(cell, 1) != Vector2i(-1, -1)))
	_check("and still sounds like soil", main.terrain.step_sound_at(Vector2(clay) * 16 + Vector2(8, 8)) == "soil")

	# Every drawn tile has to be what the generator would draw, also where chunks meet and around the world.
	var corner := Vector2i(0, 0)
	for y in range(0, 2048, 32):
		for x in range(0, 2048, 32):
			if _all_grass(Vector2i(x, y)):
				corner = Vector2i(x, y)
	_check("found a chunk corner on grass", _all_grass(corner))
	_dig(corner)
	_check("a hole over four chunks is whole", _around(corner).map(func(cell): return _shape(cell, 4)) == [Ground.SHAPES[7], Ground.SHAPES[11], Ground.SHAPES[13], Ground.SHAPES[14]])

	var before := _around(corner).map(_drawn)
	await _play()
	_check("holes are kept after leaving the world", main.terrain.dug.size() == 6 and main.terrain.dug.has(corner))
	_show(corner)
	_check("and look the same", _around(corner).map(_drawn) == before)

	for y in 45:
		for x in 45:
			main.terrain.dug[corner + Vector2i(x, y)] = main.terrain.clock + 9999
	main.player.position += Vector2(3000, 0)
	main.terrain.load_now()
	main.player.position -= Vector2(3000, 0)
	var start := Time.get_ticks_usec()
	main.terrain.load_now()
	print("showing 9 chunks with 2000 holes, ms: ", (Time.get_ticks_usec() - start) / 1000.0)
	start = Time.get_ticks_usec()
	_dig(corner - Vector2i(3, 3))
	print("digging one, ms: ", (Time.get_ticks_usec() - start) / 1000.0)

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


# A tile with the same ground all around it and nothing standing near.
func _find(fits: Callable) -> Vector2i:
	for y in range(5, 2040, 7):
		for x in range(5, 2040, 7):
			var good := true
			for offset in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 2)]:
				var made: Vector3i = main.terrain.generator.get_tile(x + offset.x, y + offset.y)
				if not fits.call(Vector2i(made.x, made.y)) or main.terrain.object_at(Vector2i(x, y) + offset).x >= 0:
					good = false
					break
			if good:
				return Vector2i(x, y)
	_check("found a place", false)
	return Vector2i.ZERO


func _all_grass(corner: Vector2i) -> bool:
	for y in range(-1, 2):
		for x in range(-1, 2):
			var tile := Vector2i(posmod(corner.x + x, 2048), posmod(corner.y + y, 2048))
			var made: Vector3i = main.terrain.generator.get_tile(tile.x, tile.y)
			if made.x != main.terrain.generator.get_tile(corner.x, corner.y).x or made.x < Generator.GRASS or made.y != Generator.NONE or main.terrain.object_at(tile).x >= 0:
				return false
	return true


func _show(tile: Vector2i) -> void:
	main.player.position = Vector2(tile) * 16 + Vector2(8, 24)
	main.terrain.load_now()


func _go_to(tile: Vector2i) -> void:
	_show(tile)
	await _frames(40)
	main.breaker.aim = main.get_canvas_transform() * (Vector2(tile) * 16 + Vector2(8, 8))
	await _frames(3)


func _dig(tile: Vector2i) -> void:
	_show(tile)
	main.terrain.remove(main.terrain.find_ground(Vector2(tile) * 16 + Vector2(8, 8), 40.0))


# The four drawn tiles that touch a tile.
func _around(tile: Vector2i) -> Array:
	return [tile, tile + Vector2i(1, 0), tile + Vector2i(0, 1), tile + Vector2i(1, 1)]


# [source, atlas coordinates] of everything drawn there, bottom to top.
func _drawn(cell: Vector2i) -> Array:
	var found := []
	for layer in main.terrain.shown[cell / 32].get_node("Ground").get_children():
		if layer.get_cell_source_id(cell % 32) >= 0:
			found.append([layer.get_cell_source_id(cell % 32), layer.get_cell_atlas_coords(cell % 32)])
	return found


func _shape(cell: Vector2i, source: int) -> Vector2i:
	for tile in _drawn(cell):
		if tile[0] == source:
			return tile[1] % 4
	return Vector2i(-1, -1)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(what: String, ok: bool) -> void:
	failed += int(not ok)
	print("ok   " if ok else "FAIL ", what)
