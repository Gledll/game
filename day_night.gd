extends WorldEnvironment

@export var day_duration_sec : float = 180.0
@export_range(0.0, 1.0) var time_of_day : float = 0.42
# Пока false — стоит день; как только задание выполнено, становится true и начинается закат
@export var auto_time : bool = false

@onready var sun : DirectionalLight3D = get_parent().find_child("Sun", true, false)
@onready var moon : DirectionalLight3D = get_parent().find_child("Moon", true, false)

func _process(delta):
	if auto_time:
		time_of_day = fmod(time_of_day + delta / day_duration_sec, 1.0)
		# Как только наступила глубокая ночь (0.82) — останавливаем часы, чтобы не наступало утро без сна!
		if time_of_day >= 0.82 and time_of_day < 0.90:
			time_of_day = 0.82
			auto_time = false

	
	var sun_angle = (time_of_day - 0.25) * TAU
	if sun:
		sun.rotation.x = -sun_angle
		sun.rotation.y = deg_to_rad(35.0)
		var sun_height = -sin(sun.rotation.x)
		sun.light_energy = clamp(sun_height * 2.2, 0.0, 1.4)
		sun.visible = sun.light_energy > 0.01
		var sunset = clamp(1.0 - abs(sun_height) * 4.0, 0.0, 1.0)
		sun.light_color = Color(1.0, 0.96, 0.9).lerp(Color(1.0, 0.45, 0.15), sunset)

	if moon:
		moon.rotation.x = -sun_angle + PI
		moon.rotation.y = deg_to_rad(35.0)
		var moon_height = -sin(moon.rotation.x)
		moon.light_energy = clamp(moon_height * 0.45, 0.0, 0.28)
		moon.visible = moon.light_energy > 0.01

	if environment:
		var day_amt = clamp((-sin(sun.rotation.x) + 0.15) * 1.5, 0.0, 1.0) if sun else 0.0
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		environment.ambient_light_sky_contribution = lerpf(0.25, 0.85, day_amt)
		if environment.fog_enabled:
			environment.fog_light_color = Color(0.02, 0.03, 0.05).lerp(Color(0.55, 0.65, 0.75), day_amt)

func begin_dusk():
	time_of_day = 0.68
	auto_time = true

func finish_dusk():
	day_duration_sec = 70.0
	auto_time = true

func morning():
	time_of_day = 0.38
	auto_time = false
	day_duration_sec = 180.0
