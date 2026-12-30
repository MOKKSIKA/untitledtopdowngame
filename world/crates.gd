extends Node2D
## Places, finds, opens and saves crates.

const Crate := preload("res://world/crate.gd")
const Inventory := preload("res://inventory/inventory.gd")
const REACH := 40.0  # pixels from her feet
const SHADOW := Vector2i(9, 3)

var opened: Crate

@onready var main := get_parent()


## The foot of the crate that would stand under a point, on the tiles of the world or of the room she is in.
func snap(point: Vector2) -> Vector2:
	var corner: Vector2 = main.room.floor_corner() if main.room.is_inside() else Vector2.ZERO
	return ((point - corner) / Crate.SIZE).floor() * Crate.SIZE + corner + Vector2(Crate.SIZE / 2.0, Crate.SIZE)


func can_place(foot: Vector2) -> bool:
	var player: Vector2 = main.player.position
	var rect := Rect2(foot - Vector2(Crate.SIZE / 2.0, Crate.SIZE), Vector2(Crate.SIZE, Crate.SIZE))
	if rect.get_center().distance_to(player) > REACH or Rect2(foot + Crate.SOLID.position, Crate.SOLID.size).grow(1).intersects(Rect2(player - Vector2(6, 6), Vector2(12, 6))):
		return false
	if get_children().any(func(crate): return crate.home == main.room.home and crate.rect().grow(-1).intersects(rect)):
		return false
	return main.room.has_space(rect) if main.room.is_inside() else main.terrain.is_free(_tile(foot))


func place(foot: Vector2) -> void:
	_add(foot, main.room.home)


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
	main.drops.spill(crate.inventory.slots + [["crate", 1]], crate.position)
	if crate.home == main.room.OUTSIDE:
		main.terrain.occupied.erase(_inside(_tile(crate.position)))
	crate.shadow.queue_free()
	remove_child(crate)
	crate.queue_free()


func to_data() -> Array:
	var size := float(main.terrain.Generator.SIZE * main.terrain.TILE)
	return get_children().map(func(crate):
		var home: int = -1 if crate.home == main.room.OUTSIDE else crate.home.x + crate.home.y * main.terrain.Generator.SIZE
		return [fposmod(crate.position.x, size), fposmod(crate.position.y, size), home, crate.inventory.to_data()])


func load_data(data: Variant) -> void:
	if data is not Array:
		return
	for entry in data:
		if entry is Array and entry.size() == 4 and entry.slice(0, 3).all(func(part): return part is float):
			var home: Vector2i = main._tile(entry[2]) if entry[2] >= 0 else main.room.OUTSIDE
			_add(Vector2(entry[0], entry[1]), home if main.terrain.buildings.has(home) else main.room.OUTSIDE).inventory.load_data(entry[3])


func _add(foot: Vector2, home: Vector2i) -> Crate:
	var crate := Crate.new()
	crate.position = foot
	crate.home = home
	crate.shadow = main.terrain.shadows.add_spot(SHADOW)
	add_child(crate)
	if home == main.room.OUTSIDE:
		main.terrain.occupied[_inside(_tile(foot))] = true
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
	crate.collision_layer = main.player.collision_mask if crate.visible else 0
	crate.shadow.visible = crate.visible
	crate.shadow.position = crate.position - Vector2(0, 1)


func _tile(foot: Vector2) -> Vector2i:
	return Vector2i(((foot - Vector2(0, 1)) / main.terrain.TILE).floor())


func _inside(tile: Vector2i) -> Vector2i:
	var size: int = main.terrain.Generator.SIZE
	return Vector2i(posmod(tile.x, size), posmod(tile.y, size))
