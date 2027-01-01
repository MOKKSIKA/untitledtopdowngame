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
	_check("the table has everything but metal, cloth, clothes, flour, pottery and dough", _rows().size() == main.Inventory.RECIPES.size() - main.Inventory.ANVIL_RECIPES.size() - main.Inventory.LOOM_ONLY.size() - main.Inventory.ONLY_AT.values().reduce(func(all, some): return all + some).size() and "cloth" not in _rows() and "flour" not in _rows())
	main.crafting_screen.open(main.player.position, "loom")
	_check("the loom has what is made of flax and wool", _same(_rows(), main.Inventory.LOOM_RECIPES))
	main.crafting_screen.open(main.player.position, "mill")
	_check("the mill only has flour", _rows() == ["flour"])
	main.crafting_screen.open(main.player.position, "stone anvil")
	await _frames(3)
	var panel: Control = main.crafting_screen.get_node("Screen/Panel")
	var rows: ScrollContainer = main.crafting_screen.get_node("%Scroll")
	_check("its long list fits on the screen", Rect2(Vector2.ZERO, panel.get_viewport_rect().size).encloses(panel.get_global_rect()))
	for i in 30:
		await _wheel(rows.get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_DOWN)
	_check("and the wheel scrolls to its end, keeping the slot", rows.get_global_rect().grow(1).encloses(main.crafting_screen.list.get_node("bronze lantern").get_global_rect()) and main.inventory_screen.selected == 0)
	_check("the anvil has only that", main.crafting_screen.list.get_children().filter(func(row): return row.visible).map(func(row): return str(row.name)) == main.Inventory.ANVIL_RECIPES)
	main.crafting_screen.hide()

	# The mill.
	var crafting = main.crafting_screen
	var mill = main.crates.place(main.crates.snap(_middle(here + Vector2i(0, -2)), "mill"), "mill")
	bag.add("rye", 3)
	mill.use()
	crafting.list.get_node("flour/Make").pressed.emit()
	await _wait(2)
	await _frames(1)
	_check("the mill makes flour out of two rye", bag.count("flour") == 1 and bag.count("rye") == 1)
	main.crates.break_open(mill)
	_check("breaking the mill gives it back", main.drops.list.any(func(drop): return drop.item == "mill"))
	for drop in main.drops.list.duplicate():
		main.drops.remove(drop)
	bag.slots.fill(null)
	crafting.hide()

	await _test_pottery()
	bag = main.inventory
	crafting = main.crafting_screen

	# Crafting takes time.
	var bench = main.crates.place(main.crates.snap(_middle(here + Vector2i(0, -2)), "loom"), "loom")
	bench.use()
	bag.add("flax", 3)
	_check("rope only needs flax at the loom", not crafting.list.get_node("rope/Make").disabled)
	bag.slots.fill(null)
	bag.add("wool", 5)
	var make: Button = crafting.list.get_node("cloth/Make")
	make.pressed.emit()
	make.pressed.emit()
	_check("two are ordered and paid, and there is no wool for a third", make.text == "Craft (2)" and make.disabled and bag.count("wool") == 1)
	_check("only one kind at a time", crafting.list.get_node("rope/Make").disabled)
	await _wait(1)
	await _frames(1)
	_check("the bar shows how far it is", crafting._bar("cloth").value > 0.4 and crafting._bar("cloth").value < 0.7 and crafting._bar("cloth").modulate.a == 1.0)
	await _wait(1)
	await _frames(1)
	_check("the first one is done", bag.count("cloth") == 1 and crafting.jobs[bench][1] == 1)
	main.player.position.x += 150
	await _wait(1)
	await _frames(2)
	_check("it goes on when she leaves", not crafting.visible and crafting.jobs.has(bench) and main.drops.list.is_empty())
	await _wait(1)
	await _frames(2)
	_check("and then lies next to the loom", bag.count("cloth") == 1 and crafting.jobs.is_empty() and main.drops.list.size() == 1 and main.drops.list[0].item == "cloth" and main.drops.list[0].place.distance_to(bench.position) < 20)
	main.drops.remove(main.drops.list[0])
	main.player.position.x -= 150
	bench.use()
	bag.slots = [["wool", 3]] + range(7).map(func(_i): return ["stone", 20])
	make.pressed.emit()
	await _wait(2)
	await _frames(1)
	_check("without room it lies there too", bag.count("wool") == 1 and bag.count("cloth") == 0 and main.drops.list.size() == 1)
	main.drops.remove(main.drops.list[0])
	bag.slots.fill(null)
	bag.add("flax", 9)
	for i in 3:
		crafting.list.get_node("rope/Make").pressed.emit()
	crafting.hide()

	# A stump works too, also after leaving the world.
	var stump_tile := here + Vector2i(3, 0)
	main.terrain.stumps[stump_tile] = main.terrain.CRAFTING
	main.terrain.picked[stump_tile] = INF
	bag.add("flax", 3)
	crafting.open(_middle(stump_tile), "stump", stump_tile)
	_check("rope needs a stone at the stump", crafting.list.get_node("rope/Make").disabled)
	bag.add("stone", 1)
	_check("one is enough", not crafting.list.get_node("rope/Make").disabled)
	crafting.list.get_node("rope/Make").pressed.emit()
	_check("two benches work at once, and she keeps the stone", crafting.jobs.size() == 2 and bag.count("flax") == 0 and bag.count("stone") == 1)
	crafting.hide()
	await _wait(0.5)
	await _play()
	bag = main.inventory
	crafting = main.crafting_screen
	bench = main.crates.get_child(0)
	_check("the loom goes on after leaving the world", crafting.jobs.get(bench, []).slice(0, 2) == ["rope", 3])
	var seed_ok: bool = main.terrain.Objects.STUMPS.has(main.terrain.object_at(stump_tile).x)  # only a tree leaves a stump there
	_check("a stump that is none does not", crafting.jobs.has(stump_tile) == seed_ok)
	crafting.jobs.erase(stump_tile)
	main.crates.break_open(bench)
	_check("breaking it gives back what was paid", crafting.jobs.is_empty() and main.drops.list.any(func(drop): return drop.item == "flax" and drop.amount == 9))
	for drop in main.drops.list.duplicate():
		main.drops.remove(drop)
	_clear()
	main.player.position = _middle(here)

	# Building with a blueprint.
	var menu = main.build_menu
	_hold("primitive blueprint sheet", 2)
	await _aim(_middle(here + Vector2i(-2, -1)))
	_check("nothing is shown before choosing", not main.builder.visible)
	await _click(MOUSE_BUTTON_RIGHT)
	_check("a right click shows what the primitive one can build", menu.visible and menu.strip.visible and menu.tabs.get_child_count() == 3 and menu.row.get_children().map(func(card): return str(card.name)) == main.builder.GROUPS["Workbenches"])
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
	_check("without wood it takes one primitive blueprint for a plan", main.crates.get_child_count() == 0 and main.plans.get_child_count() == 1 and bag.count("primitive blueprint sheet") == 1)
	bag.add("wood", 12)
	await _click(MOUSE_BUTTON_LEFT)
	_check("with wood it is built over the plan, which gives its blueprint back", main.crates.get_child_count() == 1 and main.plans.get_child_count() == 0 and bag.count("primitive blueprint sheet") == 1 and bag.count("wood") == 2)
	main.crates.break_open(main.crates.get_child(0))
	main.drops.list.clear()
	_hold("blueprint", 1)
	await _aim(_middle(here + Vector2i(-2, -1)))
	await _click(MOUSE_BUTTON_RIGHT)
	_check("the blue one first asks for a group", menu.visible and menu.tabs.get_child_count() == 6 and not menu.strip.visible)
	for group in main.builder.GROUPS:
		menu._on_tab(group)
		_check(group + " can be chosen", menu.strip.visible and menu.row.get_children().map(func(card): return str(card.name)) == main.builder.GROUPS[group])
	menu.hide()
	_check("everything has a cost", main.builder.BLUEPRINTS.blueprint.all(func(group): return main.builder.GROUPS[group].all(func(what): return main.builder.COSTS.has(what))))
	for i in 8:
		_check("house %d fits its name" % i, main.builder.house(main.builder.GROUPS[main.builder.BLUEPRINTS.blueprint[1 + i / 4]][i % 4]) == i)

	for what in main.crates.Crate.KINDS:
		var foot: Vector2 = main.crates.snap(_middle(here), what)
		var tiles: Array = main.crates._tiles(foot, what)
		_check(what + " marks the tiles it needs", main.crates.area(foot, what) == Rect2(tiles[0] * 16, main.crates.Crate.KINDS[what].tiles * 16) and here in tiles)

	# Not on top of an animal.
	for animal in main.animals.get_children():
		main.animals.remove_child(animal)
		animal.remove()
	for part in main.animals.herds:
		main.animals.herds[part] = []
	_check("3 tiles wide became 2x2, and the mold 2x1", ["crafting table", "kiln", "jug", "boulder 1"].all(func(what): return main.crates._tiles(Vector2(32, 32), what).size() == 4) and main.crates._tiles(Vector2(32, 32), "mold") == [Vector2i(1, 1), Vector2i(2, 1)])
	var free: Vector2 = main.crates.snap(main.player.position + Vector2(0, -48), "mold")
	_check("room for a mold", main.crates.can_place(free, "mold"))
	var pig = main.animals._add("pig", Vector2i(((free - Vector2(0, 8)) / 16).floor()), main.animals.herds.keys()[0], Vector3i(1, 2, 3))
	_check("not where an animal stands", not main.crates.can_place(free, "mold"))
	main.animals.remove_child(pig)
	pig.remove()
	main.animals.herds[main.animals.herds.keys()[0]] = []

	# Close together: above, below and on both sides of another one, with the mouse.
	for y in range(-6, 5):
		for x in range(-5, 6):
			var spot := here + Vector2i(x, y)
			var part := Vector2i((Vector2(spot) / 32).floor())
			main.terrain.shown[part].get_node("Objects").erase_cell(spot - part * 32)
	for offset in [Vector2i(0, -3), Vector2i(0, -5), Vector2i(0, -1), Vector2i(2, -3), Vector2i(-2, -3)]:
		await _put("crucible", offset)
	_check("crucibles fit above, below and next to each other", main.crates.get_child_count() == 5)
	main.crates.break_open(main.crates.get_child(3))
	_check("breaking one keeps the tiles of its neighbour", not main.terrain.is_free(here + Vector2i(1, -3)) and main.terrain.is_free(here + Vector2i(2, -3)))
	while main.crates.get_child_count():
		main.crates.break_open(main.crates.get_child(0))
	main.drops.list.clear()
	await _put("crucible", Vector2i(0, -9))
	_check("too far away says so", main.crates.get_child_count() == 0 and main.inventory_screen.hint.text == "Too far away")

	# Placing, with the mouse.
	await _put("crafting table", Vector2i(-2, -1))
	_check("it takes the tiles it covers", [Vector2i(-2, -1), Vector2i(-1, -1), Vector2i(-2, -2), Vector2i(-1, -2)].all(func(spot): return not main.terrain.is_free(here + spot)) and [Vector2i(-3, -1), Vector2i(0, -1), Vector2i(-1, -3)].all(func(spot): return main.terrain.is_free(here + spot)))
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
	_check("cooked steak fills a lot", main.hunger.value > 54 and bag.count("cooked steak") == 1)

	# Crucible and mold.
	var crucible = main.crates.get_child(2)
	var mold = main.crates.get_child(3)
	await _use(2, "charcoal", 5)
	_check("no fuel wasted without ore", bag.count("charcoal") == 5 and crucible.since < 0)
	await _use(2, "stone", 1)
	_check("no stones in it", bag.count("stone") == 1)
	await _use(2, "malachite", 3)
	crucible.take(crucible.slot_of(0), 3)
	_check("ore can be taken out again before it melts", bag.count("malachite") == 3 and crucible.slot_of(0) < 0)
	await _use(2, "malachite", 7)
	_check("five ores at a time", bag.count("malachite") == 2 and crucible.inventory.count("malachite") == 5)
	_check("not ingots of the same metal on top", crucible.room_for("copper ingot") == 0 and crucible.room_for("cassiterite") == 5)
	await _use(2, "charcoal", 5)
	_check("one charcoal melts them all", bag.count("charcoal") == 4 and crucible.since >= 0)
	await _wait(crucible.MELT_TIME - 1)
	_check("not yet", crucible.since >= 0 and mold.since < 0)
	await _wait(1.5)
	await _wait(1)
	_check("pours into the mold", mold.inventory.count("copper ingot") == 5 and crucible.inventory.count("malachite") == 0 and crucible.picture.frame > 0)
	await _use(3, "", 0)
	_check("still hot", mold.inventory.count("copper ingot") == 5)
	await _wait(30)
	_check("cooled", mold.picture.frame == mold.COOLED)
	mold.take(mold.slot_of(0), 2)
	_check("with some left the mold is not empty", mold.inventory.count("copper ingot") == 3 and main.crates.mold_under(crucible) == null)
	await _use(3, "", 0)
	_check("a right click takes the ingots", bag.count("copper ingot") == 3 and mold.since < 0 and mold.inventory.count("copper ingot") == 0)
	await _use(2, "copper ingot", 3)
	await _use(2, "charcoal", 1)
	_check("a lone ingot is not melted", crucible.since < 0 and bag.count("charcoal") == 1)
	await _use(2, "cassiterite", 2)
	await _use(2, "charcoal", 1)

	# Saved in the middle of it.
	await _wait(5)
	await _play()
	_clear()
	crucible = main.crates.get_child(2)
	mold = main.crates.get_child(3)
	_check("saved while melting", crucible.item == "crucible" and crucible.since >= 0 and crucible.inventory.count("copper ingot") == 3)
	mold.position.x += 16
	await _wait(100)
	_check("waits for a mold right under it", crucible.since >= 0 and mold.since < 0)
	mold.position.x -= 16
	await _wait(0)
	await _wait(30)
	await _use(3, "", 0)
	_check("copper and tin make bronze, the copper too much stays", main.inventory.count("bronze ingot") == 2 and crucible.inventory.count("copper ingot") == 1 and crucible.inventory.count("cassiterite") == 0)
	crucible.take(crucible.slot_of(0), 1)

	# The screen.
	var screen = main.inventory_screen
	var page = screen.bench_page
	var fire_again = main.crates.get_child(1)
	fire_again.inventory.slots.fill(null)
	main.inventory.slots = [["wood", 4], ["stone", 1], ["flint and pyrite", 1], null, null, null, null, null]
	await _aim(fire_again.rect().get_center())
	await _click(MOUSE_BUTTON_RIGHT)
	_check("a campfire opens its screen", page.is_visible_in_tree() and not screen.get_node("%Crate").visible and page.slots.get_child_count() == 4 and page.bars.get_child_count() == 2 and page.start.disabled)
	_check("only what fits can be dragged in", page._can_drop(Vector2.ZERO, [main.inventory, 0]) and not page._can_drop(Vector2.ZERO, [main.inventory, 1]))
	page._drop(Vector2.ZERO, [main.inventory, 0])
	await _frames(2)
	_check("dragged in, and it can be lit", fire_again.inventory.count("wood") == 4 and not page.start.disabled)
	screen._drop_on(Vector2.ZERO, page._drag(Vector2.ZERO, 0), screen.hotbar, 1)
	_check("dragged out, and the stone does not go in", main.inventory.count("wood") == 4 and main.inventory.count("stone") == 1 and fire_again.slot_of(0) < 0)
	fire_again.put(main.inventory.slots.find_custom(func(slot): return slot and slot[0] == "wood"), 4)
	await _frames(2)
	page.start.pressed.emit()
	await _wait(fire_again.BURN_TIME / 2)
	await _frames(2)
	_check("its bar fills", absf(page.bars.get_node("Burning/Bar").value - 0.5) < 0.1 and page.start.disabled)
	_check("burning wood stays", page._drag(Vector2.ZERO, 0) == null)
	screen.close()
	var loom = main.crates.place(main.crates.snap(_middle(here + Vector2i(0, -2)), "loom"), "loom")
	main.inventory.slots.fill(null)
	main.inventory.add("wool", 2)
	loom.use()
	main.crafting_screen.list.get_node("cloth/Make").pressed.emit()
	var frames := {}
	for i in 6:
		await _wait(0.1)
		frames[loom.picture.frame] = true
	_check("the wheel of the loom turns while she works", frames.size() == 2)
	main.crafting_screen.hide()
	await _wait(2)
	await _frames(2)
	_check("and then stands still", loom.picture.frame == 0)
	main.crates.remove(loom)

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


# From clay to bread.
func _test_pottery() -> void:
	var bag = main.inventory
	var crafting = main.crafting_screen
	var table = main.crates.place(main.crates.snap(_middle(here + Vector2i(0, -2)), "pottery table"), "pottery table")
	bag.add("clay", 6)
	table.use()
	_check("the pottery table has jugs and bricks", _rows() == ["unfired jug", "unfired brick"])
	crafting.list.get_node("unfired jug/Make").pressed.emit()
	await _wait(3)
	await _frames(1)
	_check("clay makes a jug", bag.count("unfired jug") == 1 and bag.count("clay") == 0)
	bag.add("clay", 1)
	crafting.list.get_node("unfired brick/Make").pressed.emit()
	await _wait(3)
	await _frames(1)
	_check("and a brick", bag.count("unfired brick") == 1 and bag.count("clay") == 0)
	crafting.hide()
	main.crates.remove(table)

	var wet = main.crates.place(main.crates.snap(_middle(here + Vector2i(0, -2)), "unfired jug"), "unfired jug")
	_hold("water bucket", 1)
	wet.use()
	_check("an unfired jug holds no water", bag.count("water bucket") == 1 and not crafting.visible and main.inventory_screen.hint.text == wet.hint())
	main.crates.remove(wet)

	await _put("crucible", Vector2i(0, -2))
	var crucible = main.crates.get_child(0)
	await _use(0, "unfired brick", 7)
	_check("five bricks fit into the crucible, and no ore with them", crucible.inventory.count("unfired brick") == 5 and bag.count("unfired brick") == 2 and crucible.room_for("malachite") == 0)
	await _use(0, "charcoal", 2)
	_check("one charcoal for all of them", bag.count("charcoal") == 1 and crucible.since >= 0)
	await _use(0, "", 0)
	_check("they stay in while they are fired", crucible.inventory.count("unfired brick") == 5)
	await _wait(crucible.MELT_TIME)
	_check("bricks are done without a mold", crucible.inventory.count("brick") == 5 and crucible.inventory.count("unfired brick") == 0 and crucible.since < 0)
	_check("ore has to wait until they are out", crucible.room_for("malachite") == 0)
	await _use(0, "", 0)
	_check("bricks can be taken", bag.count("brick") == 5 and crucible.room_for("malachite") == 5)
	await _use(0, "malachite", 1)
	_check("no bricks with ore", crucible.room_for("unfired brick") == 0)
	main.crates.remove(crucible)

	await _put("kiln", Vector2i(0, -2))
	var kiln = main.crates.get_child(0)
	await _use(0, "charcoal", 1)
	_check("an empty kiln takes no charcoal", kiln.since < 0 and bag.count("charcoal") == 1)
	await _use(0, "unfired jug", 7)
	_check("five jugs fit in", kiln.inventory.count("unfired jug") == 5 and bag.count("unfired jug") == 2 and kiln.picture.frame == 0)
	await _use(0, "charcoal", 2)
	_check("one charcoal fires them, behind a closed door", bag.count("charcoal") == 1 and kiln.since >= 0 and kiln.picture.frame == 1)
	await _use(0, "", 0)
	_check("nothing comes out before that", bag.count("unfired jug") == 0 and kiln.inventory.count("unfired jug") == 5)
	await _wait(kiln.FIRE_TIME - 1)
	_check("not fired yet", kiln.inventory.count("jug") == 0)
	await _wait(1)
	_check("fired", kiln.inventory.count("jug") == 5 and kiln.inventory.count("unfired jug") == 0 and kiln.since < 0 and kiln.picture.frame == 0)
	await _use(0, "", 0)
	_check("and can be taken", bag.count("jug") == 5)
	main.crates.remove(kiln)

	await _put("jug", Vector2i(0, -2))
	var jug = main.crates.get_child(0)
	for held in ["flour", "copper bucket", "copper watering can"]:
		await _use(0, held, 1)
		_check("an empty jug has no water for " + held, bag.count(held) == 1 and jug.water == 0 and jug.picture.frame == 0)
	for amount in [3, 6, 9, 10]:  # the last bucket does not fit in whole
		await _use(0, "water bucket", 1)
		await _frames(1)
		_check("%d water after another bucket" % amount, jug.water == amount and bag.count("copper bucket") == 1 and bag.count("water bucket") == 0)
		_check("the picture of %d water" % amount, jug.picture.frame == (1 if amount == 3 else 2))
	await _use(0, "water bucket", 1)
	_check("a full jug takes no more", jug.water == 10 and bag.count("water bucket") == 1)
	_check("its water is shown at the top", main.inventory_screen.contents.visible and main.inventory_screen.contents.get_node("Lines/Title").text == "Jug:  Water 10/10")
	await _use(0, "copper bucket", 1)
	_check("a bucket takes 3 out", jug.water == 7 and bag.slots[0] == ["water bucket", 1])
	await _use(0, "copper watering can", 1)
	_check("a watering can takes 1", jug.water == 6 and bag.slots[0] == ["full watering can", 1])
	await _use(0, "flour", 2)
	_check("so does dough, and it opens no screen", jug.water == 5 and bag.count("flour") == 1 and bag.count("dough") == 1 and not crafting.visible)
	_hold("flour", 2)
	for i in range(1, bag.slots.size()):
		bag.slots[i] = ["stone", 1]
	jug.use()
	_check("no dough without room for it", jug.water == 5 and bag.count("flour") == 2 and bag.count("dough") == 0)
	await _use(0, "copper bucket", 1)
	await _use(0, "copper bucket", 1)
	_check("2 are not enough for a bucket", jug.water == 2 and bag.slots[0] == ["copper bucket", 1])
	jug.water = 7
	main.crates.break_open(jug)
	_check("broken it stays half full", main.drops.list.map(func(drop): return [drop.item, drop.amount]) == [["half-full jug", 1]])
	main.drops.list.duplicate().map(main.drops.remove)
	await _put("half-full jug", Vector2i(0, -2))
	jug = main.crates.get_child(0)
	_check("put down it still has water", jug.item == "jug" and jug.water == 5 and jug.picture.frame == 1)
	await _play()
	_clear()
	bag = main.inventory
	_check("the water is saved", main.crates.get_child(0).water == 5)
	main.crates.remove(main.crates.get_child(0))
	bag.slots.fill(null)
	bag.add("jug", 2)
	bag.add("full jug", 2)
	_check("only empty jugs stack", bag.slots.filter(func(slot): return slot != null).size() == 3)

	await _put("campfire", Vector2i(0, -2))
	var fire = main.crates.get_child(0)
	await _use(0, "dough", 2)
	await _use(0, "steak", 1)
	_check("only one kind of food at a time", fire.inventory.count("dough") == 2 and bag.count("steak") == 1 and fire.inventory.count("steak") == 0)
	await _use(0, "wood", 2)
	await _use(0, "flint and pyrite", 1)
	await _wait(fire.COOK_TIME * 2 + 1)
	_check("dough becomes bread", fire.inventory.count("rye bread") == 2 and fire.inventory.count("dough") == 0 and fire.meal.visible)
	await _use(0, "", 0)
	_check("bread can be taken", bag.count("rye bread") == 2)
	await _use(0, "clay", 2)
	_check("clay does not go on the campfire", bag.count("clay") == 2)
	_hold("rye bread", 1)
	main.hunger.value = 30.0
	main.hunger.eat()
	_check("bread fills more than steak", main.hunger.value > 69)
	_hold("dough", 1)
	main.hunger.eat()
	_check("dough is not eaten", bag.count("dough") == 1)
	main.crates.remove(fire)
	main.drops.list.duplicate().map(main.drops.remove)
	bag.slots.fill(null)
	main.player.position = _middle(here)


func _rows() -> Array:
	var rows := []
	for group in main.Inventory.RECIPE_GROUPS:
		main.crafting_screen._on_tab(group)
		if main.crafting_screen.group != group:
			continue  # nothing of it is made here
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


# Opens it and puts the item in, or starts it with that. With nothing or a stone she takes out all she can.
func _use(index: int, item: String, amount: int) -> void:
	_hold(item, amount)
	await _aim(main.crates.get_child(index).rect().get_center())
	await _click(MOUSE_BUTTON_RIGHT)
	var screen = main.inventory_screen
	if not screen.bench:
		return
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	click.shift_pressed = true
	if item in ["flint and pyrite", "charcoal"]:
		if not screen.bench_page.start.disabled:
			screen.bench_page.start.pressed.emit()
	elif item:
		screen._on_slot_input(click, screen.hotbar, 0)
	if item in ["", "stone"]:
		for part in screen.bench_page.slots.get_children():
			part.gui_input.emit(click)
	screen.close()
	await _wait(0)  # the pictures change with the physics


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
