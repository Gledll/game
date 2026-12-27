extends "res://post_point.gd"

var is_lit : bool = false
var night_reached : bool = false
var fuel := 0.0
var flicker := 0.0
var flame := 0.0
var fire_db := 0.0

@onready var fire_light : OmniLight3D = find_child("FireLight", true, false)
@onready var fire_sfx : AudioStreamPlayer3D = find_child("FireSound", true, false)
@onready var env = get_parent().find_child("WorldEnvironment", true, false)

func _ready():
	super()
	if fire_sfx:
		fire_db = fire_sfx.volume_db
		fire_sfx.finished.connect(func():
			if is_lit and fire_sfx.stream:
				fire_sfx.play()
		)
	reset_fire()

func reset_fire():
	is_lit = false
	night_reached = false
	fuel = 0.0
	flame = 0.0
	if fire_light:
		fire_light.visible = false
	if fire_sfx:
		fire_sfx.stop()

func interact():
	fuel = minf(90.0, fuel + 48.0)
	is_lit = true
	if fire_light:
		fire_light.visible = true
	if fire_sfx and fire_sfx.stream and not fire_sfx.playing:
		fire_sfx.volume_db = fire_db - 22.0
		fire_sfx.play()
	player.shift.fire_tended()

func warmth() -> float:
	if not is_lit:
		return 0.0
	var distance := global_position.distance_to(player.global_position)
	return flame * (1.0 - smoothstep(2.0, 8.0, distance))

func _process(delta):
	if not is_lit or not player or player.is_sleeping:
		return
	fuel = maxf(0.0, fuel - delta)
	flicker += delta
	var draft := sin(flicker * 13.7) * 0.09 + sin(flicker * 5.3) * 0.13
	flame = lerpf(flame, smoothstep(0.0, 16.0, fuel), 1.0 - exp(-3.0 * delta))
	if fire_light:
		fire_light.light_energy = (2.4 + draft) * flame
		fire_light.light_color = Color(1.0, 0.22, 0.055).lerp(Color(1.0, 0.57, 0.25), flame)
	if fire_sfx:
		fire_sfx.volume_db = fire_db - 27.0 * (1.0 - flame)
	if fuel <= 0.0:
		is_lit = false
		if fire_light:
			fire_light.visible = false
		if fire_sfx:
			fire_sfx.stop()
		player.shift.fire_out()
