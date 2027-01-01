# Run: godot --headless --path . --script res://tests/world_test.gd
# Optional: "-- 100 20" checks 20 worlds starting at seed 100.
extends SceneTree

const Generator := preload("res://world/world_generator.gd")
const STEP := 8  # look at every 8th tile
const N := Generator.SIZE / STEP

var failed := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var first := int(args[0]) if args.size() == 2 else 1
	var worlds := int(args[1]) if args.size() == 2 else 6
	var used := {}
	var bad := []
	# Each seed in every shape; the first one is without rivers.
	for number in worlds * 3:
		var world_seed := first + number / 3
		var shape := 3 - number % 3
		var most := 6 if shape > 1 else 13
		var least := 3 if shape > 1 else 5
		var generator := Generator.new(world_seed, shape)
		var land := PackedByteArray()
		var count := 0
		var malachite_stone := 0  # looked at tiles of exposed limestone and sandstone
		for y in N:
			for x in N:
				var tile := generator.get_tile(x * STEP, y * STEP)
				used[tile.x] = true
				used[tile.y] = true
				land.append(int(tile.x > Generator.DEEP))
				count += land[-1]
				malachite_stone += int(tile.y == Generator.STONE + Generator.Stone.LIMESTONE or tile.y == Generator.STONE + Generator.Stone.SANDSTONE)
		var ocean := 100.0 - 100.0 * count / land.size()
		var sizes := _land_sizes(land)
		var continents := sizes.filter(func(size): return size >= N * N / 100).size()
		var islands := sizes.size() - continents
		var spawn := generator.find_spawn()
		var spawn_ok := generator.get_tile(spawn.x, spawn.y).x >= Generator.GRASS
		if ocean < 57 or ocean > 63 or continents < least or continents > most or (shape == 1 and islands < 5) or not spawn_ok or malachite_stone < 100:
			bad.append("shape %d seed %d: ocean %.1f%%, %d continents, %d islands, spawn %s, malachite stone %d" % [shape, world_seed, ocean, continents, islands, spawn, malachite_stone])
	_check("60%% ocean, 3-6 big continents (5-13 in older worlds), a start on grass and stone with malachite in %d worlds %s" % [worlds * 3, bad], bad.is_empty())
	if args.size() == 2:
		quit(failed)
		return

	# Not here: wet red sand (35) is only dug up, and teal grass (73) has no biome.
	var expected := [0, 1, 2, 255]
	expected.append_array(range(16, 23) + [32, 33, 34, 36, 37] + range(48, 53) + range(64, 73) + [74, 75, 76])
	_check("every ground type that belongs in the world is used, and no other", used.size() == expected.size() and expected.all(func(code): return used.has(code)))

	var a := Generator.new(7)
	var b := Generator.new(7)
	b.build_chunk(Vector2i(9, 9))  # a different order must not matter
	_check("same seed, same chunk", a.build_chunk(Vector2i(20, 30)) == b.build_chunk(Vector2i(20, 30)))
	var on_land := a.find_spawn() / Generator.CHUNK
	_check("other seed, other chunk", a.build_chunk(on_land) != Generator.new(8).build_chunk(on_land))
	var rocks := 0
	var covered := 0
	for y in range(1, 250):
		for x in range(0, 250):
			var spot := on_land * Generator.CHUNK + Vector2i(x - 125, y - 125)
			spot = Vector2i(posmod(spot.x, Generator.SIZE), posmod(spot.y, Generator.SIZE))
			if a.get_object(spot.x, spot.y, a.get_tile(spot.x, spot.y)).x in Generator.BIG:
				rocks += 1
				for part in [Vector2i(1, 0), Vector2i(0, -1), Vector2i(1, -1)]:
					var other := Vector2i(posmod(spot.x + part.x, Generator.SIZE), posmod(spot.y + part.y, Generator.SIZE))
					covered += int(a.get_object(other.x, other.y, a.get_tile(other.x, other.y)).x >= 0)
	_check("%d big rocks have their 2x2 tiles for themselves, %d do not" % [rocks, covered], rocks > 10 and covered == 0)
	var start := Time.get_ticks_usec()
	for i in 8:
		a.build_chunk(on_land + Vector2i(i, 0))
	print("one chunk, ms: ", (Time.get_ticks_usec() - start) / 8000.0)
	_check("chunks match the world tile by tile, also over its edge", _matches(a, Vector2i(0, 0)) and _matches(a, Vector2i(63, 63)) and _matches(a, on_land))
	_check("no jump at the edge of the world", _edge_is_smooth(a))
	_test_rivers(a)
	_check("older worlds have none", Generator.new(7, 1)._rivers.is_empty())
	await _test_streaming()
	print("failed: ", failed)
	quit(failed)


# Sizes of all separate pieces of land, going around the edges of the world.
func _land_sizes(land: PackedByteArray) -> Array:
	var sizes := []
	for start in land.size():
		if not land[start]:
			continue
		land[start] = 0
		var queue := PackedInt32Array([start])
		var next := 0
		while next < queue.size():
			var x := queue[next] % N
			var y := queue[next] / N
			next += 1
			for i in [y * N + (x + 1) % N, y * N + (x + N - 1) % N, (y + 1) % N * N + x, (y + N - 1) % N * N + x]:
				if land[i]:
					land[i] = 0
					queue.append(i)
		sizes.append(queue.size())
	return sizes


func _test_rivers(generator: Generator) -> void:
	var size := Generator.SIZE
	var left := generator._rivers.duplicate()
	var dry := 0
	var lengths := []
	var chunk := Vector2i(-1, -1)
	var start := 0
	while start < left.size():
		if not left[start]:
			start += 1
			continue
		left[start] = 0
		var queue := PackedInt32Array([start])
		var next := 0
		var arrives := false
		while next < queue.size():
			var x := queue[next] % size
			var y := queue[next] / size
			next += 1
			if generator._land_at(x, y) < 0.0:
				arrives = true
			elif chunk.x < 0 and next > 1500:
				chunk = Vector2i(x, y) / Generator.CHUNK
			for i in [y * size + (x + 1) % size, y * size + (x + size - 1) % size, (y + 1) % size * size + x, (y + size - 1) % size * size + x]:
				if left[i]:
					left[i] = 0
					queue.append(i)
		dry += int(not arrives)
		lengths.append(queue.size())
	print("     ", lengths.size(), " rivers, tiles ", lengths.min(), " to ", lengths.max())
	_check("many rivers, and every one reaches the sea", lengths.size() > 15 and dry == 0)
	_check("a chunk with a river matches the world", _matches(generator, chunk))


# Compares the drawn tiles of a chunk with edges worked out from the world directly.
func _matches(generator: Generator, chunk: Vector2i) -> bool:
	var data := generator.build_chunk(chunk)
	var layers: Array[TileMapLayer] = []
	for i in Generator.LAYERS:
		var layer := TileMapLayer.new()
		if not data[i].is_empty():
			layer.tile_map_data = data[i]
		layers.append(layer)
	var ok := true
	for y in Generator.CHUNK:
		for x in Generator.CHUNK:
			var ground := []
			var stone := []
			for corner in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
				var cell: Vector2i = (chunk * Generator.CHUNK + Vector2i(x, y) + corner + Vector2i.ONE * Generator.SIZE) % Generator.SIZE
				var tile := generator.get_tile(cell.x, cell.y)
				ground.append(tile.x)
				stone.append(tile.y if tile.y != Generator.NONE else -1)
			var expected := {}
			for tile in Generator.Ground.edge_tiles(ground):
				expected[tile.x] = tile
			for tile in Generator.Ground.edge_tiles(stone):
				expected[tile.x + 4] = tile
			for i in Generator.LAYERS:
				var source := layers[i].get_cell_source_id(Vector2i(x, y))
				var atlas := layers[i].get_cell_atlas_coords(Vector2i(x, y))
				if expected.has(i):
					ok = ok and expected[i].y == source and Vector2i(expected[i].z, expected[i].w) == atlas
				else:
					ok = ok and source == -1
	for layer in layers:
		layer.free()
	return ok


# Neighbouring tiles should differ about as often across the edge as anywhere else.
func _edge_is_smooth(generator: Generator) -> bool:
	var last := Generator.SIZE - 1
	var changes := [0, 0, 0, 0]
	for i in Generator.SIZE:
		changes[0] += int(generator.get_tile(last, i).z != generator.get_tile(0, i).z)
		changes[1] += int(generator.get_tile(i, last).z != generator.get_tile(i, 0).z)
		changes[2] += int(generator.get_tile(700, i).z != generator.get_tile(701, i).z)
		changes[3] += int(generator.get_tile(i, 700).z != generator.get_tile(i, 701).z)
	print("     biome changes over the edge ", changes.slice(0, 2), ", elsewhere ", changes.slice(2))
	return maxi(changes[0], changes[1]) < Generator.SIZE / 20


func _test_streaming() -> void:
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var world: Node2D = current_scene.get_node("World")
	var player: Node2D = current_scene.get_node("Player")
	_check("9 chunks around the player at the start", world.shown.size() == 9)

	# Walk east over the edge of the world and all the way back.
	var size: int = world.CHUNK_PIXELS
	player.position = Vector2(62.5 * size, 10.5 * size)
	await _settle(world)
	var before = world.cache[Vector2i(62, 10)]
	for step in range(1, 5):
		player.position.x += size
		await _settle(world)
	_check("chunks continue past the edge of the world", world.shown.has(Vector2i(66, 10)) and world.cache.has(Vector2i(2, 10)))
	_check("far chunks are removed", not world.shown.has(Vector2i(62, 10)) and world.shown.size() <= 25)
	player.position.x -= 4 * size
	await _settle(world)
	_check("coming back reuses the stored chunk", world.shown.has(Vector2i(62, 10)) and is_same(world.cache[Vector2i(62, 10)], before))
	for i in 40:
		player.position.y += size * 3
		await _settle(world)
	_check("stored chunks stay limited", world.cache.size() <= world.CACHE_LIMIT)
	player.position.y += size * 5
	await process_frame  # leave while chunks are still being built


func _settle(world: Node2D) -> void:
	await process_frame
	while not world.building.is_empty():
		await process_frame
	for i in 10:
		await process_frame


func _check(what: String, ok: bool) -> void:
	failed += int(not ok)
	print("ok   " if ok else "FAIL ", what)
