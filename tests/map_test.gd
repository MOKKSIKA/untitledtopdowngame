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
	var start := _seen()
	_check("what is around her is known from the start", start > 20 and start < 50)
	main.inventory.add("flax paper", 3)
	main.inventory.add("rope")
	_check("a map can be crafted", main.inventory.craft("map") and main.inventory.count("map") == 1 and main.inventory.count("rope") == 0)
	var from: Vector2 = main.player.position
	main.player.position += Vector2(16 * 40, 0)
	await _frames(3)
	_check("walking uncovers more, also without the map", _seen() > start)
	main.player.position = Vector2(4, 4)
	await _frames(3)
	_check("across the edge of the world too", map.explored[map.SIZE * map.SIZE - 1] > 0 and map.explored[0] > 0)
	main.player.position = from
	await _frames(3)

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
	view.get_node("%Tabs").get_child(2).button_pressed = true
	_check("the other tabs are still empty", not map.visible)

	var known: PackedByteArray = map.explored.duplicate()
	await _play()
	_check("saved", map.unlocked and map.explored == known and not map.slot.visible)
	for broken in ['5', '{"unlocked":"x","explored":7}', '{"unlocked":true,"explored":"AAAA"}']:
		change_scene_to_file("res://menu/main_menu.tscn")
		await _frames(3)
		_write('{"name":"A","seed":1,"map":%s}' % broken)
		change_scene_to_file("res://main.tscn")
		await _frames(4)
		_check("damaged map %s still works" % broken, current_scene.inventory_screen.map_page.explored.size() == 256 * 256)

	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	DirAccess.remove_absolute(Worlds.current)
	DirAccess.remove_absolute(folder)
	print("failed: ", failed)
	quit(failed)


func _seen() -> int:
	return map.explored.size() - map.explored.count(0)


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
