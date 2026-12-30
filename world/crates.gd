extends Node2D
## Places, finds, opens and saves crates and workbenches.

const Crate := preload("res://world/crate.gd")
const Bench := preload("res://world/bench.gd")
const Inventory := preload("res://inventory/inventory.gd")
const REACH := 40.0  # pixels from her feet

var opened: Crate

@onready var main := get_parent()


## The foot of the crate that would stand under a point, on the tiles of the world or of the room she is in.
func snap(point: Vector2) -> Vector2:
	var corner: Vector2 = main.room.floor_corner() if main.room.is_inside() else Vector2.ZERO
	return ((point - corner) / Crate.SIZE).floor() * Crate.SIZE + corner + Vector2(Crate.SIZE / 2.0, Crate.SIZE)


func can_place(foot: Vector2, item := "crate") -> bool:
	var player: Vector2 = main.player.position
	var rect := _ground(foot, item)
	var solid: Rect2 = Crate.KINDS[item].solid
	if rect.get_center().distance_to(player) > REACH or Rect2(foot + solid.position, solid.size).grow(1).intersects(Rect2(player - Vector2(6, 6), Vector2(12, 6))):
		return false
	if get_children().any(func(crate): return crate.home == main.room.home and _ground(crate.position, crate.item).grow(-1).intersects(rect)):
		return false
	return main.room.has_space(rect) if main.room.is_inside() else can_stand(foot, item)


func place(foot: Vector2, item := "crate") -> Crate:
	return _add(foot, main.room.home, item)


## Whether all the ground below is free, outdoors.
func can_stand(foot: Vector2, item: String) -> bool:
	return _tiles(foot, item).all(main.terrain.is_free)


## While an animal pulls it, nobody bumps into a rock.
func set_pulled(rock: Crate, on: bool) -> void:
	rock.pulled = on
	for tile in _tiles(rock.position, rock.item):
		if on:
			main.terrain.occupied.erase(_inside(tile))
		else:
			main.terrain.occupied[_inside(tile)] = true


## The empty mold that catches what a crucible pours out.
func mold_under(crucible: Bench) -> Bench:
	for crate: Crate in get_children():
		if crate.item == "mold" and crate.home == crucible.home and crate.since < 0 and crate.position.distance_to(crucible.position + Vector2(0, Crate.SIZE)) < 1:
			return crate
	return null


## The crate drawn at a point, if she can reach it.
func at(point: Vector2) -> Crate:
	var best: Crate = null
	for crate: Crate in get_children():
		if crate.home == main.room.home and crate.rect().has_point(point) and crate.position.distance_to(main.player.position) < REACH:
			if best == null or crate.position.y > best.position.y:
				best = crate
	return best


func open(crate: Crate) -> void:
	opened = crate
	main.inventory_screen.open_crate(crate.inventory)


## Gives back the crate and everything in it.
func break_open(crate: Crate) -> void:
	var resource: Array = main.breaker.RESOURCES[crate.item]
	main.drops.spill(crate.inventory.slots + [[resource[1], resource[2]]], crate.position)
	remove(crate)


func remove(crate: Crate) -> void:
	main.ropes.forget(crate)
	if crate.home == main.room.OUTSIDE:
		for tile in _tiles(crate.position, crate.item):
			main.terrain.occupied.erase(_inside(tile))
	crate.shadow.queue_free()
	remove_child(crate)
	crate.queue_free()


func to_data() -> Array:
	var size := float(main.terrain.Generator.SIZE * main.terrain.TILE)
	return get_children().map(func(crate):
		var home: int = -1 if crate.home == main.room.OUTSIDE else crate.home.x + crate.home.y * main.terrain.Generator.SIZE
		var entry := [fposmod(crate.position.x, size), fposmod(crate.position.y, size), home, crate.inventory.to_data()]
		return entry + [crate.item, crate.since, crate.cooking] if crate is Bench else entry)


func load_data(data: Variant) -> void:
	if data is not Array:
		return
	for entry in data:
		if entry is Array and entry.size() in [4, 6, 7] and entry.slice(0, 3).all(func(part): return part is float):
			var home: Vector2i = main._tile(entry[2]) if entry[2] >= 0 else main.room.OUTSIDE
			if entry.size() > 4 and not (entry[4] is String and Crate.KINDS.has(entry[4]) and entry[4] != "crate" and entry[5] is float):
				continue
			var crate := _add(Vector2(entry[0], entry[1]), home if main.terrain.buildings.has(home) else main.room.OUTSIDE, entry[4] if entry.size() > 4 else "crate")
			crate.inventory.load_data(entry[3])
			if crate is Bench:
				crate.since = minf(entry[5], main.terrain.clock + Bench.POUR_DELAY)
				if entry.size() == 7 and entry[6] is float:
					crate.cooking = minf(entry[6], main.terrain.clock)


func _add(foot: Vector2, home: Vector2i, item: String) -> Crate:
	var crate: Crate = Crate.new(item) if item == "crate" else Bench.new(item)
	crate.position = foot
	crate.home = home
	crate.shadow = main.terrain.shadows.add_spot(Crate.KINDS[item].shadow)
	add_child(crate)
	if home == main.room.OUTSIDE:
		for tile in _tiles(foot, item):
			main.terrain.occupied[_inside(tile)] = true
	_update(crate)
	return crate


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
	crate.shadow.visible = crate.visible
	crate.shadow.position = crate.position - Vector2(0, 1)


# What it stands on: one tile deep and at least one wide.
func _ground(foot: Vector2, item: String) -> Rect2:
	var width := maxf(Crate.KINDS[item].solid.size.x, Crate.SIZE)
	return Rect2(foot - Vector2(width / 2, Crate.SIZE), Vector2(width, Crate.SIZE))


func _tiles(foot: Vector2, item: String) -> Array:
	var rect := _ground(foot, item).grow(-1)
	var y := floori(rect.get_center().y / main.terrain.TILE)
	return range(floori(rect.position.x / main.terrain.TILE), floori(rect.end.x / main.terrain.TILE) + 1).map(func(x): return Vector2i(x, y))


func _inside(tile: Vector2i) -> Vector2i:
	var size: int = main.terrain.Generator.SIZE
	return Vector2i(posmod(tile.x, size), posmod(tile.y, size))
