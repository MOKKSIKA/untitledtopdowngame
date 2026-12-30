extends StaticBody2D
## A crate standing in the world or in a house, with things in it. Its position is the middle of its foot.

const Inventory := preload("res://inventory/inventory.gd")
const PICTURE := preload("res://inventory/crate.tres")
const SIZE := 16
const SOLID := Rect2(-7, -9, 14, 8)

var home := Vector2i(-1, -1)  # tile of the house it is in, see room.gd
var inventory := Inventory.new()
var damage := 0
var shadow: Node2D
var picture := Sprite2D.new()


func _init() -> void:
	inventory.level = 1  # 16 slots
	inventory.slots.resize(Inventory.SLOTS[1])


func _ready() -> void:
	picture.texture = PICTURE
	picture.position.y = -SIZE / 2.0
	add_child(picture)
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = SOLID.size
	shape.position = SOLID.get_center()
	add_child(shape)


func rect() -> Rect2:
	return Rect2(position - Vector2(SIZE / 2.0, SIZE), Vector2(SIZE, SIZE))


## Adds to its damage and returns the total. An amount of 0 only looks it up.
func hit(amount: int) -> int:
	if amount > 0:
		damage += amount
		var shake := create_tween()
		for x in [1, -1, 0]:
			shake.tween_property(picture, "position:x", float(x), 0.05)
	return damage
