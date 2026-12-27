extends Node3D

@export var max_appearances : int = 5

var is_stalking : bool = false
var is_visible_phase : bool = false
var is_fleeing : bool = false
var next_spawn_timer : float = 0.0
var stare_time : float = 0.0
var appearances_count : int = 0
var run_bob_time : float = 0.0
var base_ground_y : float = 0.0

@onready var player : Node3D = get_parent().find_child("Player", true, false)
@onready var indoor_zone : Area3D = get_parent().find_child("IndoorZone", true, false)
@onready var roar_sfx : AudioStreamPlayer3D = find_child("StingerSound", true, false)
@onready var bush_sfx : AudioStreamPlayer3D = find_child("BushSound", true, false)

func _ready():
	visible = false
	# Усиливаем радиус слышимости 3D-звуков, чтобы хруст и рык с 18 метров были чётко слышны!
	if bush_sfx:
		bush_sfx.unit_size = 18.0
		bush_sfx.max_distance = 55.0
		bush_sfx.volume_db = 4.0
	if roar_sfx:
		roar_sfx.unit_size = 22.0
		roar_sfx.max_distance = 65.0
		roar_sfx.volume_db = 6.0

func spawn_watcher():
	is_stalking = true
	appearances_count = 0
	next_spawn_timer = 5.0

func _process(delta):
	if not is_stalking or not is_instance_valid(player):
		return

	# Как только игрок забежал внутрь ангара — преследование прекращается
	if indoor_zone and indoor_zone.overlaps_body(player):
		is_stalking = false
		visible = false
		player.set_quest(2, "Ты в безопасности.\nРастопи печь и запрись на ночь", "StovePoint")
		queue_free()
		return

	if not is_visible_phase:
		next_spawn_timer -= delta
		if next_spawn_timer <= 0.0:
			if appearances_count >= max_appearances:
				is_stalking = false
				queue_free()
				return
			appear_near_player()
		return

	# Покачивание корпуса во время побега, чтобы видно было шаги
	if is_fleeing:
		run_bob_time += delta * 12.0
		global_position.y = base_ground_y + abs(sin(run_bob_time)) * 0.18
		rotation_degrees.z = sin(run_bob_time) * 9.0
		return

	var to_player = player.global_position - global_position
	to_player.y = 0.0
	if to_player.length() > 0.1:
		rotation.y = atan2(to_player.x, to_player.z)

	var cam : Camera3D = player.find_child("Camera3D", true, false)
	if not cam:
		return

	var cam_forward = -cam.global_transform.basis.z
	var dir_to_me = (global_position + Vector3(0, 1.4, 0) - cam.global_position).normalized()
	var player_looking = cam_forward.dot(dir_to_me) > 0.85

	if player_looking:
		stare_time += delta
		if "is_shooting" in player and player.is_shooting:
			flee_and_reposition(true)
		elif stare_time >= 1.5:
			flee_and_reposition(false)
	else:
		# Если игрок убежал слишком далеко — прячемся и передислоцируемся ближе к ангару
		if to_player.length() > 24.0:
			visible = false
			is_visible_phase = false
			next_spawn_timer = randf_range(4.0, 6.5)

func appear_near_player():
	is_visible_phase = true
	is_fleeing = false
	stare_time = 0.0
	rotation_degrees.z = 0.0
	appearances_count += 1

	# Ставим далеко в чаще на границе тумана (15.5 - 16.5 метров)
	var back_or_front = 0.7 if randf() > 0.35 else -0.4
	var side_dir = player.global_transform.basis.x * (1.0 if randf() > 0.5 else -1.0)
	var spawn_dir = (player.global_transform.basis.z * back_or_front + side_dir * 0.85).normalized()
	var spawn_pos = player.global_position + spawn_dir * randf_range(15.5, 16.5)

	var space = get_world_3d().direct_space_state
	var hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(spawn_pos + Vector3(0, 25, 0), spawn_pos - Vector3(0, 25, 0)))
	if hit:
		spawn_pos.y = hit.position.y
	else:
		spawn_pos.y = player.global_position.y

	base_ground_y = spawn_pos.y
	global_position = spawn_pos
	visible = true

	# Гарантированный громкий хруст веток при каждом появлении
	if bush_sfx and bush_sfx.stream:
		bush_sfx.stop()
		bush_sfx.pitch_scale = randf_range(0.88, 1.05)
		bush_sfx.play()

func flee_and_reposition(was_shot: bool):
	is_fleeing = true
	run_bob_time = 0.0

	if was_shot:
		if roar_sfx and roar_sfx.stream:
			roar_sfx.stop()
			roar_sfx.pitch_scale = randf_range(0.92, 1.05)
			roar_sfx.play()
	else:
		if bush_sfx and bush_sfx.stream:
			bush_sfx.stop()
			bush_sfx.pitch_scale = randf_range(1.08, 1.2)
			bush_sfx.play()

	var away_dir = (global_position - player.global_position)
	away_dir.y = 0.0
	away_dir = away_dir.normalized()
	rotation.y = atan2(away_dir.x, away_dir.z)

	# Медленный, хорошо видимый бег вглубь тумана (8.5 метров за 2.4 секунды)
	var target = global_position + away_dir * 8.5
	var tw = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "global_position:x", target.x, 2.4)
	tw.parallel().tween_property(self, "global_position:z", target.z, 2.4)
	await tw.finished

	visible = false
	is_visible_phase = false
	is_fleeing = false
	rotation_degrees.z = 0.0
	next_spawn_timer = randf_range(6.0, 9.0)
