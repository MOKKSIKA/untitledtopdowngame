extends Node2D
## The inside of a house. It covers the world around the door while she is in there.

const SHEET := preload("res://assets/sprites/world/buildings/houses/interior1.png")
const WALLPAPER := Rect2(48, 16, 16, 32)
const FLOOR := Rect2(48, 0, 16, 16)
const FRAME := Rect2(13, 13, 22, 22)
const EDGE := 3  # pixels, how thick the frame is
const SKIRTING := Rect2(16, 13, 16, 3)  # the frame's upper edge, along the foot of the wall
const SIZES := {0: Vector2i(7, 5), 5: Vector2i(8, 5), 10: Vector2i(8, 5), 15: Vector2i(12, 5)}  # atlas x of the house -> tiles of floor
const HUT := Vector2i(5, 4)
const TILE := 16
const WALL := 2 * TILE
const EXIT := Vector2(24, 10)  # pixels, the opening at the bottom
const OUTSIDE := Vector2i(-1, -1)
const DOOR_START := 0.25  # seconds, skips the quiet start of the sound
const WORLD_LAYER := 1
const ROOM_LAYER := 2

var home := OUTSIDE  # tile of the house she is in, inside the world
var last := OUTSIDE  # the house she was in last. She wakes up there after fainting
var area := Vector2.ZERO  # pixels of floor. The middle of its lower edge is at this node.
var doorstep := Vector2.ZERO  # where she comes out again
var frame := StyleBoxTexture.new()

@onready var walls: StaticBody2D = $Walls
@onready var door: AudioStreamPlayer = $Door
@onready var main := get_parent()


func _ready() -> void:
	frame.texture = SHEET
	frame.region_rect = FRAME
	frame.set_texture_margin_all(EDGE)
	frame.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	frame.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	frame.draw_center = false


func is_inside() -> bool:
	return home != OUTSIDE


func enter(item: Dictionary) -> void:
	var player: CharacterBody2D = main.player
	var front: Vector2 = main.terrain.foot_of(item) + Vector2(0, 14)
	doorstep = player.position if player.test_move(Transform2D(0, front), Vector2.ZERO, null, 0.08, true) else front
	home = main.terrain.tile_of(item)
	last = home
	var kind: int = main.terrain.buildings[home]
	area = (HUT if kind >= main.terrain.Objects.HUTS else SIZES[main.terrain.Objects.BUILDINGS[kind].y]) * TILE
	position = front.round()
	_place_walls()
	queue_redraw()
	player.position = position - Vector2(0, 6)
	main.inventory_screen.say("Walk down to leave")
	_switch(true)


func leave() -> void:
	home = OUTSIDE
	main.player.position = doorstep
	_switch(false)


func _switch(inside: bool) -> void:
	visible = inside
	main.terrain.hidden_away = inside
	main.player.collision_mask = ROOM_LAYER if inside else WORLD_LAYER
	door.play(DOOR_START)


func _physics_process(_delta: float) -> void:
	if is_inside() and main.player.position.y > position.y + EXIT.y - 1:
		leave()


func floor_corner() -> Vector2:
	return position - Vector2(area.x / 2, area.y)


## Whether something can stand there, without blocking the way out.
func has_space(rect: Rect2) -> bool:
	var way_out := Rect2(position - Vector2(EXIT.x / 2, TILE), Vector2(EXIT.x, TILE))
	return Rect2(floor_corner(), area).encloses(rect) and not way_out.intersects(rect)


## The closest place on the floor.
func keep_in(point: Vector2) -> Vector2:
	var corner := floor_corner()
	return point.clamp(corner + Vector2(6, 6), corner + area - Vector2(6, 4))


func _place_walls() -> void:
	var half := area.x / 2
	var thick := 32.0
	var rects := [
		Rect2(-half - thick, -area.y - thick, area.x + thick * 2, thick),
		Rect2(-half - thick, -area.y, thick, area.y),
		Rect2(half, -area.y, thick, area.y),
		Rect2(-half - thick, 0, half + thick - EXIT.x / 2, thick),
		Rect2(EXIT.x / 2, 0, half + thick - EXIT.x / 2, thick),
	]
	for i in rects.size():
		var wall: CollisionShape2D = walls.get_child(i)
		wall.position = rects[i].get_center()
		wall.shape.size = rects[i].size


func _draw() -> void:
	if not is_inside():
		return
	var corner := Vector2(-area.x / 2, -area.y)
	draw_rect(Rect2(-2000, -2000, 4000, 4000), Color.BLACK)
	var opening := Rect2(-EXIT.x / 2, 0, EXIT.x, EXIT.y)
	draw_style_box(frame, opening.grow_individual(EDGE, 0, EDGE, EDGE))
	draw_style_box(frame, Rect2(corner - Vector2(0, WALL), area + Vector2(0, WALL)).grow(EDGE))
	_tile(WALLPAPER, Rect2(corner - Vector2(0, WALL), Vector2(area.x, WALL)))
	_tile(FLOOR, Rect2(corner, area))
	_tile(FLOOR, Rect2(opening.position, EXIT + Vector2(0, EDGE)))
	_tile(SKIRTING, Rect2(corner - Vector2(0, EDGE), Vector2(area.x, EDGE)))


# Fills an area with a piece of the sheet, cut off where it ends.
func _tile(piece: Rect2, fill: Rect2) -> void:
	var y := 0.0
	while y < fill.size.y:
		var x := 0.0
		while x < fill.size.x:
			var part := piece.size.min(fill.size - Vector2(x, y))
			draw_texture_rect_region(SHEET, Rect2(fill.position + Vector2(x, y), part), Rect2(piece.position, part))
			x += piece.size.x
		y += piece.size.y
