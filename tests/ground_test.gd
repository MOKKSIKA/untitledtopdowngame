# Run: godot --headless --path . --script res://tests/ground_test.gd
extends SceneTree

const WATER := 0
const SOIL := 1
const SAND := 2
const GRASS := 4
# First land layer, see layers in ground.gd
const LAND := 5
const SURFACE := 4
const FULL := Vector2i(2, 1)

var failed := 0
var ground: TileMapLayer


func _initialize() -> void:
	ground = load("res://world/ground.tscn").instantiate()
	ground.clear()
	root.add_child(ground)

	ground.set_cell(Vector2i(5, 5), SOIL, Vector2i(1, 1))
	await _wait()
	_check("one cell gets four rounded corners",
		[_drawn(LAND, 5, 5), _drawn(LAND, 6, 5), _drawn(LAND, 5, 6), _drawn(LAND, 6, 6)]
		== [Vector2i(1, 3), Vector2i(0, 0), Vector2i(0, 2), Vector2i(3, 3)])

	# Dark soil on the left, highland grass on the right.
	for y in 4:
		for x in 4:
			ground.set_cell(Vector2i(x, y), SOIL if x < 2 else GRASS, Vector2i(4, 0) if x < 2 else Vector2i(0, 0))
	await _wait()
	_check("soil continues under the grass edge", _drawn(LAND, 2, 2) == Vector2i(4, 0) + FULL)
	_check("grass edge is drawn on top", _drawn(LAND + 1, 2, 2) == Vector2i(1, 0) and ground.layers[LAND + 1].get_cell_source_id(Vector2i(2, 2)) == GRASS)
	_check("plain areas use one full tile", _drawn(LAND, 3, 2) == FULL and _drawn(LAND + 1, 3, 2) == Vector2i(-1, -1))
	_check("types are named", [ground.get_type(Vector2i(0, 0)), ground.get_type(Vector2i(3, 0)), ground.get_type(Vector2i(9, 9))] == ["dark soil", "highland grass", ""])

	ground.erase_cell(Vector2i(5, 5))
	await _wait()
	_check("erasing removes the drawn tiles", _drawn(LAND, 5, 5) == Vector2i(-1, -1) and _drawn(LAND, 6, 6) == Vector2i(-1, -1))

	# Deep water, shallow water and soil side by side.
	ground.clear()
	for y in 4:
		for x in 6:
			ground.set_cell(Vector2i(x, y), WATER if x < 4 else SOIL, Vector2i(8 if x < 2 else 0, 0))
	await _wait()
	var wet := Vector2i(4, 0)  # block of wet sand
	_check("open water: wet sand, all shallower depths, own depth and moving surface", _drawn(0, 1, 2) == wet + FULL and _drawn(1, 1, 2) == FULL and _drawn(2, 1, 2) == Vector2i(4, 0) + FULL and _drawn(3, 1, 2) == Vector2i(8, 0) + FULL and _drawn(SURFACE, 1, 2) == FULL)
	_check("depths blend into each other", _drawn(1, 2, 2) == FULL and _drawn(3, 2, 2) == Vector2i(8, 0) + Vector2i(3, 2))
	_check("other land is drawn over the water", _drawn(1, 4, 2) == FULL and _drawn(SURFACE, 4, 2) == FULL and _drawn(LAND, 4, 2) == Vector2i(1, 0))
	_check("no water on land", _drawn(1, 5, 2) == Vector2i(-1, -1) and _drawn(SURFACE, 5, 2) == Vector2i(-1, -1))
	_check("water is named", ground.get_type(Vector2i(0, 0)) == "deep water")

	# Shallow water, wet sand and dry sand side by side.
	for y in 4:
		for x in 6:
			ground.set_cell(Vector2i(x, y), WATER if x < 2 else SAND, Vector2i(4, 0) if x in [2, 3] else Vector2i(0, 0))
	await _wait()
	var left_half := Vector2i(3, 2)
	_check("wet sand goes under the edge of the water", _drawn(0, 2, 2) == wet + FULL and _drawn(1, 2, 2) == left_half and _drawn(SURFACE, 2, 2) == left_half)
	_check("dry sand is drawn over wet sand", _drawn(0, 4, 2) == wet + FULL and _drawn(LAND, 4, 2) == Vector2i(1, 0))
	# White sand around one tile of its wet kind.
	ground.clear()
	for y in 5:
		for x in 5:
			ground.set_cell(Vector2i(x, y), SAND, Vector2i(4 if x == 2 and y == 2 else 0, 4))
	await _wait()
	_check("white sand has the edge over wet white sand", _drawn(LAND, 2, 2) == Vector2i(4, 4) + FULL and _drawn(LAND + 1, 2, 2) == Vector2i(0, 4) + Vector2i(3, 1))
	_check("both are named", [ground.get_type(Vector2i(2, 2)), ground.get_type(Vector2i(1, 1))] == ["wet white sand", "white sand"])
	var opacity := []
	for block in 3:
		opacity.append(ground.tile_set.get_source(WATER).get_tile_data(Vector2i(block * 4, 0), 0).modulate.a)
	_check("water is see-through, less so where it is deeper", opacity[0] < opacity[1] and opacity[1] < opacity[2] and opacity[2] < 1.0)

	print("failed: ", failed)
	quit(failed)


func _drawn(layer: int, x: int, y: int) -> Vector2i:
	return ground.layers[layer].get_cell_atlas_coords(Vector2i(x, y))


func _check(what: String, ok: bool) -> void:
	failed += int(not ok)
	print("ok   " if ok else "FAIL ", what)


func _wait() -> void:
	for i in 3:
		await process_frame
