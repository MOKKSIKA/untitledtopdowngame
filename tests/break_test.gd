# Run: godot --headless --path . --script res://tests/break_test.gd
extends SceneTree

const Inventory := preload("res://inventory/inventory.gd")
const Breaker := preload("res://world/breaker.gd")
const Objects := preload("res://world/objects.gd")
const TILES := preload("res://world/object_tiles.tres")

var failed := 0
var main: Node2D
var objects: Objects
var chunk: Vector2i
var cell := Vector2i(16, 16)


func _initialize() -> void:
	for id in TILES.get_source_count():
		var source: TileSetAtlasSource = TILES.get_source(id)
		var known := true
		for i in source.get_tiles_count():
			var type: String = source.get_tile_data(source.get_tile_id(i), 0).get_custom_data("type")
			if type == "building":
				known = known and not Breaker.RESOURCES.has(type)
				continue
			known = known and Breaker.RESOURCES.has(type) and Breaker.RESOURCES[type][0] > 0 and Inventory.ITEMS.has(Breaker.RESOURCES[type][1])
		_check(source.resource_name + " has hp and gives an item, or is a building", known)

	change_scene_to_file("res://main.tscn")
	await _frames(4)
	main = current_scene
	chunk = Vector2i((main.player.position / 512).floor())
	objects = main.terrain.shown[chunk].get_node("Objects")
	objects.clear()
	await _put(1, Vector2i(18, 0))  # a large oak
	main.player.position = main.terrain.shown[chunk].position + objects.roots(cell) + Vector2(0, 12)
	await _aim(Vector2(0, -60))  # its crown
	_check("the resource under the mouse is marked", main.breaker.visible and main.breaker.target.type == "oak")
	await _aim(Vector2(0, 30))
	_check("nothing marked next to it", not main.breaker.visible)
	await _click()
	_check("clicking the ground does nothing", main.terrain.damaged.is_empty())

	await _aim(Vector2(0, -60))
	await _click()
	_check("wood sounds like wood", main.breaker.wood_hit.playing)
	_check("one click is one hit", main.terrain.damage(main.breaker.target, 0) == 1)
	main.breaker.cooldown = 0.0
	Input.action_press("hit")
	await create_timer(1.0).timeout
	Input.action_release("hit")
	var hits: int = main.terrain.damage(main.breaker.target, 0)
	_check("holding keeps hitting, not too fast", hits == 4)
	for i in 10 - hits - 1:
		main.breaker.hit()
	_check("still there with 1 hp", objects.get_cell_source_id(cell) == 1 and main.inventory.count("wood") == 0)
	Input.action_press("hit")
	main.breaker.hit()
	_check("breaks at 0 hp and drops wood", main.drops.list.size() == 4)
	_check("leaves its stump and the top falls", objects.type_of(cell) == "stump" and objects.get_children().any(func(child): return child.get_class() == "Node2D"))
	await _aim(Vector2(0, -4))
	_check("still holding the button does not hit the stump", main.breaker.target.type == "stump" and main.terrain.damaged.is_empty())
	Input.action_release("hit")
	var sounds := objects.get_children().filter(func(child): return child is AudioStreamPlayer)
	_check("the tree is heard falling, the impact comes later", sounds.size() == 2 and sounds[0].playing and not sounds[1].playing)
	await create_timer(1.2).timeout
	_check("the impact starts before it lands", sounds[1].playing)
	await create_timer(2.3).timeout
	_check("no sounds are left behind", not objects.get_children().any(func(child): return child is AudioStreamPlayer))
	_check("she collects the wood next to her", main.inventory.count("wood") == 4 and main.inventory_screen.hint.text == "+4 wood")
	_check("the fallen top is gone after a while", not objects.get_children().any(func(child): return child.get_class() == "Node2D"))

	var tile: Vector2i = main.terrain.picked.keys()[0]
	main.inventory.add("stone", 2)  # wood is in slot 1, stone in slot 2
	await _click()
	_check("wood in hand: the stump is just hit", objects.type_of(cell) == "stump" and main.terrain.damaged[tile] == 1)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_2
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(2)
	_check("2 selects the second slot", main.inventory_screen.selected_item() == "stone")
	await _click()
	_check("stone in hand: left click still just hits", objects.type_of(cell) == "stump" and main.terrain.damaged[tile] == 2)
	await _right_click()
	_check("right click: it becomes a crafting stump for 1 stone", objects.type_of(cell) == "crafting stump" and main.inventory.count("stone") == 1)
	_check("no tree grows back there", main.terrain.picked[tile] == INF and main.terrain.damaged.is_empty())
	await _right_click()
	var crafting: CanvasLayer = main.crafting_screen
	_check("right-click opens crafting", crafting.visible)
	_check("craft button is off without ingredients", crafting.list.get_node("stone hammer/Make").disabled)
	await _click()
	_check("no hitting through the crafting screen", main.terrain.damaged.is_empty())
	main.inventory.add("stone", 2)
	main.inventory.add("flax")
	crafting.list.get_node("stone hammer/Make").pressed.emit()
	_check("the button makes a hammer", main.inventory.count("stone hammer") == 1 and main.inventory.count("stone") == 0)
	var escape := InputEventAction.new()
	escape.action = "ui_cancel"
	escape.pressed = true
	Input.parse_input_event(escape)
	await _frames(2)
	_check("Esc closes it without pausing", not crafting.visible and not paused)
	await _right_click()
	main.player.position.x += 100
	await _frames(3)
	_check("walking away closes it", not crafting.visible)
	main.player.position.x -= 100
	await _aim(Vector2(0, -4))
	main.inventory.slots = [["wood", 2], ["stone", 1], ["flint knife", 1], ["obsidian knife", 1], ["stone hammer", 1], null, null, null]
	var before := 0
	for expected in [[2, 2], [3, 3], [4, 1]]:  # slot, damage to a stump
		main.inventory_screen._select(expected[0])
		main.breaker.hit()
		_check("%s does %d to wood" % [main.inventory_screen.selected_item(), expected[1]], main.terrain.damaged[tile] - before == expected[1])
		before = main.terrain.damaged[tile]
	for i in 2:
		await _frames(2)
		main.breaker.hit()
	await _frames(2)
	_check("a crafting stump can be broken, and gives the stone back", objects.get_cell_source_id(cell) == -1 and main.drops.list.size() == 1 and main.drops.list[0].item == "stone" and main.terrain.stumps.is_empty())
	main.inventory.slots.fill(null)
	_check("mark disappears", not main.breaker.visible)
	_check("trees grow back later", main.terrain.picked[tile] < INF)
	main.terrain.picked[tile] = 0.0
	await create_timer(1.2).timeout
	_check("but not on top of the player", main.terrain.picked.has(tile))
	main.player.position.y += 40
	await create_timer(1.2).timeout
	_check("they do once the player has left", not main.terrain.picked.has(tile))

	await _put(11, Vector2i(0, 0))
	await _aim(Vector2(0, -6))
	_check("too far away: not marked", not main.breaker.visible)
	main.player.position.y -= 25
	await _aim(Vector2(0, -6))
	main.inventory_screen.screen.show()
	await _click()
	_check("no hitting through the inventory", main.terrain.damaged.is_empty())
	main.inventory_screen.screen.hide()
	await _frames(2)
	_clear_drops()
	main.inventory.slots.fill(["flint", 20])
	main.inventory.slots[0] = ["stone hammer", 1]
	main.inventory_screen._select(0)
	for i in 4:
		main.breaker.hit()
	_check("a boulder is heard being hit and breaking, not like a small stone", main.breaker.boulder_hit.playing and main.breaker.boulder_break.playing and not main.breaker.stone_hit.playing)
	_check("a hammer breaks large rocks in 4 hits instead of 12, and they never come back", main.drops.list.size() == 4 and INF in main.terrain.picked.values())
	await create_timer(1.6).timeout
	_check("full bag: the stones stay on the ground, and it says so", main.drops.list.reduce(func(sum, drop): return sum + drop.amount, 0) == 4 and main.inventory_screen.hint.text == "No room for stone")

	main.inventory.slots.fill(null)
	var drops := {}
	for i in 40:
		_clear_drops()
		await _put(8, Vector2i(0, 0))
		main.terrain.damaged.clear()
		main.breaker.target = {type = "flax", chunk = chunk, cell = cell}
		main.breaker.hit()
		main.breaker.hit()
		drops[main.drops.list.size()] = true
	_check("flax sounds like neither stone nor wood", not main.breaker.stone_hit.playing)
	await _put(14, Vector2i(0, 0))
	main.breaker.target = {type = "stone", chunk = chunk, cell = cell}
	main.breaker.hit()
	_check("a small stone is heard being hit", main.breaker.stone_hit.playing)
	_check("flax does not sound like wood", not main.breaker.wood_hit.playing)
	_check("flax gives 2 or 3", drops.size() == 2 and drops.has(2) and drops.has(3))
	await create_timer(2.0).timeout
	print("failed: ", failed)
	quit(failed)


func _clear_drops() -> void:
	while main.drops.list:
		main.drops.remove(main.drops.list[0])


func _put(source: int, tile: Vector2i) -> void:
	objects.set_cell(cell, source, tile)
	await _frames(2)


# Moves the mouse to a point relative to the roots.
func _aim(offset: Vector2) -> void:
	await _frames(30)  # the camera catches up
	var event := InputEventMouseMotion.new()
	event.position = root.get_final_transform() * (main.get_canvas_transform() * (main.terrain.shown[chunk].position + objects.map_to_local(cell) + Vector2(0, 5) + offset))
	event.global_position = event.position
	Input.parse_input_event(event)
	await _frames(3)


func _right_click() -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = true
	event.position = root.get_final_transform() * main.breaker.aim
	Input.parse_input_event(event)
	await _frames(3)


func _click() -> void:
	main.breaker.cooldown = 0.0
	Input.action_press("hit")
	await _frames(2)
	Input.action_release("hit")
	await _frames(2)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(what: String, ok: bool) -> void:
	failed += int(not ok)
	print("ok   " if ok else "FAIL ", what)
