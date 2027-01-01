# Run: godot --headless --path . --script res://tests/crate_test.gd
# Uses its own folder, so it never touches real worlds.
extends SceneTree

const Worlds := preload("res://menu/worlds.gd")
const Inventory := preload("res://inventory/inventory.gd")

var folder := "user://test_crate_worlds" + str(OS.get_process_id())
var failed := 0
var main: Node2D
var here := Vector2i.ZERO


func _initialize() -> void:
	var bag := Inventory.new()
	var box := Inventory.new()
	bag.slots[0] = ["wood", 15]
	box.slots[0] = ["wood", 10]
	box.slots[1] = ["flint", 2]
	bag.move(0, 0, box)
	_check("the same items are put together across inventories", box.slots[0] == ["wood", 20] and bag.slots[0] == ["wood", 5])
	bag.move(0, 1, box)
	_check("others change places", box.slots[1] == ["wood", 5] and bag.slots[0] == ["flint", 2])
	for i in range(2, 8):
		box.slots[i] = ["stone hammer", 1]
	bag.slots[1] = ["wood", 20]
	bag.give(1, 20, box)
	_check("only as much as fits is given", box.slots[1] == ["wood", 20] and bag.slots[1] == ["wood", 5])

	DirAccess.make_dir_recursive_absolute(folder)
	Worlds.current = folder + "/a.json"
	FileAccess.open(Worlds.current, FileAccess.WRITE).store_string('{"name":"A","seed":1}')
	await _play()
	here = Vector2i((main.player.position / 16).floor())
	main.player.position = Vector2(here) * 16 + Vector2(8, 8)
	for y in range(-8, 9):
		for x in range(-14, 15):
			var spot := here + Vector2i(x, y)
			var chunk := Vector2i((Vector2(spot) / 32).floor())
			main.terrain.shown[chunk].get_node("Objects").erase_cell(spot - chunk * 32)
	main.inventory.add("wood", 8)
	_check("made from wood", main.inventory.craft("crate") and main.inventory.count("wood") == 0)
	main.inventory.add("crate", 3)

	# Outdoors.
	await _aim(_middle(here))
	_check("not on top of her", main.builder.visible and not main.builder.fits)
	await _aim(_middle(here + Vector2i(8, 0)))
	_check("not too far away", not main.builder.fits)
	var tile := here + Vector2i(1, 0)
	await _aim(_middle(tile))
	_check("shown at the mouse", main.builder.visible and main.builder.fits)
	await _click(MOUSE_BUTTON_LEFT, 0.8)
	_check("a click puts down one, holding on does not hit it", main.crates.get_child_count() == 1 and main.inventory.count("crate") == 3 and main.crates.get_child(0).damage == 0)
	var contents = main.inventory_screen.contents
	await _aim(_middle(tile))
	_check("a crate at the mouse shows that it is empty", contents.visible and contents.get_node("Lines/Title").text == "Crate:  Empty")
	main.crates.get_child(0).inventory.slots[3] = ["wood", 7]
	await _frames(2)
	var shown: Array = contents.get_node("Lines/Items").get_children().filter(func(box): return box.visible)
	_check("and what is put in", shown.size() == 1 and shown[0].get_node("Count").text == "7" and contents.get_node("Lines/Title").text == "Crate")
	main.player.position.x -= 64
	await _aim(_middle(tile))
	_check("also out of reach", contents.visible and main.breaker.target.is_empty())
	main.player.position.x += 64
	main.crates.get_child(0).inventory.slots[3] = null
	await _aim(_middle(here + Vector2i(-3, 0)))
	_check("nothing when the mouse is elsewhere", not contents.visible)
	await _aim(_middle(tile))
	_check("nothing else can stand or be dug there", not main.terrain.is_free(tile) and not main.terrain.can_build(0, tile + Vector2i(1, 1)) and main.terrain.find_ground(_middle(tile), 40).is_empty())
	Input.action_press("move_right")
	for i in 30:
		await physics_frame
	Input.action_release("move_right")
	_check("it is solid", main.player.position.x < tile.x * 16 + 4)

	await _aim(_middle(tile))
	_check("marked", main.breaker.target.get("type") == "crate")
	await _click(MOUSE_BUTTON_RIGHT)
	var screen: CanvasLayer = main.inventory_screen
	_check("a right click opens it", screen.crate == main.crates.get_child(0).inventory and screen.get_node("%Crate").visible and screen.crate_grid.get_child_count() == 16)
	main.inventory.slots[3] = ["flax", 12]
	screen._drop_on(Vector2.ZERO, screen._drag_from(Vector2.ZERO, screen.hotbar, 3), screen.crate_grid, 5)
	_check("things can be dragged into it", screen.crate.slots[5] == ["flax", 12] and main.inventory.slots[3] == null)
	_right_click(screen, screen.crate_grid, 5, false)
	_check("a right click takes one out", main.inventory.count("flax") == 1 and screen.crate.count("flax") == 11)
	_right_click(screen, screen.hotbar, main.inventory.slots.find(["flax", 1]), true)
	_check("and with Shift all of them back", main.inventory.count("flax") == 0 and screen.crate.count("flax") == 12 and main.drops.list.is_empty())
	main.player.position.x -= 80
	for i in 3:
		await physics_frame
	_check("it closes when she walks away", screen.crate == null and not screen.screen.visible)

	# In a house.
	main.terrain.build(0, here + Vector2i(0, -3))
	main.player.position = _middle(here + Vector2i(0, -1))
	await _aim(_middle(here + Vector2i(0, -3)) - Vector2(0, 8))
	_check("the door can be used with a crate in hand", main.breaker.target.get("type") == "door" and not main.builder.visible)
	await _click(MOUSE_BUTTON_RIGHT)
	_check("outside crates stay outside", main.room.is_inside() and not main.crates.get_child(0).visible and main.crates.get_child(0).collision_layer == 0)
	await _aim(main.room.position - Vector2(0, 24))
	var spots := 0
	for y in range(-6, 3):
		for x in range(-8, 9):
			main.player.position = main.room.position + Vector2(x * 16, y * 16 - 16)
			var foot: Vector2 = main.crates.snap(main.player.position + Vector2(20, 0))
			spots += int(main.crates.can_place(foot))
	_check("only fits on the floor, away from the way out", spots == 7 * 5 - 3)
	main.player.position = main.room.position - Vector2(0, 20)
	await _aim(main.room.position + Vector2(20, -30))
	await _click(MOUSE_BUTTON_LEFT)
	_check("a crate can stand in a house", main.crates.get_child_count() == 2 and main.crates.get_child(1).home == main.room.home and main.crates.get_child(1).visible)
	main.crates.get_child(1).inventory.add("clay", 7)
	var inside_at: Vector2 = main.crates.get_child(1).position

	await _play()
	_check("both are saved with what is in them", main.crates.get_child_count() == 2 and main.crates.get_child(0).inventory.slots[5] == ["flax", 12] and main.crates.get_child(1).inventory.count("clay") == 7)
	_check("in their places", main.crates.get_child(1).position == inside_at and not main.crates.get_child(1).visible and main.crates.get_child(0).visible and not main.terrain.is_free(tile))

	# Breaking.
	main.player.position = _middle(here + Vector2i(1, 2))
	main.inventory_screen._select(7)
	var crates: int = main.inventory.count("crate")
	await _aim(_middle(tile))
	await _click(MOUSE_BUTTON_LEFT, 3.0)
	_check("breaking it leaves nothing behind", main.crates.get_child_count() == 1 and main.terrain.is_free(tile))
	await create_timer(1.5).timeout
	main.player.position = _middle(tile)
	await create_timer(1.5).timeout
	_check("and gives back the crate and everything in it", main.inventory.count("crate") == crates + 1 and main.inventory.count("flax") == 12)

	await _test_behind()

	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	DirAccess.remove_absolute(Worlds.current)
	DirAccess.remove_absolute(folder)
	print("failed: ", failed)
	quit(failed)


# What she stands behind is not in the way of what is drawn behind it.
func _test_behind() -> void:
	if main.room.is_inside():
		main.room.leave()
	while main.crates.get_child_count():
		main.crates.remove(main.crates.get_child(0))
	for animal in main.animals.get_children():
		main.animals.remove_child(animal)
		animal.remove()
	for part in main.animals.herds:
		main.animals.herds[part] = []
	main.inventory.slots.fill(null)
	var kiln = main.crates.place(main.crates.snap(_middle(here), "kiln"), "kiln")
	var spot := here + Vector2i(0, -2)
	var objects = main.terrain.shown[spot / 32].get_node("Objects")
	for y in range(-5, 4):
		for x in range(-4, 5):
			var near := here + Vector2i(x, y)
			main.terrain.shown[near / 32].get_node("Objects").erase_cell(near % 32)
	objects.put(spot % 32, Vector3i(11, 0, 0))
	var point: Vector2 = kiln.position + Vector2(-4, -36)
	main.player.position = kiln.position + Vector2(0, 8)
	await _aim(point)
	_check("in front of a kiln she uses the kiln", main.breaker.target.get("crate") == kiln)
	main.player.position = kiln.position + Vector2(26, -22)
	await _aim(point)
	_check("behind it, the rock that it covers", main.breaker.target.get("type") == "large rock")
	objects.erase_cell(spot % 32)
	await _aim(point)
	_check("or the kiln, when there is nothing else", main.breaker.target.get("crate") == kiln)
	var crate = main.crates.place(main.crates.snap(_middle(spot)))
	await _aim(point)
	_check("or a crate", main.breaker.target.get("crate") == crate)
	main.crates.remove(crate)
	main.crates.remove(kiln)

	# A world from before there were tiles of 2x2.
	main.crates.load_data([[2048.0 + 8, 2048.0, -1.0, {}, "kiln", -1.0, -1.0], [2048.0 + 8, 2064.0, -1.0, {}, "mold", -1.0, -1.0], [2048.0 + 40, 2048.0, -1.0, {}]], true)
	_check("older workbenches move onto the lines, crates stay", main.crates.get_children().map(func(thing): return fposmod(thing.position.x, 16)) == [0.0, 0.0, 8.0])
	_check("the mold is still under it", main.crates.get_child(1).position - main.crates.get_child(0).position == Vector2(0, 16))


func _middle(tile: Vector2i) -> Vector2:
	return Vector2(tile) * 16 + Vector2(8, 8)


func _right_click(screen: CanvasLayer, boxes: Container, slot: int, shift: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = true
	event.shift_pressed = shift
	screen._on_slot_input(event, boxes, slot)


func _click(button: MouseButton, seconds := 0.05) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.position = root.get_final_transform() * main.breaker.aim
		Input.parse_input_event(event)
		await create_timer(seconds).timeout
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
