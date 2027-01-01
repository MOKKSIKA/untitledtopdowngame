extends TileMapLayer
## Trees, rocks and plants of one chunk. Whatever hides the player turns see-through,
## and shrubs shake and lose a few leaves when the player walks through them.

const OPACITY := 0.4
const FADE_TIME := 0.2  # seconds
const TILE := 16
# Reach of the largest sprites in object_tiles.tres, in tiles from the cell they stand on.
const TALLEST := 10
const WIDEST := 5

const SHAKE := preload("res://world/shake.gdshader")
const SHRUBS := [6, 7, 8, 9]  # sources in object_tiles.tres: blueberry, raspberry, flax, rye
const BERRIES := [6, 7]  # their second row is the same bush without berries
const FLAX := 8
const CROP := 27  # growing flax on farmland, its stages from left to right
const LAST_PLANT := 9  # sources up to here are plants, the rest are stone
const STUMPS := {  # source of a tree -> its stump: source, atlas x, atlas y
	0: Vector3i(0, 0, 6),
	1: Vector3i(1, 0, 5),
	2: Vector3i(2, 0, 5),
	3: Vector3i(3, 1, 8),
	4: Vector3i(4, 0, 3),
	28: Vector3i(2, 0, 5),  # a young pine
	5: Vector3i(21, 0, 0),  # not drawn, this is the foot of a willow's trunk
}
const CRAFTING_STUMP := Vector3i(22, 0, 0)
const BUILDINGS := [  # source, atlas x, atlas y
	Vector3i(23, 0, 0), Vector3i(23, 5, 0), Vector3i(23, 10, 0), Vector3i(23, 15, 0),
	Vector3i(24, 0, 0), Vector3i(24, 5, 0), Vector3i(24, 10, 0), Vector3i(24, 15, 0),
	Vector3i(25, 0, 0), Vector3i(26, 0, 0),
]
const HUTS := 8  # the buildings from here on are round and smaller
const FALL_TIME := 1.6  # seconds
const FALLING_SOUND := preload("res://assets/audio/sound effects/treefalling.mp3")
const IMPACT_SOUND := preload("res://assets/audio/sound effects/ground impact.mp3")
const FALLING_VOLUME := -10.0  # decibels
const IMPACT_VOLUME := -6.0
const IMPACT_PEAK := 0.45  # seconds into the sound, this moment is when the tree lands
const STONES := [10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20]
const SHRUB_REACH := Vector2(10, 6)  # how close the feet have to be to its roots, in pixels
const SHAKE_TIME := 0.6  # seconds
const SHAKE_BEND := 3.0  # pixels
const ROCK_BEND := 1.0
const SWAYS := 2.5  # back and forth, per shake
const LEAVES := 12
const HEARD := 80.0  # pixels from her feet, shrubs shaking further away make no sound

signal rustled

static var images := {}  # tile set source -> its picture, to look up which pixels are empty

static var pictures := {}  # source, atlas x, atlas y -> the filled part of its picture, from the cell's middle

var shadow: Node2D  # draws the shadows of this layer
var opacity := {}  # cell -> current opacity, only for cells that are not fully visible
var shaking := {}  # cell -> {material, time, bend}
var last_feet := Vector2.INF


## Call every frame. Feet are the player's position relative to this layer.
func fade_over(feet: Vector2, delta: float) -> void:
	var hiding := _cells_hiding(feet)
	for cell in hiding:
		if not opacity.has(cell):
			opacity[cell] = 1.0
	var changed := false
	for cell in opacity.keys():
		var goal := OPACITY if cell in hiding else 1.0
		var next := move_toward(opacity[cell], goal, delta * (1.0 - OPACITY) / FADE_TIME)
		if next != opacity[cell]:
			opacity[cell] = next
			changed = true
		elif goal == 1.0:
			opacity.erase(cell)  # was already drawn fully visible last frame
	if changed:
		notify_runtime_tile_data_update()


## Call every frame, like fade_over.
func shake_near(feet: Vector2, delta: float) -> void:
	for cell in shaking.keys():
		var shake: Dictionary = shaking[cell]
		shake.time += delta
		var progress: float = shake.time / SHAKE_TIME
		if progress < 1.0:
			shake.material.set_shader_parameter("bend", shake.bend * sin(progress * SWAYS * TAU) * (1.0 - progress))
		else:
			shaking.erase(cell)
			notify_runtime_tile_data_update()

	var step := feet - last_feet if last_feet.is_finite() else Vector2.ZERO
	last_feet = feet
	if step == Vector2.ZERO:
		return
	var near := local_to_map(feet)
	for y in range(near.y - 1, near.y + 2):
		for x in range(near.x - 1, near.x + 2):
			var cell := Vector2i(x, y)
			if get_cell_source_id(cell) in SHRUBS and not shaking.has(cell):
				var distance := (feet - roots(cell)).abs()
				if distance.x < SHRUB_REACH.x and distance.y < SHRUB_REACH.y:
					shake(cell, -1.0 if step.x < 0.0 else 1.0)


## Out of things drawn over each other she uses the frontmost one. But what she stands behind is not in her way:
## it only counts when nothing is further back. y and best are where they stand, best is INF for none.
static func is_picked(y: float, best: float, feet: float) -> bool:
	return y < best if y > feet else best > feet or y >= best


## The cell drawn at a point, out of those with their roots within reach of the feet, or null. See is_picked.
func cell_at(point: Vector2, feet: Vector2, reach: float) -> Variant:
	var found = null
	var best := INF
	var middle := local_to_map(feet)
	var range_in_cells := ceili(reach / TILE)
	for y in range(middle.y - range_in_cells, middle.y + range_in_cells + 1):
		for x in range(middle.x - range_in_cells, middle.x + range_in_cells + 1):
			var cell := Vector2i(x, y)
			if get_cell_source_id(cell) >= 0 and feet.distance_to(roots(cell)) < reach and is_picked(roots(cell).y, best, feet.y):
				# Two pixels of slack, so gaps between leaves do not matter.
				for offset in [Vector2.ZERO, Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2)]:
					if _is_drawn_at(cell, point + offset):
						found = cell
						best = roots(cell).y
						break
	return found


## The part of the layer a cell's picture covers.
func picture_rect(cell: Vector2i) -> Rect2:
	var id := get_cell_source_id(cell)
	var source: TileSetAtlasSource = tile_set.get_source(id)
	var used := _image(id, source).get_region(source.get_tile_texture_region(get_cell_atlas_coords(cell))).get_used_rect()
	return Rect2(_corner(cell) + Vector2(used.position), used.size)


func break_cell(cell: Vector2i) -> void:
	_drop_leaves(cell, LEAVES * 3)
	erase_cell(cell)
	_update_shadow()


func put(cell: Vector2i, tile: Vector3i) -> void:
	set_cell(cell, tile.x, Vector2i(tile.y, tile.z))
	_update_shadow()


func _update_shadow() -> void:
	if shadow:  # not yet while a chunk is being put together
		shadow.queue_redraw()


## Where a cell's picture touches the ground.
func foot(cell: Vector2i) -> Vector2:
	return map_to_local(cell) + Vector2(0, _picture(cell).end.y)


func picture_size(cell: Vector2i) -> Vector2:
	return _picture(cell).size


# Looked up once per kind of tile, going through the pixels is slow.
func _picture(cell: Vector2i) -> Rect2:
	var atlas := get_cell_atlas_coords(cell)
	var tile := Vector3i(get_cell_source_id(cell), atlas.x, atlas.y)
	if not pictures.has(tile):
		var rect := picture_rect(cell)
		rect.position -= map_to_local(cell)
		pictures[tile] = rect
	return pictures[tile]


## Leaves the stump of a tree and lets the rest fall over.
func fell(cell: Vector2i, side: float) -> void:
	var id := get_cell_source_id(cell)
	var source: TileSetAtlasSource = tile_set.get_source(id)
	var region := source.get_tile_texture_region(get_cell_atlas_coords(cell))
	var corner := _corner(cell)
	put(cell, STUMPS[id])
	shaking.erase(cell)
	var ground := roots(cell)
	var cut := Vector2(ground.x, picture_rect(cell).position.y + 2)
	region.size.y = int(cut.y - corner.y)

	var tree := Node2D.new()  # stands on the ground, so it is sorted like the tree was
	tree.position = ground + Vector2(0, 1)
	var top := Sprite2D.new()
	top.texture = source.texture
	top.region_enabled = true
	top.region_rect = region
	top.centered = false
	top.position = cut - tree.position  # turns around the cut
	top.offset = corner - cut
	tree.add_child(top)
	add_child(tree)
	var fall := tree.create_tween()
	fall.tween_property(top, "rotation", side * PI / 2, FALL_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var landed := Transform2D(side * PI / 2, cut) * Transform2D(0, corner - cut)
	fall.tween_callback(func(): _burst(id, region, landed, ground, LEAVES * 4))
	fall.tween_property(tree, "modulate:a", 0.0, 0.4)
	fall.tween_callback(tree.queue_free)

	# The sound of falling is longer than the fall, so it fades out once the tree is down.
	var falling := _new_sound(FALLING_SOUND, FALLING_VOLUME)
	falling.play()
	var impact := _new_sound(IMPACT_SOUND, IMPACT_VOLUME)
	var sounds := create_tween()
	sounds.tween_interval(FALL_TIME - IMPACT_PEAK)
	sounds.tween_callback(impact.play)
	sounds.tween_interval(IMPACT_PEAK)
	sounds.tween_property(falling, "volume_linear", 0.0, 0.8)
	sounds.tween_callback(falling.queue_free)


func _new_sound(sound: AudioStream, volume: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = sound
	player.volume_db = volume
	player.finished.connect(player.queue_free)
	add_child(player)
	return player


func type_of(cell: Vector2i) -> String:
	return get_cell_tile_data(cell).get_custom_data("type")


func roots(cell: Vector2i) -> Vector2:
	return map_to_local(cell) + Vector2(0, get_cell_tile_data(cell).y_sort_origin)


## Sways and loses some leaves, or chips if it is stone.
func shake(cell: Vector2i, side: float) -> void:
	if get_cell_source_id(cell) in SHRUBS and last_feet.distance_to(roots(cell)) < HEARD:
		rustled.emit()
	_drop_leaves(cell, LEAVES)
	if shaking.has(cell):  # hit again before it settled
		shaking[cell].time = 0.0
		return
	var source: TileSetAtlasSource = tile_set.get_source(get_cell_source_id(cell))
	var drawn := source.get_runtime_tile_texture_region(get_cell_atlas_coords(cell), 0)
	var shake_material := ShaderMaterial.new()
	shake_material.shader = SHAKE
	shake_material.set_shader_parameter("middle", drawn.position.y + drawn.size.y / 2.0)
	var soft := get_cell_source_id(cell) == CROP or (get_cell_source_id(cell) <= LAST_PLANT or STUMPS.has(get_cell_source_id(cell))) and type_of(cell) != "stump"
	var bend := SHAKE_BEND if soft else ROCK_BEND
	shaking[cell] = {material = shake_material, time = 0.0, bend = side * bend}
	notify_runtime_tile_data_update()


func _drop_leaves(cell: Vector2i, amount: int) -> void:
	var id := get_cell_source_id(cell)
	var region: Rect2i = tile_set.get_source(id).get_tile_texture_region(get_cell_atlas_coords(cell))
	_burst(id, region, Transform2D(0, _corner(cell)), roots(cell), amount)


# Leaves start on the picture's own pixels and take their colors. Place puts the picture into the layer.
func _burst(id: int, region: Rect2i, place: Transform2D, ground: Vector2, amount: int) -> void:
	var image := _image(id, tile_set.get_source(id))
	var step := ceili(sqrt(region.get_area() / 600.0))  # large trees have far more pixels than needed
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for y in range(0, region.size.y, step):
		for x in range(0, region.size.x, step):
			var color := image.get_pixelv(region.position + Vector2i(x, y))
			if color.a > 0.5 and color.get_luminance() > 0.2:  # dark outlines would look like dirt
				points.append(place * (Vector2(x, y) + Vector2(0.5, 0.5)) - ground)
				colors.append(color)
	if points.is_empty():
		return
	var leaves := CPUParticles2D.new()
	leaves.position = ground + Vector2(0, SHRUB_REACH.y)  # sorted in front of the player
	for i in points.size():
		points[i].y -= SHRUB_REACH.y
	leaves.emission_shape = CPUParticles2D.EMISSION_SHAPE_POINTS
	leaves.emission_points = points
	leaves.emission_colors = colors
	leaves.amount = amount
	leaves.one_shot = true
	leaves.explosiveness = 0.9
	leaves.lifetime = 0.7
	leaves.direction = Vector2.UP
	leaves.spread = 70.0
	leaves.initial_velocity_min = 15.0
	leaves.initial_velocity_max = 35.0
	leaves.gravity = Vector2(0, 90)
	leaves.finished.connect(leaves.queue_free)
	add_child(leaves)


func _use_tile_data_runtime_update(coords: Vector2i) -> bool:
	return opacity.has(coords) or shaking.has(coords)


func _tile_data_runtime_update(coords: Vector2i, tile_data: TileData) -> void:
	tile_data.modulate.a = opacity.get(coords, 1.0)
	if shaking.has(coords):
		tile_data.material = shaking[coords].material


func _cells_hiding(feet: Vector2) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var column := floori(feet.x / TILE)
	var row := floori(feet.y / TILE)
	for y in range(row - 1, row + TALLEST + 1):
		for x in range(column - WIDEST, column + WIDEST + 1):
			if get_cell_source_id(Vector2i(x, y)) >= 0 and _hides(Vector2i(x, y), feet):
				cells.append(Vector2i(x, y))
	return cells


func _hides(cell: Vector2i, feet: Vector2) -> bool:
	if roots(cell).y <= feet.y:
		return false  # stands behind the player
	# Look at points spread over the player's body, about 10 pixels wide and 30 tall.
	for y in range(-29, 0, 4):
		for x in [-5, 0, 5]:
			if _is_drawn_at(cell, feet + Vector2(x, y)):
				return true
	return false


func _is_drawn_at(cell: Vector2i, point: Vector2) -> bool:
	var id := get_cell_source_id(cell)
	var source: TileSetAtlasSource = tile_set.get_source(id)
	var region := source.get_tile_texture_region(get_cell_atlas_coords(cell))
	var pixel := Vector2i((point - _corner(cell)).floor())
	return Rect2i(Vector2i.ZERO, region.size).has_point(pixel) and _image(id, source).get_pixelv(region.position + pixel).a > 0.5


# Top left of a cell's picture.
func _corner(cell: Vector2i) -> Vector2:
	var source: TileSetAtlasSource = tile_set.get_source(get_cell_source_id(cell))
	var size := source.get_tile_texture_region(get_cell_atlas_coords(cell)).size
	return map_to_local(cell) - Vector2(get_cell_tile_data(cell).texture_origin) - size / 2.0


static func _image(id: int, source: TileSetAtlasSource) -> Image:
	if not images.has(id):
		images[id] = source.texture.get_image()
	return images[id]
