# Run: godot --headless --path . --script res://tests/bench_test.gd
# Uses its own folder, so it never touches real worlds. Skips the waiting by moving the clock.
extends SceneTree

const Worlds := preload("res://menu/worlds.gd")

var folder := "user://test_bench_worlds" + str(OS.get_process_id())
var failed := 0
var main: Node2D
var here := Vector2i.ZERO


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	Worlds.current = folder + "/a.json"
	_write('{"name":"A","seed":1}')
	await _play()
	here = Vector2i((main.player.position / 16).floor())
	_clear()
	main.player.position = _middle(here)
	var bag = main.inventory

	# Crafting.
	main.crafting_screen.open(main.player.position)
	_check("the stump has the basics", _same(_rows(), main.Inventory.STUMP_RECIPES))
	main.crafting_screen.open(main.player.position, "crafting table")
	_check("the table has everything but metal", _rows().size() == main.Inventory.RECIPES.size() - main.Inventory.ANVIL_RECIPES.size())
	main.crafting_screen.open(main.player.position, "stone anvil")
	_check("the anvil has only that", main.crafting_screen.list.get_children().filter(func(row): return row.visible).map(func(row): return str(row.name)) == main.Inventory.ANVIL_RECIPES)
	main.crafting_screen.hide()

	# Building with a blueprint.
	var menu = main.build_menu
	_hold("primitive blueprint sheet", 2)
	await _aim(_middle(here + Vector2i(-2, -1)))
	_check("nothing is shown before choosing", not main.builder.visible)
	await _click(MOUSE_BUTTON_RIGHT)
	_check("a right click shows what the primitive one can build", menu.visible and menu.strip.visible and not menu.tabs.visible and menu.row.get_children().map(func(card): return str(card.name)) == main.builder.GROUPS["Workbenches"])
	await _click(MOUSE_BUTTON_RIGHT)
	_check("another one closes it", not menu.visible)
	await _click(MOUSE_BUTTON_RIGHT)
	var scroll: ScrollContainer = menu.get_node("%Scroll")
	for at in [scroll.get_global_rect().get_center(), Vector2(200, 200)]:
		var before := scroll.scroll_horizontal
		for i in 4:
			await _wheel(at, MOUSE_BUTTON_WHEEL_DOWN)
		_check("the wheel scrolls the row and keeps the slot", scroll.scroll_horizontal > before and menu.visible and main.inventory_screen.selected == 0)
		for i in 9:
			await _wheel(at, MOUSE_BUTTON_WHEEL_UP)
	menu.hide()
	await _aim(_middle(here + Vector2i(-2, -1)))
	await _click(MOUSE_BUTTON_RIGHT)
	menu.row.get_child(0).pressed.emit()
	await _frames(2)
	_check("choosing closes it and shows it at the mouse", not menu.visible and main.builder.visible and main.builder.build == "crafting table")
	await _click(MOUSE_BUTTON_LEFT)
	_check("not without wood", main.crates.get_child_count() == 0 and bag.count("primitive blueprint sheet") == 2)
	bag.add("wood", 12)
	await _click(MOUSE_BUTTON_LEFT)
	_check("takes the wood and one primitive blueprint", main.crates.get_child_count() == 1 and bag.count("primitive blueprint sheet") == 1 and bag.count("wood") == 2)
	main.crates.break_open(main.crates.get_child(0))
	main.drops.list.clear()
	_hold("blueprint", 1)
	await _aim(_middle(here + Vector2i(-2, -1)))
	await _click(MOUSE_BUTTON_RIGHT)
	_check("the blue one first asks for a group", menu.visible and menu.tabs.visible and menu.tabs.get_child_count() == 3 and not menu.strip.visible)
	for group in main.builder.GROUPS:
		menu._on_tab(group)
		_check(group + " can be chosen", menu.strip.visible and menu.row.get_children().map(func(card): return str(card.name)) == main.builder.GROUPS[group])
	menu.hide()
	_check("everything has a cost", main.builder.BLUEPRINTS.blueprint.all(func(group): return main.builder.GROUPS[group].all(func(what): return main.builder.COSTS.has(what))))
	for i in 8:
		_check("house %d fits its name" % i, main.builder.house(main.builder.GROUPS[main.builder.BLUEPRINTS.blueprint[1 + i / 4]][i % 4]) == i)

	# Placing, with the mouse.
	await _put("crafting table", Vector2i(-2, -1))
	_check("it takes the tiles it covers", range(-3, 0).all(func(x): return not main.terrain.is_free(here + Vector2i(x, -1))) and main.terrain.is_free(here + Vector2i(0, -1)))
	await _put("campfire", Vector2i(-1, 1))
	await _put("crucible", Vector2i(1, -1))
	await _put("mold", Vector2i(1, 0))
	_check("all four stand", main.crates.get_children().map(func(bench): return bench.item) == ["crafting table", "campfire", "crucible", "mold"])
	_check("not on top of each other", not main.crates.can_place(main.crates.get_child(1).position + Vector2(16, 0), "campfire"))
	await _use(0, "", 0)
	_check("the table opens crafting", main.crafting_screen.visible and main.crafting_screen.station == "crafting table")
	main.crafting_screen.hide()

	# Campfire.
	var fire = main.crates.get_child(1)
	await _use(1, "flint and pyrite", 1)
	_check("nothing to light without wood", fire.since < 0)
	await _use(1, "wood", 20)
	_check("takes 10 wood", fire.inventory.count("wood") == 10 and bag.count("wood") == 10)
	await _use(1, "wood", 5)
	_check("and no more", bag.count("wood") == 5 and fire.picture.frame == 0)
	await _use(1, "flint and pyrite", 1)
	_check("lit, the lighter stays", fire.since >= 0 and bag.count("flint and pyrite") == 1 and fire.picture.frame >= 2)
	await _wait(fire.BURN_TIME * 3)
	_check("one wood after the other", fire.inventory.count("wood") == 7 and fire.inventory.count("charcoal") == 3 and fire.since >= 0)
	await _wait(fire.BURN_TIME * 50)
	_check("then only ash with charcoal", fire.inventory.count("charcoal") == 10 and fire.since < 0 and fire.picture.frame == 1)
	await _use(1, "stone", 1)
	_check("a right click takes it", bag.count("charcoal") == 10 and fire.picture.frame == 0)

	# Cooking.
	await _use(1, "steak", 2)
	_check("steak can wait on a cold fire", fire.inventory.count("steak") == 2 and fire.cooking < 0 and fire.meal.visible)
	await _use(1, "wood", 2)
	await _use(1, "flint and pyrite", 1)
	await _wait(fire.COOK_TIME + 1)
	_check("one steak after the other", fire.inventory.count("cooked steak") == 1 and fire.inventory.count("steak") == 1)
	await _use(1, "", 0)
	_check("a right click takes only the cooked one", bag.count("cooked steak") == 1 and bag.count("steak") == 0 and fire.inventory.count("steak") == 1)
	await _wait(100)
	_check("the fire lasts long enough for both", fire.inventory.count("cooked steak") == 1 and fire.since < 0)
	await _use(1, "steak", 1)
	await _wait(100)
	_check("no cooking without fire", fire.inventory.count("steak") == 1)
	await _use(1, "", 0)
	_check("then everything can be taken", bag.count("steak") == 1 and bag.count("cooked steak") == 1 and bag.count("charcoal") == 2)
	main.hunger.value = 30.0
	_hold("cooked steak", 2)
	main.hunger.eat()
	_check("cooked steak fills a lot", main.hunger.value > 69 and bag.count("cooked steak") == 1)

	# Crucible and mold.
	var crucible = main.crates.get_child(2)
	var mold = main.crates.get_child(3)
	await _use(2, "charcoal", 5)
	_check("no fuel wasted without ore", bag.count("charcoal") == 5 and crucible.since < 0)
	await _use(2, "stone", 1)
	_check("no stones in it", bag.count("stone") == 1)
	await _use(2, "malachite", 3)
	await _use(2, "malachite", 3)
	_check("one ore at a time", bag.count("malachite") == 3 and crucible.inventory.count("malachite") == 1)
	await _use(2, "charcoal", 5)
	_check("one charcoal melts it", bag.count("charcoal") == 4 and crucible.since >= 0)
	await _wait(crucible.MELT_TIME - 1)
	_check("not yet", crucible.since >= 0 and mold.since < 0)
	await _wait(1.5)
	await _wait(1)
	_check("pours into the mold", mold.inventory.count("copper ingot") == 1 and crucible.inventory.count("malachite") == 0 and crucible.picture.frame > 0)
	await _use(3, "", 0)
	_check("still hot", mold.inventory.count("copper ingot") == 1)
	await _wait(30)
	_check("cooled", mold.picture.frame == mold.COOLED)
	await _use(3, "", 0)
	_check("a right click takes the ingot", bag.count("copper ingot") == 1 and mold.since < 0 and mold.inventory.count("copper ingot") == 0)
	await _use(2, "copper ingot", 1)
	await _use(2, "charcoal", 1)
	_check("a lone ingot is not melted", crucible.since < 0 and bag.count("charcoal") == 1)
	await _use(2, "cassiterite", 1)
	await _use(2, "charcoal", 1)

	# Saved in the middle of it.
	await _wait(5)
	await _play()
	_clear()
	crucible = main.crates.get_child(2)
	mold = main.crates.get_child(3)
	_check("saved while melting", crucible.item == "crucible" and crucible.since >= 0 and crucible.inventory.count("copper ingot") == 1)
	mold.position.x += 16
	await _wait(100)
	_check("waits for a mold right under it", crucible.since >= 0 and mold.since < 0)
	mold.position.x -= 16
	await _wait(0)
	await _wait(30)
	await _use(3, "", 0)
	_check("copper and tin make bronze", main.inventory.count("bronze ingot") == 1)

	# Breaking gives back everything.
	main.inventory.slots.fill(null)
	crucible.inventory.add("malachite")
	main.breaker.target = {type = "crucible", crate = crucible}
	main.breaker.target.crate.damage = 9
	main.breaker.hit()
	var ground: Array = main.drops.list.map(func(drop): return drop.item)
	_check("breaking gives back the bench and what is in it", main.crates.get_child_count() == 3 and "crucible" in ground and "malachite" in ground and main.terrain.is_free(here + Vector2i(1, -1)))

	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	_write('{"name":"A","seed":1,"crates":[[8,16,-1,5,"mold",7],[8,16,-1,{},"stone",-1],[8,16,-1,{},7,-1],[8,16,-1,{},"mold","x"],[80,16,-1,{},"crucible",99999],[160,16,-1,{"level":1,"slots":[["wood",3]]},"campfire",0],[240,16,-1,{}]]}')
	change_scene_to_file("res://main.tscn")
	await _frames(6)
	main = current_scene
	await _wait(30)
	_check("damaged ones are left out, the others work", current_scene.crates.get_child_count() == 4 and current_scene.crates.get_child(1).since < 0)

	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	DirAccess.remove_absolute(Worlds.current)
	DirAccess.remove_absolute(folder)
	print("failed: ", failed)
	quit(failed)


func _rows() -> Array:
	var rows := []
	for group in main.Inventory.RECIPE_GROUPS:
		main.crafting_screen._on_tab(group)
		rows += main.crafting_screen.list.get_children().filter(func(row): return row.visible).map(func(row): return str(row.name))
	return rows


func _same(some: Array, others: Array) -> bool:
	return some.size() == others.size() and some.all(func(entry): return entry in others)


func _hold(item: String, amount: int) -> void:
	main.inventory.slots.fill(null)
	if amount:
		main.inventory.add(item, amount)
	main.inventory_screen._select(0)


func _put(item: String, offset: Vector2i) -> void:
	_hold(item, 1)
	await _aim(_middle(here + offset))
	await _click(MOUSE_BUTTON_LEFT)


func _use(index: int, item: String, amount: int) -> void:
	_hold(item, amount)
	await _aim(main.crates.get_child(index).rect().get_center())
	await _click(MOUSE_BUTTON_RIGHT)


func _wait(seconds: float) -> void:
	main.terrain.clock += seconds
	for i in 2:
		await physics_frame


func _clear() -> void:
	for y in range(-8, 9):
		for x in range(-14, 15):
			var spot := here + Vector2i(x, y)
			var chunk := Vector2i((Vector2(spot) / 32).floor())
			main.terrain.shown[chunk].get_node("Objects").erase_cell(spot - chunk * 32)


func _middle(tile: Vector2i) -> Vector2:
	return Vector2(tile) * 16 + Vector2(8, 8)


func _write(text: String) -> void:
	FileAccess.open(Worlds.current, FileAccess.WRITE).store_string(text)


func _click(button: MouseButton) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.position = root.get_final_transform() * main.breaker.aim
		Input.parse_input_event(event)
		await create_timer(0.05).timeout
	await _frames(2)


func _wheel(at: Vector2, button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	event.position = root.get_final_transform() * at
	Input.parse_input_event(event)
	await _frames(2)


func _aim(point: Vector2) -> void:
	await _frames(4)
	main.breaker.aim = main.get_canvas_transform() * point
	await _frames(2)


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
