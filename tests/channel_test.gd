# Run: godot --headless --path . --script res://tests/channel_test.gd
# Water that flows into dug tiles. Uses its own folder, so it never touches real worlds.
extends SceneTree

const Worlds := preload("res://menu/worlds.gd")
const Generator := preload("res://world/world_generator.gd")
const LENGTH := 8

var folder := "user://test_channel_worlds" + str(OS.get_process_id())
var failed := 0
var main: Node2D


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	Worlds.current = folder + "/a.json"
	FileAccess.open(Worlds.current, FileAccess.WRITE).store_string('{"name":"A","seed":1,"shape":3}')
	await _play()
	var bank := _find_bank()
	await _go_to(bank + Vector2i(3, 3))
	_clear(bank)
	var land = main.terrain
	var way: Array = range(LENGTH).map(func(x): return bank + Vector2i(x, 0))

	# From the far end, so it is dry until the last one.
	for i in range(LENGTH - 1, 0, -1):
		_dig(way[i])
	await create_timer(0.5).timeout
	_check("a trench away from the river stays dry", land.dug.size() == LENGTH - 1 and land.flooded.is_empty() and land.is_free(way[3]))
	_dig(way[0])
	await create_timer(land.FLOW_TIME * 3).timeout
	_check("the water comes in bit by bit", land.flooded.size() in range(1, LENGTH) and land.flooded.has(way[0]) and not land.flooded.has(way[-1]))
	await create_timer(land.FLOW_TIME * LENGTH + 1).timeout
	_check("until all of it is full", land.flooded.size() == LENGTH and land._code_at(way[-1]) == Vector2i(Generator.SHALLOW, Generator.NONE))
	_check("water is drawn there", land.shown[way[-1] / 32].get_node("Ground").get_child(land.Ground.SURFACE).get_cell_source_id(way[-1] % 32) == 0)
	_check("nothing can be put there", not land.is_free(way[3]))
	_check("only what swims goes in", not main.animals.can_go(way[3], -1) and main.animals.can_go(way[3], Generator.SHALLOW))

	main.inventory.slots[0] = ["copper bucket", 1]
	await _aim(way[3])
	main.breaker.interact()
	_check("a bucket fills there", main.inventory.slots[0] == ["water bucket", 1])

	# Farmland.
	var far := _far_from_water(bank)
	var beds := [way[6] + Vector2i(0, 1), way[7] + Vector2i(land.SOAK_REACH, 0), far]
	for bed in beds:
		land.fields[bed] = 0.0
	await create_timer(land.SOAK_TIME + 1.2).timeout
	_check("farmland up to 5 tiles away gets wet, further away it does not", land.fields[beds[0]] > land.clock and land.fields[beds[1]] > land.clock and land.fields[far] == 0.0)
	land.clock += land.WET_TIME * 3
	await create_timer(land.SOAK_TIME + 1.2).timeout
	_check("and stays wet", land.fields[beds[0]] > land.clock)
	_check("a hole with river water never closes", land.dug.size() == LENGTH)

	await _play()
	land = main.terrain
	_check("still full after leaving the world", land.dug.size() == LENGTH and land.flooded.size() == LENGTH)

	# Filling it in again.
	_clear(bank)
	main.inventory.slots[0] = ["clay", 2]
	await _aim(bank + Vector2i(3, 2))
	_check("clay only goes into holes", not main.breaker._can_close(_middle(bank + Vector2i(3, 2))))
	await _aim(way[4])
	main.breaker.interact()
	_check("clay closes it", main.inventory.slots[0] == ["clay", 1] and not land.dug.has(way[4]) and land._code_at(way[4]) == land.natural_code(way[4]) and land.is_free(way[4]))
	_check("what is cut off runs dry, the rest does not", land.flooded.keys().all(func(tile): return tile in way.slice(0, 4)) and land.flooded.size() == 4)
	_dig(way[4])
	await create_timer(land.FLOW_TIME * LENGTH + 1).timeout
	_check("opened again it fills up", land.flooded.size() == LENGTH)

	await _test_puddle(_far_from_water(bank))
	land = main.terrain

	# Wet sand.
	var beach := _find_beach()
	await _go_to(beach)
	_check("wet sand can be dug at the water", not land.find_ground(_middle(beach), 40).is_empty())
	_check("but not away from it", land.find_ground(_middle(beach + Vector2i(1, 0)), 40).is_empty())

	for y in 45:
		for x in 45:
			land.dug[bank + Vector2i(x, y)] = land.clock + 9999
	var start := Time.get_ticks_usec()
	land.find_channels()
	print("finding 2000 tiles of channels, ms: ", (Time.get_ticks_usec() - start) / 1000.0)
	land.fields.clear()
	far = _far_from_water(bank)
	for i in 200:
		land.fields[far + Vector2i(i % 20, i / 20)] = 0.0
	land._soak()
	start = Time.get_ticks_usec()
	land._soak()
	print("looking for water around 200 fields, ms: ", (Time.get_ticks_usec() - start) / 1000.0)

	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	DirAccess.remove_absolute(Worlds.current)
	DirAccess.remove_absolute(folder)
	print("failed: ", failed)
	quit(failed)


# A bucket of water in a hole, and holes that close.
func _test_puddle(hole: Vector2i) -> void:
	var land = main.terrain
	await _go_to(hole)
	_clear(hole)
	_dig(hole)
	_dig(hole + Vector2i(1, 0))
	main.inventory.slots[0] = ["water bucket", 1]
	await _aim(hole)
	main.breaker.interact()
	await create_timer(land.FLOW_TIME * 3).timeout
	_check("a bucket fills one hole, and it does not flow on", main.inventory.slots[0] == ["copper bucket", 1] and land.is_water(hole) and not land.is_water(hole + Vector2i(1, 0)))
	for i in 3:
		main.inventory.slots[0] = ["copper watering can", 1]
		await _aim(hole)
		main.breaker.interact()
		_check("watering can %d is filled there" % (i + 1), main.inventory.slots[0] == ["full watering can", 1] and land.is_water(hole) == (i < 2))
	main.inventory.slots[0] = ["water bucket", 1]
	await _aim(hole)
	main.breaker.interact()
	await _aim(hole)
	main.breaker.interact()
	_check("a bucket takes it all out again", main.inventory.slots[0] == ["water bucket", 1] and not land.is_water(hole) and land.dug.has(hole))
	await _aim(hole)
	main.breaker.interact()
	var until: float = land.puddles[hole]
	await _play()
	land = main.terrain
	_check("kept after leaving the world", land.puddles.keys() == [hole] and absf(land.puddles[hole] - until) < 0.01 and land.is_water(hole))
	land.clock = until - 10
	await create_timer(1.2).timeout
	_check("it lasts for a while", land.is_water(hole))
	land.clock = until
	await create_timer(1.2).timeout
	_check("then it evaporates and leaves the hole", not land.is_water(hole) and land.dug.has(hole))
	land.clock = land.dug[hole + Vector2i(1, 0)]
	await create_timer(1.2).timeout
	_check("a dry hole closes, the other one was wet until later", not land.dug.has(hole + Vector2i(1, 0)) and land.dug.has(hole))
	land.clock = land.dug[hole]
	await create_timer(1.2).timeout
	_check("then that one too, with the ground from before", not land.dug.has(hole) and land._code_at(hole) == land.natural_code(hole))


# Ground to dig that no water reaches.
func _far_from_water(from: Vector2i) -> Vector2i:
	for x in range(10, 300):
		var tile := from + Vector2i(x, 0)
		var made: Vector3i = main.terrain.generator.get_tile(tile.x, tile.y)
		if not main.terrain._is_near_water(tile) and made.y == Generator.NONE and made.x >= Generator.GRASS and main.terrain.generator.get_tile(tile.x + 1, tile.y) == made:
			return tile
	_check("found dry land", false)
	return from


# A tile of land with a river to the left, and only land without stone to the right.
func _find_bank() -> Vector2i:
	for y in range(200, 1900, 3):
		for x in range(200, 1900, 3):
			if _ground(x, y) < Generator.SOIL and _ground(x + 3, y) >= Generator.GRASS:
				while _ground(x, y) < Generator.SOIL:
					x += 1
				var fits := true
				for down in range(-2, 4):
					for right in LENGTH + 2:
						var made: Vector3i = main.terrain.generator.get_tile(x + right, y + down)
						if made.y != Generator.NONE or right > 2 and made.x < Generator.SOIL or down == 0 and made.x < Generator.SOIL:
							fits = false
				if fits:
					return Vector2i(x, y)
	_check("found a river", false)
	return Vector2i.ZERO


# Wet sand with water only to the left, and more of it to the right.
func _find_beach() -> Vector2i:
	for y in range(200, 1900, 3):
		for x in range(200, 1900):
			if _ground(x, y) == 33 and _ground(x - 1, y) < Generator.SOIL and [Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1), Vector2i(1, -1)].all(func(offset): return _ground(x + offset.x, y + offset.y) == 33):
				return Vector2i(x, y)
	_check("found a beach", false)
	return Vector2i.ZERO


func _ground(x: int, y: int) -> int:
	return main.terrain.generator.get_tile(x, y).x


func _dig(tile: Vector2i) -> void:
	main.terrain.remove(main.terrain.find_ground(_middle(tile), 200.0))


func _clear(bank: Vector2i) -> void:
	for animal in main.animals.get_children():
		main.animals.remove_child(animal)
		animal.remove()
	for chunk in main.animals.herds:
		main.animals.herds[chunk] = []
	for y in range(-4, 6):
		for x in range(-3, LENGTH + 3):
			var spot := bank + Vector2i(x, y)
			main.terrain.shown[spot / 32].get_node("Objects").erase_cell(spot % 32)


func _go_to(tile: Vector2i) -> void:
	main.player.position = _middle(tile)
	main.terrain.load_now()
	await _frames(3)


func _aim(tile: Vector2i) -> void:
	main.player.position = _middle(tile + Vector2i(0, 1))
	main.inventory_screen._select(0)
	await _frames(40)
	main.breaker.aim = main.get_canvas_transform() * _middle(tile)
	await _frames(3)


func _middle(tile: Vector2i) -> Vector2:
	return Vector2(tile) * 16 + Vector2(8, 8)


func _play() -> void:
	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	change_scene_to_file("res://main.tscn")
	await _frames(4)
	main = current_scene


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(what: String, ok: bool) -> void:
	failed += int(not ok)
	print("ok   " if ok else "FAIL ", what)
