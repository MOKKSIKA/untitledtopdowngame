extends StaticBody2D
## Something that was put down in the world or in a house: a crate, a workbench (see bench.gd), a fence (see fence.gd) or a rock that was moved. Its position is the middle of its foot.

const Inventory := preload("res://inventory/inventory.gd")
const SIZE := 16
const KINDS := {  # by item. The pictures stand on the foot. rect is what the mouse finds, solid what she walks into, tiles how many it takes: wide and deep, up from its foot.
	"crate": {
		tiles = Vector2i(1, 1),
		picture = preload("res://inventory/crate.tres"), frames = Vector2i.ONE,
		rect = Rect2(-8, -16, 16, 16), solid = Rect2(-7, -9, 14, 8), shadow = Vector2i(9, 3),
	},
	"crafting table": {
		tiles = Vector2i(2, 2),
		picture = preload("res://assets/sprites/world/workbenches/crafingtable.png"), frames = Vector2i.ONE,
		rect = Rect2(-15, -38, 30, 36), solid = Rect2(-14, -12, 28, 10), shadow = Vector2i(16, 4),
	},
	"campfire": {
		tiles = Vector2i(2, 2),
		picture = preload("res://assets/sprites/world/workbenches/fireplacespreadsheet.png"), frames = Vector2i(9, 1),
		rect = Rect2(-17, -18, 34, 17), solid = Rect2(-15, -10, 30, 8), shadow = Vector2i(18, 5),
	},
	"crucible": {
		tiles = Vector2i(2, 2),
		picture = preload("res://assets/sprites/world/workbenches/crucible-Sheet.png"), frames = Vector2i(4, 4),
		rect = Rect2(-12, -31, 24, 29), solid = Rect2(-12, -13, 24, 11), shadow = Vector2i(14, 5),
	},
	"mold": {
		tiles = Vector2i(2, 1),
		picture = preload("res://assets/sprites/world/workbenches/mold-Sheet.png"), frames = Vector2i(5, 4), frame = 19,  # the last one is empty
		rect = Rect2(-6, -16, 12, 16), solid = Rect2(-5, -14, 11, 13), shadow = Vector2i(7, 3),
	},
	"loom": {
		tiles = Vector2i(2, 2),
		picture = preload("res://assets/sprites/world/workbenches/loom.png"), frames = Vector2i(2, 1),
		rect = Rect2(-16, -32, 32, 32), solid = Rect2(-14, -10, 28, 9), shadow = Vector2i(16, 4),
	},
	"mill": {
		tiles = Vector2i(2, 2),
		picture = preload("res://assets/sprites/world/workbenches/mill.png"), frames = Vector2i.ONE,
		rect = Rect2(-14, -27, 28, 24), solid = Rect2(-13, -14, 26, 11), shadow = Vector2i(16, 5),
	},
	"pottery table": {
		tiles = Vector2i(2, 2),
		picture = preload("res://assets/sprites/world/workbenches/pottey table.png"), frames = Vector2i(2, 1),  # the second one is empty
		rect = Rect2(-16, -33, 32, 33), solid = Rect2(-15, -14, 30, 12), shadow = Vector2i(17, 5),
	},
	"kiln": {
		tiles = Vector2i(2, 2),
		picture = preload("res://assets/sprites/world/workbenches/kiln.png"), frames = Vector2i(2, 1),
		rect = Rect2(-14, -48, 29, 48), solid = Rect2(-14, -13, 28, 11), shadow = Vector2i(16, 5),
	},
	"deer fur bed": {
		tiles = Vector2i(2, 3),
		picture = preload("res://assets/sprites/world/furniture/deerfurbed.png"), frames = Vector2i.ONE,
		rect = Rect2(-14, -46, 28, 44), solid = Rect2(-14, -34, 28, 31), shadow = Vector2i(16, 4),
	},
	"unfired jug": {
		tiles = Vector2i(2, 2),
		picture = preload("res://assets/sprites/world/furniture/waterjugwet.png"), frames = Vector2i.ONE,
		rect = Rect2(-16, -31, 32, 30), solid = Rect2(-13, -12, 26, 10), shadow = Vector2i(15, 5),
	},
	"jug": {
		tiles = Vector2i(2, 2),
		picture = preload("res://assets/sprites/world/furniture/firedwaterjug.png"), frames = Vector2i(3, 1),
		rect = Rect2(-16, -31, 32, 30), solid = Rect2(-13, -12, 26, 10), shadow = Vector2i(15, 5),
	},
	"half-full jug": {  # only until it is put down, see JUGS in bench.gd
		tiles = Vector2i(2, 2),
		picture = preload("res://assets/sprites/world/furniture/firedwaterjug.png"), frames = Vector2i(3, 1), frame = 1,
		rect = Rect2(-16, -31, 32, 30), solid = Rect2(-13, -12, 26, 10), shadow = Vector2i(15, 5),
	},
	"full jug": {
		tiles = Vector2i(2, 2),
		picture = preload("res://assets/sprites/world/furniture/firedwaterjug.png"), frames = Vector2i(3, 1), frame = 2,
		rect = Rect2(-16, -31, 32, 30), solid = Rect2(-13, -12, 26, 10), shadow = Vector2i(15, 5),
	},
	"fence": {
		tiles = Vector2i(1, 1),
		picture = preload("res://assets/sprites/world/buildings/fenceandgate.png"), frames = Vector2i(6, 4), frame = 20,
		rect = Rect2(-8, -16, 16, 16), solid = Rect2(-8, -8, 16, 5), shadow = Vector2i(4, 2),
	},
	"gate": {
		tiles = Vector2i(1, 1),
		picture = preload("res://assets/sprites/world/buildings/fenceandgate.png"), frames = Vector2i(6, 4), frame = 4,
		rect = Rect2(-8, -16, 16, 16), solid = Rect2(-8, -8, 16, 5), shadow = Vector2i(7, 2),
	},
	"stone anvil": {
		tiles = Vector2i(2, 2),
		picture = preload("res://assets/sprites/items/minerals/stoneanvil.png"), frames = Vector2i.ONE,
		rect = Rect2(-15, -26, 30, 25), solid = Rect2(-13, -13, 26, 11), shadow = Vector2i(16, 5),
	},
	"boulder 1": {
		tiles = Vector2i(2, 2),
		picture = preload("res://assets/sprites/world/resources/minerals/largerock.png"), frames = Vector2i(2, 1), frame = 0,
		rect = Rect2(-15, -26, 30, 25), solid = Rect2(-13, -13, 26, 11), shadow = Vector2i(16, 5),
	},
	"boulder 2": {
		tiles = Vector2i(2, 2),
		picture = preload("res://assets/sprites/world/resources/minerals/largerock.png"), frames = Vector2i(2, 1), frame = 1,
		rect = Rect2(-15, -26, 30, 25), solid = Rect2(-13, -13, 26, 11), shadow = Vector2i(16, 5),
	},
	"limestone rock 1": {
		tiles = Vector2i(2, 2),
		picture = preload("res://assets/sprites/world/resources/minerals/limestone.png"), frames = Vector2i(2, 1), frame = 0,
		rect = Rect2(-15, -26, 30, 25), solid = Rect2(-13, -13, 26, 11), shadow = Vector2i(16, 5),
	},
	"limestone rock 2": {
		tiles = Vector2i(2, 2),
		picture = preload("res://assets/sprites/world/resources/minerals/limestone.png"), frames = Vector2i(2, 1), frame = 1,
		rect = Rect2(-15, -26, 30, 25), solid = Rect2(-13, -13, 26, 11), shadow = Vector2i(16, 5),
	},
}

var item: String
var home := Vector2i(-1, -1)  # tile of the house it is in, see room.gd
var inventory := Inventory.new()
var damage := 0
var pulled := false  # by an animal, see ropes.gd
var shadow: Node2D
var shadow_at := Vector2(0, -1)  # from its foot
var has_shadow := true
var picture := Sprite2D.new()
var shape := CollisionShape2D.new()


func _init(kind: String) -> void:
	item = kind
	inventory.level = 1  # 16 slots
	inventory.slots.resize(Inventory.SLOTS[1])


func _ready() -> void:
	show_picture(picture, item)
	add_child(picture)
	shape.shape = RectangleShape2D.new()
	shape.shape.size = KINDS[item].solid.size
	shape.position = KINDS[item].solid.get_center()
	add_child(shape)


static func show_picture(sprite: Sprite2D, kind: String) -> void:
	sprite.texture = KINDS[kind].picture
	sprite.hframes = KINDS[kind].frames.x
	sprite.vframes = KINDS[kind].frames.y
	sprite.frame = KINDS[kind].get("frame", 0)
	sprite.position = Vector2(0, -sprite.texture.get_height() / sprite.vframes / 2.0)


func is_fence() -> bool:
	return item in ["fence", "gate"]


## Only a gate can be.
func is_open() -> bool:
	return false


func is_rock() -> bool:
	return item.begins_with("boulder") or item.begins_with("limestone rock")


## Whether the mouse shows what is in it.
func is_container() -> bool:
	return item == "crate"


## What is in it besides items.
func amount() -> String:
	return "Empty"


func rect() -> Rect2:
	return Rect2(position + KINDS[item].rect.position, KINDS[item].rect.size)


## Adds to its damage and returns the total. An amount of 0 only looks it up.
func hit(amount: int) -> int:
	if amount > 0:
		damage += amount
		var shake := create_tween()
		for x in [1, -1, 0]:
			shake.tween_property(picture, "position:x", float(x), 0.05)
	return damage
