# Run: godot --headless --path . --script res://tests/house_test.gd
# Uses its own folder, so it never touches real worlds.
extends SceneTree

const Worlds := preload("res://menu/worlds.gd")

var folder := "user://test_house_worlds" + str(OS.get_process_id())
var failed := 0
var main: Node2D
var place := Vector2i.ZERO


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	Worlds.current = folder + "/a.json"
	FileAccess.open(Worlds.current, FileAccess.WRITE).store_string('{"name":"A","seed":1}')
	await _play()
	place = Vector2i((main.player.position / 16).floor()) + Vector2i(0, -2)

	for kind in [0, 1, 2, 3, 4, 5, 6, 8, 9, 7]:  # the last one stays for the rest of the test
		_clear()
		main.terrain.build(kind, place)
		main.player.position = Vector2(place) * 16 + Vector2(8, 26)
		var door: Rect2 = main.terrain.DOOR
		door.position += (Vector2(place) + Vector2(0.5, 0.5)) * 16 + Vector2(-16 if kind % 4 == 3 else 0, 0)
		await _aim(door.position - Vector2(6, 0))
		_check("house %d: only the door can be used" % kind, main.breaker.target.is_empty())
		await _aim(door.get_center())
		_check("house %d: its door is marked" % kind, main.breaker.target.get("type") == "door")
		await _enter()
		_check("house %d: a right click goes in" % kind, main.room.is_inside() and main.room.visible and main.room.home == place and main.room.door.playing)
		# Into every corner and then out through the opening.
		var floor_area := Rect2(main.room.position - Vector2(main.room.area.x / 2, main.room.area.y), main.room.area)
		var stayed := true
		for way in ["move_up", "move_left", "move_down", "move_right", "move_up"] if kind in [0, 1, 3, 8] else ["move_up"]:
			await _walk(way, 3.4)
			stayed = stayed and main.room.is_inside() and floor_area.has_point(main.player.position - Vector2(0, 0.5))
		_check("house %d: the walls stop her" % kind, stayed)
		main.player.position = main.room.position - Vector2(0, 20)
		await _walk("move_down", 1.0)
		_check("house %d: walking down through the opening leaves" % kind, not main.room.is_inside() and not main.room.visible and absf(main.player.position.x - door.get_center().x) < 1.0 and main.player.collision_mask == 1)
		if kind != 7:
			main.terrain.buildings.clear()

	# The world while she is inside.
	main.player.position = Vector2(place) * 16 + Vector2(8, 26)
	await _aim(_door_middle())
	await _enter()
	var out: Vector2 = main.room.doorstep
	var clock: float = main.terrain.clock
	await _frames(10)
	_check("the world is hidden, and its time goes on", main.terrain.shown.values().all(func(chunk): return not chunk.visible) and main.terrain.clock > clock)
	main.player._step()
	_check("wooden floor sounds like wood", main.player.footstep.stream in main.player.STEPS["wood"])
	main.inventory.add("blueprint")
	main.builder.chosen["blueprint"] = "small stone house"
	main.inventory_screen._select(0)
	await _frames(3)
	_check("no building indoors", not main.builder.visible)

	# Things lying around stay where they are, indoors or outdoors.
	var nearby: Vector2 = main.player.position + Vector2(20, 0)
	main.drops._add("flint", 1, nearby, nearby)
	main.drops.throw("wood", 3)
	await create_timer(1.2).timeout
	_check("things outside are neither seen nor picked up from inside", main.inventory.count("flint") == 0 and not main.drops.list[0].node.visible)
	_check("dropped things lie on the floor", main.drops.list[1].node.visible and main.drops.list[1].home == main.room.home and main.room.keep_in(main.drops.list[1].place) == main.drops.list[1].place)
	main.drops.list[0].place.x += 60  # or she picks it up as soon as she is outside
	await _play()
	_check("a saved world starts in front of the door", not main.room.is_inside() and main.player.position.distance_to(out) < 0.1)
	_check("and keeps what lies in the house", main.drops.list.size() == 2 and main.drops.list[1].home == main.terrain.buildings.keys()[0] and main.drops.list[1].amount == 3)
	await _frames(3)
	_check("which is not seen from outside", not main.drops.list[1].node.visible)
	main.drops.list[1].thrown = false
	main.player.position = main.drops.list[1].place
	await create_timer(0.5).timeout
	_check("nor picked up", main.inventory.count("wood") == 0)

	# Something in front of the door.
	main.inventory_screen._select(5)  # not the blueprint sheet
	main.player.position = out + Vector2(20, 0)
	var block := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(12, 12)
	block.add_child(shape)
	block.position = out
	main.add_child(block)
	for i in 3:
		await physics_frame
	var before: Vector2 = main.player.position
	await _aim(_door_middle())
	await _enter()
	_check("if the door is blocked, she comes out where she went in", main.room.is_inside() and main.room.doorstep == before)

	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	DirAccess.remove_absolute(Worlds.current)
	DirAccess.remove_absolute(folder)
	print("failed: ", failed)
	quit(failed)


func _door_middle() -> Vector2:
	return (Vector2(place) + Vector2(0.5, 0.5)) * 16 + main.terrain.DOOR.get_center() + Vector2(-16, 0)


func _clear() -> void:
	for animal in main.animals.get_children():  # one in front of the door would be marked instead
		main.animals.remove_child(animal)
		animal.remove()
	for chunk in main.animals.herds:
		main.animals.herds[chunk] = []
	for y in range(-8, 9):
		for x in range(-14, 15):
			var spot := place + Vector2i(x, y)
			var chunk := Vector2i((Vector2(spot) / 32).floor())
			main.terrain.shown[chunk].get_node("Objects").erase_cell(spot - chunk * 32)


func _enter() -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = true
	event.position = root.get_final_transform() * main.breaker.aim
	Input.parse_input_event(event)
	await _frames(3)


func _walk(action: String, seconds: float) -> void:
	Input.action_press(action)
	for i in int(seconds * 60):
		await physics_frame
	Input.action_release(action)
	await physics_frame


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
