extends SceneTree
## Day, night and the light of fires.
## Run with: godot --headless --path . --script res://tests/day_test.gd

const Worlds := preload("res://menu/worlds.gd")
const Day := preload("res://world/day.gd")

var folder := "user://test_day" + str(OS.get_process_id())
var failed := 0


func _initialize() -> void:
	_check("bright in the morning, also days later", Day.color_at(0.0) == Color.WHITE and Day.color_at(Day.DAY * 3.3) == Color.WHITE)
	_check("dark at night", Day.color_at(Day.DAY * 0.8).get_luminance() < 0.5)
	var steps := range(int(Day.DAY) * 2).map(func(second): return absf(Day.color_at(second + 1.0).g - Day.color_at(second).g))
	_check("never a sudden change", steps.max() < 0.02)

	DirAccess.make_dir_recursive_absolute(folder)
	Worlds.current = folder + "/a.json"
	FileAccess.open(Worlds.current, FileAccess.WRITE).store_string('{"name":"A","seed":1,"time":%f}' % (Day.DAY * 0.8))
	change_scene_to_file("res://main.tscn")
	await _frames(4)
	var main = current_scene
	_check("a world goes on at the time it was left", main.day.darkness() > 0.99)
	var fires := []
	for item in ["campfire", "kiln", "crucible", "loom"]:
		fires.append(main.crates.place(main.player.position + Vector2(-60 + 40 * fires.size(), -40), item))
	await _ticks(3)
	_check("no light without a fire", fires[3].glow == null and not fires.slice(0, 3).any(func(fire): return fire.glow.enabled))
	fires[0].inventory.add("wood", 5)
	fires[1].inventory.add("unfired jug", 1)
	fires[2].inventory.add("malachite", 5)
	main.inventory.lighter = "flint and pyrite"  # lights from its own slot
	main.inventory.add("charcoal", 2)
	for fire in fires.slice(0, 3):
		fire.start()
	await _ticks(3)
	_check("burning ones light up the night", fires.slice(0, 3).all(func(fire): return fire.glow.enabled and fire.glow.energy > 0.8))

	# The lantern.
	var bag = main.inventory
	var lamp: PointLight2D = main.day.lantern
	bag.lighter = ""
	bag.slots[3] = ["bronze lantern", 1]
	_press_l()
	await _frames(3)
	_check("a lantern in the bag gives no light and does not show", main.player.lantern.texture == null and not lamp.enabled and not bag.lit)
	bag.wear(3, "lantern")
	_press_l()
	await _frames(3)
	_check("without a lighter it stays dark", bag.slots[3] == null and not lamp.enabled and main.inventory_screen.hint.text.contains("flint"))
	bag.lighter = "flint and pyrite"
	_press_l()
	await _frames(3)
	_check("it hangs burning on her hip, at half size", main.player.lantern.texture == main.Inventory.LIT_LANTERN and main.player.lantern.scale == Vector2(0.5, 0.5))
	_check("L lights it, and it goes with her", lamp.enabled and lamp.get_parent() == main.player)
	var copy = main.Inventory.new()
	copy.load_data(JSON.parse_string(JSON.stringify(bag.to_data())))
	_check("it is saved burning", copy.lantern == "bronze lantern" and copy.lit)
	_press_l()
	await _frames(3)
	_check("L puts it out", not lamp.enabled)
	_press_l()
	await _frames(3)
	bag.wear(3, "lantern")
	await _frames(3)
	_check("taken out it does not burn", bag.slots[3] == ["bronze lantern", 1] and not bag.lit and not lamp.enabled)
	bag.wear(3, "lantern")
	_press_l()
	await _frames(3)
	main.terrain.clock += Day.DAY * 0.3
	for fire in fires.slice(0, 3):
		fire.since = main.terrain.clock
	await _frames(2)
	await _ticks(3)
	_check("not by day", bag.lit and not lamp.enabled and main.day.color == Color.WHITE and not fires.slice(0, 3).any(func(fire): return fire.glow.enabled))

	# The bed.
	for fire in fires:
		main.crates.remove(fire)
	var foot: Vector2 = main.crates.snap(main.player.position + Vector2(0, -24), "deer fur bed")
	_check("the bed takes 2x3 tiles", main.crates.area(foot, "deer fur bed").size == Vector2(32, 48) and main.crates._tiles(foot, "deer fur bed").size() == 6)
	var bed = main.crates.place(foot, "deer fur bed")
	bed.use()
	await _frames(2)
	_check("she does not sleep by day", not paused and main.inventory_screen.hint.text.contains("at night"))
	main.terrain.clock = Day.DAY * 4.8
	main.terrain.grown_at = main.terrain.clock
	var field: Vector2i = main.terrain.inside(Vector2i((main.player.position / 16).floor()) + Vector2i(3, 0))
	main.terrain.fields[field] = main.terrain.clock + 600.0
	main.terrain.crops[field] = 0.0
	main.hunger.value = 80.0
	main.hunger.saturation = 0.0
	main.hunger.health = 20.0
	await _frames(2)
	bed.use()
	_check("at night she does", paused)
	await create_timer(4.5).timeout
	_check("until morning", not paused and main.day.color == Color.WHITE and absf(main.terrain.clock - Day.DAY * 5) < 5.0 and main.inventory_screen.hint.text == "Good morning")
	_check("rested and a bit hungry", main.hunger.health == 100.0 and main.hunger.value > 65.0 and main.hunger.value < 75.0)
	await create_timer(1.2).timeout  # it is looked at once a second
	_check("meanwhile the flax grew", main.terrain.crops[field] > Day.DAY * 0.19)
	main.terrain.clock = Day.DAY * 5.7
	main.hunger.value = 12.0
	main.hunger._sleep_through()
	_check("nobody faints from sleeping", main.hunger.value == 12.0)

	# Fainting.
	var other = main.crates.place(bed.position + Vector2(64, 0), "deer fur bed")
	main.player.position += Vector2(2000, 0)
	main.return_home()
	_check("she wakes next to the bed she slept in, not another one", _is_beside(main, bed) and not main.room.is_inside())
	main.crates.remove(other)
	var tile := Vector2i((main.player.position / 16).floor())
	while not main.terrain.can_build(8, tile):
		tile.x += 1
	main.terrain.build(8, tile)
	tile = main.terrain.inside(tile)
	main.room.enter({type = "door", chunk = tile / 32, cell = tile % 32})
	var inner = main.crates.place(main.crates.snap(main.room.floor_corner() + Vector2(24, 40), "deer fur bed"), "deer fur bed")
	_check("the bed fits in a hut", main.room.has_space(main.crates.area(inner.position, inner.item)))
	main.terrain.clock = Day.DAY * 6.8
	main.day._process(0.0)
	inner.use()
	await create_timer(4.5).timeout
	main.room.leave()
	main.player.position += Vector2(2000, 0)
	main.hunger.value = 0.0
	await create_timer(4.5).timeout
	_check("or inside, if that is where it stands", main.room.home == tile and not paused and inner.visible and _is_beside(main, inner) and main.player.collision_mask == 2)
	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	change_scene_to_file("res://main.tscn")
	await _frames(4)
	main = current_scene
	_check("it is remembered with the world", main.crates.get_child_count() == 2 and main.crates.last_bed().home == tile)
	main.crates.remove(main.crates.last_bed())
	_check("without it the one before counts", main.crates.last_bed().home == main.room.OUTSIDE)
	main.crates.remove(main.crates.last_bed())
	main.return_home()
	_check("and without any it is the last house", main.room.last == tile and main.player.position.distance_to(Vector2(tile) * 16) < 64 and not main.room.is_inside())

	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	DirAccess.remove_absolute(folder + "/a.json")
	DirAccess.remove_absolute(folder)
	print("failed: ", failed)
	quit(failed)


# Close to it, but not stuck in it.
func _is_beside(main: Node, bed: Node2D) -> bool:
	var feet := Rect2(main.player.position - Vector2(6, 6), Vector2(12, 6))
	return main.player.position.distance_to(bed.position) < 40 and not Rect2(bed.position + Vector2(-14, -34), Vector2(28, 31)).intersects(feet)


func _press_l() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_L
	event.pressed = true
	Input.parse_input_event(event)


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(what: String, ok: bool) -> void:
	failed += int(not ok)
	print("ok   " if ok else "FAIL ", what)
