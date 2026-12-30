extends Node
## Uses the drawn arrow as the mouse pointer, everywhere in the game.

const ARROW := preload("res://assets/sprites/ui/cursor/normal.png")
const SCALE := 3


func _ready() -> void:
	var image := ARROW.get_image()
	image.resize(image.get_width() * SCALE, image.get_height() * SCALE, Image.INTERPOLATE_NEAREST)
	Input.set_custom_mouse_cursor(image)
