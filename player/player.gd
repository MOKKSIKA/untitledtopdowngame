extends CharacterBody2D

const STEPS_FOLDER := "res://assets/audio/sound effects/steps/"
const STEPS := {  # ground -> its sounds, one is picked for each step
	"grass": [preload("res://assets/audio/sound effects/grasswalk.mp3")],
	"sand": [
		preload(STEPS_FOLDER + "sand1.wav"),
		preload(STEPS_FOLDER + "sand2.wav"),
		preload(STEPS_FOLDER + "sand3.wav"),
		preload(STEPS_FOLDER + "sand4.wav"),
	],
	"soil": [
		preload(STEPS_FOLDER + "soil1.wav"),
		preload(STEPS_FOLDER + "soil2.wav"),
		preload(STEPS_FOLDER + "soil3.wav"),
		preload(STEPS_FOLDER + "soil4.wav"),
		preload(STEPS_FOLDER + "soil5.wav"),
		preload(STEPS_FOLDER + "soil6.wav"),
	],
	"wood": [
		preload(STEPS_FOLDER + "wood1.wav"),
		preload(STEPS_FOLDER + "wood2.wav"),
		preload(STEPS_FOLDER + "wood3.wav"),
		preload(STEPS_FOLDER + "wood4.wav"),
		preload(STEPS_FOLDER + "wood5.wav"),
		preload(STEPS_FOLDER + "wood6.wav"),
	],
}
# Each step differs a little, so walking does not sound like a machine.
const STEP_DELAY := 0.06  # seconds, at most
const STEP_VOLUME := 2.5  # decibels, at most this much louder or quieter

# Where the lantern hangs, from the middle of her picture, for each row of it. Mirrored like her.
const HIP := [Vector2(4, 8), Vector2(3, 8), Vector2(-0.5, 8), Vector2(-3, 8), Vector2(-4, 8)]

@export var speed := 60.0
@export var walk_fps := 5.0

var walk_frame := 1.0
var ground_at: Callable  # gives the key in STEPS for a position, set by the game

@onready var sprite: Sprite2D = $Sprite2D
@onready var clothes: Sprite2D = $Sprite2D/Clothes  # its pictures are in the same order
@onready var lantern: Sprite2D = $Sprite2D/Lantern
@onready var footstep: AudioStreamPlayer = $Footstep
@onready var step_volume := footstep.volume_db


func _physics_process(delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * speed
	move_and_slide()

	if direction == Vector2.ZERO:
		sprite.frame_coords.x = 0
		_carry()
		walk_frame = 1.0  # frame 0 is the standing pose, so the next walk starts mid-step
		return

	var last_frame := int(walk_frame)
	walk_frame = fmod(walk_frame + walk_fps * delta, sprite.hframes)
	# Feet land on frames 0 and 2.
	if int(walk_frame) != last_frame and int(walk_frame) % 2 == 0:
		get_tree().create_timer(randf() * STEP_DELAY, false).timeout.connect(_step)
	# Sheet rows run north to south and all face east; west is the same rows mirrored.
	var row := roundi(Vector2(absf(direction.x), direction.y).angle() / (PI / 4)) + 2
	sprite.frame_coords = Vector2i(int(walk_frame), row)
	sprite.flip_h = direction.x < 0.0
	_carry()


# What she wears follows her picture.
func _carry() -> void:
	clothes.frame = sprite.frame
	clothes.flip_h = sprite.flip_h
	lantern.position = HIP[sprite.frame_coords.y] - Vector2(0, sprite.frame_coords.x % 2)  # she is a pixel higher in every other picture
	lantern.flip_h = sprite.flip_h
	if sprite.flip_h:
		lantern.position.x *= -1


func _step() -> void:
	footstep.stream = STEPS[ground_at.call(position) if ground_at else "grass"].pick_random()
	footstep.volume_db = step_volume + randf_range(-STEP_VOLUME, STEP_VOLUME)
	footstep.play()
