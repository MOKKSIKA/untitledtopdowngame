# Run: godot --headless --path . --script res://tests/main_menu_test.gd
# Clicks Worlds, then Quit. Passes if it prints both "ok" lines and exits with code 0.
extends SceneTree

var quit_clicked := false


func _initialize() -> void:
	var menu: String = ProjectSettings.get_setting("application/run/main_scene")
	change_scene_to_file(menu)
	await _wait()
	await _click("Worlds")
	var in_worlds := current_scene != null and current_scene.scene_file_path == "res://menu/worlds.tscn"
	print("ok   Worlds opens the world list" if in_worlds else "FAIL Worlds")
	if not in_worlds:
		quit(1)
		return
	change_scene_to_file(menu)
	await _wait()
	quit_clicked = true
	await _click("Quit")
	print("FAIL Quit")
	quit(1)


func _finalize() -> void:
	if quit_clicked:
		print("ok   Quit closes the game")


func _wait() -> void:
	for i in 5:
		await process_frame


func _click(button_name: String) -> void:
	var button: Button = current_scene.get_node("Center/Items/" + button_name)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = pressed
		root.push_input(event, true)
	await _wait()
