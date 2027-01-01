extends CanvasModulate
## Colors the world by the time of day. Menus and bars are on layers of their own and stay bright.

const DAY := 1200.0  # seconds of play for a day and a night. A new world starts in the morning
const COLORS := {  # part of the day -> color of the light, it blends from one to the next
	0.0: Color(1, 1, 1),
	0.55: Color(1, 1, 1),
	0.62: Color(1.0, 0.72, 0.55),  # sunset
	0.69: Color(0.30, 0.34, 0.60),  # night
	0.91: Color(0.30, 0.34, 0.60),
	0.96: Color(0.85, 0.68, 0.72),  # sunrise
	1.0: Color(1, 1, 1),
}

const LIGHT_COLOR := Color(1.0, 0.62, 0.32)
const LIGHT_SIZE := 224  # pixels across
const LIGHT_RINGS := 5
const LANTERN_HEIGHT := 12.0  # pixels above her feet

static var light_picture: GradientTexture2D  # rings like the pixels around it, the same for all

var lantern := new_light()

@onready var main := get_parent()


func _ready() -> void:
	lantern.position.y = -LANTERN_HEIGHT
	main.get_node("Player").add_child(lantern)


func _process(_delta: float) -> void:
	color = color_at(main.terrain.clock)
	shine(lantern, main.inventory.lit)


static func new_light() -> PointLight2D:
	if not light_picture:
		var rings := Gradient.new()
		rings.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
		rings.offsets = range(LIGHT_RINGS + 1).map(func(ring): return float(ring) / LIGHT_RINGS)
		rings.colors = range(LIGHT_RINGS + 1).map(func(ring): return Color.WHITE * pow(1.0 - float(ring) / LIGHT_RINGS, 1.5))
		light_picture = GradientTexture2D.new()
		light_picture.gradient = rings
		light_picture.width = LIGHT_SIZE
		light_picture.height = LIGHT_SIZE
		light_picture.fill = GradientTexture2D.FILL_RADIAL
		light_picture.fill_from = Vector2(0.5, 0.5)
		light_picture.fill_to = Vector2(1.0, 0.5)
	var light := PointLight2D.new()
	light.texture = light_picture
	light.color = LIGHT_COLOR
	light.enabled = false
	return light


## Flickers a little, and by day a light can not be seen.
func shine(light: PointLight2D, burns: bool) -> void:
	light.energy = darkness() * (0.95 + 0.05 * sin(main.terrain.clock * 7.0))
	light.enabled = burns and light.energy > 0.01


static func color_at(clock: float) -> Color:
	var part := fposmod(clock / DAY, 1.0)
	var times := COLORS.keys()
	var next := times.find_custom(func(time): return time > part)
	return COLORS[times[next - 1]].lerp(COLORS[times[next]], inverse_lerp(times[next - 1], times[next], part))


## From sunset until the sun is almost up.
func is_night() -> bool:
	return darkness() > 0.4


## When the next day begins.
static func next_morning(clock: float) -> float:
	return (floorf(clock / DAY) + 1.0) * DAY


## From 0 by day to 1 at night.
func darkness() -> float:
	return inverse_lerp(1.0, COLORS[0.69].g, color.g)
