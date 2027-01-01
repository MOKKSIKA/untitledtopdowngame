@tool
extends TileMapLayer
## Paint ground on this layer with any tile of a type; the matching edges are drawn automatically.
## Types overlap in tile set order: wet sand, water, soil, sand, rock, grass, and within a file left to right, top to bottom,
## except that dry sand always lies over its wet kind, dug soil below all other soil, and farmland right above it.

const WATER_SURFACE := preload("res://world/water_surface.tres")
const WATER_SOURCE := 0
const WET_SAND := 33
const BOTTOM := -2  # stands for wet sand while sorting, below all other types
# Red and white sand have to lie over their wet kinds, which come after them in the file: these change places.
# Dug soil is the last file but lies right above the water, on numbers that no water has.
const SWAPPED := {
	34: 35, 35: 34, 36: 37, 37: 36,
	80: 8, 81: 9, 82: 10, 83: 11, 84: 12, 85: 13, 86: 14,
	8: 80, 9: 81, 10: 82, 11: 83, 12: 84, 13: 85, 14: 86,
	96: 24, 97: 25, 24: 96, 25: 97,  # farmland, on numbers that no soil has
}
const SURFACE := 4  # layer of the animated water surface: above the depths, below all other land

# Where each edge shape sits in a type's 4x4 block. The index says which corners are filled:
# top left 1, top right 2, bottom left 4, bottom right 8.
const SHAPES: Array[Vector2i] = [
	Vector2i(-1, -1), Vector2i(3, 3), Vector2i(0, 2), Vector2i(1, 2),
	Vector2i(0, 0), Vector2i(3, 2), Vector2i(2, 3), Vector2i(3, 1),
	Vector2i(1, 3), Vector2i(0, 1), Vector2i(1, 0), Vector2i(2, 2),
	Vector2i(3, 0), Vector2i(2, 0), Vector2i(1, 1), Vector2i(2, 1),
]

# The drawn tiles sit half a tile off the painted ones, so each touches four painted cells
# and shows at most four types on top of each other. Bottom to top: wet sand, 3 depths,
# water surface, 4 land.
var layers: Array[TileMapLayer] = []


## Name of the ground at a painted cell, for example "clay soil". Empty when there is none.
func get_type(cell: Vector2i) -> String:
	var data := get_cell_tile_data(cell)
	return data.get_custom_data("type") if data else ""


func _update_cells(coords: Array[Vector2i], forced_cleanup: bool) -> void:
	if layers.is_empty():
		self_modulate.a = 0.0  # only the drawn layers are visible
		for i in SURFACE + 5:
			var layer := TileMapLayer.new()
			layer.tile_set = tile_set
			if i == SURFACE:
				layer.material = WATER_SURFACE
			layer.position = -tile_set.tile_size / 2.0
			add_child(layer, false, INTERNAL_MODE_FRONT)
			layers.append(layer)
	if forced_cleanup:
		return
	var changed := {}
	for cell in coords:
		for offset in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			changed[cell + offset] = true
	for cell in changed:
		_draw_cell(cell)


func _draw_cell(cell: Vector2i) -> void:
	for layer in layers:
		layer.erase_cell(cell)
	for tile in edge_tiles([_order(cell + Vector2i(-1, -1)), _order(cell + Vector2i(0, -1)), _order(cell + Vector2i(-1, 0)), _order(cell)]):
		layers[tile.x].set_cell(cell, tile.y, Vector2i(tile.z, tile.w))


## Tiles to draw where four painted cells meet, as (layer, source, atlas x, atlas y).
## Corners are top left, top right, bottom left, bottom right: source * 16 + block, or -1 for empty.
static func edge_tiles(corners: Array) -> Array[Vector4i]:
	# Wet sand is the bottom of the sea: it goes below everything and continues under all water.
	corners = corners.map(func(type): return BOTTOM if type == WET_SAND else SWAPPED.get(type, type))
	var types := []
	for type in corners:
		if type != -1 and type not in types:
			types.append(type)
		if type >= 0 and SWAPPED.get(type, type) / 16 == WATER_SOURCE:
			# Water is see-through, so everything below it always has to be there: the sand and the shallower depths.
			for below in [BOTTOM] + range(type):
				if below not in types:
					types.append(below)
	types.sort()
	var tiles: Array[Vector4i] = []
	var water := 1
	var land := SURFACE + 1
	for type in types:
		# Lower types also fill the space under higher ones, so no gaps show at the edges.
		var shape := 0
		for corner in 4:
			if corners[corner] != -1 and corners[corner] >= type:
				shape |= 1 << corner
		var code: int = WET_SAND if type == BOTTOM else SWAPPED.get(type, type)
		var source := code / 16
		var atlas_coords := Vector2i(code % 4, code % 16 / 4) * 4 + SHAPES[shape]
		if type == BOTTOM:
			tiles.append(Vector4i(0, source, atlas_coords.x, atlas_coords.y))
		elif source == WATER_SOURCE:
			if water == 1:  # the lowest depth has the shape of all the water together
				tiles.append(Vector4i(SURFACE, WATER_SOURCE, SHAPES[shape].x, SHAPES[shape].y))
			tiles.append(Vector4i(water, source, atlas_coords.x, atlas_coords.y))
			water += 1
		else:
			tiles.append(Vector4i(land, source, atlas_coords.x, atlas_coords.y))
			land += 1
	return tiles


func _order(cell: Vector2i) -> int:
	var source := get_cell_source_id(cell)
	if source < 0:
		return -1
	var block := get_cell_atlas_coords(cell) / 4
	return source * 16 + block.y * 4 + block.x
