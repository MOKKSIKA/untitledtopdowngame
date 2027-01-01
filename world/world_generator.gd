extends RefCounted
## Turns a seed into a world. Every tile depends only on the seed and its own position, so chunks can be
## built in any order, on any thread, and always line up. The world repeats after SIZE tiles in both directions.

const Ground := preload("res://world/ground.gd")

const SIZE := 2048  # tiles, must be a multiple of DETAIL_SIZE
const CHUNK := 32
const CELL := 16  # tiles per point of the coarse maps
const MAP := SIZE / CELL
const DETAIL_SIZE := 512
const LAYERS := 13  # 9 ground layers and 4 for exposed stone, see ground.gd

const OCEAN := 0.6  # share of the world under water
# Aims for 5 to 13, with some to spare because the count only looks at every 16th tile.
const MIN_CONTINENTS := 8
const MAX_CONTINENTS := 12
const CONTINENT_CELLS := MAP * MAP / 100  # land covering 1% of the world counts as a continent

# Worlds made before there were rivers keep the first shape, so nothing she built ends up in the sea.
# The third has larger biomes, regions of stone and patches of exposed stone.
const NEWEST_SHAPE := 3
const MIN_BIG_CONTINENTS := 3
const MAX_BIG_CONTINENTS := 5
const ISLAND_CELLS := 12  # smaller pieces of land are left out
const SLOPE := 0.05  # how fast the land rises from the coast and the sea gets deeper, per cell
const RIVER_CELLS := 80  # land for each river
const RIVER_INLAND := 3.0  # cells from the coast where one can begin
const RIVER_APART := 6.0  # cells between two beginnings
const RIVER_WIDTH := [2.6, 7.0]  # tiles from the middle to the bank, least and most
const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const CORNERS: Array[Vector2i] = [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]

# Ground codes: tile set source * 16 + block, the same order ground.gd uses.
const NONE := 255
const SHALLOW := 0
const MEDIUM := 1
const DEEP := 2
const SOIL := 16
const SAND := 32
const STONE := 48
const GRASS := 64
const DUG_SOIL := 80  # the same soils, darker. Never generated, see world.gd
enum Soil {VOLCANIC, DARK, FERTILE, CLAY, PEAT, CHALKY, RED}
enum Sand {NORMAL, WET, RED, WET_RED, WHITE, WET_WHITE}  # the wet kind always follows the dry one
enum Stone {GRANITE, LIMESTONE, SANDSTONE, SLATE, BASALT}

# Objects are (source, atlas x, atlas y) in object_tiles.tres. Listing one twice makes it more common.
const BIRCH := [Vector3i(0, 4, 4), Vector3i(0, 7, 2), Vector3i(0, 10, 0), Vector3i(0, 13, 0)]
const OAK := [Vector3i(1, 7, 3), Vector3i(1, 10, 2), Vector3i(1, 13, 1), Vector3i(1, 18, 0)]
const AUTUMN_OAK := [Vector3i(1, 7, 9), Vector3i(1, 10, 8), Vector3i(1, 13, 7), Vector3i(1, 18, 6)]
const PINE := [Vector3i(2, 5, 2), Vector3i(2, 7, 0), Vector3i(2, 9, 0), Vector3i(2, 12, 0)]
const REDWOOD := [Vector3i(3, 3, 6), Vector3i(3, 7, 2), Vector3i(3, 11, 0)]
const SPRUCE := [Vector3i(4, 7, 1), Vector3i(4, 9, 1), Vector3i(4, 12, 0)]
const WILLOW := [Vector3i(5, 2, 3), Vector3i(5, 4, 2), Vector3i(5, 7, 0)]
# Every tree from its seed to fully grown, as drawn in its picture from left to right.
const GROWTH := {
	"birch": [Vector3i(0, 1, 6), Vector3i(0, 2, 6), Vector3i(0, 3, 5)] + BIRCH,
	"oak": [Vector3i(1, 1, 5), Vector3i(1, 2, 5), Vector3i(1, 3, 4), Vector3i(1, 4, 4)] + OAK,
	"autumn oak": [Vector3i(1, 1, 11), Vector3i(1, 2, 11), Vector3i(1, 3, 10), Vector3i(1, 4, 10)] + AUTUMN_OAK,
	"pine": [Vector3i(2, 1, 5), Vector3i(2, 2, 5), Vector3i(28, 2, 3)] + PINE,
	"redwood": [Vector3i(3, 0, 9)] + REDWOOD,
	"spruce": [Vector3i(4, 1, 3), Vector3i(4, 2, 3), Vector3i(4, 3, 2), Vector3i(4, 5, 2)] + SPRUCE,
	"willow": [Vector3i(5, 0, 4), Vector3i(5, 1, 4)] + WILLOW,
}
const BLUEBERRY := [Vector3i(6, 0, 0), Vector3i(6, 1, 0), Vector3i(6, 2, 0)]
const RASPBERRY := [Vector3i(7, 0, 0), Vector3i(7, 1, 0), Vector3i(7, 2, 0)]
const FLAX := [Vector3i(8, 0, 0), Vector3i(8, 1, 0), Vector3i(8, 2, 0)]
const RYE := [Vector3i(9, 0, 0), Vector3i(9, 1, 0), Vector3i(9, 2, 0)]
const FLINT := [Vector3i(10, 0, 0), Vector3i(10, 1, 0), Vector3i(10, 2, 0)]
const LARGE_ROCK := [Vector3i(11, 0, 0), Vector3i(11, 2, 0)]
const LIMESTONE := [Vector3i(12, 0, 0), Vector3i(12, 2, 0)]
const SALT := [Vector3i(13, 0, 0), Vector3i(13, 2, 0)]
const PEBBLES := [Vector3i(14, 0, 0), Vector3i(14, 1, 0), Vector3i(14, 2, 0)]
const CASSITERITE := [Vector3i(15, 0, 0), Vector3i(15, 2, 0)]
const MALACHITE := [Vector3i(16, 0, 0), Vector3i(16, 1, 0), Vector3i(16, 2, 0)]
const OBSIDIAN := [Vector3i(17, 0, 0), Vector3i(17, 1, 0), Vector3i(17, 2, 0)]
const PYRITE := [Vector3i(18, 0, 0), Vector3i(18, 2, 0)]
const BIG := [11, 12, 13]  # sources of the three above. These take 2x2 tiles: their own, the one to the right and the two behind
const QUARTZ := [Vector3i(19, 0, 0), Vector3i(19, 1, 0), Vector3i(19, 2, 0)]
const SULFUR := [Vector3i(20, 0, 0), Vector3i(20, 1, 0), Vector3i(20, 2, 0)]
const LOOSE_STONES := 10  # of 1024 grass tiles have flint or a stone, on top of the plants of the biome

# Four temperatures (cold to hot) times three moistures (dry to wet).
# trees: chance in 255 for each 4x4 tile block. plants: chance in 1023 for each tile.
# The last two take the place of the plains and the savanna in some regions.
const BIOMES := [
	{name = "highland", ground = GRASS + 0, trees = 25, tree_types = [SPRUCE], plants = 14, plant_types = [PEBBLES, LARGE_ROCK, FLINT]},
	{name = "pine forest", ground = GRASS + 4, trees = 170, tree_types = [PINE], plants = 25, plant_types = [BLUEBERRY, PEBBLES]},
	{name = "spruce forest", ground = GRASS + 4, trees = 210, tree_types = [SPRUCE], plants = 30, plant_types = [BLUEBERRY]},
	{name = "birch forest", ground = GRASS + 2, trees = 160, tree_types = [BIRCH], plants = 35, plant_types = [RASPBERRY, FLAX]},
	{name = "autumn forest", ground = GRASS + 8, trees = 170, tree_types = [AUTUMN_OAK], plants = 25, plant_types = [RASPBERRY, PEBBLES]},
	{name = "redwood forest", ground = GRASS + 12, trees = 170, tree_types = [REDWOOD], plants = 25, plant_types = [BLUEBERRY, RASPBERRY]},
	{name = "steppe", ground = GRASS + 11, trees = 6, tree_types = [OAK], plants = 90, plant_types = [RYE, RYE, RYE, PEBBLES]},
	{name = "plains", ground = GRASS + 1, trees = 30, tree_types = [OAK, OAK, BIRCH], plants = 50, plant_types = [FLAX, FLAX, RYE, RASPBERRY, BLUEBERRY]},
	{name = "willow meadow", ground = GRASS + 10, trees = 90, tree_types = [WILLOW], plants = 40, plant_types = [FLAX, BLUEBERRY]},
	{name = "desert", ground = SAND, trees = 0, tree_types = [], plants = 10, plant_types = [PEBBLES, FLINT, SALT]},
	{name = "savanna", ground = GRASS + 7, trees = 25, tree_types = [OAK], plants = 50, plant_types = [RYE, RYE, PEBBLES]},
	{name = "jungle", ground = GRASS + 5, trees = 230, tree_types = [OAK, OAK, WILLOW], plants = 40, plant_types = [RASPBERRY, BLUEBERRY]},
	{name = "forest", ground = GRASS + 3, trees = 180, tree_types = [OAK, OAK, BIRCH], plants = 35, plant_types = [RASPBERRY, BLUEBERRY, FLAX]},
	{name = "savanna forest", ground = GRASS + 6, trees = 130, tree_types = [OAK], plants = 40, plant_types = [RYE, RYE, RASPBERRY]},
]
const DESERT := 9
const PLAINS := 7
const SAVANNA := 10
const FOREST := 12
const SAVANNA_FOREST := 13

# What can be found on exposed stone, by type of stone.
const STONE_OBJECTS := [
	[PEBBLES, LARGE_ROCK, QUARTZ, CASSITERITE],
	[LIMESTONE, MALACHITE, FLINT, MALACHITE],
	[MALACHITE, LARGE_ROCK, SALT, MALACHITE],
	[PEBBLES, LARGE_ROCK, PYRITE, QUARTZ],
	[OBSIDIAN, OBSIDIAN, SULFUR, LARGE_ROCK],
]

var world_seed: int
var continent_count: int
var _continents: PackedFloat32Array
var _climate: PackedFloat32Array  # moisture; read at other offsets for temperature and geology
var _ragged := 0.1  # how much detail changes the coast
var _rivers: PackedByteArray  # for each tile its ground code + 1 where a river is, empty in the first shape
var _detail: PackedFloat32Array  # small shapes: coastlines, patches of soil, clearings
var _patches: PackedFloat32Array  # exposed stone; the same as the detail before the third shape
var _bare := 0.92  # stone is exposed where the patches are above this


func _init(seed_value: int, shape := NEWEST_SHAPE) -> void:
	world_seed = seed_value
	_detail = _noise_map(hash(Vector2i(seed_value, -2)), DETAIL_SIZE, 0.03, 2)
	_patches = _detail
	if shape > 2:
		_patches = _noise_map(hash(Vector2i(seed_value, -3)), DETAIL_SIZE, 0.015, 2)
		_bare = 0.9
	# A seed that gives too few or too many continents tries again; the same seed always ends the same way.
	for attempt in 100:
		if shape == 1:
			_continents = _noise_map(hash(Vector2i(seed_value, attempt)), MAP, 0.055, 4)
		else:
			_ragged = 0.06
			_continents = _noise_map(hash(Vector2i(seed_value, attempt)), MAP, 0.03, 3)
			if not _even_out():
				continue
		continent_count = _count_continents()
		if shape > 1 or (continent_count >= MIN_CONTINENTS and continent_count <= MAX_CONTINENTS):
			break
	if shape > 1:
		_make_rivers()
	_climate = _noise_map(hash(Vector2i(seed_value, -1)), MAP, 0.021 if shape > 2 else 0.035, 2)


# Seamless noise, spread evenly over 0..1. That makes every limit below a share of the world:
# land is where the continent map is above 0.6, so it always covers 40%.
func _noise_map(noise_seed: int, size: int, frequency: float, octaves: int) -> PackedFloat32Array:
	var noise := FastNoiseLite.new()
	noise.seed = noise_seed
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	var bytes := noise.get_seamless_image(size, size, false, false, 0.25).get_data()
	var counts := PackedInt32Array()
	counts.resize(256)
	for value in bytes:
		counts[value] += 1
	var share := PackedFloat32Array()
	share.resize(256)
	var below := 0
	for value in 256:
		share[value] = (below + counts[value] * 0.5) / bytes.size()
		below += counts[value]
	var map := PackedFloat32Array()
	map.resize(bytes.size())
	for i in bytes.size():
		map[i] = share[bytes[i]]
	return map


func _count_continents() -> int:
	var seen := PackedByteArray()  # ocean counts as seen
	for i in MAP * MAP:
		seen.append(int(_land_at(i % MAP * CELL, i / MAP * CELL) < 0.0))
	var count := 0
	for start in MAP * MAP:
		if seen[start]:
			continue
		seen[start] = 1
		var land := PackedInt32Array([start])
		var next := 0
		while next < land.size():
			var x := land[next] % MAP
			var y := land[next] / MAP
			next += 1
			for i in [y * MAP + (x + 1) % MAP, y * MAP + (x + MAP - 1) % MAP, (y + 1) % MAP * MAP + x, (y + MAP - 1) % MAP * MAP + x]:
				if not seen[i]:
					seen[i] = 1
					land.append(i)
		if land.size() >= CONTINENT_CELLS:
			count += 1
	return count


# One ocean without specks of land or lakes, that gets deeper evenly from the coast on.
# The continent map becomes the distance to the coast, in cells. False when there are too few or too many continents.
func _even_out() -> bool:
	var land := PackedByteArray()
	for value in _continents:
		land.append(int(value >= OCEAN))
	var pieces := _pieces(land)
	var ocean := 0
	var continents := 0
	for piece in pieces:
		if not land[piece[0]]:
			ocean = maxi(ocean, piece.size())
		elif piece.size() >= CONTINENT_CELLS:
			continents += 1
	for piece in pieces:
		var is_land := land[piece[0]] == 1
		if piece.size() < (ISLAND_CELLS if is_land else ocean):
			for i in piece:
				land[i] = int(not is_land)
				_continents[i] = OCEAN + (-0.01 if is_land else 0.01)

	if continents < MIN_BIG_CONTINENTS or continents > MAX_BIG_CONTINENTS:
		return false

	var distance := PackedFloat32Array()
	distance.resize(MAP * MAP)
	distance.fill(MAP)
	for i in MAP * MAP:
		for side in SIDES:
			var next := _beside(i, side)
			if land[next] != land[i]:  # the coast is between them, closer to the one that is nearer to its height
				var height := absf(_continents[i] - OCEAN) + 0.001
				distance[i] = minf(distance[i], height / (height + absf(_continents[next] - OCEAN) + 0.001))
	# Over the map from both ends; twice, because it goes on past the edges.
	for i in range(MAP * MAP * 2) + range(MAP * MAP * 2 - 1, -1, -1):
		var at: int = i % (MAP * MAP)
		var least := distance[at]
		for side in SIDES:
			least = minf(least, distance[_beside(at, side)] + 1.0)
		for corner in CORNERS:
			least = minf(least, distance[_beside(at, corner)] + 1.414)
		distance[at] = least
	for i in MAP * MAP:
		_continents[i] = OCEAN + distance[i] * SLOPE * (1 if land[i] else -1)
	return true


# All connected areas of land and of water, as cells.
func _pieces(land: PackedByteArray) -> Array[PackedInt32Array]:
	var pieces: Array[PackedInt32Array] = []
	var seen := PackedByteArray()
	seen.resize(land.size())
	for start in land.size():
		if seen[start]:
			continue
		seen[start] = 1
		var piece := PackedInt32Array([start])
		var next := 0
		while next < piece.size():
			for side in SIDES:
				var i := _beside(piece[next], side)
				if not seen[i] and land[i] == land[start]:
					seen[i] = 1
					piece.append(i)
			next += 1
		pieces.append(piece)
	return pieces


func _beside(cell: int, offset: Vector2i) -> int:
	return posmod(cell / MAP + offset.y, MAP) * MAP + posmod(cell % MAP + offset.x, MAP)


# Every cell on land knows the easiest way to the sea. Rivers follow it, so they always arrive there and flow together.
func _make_rivers() -> void:
	var down := PackedInt32Array()  # the next cell on the way to the sea
	down.resize(MAP * MAP)
	down.fill(-1)
	var costs := PackedInt32Array()
	costs.resize(MAP * MAP)
	costs.fill(1 << 30)
	var open := PackedInt64Array()  # sorted, the lowest cost at the end
	var inland := PackedInt32Array()
	var land := 0
	for i in MAP * MAP:
		var height := (_continents[i] - OCEAN) / SLOPE
		land += int(height > 0.0)
		if height < -1.5:
			costs[i] = 0
			if height > -3.5:
				open.append(-i - 1)
		elif height >= RIVER_INLAND:
			inland.append(i)
	open.sort()
	while open:
		var key := -open[-1] - 1
		open.resize(open.size() - 1)
		var at := int(key & 0xFFFF)
		if key >> 16 > costs[at]:
			continue
		for way in SIDES + CORNERS:
			var next := _beside(at, way)
			# Uneven, so rivers bend.
			var cost := costs[at] + (10 if way.x == 0 or way.y == 0 else 14) * (1 + _random(next, 0) % 9)
			if cost < costs[next]:
				costs[next] = cost
				down[next] = at
				var entry := -((cost << 16) | next) - 1
				open.insert(open.bsearch(entry), entry)

	# From far inland first, so there are long ones.
	var order := []
	for cell in inland:
		order.append([-_continents[cell] / SLOPE + _random(cell, 1) % 1000 * 0.004, cell])
	order.sort()
	var starts: Array[int] = []
	for entry in order:
		var cell: int = entry[1]
		if starts.size() >= land / RIVER_CELLS:
			break
		if starts.all(func(other): return _cells_between(cell, other) >= RIVER_APART):
			starts.append(cell)
	var flow := {}  # cell -> how much water comes through, it gets more on the way
	var above := {}  # cell -> the one the most water comes from
	for start in starts:
		var cell := start
		var amount := 1.0
		while cell >= 0:
			flow[cell] = flow.get(cell, 0.0) + amount
			amount += 0.3
			cell = down[cell]
	for cell: int in flow:
		var next := down[cell]
		if next >= 0 and (not above.has(next) or flow[cell] > flow[above[next]]):
			above[next] = cell

	_rivers.resize(SIZE * SIZE)
	for cell: int in flow:
		var next := down[cell]
		if next < 0:
			continue
		var from := _river_point(cell)
		var to := from + _way_between(cell, next)
		var before := from + (_way_between(cell, above[cell]) if above.has(cell) else from - to)
		var after := to + (_way_between(next, down[next]) if down[next] >= 0 else to - from)
		var steps := ceili(from.distance_to(to))
		for i in steps:
			var part := float(i) / steps
			_dig_river(from.cubic_interpolate(to, before, after, part), lerpf(_river_width(flow[cell]), _river_width(flow[next]), part))


func _random(cell: int, salt: int) -> int:
	return hash(Vector3i(cell, salt, world_seed)) & 0xFFFF


func _cells_between(a: int, b: int) -> float:
	var x := absi(a % MAP - b % MAP)
	var y := absi(a / MAP - b / MAP)
	return Vector2(mini(x, MAP - x), mini(y, MAP - y)).length()


# Somewhere in the cell, in tiles.
func _river_point(cell: int) -> Vector2:
	return Vector2(cell % MAP, cell / MAP) * CELL + Vector2(_random(cell, 2) % 11 - 5, _random(cell, 3) % 11 - 5)


# From the point in one cell to that in the next, also over the edge of the world.
func _way_between(cell: int, next: int) -> Vector2:
	var way := _river_point(next) - _river_point(cell)
	return Vector2(wrapf(way.x, -SIZE / 2.0, SIZE / 2.0), wrapf(way.y, -SIZE / 2.0, SIZE / 2.0))


func _river_width(water: float) -> float:
	return minf(RIVER_WIDTH[0] + (water - 1.0) * 0.35, RIVER_WIDTH[1])


# Deeper in the middle, so its blue shows where it goes.
func _dig_river(middle: Vector2, width: float) -> void:
	var reach := ceili(width)
	var tile := Vector2i(middle.round())
	for y in range(tile.y - reach, tile.y + reach + 1):
		for x in range(tile.x - reach, tile.x + reach + 1):
			var away := Vector2(x, y).distance_to(middle)
			if away <= width:
				var i := posmod(y, SIZE) * SIZE + posmod(x, SIZE)
				_rivers[i] = maxi(_rivers[i], (MEDIUM if away < width - 1.4 else SHALLOW) + 1)


# Coarse map value at a tile, blended between the nearest points. Offsets may be any positive number.
func _sample(map: PackedFloat32Array, x: int, y: int) -> float:
	var x0 := x / CELL % MAP
	var y0 := y / CELL % MAP * MAP
	var x1 := (x0 + 1) % MAP
	var y1 := (y0 + MAP) % (MAP * MAP)
	var fx := (x % CELL) / float(CELL)
	return lerpf(lerpf(map[y0 + x0], map[y0 + x1], fx), lerpf(map[y1 + x0], map[y1 + x1], fx), (y % CELL) / float(CELL))


func _detail_at(x: int, y: int) -> float:
	return _detail[y % DETAIL_SIZE * DETAIL_SIZE + x % DETAIL_SIZE]


# How far above the coast the continent map is, negative in the ocean. Detail makes the coast ragged.
func _land_at(x: int, y: int) -> float:
	return _sample(_continents, x, y) + (_detail_at(x, y) - 0.5) * _ragged - OCEAN


# Geological regions: large areas that share one type of stone. Each type gets a fifth of the world.
func _stone_type(x: int, y: int) -> int:
	var a := _sample(_climate, x + 480, y + 1120)
	if a > 0.8:
		return Stone.BASALT
	var b := _sample(_climate, x + 1360, y + 640)
	if a > 0.4:
		return Stone.GRANITE if b > 0.5 else Stone.SLATE
	return Stone.LIMESTONE if b > 0.5 else Stone.SANDSTONE


func _soil_type(stone: int, biome: int) -> int:
	if stone == Stone.BASALT:
		return Soil.VOLCANIC
	if stone == Stone.LIMESTONE:
		return Soil.CHALKY
	var wet := biome % 3 == 2
	match biome / 3:
		0: return Soil.PEAT if wet else Soil.DARK
		1: return Soil.PEAT if wet else Soil.DARK
		2: return Soil.CLAY if wet else Soil.FERTILE
	return Soil.CLAY if wet else Soil.RED


# Whether there is ocean at a distance in any of the 8 directions.
func _near_ocean(x: int, y: int, distance: int) -> bool:
	for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if _land_at((x + step.x * distance + SIZE) % SIZE, (y + step.y * distance + SIZE) % SIZE) < 0.0:
			return true
	var diagonal := ceili(distance * 0.7)
	for step: Vector2i in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		if _land_at((x + step.x * diagonal + SIZE) % SIZE, (y + step.y * diagonal + SIZE) % SIZE) < 0.0:
			return true
	return false


## Tile at a position inside the world: x = ground code, y = exposed stone code or NONE, z = biome or -1 for ocean and beach.
func get_tile(x: int, y: int) -> Vector3i:
	return _clean(_raw_tile(x, y), _raw_tile((x + SIZE - 1) % SIZE, y), _raw_tile((x + 1) % SIZE, y),
			_raw_tile(x, (y + SIZE - 1) % SIZE), _raw_tile(x, (y + 1) % SIZE))


# Scraps and strips one tile wide look odd with rounded edges, so they take over what is next to them.
static func _clean(tile: Vector3i, left: Vector3i, right: Vector3i, up: Vector3i, down: Vector3i) -> Vector3i:
	var result := tile
	if left.x != tile.x and right.x != tile.x:
		result = Vector3i(left.x, tile.y, left.z)
	elif up.x != tile.x and down.x != tile.x:
		result = Vector3i(up.x, tile.y, up.z)
	if left.y != tile.y and right.y != tile.y:
		result.y = left.y
	elif up.y != tile.y and down.y != tile.y:
		result.y = up.y
	if result.z < 0:
		result.y = NONE  # no exposed stone on beaches and in the ocean
	return result


func _raw_tile(x: int, y: int) -> Vector3i:
	var detail := _detail_at(x, y)
	var land := _land_at(x, y)
	if land < 0.0:
		return Vector3i(SHALLOW if land > -0.06 else MEDIUM if land > -0.17 else DEEP, NONE, -1)
	if _rivers and _rivers[y * SIZE + x]:
		return Vector3i(_rivers[y * SIZE + x] - 1, NONE, -1)

	# Cold at the top and bottom edge, which are the same place, and hot in the middle.
	var temperature := 1.0 - absf(2.0 * y / SIZE - 1.0) + (_sample(_climate, x + 1024, y + 400) - 0.5) * 0.25
	# Beaches are measured in tiles from the water, so they are equally wide on flat and steep coasts.
	if land < 0.02 or (land < 0.15 and _near_ocean(x, y, 5)):
		if _near_ocean(x, y, 1) or _near_ocean(x, y, 2):
			return Vector3i(SAND + (Sand.WET_WHITE if temperature > 0.75 else Sand.WET), NONE, -1)
		return Vector3i(SAND + (Sand.WHITE if temperature > 0.75 else Sand.NORMAL), NONE, -1)

	var ragged := (detail - 0.5) * 0.06  # keeps biome borders from being smooth curves
	var moisture := _sample(_climate, x, y) + ragged
	var biome := clampi(int((temperature + ragged) * 4), 0, 3) * 3 + clampi(int(moisture * 3), 0, 2)
	var stone := _stone_type(x, y)
	var soil := _soil_type(stone, biome)
	if (biome == PLAINS or biome == SAVANNA) and _sample(_climate, x + 800, y + 1700) + ragged > 0.55:
		biome = FOREST if biome == PLAINS else SAVANNA_FOREST
	var ground: int = BIOMES[biome].ground
	if biome == DESERT:
		if stone == Stone.SANDSTONE or stone == Stone.SLATE:
			ground = SAND + Sand.RED
	elif _detail_at(x + 171, y + 293) > 0.88:
		ground = SOIL + soil
	return Vector3i(ground, STONE + stone if _patches[(y + 97) % DETAIL_SIZE * DETAIL_SIZE + (x + 389) % DETAIL_SIZE] > _bare else NONE, biome)


## Plant, tree, rock or ore standing on a tile, or x = -1 for nothing. Nothing else stands on the tiles of a big rock.
func get_object(x: int, y: int, tile: Vector3i) -> Vector3i:
	var object := _raw_object(x, y, tile)
	if object.x < 0:
		return object
	if object.x in BIG:
		return object if _has_space(x, y) else Vector3i(-1, 0, 0)
	for from in [Vector2i(x - 1, y), Vector2i(x, y + 1), Vector2i(x - 1, y + 1)]:
		if _raw_at(from.x, from.y).x in BIG and _has_space(from.x, from.y):
			return Vector3i(-1, 0, 0)
	return object


# A big rock needs land below all of it. Trees stay, and so does the one of two rocks that comes first.
func _has_space(x: int, y: int) -> bool:
	for part in [Vector2i(x + 1, y), Vector2i(x, y - 1), Vector2i(x + 1, y - 1)]:
		if get_tile(posmod(part.x, SIZE), posmod(part.y, SIZE)).z < 0 or _raw_at(part.x, part.y).x in range(0, 6):
			return false
	return not [Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)].any(func(offset): return _raw_at(x + offset.x, y + offset.y).x in BIG)


func _raw_at(x: int, y: int) -> Vector3i:
	x = posmod(x, SIZE)
	y = posmod(y, SIZE)
	return _raw_object(x, y, get_tile(x, y))


func _raw_object(x: int, y: int, tile: Vector3i) -> Vector3i:
	if tile.z < 0:
		return Vector3i(-1, 0, 0)
	var roll := hash(Vector3i(x, y, world_seed))
	var chance := roll & 1023
	if tile.y != NONE:
		return _pick(STONE_OBJECTS[tile.y - STONE], roll) if chance < 90 else Vector3i(-1, 0, 0)
	var biome: Dictionary = BIOMES[tile.z]
	# One possible tree per 4x4 block, never on its last row or column, keeps trunks apart.
	var block := hash(Vector3i(x / 4, y / 4, world_seed + 1))
	if x % 4 == block % 3 and y % 4 == (block >> 4) % 3 and (block >> 8 & 255) < biome.trees:
		if _detail_at(x + 67, y + 431) > 0.2:  # the rest are clearings
			return _pick(biome.tree_types, block >> 6)
	if chance < biome.plants:
		return _pick(biome.plant_types, roll)
	if tile.x >= GRASS and chance < biome.plants + LOOSE_STONES:
		return _pick([FLINT, PEBBLES], roll)
	return Vector3i(-1, 0, 0)


func _pick(types: Array, roll: int) -> Vector3i:
	var variants: Array = types[(roll >> 10) % types.size()]
	return variants[(roll >> 16) % variants.size()]


## Everything needed to show a chunk, as tile map data: LAYERS ground layers, then the objects.
## Empty layers are empty arrays. Safe to call from any thread.
func build_chunk(chunk: Vector2i) -> Array[PackedByteArray]:
	# Drawn tiles touch the painted tile above and to the left as well, so one extra row and column is needed.
	var left := chunk.x * CHUNK + SIZE - 1
	var top := chunk.y * CHUNK + SIZE - 1
	const WIDTH := CHUNK + 1
	const RAW := WIDTH + 2  # and cleaning up looks one tile further on every side
	var raw: Array[Vector3i] = []
	for row in RAW:
		for column in RAW:
			raw.append(_raw_tile((left + column - 1) % SIZE, (top + row - 1) % SIZE))
	var ground := PackedInt32Array()
	var stone := PackedInt32Array()
	ground.resize(WIDTH * WIDTH)
	stone.resize(WIDTH * WIDTH)
	var layers: Array[PackedInt32Array] = []
	for i in LAYERS + 1:
		layers.append(PackedInt32Array())
	for row in WIDTH:
		for column in WIDTH:
			var x := (left + column) % SIZE
			var y := (top + row) % SIZE
			var i := (row + 1) * RAW + column + 1
			var tile := _clean(raw[i], raw[i - 1], raw[i + 1], raw[i - RAW], raw[i + RAW])
			ground[row * WIDTH + column] = tile.x
			stone[row * WIDTH + column] = tile.y
			if row > 0 and column > 0:
				var object := get_object(x, y, tile)
				if object.x >= 0:
					_add(layers[LAYERS], column - 1, row - 1, object.x, object.y, object.z)
	_add_edges(layers, ground, 0)
	_add_edges(layers, stone, 4)  # stone is drawn on land layers 5 to 8, which become 9 to 12
	var data: Array[PackedByteArray] = []
	for layer in layers:
		data.append(PackedByteArray() if layer.is_empty() else PackedByteArray([0, 0]) + layer.to_byte_array())
	return data


func _add_edges(layers: Array[PackedInt32Array], cells: PackedInt32Array, first_layer: int) -> void:
	const WIDTH := CHUNK + 1
	var known := {}  # most corners repeat, so work each combination out once
	for y in CHUNK:
		for x in CHUNK:
			var i := y * WIDTH + x
			var key := cells[i] | cells[i + 1] << 8 | cells[i + WIDTH] << 16 | cells[i + WIDTH + 1] << 24
			if not known.has(key):
				known[key] = Ground.edge_tiles([cells[i], cells[i + 1], cells[i + WIDTH], cells[i + WIDTH + 1]].map(
						func(code): return -1 if code == NONE else code))
			for tile: Vector4i in known[key]:
				_add(layers[first_layer + tile.x], x, y, tile.y, tile.z, tile.w)


# One cell in Godot's tile map format: x, y, source, atlas x, atlas y, alternative; 16 bits each.
func _add(layer: PackedInt32Array, x: int, y: int, source: int, atlas_x: int, atlas_y: int) -> void:
	layer.append(x | y << 16)
	layer.append(source | atlas_x << 16)
	layer.append(atlas_y)


## A free grass tile to start on, on the plains if there are any.
func find_spawn() -> Vector2i:
	var fallback := Vector2i(-1, -1)
	for i in 5000:
		var cell := Vector2i(hash(Vector3i(i, 0, world_seed)) % SIZE, hash(Vector3i(i, 1, world_seed)) % SIZE)
		var tile := get_tile(cell.x, cell.y)
		if tile.x < GRASS or tile.y != NONE or get_object(cell.x, cell.y, tile).x >= 0:
			continue
		if tile.z == PLAINS:
			return cell
		if fallback.x < 0:
			fallback = cell
	return fallback
