extends Node2D
## Shows what is about to be placed at the mouse, and places it: a crate or workbench she holds,
## or what was chosen for the blueprint she holds, which is paid with materials. Without enough of them it becomes a plan, see plans.gd.
## The blue blueprint also moves what already stands, for free.

const PRIMITIVE := "primitive blueprint sheet"
const BLUEPRINT := "blueprint"
const BLUEPRINTS := {  # item -> groups it can build. The primitive one is used up.
	PRIMITIVE: ["Workbenches", "Huts", "Furniture"],
	BLUEPRINT: ["Workbenches", "Stone houses", "White houses", "Fences", "Huts", "Furniture"],
}
const GROUPS := {
	"Workbenches": ["crafting table", "campfire", "crucible", "mold", "loom", "mill", "pottery table", "kiln"],
	"Stone houses": ["small stone house", "tall stone house", "timber stone house", "large stone house"],
	"White houses": ["small white house", "tall white house", "timber white house", "large white house"],
	"Fences": ["fence", "gate"],
	"Huts": ["yurt", "mud hut"],
	"Furniture": ["deer fur bed"],
}
const COSTS := {
	"fence": {"wood": 2},
	"gate": {"wood": 4},
	"crafting table": {"wood": 10},
	"campfire": {"wood": 8},
	"crucible": {"clay": 20},
	"mold": {"clay": 6},
	"loom": {"wood": 10, "rope": 1},
	"mill": {"stone": 10, "wood": 2},
	"pottery table": {"wood": 10, "stone": 4},
	"kiln": {"brick": 10, "bronze ingot": 2},
	"deer fur bed": {"wood": 10, "hide": 3},
	"small stone house": {"wood": 20, "stone": 20},
	"tall stone house": {"wood": 20, "stone": 35},
	"timber stone house": {"wood": 35, "stone": 20},
	"large stone house": {"wood": 50, "stone": 30},
	"small white house": {"wood": 20, "limestone": 20},
	"tall white house": {"wood": 20, "limestone": 35},
	"timber white house": {"wood": 35, "limestone": 20},
	"large white house": {"wood": 50, "limestone": 30},
	"yurt": {"hide": 8, "wood": 10, "rope": 2},
	"mud hut": {"clay": 20, "wood": 10},
}
const REACH := 110.0  # pixels from the feet to the middle of the front wall
const GHOST := Color(1, 1, 1, 0.7)
const PLACES := preload("res://assets/sprites/ui/placabilityui.png")  # 3x3 tiles, green ones and red ones below

var chosen := {}  # blueprint -> what to build with it
var build := ""  # what is being placed
var moving := {}  # what she moves, see _movable
var pointed := {}  # what a right click would move
var tile := Vector2i.ZERO
var item := ""  # what she holds
var fits := false
var area := Rect2()  # the tiles it needs, in pixels

@onready var picture: Sprite2D = $Picture
@onready var ground: Node2D = $Ground  # below everything that stands
@onready var main := get_parent()


func _ready() -> void:
	ground.draw.connect(_draw_ground)


## Index in Objects.BUILDINGS, or -1 when it is not a house.
static func house(what: String) -> int:
	return houses().find(what)


static func houses() -> Array:
	return GROUPS["Stone houses"] + GROUPS["White houses"] + GROUPS["Huts"]


## The house or workbench at a point that she can move, as {crate} or {tile, kind}, or empty.
func _movable(point: Vector2) -> Dictionary:
	if item != BLUEPRINT or main.is_screen_open() or main.inventory_screen.is_on_hotbar(main.breaker.aim):
		return {}
	var crate: Node2D = main.crates.at(point, main.crates.PLACE_REACH)
	if crate:
		return {} if crate.is_rock() else {crate = crate}
	if main.room.is_inside():
		return {}
	var found: Dictionary = main.terrain.find_target(point, main.crates.PLACE_REACH)
	if found.get("type") != "building":
		return {}
	return {tile = found.chunk * main.terrain.Generator.CHUNK + found.cell, kind = main.terrain.buildings[main.terrain.tile_of(found)]}


func _start_moving(what: Dictionary) -> void:
	moving = what
	main.crates.moving = what.get("crate")
	main.terrain.moving = main.terrain.inside(what.tile) if what.has("tile") else Vector2i(-1, -1)


func choose(what: String) -> void:
	chosen[item] = what
	main.inventory_screen.say("Click to build")


func _process(_delta: float) -> void:
	var last := item
	item = main.inventory_screen.selected_item()
	var is_blueprint := BLUEPRINTS.has(item)
	build = chosen.get(item, "") if is_blueprint else item if main.crates.Crate.KINDS.has(item) else ""
	var point: Vector2 = get_canvas_transform().affine_inverse() * main.breaker.aim
	if moving and item != BLUEPRINT:
		_start_moving({})
	var before := pointed
	pointed = {} if moving else _movable(point)
	if pointed and pointed != before:
		main.inventory_screen.say("Right-click to move it")
	if moving:
		build = moving.crate.item if moving.has("crate") else houses()[moving.kind]
	if item != last and is_blueprint and not pointed:
		main.inventory_screen.say("Right-click to choose what to build")
	# A crate or workbench can also stand in a house. Pointing at a door or another crate is for using those.
	var can_use: bool = not main.room.is_inside() if house(build) >= 0 or build in GROUPS.Fences else main.breaker.target.is_empty()
	visible = not build.is_empty() and can_use and not main.is_screen_open()
	if not visible:
		return
	if item != last and not is_blueprint:
		main.inventory_screen.say("Click to put it down")
	if house(build) < 0:
		var foot: Vector2 = main.crates.snap(point, build)
		fits = has_room(build, foot)
		picture.region_enabled = false
		main.crates.Crate.show_picture(picture, build)
		picture.position += foot
		area = area_of(build, foot)
		_finish(foot)
		return
	tile = Vector2i((point / main.terrain.TILE).floor())
	var middle: Vector2 = (Vector2(tile) + Vector2(0.5, 0.5)) * main.terrain.TILE
	fits = has_room(build, middle)
	picture.hframes = 1
	picture.vframes = 1
	main.terrain.show_building(picture, house(build), tile)
	area = area_of(build, middle)
	_finish(middle)


# foot is the middle of the foot, or of the front tile for a house.
func _tile_at(foot: Vector2) -> Vector2i:
	return Vector2i((foot / main.terrain.TILE).floor())


## The tiles something needs, in pixels.
func area_of(what: String, foot: Vector2) -> Rect2:
	if house(what) < 0:
		return main.crates.area(foot, what)
	var tiles: Rect2i = main.terrain.footprint(house(what), _tile_at(foot))
	return Rect2(tiles.position * main.terrain.TILE, tiles.size * main.terrain.TILE)


func has_room(what: String, foot: Vector2) -> bool:
	if house(what) < 0:
		return main.crates.can_place(foot, what)
	return foot.distance_to(main.player.position) < REACH and main.terrain.can_build(house(what), _tile_at(foot))


func say_no_room(what: String, foot: Vector2) -> void:
	main.inventory_screen.say("Too far away" if house(what) < 0 and main.crates.is_too_far(foot, what) else "No room for it here")


## Without paying for it.
func put_up(what: String, foot: Vector2) -> void:
	main.plans.clear(area_of(what, foot))
	if house(what) < 0:
		main.crates.place(foot, what)
	else:
		main.terrain.build(house(what), _tile_at(foot))
		main.drops.clear_area(Rect2(main.terrain.footprint(house(what), _tile_at(foot))))


func _finish(foot: Vector2) -> void:
	picture.modulate = GHOST
	ground.queue_redraw()
	if Input.is_action_just_pressed("hit") and not main.inventory_screen.is_on_hotbar(main.breaker.aim):
		place(foot)


# In quarters of tiles, so the edges of the picture also fit around a single tile.
func _draw_ground() -> void:
	var size: int = main.terrain.TILE
	var half := size / 2
	var count := Vector2i(area.size) / size
	var top := 0 if fits else 3 * size
	for y in count.y * 2:
		for x in count.x * 2:
			var from := Vector2i(_part(x, count.x), _part(y, count.y)) * size + Vector2i(x % 2, y % 2) * half
			ground.draw_texture_rect_region(PLACES, Rect2(area.position + Vector2(x, y) * half, Vector2(half, half)), Rect2(from + Vector2i(0, top), Vector2(half, half)))


# Which of its 3 columns or rows is for this half of a tile: first, middle or last.
func _part(index: int, count: int) -> int:
	if count == 1:
		return index * 2
	return 0 if index < 2 else 2 if index >= count * 2 - 2 else 1


func place(foot: Vector2) -> void:
	if not fits:
		say_no_room(build, foot)
		return
	if moving:
		main.plans.clear(area)
		if moving.has("crate"):
			main.crates.move(moving.crate, foot)
		else:
			main.terrain.move_building(moving.tile, tile)
			main.drops.clear_area(Rect2(main.terrain.footprint(moving.kind, tile)))
		_start_moving({})
		main.breaker.released = false
		return
	if item != BLUEPRINT:
		main.inventory.remove_from(main.inventory_screen.selected, 1)
	if BLUEPRINTS.has(item) and not main.inventory.can_pay(COSTS[build]):
		main.plans.clear(area)
		main.plans.add(build, foot, main.room.home, item == PRIMITIVE)
		main.inventory_screen.say("Planned. Needs " + main.inventory.describe(COSTS[build]))
	else:
		if BLUEPRINTS.has(item):
			main.inventory.pay(COSTS[build])
		put_up(build, foot)
	main.breaker.released = false  # the same click should not hit what was placed


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if moving:
			_start_moving({})
			main.inventory_screen.say("It stays where it is")
		elif pointed:
			_start_moving(pointed)
			main.inventory_screen.say("Click to put it down, right-click to cancel")
		elif BLUEPRINTS.has(item) and not main.is_screen_open():
			main.build_menu.open(item)


## For the menu.
func picture_of(what: String) -> Texture2D:
	if what in GROUPS.Fences:
		var piece := AtlasTexture.new()
		piece.atlas = main.crates.Crate.KINDS[what].picture
		piece.region = Rect2(53, 0, 38, 13) if what == "gate" else Rect2(5, 16, 38, 16)
		return piece
	if house(what) < 0:
		return main.Inventory.ITEMS[what]
	var look := Sprite2D.new()
	main.terrain.show_building(look, house(what), Vector2i.ZERO)
	var part := AtlasTexture.new()
	part.atlas = look.texture
	part.region = look.region_rect
	look.free()
	var used := part.get_image().get_used_rect()
	part.region = Rect2(part.region.position + Vector2(used.position), used.size)
	return part
