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
	"loom": [8, "loom", 1],
	"stone anvil": [12, "stone anvil", 1],
	"boulder 1": [12, "stone", 4],
	"boulder 2": [12, "stone", 4],
	"limestone rock 1": [12, "limestone", 3],
	"limestone rock 2": [12, "limestone", 3],
	"fence": [4, "wood", 2],
	"gate": [6, "wood", 4],
	"ground": [3, "clay", 1],  # only with a shovel. A hoe makes farmland of it instead
	"blueberry": [2, "blueberry", 2],
	"raspberry": [2, "raspberry", 2],
	"bush": [2, "blueberry", 0],  # already picked
	"flax": [2, "flax", 2, 3],
	"flax crop": [1, "flax seeds", 1],  # not ripe yet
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
const TREES := ["birch", "oak", "pine", "redwood", "spruce", "willow"]
const ROCKS := ["stone", "flint"]  # these and tools are hard enough for a tree
const BERRIES := ["blueberry", "raspberry"]
const DAMAGE := 1  # with bare hands or the wrong tool
const KNIVES := {"flint knife": 2, "copper knife": 4, "obsidian knife": 6}  # damage to plants and animals
const AXES := {"stone hammer": 3, "copper hatchet": 5}  # damage to wood. The hammer is a pickaxe and a hatchet in one
const WOODEN := ["crafting stump", "crate", "crafting table", "campfire", "loom"]  # and everything that gives wood
const HAMMERS := {"stone hammer": 3, "copper pickaxe": 5}  # damage to stone
const TOUGH := ["large rock", "limestone", "salt", "malachite", "pyrite", "quartz", "sulfur", "obsidian", "boulder 1", "boulder 2", "limestone rock 1", "limestone rock 2"]  # only break with one of HAMMERS
const TOUGHEST := ["cassiterite"]  # only with the pickaxe
const PICKAXE := "copper pickaxe"
const SHEARS := "copper shears"  # give more wool than a knife
const STONE_BENCHES := ["crucible", "mold", "stone anvil", "boulder 1", "boulder 2", "limestone rock 1", "limestone rock 2"]
const SHOVELS := {"stone shovel": 1, "copper shovel": 3}  # damage to the ground
const BUCKET := "copper bucket"
const HOE := "copper hoe"
const HOE_DAMAGE := 3  # to the ground, one hit is enough
const FULL_CAN := "full watering can"
const FILLS := {BUCKET: "water bucket", "copper watering can": FULL_CAN}
const SEEDS := "flax seeds"
const WILD_SEEDS := 0.35  # chance that wild flax leaves one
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
var over_water := false
var over_field := false
var over_plot := false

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
		elif target.type == "cow" and main.inventory_screen.selected_item() == BUCKET:
			main.inventory_screen.say("Right-click to milk it")
		elif target.type in BERRIES:
			main.inventory_screen.say("Right-click to pick the berries")
		elif target.type == "flax crop" and main.terrain.fields[main.terrain.tile_of(target)] == 0:
			main.inventory_screen.say("It needs water to grow")
		elif _can_make_crafting():
			main.inventory_screen.say("Right-click to make a crafting stump")
	var fills: bool = not busy and _can_fill(point)
	if fills and not over_water:
		main.inventory_screen.say("Right-click to fill it")
	over_water = fills
	var waters: bool = not busy and _can_water(point)
	if waters and not over_field:
		main.inventory_screen.say("Right-click to water it")
	over_field = waters
	var plants: bool = not busy and _can_plant(point)
	if plants and not over_plot:
		main.inventory_screen.say("Right-click to plant it")
	over_plot = plants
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
	var held: String = main.inventory_screen.selected_item()
	if main.crates.Crate.KINDS.has(held) and main.crates.can_place(main.crates.snap(point), held):
		return {}  # also behind something tall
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
	if found.is_empty() and SHOVELS.has(main.inventory_screen.selected_item()):
		return main.terrain.find_ground(point, REACH)
	if found.is_empty() and held == HOE:
		return main.terrain.find_ground(point, REACH, true)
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
	var needed := _needed()
	if needed:
		main.inventory_screen.say("Too hard. " + needed)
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
	if not target.has("hoed"):
		main.drops.scatter(resource[1], randi_range(resource[2], resource.back()), main.terrain.foot_of(target))
	if target.type == "flax":
		var seeds := randi_range(1, 2) if main.terrain.crops.has(main.terrain.tile_of(target)) else int(randf() < WILD_SEEDS)
		main.drops.scatter(SEEDS, seeds, main.terrain.foot_of(target))
	main.crafting_screen.cancel(main.terrain.tile_of(target), main.terrain.foot_of(target))
	main.terrain.remove(target)
	released = target.type == "ground"  # holding the button digs on where the mouse goes
	target = {}
	visible = false


# What to do when it can not be broken with what she holds, otherwise "".
func _needed() -> String:
	var held: String = main.inventory_screen.selected_item()
	if target.type in TREES and not _can_fell():
		return "Hit it with a stone or flint"
	if target.type in TOUGH and not HAMMERS.has(held):
		return "It needs a stone hammer"
	if target.type in TOUGHEST and held != PICKAXE:
		return "It needs a copper pickaxe"
	return ""


func _can_fell() -> bool:
	var held: String = main.inventory_screen.selected_item()
	return held in ROCKS or KNIVES.has(held) or AXES.has(held) or HAMMERS.has(held)


func _is_stone() -> bool:
	return target.type in STONE_BENCHES if target.has("crate") else main.terrain.is_stone(target)


func _strength() -> int:
	var held: String = main.inventory_screen.selected_item()
	if target.type == "ground":
		return HOE_DAMAGE if held == HOE else SHOVELS.get(held, DAMAGE)
	if _is_stone():
		return HAMMERS.get(held, DAMAGE)
	if target.type in WOODEN or RESOURCES[target.type][1] == "wood":
		return AXES.get(held, DAMAGE)
	return KNIVES.get(held, DAMAGE)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		interact()


func interact() -> void:
	if main.is_screen_open():
		return
	var tie: Array = main.ropes.action(target)
	var point := get_canvas_transform().affine_inverse() * aim
	if _can_water(point):  # also with a plant on it
		main.terrain.water(_field_at(point))
		main.inventory.change(main.inventory_screen.selected, FILLS.find_key(FULL_CAN))
	elif target.is_empty():
		if _can_fill(point):
			main.inventory.change(main.inventory_screen.selected, FILLS[main.inventory_screen.selected_item()])
		elif _can_plant(point):
			main.inventory.remove_from(main.inventory_screen.selected, 1)
			main.terrain.plant(_field_at(point))
		elif main.inventory_screen.selected_item() == "water bucket":
			main.inventory.change(main.inventory_screen.selected, BUCKET)
			main.inventory_screen.say("Poured out the water")
		else:
			main.hunger.eat()
	elif tie.size() == 2:
		tie[1].call()
	elif target.type == "crafting stump":
		main.crafting_screen.open(main.terrain.target_rect(target).get_center(), "stump", main.terrain.tile_of(target))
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
	elif target.type == "cow" and main.inventory_screen.selected_item() == BUCKET:
		main.animals.milk(target.animal)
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


# With an empty bucket or watering can, at any water she can reach.
func _can_fill(point: Vector2) -> bool:
	if not FILLS.has(main.inventory_screen.selected_item()) or main.room.is_inside() or main.inventory_screen.is_on_hotbar(aim) or not target.is_empty():
		return false
	var tile := Vector2i((point / main.terrain.TILE).floor())
	return point.distance_to(main.player.position) < REACH and main.terrain.natural_code(main.terrain.inside(tile)).x < main.terrain.Generator.SOIL


func _can_water(point: Vector2) -> bool:
	if main.inventory_screen.selected_item() != FULL_CAN or main.room.is_inside() or main.inventory_screen.is_on_hotbar(aim) or not (target.is_empty() or _is_crop()):
		return false
	return point.distance_to(main.player.position) < REACH and main.terrain.fields.has(main.terrain.inside(_field_at(point)))


func _can_plant(point: Vector2) -> bool:
	if main.inventory_screen.selected_item() != SEEDS or main.room.is_inside() or main.inventory_screen.is_on_hotbar(aim) or not target.is_empty():
		return false
	var tile := _field_at(point)
	return point.distance_to(main.player.position) < REACH and main.terrain.fields.has(main.terrain.inside(tile)) and main.terrain.is_free(tile)


func _is_crop() -> bool:
	return target.has("chunk") and main.terrain.crops.has(main.terrain.tile_of(target))


# The tile under a point, or the one of the crop drawn there, which can be taller.
func _field_at(point: Vector2) -> Vector2i:
	return main.terrain.tile_of(target) if _is_crop() else Vector2i((point / main.terrain.TILE).floor())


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
