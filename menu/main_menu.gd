extends Control

const Settings := preload("res://menu/settings.gd")


func _ready() -> void:
	Settings.apply_saved(get_window())
	$Center/Items/Worlds.grab_focus()


func _on_worlds_pressed() -> void:
	get_tree().change_scene_to_file("res://menu/worlds.tscn")


func _on_settings_pressed() -> void:
	get_tree().change_scene_to_file("res://menu/settings.tscn")


func _on_quit_pressed() -> void:
	get_tree().quit()
