# Run: godot --headless --path . --script res://tests/berry_test.gd
# Uses its own folder, so it never touches real worlds.
extends SceneTree

const Worlds := preload("res://menu/worlds.gd")

var folder := "user://test_berry_worlds" + str(OS.get_process_id())
var failed := 0
var main: Node2D


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	Worlds.current = folder + "/a.json"
	FileAccess.open(Worlds.current, FileAccess.WRITE).store_string('{"name":"A","seed":1}')
	await _play()
	var bushes := {}  # type -> tile, one of each that the generator placed
	for y in range(0, 2048):
		for x in range(0, 2048, 3):
			var source: int = main.terrain.object_at(Vector2i(x, y)).x
			if source in [6, 7] and not bushes.has(source):
				bushes[source] = Vector2i(x, y)
		if bushes.size() == 2:
			break
	for source in bushes:
		var tile: Vector2i = bushes[source]
		var berry: String = {6: "blueberry", 7: "raspberry"}[source]
		await _go_to(tile)
		_check(berry + " bush under the mouse", main.breaker.target.get("type") == berry)
		_check("says how to pick it", main.inventory_screen.hint.text == "Right-click to pick the berries")
		main.inventory.slots.fill(["stone", 20])
		await _right_click()
		_check("full bag: nothing is picked", _type(tile) == berry and main.inventory_screen.hint.text == "No room for " + berry)
		main.inventory.slots.fill(null)
		await _right_click()
		_check("right click gives the berries and leaves the bush", main.inventory.count(berry) == 2 and _type(tile) == "bush")
		main.hunger.saturation = 50.0  # or she eats one
		await _right_click()
		_check("an empty bush gives nothing", main.inventory.count(berry) == 2)

	await _play()
	for tile in bushes.values():
		await _go_to(tile)
		_check("still empty after leaving the world", _type(tile) == "bush")
	var last: Vector2i = bushes.values()[-1]
	main.player.position.y += 30
	main.terrain.picked[last] = 0.0
	await create_timer(1.2).timeout
	_check("berries grow back", _type(last) in ["blueberry", "raspberry"] and not main.terrain.stumps.has(last))
	main.player.position.y -= 30
	await _go_to(last)
	await _right_click()
	var before: Array = main.inventory.slots.duplicate(true)
	main.breaker.hit()
	main.breaker.hit()
	_check("an empty bush can be broken, for nothing", _type(last) == "" and main.inventory.slots == before and main.drops.list.is_empty() and not main.terrain.stumps.has(last))

	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	DirAccess.remove_absolute(Worlds.current)
	DirAccess.remove_absolute(folder)
	print("failed: ", failed)
	quit(failed)


func _play() -> void:
	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	change_scene_to_file("res://main.tscn")
	await _frames(4)
	main = current_scene


# Stands in front of a tile and points at it.
func _go_to(tile: Vector2i) -> void:
	main.player.position = Vector2(tile) * 16 + Vector2(8, 22)
	main.terrain.load_now()
	await _frames(40)
	main.breaker.aim = main.get_canvas_transform() * (Vector2(tile) * 16 + Vector2(8, 5))
	await _frames(3)


func _type(tile: Vector2i) -> String:
	var objects = main.terrain.shown[tile / 32].get_node("Objects")
	return objects.type_of(tile % 32) if objects.get_cell_source_id(tile % 32) >= 0 else ""


func _right_click() -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = true
	event.position = root.get_final_transform() * main.breaker.aim
	Input.parse_input_event(event)
	await _frames(3)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(what: String, ok: bool) -> void:
	failed += int(not ok)
	print("ok   " if ok else "FAIL ", what)
