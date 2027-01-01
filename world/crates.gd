extends Node2D
## Places, finds, opens and saves crates and workbenches.

const Crate := preload("res://world/crate.gd")
const Bench := preload("res://world/bench.gd")
const Fence := preload("res://world/fence.gd")
const Inventory := preload("res://inventory/inventory.gd")
const REACH := 40.0  # pixels from her feet
const FREE_REACH := 5  # tiles around a rock that is let go
const PLACE_REACH := 96.0  # the same for putting one down

var opened: Crate
var moving: Crate  # that she is moving with the blueprint, it is not in its own way

@onready var main := get_parent()


## The foot of what would stand under a point, on the tiles of the world or of the room she is in. The middle of something 2 tiles wide is between them.
func snap(point: Vector2, item := "crate") -> Vector2:
	var corner: Vector2 = main.room.floor_corner() if main.room.is_inside() else Vector2.ZERO
	var middle := Vector2(Crate.KINDS[item].tiles.x % 2 * Crate.SIZE / 2.0, Crate.SIZE)
	return ((point - corner - Vector2(middle.x, 0)) / Crate.SIZE + Vector2(0.501, 0)).floor() * Crate.SIZE + corner + middle  # a bit over half, so the middle of a tile always goes the same way


func can_place(foot: Vector2, item := "crate") -> bool:
	var player: Vector2 = main.player.position
	var rect := area(foot, item)
	var solid: Rect2 = Crate.KINDS[item].solid
	if is_too_far(foot, item) or Rect2(foot + solid.position, solid.size).grow(1).intersects(Rect2(player - Vector2(6, 6), Vector2(12, 6))):
		return false
	if get_children().any(func(crate): return crate != moving and crate.home == main.room.home and area(crate.position, crate.item).grow(-1).intersects(rect)):
		return false
	if not main.room.is_inside() and main.animals.get_children().any(func(animal): return rect.has_point(animal.place)):
		return false
	return main.room.has_space(rect) if main.room.is_inside() else _tiles(foot, item).all(main.terrain.is_free.bind(false))  # the others are checked above


func is_someone_in(rect: Rect2) -> bool:
	return rect.intersects(Rect2(main.player.position - Vector2(6, 6), Vector2(12, 6))) or main.animals.get_children().any(func(animal): return rect.has_point(animal.place))


## The tiles that have to be free for it.
func area(foot: Vector2, item: String) -> Rect2:
	var size: Vector2 = Crate.KINDS[item].tiles * Crate.SIZE
	return Rect2(foot - Vector2(size.x / 2, size.y), size)


## With everything in it.
func move(crate: Crate, foot: Vector2) -> void:
	crate.position = foot
	crate.home = main.room.home
	arrange()
	_update(crate)


## A house was moved.
func move_home(from: Vector2i, to: Vector2i, way: Vector2) -> void:
	for crate: Crate in get_children():
		if crate.home == from:
			crate.home = to
			crate.position += way


func is_too_far(foot: Vector2, item: String) -> bool:
	return area(foot, item).get_center().distance_to(main.player.position) > PLACE_REACH


func place(foot: Vector2, item := "crate") -> Crate:
	var crate := _add(foot, main.room.home, item)
	arrange()
	return crate


## Whether a rock can be pulled there, outdoors. Only what is solid of it has to fit, so it does not get caught everywhere.
func can_stand(foot: Vector2, item: String) -> bool:
	var width: float = Crate.KINDS[item].solid.size.x - 2
	var row := floori((foot.y - Crate.SIZE / 2.0) / Crate.SIZE)
	return range(floori((foot.x - width / 2) / Crate.SIZE), floori((foot.x + width / 2) / Crate.SIZE) + 1).all(func(x): return main.terrain.is_free(Vector2i(x, row)))


## The closest place on the tiles for a rock that is let go, or where it is if there is none near.
func closest_free(foot: Vector2, item: String) -> Vector2:
	var best := foot
	var away := INF
	for y in range(-FREE_REACH, FREE_REACH + 1):
		for x in range(-FREE_REACH, FREE_REACH + 1):
			var spot := snap(foot + Vector2(x, y - 0.5) * Crate.SIZE, item)
			var solid := Rect2(spot + Crate.KINDS[item].solid.position, Crate.KINDS[item].solid.size).grow(1)
			if spot.distance_to(foot) < away and not is_someone_in(solid) and _tiles(spot, item).all(main.terrain.is_free):
				best = spot
				away = spot.distance_to(foot)
	return best


## While an animal pulls it, nobody bumps into a rock.
func set_pulled(rock: Crate, on: bool) -> void:
	rock.pulled = on
	arrange()


## The empty mold that catches what a crucible pours out.
func mold_under(crucible: Bench) -> Bench:
	for crate: Crate in get_children():
		if crate.item == "mold" and crate.home == crucible.home and crate.since < 0 and crate.position.distance_to(crucible.position + Vector2(0, Crate.SIZE)) < 1:
			return crate
	return null


## The bed she slept in last, or null.
func last_bed() -> Crate:
	var best: Bench = null
	for crate: Crate in get_children():
		if crate.item == Bench.BED and crate.since > (best.since if best else -1.0):
			best = crate
	return best


## The closest place to something in the room where she can stand, or where she is if it is full.
func beside(crate: Crate) -> Vector2:
	var best: Vector2 = main.player.position
	var away := INF
	for y in range(-8, 3):
		for x in range(-6, 7):
			var spot := crate.position + Vector2(x, y) * Crate.SIZE / 2.0
			var feet := Rect2(spot - Vector2(7, 7), Vector2(14, 8))
			if spot.distance_to(crate.position) < away and main.room.has_space(feet) and not get_children().any(func(other): return other.home == main.room.home and Rect2(other.position + Crate.KINDS[other.item].solid.position, Crate.KINDS[other.item].solid.size).intersects(feet)):
				best = spot
				away = spot.distance_to(crate.position)
	return best


## The crate drawn at a point, if she can reach it.
func at(point: Vector2, reach := REACH) -> Crate:
	var best: Crate = null
	for crate: Crate in get_children():
		if crate.home == main.room.home and crate.rect().has_point(point) and crate.position.distance_to(main.player.position) < reach:
			if main.terrain.Objects.is_picked(crate.position.y, best.position.y if best else INF, main.player.position.y):
				best = crate
	return best


func open(crate: Crate) -> void:
	opened = crate
	main.inventory_screen.open_crate(crate.inventory, crate as Bench)


## Gives back the crate and everything in it.
func break_open(crate: Crate) -> void:
	var resource: Array = main.breaker.RESOURCES[crate.item]
	var item: String = resource[1]
	if crate.item == "jug":
		item = crate.as_item()
	main.drops.spill(crate.inventory.slots + [[item, resource[2]]], crate.position)
	remove(crate)


func remove(crate: Crate) -> void:
	main.ropes.forget(crate)
	main.crafting_screen.cancel(crate, crate.position)
	crate.shadow.queue_free()
	remove_child(crate)
	arrange()
	crate.queue_free()


func to_data() -> Array:
	var size := float(main.terrain.Generator.SIZE * main.terrain.TILE)
	return get_children().map(func(crate):
		var home: int = -1 if crate.home == main.room.OUTSIDE else crate.home.x + crate.home.y * main.terrain.Generator.SIZE
		var entry := [fposmod(crate.position.x, size), fposmod(crate.position.y, size), home, crate.inventory.to_data()]
		if crate is Fence:
			return entry + [crate.item, crate.state]
		if crate is Bench:
			entry += [crate.item, crate.since, crate.water if crate.item == "jug" else crate.cooking]
			return entry + [main.crafting_screen.jobs[crate]] if main.crafting_screen.jobs.has(crate) else entry
		return entry)


## is_old: from when everything stood in the middle of a tile.
func load_data(data: Variant, is_old := false) -> void:
	if data is not Array:
		return
	for entry in data:
		if entry is Array and entry.size() in [4, 6, 7, 8] and entry.slice(0, 3).all(func(part): return part is float):
			var home: Vector2i = main._tile(entry[2]) if entry[2] >= 0 else main.room.OUTSIDE
			if entry.size() > 4 and not (entry[4] is String and Crate.KINDS.has(entry[4]) and entry[4] != "crate" and entry[5] is float):
				continue
			var crate := _add(Vector2(entry[0], entry[1]), home if main.terrain.buildings.has(home) else main.room.OUTSIDE, entry[4] if entry.size() > 4 else "crate")
			crate.inventory.load_data(entry[3])
			if is_old and not crate.is_rock():
				crate.position.x += to_line(crate.item)
			if crate is Bench:
				crate.since = minf(entry[5], main.terrain.clock + Bench.POUR_DELAY)
				if entry.size() >= 7 and entry[6] is float and crate.item == "jug":
					crate.water = clampi(int(entry[6]), 0, Bench.JUGS["full jug"])
				elif entry.size() >= 7 and entry[6] is float:
					crate.cooking = minf(entry[6], main.terrain.clock)
				if entry.size() == 8 and not Bench.PARTS.has(crate.item) and not crate.is_rock():
					main.crafting_screen.load_job(crate, entry[7])
			elif crate is Fence and crate.item == Fence.GATE:
				crate.state = clampi(int(entry[5]), Fence.CLOSED, Fence.RIGHT)
	arrange()


## How far something from an old world file has to move to be between two tiles.
func to_line(item: String) -> float:
	return 0.0 if Crate.KINDS[item].tiles.x % 2 else Crate.SIZE / 2.0


func _add(foot: Vector2, home: Vector2i, item: String) -> Crate:
	var crate: Crate = Crate.new(item) if item == "crate" else Fence.new(item) if item in ["fence", "gate"] else Bench.new(item)
	crate.position = foot
	crate.home = home
	crate.shadow = main.terrain.shadows.add_spot(Crate.KINDS[item].shadow)
	add_child(crate)
	_update(crate)
	return crate


## After any change: which tiles they stand on, and how fences join. From scratch, because a tile can belong to two of them.
func arrange() -> void:
	main.terrain.occupied.clear()
	var fences := {}
	for crate: Crate in get_children():
		if crate.is_fence():
			fences[main.terrain.inside(crate.tile())] = crate
		if crate.home == main.room.OUTSIDE and not crate.pulled and not crate.is_open():
			var tiles := _tiles(crate.position, crate.item)
			for tile in tiles:
				main.terrain.occupied[main.terrain.inside(tile)] = tile.y == tiles[-1].y
	for fence in fences.values():
		fence.turn(fences)
	for fence in fences.values():
		fence.join(fences)


func _physics_process(_delta: float) -> void:
	for crate: Crate in get_children():
		_update(crate)
	if opened and not main.inventory_screen.crate:
		opened = null
	elif opened and (opened.home != main.room.home or opened.position.distance_to(main.player.position) > REACH * 1.5):
		main.inventory_screen.close()


# Only those where she is can be seen and touched.
func _update(crate: Crate) -> void:
	var size := float(main.terrain.Generator.SIZE * main.terrain.TILE)
	# The world repeats: show it on her side of the edge.
	var around: Vector2 = ((crate.position - main.player.position) / size).round() * size
	if around:
		crate.position -= around
	crate.visible = crate.home == main.room.home
	crate.collision_layer = main.player.collision_mask if crate.visible and not crate.pulled else 0
	crate.shadow.visible = crate.visible and crate.has_shadow
	crate.shadow.position = crate.position + crate.shadow_at


# The closest ones for a rock that was pulled somewhere. The front row is last.
func _tiles(foot: Vector2, item: String) -> Array:
	var first := Vector2i((area(foot, item).position / main.terrain.TILE).round())
	var count: Vector2i = Crate.KINDS[item].tiles
	return range(count.x * count.y).map(func(i): return first + Vector2i(i % count.x, i / count.x))
