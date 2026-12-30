# Run: godot --headless --path . --script res://tests/drop_test.gd
# Uses its own folder, so it never touches real worlds.
extends SceneTree

const Worlds := preload("res://menu/worlds.gd")

var folder := "user://test_drop_worlds" + str(OS.get_process_id())
var failed := 0
var main: Node2D


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	Worlds.current = folder + "/a.json"
	_write('{"name":"A","seed":1}')
	await _play()
	main.inventory.add("wood", 7)
	await _throw(0, false)
	_check("right-click drops one", main.inventory.count("wood") == 6 and _lying() == {"wood": 1})
	await _throw(0, true)
	_check("with shift the whole stack, onto the same pile", main.inventory.count("wood") == 0 and main.drops.list.size() == 1 and _lying() == {"wood": 7})
	await _throw(0, true)
	_check("an empty slot drops nothing", _lying() == {"wood": 7})

	var picture: Sprite2D = main.drops.list[0].node.get_child(0)
	await create_timer(1.0).timeout
	var heights := {}
	for i in 60:
		await create_timer(0.03).timeout
		heights[picture.position.y] = true
	_check("it hovers up and down in whole pixels", heights.size() >= 3 and heights.keys().all(func(y): return y == roundf(y) and y <= -5))
	_check("with a shadow under it", main.drops.list[0].shadow.position == main.drops.list[0].node.position)
	_check("she does not collect it right back", _lying() == {"wood": 7})

	await _play()
	await create_timer(0.3).timeout
	_check("still there after leaving the world, and not collected", _lying() == {"wood": 7})
	var spot: Vector2 = main.player.position
	main.player.position += Vector2(60, 0)
	await _frames(3)
	main.player.position = spot
	await create_timer(0.6).timeout
	_check("walking away and back collects it", main.inventory.count("wood") == 7 and main.drops.list.is_empty())
	_check("and says how much", main.inventory_screen.hint.text == "+7 wood")

	main.inventory.slots.fill(["flint", 20])
	main.inventory.slots[2] = ["wood", 18]
	main.drops.scatter("wood", 5, main.player.position)
	await create_timer(1.8).timeout
	_check("collects only what fits", main.inventory.count("wood") == 20 and _lying() == {"wood": 3})

	while main.drops.list:
		main.drops.remove(main.drops.list[0])
	var far: Vector2 = main.player.position + Vector2(0, 90)
	main.drops.scatter("wood", 6, far)
	main.drops.scatter("flax", 2, far)
	main.drops.scatter("stone hammer", 2, far)
	main.drops.scatter("wood", 1, far + Vector2(70, 0))
	_check("they start apart", main.drops.list.size() == 11)
	await create_timer(3.5).timeout
	var piles: Array = main.drops.list.map(func(drop): return [drop.item, drop.amount])
	piles.sort()
	_check("the same items nearby slide into one stack, tools and far ones do not", piles == [["flax", 2], ["stone hammer", 1], ["stone hammer", 1], ["wood", 1], ["wood", 6]])
	var wood: Dictionary = main.drops.list.filter(func(drop): return drop.amount == 6)[0]
	_check("a stack looks like one", wood.node.get_child_count() == 3)
	main.drops._add("wood", 18, far, far)
	await create_timer(2.5).timeout
	_check("stacks do not get larger than in the inventory", main.drops.list.any(func(drop): return drop.amount == 18) and main.drops.list.has(wood))
	while main.drops.list:
		main.drops.remove(main.drops.list[0])
	main.drops.scatter("salt", 1, main.player.position + Vector2(0, 90))
	_check("no item is larger than the others", main.drops.list[-1].node.get_child(0).texture.get_size() == Vector2(16, 16))
	main.player.position += Vector2(60, 0)
	await _frames(3)
	var offset: Vector2 = main.drops.list[0].place - main.player.position
	main.player.position.x += 2048 * 16
	await _frames(3)
	_check("still beside her after a walk around the world", offset.distance_to(main.drops.list[0].place - main.player.position) < 0.1)

	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	_write('{"name":"A","seed":1,"drops":[["wood",3,5,5,0],["nonsense",1,5,5,0],["wood",-1,5,5,0],["wood","x",5,5,0],7,["flax",999,9,9,1]]}')
	await _play()
	_check("odd saves load", _lying() == {"wood": 3, "flax": 20})
	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	DirAccess.remove_absolute(Worlds.current)
	DirAccess.remove_absolute(folder)
	print("failed: ", failed)
	quit(failed)


func _write(text: String) -> void:
	FileAccess.open(Worlds.current, FileAccess.WRITE).store_string(text)


func _play() -> void:
	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	change_scene_to_file("res://main.tscn")
	await _frames(4)
	main = current_scene


func _throw(slot: int, shift: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = true
	event.shift_pressed = shift
	main.inventory_screen._on_slot_input(event, main.inventory_screen.grid, slot)
	await _frames(2)


func _lying() -> Dictionary:
	var amounts := {}
	for drop in main.drops.list:
		amounts[drop.item] = amounts.get(drop.item, 0) + drop.amount
	return amounts


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(what: String, ok: bool) -> void:
	failed += int(not ok)
	print("ok   " if ok else "FAIL ", what)
