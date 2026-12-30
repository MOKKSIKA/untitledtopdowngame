extends Node2D
## Marks the resource under the mouse. Holding left click breaks it, right click interacts with it.

const RESOURCES := {  # type in object_tiles.tres -> hp, item it drops, how many (or least and most)
	"birch": [8, "wood", 3],
	"oak": [10, "wood", 4],
	"pine": [8, "wood", 3],
	"redwood": [16, "wood", 6],
	"spruce": [8, "wood", 3],
	"willow": [8, "wood", 3],
	"stump": [4, "wood", 1],
	"crafting stump": [8, "stone", 1],
	"crate": [6, "crate", 1],
	"crafting table": [8, "crafting table", 1],
	"campfire": [6, "campfire", 1],
	"crucible": [10, "crucible", 1],
	"mold": [4, "mold", 1],
	"stone anvil": [12, "stone anvil", 1],
	"boulder 1": [12, "stone", 4],
	"boulder 2": [12, "stone", 4],
	"limestone rock 1": [12, "limestone", 3],
	"limestone rock 2": [12, "limestone", 3],
	"ground": [3, "clay", 1],  # only with a shovel
	"blueberry": [2, "blueberry", 2],
	"raspberry": [2, "raspberry", 2],
	"bush": [2, "blueberry", 0],  # already picked
	"flax": [2, "flax", 2, 3],
	"rye": [2, "rye", 1],
	"flint": [3, "flint", 1],
	"stone": [3, "stone", 1],
	"malachite": [4, "malachite", 1],
	"obsidian": [4, "obsidian", 1],
	"quartz": [4, "quartz", 1],
	"sulfur": [4, "sulfur", 1],
	"large rock": [12, "stone", 4],
	"limestone": [12, "limestone", 3],
	"salt": [8, "salt", 3],
	"cassiterite": [14, "cassiterite", 3],
	"pyrite": [14, "pyrite", 3],
}
const BERRIES := ["blueberry", "raspberry"]
const DAMAGE := 1  # with bare hands or the wrong tool
const KNIVES := {"flint knife": 2, "obsidian knife": 3}  # damage to plants, trees and stumps
const HAMMERS := {"stone hammer": 3}  # damage to stone
const SHEARS := "copper shears"  # give more wool than a knife
const STONE_BENCHES := ["crucible", "mold", "stone anvil", "boulder 1", "boulder 2", "limestone rock 1", "limestone rock 2"]
const SHOVEL := "stone shovel"
const HIT_TIME := 0.35  # seconds between hits
# Seconds, skips the quiet start of a sound so it is heard right with the hit.
const WOOD_HIT_START := 0.17
const STONE_HIT_START := 0.3
const BOULDER_HIT_START := 0.32
const DIGS := [
	preload("res://assets/audio/sound effects/hits/dig1.wav"),
	preload("res://assets/audio/sound effects/hits/dig2.wav"),
	preload("res://assets/audio/sound effects/hits/dig3.wav"),
	preload("res://assets/audio/sound effects/hits/dig4.wav"),
	preload("res://assets/audio/sound effects/hits/dig5.wav"),
]
const BOULDER_HP := 8  # stone with at least this much sounds like a boulder
const REACH := 40.0  # pixels from the feet to the roots
const FRAME_TIME := 0.4  # seconds per picture of the selection frame
const BAR := Vector2(16, 3)
const BAR_HEIGHT := 44.0  # at most this far above the roots, so it is over her head and still in view at tall trees

var target := {}  # see world.gd find_target
var aim := Vector2.ZERO  # mouse position on the screen
var cooldown := 0.0
var released := true  # the button, since something broke: so a stump is not hit right after its tree
var time := 0.0

@onready var frame: NinePatchRect = $Frame
@onready var wood_hit: AudioStreamPlayer = $WoodHit
@onready var stone_hit: AudioStreamPlayer = $StoneHit
@onready var boulder_hit: AudioStreamPlayer = $BoulderHit
@onready var dig: AudioStreamPlayer = $Dig
@onready var boulder_break: AudioStreamPlayer = $BoulderBreak
@onready var main := get_parent()


func _ready() -> void:
	aim = get_viewport().get_mouse_position()


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		aim = event.position


func _process(delta: float) -> void:
	time += delta
	cooldown -= delta
	released = released or not Input.is_action_pressed("hit")
	var point := get_canvas_transform().affine_inverse() * aim
	var last := target
	var on_hotbar: bool = main.inventory_screen.is_on_hotbar(aim)
	if on_hotbar:
		released = false  # a click on a slot should not hit anything, also not when it is dragged off
	var busy: bool = on_hotbar or main.is_screen_open() or main.builder.BLUEPRINTS.has(main.inventory_screen.selected_item())
	target = {} if busy else _find(point)
	if target and target != last:
		var tie: Array = main.ropes.action(target)
		if tie:
			main.inventory_screen.say(tie[0])
		elif target.type == "crafting stump":
			main.inventory_screen.say("Right-click to craft")
		elif target.type == "door":
			main.inventory_screen.say("Right-click to go in")
		elif target.type == "crate":
			main.inventory_screen.say("Right-click to open")
		elif target.has("crate"):
			main.inventory_screen.say(target.crate.hint())
		elif target.type == "sheep" and main.animals.has_wool(target.animal):
			main.inventory_screen.say("Right-click to shear it" if can_shear() else "Shear it with a knife or shears")
		elif target.type in BERRIES:
			main.inventory_screen.say("Right-click to pick the berries")
		elif _can_make_crafting():
			main.inventory_screen.say("Right-click to make a crafting stump")
	visible = not target.is_empty()
	if target.is_empty():
		return
	if target.type != "door" and cooldown <= 0.0 and released and Input.is_action_pressed("hit"):
		cooldown = HIT_TIME
		hit()
	if target.is_empty():
		return
	var rect: Rect2 = (target.animal.rect() if target.has("animal") else target.crate.rect() if target.has("crate") else main.terrain.target_rect(target)).grow(2)
	frame.position = rect.position
	frame.size = rect.size
	frame.region_rect.position.x = 16 * (int(time / FRAME_TIME) % 2)
	queue_redraw()


func _find(point: Vector2) -> Dictionary:
	var crate: Node2D = main.crates.at(point)
	if crate:
		return {type = crate.item, crate = crate}
	if main.room.is_inside():
		return {}
	var animal: Node2D = null if main.crates.Crate.KINDS.has(main.inventory_screen.selected_item()) else main.animals.at(point)
	if animal:
		return {type = animal.kind, animal = animal}
	var found: Dictionary = main.terrain.find_target(point, REACH)
	if found.get("type") == "building":
		return main.terrain.find_door(found, point)  # nothing else of a house can be used, and nothing behind it can be reached
	if main.crates.Crate.KINDS.has(main.inventory_screen.selected_item()):
		return {}  # a click puts it down
	if found.is_empty() and main.inventory_screen.selected_item() == SHOVEL:
		return main.terrain.find_ground(point, REACH)
	return found


func hit() -> void:
	if target.has("animal"):
		if not target.animal.data.has("hp"):
			return
		if target.animal.hit(KNIVES.get(main.inventory_screen.selected_item(), DAMAGE)) >= target.animal.data.hp:
			main.animals.kill(target.animal)
			released = false
			target = {}
			visible = false
		return
	if target.has("crate"):
		if target.crate.is_rock():
			boulder_hit.play(BOULDER_HIT_START)
		elif _is_stone():
			stone_hit.play(STONE_HIT_START)
		else:
			wood_hit.play(WOOD_HIT_START)
		if target.crate.hit(_strength()) >= RESOURCES[target.type][0]:
			main.crates.break_open(target.crate)
			released = false
			target = {}
			visible = false
		return
	var resource: Array = RESOURCES[target.type]
	if target.type == "ground":
		dig.stream = DIGS.pick_random()
		dig.play()
	if resource[1] == "wood" or target.type == "crafting stump":
		wood_hit.play(WOOD_HIT_START)
	var is_boulder: bool = _is_stone() and resource[0] >= BOULDER_HP
	if is_boulder:
		boulder_hit.play(BOULDER_HIT_START)
	elif _is_stone():
		stone_hit.play(STONE_HIT_START)
	if main.terrain.damage(target, _strength()) < resource[0]:
		return
	if is_boulder:
		boulder_break.play()
	main.drops.scatter(resource[1], randi_range(resource[2], resource.back()), main.terrain.foot_of(target))
	main.terrain.remove(target)
	released = target.type == "ground"  # holding the button digs on where the mouse goes
	target = {}
	visible = false


func _is_stone() -> bool:
	return target.type in STONE_BENCHES if target.has("crate") else main.terrain.is_stone(target)


func _strength() -> int:
	var tools := HAMMERS if _is_stone() else KNIVES
	return tools.get(main.inventory_screen.selected_item(), DAMAGE)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		interact()


func interact() -> void:
	if main.is_screen_open():
		return
	var tie: Array = main.ropes.action(target)
	if target.is_empty():
		main.hunger.eat()
	elif tie.size() == 2:
		tie[1].call()
	elif target.type == "crafting stump":
		main.crafting_screen.open(main.terrain.target_rect(target).get_center())
	elif target.type == "crate":
		main.crates.open(target.crate)
	elif target.has("crate"):
		target.crate.use()
	elif target.type == "door":
		main.room.enter(target)
		target = {}
		visible = false
	elif target.type == "sheep" and can_shear() and main.animals.has_wool(target.animal):
		main.animals.shear(target.animal)
	elif target.type in BERRIES:
		var amount := randi_range(RESOURCES[target.type][2], RESOURCES[target.type].back())
		if main.inventory.add(target.type, amount):
			main.inventory_screen.say("+%d %s" % [amount, target.type])
			main.terrain.pick_berries(target)
		else:
			main.inventory_screen.say("No room for " + target.type)
	elif _can_make_crafting():
		main.inventory.remove_from(main.inventory_screen.selected, 1)
		main.terrain.make_crafting(target)
	else:
		main.hunger.eat()


func can_shear() -> bool:
	return KNIVES.has(main.inventory_screen.selected_item()) or main.inventory_screen.selected_item() == SHEARS


func _can_make_crafting() -> bool:
	return target.type == "stump" and main.inventory_screen.selected_item() == "stone"


# Bar with what is left of its hp, once it has been hit.
func _draw() -> void:
	if target.is_empty() or target.type == "door" or (target.has("animal") and not target.animal.data.has("hp")):
		return
	var hp: float = target.animal.data.hp if target.has("animal") else RESOURCES[target.type][0]
	var left: float = hp - (target.animal.hit(0) if target.has("animal") else target.crate.hit(0) if target.has("crate") else main.terrain.damage(target, 0))
	if left == hp:
		return
	var top := maxf(frame.position.y - BAR.y - 3, frame.position.y + frame.size.y - BAR_HEIGHT)
	var corner := Vector2(frame.position.x + (frame.size.x - BAR.x) / 2, top).round()
	draw_rect(Rect2(corner - Vector2.ONE, BAR + Vector2(2, 2)), Color(0.18, 0.13, 0.1))
	draw_rect(Rect2(corner, Vector2(BAR.x * left / hp, BAR.y)), Color(0.85, 0.25, 0.25))
