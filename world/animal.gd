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
	# swims: the deepest water it goes into, as ground code. hop: pixels it bounces while there are no walking pictures.
	"fawn": {picture = Rect2(6, 14, 20, 18), hp = 4, meat = 1, speed = 16.0, herd = [1, 2], shy = 75.0},
	"deer": {picture = Rect2(33, 0, 30, 32), hp = 6, meat = 2, speed = 18.0, herd = [1, 3], shy = 85.0},
	"frog": {picture = Rect2(71, 17, 18, 15), speed = 14.0, herd = [1, 3], shy = 35.0, swims = 0, hop = 5},
	"flamingo": {picture = Rect2(104, 3, 27, 40), hp = 4, meat = 1, speed = 10.0, herd = [2, 5], shy = 45.0, swims = 0},
	"raccoon": {picture = Rect2(149, 10, 24, 20), speed = 18.0, herd = [1, 1], shy = 50.0, hunts = ["squirrel", "chicken"]},
	"fox": {picture = Rect2(179, 9, 28, 22), speed = 20.0, herd = [1, 1], shy = 65.0, hunts = ["chicken", "duck", "squirrel"]},
	"wolf": {picture = Rect2(224, 9, 32, 23), hp = 8, meat = 1, speed = 20.0, herd = [2, 3], curious = 90.0, hunts = ["sheep", "deer", "fawn", "pig"]},
	"squirrel": {picture = Rect2(4, 43, 24, 18), speed = 24.0, herd = [1, 2], shy = 60.0, hop = 3},
	"sheep": {picture = Rect2(38, 42, 25, 19), hp = 6, meat = 2, speed = 10.0, herd = [2, 4]},
	"duck": {picture = Rect2(0, 0, 32, 25), hp = 2, meat = 1, speed = 12.0, herd = [2, 4], shy = 30.0, swims = 2},
	"cow": {picture = Rect2(132, 37, 26, 25), hp = 10, meat = 3, speed = 10.0, herd = [2, 3]},
	"ox": {picture = Rect2(164, 34, 28, 28), hp = 12, meat = 3, speed = 11.0, herd = [1, 2], curious = 55.0},
	"chicken": {picture = Rect2(199, 45, 17, 19), hp = 2, meat = 1, speed = 12.0, herd = [2, 4], shy = 25.0},
	"pig": {picture = Rect2(225, 41, 30, 23), hp = 8, meat = 2, speed = 11.0, herd = [1, 3]},
	"peacock": {picture = Rect2(2, 76, 42, 36), hp = 4, meat = 1, speed = 9.0, herd = [1, 2], shy = 40.0},
	"brown bear": {picture = Rect2(48, 66, 47, 30), hp = 18, meat = 4, speed = 14.0, herd = [1, 1], curious = 80.0, hunts = ["deer", "boar"]},
	"polar bear": {picture = Rect2(96, 66, 47, 30), hp = 18, meat = 4, speed = 14.0, herd = [1, 1], curious = 80.0, hunts = ["deer"]},
	"boar": {picture = Rect2(145, 73, 31, 23), hp = 10, meat = 2, speed = 15.0, herd = [1, 3], curious = 60.0},
	"crocodile": {picture = Rect2(178, 65, 76, 28), hp = 16, meat = 3, speed = 9.0, herd = [1, 1], curious = 70.0, swims = 1, hunts = ["flamingo", "duck"]},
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

const LED_SPEED := 58.0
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
var other: Node2D  # whom it runs from, hunts or visits
var pause := 0.0  # seconds until it hunts or visits again
var think := 0.0
var stride := 0.0  # seconds of moving, for the pictures
var on_water := false
var damage := 0
var leashed := false  # see ropes.gd
var rock: Node2D  # that it pulls
var data: Dictionary
var shadow: Node2D
var picture := Sprite2D.new()

@onready var animals: Node2D = get_parent()
@onready var main: Node2D = get_parent().main


func _ready() -> void:
	data = KINDS[kind]
	home = place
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
			direction = place.direction_to(main.player.position)
			var away: float = place.distance_to(main.player.position) - data.picture.size.x / 2
			speed = clampf(away * 1.4, data.speed, LED_SPEED) if away > POLITE else 0.0
	if rock:
		speed *= HEAVY
	var moves := speed > 0.0 and _step(speed * delta)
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
	home = place
	_rest()


func move_by(way: Vector2) -> void:
	place += way
	home += way
	position = place.round()


func run_from(what: Node2D) -> void:
	if leashed:
		return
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
				direction = away.normalized() if away else Vector2.RIGHT
		HUNTING:
			if left <= 0.0:
				home = place
				pause = randf_range(HUNT_PAUSE[0], HUNT_PAUSE[1])
				_rest()
			else:
				direction = place.direction_to(other.place)
				other.run_from(self)
		VISIT:
			direction = to_her.normalized()
			picture.flip_h = to_her.x < 0
			if left <= 0.0 or not she_is_out or to_her.length() > data.curious * 1.6:
				home = place
				pause = randf_range(HUNT_PAUSE[0], HUNT_PAUSE[1])
				_rest()
		_:
			if pause <= 0.0 and _look_for_something(to_her, she_is_out):
				return
			if left <= 0.0 and state == WALK:
				_rest()
			elif left <= 0.0:
				state = WALK
				left = randf_range(WALK_TIME[0], WALK_TIME[1])
				var back := home - place
				direction = back.normalized() if back.length() > ROAM else Vector2.from_angle(randf() * TAU)


func _look_for_something(to_her: Vector2, she_is_out: bool) -> bool:
	if data.has("hunts"):
		for prey in animals.get_children():
			if prey.kind in data.hunts and prey.place.distance_to(place) < HUNT_REACH:
				state = HUNTING
				other = prey
				left = HUNT_TIME
				return true
	if she_is_out and to_her.length() < data.get("curious", 0.0):
		state = VISIT
		left = BORED_TIME
		return true
	return false


func _rest() -> void:
	state = REST
	other = null
	left = randf_range(REST_TIME[0], REST_TIME[1])


func _where(what: Node2D) -> Vector2:
	return what.position


# Around what is in the way, if possible.
func _step(distance: float) -> bool:
	for turn in TURNS:
		var next := place + direction.rotated(turn) * distance
		if rock and next.distance_to(rock.position) > main.ropes.LENGTH + ROPE_SLACK and next.distance_to(rock.position) > place.distance_to(rock.position):
			continue
		if _tile(next) != _tile(place):
			if not animals.can_go(_tile(next), data.get("swims", -1)):
				# When something was built on top of it, it may walk out.
				if animals.can_go(_tile(place), data.get("swims", -1)):
					continue
			on_water = _is_water(next)
		if state != VISIT and absf(next.x - place.x) > 0.01:
			picture.flip_h = next.x < place.x
		place = next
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
