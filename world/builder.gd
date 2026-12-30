extends Node2D
## Shows what is about to be placed at the mouse, and places it: a crate or workbench she holds,
## or what was chosen for the blueprint she holds, which is paid with materials.

const PRIMITIVE := "primitive blueprint sheet"
const BLUEPRINT := "blueprint"
const BLUEPRINTS := {  # item -> groups it can build. The primitive one is used up.
	PRIMITIVE: ["Workbenches"],
	BLUEPRINT: ["Workbenches", "Stone houses", "White houses"],
}
const GROUPS := {
	"Workbenches": ["crafting table", "campfire", "crucible", "mold"],
	"Stone houses": ["small stone house", "tall stone house", "timber stone house", "large stone house"],
	"White houses": ["small white house", "tall white house", "timber white house", "large white house"],
}
const COSTS := {
	"crafting table": {"wood": 10},
	"campfire": {"wood": 8},
	"crucible": {"clay": 20},
	"mold": {"clay": 6},
	"small stone house": {"wood": 20, "stone": 20},
	"tall stone house": {"wood": 20, "stone": 35},
	"timber stone house": {"wood": 35, "stone": 20},
	"large stone house": {"wood": 50, "stone": 30},
	"small white house": {"wood": 20, "limestone": 20},
	"tall white house": {"wood": 20, "limestone": 35},
	"timber white house": {"wood": 35, "limestone": 20},
	"large white house": {"wood": 50, "limestone": 30},
}
const REACH := 110.0  # pixels from the feet to the middle of the front wall
const FITS := Color(0.6, 1, 0.6, 0.7)
const BLOCKED := Color(1, 0.4, 0.4, 0.6)

var chosen := {}  # blueprint -> what to build with it
var build := ""  # what is being placed
var tile := Vector2i.ZERO
var item := ""  # what she holds
var fits := false

@onready var picture: Sprite2D = $Picture
@onready var main := get_parent()


## Index in Objects.BUILDINGS, or -1 when it is not a house.
static func house(what: String) -> int:
	return (GROUPS["Stone houses"] + GROUPS["White houses"]).find(what)


func choose(what: String) -> void:
	chosen[item] = what
	main.inventory_screen.say("Click to build")


func _process(_delta: float) -> void:
	var last := item
	item = main.inventory_screen.selected_item()
	var is_blueprint := BLUEPRINTS.has(item)
	build = chosen.get(item, "") if is_blueprint else item if main.crates.Crate.KINDS.has(item) else ""
	if item != last and is_blueprint:
		main.inventory_screen.say("Right-click to choose what to build")
	# A crate or workbench can also stand in a house. Pointing at a door or another crate is for using those.
	var can_use: bool = not main.room.is_inside() if house(build) >= 0 else main.breaker.target.is_empty()
	visible = not build.is_empty() and can_use and not main.is_screen_open()
	if not visible:
		return
	if item != last and not is_blueprint:
		main.inventory_screen.say("Click to put it down")
	var point: Vector2 = get_canvas_transform().affine_inverse() * main.breaker.aim
	if house(build) < 0:
		var foot: Vector2 = main.crates.snap(point)
		fits = main.crates.can_place(foot, build)
		picture.region_enabled = false
		main.crates.Crate.show_picture(picture, build)
		picture.position += foot
		_finish(foot)
		return
	tile = Vector2i((point / main.terrain.TILE).floor())
	var middle: Vector2 = (Vector2(tile) + Vector2(0.5, 0.5)) * main.terrain.TILE
	fits = middle.distance_to(main.player.position) < REACH and main.terrain.can_build(house(build), tile)
	picture.hframes = 1
	picture.vframes = 1
	main.terrain.show_building(picture, house(build), tile)
	_finish(middle)


func _finish(foot: Vector2) -> void:
	picture.modulate = FITS if fits and _can_pay() else BLOCKED
	if Input.is_action_just_pressed("hit") and not main.inventory_screen.is_on_hotbar(main.breaker.aim):
		place(foot)


func _can_pay() -> bool:
	return not BLUEPRINTS.has(item) or main.inventory.can_pay(COSTS[build])


func place(foot: Vector2) -> void:
	if not _can_pay():
		main.inventory_screen.say("Needs " + main.inventory.describe(COSTS[build]))
		return
	if not fits:
		main.inventory_screen.say("No room for it here")
		return
	if house(build) < 0:
		main.crates.place(foot, build)
	else:
		main.terrain.build(house(build), tile)
		main.drops.clear_area(Rect2(main.terrain.footprint(house(build), tile)))
	if item != BLUEPRINT:
		main.inventory.remove_from(main.inventory_screen.selected, 1)
	if BLUEPRINTS.has(item):
		main.inventory.pay(COSTS[build])
	main.breaker.released = false  # the same click should not hit what was placed


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if BLUEPRINTS.has(item) and not main.is_screen_open():
			main.build_menu.open(item)


## For the menu.
func picture_of(what: String) -> Texture2D:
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
