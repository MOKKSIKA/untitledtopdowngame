extends Node2D
## Shows the generated world around a target, one chunk at a time.

const Generator := preload("res://world/world_generator.gd")
const Ground := preload("res://world/ground.gd")
const Objects := preload("res://world/objects.gd")
const Shadows := preload("res://world/shadows.gd")
const GROUND_TILES := preload("res://world/ground_tiles.tres")
const OBJECT_TILES := preload("res://world/object_tiles.tres")
const TILE := 16
const CHUNK_PIXELS := Generator.CHUNK * TILE
const CHUNKS := Generator.SIZE / Generator.CHUNK  # around the world
const RADIUS := 1  # chunks shown on each side of the target's own
const CACHE_LIMIT := 256  # chunks
const WET_TIME := 600.0  # seconds of play until watered farmland is dry again
const STAGE_TIME := 120.0  # seconds on wet farmland for each stage of a crop
const STAGES := 4  # until it is ripe
const FARMLAND := 6  # source in the tile set: dry, then wet
const REGROW_TIME := 600.0  # seconds of play until a broken plant or tree is back

const DOOR := Rect2(-10, -20, 20, 21)  # from the middle of the tile a house stands on
const WIDE_DOOR := -16  # pixels, it is further left in the wide houses
const RUSTLES := [
	preload("res://assets/audio/sound effects/hits/leaves1.wav"),
	preload("res://assets/audio/sound effects/hits/leaves2.wav"),
	preload("res://assets/audio/sound effects/hits/leaves3.wav"),
	preload("res://assets/audio/sound effects/hits/leaves4.wav"),
]
const RUSTLE_VOLUME := -14.0  # decibels
const RUSTLE_PAUSE := 0.25  # seconds at least between two, in a field of flax they would pile up

enum {STUMP = 1, CRAFTING = 2, EMPTY = 3}

@export var target: Node2D

var generator: Generator
var shadows := Shadows.new()
var rustle := AudioStreamPlayer.new()
var hidden_away := false:  # while she is inside a house. The game goes on out here.
	set(value):
		hidden_away = value
		for chunk in shown:
			_hide_away(shown[chunk])
var shown := {}  # chunk position -> node. Positions keep counting past the edge of the world.
var cache := {}  # chunk position inside the world -> tile map data, least recently used first
var picked := {}  # tile inside the world whose object was broken -> clock time when it grows back, INF for never
var stumps := {}  # tile inside the world -> STUMP or CRAFTING for broken trees, EMPTY for berry bushes
var dug := {}  # tile inside the world -> true
var fields := {}  # tile inside the world that was hoed -> clock time when it is dry again, 0 while it is dry
var crops := {}  # tile inside the world -> seconds the flax on it has grown
var grown_at := 0.0  # clock time up to which that is counted
var codes := {}  # tile inside the world -> its ground and stone, looked up around dug tiles
var buildings := {}  # tile inside the world -> index in Objects.BUILDINGS
var moving := Vector2i(-1, -1)  # tile in buildings of the house she is moving, it is not in its own way
var occupied := {}  # tile inside the world -> true, where a crate stands
var damaged := {}  # tile inside the world -> damage so far, forgotten when leaving the world
var clock := 0.0  # seconds played in this world
var building := {}  # chunk position inside the world -> {task, data}


func start(world_seed: int, shape := Generator.NEWEST_SHAPE) -> void:
	generator = Generator.new(world_seed, shape)
	add_child(shadows)
	shadows.follow(target)
	rustle.volume_db = RUSTLE_VOLUME
	rustle.max_polyphony = 2
	add_child(rustle)


## Shows everything around the target at once instead of spread over frames.
func load_now() -> void:
	_update(true)


func _process(delta: float) -> void:
	if not generator:
		return
	_update(false)
	clock += delta
	var is_new_second := int(clock) != int(clock - delta)  # often enough for what grows
	if is_new_second:
		_grow()
		_dry()
	if hidden_away:
		return
	if is_new_second:
		_regrow()
	for chunk in shown:
		var objects: Objects = shown[chunk].get_node_or_null("Objects")
		if objects:
			var feet: Vector2 = target.position - shown[chunk].position
			objects.fade_over(feet, delta)
			objects.shake_near(feet, delta)


## The resource drawn at a point that the player can reach: {type, chunk, cell}, or empty.
func find_target(point: Vector2, reach: float) -> Dictionary:
	var best := {}
	var front := -INF
	for chunk in shown:
		var objects: Objects = shown[chunk].get_node_or_null("Objects")
		var origin: Vector2 = shown[chunk].position
		if objects and Rect2(origin, Vector2(CHUNK_PIXELS, CHUNK_PIXELS)).grow(reach).has_point(target.position):
			var cell = objects.cell_at(point - origin, target.position - origin, reach)
			if cell != null and origin.y + objects.roots(cell).y > front:
				front = origin.y + objects.roots(cell).y
				best = {type = objects.type_of(cell), chunk = chunk, cell = cell}
	return best


## The door of a house if it is drawn at a point. The building comes from find_target.
func find_door(building_item: Dictionary, point: Vector2) -> Dictionary:
	var item := building_item.merged({type = "door"}, true)
	return item if target_rect(item).has_point(point) else {}


## The tile under a point if it can be dug up: grass, soil or dry sand with nothing on it. Or hoed: only grass and soil.
func find_ground(point: Vector2, reach: float, hoed := false) -> Dictionary:
	var place := Vector2i((point / TILE).floor())
	var chunk := Vector2i((Vector2(place) / Generator.CHUNK).floor())
	var item := {type = "ground", chunk = chunk, cell = place - chunk * Generator.CHUNK}
	if not shown.has(chunk) or foot_of(item).distance_to(target.position) > reach:
		return {}
	var tile := tile_of(item)
	var code := _code_at(tile)
	if dug.has(tile) or code.y != Generator.NONE or code.x < Generator.SOIL or _is_wet(code.x):
		return {}
	if shown[chunk].get_node("Objects").get_cell_source_id(item.cell) >= 0 or _is_built_on(tile):
		return {}
	if hoed:
		if fields.has(tile) or (code.x >= Generator.SAND and code.x < Generator.GRASS):
			return {}
		item.hoed = true
	return item


func target_rect(item: Dictionary) -> Rect2:
	if item.type == "ground":
		return Rect2(shown[item.chunk].position + Vector2(item.cell) * TILE, Vector2(TILE, TILE))
	if item.type == "door":
		var door := DOOR
		if shown[item.chunk].get_node("Objects").get_cell_atlas_coords(item.cell).x == 15:
			door.position.x += WIDE_DOOR
		door.position += shown[item.chunk].position + (Vector2(item.cell) + Vector2(0.5, 0.5)) * TILE
		return door
	var rect: Rect2 = shown[item.chunk].get_node("Objects").picture_rect(item.cell)
	rect.position += shown[item.chunk].position
	return rect


## Where it stands on the ground.
func foot_of(item: Dictionary) -> Vector2:
	if item.type == "ground":
		return target_rect(item).get_center()
	if item.type == "door":
		return Vector2(target_rect(item).get_center().x, target_rect(item).end.y)
	return shown[item.chunk].position + shown[item.chunk].get_node("Objects").foot(item.cell)


## Adds to the damage of a resource and returns its total. An amount of 0 only looks it up.
func damage(item: Dictionary, amount: int) -> int:
	var tile := tile_of(item)
	if amount > 0:
		damaged[tile] = damaged.get(tile, 0) + amount
		if item.type != "ground":
			shown[item.chunk].get_node("Objects").shake(item.cell, _away(item))
	return damaged.get(tile, 0)


func is_stone(item: Dictionary) -> bool:
	return shown[item.chunk].get_node("Objects").get_cell_source_id(item.cell) in Objects.STONES


func remove(item: Dictionary) -> void:
	var tile := tile_of(item)
	var objects: Objects = shown[item.chunk].get_node("Objects")
	var source := objects.get_cell_source_id(item.cell)
	damaged.erase(tile)
	if crops.erase(tile):
		objects.break_cell(item.cell)
		return
	if item.has("hoed"):
		fields[tile] = 0.0
		_draw_field(tile)
		return
	if item.type == "ground":
		if fields.erase(tile):
			_draw_field(tile)
		dug[tile] = true
		for chunk in shown:
			_draw_dug(chunk, [tile])
		return
	if item.type != "stump":  # a tree already started growing back when it fell
		picked[tile] = clock + REGROW_TIME if source <= Objects.LAST_PLANT or stumps.has(tile) else INF
	if Objects.STUMPS.has(source) and not stumps.has(tile):
		stumps[tile] = STUMP
		objects.fell(item.cell, _away(item))
	else:
		stumps.erase(tile)
		objects.break_cell(item.cell)


## Removes something without breaking it, it never comes back.
func take_away(item: Dictionary) -> void:
	picked[tile_of(item)] = INF
	damaged.erase(tile_of(item))
	shown[item.chunk].get_node("Objects").put(item.cell, Vector3i(-1, -1, -1))


## Turns a stump into a crafting stump. It stays one, so no tree grows back.
func make_crafting(item: Dictionary) -> void:
	var tile := tile_of(item)
	var objects: Objects = shown[item.chunk].get_node("Objects")
	stumps[tile] = CRAFTING
	picked[tile] = INF
	damaged.erase(tile)
	objects.put(item.cell, Objects.CRAFTING_STUMP)
	objects.shake(item.cell, _away(item))


## Before anything was dug. The tile is inside the world.
func natural_code(tile: Vector2i) -> Vector2i:
	if not codes.has(tile):
		var made := generator.get_tile(tile.x, tile.y)
		codes[tile] = Vector2i(made.x, made.y)
	return codes[tile]


# What the ground is, and the exposed stone on it. Digging uncovers wet sand under sand, a darker kind of the same soil, and clay soil under grass.
func _code_at(tile: Vector2i) -> Vector2i:
	var code := natural_code(tile)
	if not dug.has(tile):
		return code
	if code.x >= Generator.SAND and code.x < Generator.STONE:
		return Vector2i(code.x if _is_wet(code.x) else code.x + 1, Generator.NONE)  # each dry sand has its own wet one
	if code.x >= Generator.SOIL and code.x < Generator.SAND:
		return Vector2i(code.x - Generator.SOIL + Generator.DUG_SOIL, Generator.NONE)
	return Vector2i(Generator.SOIL + Generator.Soil.CLAY, Generator.NONE)


func _is_wet(code: int) -> bool:
	return code in [Ground.WET_SAND, Generator.SAND + Generator.Sand.WET_RED, Generator.SAND + Generator.Sand.WET_WHITE]


# Draws the ground of a chunk again around dug tiles. A drawn tile lies where four tiles meet, see ground.gd.
func _draw_dug(chunk: Vector2i, tiles: Array) -> void:
	var cells := {}
	for tile in tiles:
		for offset in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			var cell: Vector2i = (tile + offset) % Generator.SIZE
			if cell / Generator.CHUNK == _wrap(chunk):
				cells[cell] = true
	var layers: Array[Node] = shown[chunk].get_node("Ground").get_children()
	for cell in cells:
		var ground := []
		var stone := []
		for offset in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
			var code := _code_at((cell + offset + Vector2i.ONE * Generator.SIZE) % Generator.SIZE)
			ground.append(code.x)
			stone.append(-1 if code.y == Generator.NONE else code.y)
		for layer in layers:
			layer.erase_cell(cell % Generator.CHUNK)
		for tile in Ground.edge_tiles(ground):
			layers[tile.x].set_cell(cell % Generator.CHUNK, tile.y, Vector2i(tile.z, tile.w))
		for tile in Ground.edge_tiles(stone):
			layers[tile.x + 4].set_cell(cell % Generator.CHUNK, tile.y, Vector2i(tile.z, tile.w))


func _draw_field(tile: Vector2i) -> void:
	for chunk in shown:
		if _wrap(chunk) == tile / Generator.CHUNK:
			var layer: TileMapLayer = shown[chunk].get_node("Fields")
			if fields.has(tile):
				layer.set_cell(tile % Generator.CHUNK, FARMLAND, Vector2i(int(fields[tile] > 0), 0))
			else:
				layer.erase_cell(tile % Generator.CHUNK)


## On farmland with nothing on it, see is_free.
func plant(tile: Vector2i) -> void:
	crops[inside(tile)] = 0.0
	_draw_crop(inside(tile))


func _draw_crop(tile: Vector2i) -> void:
	var stage := _stage(tile)
	for chunk in shown:
		if _wrap(chunk) == tile / Generator.CHUNK:
			shown[chunk].get_node("Objects").put(tile % Generator.CHUNK, Vector3i(Objects.CROP, stage, 0) if stage < STAGES else Vector3i(Objects.FLAX, (tile.x + tile.y * 2) % 3, 0))


func _stage(tile: Vector2i) -> int:
	return mini(int(crops[tile] / STAGE_TIME), STAGES)


# Only while the ground is wet.
func _grow() -> void:
	for tile in crops:
		var last := _stage(tile)
		crops[tile] += maxf(minf(clock, fields[tile]) - grown_at, 0.0)
		if _stage(tile) != last:
			_draw_crop(tile)
	grown_at = clock


## Waters the farmland on a tile and right around it.
func water(tile: Vector2i) -> void:
	for y in range(-1, 2):
		for x in range(-1, 2):
			var spot := inside(tile + Vector2i(x, y))
			if fields.has(spot):
				fields[spot] = clock + WET_TIME
				_draw_field(spot)


## What walking sounds like there, see STEPS in player.gd.
func step_sound_at(point: Vector2) -> String:
	var tile := Vector2i((point / TILE).floor())
	var code := _code_at(inside(tile))
	if code.y != Generator.NONE or fields.has(inside(tile)):
		return "soil"  # stone has no sound of its own yet
	if code.x >= Generator.SAND and code.x < Generator.STONE:
		return "sand"
	return "grass" if code.x < Generator.SOIL or code.x >= Generator.GRASS and code.x < Generator.DUG_SOIL else "soil"


## Tiles under a building that stands on a tile: its walls are 3 deep, and 3, 5 or 9 wide.
func footprint(kind: int, tile: Vector2i) -> Rect2i:
	var half := 1 if kind >= Objects.HUTS else 4 if Objects.BUILDINGS[kind].y == 15 else 2
	return Rect2i(tile.x - half, tile.y - 2, half * 2 + 1, 3)


## The tile may be past the edge of the world, like the target's position.
func can_build(kind: int, tile: Vector2i) -> bool:
	var area := footprint(kind, tile)
	if Rect2(area.position * TILE, area.size * TILE).grow(8).has_point(target.position):
		return false
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if not is_free(Vector2i(x, y)):
				return false
	return true


## The world repeats: the tile that is saved for this one.
func inside(tile: Vector2i) -> Vector2i:
	return Vector2i(posmod(tile.x, Generator.SIZE), posmod(tile.y, Generator.SIZE))


## Whether something can be put on a tile, which may be past the edge of the world.
func is_free(tile: Vector2i, count_crates := true) -> bool:
	var chunk := Vector2i((Vector2(tile) / Generator.CHUNK).floor())
	if not shown.has(chunk):
		return false
	var saved := inside(tile)
	if (saved != moving and shown[chunk].get_node("Objects").get_cell_source_id(saved % Generator.CHUNK) >= 0) or _is_built_on(saved, count_crates):
		return false
	return natural_code(saved).x >= Generator.SOIL  # not on water


func build(kind: int, tile: Vector2i) -> void:
	var chunk := Vector2i((Vector2(tile) / Generator.CHUNK).floor())
	var cell := tile - chunk * Generator.CHUNK
	buildings[_wrap(chunk) * Generator.CHUNK + cell] = kind
	shown[chunk].get_node("Objects").put(cell, Objects.BUILDINGS[kind])
	var area := footprint(kind, tile)
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if fields.erase(inside(Vector2i(x, y))):
				_draw_field(inside(Vector2i(x, y)))


## Both are tiles of the shown world. What is inside moves along.
func move_building(from: Vector2i, to: Vector2i) -> void:
	var old := inside(from)
	var kind: int = buildings[old]
	buildings.erase(old)
	for chunk in shown:
		if _wrap(chunk) == old / Generator.CHUNK:
			shown[chunk].get_node("Objects").put(old % Generator.CHUNK, Vector3i(-1, -1, -1))
	build(kind, to)
	for things in [get_parent().crates, get_parent().drops, get_parent().plans]:
		things.move_home(old, inside(to), Vector2(to - from) * TILE)
	if get_parent().room.last == old:
		get_parent().room.last = inside(to)


## Makes a sprite look like a building standing on a tile.
func show_building(sprite: Sprite2D, kind: int, tile: Vector2i) -> void:
	var look: Vector3i = Objects.BUILDINGS[kind]
	var source: TileSetAtlasSource = OBJECT_TILES.get_source(look.x)
	sprite.texture = source.texture
	sprite.region_enabled = true
	sprite.region_rect = source.get_tile_texture_region(Vector2i(look.y, look.z))
	sprite.position = (Vector2(tile) + Vector2(0.5, 0.5)) * TILE - Vector2(source.get_tile_data(Vector2i(look.y, look.z), 0).texture_origin)


func _is_built_on(tile: Vector2i, count_crates := true) -> bool:
	if count_crates and occupied.has(tile):
		return true
	for place in buildings:
		if place == moving:
			continue
		var area := footprint(buildings[place], place)
		# The shortest way around the world.
		var offset := (tile - area.position + Vector2i.ONE * Generator.SIZE) % Generator.SIZE
		if offset.x < area.size.x and offset.y < area.size.y:
			return true
	return false


## Leaves the bush without its berries, until they grow back.
func pick_berries(item: Dictionary) -> void:
	var tile := tile_of(item)
	var objects: Objects = shown[item.chunk].get_node("Objects")
	stumps[tile] = EMPTY
	picked[tile] = clock + REGROW_TIME
	objects.put(item.cell, _empty_bush(objects, item.cell))
	objects.shake(item.cell, _away(item))


func _empty_bush(objects: Objects, cell: Vector2i) -> Vector3i:
	return Vector3i(objects.get_cell_source_id(cell), objects.get_cell_atlas_coords(cell).x, 1)


# 1 if it stands to the right of the player, otherwise -1.
func _away(item: Dictionary) -> float:
	var objects: Objects = shown[item.chunk].get_node("Objects")
	return -1.0 if shown[item.chunk].position.x + objects.roots(item.cell).x < target.position.x else 1.0


func tile_of(item: Dictionary) -> Vector2i:
	return _wrap(item.chunk) * Generator.CHUNK + item.cell


func _dry() -> void:
	for tile in fields:
		if fields[tile] > 0 and fields[tile] <= clock:
			fields[tile] = 0.0
			_draw_field(tile)


func _regrow() -> void:
	for tile in picked.keys():
		if picked[tile] > clock or _is_built_on(tile) or dug.has(tile) or fields.has(tile):
			continue
		var home = null
		for chunk in shown:
			if _wrap(chunk) == tile / Generator.CHUNK:
				home = chunk
				break
		if home != null:
			var place: Vector2 = shown[home].position + (Vector2(tile % Generator.CHUNK) + Vector2(0.5, 0.8)) * TILE
			if place.distance_to(target.position) < 24.0:
				continue  # not on top of the player, a trunk is solid
		picked.erase(tile)
		stumps.erase(tile)
		damaged.erase(tile)
		var plant := object_at(tile)
		if home != null and plant.x >= 0:
			var objects: Objects = shown[home].get_node("Objects")
			objects.put(tile % Generator.CHUNK, plant)
			objects.shake(tile % Generator.CHUNK, 1.0)  # rustles instead of just popping up


## What the generator puts on a tile inside the world: source, atlas x, atlas y.
func object_at(tile: Vector2i) -> Vector3i:
	return generator.get_object(tile.x, tile.y, generator.get_tile(tile.x, tile.y))


func _exit_tree() -> void:
	for chunk in building:
		WorkerThreadPool.wait_for_task_completion(building[chunk].task)
	building.clear()


func _update(at_once: bool) -> void:
	var center := Vector2i((target.position / CHUNK_PIXELS).floor())
	for chunk in shown.keys():
		# One chunk of slack, so walking back and forth over a border does not reload anything.
		if maxi(absi(chunk.x - center.x), absi(chunk.y - center.y)) > RADIUS + 1:
			shown[chunk].queue_free()
			shown.erase(chunk)

	var missing: Array[Vector2i] = []
	for y in range(-RADIUS, RADIUS + 1):
		for x in range(-RADIUS, RADIUS + 1):
			if not shown.has(center + Vector2i(x, y)):
				missing.append(center + Vector2i(x, y))
				_build(_wrap(missing[-1]))

	for chunk in building.keys():
		if at_once or WorkerThreadPool.is_task_completed(building[chunk].task):
			WorkerThreadPool.wait_for_task_completion(building[chunk].task)
			cache[chunk] = building[chunk].data
			building.erase(chunk)
			if cache.size() > CACHE_LIMIT:
				cache.erase(cache.keys()[0])

	for chunk in missing:
		if cache.has(_wrap(chunk)):
			_show(chunk)
			if not at_once:
				return  # one per frame keeps the game smooth


func _wrap(chunk: Vector2i) -> Vector2i:
	return Vector2i(posmod(chunk.x, CHUNKS), posmod(chunk.y, CHUNKS))


func _build(chunk: Vector2i) -> void:
	if cache.has(chunk) or building.has(chunk):
		return
	var data: Array[PackedByteArray] = []
	building[chunk] = {data = data, task = WorkerThreadPool.add_task(func(): data.assign(generator.build_chunk(chunk)))}


func _show(chunk: Vector2i) -> void:
	var data: Array = cache[_wrap(chunk)]
	cache.erase(_wrap(chunk))  # back in as the most recently used
	cache[_wrap(chunk)] = data

	var node := Node2D.new()
	node.position = chunk * CHUNK_PIXELS
	node.y_sort_enabled = true
	var ground := Node2D.new()
	ground.name = "Ground"
	ground.z_index = -3  # below the farmland, also that of the next chunk, the shadows and everything that is sorted by height on screen
	node.add_child(ground)
	for i in Generator.LAYERS:
		var layer := TileMapLayer.new()  # also if it is empty, digging may need it
		layer.tile_set = GROUND_TILES
		if i == Ground.SURFACE:
			layer.material = Ground.WATER_SURFACE
		layer.position = Vector2(-TILE, -TILE) / 2
		layer.collision_enabled = false
		if not data[i].is_empty():
			layer.tile_map_data = data[i]
		ground.add_child(layer)
	var field := TileMapLayer.new()  # whole tiles, without the edges of the ground
	field.name = "Fields"
	field.tile_set = GROUND_TILES
	field.z_index = -2
	node.add_child(field)
	var objects := Objects.new()
	objects.name = "Objects"
	objects.tile_set = OBJECT_TILES
	objects.y_sort_enabled = true
	if not data[Generator.LAYERS].is_empty():
		objects.tile_map_data = data[Generator.LAYERS]
	if picked:
		for cell in objects.get_used_cells():
			var tile := _wrap(chunk) * Generator.CHUNK + cell
			if stumps.get(tile) == EMPTY:
				objects.put(cell, _empty_bush(objects, cell))
			elif stumps.has(tile):
				objects.put(cell, Objects.CRAFTING_STUMP if stumps[tile] == CRAFTING else Objects.STUMPS[objects.get_cell_source_id(cell)])
			elif picked.has(tile):
				objects.erase_cell(cell)
	if buildings or occupied:  # an older world can have new trees where a house already stands
		for cell in objects.get_used_cells():
			if _is_built_on(_wrap(chunk) * Generator.CHUNK + cell):
				objects.erase_cell(cell)
	for tile in buildings:
		if tile / Generator.CHUNK == _wrap(chunk):
			objects.put(tile % Generator.CHUNK, Objects.BUILDINGS[buildings[tile]])
	node.add_child(objects)
	add_child(node)
	objects.rustled.connect(_rustle)
	objects.shadow = shadows.add_objects(objects, node.position)
	node.tree_exiting.connect(objects.shadow.queue_free)
	shown[chunk] = node
	if hidden_away:
		_hide_away(node)
	_draw_dug(chunk, dug.keys())
	for tile in fields:
		if tile / Generator.CHUNK == _wrap(chunk):
			_draw_field(tile)
	for tile in crops:
		if tile / Generator.CHUNK == _wrap(chunk):
			_draw_crop(tile)


func _hide_away(chunk: Node2D) -> void:
	chunk.visible = not hidden_away
	chunk.get_node("Objects").shadow.visible = not hidden_away


func _rustle() -> void:
	if rustle.playing and rustle.get_playback_position() < RUSTLE_PAUSE:
		return
	rustle.stream = RUSTLES.pick_random()
	rustle.play()
