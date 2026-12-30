extends Control
## The map tab. It remembers where she has been from the start, but only shows it once a map item was put into its slot.

const Generator := preload("res://world/world_generator.gd")
const Ground := preload("res://world/ground.gd")
const ITEM := "map"
const SCALE := 4  # like the other pictures of the inventory
const CELL := 8  # tiles per pixel of the map
const SIZE := Generator.SIZE / CELL
const SIGHT := 3.2  # pixels of the map around her, about what is on the screen
const FULL_TILE := Vector2i(2, 1)  # in the 4x4 block of a ground type
const TILE := 16
const VANISH_TIME := 0.5  # seconds, the item in the slot
const UNFOLD_TIME := 0.8
const MARKER := Color(1, 0.85, 0.35)
const MARKER_EDGE := Color(0.13, 0.03, 0.0)
const GHOST := Color(0, 0, 0, 0.35)  # the item that belongs into the slot

var unlocked := false
var explored := PackedByteArray()  # ground code + 1 for each pixel, 0 where she has not been
var colors := {}  # ground code -> color
var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
var texture := ImageTexture.create_from_image(image)
var changed := false
var last := Vector2i(-1, -1)  # pixel she was on
var pan := Vector2.ZERO
var unfolded := 1.0
var slot: Control
var terrain: Node2D
var player: Node2D

@onready var hint: Label = $Hint


func setup(world: Node2D, target: Node2D, box: Control) -> void:
	explored.resize(SIZE * SIZE)
	terrain = world
	player = target
	slot = box
	slot.get_node("Selected").hide()
	slot.get_node("Icon").texture = preload("res://inventory/inventory.gd").ITEMS[ITEM]
	slot.set_drag_forwarding(Callable(), _can_drop, _drop_on)
	add_child(slot)
	slot.size = slot.custom_minimum_size
	slot.position = ((size - slot.size) / 2).round()
	slot.pivot_offset = slot.size / 2
	visibility_changed.connect(func(): pan = Vector2.ZERO)
	_show_slot()


func _show_slot() -> void:
	slot.visible = not unlocked
	hint.visible = not unlocked
	slot.get_node("Icon").modulate = GHOST


func _process(_delta: float) -> void:
	if not player:
		return
	var here := Vector2i((player.position / (TILE * CELL)).floor())
	if here != last:
		last = here
		_explore(here)
	if is_visible_in_tree():
		queue_redraw()


func _explore(middle: Vector2i) -> void:
	var reach := ceili(SIGHT)
	for y in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			var pixel := Vector2i(posmod(middle.x + x, SIZE), posmod(middle.y + y, SIZE))
			if Vector2(x, y).length() <= SIGHT and explored[pixel.y * SIZE + pixel.x] == 0:
				var tile: Vector3i = terrain.generator.get_tile(pixel.x * CELL + CELL / 2, pixel.y * CELL + CELL / 2)
				# Patches of dark soil would look like places she has not been, so the map leaves them out.
				var code: int = Generator.BIOMES[tile.z].ground if tile.z >= 0 and tile.x < Generator.SAND else tile.x
				explored[pixel.y * SIZE + pixel.x] = code + 1
				_paint(pixel, code)


func _paint(pixel: Vector2i, code: int) -> void:
	if not colors.has(code):
		colors[code] = _color_of(code)
	image.set_pixelv(pixel, colors[code])
	changed = true


# The average of the drawn tile, so the map always fits the art. Water is see-through: it lies over wet sand and the shallower depths.
func _color_of(code: int) -> Color:
	if code / 16 != Ground.WATER_SOURCE:
		return _average(code)
	var color := _average(Ground.WET_SAND)
	for depth in code + 1:
		color = color.blend(_average(depth))
	return color


func _average(code: int) -> Color:
	var source: TileSetAtlasSource = terrain.GROUND_TILES.get_source(code / 16)
	var tile := source.get_tile_texture_region(Vector2i(code % 4, code % 16 / 4) * 4 + FULL_TILE)
	var picture := source.texture.get_image()
	var sum := Vector4.ZERO
	for y in tile.size.y:
		for x in tile.size.x:
			var color := picture.get_pixelv(tile.position + Vector2i(x, y))
			sum += Vector4(color.r, color.g, color.b, color.a)
	sum /= tile.get_area()
	return Color(sum.x, sum.y, sum.z, sum.w)


func _can_drop(_at: Vector2, data: Variant) -> bool:
	if unlocked or data is not Array or data.size() != 2:
		return false
	var stack = data[0].slots[data[1]]
	return stack != null and stack[0] == ITEM


## The item is used up, and the map unfolds.
func _drop_on(_at: Vector2, data: Variant) -> void:
	data[0].remove_from(data[1], 1)
	unlocked = true
	unfolded = 0.0
	hint.hide()
	slot.get_node("Icon").modulate = Color.WHITE
	var tween := create_tween()
	tween.tween_property(slot, "scale", Vector2(1.25, 1.25), VANISH_TIME).set_trans(Tween.TRANS_BACK)
	tween.parallel().tween_property(slot, "modulate:a", 0.0, VANISH_TIME).set_ease(Tween.EASE_IN)
	tween.tween_callback(_show_slot)
	tween.tween_property(self, "unfolded", 1.0, UNFOLD_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


# Dragging looks at other places.
func _gui_input(event: InputEvent) -> void:
	if unlocked and event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		pan -= event.relative / SCALE


func _draw() -> void:
	if not unlocked or not player:
		return
	if changed:
		texture.update(image)
		changed = false
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(SCALE, SCALE))
	var view := (size / SCALE).floor()
	var middle := (view / 2).floor()
	var part := Rect2(0, 0, roundf(middle.x * unfolded) * 2, view.y)  # unfolds from the middle
	part.position.x = middle.x - part.size.x / 2
	# The world repeats, and so does the picture: texture_repeat is on.
	draw_texture_rect_region(texture, part, Rect2(Vector2(last) - middle + pan.floor() + part.position, part.size))
	var place := (middle - pan.floor()).posmod(SIZE)
	if part.has_point(place) and fmod(Time.get_ticks_msec() / 1000.0, 1.0) < 0.7:
		draw_rect(Rect2(place - Vector2(2, 2), Vector2(5, 5)), MARKER_EDGE)
		draw_rect(Rect2(place - Vector2(1, 1), Vector2(3, 3)), MARKER)


func to_data() -> Dictionary:
	return {"unlocked": unlocked, "explored": Marshalls.raw_to_base64(explored.compress(FileAccess.COMPRESSION_DEFLATE))}


## Takes what is usable from a world file, whatever is in there.
func load_data(data: Variant) -> void:
	if data is not Dictionary:
		return
	unlocked = data.get("unlocked") is bool and data.unlocked
	_show_slot()
	if data.get("explored") is not String:
		return
	var raw := Marshalls.base64_to_raw(data.explored)
	var pixels := raw.decompress(SIZE * SIZE, FileAccess.COMPRESSION_DEFLATE) if not raw.is_empty() else raw
	if pixels.size() != SIZE * SIZE:
		return
	for i in pixels.size():
		if pixels[i] > 0 and pixels[i] <= Generator.GRASS + 16:
			explored[i] = pixels[i]
			_paint(Vector2i(i % SIZE, i / SIZE), pixels[i] - 1)
