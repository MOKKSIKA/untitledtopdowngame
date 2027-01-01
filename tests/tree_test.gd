extends SceneTree
## Seeds, growth stages and shaking of trees.
## Run with: godot --headless --path . --script res://tests/tree_test.gd

const Worlds := preload("res://menu/worlds.gd")
const Generator := preload("res://world/world_generator.gd")
const Breaker := preload("res://world/breaker.gd")
const Inventory := preload("res://inventory/inventory.gd")

var folder := "user://test_trees" + str(OS.get_process_id())
var failed := 0
var main: Node
var here: Vector2i


func _initialize() -> void:
	var tiles: TileSet = preload("res://world/object_tiles.tres")
	for kind in Generator.GROWTH:
		var types: Array = Generator.GROWTH[kind].map(func(stage): return tiles.get_source(stage.x).get_tile_data(Vector2i(stage.y, stage.z), 0).get_custom_data("type"))
		_check("%s grows from a seed to a tree and has a seed item" % kind, types[0] == "sapling" and types[-1] == kind.trim_prefix("autumn ") and Inventory.ITEMS.has(Breaker.TREE_SEEDS[kind]))

	DirAccess.make_dir_recursive_absolute(folder)
	Worlds.current = folder + "/a.json"
	FileAccess.open(Worlds.current, FileAccess.WRITE).store_string('{"name":"A","seed":1}')
	await _play()
	here = Vector2i((main.player.position / 16).floor())
	_clear()
	var land = main.terrain
	var spot := here + Vector2i(1, 0)
	main.player.position = _middle(here) + Vector2(-16, 0)

	# Planting.
	main.inventory.slots[0] = ["acorn", 3]
	await _aim(spot)
	await _right_click()
	_check("a right click plants one", main.inventory.count("acorn") == 2 and _drawn(spot) == Generator.GROWTH.oak[0])
	await _right_click()
	_check("not two on one tile", main.inventory.count("acorn") == 2 and land.trees.size() == 1)
	land.dug[land.inside(here + Vector2i(1, 1))] = INF
	_check("only on grass", not land.can_plant_tree(here + Vector2i(1, 1)) and land.can_plant_tree(here + Vector2i(2, 1)))
	land.dug.clear()

	# Growing, also while the world is closed.
	var seen := []
	for i in 9:
		if seen.is_empty() or seen[-1] != _drawn(spot):
			seen.append(_drawn(spot))
		if i == 4:
			await _play()
			land = main.terrain
			main.player.position = _middle(here) + Vector2(-16, 0)
			_check("it is kept", _drawn(spot) == seen[-1])
		land.clock += land.GROW_TIME / 7
		land._grow_trees()
	_check("it goes through every stage", seen == Generator.GROWTH.oak)

	# Shaking.
	_clear_drops()
	main.inventory.slots.fill(null)
	await _aim(spot)
	main.breaker.cooldown = 0.0
	await _right_click()
	_check("a right click shakes it", land.shown[_chunk(spot)].get_node("Objects").shaking.has(_cell(spot)))
	_clear_drops()
	for i in 1000:
		main.breaker.cooldown = 0.0
		main.breaker.interact()
	var fallen: int = main.drops.list.size()
	_check("about 10%% of the time an acorn falls (%d of 1000)" % fallen, fallen > 60 and fallen < 145 and main.drops.list.all(func(drop): return drop.item == "acorn"))
	_clear_drops()
	main.breaker.cooldown = 1.0
	for i in 200:
		main.breaker.interact()
	_check("not faster than hitting", main.drops.list.is_empty())

	# Felling and growing back.
	_fell()
	_check("felled it gives wood and its seeds", _count("wood") == 4 and _count("acorn") in [1, 2] and _type(spot) == "stump")
	await _play()
	land = main.terrain
	_check("the stump is kept", _type(spot) == "stump")
	main.player.position = _middle(here) + Vector2(-64, 0)
	land.clock += land.REGROW_TIME
	land._regrow()
	land._grow_trees()
	_check("it starts again as a seed", _drawn(spot) == Generator.GROWTH.oak[0] and land.stumps.is_empty())
	land.clock += land.GROW_TIME * 3.5 / 7
	land._grow_trees()
	_check("a young tree", _drawn(spot) == Generator.GROWTH.oak[3])
	main.player.position = _middle(here) + Vector2(-16, 0)
	await _aim(spot)
	_clear_drops()
	_fell()
	_check("which gives less wood", _count("wood") == 2 and _count("acorn") in [1, 2])

	# A sapling.
	_clear_drops()
	land.stumps.clear()
	land.plant_tree(spot, "birch")
	await _aim(spot)
	_check("a seed can be pointed at", main.breaker.target.get("type") == "sapling")
	main.breaker.hit()
	_check("by hand it only gives its seed back", main.drops.list.map(func(drop): return drop.item) == ["birch seeds"] and land.trees.is_empty() and _drawn(spot).x == -1)
	land.clock += 1e5
	land._regrow()
	land._grow_trees()
	_check("and is gone for good", _drawn(spot).x == -1)

	# A trunk does not grow into her.
	land.plant_tree(spot, "pine")
	main.player.position = _middle(spot)
	land.clock += land.GROW_TIME
	land._grow_trees()
	_check("no trunk on top of her", _type(spot) != "pine")
	main.player.position = _middle(here) + Vector2(-32, 0)
	land._grow_trees()
	_check("once she is away it grows", _drawn(spot) == Generator.GROWTH.pine[-1])

	# A tree of the world itself.
	var wild := Vector2i(-1, -1)
	for y in 2048:
		for x in range(here.x - 20, here.x + 20):
			if wild.x < 0 and land.tree_kind(land.object_at(Vector2i(x, y))) != "":
				wild = Vector2i(x, y)
		if wild.x >= 0:
			break
	main.player.position = _middle(wild) + Vector2(64, 0)
	land.load_now()
	var kind: String = land.tree_kind(land.object_at(wild))
	land.remove({type = _type(wild), chunk = _chunk(wild), cell = _cell(wild)})
	land.clock += land.REGROW_TIME + 1
	land._regrow()
	land._grow_trees()
	_check("a wild %s grows back from its seed" % kind, _drawn(wild) == Generator.GROWTH[kind][0])

	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	DirAccess.remove_absolute(folder + "/a.json")
	DirAccess.remove_absolute(folder)
	print("failed: ", failed)
	quit(failed)


func _play() -> void:
	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	change_scene_to_file("res://main.tscn")
	await _frames(4)
	main = current_scene
	for animal in main.animals.get_children():
		main.animals.remove_child(animal)
		animal.remove()


func _clear() -> void:
	for y in range(-8, 9):
		for x in range(-8, 9):
			main.terrain.shown[_chunk(here + Vector2i(x, y))].get_node("Objects").erase_cell(_cell(here + Vector2i(x, y)))


func _fell() -> void:
	main.inventory.slots[0] = ["stone", 1]
	while main.breaker.target:
		main.breaker.hit()
	main.inventory.slots[0] = null


func _clear_drops() -> void:
	while main.drops.list:
		main.drops.remove(main.drops.list[0])


func _count(item: String) -> int:
	return main.drops.list.filter(func(drop): return drop.item == item).size()


func _middle(tile: Vector2i) -> Vector2:
	return (Vector2(tile) + Vector2(0.5, 0.5)) * 16


func _chunk(tile: Vector2i) -> Vector2i:
	return Vector2i((Vector2(tile) / 32).floor())


func _cell(tile: Vector2i) -> Vector2i:
	return tile - _chunk(tile) * 32


func _drawn(tile: Vector2i) -> Vector3i:
	return main.terrain._picture_of({chunk = _chunk(tile), cell = _cell(tile)})


func _type(tile: Vector2i) -> String:
	return main.terrain.shown[_chunk(tile)].get_node("Objects").type_of(_cell(tile)) if _drawn(tile).x >= 0 else ""


# At the foot of what stands on a tile.
func _aim(tile: Vector2i) -> void:
	await _frames(30)
	main.breaker.aim = main.get_canvas_transform() * (_middle(tile) + Vector2(0, 5))
	await _frames(2)


func _right_click() -> void:
	main.breaker.interact()
	await _frames(3)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(what: String, ok: bool) -> void:
	failed += int(not ok)
	print("ok   " if ok else "FAIL ", what)
