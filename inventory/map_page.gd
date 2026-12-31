extends Control
## The map tab. It remembers where she has been from the start, but only shows it once a map item was put into its slot.

const Generator := preload("res://world/world_generator.gd")
const Ground := preload("res://world/ground.gd")
const ITEM := "map"
const SIZE := Generator.SIZE  # one pixel for each tile
const SIGHT := 64  # tiles around her that get known, about 3 times as far as the screen shows
const STEP := 4  # tiles she walks until it looks again
const ROUGH := 128  # added to what older maps knew only about 4x4 or 8x8 tiles at once, until those are looked up
const ZOOMS := [0.5, 1.0, 2.0, 4.0, 8.0]  # size of a tile on the screen
const HOUSE_ZOOM := 2  # index in ZOOMS, houses are shown from here on
# One icon after the other, each 16x16, and the bottom middle is the place it marks. A wider picture gives more to choose from.
const ICONS := preload("res://assets/sprites/ui/map/waypoints.png")
const ICON := 16
const ICON_SCALE := 2
const BUTTON := Vector2(64, 64)
const HELP_TIME := 5.0  # seconds
const HELP := "Scroll to zoom, drag to look around, right-click to set or remove a waypoint"
const FULL_TILE := Vector2i(2, 1)  # in the 4x4 block of a ground type
const TILE := 16
const VANISH_TIME := 0.5  # seconds, the item in the slot
const UNFOLD_TIME := 0.8
const MARKER := Color(1, 0.85, 0.35)
const MARKER_EDGE := Color(0.13, 0.03, 0.0)
const GHOST := Color(0, 0, 0, 0.35)  # the item that belongs into the slot

var unlocked := false
var explored := PackedByteArray()  # ground code + 1 for each pixel, 0 where she has not been
var rough := {}  # chunk -> true, where something is known only roughly
var picture := Control.new()  # the ground, below everything else
var texture: ImageTexture
var changed := true
var task := -1  # looks up tiles on another thread
var found := []  # what it found: places in explored, and what belongs there
var last := Vector2i(-1, -1)  # where she was when it last looked, in steps
var pan := Vector2.ZERO
var unfolded := 1.0
var zoom := 1  # index in ZOOMS
var waypoints := []  # tile and icon as (x, y, icon)
var icon := 0  # for the next waypoint
var houses := {}  # kind -> small picture
var help_tween: Tween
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
	picture.show_behind_parent = true
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	picture.material = ShaderMaterial.new()
	picture.material.shader = preload("res://inventory/map.gdshader")
	picture.draw.connect(_draw_ground)
	add_child(picture)
	_add_buttons()
	_update_buttons()
	visibility_changed.connect(_on_visibility)
	_show_slot()


func _show_slot() -> void:
	slot.visible = not unlocked
	%Waypoints.visible = unlocked
	%Zoom.visible = unlocked
	if unlocked:
		_show_help()
	slot.get_node("Icon").modulate = GHOST


func _on_visibility() -> void:
	pan = Vector2.ZERO
	if unlocked and is_visible_in_tree():
		_show_help()


# For a moment, so it does not cover the map.
func _show_help() -> void:
	hint.text = HELP
	hint.position.y = size.y - hint.size.y
	hint.modulate.a = 1.0
	hint.show()
	if help_tween:
		help_tween.kill()
	help_tween = create_tween()
	help_tween.tween_property(hint, "modulate:a", 0.0, 0.8).set_delay(HELP_TIME)


func _process(_delta: float) -> void:
	if not player:
		return
	_take_found(false)
	var here := Vector2i((player.position / TILE).floor())
	if task >= 0:
		pass
	elif here / STEP != last:
		last = here / STEP
		_look(Rect2i(here - Vector2i(SIGHT, SIGHT), Vector2i.ONE * (SIGHT * 2 + 1)), here)
	elif rough:
		var chunk: Vector2i = rough.keys()[0]
		rough.erase(chunk)
		_look(Rect2i(chunk * Generator.CHUNK, Vector2i.ONE * Generator.CHUNK), chunk * Generator.CHUNK - Vector2i.ONE * SIGHT * 2)
	if is_visible_in_tree():
		queue_redraw()
		picture.queue_redraw()


func _exit_tree() -> void:
	_take_found(true)


func _look(area: Rect2i, middle: Vector2i) -> void:
	task = WorkerThreadPool.add_task(_search.bind(area, middle))


# On another thread, explored does not change meanwhile. Finds what is new around the middle, and what is known only roughly.
func _search(area: Rect2i, middle: Vector2i) -> void:
	var places := PackedInt32Array()
	var codes := PackedByteArray()
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var tile := Vector2i(posmod(x, SIZE), posmod(y, SIZE))
			var known := explored[tile.y * SIZE + tile.x]
			if known >= ROUGH or (known == 0 and (Vector2i(x, y) - middle).length_squared() <= SIGHT * SIGHT):
				var made: Vector3i = terrain.generator.get_tile(tile.x, tile.y)
				places.append(tile.y * SIZE + tile.x)
				codes.append((made.x if made.y == Generator.NONE else made.y) + 1)
	found = [places, codes]


func _take_found(wait: bool) -> void:
	if task < 0 or not (wait or WorkerThreadPool.is_task_completed(task)):
		return
	WorkerThreadPool.wait_for_task_completion(task)
	task = -1
	for i in found[0].size():
		explored[found[0][i]] = found[1][i]
	changed = changed or not found[0].is_empty()


func _make_colors() -> void:
	var colors := Image.create(256, 1, false, Image.FORMAT_RGBA8)
	for code in range(Generator.SHALLOW, Generator.DEEP + 1) + range(Generator.SOIL, Generator.GRASS + 16):
		var source: TileSetAtlasSource = terrain.GROUND_TILES.get_source(code / 16) if terrain.GROUND_TILES.has_source(code / 16) else null
		if source and source.has_tile(Vector2i(code % 4, code % 16 / 4) * 4 + FULL_TILE):
			var color := _color_of(code)
			colors.set_pixel(code + 1, 0, color)
			colors.set_pixel(code + 1 + ROUGH, 0, color)
	picture.material.set_shader_parameter("colors", ImageTexture.create_from_image(colors))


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


# Dragging looks at other places, the wheel zooms, a right click sets or removes a waypoint.
func _gui_input(event: InputEvent) -> void:
	if not unlocked:
		return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		pan -= event.relative / ZOOMS[zoom]
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom(1, event.position)
			accept_event()  # otherwise it changes the slot of the hotbar too
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom(-1, event.position)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_mark(event.position)


# What is at the given point of the page stays there.
func _zoom(steps: int, at: Vector2) -> void:
	var before: float = ZOOMS[zoom]
	zoom = clampi(zoom + steps, 0, ZOOMS.size() - 1)
	pan += (at - size / 2) * (1.0 / before - 1.0 / ZOOMS[zoom])
	_update_buttons()


func _mark(at: Vector2) -> void:
	for i in range(waypoints.size() - 1, -1, -1):
		if _icon_rect(waypoints[i]).has_point(at):
			waypoints.remove_at(i)
			return
	var tile := Vector2i((_middle() + (at - size / 2) / ZOOMS[zoom]).floor())
	waypoints.append(Vector3i(posmod(tile.x, Generator.SIZE), posmod(tile.y, Generator.SIZE), icon))


# The place in the middle of the page, in tiles.
func _middle() -> Vector2:
	return player.position / TILE + pan


# Where a tile of the world is on the page, the nearest one as the world repeats.
func _on_page(tile: Vector2) -> Vector2:
	var away := (tile - _middle() + Vector2.ONE * SIZE / 2).posmod(SIZE) - Vector2.ONE * SIZE / 2
	return (size / 2 + away * ZOOMS[zoom]).round()


func _icon_rect(waypoint: Vector3i) -> Rect2:
	var big := Vector2.ONE * ICON * ICON_SCALE
	return Rect2(_on_page(Vector2(waypoint.x, waypoint.y) + Vector2(0.5, 0.5)) - Vector2(big.x / 2, big.y), big)


func _draw() -> void:
	if not unlocked or not player:
		return
	if unfolded < 1.0:
		return
	if zoom >= HOUSE_ZOOM:
		for tile in terrain.buildings:
			var house := _house(terrain.buildings[tile])
			draw_texture(house, _on_page(Vector2(tile) + Vector2(0.5, 1)) - Vector2(house.get_width() / 2, house.get_height()))
	for waypoint in waypoints:
		draw_texture_rect_region(ICONS, _icon_rect(waypoint), Rect2(waypoint.z * ICON, 0, ICON, ICON))
	if fmod(Time.get_ticks_msec() / 1000.0, 1.0) < 0.7:
		var here := _on_page(player.position / TILE)
		draw_rect(Rect2(here - Vector2(10, 10), Vector2(20, 20)), MARKER_EDGE)
		draw_rect(Rect2(here - Vector2(6, 6), Vector2(12, 12)), MARKER)


func _draw_ground() -> void:
	if not unlocked or not player:
		return
	if changed:
		var image := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_R8, explored)
		if texture:
			texture.update(image)
		else:
			texture = ImageTexture.create_from_image(image)
			_make_colors()
		changed = false
	var scaling: float = ZOOMS[zoom]
	var part := Rect2(0, 0, roundf(size.x / 2 * unfolded) * 2, size.y)  # unfolds from the middle
	part.position.x = (size.x - part.size.x) / 2
	var corner := (_middle() * scaling - size / 2).round()
	# The world repeats, and so does the picture: texture_repeat is on.
	picture.draw_texture_rect_region(texture, part, Rect2((corner + part.position) / scaling, part.size / scaling))


# Small picture of a house. Larger than it would be on the map, to be recognised.
func _house(kind: int) -> Texture2D:
	if not houses.has(kind):
		var look := Sprite2D.new()
		terrain.show_building(look, kind, Vector2i.ZERO)
		var picture := look.texture.get_image().get_region(look.region_rect)
		look.free()
		picture = picture.get_region(picture.get_used_rect())
		picture.resize(picture.get_width() / 2, picture.get_height() / 2, Image.INTERPOLATE_NEAREST)
		houses[kind] = ImageTexture.create_from_image(picture)
	return houses[kind]


func _add_buttons() -> void:
	var normal: StyleBox = slot.get_theme_stylebox("panel").duplicate()
	var picked: StyleBox = slot.get_node("Selected").get_theme_stylebox("panel").duplicate()
	for style in [normal, picked]:
		style.set_content_margin_all((BUTTON.x - ICON * ICON_SCALE) / 2)  # so the icons have the size they have on the map
	var together := ButtonGroup.new()
	for i in ICONS.get_width() / ICON:
		var button := _new_button(normal, picked)
		var look := AtlasTexture.new()
		look.atlas = ICONS
		look.region = Rect2(i * ICON, 0, ICON, ICON)
		button.icon = look
		button.toggle_mode = true
		button.button_group = together
		button.button_pressed = i == icon
		button.pressed.connect(func(): icon = i)
		%Waypoints.add_child(button)
	for step in [1, -1]:
		var button := _new_button(slot.get_theme_stylebox("panel"), slot.get_theme_stylebox("panel"))
		button.text = "+" if step == 1 else "-"
		button.pressed.connect(func(): _zoom(step, size / 2))
		%Zoom.add_child(button)


func _new_button(normal: StyleBox, pressed: StyleBox) -> Button:
	var button := Button.new()
	button.custom_minimum_size = BUTTON
	button.focus_mode = Control.FOCUS_NONE
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for state in ["normal", "hover", "disabled"]:
		button.add_theme_stylebox_override(state, normal)
	for state in ["pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, pressed)
	return button


func _update_buttons() -> void:
	%Zoom.get_child(0).disabled = zoom == ZOOMS.size() - 1
	%Zoom.get_child(1).disabled = zoom == 0


func to_data() -> Dictionary:
	_take_found(true)
	return {
		"unlocked": unlocked,
		"explored": Marshalls.raw_to_base64(explored.compress(FileAccess.COMPRESSION_DEFLATE)),
		"waypoints": waypoints.map(func(waypoint): return [waypoint.x, waypoint.y, waypoint.z]),
	}


## Takes what is usable from a world file, whatever is in there.
func load_data(data: Variant) -> void:
	if data is not Dictionary:
		return
	unlocked = data.get("unlocked") is bool and data.unlocked
	_show_slot()
	if data.get("waypoints") is Array:
		for entry in data.waypoints:
			if entry is Array and entry.size() == 3 and entry.all(func(part): return part is float):
				waypoints.append(Vector3i(posmod(int(entry[0]), Generator.SIZE), posmod(int(entry[1]), Generator.SIZE), clampi(int(entry[2]), 0, ICONS.get_width() / ICON - 1)))
	if data.get("explored") is not String:
		return
	var raw := Marshalls.base64_to_raw(data.explored)
	var pixels := raw.decompress(SIZE * SIZE, FileAccess.COMPRESSION_DEFLATE) if not raw.is_empty() else raw
	if pixels.size() in [SIZE * SIZE / 16, SIZE * SIZE / 64]:
		pixels = _enlarged(pixels)
	if pixels.size() != SIZE * SIZE:
		return
	explored = pixels
	changed = true
	for y in range(0, SIZE, STEP):
		for x in range(0, SIZE, STEP):
			if explored[y * SIZE + x] >= ROUGH:
				rough[Vector2i(x, y) / Generator.CHUNK] = true


# Older maps had one pixel for 4x4 tiles, and before the zoom for 8x8.
func _enlarged(pixels: PackedByteArray) -> PackedByteArray:
	for i in pixels.size():
		if pixels[i] > 0:
			pixels[i] |= ROUGH
	var width := int(sqrt(pixels.size()))
	var old := Image.create_from_data(width, width, false, Image.FORMAT_R8, pixels)
	old.resize(SIZE, SIZE, Image.INTERPOLATE_NEAREST)
	return old.get_data()
