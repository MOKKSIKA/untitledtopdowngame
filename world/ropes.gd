extends Node2D
## Leashes from her to animals, and ropes from cows and oxen to the rocks they pull. Also draws them.
## What is tied is kept in the animals themselves, see animal.gd.

const ROPE := "rope"
const LEASH := "leash"
const CHISEL := "stone chisel"
const PICTURE := preload("res://assets/sprites/ui/leashui.png")
const PART := Rect2(7, 0, 3, 16)  # one piece of rope in it, from top to bottom
const ROCKS := {"large rock": "boulder", "limestone": "limestone rock"}  # in the world -> loose, see crate.gd
const PULLERS := ["cow", "ox"]
const LENGTH := 34.0  # pixels between an animal and its rock
const TRACK := 4.0  # pixels between the points a rock follows
const MIDDLE := Vector2(0, 8)  # from the middle of the ground below a rock to its foot
const SLIPS := 160.0  # pixels, a leash comes off when she is further away
const TIED_REACH := 90.0  # the same for a rope that is only tied to a rock
const HAND := Vector2(0, -11)  # from her feet
const SAG := 9.0  # pixels a loose rope hangs down

var waiting: Node2D  # rock with a rope on it that still needs an animal

@onready var main := get_parent()


## What a right click does with the target of breaker.gd, as [message, what to call], only a message, or nothing.
func action(target: Dictionary) -> Array:
	var held: String = main.inventory_screen.selected_item()
	if target.has("animal"):
		return _animal_action(target.animal, held)
	if ROCKS.has(target.get("type")) or (target.has("crate") and target.crate.is_rock()):
		return _rock_action(target, held)
	return []


func _animal_action(animal: Node2D, held: String) -> Array:
	if held == LEASH and not animal.leashed:
		return ["Right-click to put the leash on", leash.bind(animal)]
	if held == ROPE and waiting:
		if animal.kind not in PULLERS:
			return ["Only a cow or an ox can pull it"]
		if not animal.rock:
			return ["Right-click to let it pull the rock", hitch.bind(animal)]
	if animal.kind == "sheep" and main.breaker.can_shear() and main.animals.has_wool(animal):
		return []
	if animal.leashed:
		return ["Right-click to take the leash off", unleash.bind(animal)]
	if animal.rock:
		return ["Right-click to untie the rock", untie.bind(animal)]
	return []


func _rock_action(target: Dictionary, held: String) -> Array:
	var rock: Node2D = target.get("crate")
	if rock and rock == waiting:
		return ["Right-click to take the rope off", func(): waiting = null]
	var puller := puller_of(rock) if rock else null
	if puller:
		return ["Right-click to untie the rock", untie.bind(puller)]
	if held == CHISEL and (target.type == "large rock" or target.type.begins_with(ROCKS["large rock"])):
		return ["Right-click to carve a stone anvil", _carve.bind(target)]
	if held == ROPE:
		return ["Right-click to tie the rope to it", _tie.bind(target)]
	return []


func puller_of(rock: Node2D) -> Node2D:
	for animal in main.animals.get_children():
		if animal.rock == rock:
			return animal
	return null


func _tie(target: Dictionary) -> void:
	waiting = _loosen(target)
	main.inventory_screen.say("Now right-click a cow or an ox")


func hitch(animal: Node2D) -> void:
	main.inventory.remove_from(main.inventory_screen.selected, 1)
	main.animals.keep(animal)
	animal.rock = waiting
	animal.track.clear()
	main.crates.set_pulled(waiting, true)
	waiting = null
	main.inventory_screen.say("It pulls the rock. Lead it with a leash")


func untie(animal: Node2D) -> void:
	animal.rock.position = main.crates.closest_free(animal.rock.position, animal.rock.item)
	main.crates.set_pulled(animal.rock, false)
	_give_back(ROPE, animal.rock.position)
	animal.rock = null


func leash(animal: Node2D) -> void:
	main.inventory.remove_from(main.inventory_screen.selected, 1)
	main.animals.keep(animal)
	animal.leashed = true
	main.inventory_screen.say("It follows you")


func unleash(animal: Node2D) -> void:
	animal.leashed = false
	animal.settle()
	_give_back(LEASH, animal.place)


## For an animal that is gone.
func release(animal: Node2D) -> void:
	if animal.leashed:
		unleash(animal)
	if animal.rock:
		untie(animal)


## For a rock that is gone.
func forget(rock: Node2D) -> void:
	if waiting == rock:
		waiting = null
	var puller := puller_of(rock)
	if puller:
		untie(puller)


func _give_back(item: String, at: Vector2) -> void:
	if not main.inventory.add(item):
		main.drops.scatter(item, 1, at)


func _carve(target: Dictionary) -> void:
	var rock := _loosen(target)
	main.breaker.stone_hit.play(main.breaker.STONE_HIT_START)
	var place := rock.position
	main.crates.remove(rock)
	main.crates.place(main.crates.snap(place - MIDDLE, "stone anvil"), "stone anvil")
	main.breaker.target = {}


# A rock of the world belongs to its tile. This takes it off, so it can be moved.
func _loosen(target: Dictionary) -> Node2D:
	if target.has("crate"):
		return target.crate
	var objects: TileMapLayer = main.terrain.shown[target.chunk].get_node("Objects")
	var place: Vector2 = main.terrain.shown[target.chunk].position + objects.map_to_local(target.cell) - Vector2(objects.get_cell_tile_data(target.cell).texture_origin) + Vector2(0, 16)
	var look := 1 if objects.get_cell_atlas_coords(target.cell).x == 0 else 2
	var damage: int = main.terrain.damage(target, 0)
	main.terrain.take_away(target)
	var kind := "%s %d" % [ROCKS[target.type], look]
	var rock: Node2D = main.crates.place(main.crates.snap(place - MIDDLE, kind), kind)
	rock.damage = damage
	main.breaker.target = {}
	return rock


func _physics_process(_delta: float) -> void:
	visible = not main.room.is_inside()
	if not visible:
		return
	var player: Vector2 = main.player.position
	if waiting and waiting.position.distance_to(player) > TIED_REACH:
		waiting = null
		main.inventory_screen.say("The rope came off the rock")
	for animal in main.animals.get_children():
		if animal.leashed and animal.place.distance_to(player) > SLIPS:
			unleash(animal)
			main.inventory_screen.say("The leash slipped off")
		if animal.rock:
			_pull(animal)
	queue_redraw()


# The rock follows in the tracks of the animal, so it does not get caught on corners.
func _pull(animal: Node2D) -> void:
	var rock: Node2D = animal.rock
	var track: Array[Vector2] = animal.track
	if track.is_empty() or track[-1].distance_to(animal.place) >= TRACK:
		track.append(animal.place)
	var length := 0.0
	var last := rock.position - MIDDLE
	for point in track:
		length += last.distance_to(point)
		last = point
	var rest := length + last.distance_to(animal.place) - LENGTH
	while rest >= 1.0 and track:
		var to := track[0] + MIDDLE
		var away := rock.position.distance_to(to)
		if away < 1.5:
			track.pop_front()
			continue
		var next := rock.position.move_toward(to, rest).round()
		if not main.crates.can_stand(next, rock.item):
			track.clear()
			_drag(rock, animal.position)
			return
		rest -= maxf(rock.position.distance_to(next), 1.0)
		rock.position = next


# Straight to it, in whole pixels, and around the corner of what is in the way.
func _drag(rock: Node2D, to: Vector2) -> void:
	var away := to - rock.position
	if away.length() < LENGTH + 1:
		return
	var step := (away.normalized() * (away.length() - LENGTH)).round()
	for part in [step, Vector2(step.x, 0), Vector2(0, step.y)]:
		if part and main.crates.can_stand(rock.position + part, rock.item):
			rock.position += part
			return


func _draw() -> void:
	var hand: Vector2 = main.player.position + HAND
	if waiting:
		_draw_rope(hand, waiting.rect().get_center(), TIED_REACH)
	for animal in main.animals.get_children():
		if animal.leashed:
			_draw_rope(hand, animal.neck(), 60.0)
		if animal.rock:
			_draw_rope(animal.neck(), animal.rock.rect().get_center(), LENGTH + 12)


# Pixel by pixel, so it stays on the pixels of the world at every angle. Hangs down when it is shorter than its length.
func _draw_rope(from: Vector2, to: Vector2, length: float) -> void:
	from = from.round()
	to = to.round()
	var away := to - from
	var flat := absf(away.x) > absf(away.y)
	var count := int(maxf(absf(away.x), absf(away.y)))
	var sag := SAG * clampf(1.0 - away.length() / length, 0.0, 1.0)
	for i in count + 1:
		var part := float(i) / maxi(count, 1)
		var point := (from + away * part + Vector2(0, sag * 4 * part * (1 - part))).round()
		var piece := Rect2(PART.position.x, i % int(PART.size.y), PART.size.x, 1)
		if flat:
			draw_texture_rect_region(PICTURE, Rect2(point - Vector2(0, 1), Vector2(PART.size.x, 1)), piece, Color.WHITE, true)
		else:
			draw_texture_rect_region(PICTURE, Rect2(point - Vector2(1, 0), Vector2(PART.size.x, 1)), piece)
