# Run: godot --headless --path . --script res://tests/player_test.gd
extends SceneTree

# keys held, expected sheet row, expected mirroring
const CASES := [
	[[KEY_W], 0, false], [[KEY_W, KEY_D], 1, false], [[KEY_D], 2, false],
	[[KEY_S, KEY_D], 3, false], [[KEY_S], 4, false], [[KEY_S, KEY_A], 3, true],
	[[KEY_A], 2, true], [[KEY_W, KEY_A], 1, true],
]


func _initialize() -> void:
	var player: CharacterBody2D = load("res://player/player.tscn").instantiate()
	root.add_child(player)
	var sprite: Sprite2D = player.get_node("Sprite2D")
	var footstep: AudioStreamPlayer = player.get_node("Footstep")
	var failed := 0
	for case in CASES:
		var start := player.position
		var frames := {}
		var steps := {}  # every play() makes a new playback
		var old_step := _playback(footstep)
		_hold(case[0], true)
		for i in 40:
			await physics_frame
			frames[sprite.frame_coords.x] = true
			steps[_playback(footstep)] = true
		var speed := player.velocity.length()
		var moved := player.position - start
		_hold(case[0], false)
		for i in 3:
			await physics_frame
			steps[_playback(footstep)] = true
		steps.erase(old_step)
		steps.erase(0)
		var ok: bool = sprite.frame_coords == Vector2i(0, case[1]) and sprite.flip_h == case[2] \
				and player.clothes.frame == sprite.frame and player.clothes.flip_h == sprite.flip_h \
				and frames.size() == 4 and steps.size() == 2 and is_equal_approx(speed, player.speed) \
				and moved.length() > 30.0 and player.velocity == Vector2.ZERO
		failed += int(not ok)
		print("ok   " if ok else "FAIL ", case, " row=", sprite.frame_coords.y, " flip=", sprite.flip_h, " speed=", speed, " moved=", moved, " footsteps=", steps.size())
	player.free()
	await create_timer(0.2).timeout  # lets the last footstep unload
	print("failed: ", failed)
	quit(failed)


func _playback(sound: AudioStreamPlayer) -> int:
	return sound.get_stream_playback().get_instance_id() if sound.playing else 0


func _hold(keys: Array, pressed: bool) -> void:
	for key in keys:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
