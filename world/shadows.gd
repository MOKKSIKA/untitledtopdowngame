extends BackBufferCopy
## Small simple shadows on the ground, made of whole pixels. The shader needs the finished ground,
## which this node copies before its children are drawn.

const SHADER := preload("res://world/shadow.gdshader")
const FLATNESS := 0.35  # height of a shadow compared to its width
const HIGHEST := 8  # pixels, half the height
const PLAYER_SIZE := Vector2i(8, 3)  # half the width and height

var walker: Node2D
var walker_shadow: Node2D


func _init() -> void:
	copy_mode = COPY_MODE_VIEWPORT
	z_index = -1  # over the ground, under everything that stands on it
	material = ShaderMaterial.new()
	material.shader = SHADER


## Shadows of one chunk, call queue_redraw() on the result when its objects change.
func add_objects(objects: TileMapLayer, place: Vector2) -> Node2D:
	var shadow := _new_shadow()
	shadow.position = place
	shadow.draw.connect(_draw_objects.bind(shadow, objects))
	return shadow


func follow(player: Node2D) -> void:
	walker = player
	walker_shadow = _new_shadow()
	walker_shadow.draw.connect(func(): _draw_oval(walker_shadow, Vector2i(0, -1), PLAYER_SIZE))


## A single oval, for whoever moves and removes it.
func add_spot(half: Vector2i) -> Node2D:
	var shadow := _new_shadow()
	shadow.draw.connect(func(): _draw_oval(shadow, Vector2i.ZERO, half))
	return shadow


func _process(_delta: float) -> void:
	if walker:
		walker_shadow.position = walker.position  # on the pixels of her picture, on those of the ground it would jitter


func _new_shadow() -> Node2D:
	var shadow := Node2D.new()
	shadow.use_parent_material = true
	add_child(shadow)
	return shadow


func _draw_objects(shadow: Node2D, objects: TileMapLayer) -> void:
	for cell in objects.get_used_cells():
		if objects.get_cell_source_id(cell) == objects.CROP and objects.get_cell_atlas_coords(cell).x < 2:
			continue  # still flat on the ground
		var foot: Vector2i = objects.foot(cell)
		if objects.type_of(cell) == "building":
			# Along the foot of the walls, which are the solid part.
			var walls: PackedVector2Array = objects.get_cell_tile_data(cell).get_collision_polygon_points(0, 0)
			var left := foot.x + int(walls[0].x)
			var right := foot.x + int(walls[1].x)
			var bottom := int(objects.map_to_local(cell).y + walls[walls.size() / 2].y)
			if walls.size() > 4:  # round
				_draw_oval(shadow, Vector2i(foot.x, bottom - 8), Vector2i((right - left) / 2 + 3, 11))
				continue
			shadow.draw_rect(Rect2(left - 3, bottom - 6, right - left + 6, 8), Color.WHITE)
			shadow.draw_rect(Rect2(left - 2, bottom + 2, right - left + 4, 1), Color.WHITE)
		else:
			var half := int(objects.picture_size(cell).x) / 2 + 1
			_draw_oval(shadow, foot - Vector2i(0, 1), Vector2i(half, clampi(roundi(half * FLATNESS), 2, HIGHEST)))


# Row by row, so its edge follows the pixels.
func _draw_oval(shadow: Node2D, middle: Vector2i, half: Vector2i) -> void:
	for y in range(-half.y, half.y):
		var width := roundi(half.x * sqrt(1.0 - pow((y + 0.5) / half.y, 2)))
		shadow.draw_rect(Rect2(middle.x - width, middle.y + y, width * 2, 1), Color.WHITE)
