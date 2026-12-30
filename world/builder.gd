extends Node2D
## Shows a building or crate at the mouse while a blueprint sheet or crate is selected in the hotbar, and places it.

const SHEET := "primitive blueprint sheet"
const CRATE := "crate"
const REACH := 110.0  # pixels from the feet to the middle of the front wall
const FITS := Color(0.6, 1, 0.6, 0.7)
const BLOCKED := Color(1, 0.4, 0.4, 0.6)

var kind := 0  # index in Objects.BUILDINGS
var tile := Vector2i.ZERO
var item := ""  # what is being placed
var fits := false

@onready var picture: Sprite2D = $Picture
@onready var main := get_parent()


func _process(_delta: float) -> void:
	var last := item
	item = main.inventory_screen.selected_item()
	# A crate can also stand in a house. Pointing at a door or another crate is for using those.
	var can_use: bool = not main.room.is_inside() if item == SHEET else item == CRATE and main.breaker.target.is_empty()
	visible = can_use and not main.is_screen_open()
	if not visible:
		return
	if item != last:
		main.inventory_screen.say("Click to build, right-click for the next building" if item == SHEET else "Click to put it down")
	var point: Vector2 = get_canvas_transform().affine_inverse() * main.breaker.aim
	if item == CRATE:
		var foot: Vector2 = main.crates.snap(point)
		fits = main.crates.can_place(foot)
		picture.region_enabled = false
		picture.texture = main.crates.Crate.PICTURE
		picture.position = foot - Vector2(0, main.crates.Crate.SIZE / 2.0)
		_finish(foot)
		return
	tile = Vector2i((point / main.terrain.TILE).floor())
	var middle: Vector2 = (Vector2(tile) + Vector2(0.5, 0.5)) * main.terrain.TILE
	fits = middle.distance_to(main.player.position) < REACH and main.terrain.can_build(kind, tile)
	main.terrain.show_building(picture, kind, tile)
	_finish(middle)


func _finish(foot: Vector2) -> void:
	picture.modulate = FITS if fits else BLOCKED
	if Input.is_action_just_pressed("hit") and not main.inventory_screen.is_on_hotbar(main.breaker.aim):
		place(foot)


func place(foot: Vector2) -> void:
	if not fits:
		main.inventory_screen.say("No room for it here")
		return
	if item == CRATE:
		main.crates.place(foot)
	else:
		main.terrain.build(kind, tile)
		main.drops.clear_area(Rect2(main.terrain.footprint(kind, tile)))
	main.inventory.remove_from(main.inventory_screen.selected, 1)
	main.breaker.released = false  # the same click should not hit what was placed


func _unhandled_input(event: InputEvent) -> void:
	if visible and item == SHEET and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		kind = (kind + 1) % main.terrain.Objects.BUILDINGS.size()
