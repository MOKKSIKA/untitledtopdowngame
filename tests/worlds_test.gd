# Run: godot --headless --path . --script res://tests/worlds_test.gd
# Uses its own folder, so it never touches real worlds.
extends SceneTree

const Worlds := preload("res://menu/worlds.gd")
const FOLDER := "user://test_worlds"

var failed := 0


func _initialize() -> void:
	Worlds.folder = FOLDER
	_clean()
	await _open()
	_check("empty list cannot play or delete", _button("Actions/Play").disabled and _button("Actions/Delete").disabled)
	await _create("   ")
	_check("blank name is refused", _names() == [])
	await _create("  First ")
	await _create("Same/\"name\"")
	await _create("Same/\"name\"")
	_check("creates worlds, newest selected", _names() == ["First", "Same/\"name\"", "Same/\"name\""] and _list().is_selected(2))

	var seeds := {}
	for i in 3:
		seeds[JSON.parse_string(FileAccess.get_file_as_string(_list().get_item_metadata(i))).seed] = true
	_check("every world gets its own seed", seeds.size() == 3)
	_check("new worlds have the newest shape", JSON.parse_string(FileAccess.get_file_as_string(_list().get_item_metadata(0))).get("shape") == 3.0)

	await _open()
	_check("worlds are still there after reopening", _names().size() == 3)

	_list().select(1)
	await _click("Actions/Delete")
	var dialog: ConfirmationDialog = current_scene.get_node("Confirm")
	_check("delete asks first", dialog.visible and _names().size() == 3 and dialog.get_cancel_button().has_focus())
	dialog.get_cancel_button().pressed.emit()
	await _wait()
	_check("cancel keeps the world", _names().size() == 3)
	_list().select(0)
	await _click("Actions/Delete")
	dialog.get_ok_button().pressed.emit()
	await _wait()
	_check("confirm deletes only that world", _names() == ["Same/\"name\"", "Same/\"name\""])

	FileAccess.open(FOLDER + "/broken.json", FileAccess.WRITE).store_string("[1")
	await _open()
	_check("damaged file is listed by file name", _names().has("broken.json"))

	_list().select(1)
	var picked: String = _list().get_item_metadata(1)
	await _click("Actions/Play")
	_check("play opens the picked world", current_scene.scene_file_path == "res://main.tscn" and Worlds.current == picked)
	await _open()
	await _click("Actions/Back")
	_check("back returns to the menu", current_scene.scene_file_path == "res://menu/main_menu.tscn")

	_clean()
	DirAccess.remove_absolute(FOLDER)
	print("failed: ", failed)
	quit(failed)


func _check(what: String, ok: bool) -> void:
	failed += int(not ok)
	print("ok   " if ok else "FAIL ", what)


func _clean() -> void:
	for file in DirAccess.get_files_at(FOLDER) if DirAccess.dir_exists_absolute(FOLDER) else PackedStringArray():
		DirAccess.remove_absolute(FOLDER.path_join(file))


func _open() -> void:
	change_scene_to_file("res://menu/worlds.tscn")
	await _wait()


func _wait() -> void:
	for i in 5:
		await process_frame


func _list() -> ItemList:
	return current_scene.get_node("Center/Items/List")


func _button(path: String) -> Button:
	return current_scene.get_node("Center/Items/" + path)


func _names() -> Array:
	return range(_list().item_count).map(func(i): return _list().get_item_text(i))


func _create(world_name: String) -> void:
	var input: LineEdit = current_scene.get_node("Center/Items/New/Name")
	input.text = world_name
	input.text_changed.emit(world_name)
	await _click("New/Create")


func _click(path: String) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = _button(path).get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = pressed
		root.push_input(event, true)
	await _wait()
