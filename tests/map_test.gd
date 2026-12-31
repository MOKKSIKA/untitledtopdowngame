# Run: godot --headless --path . --script res://tests/map_test.gd
# Uses its own folder, so it never touches real worlds.
extends SceneTree

const Worlds := preload("res://menu/worlds.gd")

var folder := "user://test_map_worlds" + str(OS.get_process_id())
var failed := 0
var main: Node2D
var map: Control
var view: CanvasLayer


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	Worlds.current = folder + "/a.json"
	_write('{"name":"A","seed":1}')
	await _play()
	await _looked()
	var start := _seen()
	_check("what is around her is known from the start", start > 12000 and start < 13500)
	main.inventory.add("flax paper", 3)
	main.inventory.add("rope")
	_check("a map can be crafted", main.inventory.craft("map") and main.inventory.count("map") == 1 and main.inventory.count("rope") == 0)
	var from: Vector2 = main.player.position
	main.player.position += Vector2(16 * 40, 0)
	await _looked()
	_check("walking uncovers more, also without the map", _seen() > start)
	main.player.position = Vector2(4, 4)
	await _looked()
	_check("across the edge of the world too", map.explored[map.SIZE * map.SIZE - 1] > 0 and map.explored[0] > 0)
	main.player.position = from
	await _looked()
	var here := Vector2i((from / 16).floor())
	_check("every tile has its own pixel", range(-8, 9).all(func(x):
		var made: Vector3i = main.terrain.generator.get_tile(here.x + x, here.y + 5)
		return map.explored[(here.y + 5) * map.SIZE + here.x + x] == (made.x if made.y == 255 else made.y) + 1))

	view.screen.show()
	view._refresh()
	view.get_node("%Tabs").get_child(1).button_pressed = true
	await _frames(3)
	_check("the second tab has an empty slot", map.is_visible_in_tree() and map.slot.visible and not map.unlocked)
	main.inventory.slots.fill(null)
	main.inventory.slots[0] = ["stone", 1]
	main.inventory.slots[1] = ["map", 1]
	view._refresh()
	await _drag(view.hotbar.get_child(0), map.slot)
	_check("nothing else fits into it", not map.unlocked and main.inventory.count("stone") == 1)
	await _drag(view.hotbar.get_child(1), map.slot)
	_check("the map item is used up", map.unlocked and main.inventory.count("map") == 0)
	await create_timer(1.6).timeout
	_check("and the map appears", not map.slot.visible and map.unfolded == 1.0)
	await _drag(view.hotbar.get_child(0), map)
	_check("dropping things on it does nothing", main.inventory.count("stone") == 1)
	await _drag(map, map)
	_check("dragging looks around", map.pan != Vector2.ZERO)

	# Zoom.
	map.pan = Vector2.ZERO
	var under: Vector2 = map._middle() + (Vector2(300, 100) - map.size / 2) / map.ZOOMS[map.zoom]
	var selected: int = view.selected
	await _press(Vector2(300, 100), MOUSE_BUTTON_WHEEL_UP)
	_check("the wheel zooms in, and not through the hotbar", map.zoom == 2 and view.selected == selected)
	_check("around the mouse", under.is_equal_approx(map._middle() + (Vector2(300, 100) - map.size / 2) / map.ZOOMS[map.zoom]))
	for i in 5:
		await _press(map.get_node("%Zoom").position + Vector2(32, 32), MOUSE_BUTTON_LEFT)
	_check("the + button zooms in as far as it goes", map.zoom == map.ZOOMS.size() - 1 and map.get_node("%Zoom").get_child(0).disabled)
	for i in 5:
		await _press(map.get_node("%Zoom").position + Vector2(32, 104), MOUSE_BUTTON_LEFT)
	_check("the - button zooms out", map.zoom == 0 and map.get_node("%Zoom").get_child(1).disabled)

	# Waypoints.
	map.pan = Vector2.ZERO
	await _press(map.get_node("%Waypoints").position + Vector2(104, 32), MOUSE_BUTTON_LEFT)
	await _press(Vector2(300, 200), MOUSE_BUTTON_RIGHT)
	await _press(Vector2(700, 200), MOUSE_BUTTON_RIGHT)
	_check("a right click sets a waypoint with the chosen icon", map.waypoints.size() == 2 and map.waypoints[0].z == 1)
	_check("where the mouse is", map._icon_rect(map.waypoints[0]).grow(3).has_point(Vector2(300, 200)))
	await _press(map._icon_rect(map.waypoints[0]).get_center(), MOUSE_BUTTON_RIGHT)
	_check("another one removes it", map.waypoints.size() == 1)
	var marked: Array = map.waypoints.duplicate()
	main.terrain.buildings[Vector2i(5, 5)] = 3
	map.zoom = map.HOUSE_ZOOM
	await _frames(2)
	_check("houses are drawn when zoomed in", map.houses.has(3))
	main.terrain.buildings.erase(Vector2i(5, 5))
	view.get_node("%Tabs").get_child(2).button_pressed = true
	_check("the other tabs are still empty", not map.visible)

	var known: PackedByteArray = map.explored.duplicate()
	await _play()
	_check("saved", map.unlocked and map.explored == known and not map.slot.visible)
	_check("waypoints too", map.waypoints == marked)
	await _looked()
	var made: Vector3i = main.terrain.generator.get_tile(2047, 2047)
	for width in [512, 256]:
		var old := PackedByteArray()
		old.resize(width * width)
		old[old.size() - 1] = 65
		map.load_data({"explored": Marshalls.raw_to_base64(old.compress(FileAccess.COMPRESSION_DEFLATE))})
		var tiles: int = (2048 / width) ** 2
		_check("a map with %d pixels each way is kept" % width, _seen() == tiles and map.explored[-1] == 65 + map.ROUGH and map.rough.size() == 1)
		await _looked()
		_check("and gets its tiles", _seen() == tiles and map.explored[-1] == (made.x if made.y == 255 else made.y) + 1)
	for broken in ['5', '{"unlocked":"x","explored":7}', '{"unlocked":true,"explored":"AAAA","waypoints":[5,[1,2],[1,2,"x"],[-1,99999,99]]}']:
		change_scene_to_file("res://menu/main_menu.tscn")
		await _frames(3)
		_write('{"name":"A","seed":1,"map":%s}' % broken)
		change_scene_to_file("res://main.tscn")
		await _frames(4)
		_check("damaged map %s still works" % broken, current_scene.inventory_screen.map_page.explored.size() == 2048 * 2048)

	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	DirAccess.remove_absolute(Worlds.current)
	DirAccess.remove_absolute(folder)
	print("failed: ", failed)
	quit(failed)


func _seen() -> int:
	return map.explored.size() - map.explored.count(0)


# Until everything around her was looked up on the other thread.
func _looked() -> void:
	await _frames(3)
	while map.task >= 0 or map.rough:
		await process_frame


func _write(text: String) -> void:
	FileAccess.open(Worlds.current, FileAccess.WRITE).store_string(text)


func _play() -> void:
	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	change_scene_to_file("res://main.tscn")
	await _frames(4)
	main = current_scene
	view = main.inventory_screen
	map = view.map_page


func _drag(from: Control, to: Control) -> void:
	await _move(from, 0)
	await _button(from, true)
	await _move(to, MOUSE_BUTTON_MASK_LEFT)
	await _button(to, false)


func _press(at: Vector2, button: MouseButton) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.position = root.get_final_transform() * (map.get_global_rect().position + at)
		Input.parse_input_event(event)
		await _frames(2)


func _move(over: Control, buttons: int) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_final_transform() * over.get_global_rect().get_center()
	event.relative = Vector2(50, 50)
	event.button_mask = buttons
	Input.parse_input_event(event)
	await _frames(2)


func _button(over: Control, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = root.get_final_transform() * over.get_global_rect().get_center()
	Input.parse_input_event(event)
	await _frames(2)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(what: String, ok: bool) -> void:
	failed += int(not ok)
	print("ok   " if ok else "FAIL ", what)
