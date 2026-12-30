# Run: godot --headless --path . --script res://tests/rope_test.gd
# Uses its own folder, so it never touches real worlds.
extends SceneTree

const Worlds := preload("res://menu/worlds.gd")

var folder := "user://test_rope_worlds" + str(OS.get_process_id())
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
	_empty()

	# Leash.
	var cow = _new("cow", Vector2i(2, 0))
	_hold("leash", 1)
	_use({type = "cow", animal = cow})
	_check("the leash is on and used up", cow.leashed and main.inventory.count("leash") == 0 and main.animals.kept.has(cow.id))
	main.player.position += Vector2(60, 0)
	var before: float = cow.place.distance_to(main.player.position)
	cow.place = main.player.position - Vector2(70, 0)
	await _seconds(1.5)
	_check("it follows", cow.place.distance_to(main.player.position) < 60 and before > 0)
	_use({type = "cow", animal = cow})
	_check("a click gives the leash back", not cow.leashed and main.inventory.count("leash") == 1)
	_use({type = "cow", animal = cow})
	cow.place = main.player.position + Vector2(400, 0)
	await _frames(5)
	_check("it slips off far away", not cow.leashed)

	# Rocks.
	var rock := _find_rock(["large rock"])
	_check("found a boulder", not rock.is_empty())
	main.player.position = main.terrain.foot_of(rock) + Vector2(0, 20)
	var tile: Vector2i = main.terrain.tile_of(rock)
	var drawn: Rect2 = main.terrain.target_rect(rock)
	_hold("rope", 1)
	_use(rock)
	var loose = main.ropes.waiting
	_check("a rope ties to the boulder", loose != null and loose.is_rock() and main.terrain.picked.get(tile) == INF)
	_check("which does not jump", loose != null and loose.rect().get_center().distance_to(drawn.get_center()) < 8)
	_use({type = loose.item, crate = loose})
	_check("a second click cancels it", main.ropes.waiting == null and main.inventory.count("rope") == 1)
	_use({type = loose.item, crate = loose})
	var pig = _new("pig", Vector2i(1, 0))
	pig.id = Vector3i(9, 9, 9)
	_use({type = "pig", animal = pig})
	_check("a pig cannot pull", pig.rock == null and main.ropes.waiting == loose)
	cow.place = main.player.position
	_use({type = "cow", animal = cow})
	_check("a cow can", cow.rock == loose and main.inventory.count("rope") == 0 and main.ropes.waiting == null)
	var start: Vector2 = loose.position
	for way in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1)]:
		for i in 60:
			main.ropes._drag(loose, start + way * (main.ropes.LENGTH + i))
	_check("the rock is pulled along", loose.position != start)
	cow.set_physics_process(false)
	cow.place = loose.position + Vector2(20, 0)
	cow.position = cow.place.round()
	await _frames(3)

	# Saved.
	await _play()
	var again: Array = main.animals.kept.values().filter(func(animal): return animal.kind == "cow")
	_check("cow and rock are saved together", again.size() == 1 and again[0].rock != null and again[0].rock.pulled)
	cow = again[0]
	loose = cow.rock
	_hold("", 0)
	_use({type = loose.item, crate = loose})
	_check("untying gives the rope back", cow.rock == null and not loose.pulled and main.inventory.count("rope") == 1)
	_hold("rope", 1)
	_use({type = loose.item, crate = loose})
	_use({type = "cow", animal = cow})
	main.crates.break_open(loose)
	await _frames(2)
	_check("breaking the rock lets the cow go", cow.rock == null)

	# Anvil.
	rock = _find_rock(["limestone"])
	_hold("stone chisel", 1)
	if rock:
		_check("no anvil from limestone", main.ropes.action(rock).is_empty())
	rock = _find_rock(["large rock"])
	_use(rock)
	var anvils: Array = main.crates.get_children().filter(func(crate): return crate.item == "stone anvil")
	_check("a chisel carves an anvil and is kept", anvils.size() == 1 and main.inventory.count("stone chisel") == 1)
	_check("the anvil stands", anvils.size() == 1 and anvils[0].inventory != null and main.ropes.waiting == null)

	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	_write('{"name":"A","seed":1,"kept":[5,["cow"],["dragon",1,1,1,1,1,0,-1],["cow",50,50,1,1,1,0,999]]}')
	change_scene_to_file("res://main.tscn")
	await _frames(4)
	_check("damaged ones are left out", current_scene.animals.kept.size() == 1 and current_scene.animals.kept.values()[0].rock == null)

	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	DirAccess.remove_absolute(Worlds.current)
	DirAccess.remove_absolute(folder)
	print("failed: ", failed)
	quit(failed)


func _find_rock(kinds: Array) -> Dictionary:
	for chunk in main.terrain.shown:
		var objects = main.terrain.shown[chunk].get_node("Objects")
		for cell in objects.get_used_cells():
			if objects.type_of(cell) in kinds:
				return {type = objects.type_of(cell), chunk = chunk, cell = cell}
	return {}


func _hold(item: String, amount: int) -> void:
	main.inventory.slots.fill(null)
	if item:
		main.inventory.slots[0] = [item, amount]
	main.inventory_screen.selected = 0


func _use(target: Dictionary) -> void:
	main.breaker.target = target
	main.breaker.interact()


# Out of the way, but not gone, or their chunks would be filled again.
func _empty() -> void:
	for animal in main.animals.get_children():
		main.animals.remove_child(animal)
		animal.remove()
	for chunk in main.animals.herds:
		main.animals.herds[chunk] = []


func _new(kind: String, offset: Vector2i) -> Node2D:
	var tile := here + offset
	return main.animals._add(kind, tile, Vector2i((Vector2(tile) / 32).floor()), Vector3i(1, 2, 3))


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


func _seconds(time: float) -> void:
	await create_timer(time).timeout


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(what: String, ok: bool) -> void:
	failed += int(not ok)
	print("ok   " if ok else "FAIL ", what)
