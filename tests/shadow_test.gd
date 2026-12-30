# Run: godot --headless --path . --script res://tests/shadow_test.gd
extends SceneTree

var failed := 0
var drawn := 0


func _initialize() -> void:
	change_scene_to_file("res://main.tscn")
	await _frames(5)
	var world = current_scene.terrain
	var player = current_scene.player
	var ground: Node2D = world.shown.values()[0].get_child(0)
	_check("between the ground and the objects", ground.z_index < world.shadows.z_index and world.shadows.z_index < 0)
	_check("every chunk has one, the player and every animal", world.shadows.get_child_count() == world.shown.size() + 1 + current_scene.animals.get_child_count())
	player.position += Vector2(0.4, 0)
	await _frames(2)
	_check("hers stays under her", world.shadows.walker_shadow.position == player.position)
	var whole := true
	for node in world.shown.values():
		var layer = node.get_node("Objects")
		for cell in layer.get_used_cells():
			whole = whole and layer.foot(cell) == layer.foot(cell).round() and node.position == node.position.round()
	_check("the others lie on whole pixels", whole)

	var objects = null
	var tree = null
	for node in world.shown.values():
		for cell in node.get_node("Objects").get_used_cells_by_id():
			if objects == null and node.get_node("Objects").get_cell_source_id(cell) in [0, 1, 2, 3, 4, 5]:
				objects = node.get_node("Objects")
				tree = cell
	_check("found a tree", tree != null)
	objects.shadow.draw.connect(func(): drawn += 1)
	objects.fell(tree, 1.0)
	await _frames(2)
	_check("a felled tree changes its shadow to that of the stump", drawn == 1)
	objects.break_cell(tree)
	await _frames(2)
	_check("breaking redraws", drawn == 2)

	player.position += Vector2(5000, 0)
	world.load_now()
	await _frames(2)
	_check("shadows leave with their chunk", world.shadows.get_child_count() == world.shown.size() + 1 + current_scene.animals.get_child_count())
	print("failed: ", failed)
	quit(failed)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(what: String, ok: bool) -> void:
	failed += int(not ok)
	print("ok   " if ok else "FAIL ", what)
