extends Node2D
## One animal. It wanders around its home, runs away from her or from a hunter, hunts others, or comes to look at her.
## She can hunt those with meat. Hunters only run after their prey for a while. Those with a bite attack her instead of coming to look. The pictures all look to the right.

const SHEET := preload("res://assets/sprites/animals/animals.png")
const DUCK_WALK := preload("res://assets/sprites/animals/duckwalk.png")
const DUCK_SWIM := preload("res://assets/sprites/animals/duckswim.png")
const SHORN := Rect2(69, 43, 24, 18)
const KINDS := {
	# picture: place in the sheet. speed: pixels per second. herd: least and most.
	# shy: runs when she is this close, in pixels. curious: walks up to her from this far. hunts: whom it runs after.
	# hp and meat: how much it takes and how many steaks it leaves. Those without cannot be hunted.
	# hide: how many it leaves too.
	# bite: how much health it takes. Then curious is how far away it notices her.
	# patience: seconds it only threatens her first. chase: pixels per second when it runs after her.
	# ambush: seconds. It stays in the water, comes out for one bite and gives up after this time.
	# charge: pixels per second. It only attacks when it was hit, and runs straight ahead, so she can step aside.
	# swims: the deepest water it goes into, as ground code. hop: pixels it bounces while there are no walking pictures.
	"fawn": {picture = Rect2(6, 14, 20, 18), hp = 4, meat = 1, speed = 16.0, herd = [1, 2], shy = 75.0},
	"deer": {picture = Rect2(33, 0, 30, 32), hp = 6, meat = 2, hide = 1, speed = 18.0, herd = [1, 3], shy = 85.0},
	"frog": {picture = Rect2(71, 17, 18, 15), speed = 14.0, herd = [1, 3], shy = 35.0, swims = 0, hop = 5},
	"flamingo": {picture = Rect2(104, 3, 27, 40), hp = 4, meat = 1, speed = 10.0, herd = [2, 5], shy = 45.0, swims = 0},
	"raccoon": {picture = Rect2(149, 10, 24, 20), speed = 18.0, herd = [1, 1], shy = 50.0, hunts = ["squirrel", "chicken"]},
	"fox": {picture = Rect2(179, 9, 28, 22), speed = 20.0, herd = [1, 1], shy = 65.0, hunts = ["chicken", "duck", "squirrel"]},
	"wolf": {picture = Rect2(224, 9, 32, 23), hp = 8, meat = 1, hide = 1, speed = 20.0, herd = [2, 3], curious = 90.0, bite = 8, hunts = ["sheep", "deer", "fawn", "pig"]},
	"squirrel": {picture = Rect2(4, 43, 24, 18), speed = 24.0, herd = [1, 2], shy = 60.0, hop = 3},
	"sheep": {picture = Rect2(38, 42, 25, 19), hp = 6, meat = 2, speed = 10.0, herd = [2, 4]},
	"duck": {picture = Rect2(0, 0, 32, 25), hp = 2, meat = 1, speed = 12.0, herd = [2, 4], shy = 30.0, swims = 2},
	"cow": {picture = Rect2(132, 37, 26, 25), hp = 10, meat = 3, hide = 2, speed = 10.0, herd = [2, 3]},
	"ox": {picture = Rect2(164, 34, 28, 28), hp = 12, meat = 3, hide = 2, speed = 11.0, herd = [1, 2], curious = 55.0},
	"chicken": {picture = Rect2(199, 45, 17, 19), hp = 2, meat = 1, speed = 12.0, herd = [2, 4], shy = 25.0},
	"pig": {picture = Rect2(225, 41, 30, 23), hp = 8, meat = 2, hide = 1, speed = 11.0, herd = [1, 3]},
	"peacock": {picture = Rect2(2, 76, 42, 36), hp = 4, meat = 1, speed = 9.0, herd = [1, 2], shy = 40.0},
	"brown bear": {picture = Rect2(48, 66, 47, 30), hp = 18, meat = 4, hide = 3, speed = 14.0, herd = [1, 1], curious = 80.0, bite = 20, patience = 3.0, chase = 46.0, hunts = ["deer", "boar"]},
	"polar bear": {picture = Rect2(96, 66, 47, 30), hp = 18, meat = 4, hide = 3, speed = 14.0, herd = [1, 1], curious = 80.0, bite = 20, patience = 3.0, chase = 46.0, hunts = ["deer"]},
	"boar": {picture = Rect2(145, 73, 31, 23), bite = 12, charge = 110.0, hp = 10, meat = 2, hide = 1, speed = 15.0, herd = [1, 3], curious = 60.0},
	"crocodile": {picture = Rect2(178, 65, 76, 28), hp = 16, meat = 3, hide = 2, speed = 9.0, herd = [1, 1], curious = 70.0, bite = 25, ambush = 2.0, chase = 75.0, swims = 1, hunts = ["flamingo", "duck"]},
}
const SOUNDS := {  # cut out of the recordings one folder up. The others have none yet
	"wolf": [preload("res://assets/audio/sound effects/animals/wolf1.wav")],
	"brown bear": [preload("res://assets/audio/sound effects/animals/bear1.wav")],
	"polar bear": [preload("res://assets/audio/sound effects/animals/bear1.wav")],
	"cow": [preload("res://assets/audio/sound effects/animals/cow1.wav")],
	"sheep": [preload("res://assets/audio/sound effects/animals/sheep1.wav")],
	"duck": [preload("res://assets/audio/sound effects/animals/duck1.wav"), preload("res://assets/audio/sound effects/animals/duck2.wav"), preload("res://assets/audio/sound effects/animals/duck3.wav"), preload("res://assets/audio/sound effects/animals/duck4.wav"), preload("res://assets/audio/sound effects/animals/duck5.wav")],
	"peacock": [preload("res://assets/audio/sound effects/animals/peacock1.wav"), preload("res://assets/audio/sound effects/animals/peacock2.wav"), preload("res://assets/audio/sound effects/animals/peacock3.wav"), preload("res://assets/audio/sound effects/animals/peacock4.wav")],
	"boar": [preload("res://assets/audio/sound effects/animals/boar1.wav"), preload("res://assets/audio/sound effects/animals/boar2.wav"), preload("res://assets/audio/sound effects/animals/boar3.wav"), preload("res://assets/audio/sound effects/animals/boar4.wav"), preload("res://assets/audio/sound effects/animals/boar5.wav"), preload("res://assets/audio/sound effects/animals/boar6.wav"), preload("res://assets/audio/sound effects/animals/boar7.wav")],
	"pig": [preload("res://assets/audio/sound effects/animals/pig1.wav"), preload("res://assets/audio/sound effects/animals/pig2.wav"), preload("res://assets/audio/sound effects/animals/pig3.wav"), preload("res://assets/audio/sound effects/animals/pig4.wav")],
}
const WARNS := ["wolf", "brown bear", "polar bear"]  # call when they notice her, and not when they are hit
const CALL_PAUSE := [20.0, 60.0]  # seconds, least and most
const HEARD := 300.0  # pixels
const CALL_VOLUME := -8.0  # decibels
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
const CHASE := 55.0  # pixels per second, a little slower than she is
const CHASE_TIME := 8.0  # seconds, starts again with each bite
const CHASE_REACH := 170.0  # it gives up when she is further away
const THREAT_TIME := 0.9  # seconds it stands still before it comes
const TOO_CLOSE := 40.0  # pixels, there the patience ends at once
const THREAT_PAUSE := 4.0  # seconds after she stepped back
const CHARGE_TIME := 1.2  # seconds it runs
const TREMBLE_TIME := 0.6  # seconds before that it shows that it will
const AMBUSH_WAIT := 0.3  # seconds before it comes
const AMBUSH_PAUSE := 6.0  # seconds until the next one
const BITE_REACH := 6.0  # pixels between its nose and her feet
const BITE_HEIGHT := 20.0  # pixels she can be above or below it, as it only bites to the side
const BITE_WARNING := 0.4  # seconds it draws back first
const BITE_SLACK := 8.0  # pixels she can move away meanwhile and still be bitten
const BITE_PAUSE := 1.2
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

enum {REST, WALK, RUN, HUNTING, VISIT, LED, THREAT, ATTACK}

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
var wait := 0.0  # seconds it stands still during an attack
var rush := 0.0  # seconds left of a charge
var heading := Vector2.ZERO  # of the charge
var bites := false  # when that is over
var quiet := randf_range(3.0, CALL_PAUSE[1])  # seconds until it calls
var voice := AudioStreamPlayer2D.new()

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
	pause = randf_range(0.0, 5.0) if data.has("bite") and not data.has("charge") else randf_range(5.0, HUNT_PAUSE[1])
	picture.centered = false
	picture.region_enabled = true
	picture.flip_h = randf() < 0.5
	add_child(picture)
	voice.max_distance = HEARD
	voice.volume_db = CALL_VOLUME
	add_child(voice)
	var half := int(data.picture.size.x if kind != "duck" else 16.0) / 2
	shadow = main.terrain.shadows.add_spot(Vector2i(half, clampi(half / 4, 2, 5)))
	on_water = _is_water(place)
	_show(false)


func _physics_process(delta: float) -> void:
	var is_near := place.distance_to(main.player.position) < ACTIVE
	shadow.visible = not on_water and not main.room.is_inside()
	if voice.playing and main.room.is_inside():
		voice.stop()
	if not is_near:
		return
	quiet -= delta
	if quiet <= 0.0:
		quiet = randf_range(CALL_PAUSE[0], CALL_PAUSE[1])
		if place.distance_to(main.player.position) < HEARD and animals.may_call():
			call_out()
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
		ATTACK:
			speed = _attack(delta)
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


## The whole pack comes along.
func attack() -> void:
	if state == ATTACK or leashed or not data.has("bite"):
		return
	if data.has("ambush") and on_water:
		home = place  # it comes back here
	state = ATTACK
	other = null
	left = data.get("ambush", CHASE_TIME)
	wait = AMBUSH_WAIT if data.has("ambush") else THREAT_TIME
	bites = false
	rush = 0.0
	goal = place
	way = place
	if data.has("ambush") or data.has("charge"):
		return
	if animals.may_call():
		call_out()
	for mate in animals.get_children():
		if mate.kind == kind and mate.is_physics_processing() and mate.place.distance_to(place) < HUNT_REACH:
			mate.attack()


# Runs after her, draws back, bites. Returns its speed.
func _attack(delta: float) -> float:
	if data.has("charge"):
		return _charge(delta)
	if wait > 0.0:
		picture.flip_h = main.player.position.x < place.x
		wait -= delta
		if wait <= 0.0 and bites:
			bites = false
			wait = BITE_PAUSE
			var side := -1.0 if picture.flip_h else 1.0
			var lunge := create_tween()
			lunge.tween_property(picture, "offset:x", 8.0 * side, 0.08)
			lunge.tween_property(picture, "offset:x", 0.0, 0.25)
			if _reaches(BITE_SLACK) and not main.room.is_inside() and not _is_fenced_off() and main.hunger.hurt(data.bite):
				left = CHASE_TIME
			if data.has("ambush"):
				left = 0.0
		return 0.0
	if _reaches(0.0) and not _is_fenced_off():
		bites = true
		wait = BITE_WARNING
		create_tween().tween_property(picture, "offset:x", 4.0 if main.player.position.x < place.x else -4.0, BITE_WARNING)
		return 0.0
	return data.get("chase", CHASE) if not _reaches(0.0) else 0.0


func _charge(delta: float) -> float:
	if wait > 0.0:
		picture.flip_h = main.player.position.x < place.x
		wait -= delta
		picture.offset.x = roundf(sin(wait * 50.0)) if wait < TREMBLE_TIME and wait > 0.0 else 0.0
		heading = place.direction_to(main.player.position)
		rush = CHARGE_TIME
		return 0.0
	rush -= delta
	direction = heading
	way = place + heading * RUN_AHEAD
	if _reaches(0.0) and not main.room.is_inside() and not _is_fenced_off() and main.hunger.hurt(data.bite):
		rush = 0.0
	if rush <= 0.0:
		wait = BITE_PAUSE
		return 0.0
	return data.charge


func _reaches(slack: float) -> bool:
	var away: Vector2 = (main.player.position - place).abs()
	return away.x < data.picture.size.x / 2 + BITE_REACH + slack and away.y < BITE_HEIGHT + slack


# Something she put up stands between them.
func _is_fenced_off() -> bool:
	for i in 8:
		var tile := _tile(place.lerp(main.player.position, i / 8.0))
		if tile != _tile(main.player.position) and tile != _tile(place) and main.terrain.occupied.has(main.terrain.inside(tile)):
			return true
	return false


## Nothing while it still does.
func call_out() -> void:
	if not SOUNDS.has(kind) or voice.playing or main.room.is_inside():
		return
	voice.stream = SOUNDS[kind].pick_random()
	voice.pitch_scale = randf_range(0.92, 1.08)
	voice.play()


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
		if data.has("bite") and not leashed:
			attack()
		else:
			run_from(main.player)
		if kind not in WARNS:
			call_out()
	return damage


## Fades where it is. It cannot be found any more, see animals.gd.
func die() -> void:
	set_physics_process(false)
	shadow.hide()
	var tween := create_tween()
	tween.tween_property(picture, "modulate:a", 0.0, FADE_TIME)
	tween.parallel().tween_property(voice, "volume_db", -60.0, FADE_TIME)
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
		THREAT:
			goal = place
			picture.flip_h = to_her.x < 0
			if not she_is_out or to_her.length() > data.curious * 1.15 or animals.is_by_fire(main.player.position):
				pause = THREAT_PAUSE
				_rest()
			elif left <= 0.0 or to_her.length() < TOO_CLOSE:
				attack()
		ATTACK:
			var fire: bool = animals.is_by_fire(main.player.position) or animals.is_by_fire(place)
			goal = place if data.has("charge") else main.player.position
			if bites or (rush > 0.0 and wait <= 0.0):
				pass  # it finishes that first
			elif data.has("ambush") and (fire or left <= 0.0 or not she_is_out):
				_rest()
				state = WALK
				goal = home
				left = place.distance_to(home) / data.speed + 1.0
				pause = AMBUSH_PAUSE
			elif fire or left <= 0.0 or not she_is_out or to_her.length() > CHASE_REACH:
				home = place
				pause = randf_range(HUNT_PAUSE[0], HUNT_PAUSE[1])
				_rest()
				if fire:
					run_from(main.player)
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
					if _can_go(_tile(goal)) and (_is_water(goal) or not data.has("ambush")):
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
		if data.has("bite") and not data.has("charge"):
			if animals.is_by_fire(main.player.position):
				return false
			if data.has("patience"):
				state = THREAT
				goal = place
				left = data.patience
				call_out()
				main.inventory_screen.say("The %s growls. Step back!" % kind)
			else:
				attack()
			return true
		state = VISIT
		goal = main.player.position
		left = BORED_TIME
		if kind in WARNS and animals.may_call():  # one for the whole pack
			call_out()
		return true
	return false


func _rest() -> void:
	state = REST
	picture.offset.x = 0.0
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
