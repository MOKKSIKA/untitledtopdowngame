# Run: godot --path . --script res://tests/settings_test.gd
# Needs a real window, so no --headless: it goes fullscreen for a moment.
# Uses its own file, so it never touches real settings.
extends SceneTree

const Settings := preload("res://menu/settings.gd")
const FILE := "user://test_settings.cfg"

var failed := 0


func _initialize() -> void:
	Settings.file = FILE
	DirAccess.remove_absolute(FILE)
	await _open("main_menu")
	_check("defaults without a file", _state() == [100, false])
	current_scene.get_node("Center/Items/Settings").pressed.emit()
	await _wait()
	_check("menu button opens settings", current_scene.scene_file_path == "res://menu/settings.tscn")

	current_scene.get_node("Center/Items/Volume/Slider").value = 30
	current_scene.get_node("Center/Items/Fullscreen").button_pressed = true
	await _wait()
	_check("changes apply at once", _state() == [30, true])
	current_scene.get_node("Center/Items/Back").pressed.emit()
	await _wait()
	_check("back returns to the menu", current_scene.scene_file_path == "res://menu/main_menu.tscn")

	# Same as closing and starting the game again.
	AudioServer.set_bus_volume_linear(0, 1.0)
	root.mode = Window.MODE_WINDOWED
	await _wait()
	await _open("main_menu")
	_check("saved settings return on start", _state() == [30, true])

	await _open("settings")
	var slider: HSlider = current_scene.get_node("Center/Items/Volume/Slider")
	var button: Button = current_scene.get_node("Center/Items/Fullscreen")
	_check("screen shows the saved settings", slider.value == 30 and button.text == "Fullscreen: On")
	slider.value = 0
	button.button_pressed = false
	await _wait()
	_check("mute and windowed", _state() == [0, false])

	change_scene_to_file("res://menu/main_menu.tscn")
	await _wait()
	DirAccess.remove_absolute(FILE)
	print("failed: ", failed)
	quit(failed)


func _state() -> Array:
	return [roundi(AudioServer.get_bus_volume_linear(0) * 100), root.mode == Window.MODE_FULLSCREEN]


func _check(what: String, ok: bool) -> void:
	failed += int(not ok)
	print("ok   " if ok else "FAIL ", what, "" if ok else " " + str(_state()))


func _open(scene: String) -> void:
	change_scene_to_file("res://menu/%s.tscn" % scene)
	await _wait()


func _wait() -> void:
	for i in 10:
		await process_frame
