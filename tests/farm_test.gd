# Run: godot --headless --path . --script res://tests/farm_test.gd
# Uses its own folder, so it never touches real worlds. Skips the waiting by moving the clock.
extends SceneTree

const Worlds := preload("res://menu/worlds.gd")

var folder := "user://test_farm_worlds" + str(OS.get_process_id())
var failed := 0
var main: Node2D
var here := Vector2i.ZERO


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	Worlds.current = folder + "/a.json"
	FileAccess.open(Worlds.current, FileAccess.WRITE).store_string('{"name":"A","seed":1}')
	await _play()
	here = Vector2i((main.player.position / 16).floor())
	_clear()
	var land = main.terrain
	var plot := here + Vector2i(1, 1)

	main.inventory.slots[0] = ["copper hoe", 1]
	for x in 2:
		await _aim(plot + Vector2i(x, 0))
		_check("the hoe marks the ground", main.breaker.target.get("hoed", false))
		main.breaker.hit()
	_check("one hit makes farmland, without clay or a hole", land.fields == {plot: 0.0, plot + Vector2i(1, 0): 0.0} and land.dug.is_empty() and main.drops.list.is_empty())
	_check("it is drawn dry", _drawn(plot) == Vector2i(0, 0))
	await _aim(plot)
	_check("not twice", main.breaker.target.is_empty())
	_check("it sounds like soil", land.step_sound_at(_middle(plot)) == "soil")
	land.dug[here + Vector2i(-1, 1)] = land.clock + 9999
	await _aim(here + Vector2i(-1, 1))
	_check("not in a hole", main.breaker.target.is_empty())

	main.inventory.slots[0] = ["copper watering can", 1]
	await _aim(plot)
	main.breaker.interact()
	_check("an empty can waters nothing", land.fields[plot] == 0.0 and main.inventory.slots[0] == ["copper watering can", 1])
	main.inventory.slots[0] = ["full watering can", 1]
	await _aim(here + Vector2i(-1, 0))
	main.breaker.interact()
	_check("only farmland is watered", main.inventory.slots[0] == ["full watering can", 1])
	await _aim(plot)
	main.breaker.interact()
	_check("a full one wets it and what is next to it, and is empty", _drawn(plot) == Vector2i(1, 0) and _drawn(plot + Vector2i(1, 0)) == Vector2i(1, 0) and main.inventory.slots[0] == ["copper watering can", 1])

	await _play()
	land = main.terrain
	_check("kept after leaving the world", land.fields.size() == 2 and _drawn(plot) == Vector2i(1, 0))
	_clear()
	land.clock += land.WET_TIME + 1
	await create_timer(1.2).timeout
	_check("it dries", land.fields[plot] == 0.0 and _drawn(plot) == Vector2i(0, 0))
	await _grow_flax(plot)
	land = main.terrain
	main.inventory.slots.fill(null)
	main.inventory.slots[0] = ["stone shovel", 1]
	await _aim(plot)
	for i in 3:
		main.breaker.hit()
	_check("a shovel digs it up", not land.fields.has(plot) and land.dug.has(plot) and _drawn(plot) == Vector2i(-1, -1))
	land.build(0, plot + Vector2i(1, 0))
	_check("a house covers it", land.fields.is_empty())

	var water := Vector2i(100, 100)
	while land.generator.get_tile(water.x, water.y).x != 2:
		water.x += 1
	main.player.position = _middle(water)
	land.load_now()
	main.inventory.slots[0] = ["copper watering can", 1]
	await _aim(water)
	main.breaker.interact()
	_check("the can fills at water", main.inventory.slots[0] == ["full watering can", 1])
	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	DirAccess.remove_absolute(Worlds.current)
	DirAccess.remove_absolute(folder)
	print("failed: ", failed)
	quit(failed)


func _grow_flax(plot: Vector2i) -> void:
	var land = main.terrain
	main.inventory.slots.fill(null)
	main.inventory.slots[0] = ["flax seeds", 3]
	await _aim(here + Vector2i(-1, 0))
	main.breaker.interact()
	_check("seeds only go into farmland", land.crops.is_empty() and main.inventory.count("flax seeds") == 3)
	for i in 2:
		await _aim(plot)
		main.breaker.interact()
	_check("one seed for each tile", land.crops == {plot: 0.0} and main.inventory.count("flax seeds") == 2 and _plant(plot) == Vector3i(27, 0, 0))
	land.clock += 1000
	await create_timer(1.2).timeout
	_check("nothing grows while it is dry", land.crops[plot] == 0.0)
	main.inventory.slots[1] = ["full watering can", 1]
	await _aim(plot, 1)
	main.breaker.interact()
	_check("a plant can be watered", land.fields[plot] > land.clock and main.inventory.slots[1][0] == "copper watering can")
	land.clock += land.STAGE_TIME * 2 + 5
	await create_timer(1.2).timeout
	_check("it grows", _plant(plot) == Vector3i(27, 2, 0))
	land.hidden_away = true
	land.clock += land.STAGE_TIME
	await create_timer(1.2).timeout
	_check("also while she is in a house", _plant(plot) == Vector3i(27, 3, 0))
	land.hidden_away = false
	var grown: float = land.crops[plot]
	await _play()
	land = main.terrain
	await create_timer(1.2).timeout
	_check("kept after leaving the world, without a jump", _plant(plot) == Vector3i(27, 3, 0) and absf(land.crops[plot] - grown) < 5)
	_clear()
	land.plant(plot + Vector2i(1, 0))
	land._draw_crop(plot)
	land.clock += 5000
	await create_timer(1.2).timeout
	_check("ripe flax is the wild one, the other one stopped when it got dry", _plant(plot).x == 8 and _plant(plot + Vector2i(1, 0)).x == 27 and land.fields[plot] == 0.0)
	main.drops.list.clear()
	main.breaker.target = {type = "flax", chunk = plot / 32, cell = plot % 32}
	main.breaker.hit()
	main.breaker.hit()
	var got: Array = main.drops.list.map(func(drop): return drop.item)
	_check("it gives flax and seeds, and the farmland stays", got.count("flax") in [2, 3] and got.count("flax seeds") in [1, 2] and land.fields.has(plot) and not land.crops.has(plot) and not land.picked.has(plot) and _plant(plot).x == -1)
	main.drops.list.clear()
	main.breaker.target = {type = "flax crop", chunk = (plot + Vector2i(1, 0)) / 32, cell = (plot + Vector2i(1, 0)) % 32}
	main.breaker.hit()
	_check("too early it only gives the seed back", main.drops.list.map(func(drop): return drop.item) == ["flax seeds"] and land.crops.is_empty())


func _plant(tile: Vector2i) -> Vector3i:
	var objects = main.terrain.shown[tile / 32].get_node("Objects")
	var atlas: Vector2i = objects.get_cell_atlas_coords(tile % 32)
	return Vector3i(objects.get_cell_source_id(tile % 32), atlas.x, atlas.y)


func _clear() -> void:
	for animal in main.animals.get_children():
		main.animals.remove_child(animal)
		animal.remove()
	for chunk in main.animals.herds:
		main.animals.herds[chunk] = []
	for y in range(-6, 7):
		for x in range(-8, 9):
			var spot := here + Vector2i(x, y)
			main.terrain.shown[spot / 32].get_node("Objects").erase_cell(spot % 32)


# Dry is 0, wet is 1, as the one drawn on top where the upper left corner of the tile is, see SHAPES in ground.gd.
func _drawn(tile: Vector2i) -> Vector2i:
	var found := Vector2i(-1, -1)
	for layer in main.terrain.shown[tile / 32].get_node("Ground").get_children().slice(0, 9):
		var atlas: Vector2i = layer.get_cell_atlas_coords(tile % 32)
		if layer.get_cell_source_id(tile % 32) == 6 and main.terrain.Ground.SHAPES.find(atlas % 4) & 8:
			found = Vector2i(atlas.x / 4, 0)
	return found


func _aim(tile: Vector2i, slot := 0) -> void:
	main.inventory_screen._select(slot)
	await _frames(20)
	main.breaker.aim = main.get_canvas_transform() * _middle(tile)
	await _frames(3)


func _middle(tile: Vector2i) -> Vector2:
	return Vector2(tile) * 16 + Vector2(8, 8)


func _play() -> void:
	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	change_scene_to_file("res://main.tscn")
	await _frames(4)
	main = current_scene


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(what: String, ok: bool) -> void:
	failed += int(not ok)
	print("ok   " if ok else "FAIL ", what)
