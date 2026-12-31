extends "res://world/crate.gd"
## A piece of fence or a gate, one tile each. They join with what is next to them.
## A gate stands between two fences, turns the way they run, and opens with a right click.

const GATE := "gate"
const TILE := Vector2i(16, 16)
const LEFT_POST := 3  # pictures of the fences at both ends of a gate
const RIGHT_POST := 5
const FRONT := 4  # of the closed gate
const SIDE := 15
const NOTHING := 10
const OPEN := {  # part of the sheet, and where it is from the corner of the tile
	"left": [Rect2(16, 32, 16, 32), Vector2(0, -16)],
	"right": [Rect2(80, 16, 16, 32), Vector2(0, -16)],
	"side": [Rect2(64, 48, 32, 16), Vector2(0, 0)],
}
enum {CLOSED, LEFT, RIGHT}  # shut, or open with its hinge on that side

var state := CLOSED
var upright := false  # a gate in a fence that runs up and down
var parts: Array[Sprite2D] = []  # what a gate adds to a fence on its left and right
var leaf := Sprite2D.new()  # the open gate

@onready var main: Node2D = get_parent().main


func _ready() -> void:
	super()
	shadow_at = Vector2(0, -4)
	for frame in [LEFT_POST, RIGHT_POST]:
		var part := Sprite2D.new()
		part.texture = picture.texture
		part.hframes = picture.hframes
		part.vframes = picture.vframes
		part.frame = frame
		picture.add_child(part)
		parts.append(part)
	leaf.texture = picture.texture
	leaf.region_enabled = true
	leaf.centered = false
	picture.add_child(leaf)


func is_open() -> bool:
	return state != CLOSED


func tile() -> Vector2i:
	return Vector2i(((position - Vector2(0, 8)) / Vector2(TILE)).floor())


func hint() -> String:
	return "" if item != GATE else "Right-click to close" if is_open() else "Right-click to open"


func use() -> void:
	if item != GATE:
		main.hunger.eat()
	elif is_open() and main.crates.is_someone_in(Rect2(tile() * TILE, TILE)):
		main.inventory_screen.say("Something is in the way")
	else:
		state = CLOSED if is_open() else LEFT if main.player.position.x > position.x else RIGHT
		main.crates.arrange()
		main.inventory_screen.say(hint())


## Before all of them join. fences: tile inside the world -> fence.
func turn(fences: Dictionary) -> void:
	var beside := int(_next(fences, Vector2i.LEFT) != null) + int(_next(fences, Vector2i.RIGHT) != null)
	var along := int(_next(fences, Vector2i.UP) != null) + int(_next(fences, Vector2i.DOWN) != null)
	upright = item == GATE and along > beside


func join(fences: Dictionary) -> void:
	var right := _joins(fences, Vector2i.RIGHT)
	var left := _joins(fences, Vector2i.LEFT)
	var up := _joins(fences, Vector2i.UP)
	var down := _joins(fences, Vector2i.DOWN)
	leaf.visible = is_open()
	parts[0].visible = false
	parts[1].visible = false
	if item == GATE:
		picture.frame = NOTHING if is_open() else SIDE if upright else FRONT
		var look: Array = OPEN["side" if upright else "left" if state == LEFT else "right"]
		leaf.region_rect = look[0]
		leaf.position = look[1] - Vector2(8, 8)
		_block(Rect2(-3, -16, 6, 16) if upright else Rect2(-8, -8, 16, 5))
		shape.disabled = is_open()
		has_shadow = is_open() == upright  # seen from the side it is as thin as a post
		shadow_at.x = 5 if is_open() else 0
		return
	var next := _next(fences, Vector2i.RIGHT)
	if right and next.item == GATE:
		parts[0].visible = next.state != RIGHT
		right = false
	next = _next(fences, Vector2i.LEFT)
	if left and next.item == GATE:
		parts[1].visible = next.state != LEFT
		left = false
	next = _next(fences, Vector2i.DOWN)
	if down and next.item == GATE and next.is_open():
		down = false
	picture.frame = _post(right, down, left)
	var from := Vector2(-8 if left else -3, -16 if up else -8)
	_block(Rect2(from, Vector2(8 if right else 3, 0 if down else -3) - from))


# The picture of a post with rails to these sides. A rail up belongs to the post above.
static func _post(right: bool, down: bool, left: bool) -> int:
	if right and left:
		return 7 if down else 1
	if right:
		return 0 if down else 12
	if left:
		return 2 if down else 14
	return 18 if down else 20


func _block(area: Rect2) -> void:
	shape.shape.size = area.size
	shape.position = area.get_center()


func _next(fences: Dictionary, way: Vector2i) -> Node2D:
	return fences.get(main.terrain.inside(tile() + way))


func _joins(fences: Dictionary, way: Vector2i) -> bool:
	var next := _next(fences, way)
	return next != null and (next.item != GATE or next.upright == (way.x == 0))
