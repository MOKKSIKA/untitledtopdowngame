extends CanvasLayer


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_set_paused(not visible)
		get_viewport().set_input_as_handled()


func _set_paused(on: bool) -> void:
	visible = on
	get_tree().paused = on
	if on:
		$Screen/Center/Items/Resume.grab_focus()


func _on_resume() -> void:
	_set_paused(false)


func _on_save() -> void:
	get_parent().save_and_tell()


func _on_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://menu/main_menu.tscn")


# The world saves itself when it is left, see main.gd.
func _on_quit() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://menu/worlds.tscn")
