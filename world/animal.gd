extends Node2D
## One animal. It wanders around its home, runs away from her or from a hunter, hunts others, or comes to look at her.
## She can hunt those with meat. Hunters only run after their prey for a while, and nobody hurts her yet. The pictures all look to the right.

const SHEET := preload("res://assets/sprites/animals/animals.png")
const DUCK_WALK := preload("res://assets/sprites/animals/duckwalk.png")
const DUCK_SWIM := preload("res://assets/sprites/animals/duckswim.png")
const SHORN := Rect2(69, 43, 24, 18)
const KINDS := {
	# picture: place in the sheet. speed: pixels per second. herd: least and most.
	# shy: runs when she is this close, in pixels. curious: walks up to her from this far. hunts: whom it runs after.
	# hp and meat: how much it takes and how many steaks it leaves. Those without cannot be hunted.
	# hide: how many it leaves too.
	# swims: the deepest water it goes into, as ground code. hop: pixels it bounces while there are no walking pictures.
	"fawn": {picture = Rect2(6, 14, 20, 18), hp = 4, meat = 1, speed = 16.0, herd = [1, 2], shy = 75.0},
	"deer": {picture = Rect2(33, 0, 30, 32), hp = 6, meat = 2, hide = 1, speed = 18.0, herd = [1, 3], shy = 85.0},
	"frog": {picture = Rect2(71, 17, 18, 15), speed = 14.0, herd = [1, 3], shy = 35.0, swims = 0, hop = 5},
	"flamingo": {picture = Rect2(104, 3, 27, 40), hp = 4, meat = 1, speed = 10.0, herd = [2, 5], shy = 45.0, swims = 0},
	"raccoon": {picture = Rect2(149, 10, 24, 20), speed = 18.0, herd = [1, 1], shy = 50.0, hunts = ["squirrel", "chicken"]},
	"fox": {picture = Rect2(179, 9, 28, 22), speed = 20.0, herd = [1, 1], shy = 65.0, hunts = ["chicken", "duck", "squirrel"]},
	"wolf": {picture = Rect2(224, 9, 32, 23), hp = 8, meat = 1, hide = 1, speed = 20.0, herd = [2, 3], curious = 90.0, hunts = ["sheep", "deer", "fawn", "pig"]},
	"squirrel": {picture = Rect2(4, 43, 24, 18), speed = 24.0, herd = [1, 2], shy = 60.0, hop = 3},
	"sheep": {picture = Rect2(38, 42, 25, 19), hp = 6, meat = 2, speed = 10.0, herd = [2, 4]},
	"duck": {picture = Rect2(0, 0, 32, 25), hp = 2, meat = 1, speed = 12.0, herd = [2, 4], shy = 30.0, swims = 2},
	"cow": {picture = Rect2(132, 37, 26, 25), hp = 10, meat = 3, hide = 2, speed = 10.0, herd = [2, 3]},
	"ox": {picture = Rect2(164, 34, 28, 28), hp = 12, meat = 3, hide = 2, speed = 11.0, herd = [1, 2], curious = 55.0},
	"chicken": {picture = Rect2(199, 45, 17, 19), hp = 2, meat = 1, speed = 12.0, herd = [2, 4], shy = 25.0},
	"pig": {picture = Rect2(225, 41, 30, 23), hp = 8, meat = 2, hide = 1, speed = 11.0, herd = [1, 3]},
	"peacock": {picture = Rect2(2, 76, 42, 36), hp = 4, meat = 1, speed = 9.0, herd = [1, 2], shy = 40.0},
	"brown bear": {picture = Rect2(48, 66, 47, 30), hp = 18, meat = 4, hide = 3, speed = 14.0, herd = [1, 1], curious = 80.0, hunts = ["deer", "boar"]},
	"polar bear": {picture = Rect2(96, 66, 47, 30), hp = 18, meat = 4, hide = 3, speed = 14.0, herd = [1, 1], curious = 80.0, hunts = ["deer"]},
	"boar": {picture = Rect2(145, 73, 31, 23), hp = 10, meat = 2, hide = 1, speed = 15.0, herd = [1, 3], curious = 60.0},
	"crocodile": {picture = Rect2(178, 65, 76, 28), hp = 16, meat = 3, hide = 2, speed = 9.0, herd = [1, 1], curious = 70.0, swims = 1, hunts = ["flamingo", "duck"]},
}
const ACTIVE := 500.0  # pixels, those further away stand still
const ROAM := 90.0  # pixels around home
const REST_TIME := [2.0, 7.0]  # seconds, least and most
const WALK_TIME := [1.0, 3.5]
const THINK_TIME := 0.25
const FLIGHT := 3.5  # times as fast as walking
const FLIGHT_LEAST := 42.0  # pixels per second
const FLIGHT_MOST := 52.0  # she walks at 60 and has to be able to catch up
const HUNT := 0.9  # times as fast as the prey
const HUNT_REACH := 110.0
const HUNT_TIME := 5.0
const HUNT_PAUSE := [25.0, 50.0]
const SAFE := 130.0  # from what it runs from
const FLIGHT_TIME := 4.0  # seconds at most without being scared again
const POLITE := 30.0  # pixels a curious one or a hunter keeps away
const BORED_TIME := 12.0  # seconds a curious one stays interested
const FRAME_TIME := 0.14
const TURNS := [0.0, 0.7, -0.7, 1.4, -1.4, 2.2, -2.2]  # directions to try when something is in the way

const HURT := Color(1, 0.55, 0.5)
const HURT_TIME := 0.25
const FADE_TIME := 0.5

const RUN_AHEAD := 64.0  # pixels, how far it looks for a way when it runs away
const NO_WAY_TIME := 1.0  # seconds until it looks again when there was no way
const LED_SPEED := 72.0  # faster than she is, to catch up after a way around
const HEAVY := 0.75  # times as fast with a rock
const ROPE_SLACK := 8.0  # pixels, a stuck rock holds it back

enum {REST, WALK, RUN, HUNTING, VISIT, LED}

var kind := ""
var id := Vector3i.ZERO
var place := Vector2.ZERO
var home := Vector2.ZERO
var state := REST
var left := 0.0  # seconds in this state
var direction := Vector2.ZERO
var goal := Vector2.ZERO  # where it wants to be
var way := Vector2.ZERO  # where it walks straight to, on the way there
var shore := Vector2.ZERO  # the last place where it could be by itself, not led into the water
var other: Node2D  # whom it runs from, hunts or visits
var pause := 0.0  # seconds until it hunts or visits again
var think := 0.0
var stride := 0.0  # seconds of moving, for the pictures
var on_water := false
var damage := 0
var leashed := false  # see ropes.gd
var rock: Node2D  # that it pulls
var track: Array[Vector2] = []  # where it walked, from the rock to here
var data: Dictionary
var shadow: Node2D
var picture := Sprite2D.new()

@onready var animals: Node2D = get_parent()
@onready var main: Node2D = get_parent().main


func _ready() -> void:
	data = KINDS[kind]
	home = place
	shore = place
	goal = place
	way = place
	position = place
	left = randf_range(0.0, REST_TIME[1])
	think = randf() * THINK_TIME  # not all in the same frame
	pause = randf_range(5.0, HUNT_PAUSE[1])
	picture.centered = false
	picture.region_enabled = true
	picture.flip_h = randf() < 0.5
	add_child(picture)
	var half := int(data.picture.size.x if kind != "duck" else 16.0) / 2
	shadow = main.terrain.shadows.add_spot(Vector2i(half, clampi(half / 4, 2, 5)))
	on_water = _is_water(place)
	_show(false)


func _physics_process(delta: float) -> void:
	var is_near := place.distance_to(main.player.position) < ACTIVE
	shadow.visible = not on_water and not main.room.is_inside()
	if not is_near:
		return
	left -= delta
	pause -= delta
	think -= delta
	if think <= 0.0 or (state == HUNTING and not is_instance_valid(other)):  # the prey is gone when its chunk is
		think = THINK_TIME
		_decide()
		if state != REST:
			_find_way()
	direction = place.direction_to(way)
	var speed := 0.0
	match state:
		WALK:
			speed = data.speed
		RUN:
			speed = _run_speed()
		HUNTING:
			speed = other._run_speed() * HUNT if place.distance_to(other.place) > POLITE else 0.0
		VISIT:
			speed = data.speed * 1.5 if place.distance_to(main.player.position) > POLITE + data.picture.size.x / 2 else 0.0
		LED:
			var away: float = place.distance_to(main.player.position) - data.picture.size.x / 2
			speed = 0.0 if away <= POLITE else LED_SPEED if way != goal else clampf(away * 1.4, data.speed, LED_SPEED)
	if rock:
		speed *= HEAVY
	var rest := place.distance_to(way)
	var moves := speed > 0.0 and rest > 0.5 and _step(minf(speed * delta, rest))
	if speed > 0.0 and rest <= 1.0:
		if state == WALK and way == goal:
			_rest()
		elif way != goal:
			think = minf(think, 0.05)  # around the corner, where to now?
	stride = stride + delta if moves else 0.0
	_show(moves)


func rect() -> Rect2:
	return Rect2(position + picture.position, picture.region_rect.size)


## Where a rope is tied to it.
func neck() -> Vector2:
	var box := rect()
	return Vector2(box.position.x + box.size.x * (0.25 if picture.flip_h else 0.75), box.position.y + box.size.y * 0.45)


## Makes this place its home.
func settle() -> void:
	home = shore
	_rest()


func move_by(offset: Vector2) -> void:
	place += offset
	home += offset
	goal += offset
	way += offset
	shore += offset
	track.clear()
	position = place.round()


func run_from(what: Node2D) -> void:
	if leashed:
		return
	if state != RUN:
		think = 0.0  # it knows where to in the next step
	state = RUN
	other = what
	left = FLIGHT_TIME


func remove() -> void:
	shadow.queue_free()
	queue_free()


## Adds to its damage and returns the total. An amount of 0 only looks it up.
func hit(amount: int) -> int:
	if amount > 0:
		damage += amount
		picture.modulate = HURT
		create_tween().tween_property(picture, "modulate", Color.WHITE, HURT_TIME)
		run_from(main.player)
	return damage


## Fades where it is. It cannot be found any more, see animals.gd.
func die() -> void:
	set_physics_process(false)
	shadow.hide()
	var tween := create_tween()
	tween.tween_property(picture, "modulate:a", 0.0, FADE_TIME)
	tween.tween_callback(remove)


func _run_speed() -> float:
	return clampf(data.speed * FLIGHT, FLIGHT_LEAST, FLIGHT_MOST)


func _decide() -> void:
	if leashed:
		state = REST if main.room.is_inside() else LED
		goal = main.player.position
		return
	var to_her: Vector2 = main.player.position - place
	var she_is_out: bool = not main.room.is_inside()
	if she_is_out and to_her.length() < data.get("shy", 0.0):
		run_from(main.player)
	if state in [RUN, HUNTING] and not is_instance_valid(other):
		_rest()
	match state:
		RUN:
			var away := place - _where(other)
			if left <= 0.0 or away.length() > SAFE:
				home = place  # it stays where it ran to
				_rest()
			else:
				goal = place + (away.normalized() if away else Vector2.RIGHT) * RUN_AHEAD
		HUNTING:
			if left <= 0.0:
				home = place
				pause = randf_range(HUNT_PAUSE[0], HUNT_PAUSE[1])
				_rest()
			else:
				goal = other.place
				other.run_from(self)
		VISIT:
			goal = main.player.position
			picture.flip_h = to_her.x < 0
			if left <= 0.0 or not she_is_out or to_her.length() > data.curious * 1.6:
				home = place
				pause = randf_range(HUNT_PAUSE[0], HUNT_PAUSE[1])
				_rest()
		_:
			if _is_lost() and shore != place:
				state = WALK
				goal = shore
				home = shore
				left = 1.0
				return
			if pause <= 0.0 and _look_for_something(to_her, she_is_out):
				return
			if left <= 0.0 and state == WALK:
				_rest()
			elif left <= 0.0:
				state = WALK
				left = randf_range(WALK_TIME[0], WALK_TIME[1])
				for i in 4:
					goal = home if place.distance_to(home) > ROAM else place + Vector2.from_angle(randf() * TAU) * data.speed * left
					if _can_go(_tile(goal)):
						return
				_rest()


func _look_for_something(to_her: Vector2, she_is_out: bool) -> bool:
	if data.has("hunts"):
		for prey in animals.get_children():
			if prey.kind in data.hunts and prey.place.distance_to(place) < HUNT_REACH:
				state = HUNTING
				other = prey
				goal = prey.place
				left = HUNT_TIME
				return true
	if she_is_out and to_her.length() < data.get("curious", 0.0):
		state = VISIT
		goal = main.player.position
		left = BORED_TIME
		return true
	return false


func _rest() -> void:
	state = REST
	other = null
	left = randf_range(REST_TIME[0], REST_TIME[1])


func _where(what: Node2D) -> Vector2:
	return what.position


# Straight to its goal, or to the last tile of the way around that it can walk straight to.
func _find_way() -> void:
	if _is_clear(goal):
		way = goal
		return
	if not animals.may_search():
		think = 0.03
		return
	var tiles: Array[Vector2i] = animals.find_way(_tile(place), _tile(goal), _can_go)
	if tiles.is_empty() or animals._distance(tiles[-1], _tile(goal)) > 14:
		think = NO_WAY_TIME
	way = place
	for i in tiles.size():
		var middle: Vector2 = (Vector2(tiles[i]) + Vector2(0.5, 0.5)) * main.terrain.TILE
		if i > 0 and not _is_clear(middle):
			return
		way = middle


func _is_clear(to: Vector2) -> bool:
	var last := _tile(place)
	var steps := ceili(place.distance_to(to) / 4.0)
	for i in steps:
		var tile := _tile(place.lerp(to, (i + 1.0) / steps))
		if tile == last:
			continue
		if not _can_go(tile):
			return false
		# Not through the corner between two things.
		if tile.x != last.x and tile.y != last.y and not (_can_go(Vector2i(tile.x, last.y)) and _can_go(Vector2i(last.x, tile.y))):
			return false
		last = tile
	return true


# With a rock behind it, there has to be room for that too.
func _can_go(tile: Vector2i) -> bool:
	var sides := [0, -1, 1] if rock else [0]
	return sides.all(func(x): return animals.can_go(tile + Vector2i(x, 0), _depth()))


# The deepest water it goes into. She can lead it anywhere, and from there it has to come back.
func _depth() -> int:
	if rock:
		return -1
	return main.terrain.Generator.DEEP if leashed or _is_lost() else data.get("swims", -1)


# In water where it would not go by itself.
func _is_lost() -> bool:
	return not animals.can_go(_tile(place), data.get("swims", -1))


# Around what is in the way, if possible.
func _step(distance: float) -> bool:
	for turn in TURNS:
		var next := place + direction.rotated(turn) * distance
		if rock and next.distance_to(rock.position - main.ropes.MIDDLE) > main.ropes.LENGTH + ROPE_SLACK and next.distance_to(rock.position) > place.distance_to(rock.position):
			continue
		if _tile(next) != _tile(place):
			if not animals.can_go(_tile(next), _depth()):
				# When something was built on top of it, it may walk out.
				if animals.can_go(_tile(place), _depth()):
					continue
			on_water = _is_water(next)
		if state != VISIT and absf(next.x - place.x) > 0.01:
			picture.flip_h = next.x < place.x
		place = next
		if not _is_lost():
			shore = place
		position = place.round()
		return true
	if state == WALK:
		_rest()
	return false


func _show(moves: bool) -> void:
	if kind == "duck":
		picture.texture = DUCK_SWIM if on_water else DUCK_WALK
		var frame := int(main.terrain.clock / FRAME_TIME) % 10 if on_water else int(stride / FRAME_TIME) % 4
		picture.region_rect = Rect2(frame * 32, 0, 32, 21 if on_water else 26)
	else:
		picture.texture = SHEET
		picture.region_rect = SHORN if kind == "sheep" and not animals.has_wool(self) else data.picture
	var bounce := roundi(absf(sin(stride * 9.0)) * data.get("hop", 1)) if moves and kind != "duck" else 0
	picture.position = Vector2(-int(picture.region_rect.size.x) / 2, -picture.region_rect.size.y - bounce)
	shadow.position = position - Vector2(0, 1)


func _tile(point: Vector2) -> Vector2i:
	return Vector2i((point / main.terrain.TILE).floor())


func _is_water(point: Vector2) -> bool:
	return data.has("swims") and animals.ground_at(_tile(point)).x < main.terrain.Generator.SOIL
