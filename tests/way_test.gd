# Run: godot --headless --path . --script res://tests/way_test.gd
# Uses its own folder, so it never touches real worlds.
extends SceneTree

const Worlds := preload("res://menu/worlds.gd")

var folder := "user://test_way_worlds" + str(OS.get_process_id())
var failed := 0
var main: Node2D
var here := Vector2i.ZERO


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	Worlds.current = folder + "/a.json"
	_write('{"name":"A","seed":1}')
	await _play()
	here = Vector2i((main.player.position / 16).floor())
	main.player.position = _middle(here)
	for y in range(-14, 13):
		for x in range(-14, 15):
			var spot := here + Vector2i(x, y)
			var chunk := Vector2i((Vector2(spot) / 32).floor())
			main.terrain.shown[chunk].get_node("Objects").erase_cell(spot - chunk * 32)
	for animal in main.animals.get_children():
		main.animals.remove_child(animal)
		animal.remove()
	main.inventory.slots[0] = ["blueprint", 1]

	# A leashed cow in a dead end of fences, she is on the other side.
	for spot in [[-3, -1], [-3, 0], [-3, 1], [-3, 2], [-3, 3], [-4, -1], [-5, -1], [-6, -1], [-4, 3], [-5, 3], [-6, 3]]:
		main.crates.place(main.crates.snap(_middle(here + Vector2i(spot[0], spot[1]))), "fence")
	var cow = _new("cow", Vector2i(-4, 1))
	cow.leashed = true
	main.player.position = _middle(here + Vector2i(1, 1))
	await _until(func(): return cow.place.distance_to(main.player.position) < 50, 8.0)
	_check("a leashed cow walks out of a dead end", cow.leashed and cow.place.distance_to(main.player.position) < 50)

	# Closed in: it comes as close as it can and does not leave.
	main.crates.place(main.crates.snap(_middle(here + Vector2i(-6, 0))), "fence")
	main.crates.place(main.crates.snap(_middle(here + Vector2i(-6, 1))), "fence")
	main.crates.place(main.crates.snap(_middle(here + Vector2i(-6, 2))), "fence")
	cow.place = _middle(here + Vector2i(-5, 1))
	await _seconds(2.0)
	_check("a closed pen still holds it", Rect2(_middle(here + Vector2i(-5, 0)) - Vector2(8, 8), Vector2(32, 48)).has_point(cow.place))
	cow.leashed = false

	# A wild one that runs from her finds the way out of a corner too.
	main.crates.break_open(_fence_at(-6, 1))
	main.drops.list.clear()
	var deer = _new("deer", Vector2i(-4, 1))
	cow.place = _middle(here + Vector2i(6, 8))
	main.player.position = _middle(here + Vector2i(-2, 1))
	await _until(func(): return deer.place.x < _middle(here + Vector2i(-6, 1)).x, 6.0)
	_check("a deer runs out through the gap", deer.place.x < _middle(here + Vector2i(-6, 1)).x)
	_clear()

	# Pulling a rock around a wall.
	for y in range(-3, 4):
		main.crates.place(main.crates.snap(_middle(here + Vector2i(0, y))), "fence")
	var ox = _new("ox", Vector2i(-3, 0))
	ox.leashed = true
	ox.rock = main.crates.place(main.crates.snap(_middle(here + Vector2i(-5, 0)), "boulder 1"), "boulder 1")
	main.crates.set_pulled(ox.rock, true)
	main.player.position = _middle(here + Vector2i(4, 0))
	await _until(func(): return ox.rock.position.x > _middle(here + Vector2i(1, 0)).x, 14.0)
	_check("an ox pulls its rock around a wall", ox.leashed and ox.rock.position.x > _middle(here + Vector2i(1, 0)).x)
	var rock = ox.rock
	rock.position += Vector2(5, 3)
	var left: Vector2 = rock.position
	main.ropes.untie(ox)
	_check("let go, it goes onto the closest tiles", rock.position == main.crates.snap(rock.position - Vector2(0, 8), rock.item) and rock.position.distance_to(left) < 16 and main.crates._tiles(rock.position, rock.item).all(func(tile): return not main.terrain.is_free(tile)))
	var second = main.crates.place(rock.position + Vector2(7, 2), "boulder 2")
	main.crates.set_pulled(second, true)
	var place: Vector2 = main.crates.closest_free(second.position, second.item)
	_check("but not onto something else", not main.crates.area(place, second.item).grow(-1).intersects(main.crates.area(rock.position, rock.item)) and place.distance_to(second.position) < 48)
	_clear()

	# Water: a cow follows her in, and comes back when she lets it go.
	var coast := _coast()
	var way := coast[1]
	main.player.position = _middle(coast[0])
	main.terrain.load_now()
	await _frames(3)
	_clear()
	here = coast[0]
	cow = _new("cow", Vector2i.ZERO)
	_check("a cow does not go into the water by itself", not cow._can_go(coast[0] + way * 6))
	cow.leashed = true
	main.player.position = _middle(coast[0] + way * 6)
	await _until(func(): return cow._is_lost(), 6.0)
	await _seconds(1.0)
	_check("on a leash it swims after her", cow._is_lost() and cow.place.distance_to(main.player.position) < 50)
	main.ropes.unleash(cow)
	main.player.position = _middle(coast[0] - way * 8)
	await _until(func(): return not cow._is_lost(), 14.0)
	_check("let go, it comes back to land", not cow._is_lost() and cow.state != cow.LED)
	var duck = _new("duck", way * 4)
	var stuck := 0.0
	for i in 40:
		var before: Vector2 = duck.place
		duck.left = 0.0 if duck.state == duck.REST else duck.left
		await _seconds(0.1)
		stuck = stuck + 0.1 if duck.state == duck.WALK and duck.place == before else 0.0
		if stuck > 0.6:
			break
	_check("a duck does not swim against things", stuck <= 0.6)

	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	DirAccess.remove_absolute(Worlds.current)
	DirAccess.remove_absolute(folder)
	print("failed: ", failed)
	quit(failed)


# A shallow or deep shore: the last tile of free land, and the side where 8 tiles of water are.
func _coast() -> Array[Vector2i]:
	var code := func(tile): return main.terrain.natural_code(main.terrain.inside(tile)).x
	for y in range(100, 1900, 37):
		for x in range(100, 1900):
			var tile := Vector2i(x, y)
			if code.call(tile) >= 32 and code.call(tile + Vector2i(1, 0)) < 16 and range(1, 9).all(func(i): return code.call(tile + Vector2i(i, 0)) < 16) and range(0, 9).all(func(i): return code.call(tile - Vector2i(i, 0)) >= 32):
				return [tile, Vector2i(1, 0)]
	return []


func _clear() -> void:
	for animal in main.animals.get_children():
		main.animals.remove_child(animal)
		animal.remove()
	for chunk in main.animals.herds:
		main.animals.herds[chunk] = []
	while main.crates.get_child_count():
		main.crates.remove(main.crates.get_child(0))


func _new(kind: String, offset: Vector2i) -> Node2D:
	return main.animals._add(kind, here + offset, main.animals.herds.keys()[0], Vector3i(randi(), 2, 3))


func _fence_at(x: int, y: int) -> Node2D:
	for crate in main.crates.get_children():
		if crate.position == main.crates.snap(_middle(here + Vector2i(x, y))):
			return crate
	return null


func _seconds(time: float) -> void:
	await create_timer(time).timeout


func _until(done: Callable, time: float) -> void:
	var end := Time.get_ticks_msec() + time * 1000
	while Time.get_ticks_msec() < end and not done.call():
		await physics_frame


func _middle(tile: Vector2i) -> Vector2:
	return Vector2(tile) * 16 + Vector2(8, 8)


func _write(text: String) -> void:
	FileAccess.open(Worlds.current, FileAccess.WRITE).store_string(text)


func _play() -> void:
	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	change_scene_to_file("res://main.tscn")
	await _frames(30)
	main = current_scene


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(what: String, ok: bool) -> void:
	failed += int(not ok)
	print("ok   " if ok else "FAIL ", what)
