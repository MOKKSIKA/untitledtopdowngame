extends Control

static var file := "user://settings.cfg"

@onready var volume: HSlider = $Center/Items/Volume/Slider
@onready var volume_value: Label = $Center/Items/Volume/Value
@onready var fullscreen: Button = $Center/Items/Fullscreen


# Called by the main menu, so saved settings are active from the start of the game.
static func apply_saved(window: Window) -> void:
	var config := ConfigFile.new()
	if config.load(file) != OK:
		return  # nothing saved yet, keep the defaults
	AudioServer.set_bus_volume_linear(0, clampf(config.get_value("audio", "volume", 1.0), 0.0, 1.0))
	_set_fullscreen(window, config.get_value("display", "fullscreen", false))


static func _set_fullscreen(window: Window, on: bool) -> void:
	if on != (window.mode == Window.MODE_FULLSCREEN):
		window.mode = Window.MODE_FULLSCREEN if on else Window.MODE_WINDOWED


func _ready() -> void:
	volume.value = AudioServer.get_bus_volume_linear(0) * 100
	_on_volume_changed(volume.value)
	fullscreen.button_pressed = get_window().mode == Window.MODE_FULLSCREEN
	volume.grab_focus()


# Also runs when the window is closed, so changes are never lost.
func _exit_tree() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "volume", volume.value / 100)
	config.set_value("display", "fullscreen", fullscreen.button_pressed)
	var error := config.save(file)
	if error != OK:
		push_error("Settings could not be saved: " + error_string(error))


func _on_volume_changed(value: float) -> void:
	AudioServer.set_bus_volume_linear(0, value / 100)
	volume_value.text = "%d%%" % value


func _on_fullscreen_toggled(on: bool) -> void:
	fullscreen.text = "Fullscreen: On" if on else "Fullscreen: Off"
	_set_fullscreen(get_window(), on)


func _on_back() -> void:
	get_tree().change_scene_to_file("res://menu/main_menu.tscn")
