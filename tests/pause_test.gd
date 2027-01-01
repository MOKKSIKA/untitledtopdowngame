# Run: godot --headless --path . --script res://tests/pause_test.gd
# Add "-- close" to end by closing the window instead of leaving with the Quit button.
# Uses its own folder, so it never touches real worlds.
extends SceneTree

const Worlds := preload("res://menu/worlds.gd")
const FOLDER := "user://test_pause_worlds"

var folder := FOLDER + str(OS.get_process_id())  # so both endings can be tested at once
var a := folder + "/a.json"
var b := folder + "/b.json"
var broken := folder + "/broken.json"
var failed := 0
var last_position := Vector2.INF


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	Worlds.folder = folder
	_write(a, '{"name":"A","other":"kept","seed":1,"position":[0,0]}')
	_write(b, '{"name":"B","position":[5,5]}')
	_write(broken, "[1")

	await _play(a)
	await _walk("move_right")
	var spot := _player().position
	_check("player walked", spot.x > 10)
	_check("world uses the seed from its file", current_scene.terrain.generator.world_seed == 1)
	_check("an older world keeps its land", current_scene.terrain.generator._rivers.is_empty())
	await _press_escape()
	var menu: CanvasLayer = current_scene.get_node("PauseMenu")
	await _walk("move_right")
	_check("Esc pauses the game", menu.visible and paused and _player().position == spot)
	await _press_escape()
	_check("Esc again resumes", not menu.visible and not paused)
	await _press_escape()
	await _click("Resume")
	await _walk("move_down")
	_check("Resume button resumes", not menu.visible and _player().position.y > 10)

	spot = _player().position
	await _press_escape()
	var note: CanvasLayer = current_scene.save_note
	_check("nothing about saving yet", not note.visible)
	await _click("Save")
	var at: Array = JSON.parse_string(FileAccess.get_file_as_string(a)).position
	_check("the Save button saves while paused", paused and menu.visible and Vector2(at[0], at[1]).is_equal_approx(spot))
	_check("and tells so", note.visible and note.label.text == "Saving...")
	await create_timer(0.9).timeout
	_check("then that it is done", note.label.text == "Saved")
	await create_timer(1.8).timeout
	_check("and goes away", not note.visible)
	current_scene.autosave.timeout.emit()
	_check("autosave tells it too", note.visible and note.label.text == "Saving...")
	await _click("MainMenu")
	_check("Main Menu leaves unpaused", current_scene.scene_file_path == "res://menu/main_menu.tscn" and not paused)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a))
	_check("saving keeps the rest of the world file", data.name == "A" and data.other == "kept")

	await _play(b)
	var start: Vector2 = Vector2(current_scene.terrain.generator.find_spawn()) * 16 + Vector2(8, 8)
	_check("old world without a seed gets a new start", _player().position == start)
	var new_seed: int = current_scene.terrain.generator.world_seed
	var in_file = JSON.parse_string(FileAccess.get_file_as_string(b)).get("seed")
	_check("its seed is in the file while still playing, in case the game is killed", in_file is float and int(in_file) == new_seed)
	await _play(a)
	_check("position is back", _player().position.is_equal_approx(spot))
	await _play(broken)
	current_scene.save_and_tell()
	await create_timer(0.9).timeout
	_check("a world that cannot be saved says so", current_scene.save_note.label.text == "Could not save!")
	await _play(b)
	_check("and keeps its seed from then on", current_scene.terrain.generator.world_seed == new_seed)
	_check("damaged file is not overwritten", FileAccess.get_file_as_string(broken) == "[1")

	await _walk("move_left")
	await _press_escape()
	last_position = _player().position.posmod(current_scene.terrain.Generator.SIZE * current_scene.terrain.TILE)  # saved like that, and her random start can be at the edge
	print("failed: ", failed)
	if "close" in OS.get_cmdline_user_args():
		root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		quit(failed)  # what Godot does after that notification
	else:
		await _click("Quit")
		_check("Quit goes to the worlds, unpaused", current_scene.scene_file_path == "res://menu/worlds.tscn" and not paused)
		quit(failed)


func _finalize() -> void:
	var saved: Array = JSON.parse_string(FileAccess.get_file_as_string(b)).get("position", [0, 0])
	var is_same := Vector2(saved[0], saved[1]).is_equal_approx(last_position)
	_check("position is saved on the way out", is_same)
	if not is_same:
		print("saved ", saved, " instead of ", last_position)  # failed once in about 100 runs, for a reason not found
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)


func _check(what: String, ok: bool) -> void:
	failed += int(not ok)
	print("ok   " if ok else "FAIL ", what)


func _write(path: String, text: String) -> void:
	FileAccess.open(path, FileAccess.WRITE).store_string(text)


func _player() -> CharacterBody2D:
	return current_scene.get_node("Player")


func _wait() -> void:
	for i in 5:
		await process_frame


func _play(path: String) -> void:
	change_scene_to_file("res://menu/main_menu.tscn")  # leaves and saves the last world first
	await _wait()
	Worlds.current = path
	change_scene_to_file("res://main.tscn")
	await _wait()


func _walk(action: String) -> void:
	Input.action_press(action)
	for i in 20:
		await physics_frame
	Input.action_release(action)
	for i in 3:
		await physics_frame


func _press_escape() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.physical_keycode = KEY_ESCAPE
		event.pressed = pressed
		Input.parse_input_event(event)
	await _wait()


func _click(button_name: String) -> void:
	var button: Button = current_scene.get_node("PauseMenu/Screen/Center/Items/" + button_name)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = pressed
		root.push_input(event, true)
	await _wait()
