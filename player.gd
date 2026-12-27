extends CharacterBody3D

# Настройки движения
var walk_speed = 1.6
var sprint_speed = 3.6
var jump_force = 2.6
var gravity = 9.8
var sens = 0.0024
var step_timer : float = 0.0
var prev_step_wave : float = 0.0
var head_base_pos = Vector3.ZERO
var current_lean : float = 0.0


# Энергия (Stamina) и анти-банихоп
var stamina : float = 100.0
var max_stamina : float = 100.0
var is_out_of_breath : bool = false

var jump_cooldown : float = 0.0
var space_was_pressed : bool = false

# Оружие и деньги
var ammo = 4
var max_ammo = 4
var reserve_ammo = 24
var money = 0
var current_day : int = 1
var current_quest_text : String = "Осмотри фотоловушку\nу старой просеки"
var quest_target : Node3D = null
var signal_status : String = "СВЯЗЬ: ОК"

@onready var prompt_label : Label = get_parent().find_child("InteractPrompt", true, false)

var is_aiming = false
var is_checking_ammo : bool = false
var flashlight_was_on : bool = false

var check_ammo_timer : float = 0.0
var is_reloading = false
var is_shooting = false
var reload_id = 0

# Сдвиг дробовика при прицеливании мушкой
var gun_aim_offset = Vector3(-0.22, 0.08, 0.04)
var gun_aim_rot = Vector3(0.0, -4.0, 0.0)

var gun_hip_pos = Vector3.ZERO
var gun_hip_rot = Vector3.ZERO

# Физика камеры Bodycam и таймер шагов
var body_rot_y = 0.0
var head_rot_x = 0.0
var hand_offset = Vector2.ZERO
var bob_timer = 0.0
var last_step_index : int = 0
var was_on_floor = true
var land_punch = 0.0
var muzzle_light : OmniLight3D
var inf_ammo : bool = false
var inf_stamina : bool = false
var console_open : bool = false
var look_lock_target : Node3D = null
var is_sleeping : bool = false
var has_gun : bool = false

func equip_gun():
	has_gun = true
	if arms:
		arms.visible = true
	update_ui()
@onready var dev_console : LineEdit = get_parent().find_child("DevConsole", true, false)

@onready var head = $Head
@onready var cam = $Head/Camera3D
@onready var hand = $Head/Hand
@onready var arms = $Head/Hand/ArmsModel
@onready var anim = $Head/Hand/ArmsModel/AnimationPlayer
@onready var light = $Head/Hand/SpotLight3D
@onready var ray = $Head/Hand/RayCast3D
@onready var muzzle = find_child("Muzzle", true, false)
@onready var pda = find_child("PDA", true, false)
@onready var pda_screen = find_child("SubViewport", true, false).find_child("Label", true, false)

@onready var ui = get_parent().get_node("CanvasLayer/Label")

# Узлы звуков
@onready var sfx_shoot = $SoundShoot
@onready var sfx_reload = $SoundReload
@onready var sfx_empty = $SoundEmpty
@onready var sfx_step = $SoundStep
@onready var sfx_breath = $SoundBreath
@onready var sfx_day_amb : AudioStreamPlayer = find_child("DayAmbience", true, false)
@onready var sfx_night_amb : AudioStreamPlayer = find_child("NightAmbience", true, false)
@onready var indoor_zone : Area3D = get_parent().find_child("IndoorZone", true, false)
@onready var env_node = get_parent().find_child("WorldEnvironment", true, false)


var anim_idle = "Armature|SG_FPS_Idle"
var anim_shoot = "Armature|SG_FPS_Shot"
var anim_reload = "Armature|SG_FPS_Reload"

func _ready():
	set_quest(1, "Осмотри фотоловушку\nу старой просеки", "QuestPoint_1")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	body_rot_y = rotation.y
	gun_hip_pos = arms.position
	gun_hip_rot = arms.rotation_degrees
	head_base_pos = head.position
	has_gun = false
	if arms:
		arms.visible = false

	muzzle_light = OmniLight3D.new()
	muzzle_light.light_color = Color(1.0, 0.65, 0.25)
	muzzle_light.light_energy = 0.0
	muzzle_light.omni_range = 14.0
	muzzle_light.position = Vector3(0.0, -0.05, -0.7)
	hand.add_child(muzzle_light)
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Все звуки внутри игрока ставим в режим паузы, чтобы при Escape они замирали
	for child in find_children("*", "AudioStreamPlayer", true, false):
		child.process_mode = Node.PROCESS_MODE_PAUSABLE
	for child3d in find_children("*", "AudioStreamPlayer3D", true, false):
		child3d.process_mode = Node.PROCESS_MODE_PAUSABLE

	if dev_console:
		dev_console.visible = false
		dev_console.text_submitted.connect(_on_console_command)

	
		process_mode = Node.PROCESS_MODE_ALWAYS
	# Все звуки внутри игрока ставим в режим паузы, чтобы при Escape они замирали
	for child in find_children("*", "AudioStreamPlayer", true, false):
		child.process_mode = Node.PROCESS_MODE_PAUSABLE
	for child3d in find_children("*", "AudioStreamPlayer3D", true, false):
		child3d.process_mode = Node.PROCESS_MODE_PAUSABLE

	update_ui()
	play_anim(anim_idle)
	shift = preload("res://watch_shift.gd").new()
	add_child(shift)
	if sfx_day_amb:
		sfx_day_amb.finished.connect(func(): sfx_day_amb.play())
	if sfx_night_amb:
		sfx_night_amb.finished.connect(func(): sfx_night_amb.play())

	
func set_quest(day: int, text: String, target_node_name: String):
	current_day = day
	current_quest_text = text
	
	if target_node_name != "":
		quest_target = get_parent().find_child(target_node_name, true, false)
	else:
		quest_target = null
	update_ui()

func play_anim(anim_name):
	if anim and anim.has_animation(anim_name) and anim.current_animation != anim_name:
		anim.play(anim_name)

func get_target_arrow(target_pos: Vector3) -> String:
	var forward = -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	
	var to_target = target_pos - global_position
	to_target.y = 0.0
	if to_target.length() < 0.5:
		return "[ • ]"
	to_target = to_target.normalized()
	
	# Вычисляем угол между взглядом игрока и целью (-PI .. +PI)
	var angle = forward.signed_angle_to(to_target, Vector3.UP)
	var deg = rad_to_deg(angle)
	
	if deg >= -22.5 and deg <= 22.5:
		return "[ ↑ ]"
	elif deg > 22.5 and deg <= 67.5:
		return "[ ↖ ]"
	elif deg > 67.5 and deg <= 112.5:
		return "[ ← ]"
	elif deg > 112.5 and deg <= 157.5:
		return "[ ↙ ]"
	elif deg < -22.5 and deg >= -67.5:
		return "[ ↗ ]"
	elif deg < -67.5 and deg >= -112.5:
		return "[ → ]"
	elif deg < -112.5 and deg >= -157.5:
		return "[ ↘ ]"
	else:
		return "[ ↓ ]"

func update_ui():
	var t = Time.get_time_dict_from_system()
	var time_str = "%02d:%02d:%02d" % [t.hour, t.minute, t.second]
	var rec_dot = "●" if (t.second % 2 == 0) else "○"
	
	# На основном экране камеры — только реальный водяной знак Axon Body 3
	ui.text = rec_dot + " ЗАПИСЬ   КОРДОН-1\n" + str(20 + current_day) + " декабря   [T] КПК"
	
	# А вся информация лесника выводится прямо на 3D-экран КПК в руке!
	if pda_screen:
		var sig_icon = "((•))" if current_day <= 2 else "[ X ]"
		var dist_str = ""
		if is_instance_valid(quest_target):
			var d = int(global_position.distance_to(quest_target.global_position))
			var arrow = get_target_arrow(quest_target.global_position)
			dist_str = "\n  • Направление: " + arrow + "  (" + str(d) + " м)"
			
		var ammo_line = ("БОЕЗАПАС:  [ " + str(ammo) + " / " + str(max_ammo) + " ]   ЗАПАС: " + str(reserve_ammo)) if has_gun else "СНАРЯЖЕНИЕ: ФОНАРЬ + КПК"
			
		pda_screen.text = (
			"СМЕНА №" + str(current_day) + "   |   " + time_str + "\n" +
			"РАДИОКАНАЛ: " + sig_icon + " " + signal_status + "\n" +
			"━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n" +
			"АКТИВНАЯ ЗАДАЧА:\n" +
			"▸ " + current_quest_text + dist_str + "\n" +
			"━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n" +
			ammo_line
		)


func _unhandled_input(event):
	# Позволяем снять игру с паузы на Escape даже во время просмотра фото или диалогов
	if get_tree().paused:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			toggle_pause_menu()
			get_viewport().set_input_as_handled()
		return

	var photo = get_parent().find_child("PhotoViewer", true, false)
	if photo and photo.visible:
		if (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_F or event.keycode == KEY_ESCAPE)) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT):
			close_photo()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F1 or event.keycode == KEY_QUOTELEFT:
			toggle_console()
			return
			
	if console_open:
		return
	if is_instance_valid(look_lock_target):
		return
	if is_sleeping:
		return

	if shift.stage == shift.Stage.FINISHED and event is InputEventKey and event.pressed and event.keycode == KEY_ENTER:
		get_tree().reload_current_scene()
		return
	if event is InputEventMouseMotion:
		var dx = event.relative.x * sens
		var dy = event.relative.y * sens
		var aim_mult = 0.35 if is_aiming else 1.6
		hand_offset.x = clamp(hand_offset.x - dx * aim_mult, -0.45, 0.45)
		hand_offset.y = clamp(hand_offset.y - dy * aim_mult, -0.35, 0.35)
		body_rot_y -= dx
		head_rot_x = clamp(head_rot_x - dy, -1.35, 1.35)

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_F, KEY_V] and begin_interaction(event.keycode):
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_F:
			if not is_checking_ammo:
				light.visible = not light.visible
		if event.keycode == KEY_R and has_gun:
			reload()
		if event.keycode == KEY_T and not is_reloading and not is_shooting:
			toggle_pda()
		if event.keycode == KEY_ESCAPE:
			toggle_pause_menu()


	if event is InputEventMouseButton and has_gun:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if is_reloading and ammo > 0:
				reload_id += 1
				is_reloading = false
			shoot()
		if event.button_index == MOUSE_BUTTON_RIGHT:
			is_aiming = event.pressed


func toggle_pda():
	if is_checking_ammo:
		close_pda()
	else:
		is_checking_ammo = true
		flashlight_was_on = light.visible
		light.visible = false

func close_pda():
	if is_checking_ammo:
		is_checking_ammo = false
		if flashlight_was_on:
			light.visible = true

var photo_base_pos : Vector2 = Vector2.ZERO
var photo_is_open : bool = false
var photo_closing : bool = false
var photo_initialized : bool = false

func open_photo():
	var photo = get_parent().find_child("PhotoViewer", true, false)
	if not photo:
		return
	close_pda()
	photo_closing = false
	
	# 1. Один раз переводим PhotoViewer в абсолютные пиксели, чтобы Anchors не ломали анимацию
	if not photo_initialized:
		var real_pos = photo.position
		var real_size = photo.size
		photo.set_anchors_preset(Control.PRESET_TOP_LEFT)
		photo.position = real_pos
		photo.size = real_size
		photo_base_pos = real_pos
		photo_initialized = true
	
	# 2. Плавное затемнение экрана позади снимка
	var dim = photo.get_parent().find_child("PhotoDimmer", true, false)
	if not dim:
		dim = ColorRect.new()
		dim.name = "PhotoDimmer"
		dim.color = Color(0.0, 0.0, 0.0, 0.72)
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		photo.get_parent().add_child(dim)
		photo.get_parent().move_child(dim, photo.get_index())

	
	# 3. Рамка фотобумаги и тень вокруг снимка
	if not photo.find_child("PaperBorder", true, false):
		var border = Panel.new()
		border.name = "PaperBorder"
		border.show_behind_parent = true
		border.mouse_filter = Control.MOUSE_FILTER_IGNORE
		border.set_anchors_preset(Control.PRESET_FULL_RECT)
		border.offset_left = -14
		border.offset_top = -14
		border.offset_right = 14
		border.offset_bottom = 42
		var style = StyleBoxFlat.new()
		style.bg_color = Color(0.88, 0.87, 0.84, 1.0)
		style.shadow_color = Color(0.0, 0.0, 0.0, 0.85)
		style.shadow_size = 24
		style.corner_radius_top_left = 3
		style.corner_radius_top_right = 3
		style.corner_radius_bottom_left = 3
		style.corner_radius_bottom_right = 3
		border.add_theme_stylebox_override("panel", style)
		photo.add_child(border)

	photo.visible = true
	dim.visible = true
	photo_is_open = true
	photo.pivot_offset = photo.size / 2.0
	
	dim.modulate.a = 0.0
	photo.position = photo_base_pos + Vector2(-35.0, 150.0)
	photo.scale = Vector2(0.80, 0.80)
	photo.rotation_degrees = -5.0
	photo.modulate.a = 0.0
	
	var tw = photo.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(dim, "modulate:a", 1.0, 0.35)
	tw.tween_property(photo, "position", photo_base_pos, 0.45)
	tw.tween_property(photo, "scale", Vector2(1.0, 1.0), 0.45)
	tw.tween_property(photo, "rotation_degrees", 1.2, 0.45)
	tw.tween_property(photo, "modulate:a", 1.0, 0.25)

func close_photo():
	var photo = get_parent().find_child("PhotoViewer", true, false)
	if not photo or not photo.visible or photo_closing:
		return
	photo_closing = true
	photo_is_open = false
	var dim = photo.get_parent().find_child("PhotoDimmer", true, false)
	
	if not photo_initialized:
		photo_base_pos = photo.position
	
	var tw = photo.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if dim:
		tw.tween_property(dim, "modulate:a", 0.0, 0.25)
	tw.tween_property(photo, "position", photo_base_pos + Vector2(25.0, 140.0), 0.28)
	tw.tween_property(photo, "scale", Vector2(0.84, 0.84), 0.28)
	tw.tween_property(photo, "rotation_degrees", 4.0, 0.28)
	tw.tween_property(photo, "modulate:a", 0.0, 0.22)
	await tw.finished
	
	photo.visible = false
	if dim:
		dim.visible = false
	photo.position = photo_base_pos
	photo.scale = Vector2(1.0, 1.0)
	photo.rotation_degrees = 0.0
	photo.modulate.a = 1.0
	photo_closing = false



@onready var radio_voice : AudioStreamPlayer = find_child("RadioVoice", true, false)
@onready var radio_static : AudioStreamPlayer = find_child("RadioStatic", true, false)

func play_radio_message(sender: String, lines: Array[String], clips: Array[AudioStream] = []):
	messages.append([sender, lines, clips])
	if radio_busy:
		return
	radio_busy = true
	while not messages.is_empty():
		var item = messages.pop_front()
		await _transmit(item[0], item[1], item[2])
	radio_busy = false

func _transmit(sender: String, lines: Array[String], clips: Array[AudioStream]):
	var canvas = get_parent().find_child("CanvasLayer", true, false)
	if not canvas:
		return

	var old_box = canvas.find_child("RadioBox", true, false)
	if old_box:
		old_box.queue_free()

	var box = PanelContainer.new()
	box.name = "RadioBox"
	box.process_mode = Node.PROCESS_MODE_PAUSABLE
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.offset_left = -330
	box.offset_right = 330
	box.offset_top = 34
	box.offset_bottom = 132

	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.05, 0.04, 0.88)
	style.border_color = Color(0.28, 0.82, 0.45, 0.8)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	box.add_theme_stylebox_override("panel", style)

	var vbox = VBoxContainer.new()
	box.add_child(vbox)

	var header = Label.new()
	header.text = sender.to_upper()
	header.add_theme_color_override("font_color", Color(0.35, 0.95, 0.52))
	header.add_theme_font_size_override("font_size", 14)
	vbox.add_child(header)

	var body_lbl = Label.new()
	body_lbl.text = ""
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.add_theme_color_override("font_color", Color(0.93, 0.96, 0.94))
	body_lbl.add_theme_font_size_override("font_size", 18)
	vbox.add_child(body_lbl)

	box.modulate.a = 0.0
	canvas.add_child(box)

	if radio_static and radio_static.stream and not sender.contains("про себя") and not sender.contains("Записка"):
		radio_static.play()

	var tw_in = box.create_tween()
	tw_in.tween_property(box, "modulate:a", 1.0, 0.25)

	for idx in range(lines.size()):
		if not is_instance_valid(box):
			return
		var line = lines[idx]
		var has_voice = (idx < clips.size() and clips[idx] != null and radio_voice != null)

		if has_voice:
			radio_voice.stream = clips[idx]
			radio_voice.play()

		var char_delay = 0.03
		if has_voice:
			var audio_len = clips[idx].get_length()
			char_delay = clamp((audio_len - 0.3) / max(1, line.length()), 0.015, 0.06)

		body_lbl.text = ""
		for i in range(line.length()):
			if not is_instance_valid(box):
				return
			# Ждём снятия паузы перед печатью следующей буквы
			while get_tree().paused:
				await get_tree().create_timer(0.05, false).timeout
			body_lbl.text += line[i]
			await get_tree().create_timer(char_delay, false).timeout

		if has_voice:
			while is_instance_valid(box) and (radio_voice.playing or get_tree().paused):
				await get_tree().create_timer(0.1, false).timeout
			await get_tree().create_timer(0.5, false).timeout
		else:
			await get_tree().create_timer(2.2, false).timeout

	if radio_static and radio_static.stream and not sender.contains("про себя") and not sender.contains("Записка"):
		radio_static.play()

	if is_instance_valid(box):
		var tw_out = box.create_tween()
		tw_out.tween_property(box, "modulate:a", 0.0, 0.35)
		await tw_out.finished
		if is_instance_valid(box):
			box.queue_free()





func reload():
	if is_reloading or is_shooting or ammo >= max_ammo or reserve_ammo <= 0:
		return
	close_pda()
	is_reloading = true
	reload_id += 1
	var my_id = reload_id
	
	var t_start = 1.1
	var t_one_shell = 2.2
	var t_end_start = 5.5
	
	anim.play(anim_reload)
	await get_tree().create_timer(t_start).timeout
	if my_id != reload_id or not is_reloading:
		return
	
	var loop_time = t_one_shell - t_start
	while is_reloading and my_id == reload_id and ammo < max_ammo and reserve_ammo > 0:
		if not anim.is_playing():
			anim.play(anim_reload)
		anim.seek(t_start, true)
		
		if sfx_reload and sfx_reload.stream:
			sfx_reload.pitch_scale = randf_range(0.95, 1.05)
			sfx_reload.play()
			
		await get_tree().create_timer(loop_time).timeout
		if my_id != reload_id or not is_reloading:
			return
		ammo += 1
		reserve_ammo -= 1
		update_ui()
	
	if anim.has_animation(anim_reload):
		var total_len = anim.get_animation(anim_reload).length
		if not anim.is_playing():
			anim.play(anim_reload)
		anim.seek(t_end_start, true)
		var end_wait = max(0.1, total_len - t_end_start)
		await get_tree().create_timer(end_wait).timeout
		
	if my_id == reload_id:
		is_reloading = false
		play_anim(anim_idle)


func shoot():
	if is_reloading or is_shooting:
		return
	close_pda()
		
	if ammo <= 0 and not inf_ammo:
		if sfx_empty and sfx_empty.stream:
			sfx_empty.play()
		return
		
	is_shooting = true
	if not inf_ammo:
		ammo -= 1
	update_ui()

	
	# 1. Громкий выстрел с лёгкой вариацией
	if sfx_shoot and sfx_shoot.stream:
		sfx_shoot.pitch_scale = randf_range(0.96, 1.03)
		sfx_shoot.play()
	
	anim.stop()
	anim.play(anim_shoot)
	
	# 2. Мгновенная фотовспышка выстрела (освещает всё вокруг на 0.04 сек)
	var flash_pos = muzzle.global_position if muzzle else (hand.global_position - hand.global_transform.basis.z * 0.7)
	muzzle_light.global_position = flash_pos
	muzzle_light.omni_range = 30.0
	muzzle_light.light_energy = 35.0
	var light_tween = create_tween()
	light_tween.tween_property(muzzle_light, "light_energy", 0.0, 0.04)
	spawn_barrel_smoke()

	
	# 3. Удар приклада в плечо (ствол резко уходит назад к камере и вверх)
	arms.position.z += 0.09
	arms.position.y += 0.02
	arms.rotation_degrees.x += 7.5
	
	# 4. Встряска нагрудной камеры Bodycam (без подкидывания персонажа в воздух)
	var recoil_up = 0.07 if is_aiming else 0.11
	head_rot_x = clamp(head_rot_x + recoil_up, -1.35, 1.35)
	body_rot_y += randf_range(-0.035, 0.035)
	cam.rotation.z += randf_range(-0.07, 0.07)
	cam.fov = 103.0

	
	# 5. Дробь (7 дробинок веером)
	var space_state = get_world_3d().direct_space_state
	var shoot_origin = cam.global_position
	var shoot_forward = -cam.global_transform.basis.z
	
	for i in range(7):
		var spread = Vector3(
			randf_range(-0.04, 0.04),
			randf_range(-0.04, 0.04),
			randf_range(-0.04, 0.04)
		)
		var pellet_dir = (shoot_forward + spread).normalized()
		var query = PhysicsRayQueryParameters3D.create(shoot_origin, shoot_origin + pellet_dir * 45.0)
		query.exclude = [get_rid()]
		var result = space_state.intersect_ray(query)
		
		if result:
			var hit_obj = result.collider
			var hit_pos = result.position
			var hit_normal = result.normal
			spawn_bullet_hole(hit_pos, hit_normal)
			
			if is_instance_valid(hit_obj) and hit_obj.name.begins_with("Monster"):
				hit_obj.queue_free()
				money += 50
				update_ui()
			
	await anim.animation_finished
	is_shooting = false
	
	
func create_realistic_smoke_texture() -> ImageTexture:
	var noise = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.06
	noise.fractal_octaves = 4
	
	var warp = FastNoiseLite.new()
	warp.frequency = 0.05
	
	var img = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			# Искажаем координаты шумом, чтобы форма была бесформенной, а не круглой!
			var wx = x + warp.get_noise_2d(x, y) * 14.0
			var wy = y + warp.get_noise_2d(y, x) * 14.0
			
			var dx = (wx - 31.5) / 28.0
			var dy = (wy - 31.5) / 28.0
			var dist = sqrt(dx * dx + dy * dy)
			var mask = clamp(1.0 - dist, 0.0, 1.0)
			mask = pow(mask, 2.4)
			
			var n = (noise.get_noise_2d(wx, wy) + 1.0) * 0.5
			var alpha = mask * smoothstep(0.25, 0.85, n)
			img.set_pixel(x, y, Color(0.8, 0.83, 0.86, alpha))
			
	return ImageTexture.create_from_image(img)

func spawn_barrel_smoke():
	var spawn_node = muzzle if muzzle else hand
	var smoke_tex = create_realistic_smoke_texture()
	
	var wisp = GPUParticles3D.new()
	wisp.amount = 10 # Редкие, лёгкие вихри вместо плотной струи из баллончика
	wisp.lifetime = 2.0
	wisp.one_shot = false
	
	var mat = ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
	mat.direction = Vector3(0, 1, 0)
	mat.spread = 8.0
	mat.initial_velocity_min = 0.08
	mat.initial_velocity_max = 0.18
	mat.gravity = Vector3(0.02, 0.14, 0.01) # Очень медленно всплывает вверх
	
	# Включаем природную турбулентность, чтобы дымок вился змейкой в воздухе!
	mat.turbulence_enabled = true
	mat.turbulence_noise_strength = 0.35
	mat.turbulence_noise_scale = 2.5
	mat.turbulence_influence_min = 0.2
	mat.turbulence_influence_max = 0.5
	
	mat.angle_min = -180.0
	mat.angle_max = 180.0
	mat.angular_velocity_min = -18.0
	mat.angular_velocity_max = 18.0
	
	var scale_curve = CurveTexture.new()
	var curve = Curve.new()
	curve.add_point(Vector2(0.0, 0.12))
	curve.add_point(Vector2(0.5, 0.55))
	curve.add_point(Vector2(1.0, 1.15))
	scale_curve.curve = curve
	mat.scale_curve = scale_curve
	
	# Едва заметная, лёгкая прозрачность (максимум 0.18 вместо 0.42)
	var grad = Gradient.new()
	grad.colors = PackedColorArray([
		Color(1, 1, 1, 0.0),
		Color(1, 1, 1, 0.18),
		Color(1, 1, 1, 0.06),
		Color(1, 1, 1, 0.0)
	])
	grad.offsets = PackedFloat32Array([0.0, 0.2, 0.65, 1.0])
	var color_ramp = GradientTexture1D.new()
	color_ramp.gradient = grad
	mat.color_ramp = color_ramp
	wisp.process_material = mat
	
	var quad = QuadMesh.new()
	quad.size = Vector2(0.24, 0.24)
	var draw_mat = StandardMaterial3D.new()
	draw_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	draw_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	draw_mat.billboard_keep_scale = true
	draw_mat.albedo_texture = smoke_tex
	draw_mat.vertex_color_use_as_albedo = true
	draw_mat.roughness = 1.0
	quad.material = draw_mat
	wisp.draw_pass_1 = quad
	
	spawn_node.add_child(wisp)
	wisp.position = Vector3.ZERO
	wisp.emitting = true
	
	get_tree().create_timer(2.5).timeout.connect(func():
		if is_instance_valid(wisp): wisp.emitting = false
	)
	get_tree().create_timer(4.6).timeout.connect(func():
		if is_instance_valid(wisp): wisp.queue_free()
	)



func spawn_bullet_hole(pos: Vector3, normal: Vector3):
	var root = get_parent()
	
	# След от дробины на стене/дереве
	var hole = MeshInstance3D.new()
	var sphere = SphereMesh.new()
	sphere.radius = 0.022
	sphere.height = 0.044
	hole.mesh = sphere
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.04, 0.04, 0.04)
	hole.material_override = mat
	root.add_child(hole)
	hole.global_position = pos
	
	# Микро-искры и пыль в месте попадания дробины
	var impact = GPUParticles3D.new()
	impact.amount = 5
	impact.lifetime = 0.25
	impact.one_shot = true
	impact.explosiveness = 1.0
	var imp_mat = ParticleProcessMaterial.new()
	imp_mat.direction = normal
	imp_mat.spread = 45.0
	imp_mat.initial_velocity_min = 1.5
	imp_mat.initial_velocity_max = 4.0
	imp_mat.scale_min = 0.01
	imp_mat.scale_max = 0.025
	imp_mat.color = Color(1.0, 0.7, 0.3)
	impact.process_material = imp_mat
	var imp_mesh = BoxMesh.new()
	imp_mesh.size = Vector3(0.015, 0.015, 0.015)
	impact.draw_pass_1 = imp_mesh
	root.add_child(impact)
	impact.global_position = pos + normal * 0.02
	impact.emitting = true
	
	get_tree().create_timer(15.0).timeout.connect(func(): if is_instance_valid(hole): hole.queue_free())
	get_tree().create_timer(0.5).timeout.connect(func(): if is_instance_valid(impact): impact.queue_free())


func play_footstep(is_sprinting: bool):
	if sfx_step and sfx_step.stream:
		sfx_step.pitch_scale = randf_range(0.94, 1.06)
		sfx_step.volume_db = -4.0 if is_sprinting else -10.0
		sfx_step.play()
func toggle_console():
	if not dev_console:
		return
	console_open = not console_open
	dev_console.visible = console_open
	if console_open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		dev_console.text = ""
		dev_console.grab_focus()
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		dev_console.release_focus()

func _on_console_command(raw_text: String):
	var parts = raw_text.strip_edges().to_lower().split(" ")
	var cmd = parts[0]
	var env = get_parent().find_child("WorldEnvironment", true, false)
	
	match cmd:
		"day":
			if env and "time_of_day" in env:
				env.time_of_day = 0.5
		"sunset":
			if env and "time_of_day" in env:
				env.time_of_day = 0.75
		"night":
			if env and "time_of_day" in env:
				env.time_of_day = 0.0
		"ammo":
			inf_ammo = not inf_ammo
			if inf_ammo:
				ammo = max_ammo
		"stamina":
			inf_stamina = not inf_stamina
			if inf_stamina:
				stamina = max_stamina
				is_out_of_breath = false
		"gun", "пгт":
			if has_gun:
				has_gun = false
				is_aiming = false
				is_reloading = false
				if arms:
					arms.visible = false
			else:
				equip_gun()
				ammo = max_ammo
				
		"speed", "ызуув":
			if parts.size() > 1:
				var new_speed = float(parts[1])
				# Если ввели ту же скорость повторно или 0 — возвращаем стандарт
				if is_equal_approx(sprint_speed, new_speed) or new_speed <= 0.0:
					sprint_speed = 3.6
					walk_speed = 1.6
				else:
					sprint_speed = new_speed
					walk_speed = max(1.6, new_speed * 0.45)
			else:
				# Если ввели просто speed: если скорость уже повышена — сбрасываем, иначе ставим x2 (7.2)
				if sprint_speed > 3.7:
					sprint_speed = 3.6
					walk_speed = 1.6
				else:
					sprint_speed = 7.2
					walk_speed = 3.2


				
		# --- ПРОПУСК СЮЖЕТНЫХ ЗАДАНИЙ ПО ЦИФРАМ ---
		"1":
			var q1 = get_parent().find_child("QuestPoint_1", true, false)
			if q1 and "completed" in q1:
				q1.completed = true
			if env and "auto_time" in env:
				env.time_of_day = 0.68
				env.auto_time = true
			set_quest(1, "Показалось...\nВернись в ангар и растопи печь", "StovePoint")
			
		"2":
			var stove = get_parent().find_child("StovePoint", true, false)
			if stove:
				if "is_lit" in stove: stove.is_lit = true
				if "night_reached" in stove: stove.night_reached = true
				var fl = stove.find_child("FireLight", true, false)
				var fs = stove.find_child("FireSound", true, false)
				if fl: fl.visible = true
				if fs and fs.stream and not fs.playing: fs.play()
			if env and "time_of_day" in env:
				env.time_of_day = 0.85
				env.auto_time = false
			set_quest(1, "Стемнело.\nЛожись спать до утра", "BedPoint")

			
		"3":
			var stove = get_parent().find_child("StovePoint", true, false)
			if stove:
				var fl = stove.find_child("FireLight", true, false)
				var fs = stove.find_child("FireSound", true, false)
				if fl: fl.visible = false
				if fs: fs.stop()
			if env and "time_of_day" in env:
				env.time_of_day = 0.38
				env.auto_time = false
			set_quest(2, "День 2: Возьми дробовик\nиз оружейного шкафа", "GunLocker")

			
		"4":
			if env and "time_of_day" in env:
				env.time_of_day = 0.42
				env.auto_time = false
			set_quest(3, "День 3: Связь пропала.\nОсмотри лагерь геологов", "QuestPoint_3")
				
	update_ui()
	toggle_console()




func _physics_process(delta):
	if get_tree().paused: return
	RenderingServer.global_shader_parameter_set("player_pos", global_position)
	update_ui()
	if fps_label:
		fps_label.visible = show_fps
		if show_fps:
			fps_label.text = "FPS: " + str(Engine.get_frames_per_second())

	
	if jump_cooldown > 0.0:
		jump_cooldown -= delta
	
	if is_on_floor() and not was_on_floor:
		land_punch = -0.14
		cam.rotation.z += randf_range(-0.05, 0.05)
		velocity.x *= 0.6
		velocity.z *= 0.6
		play_footstep(true)
	was_on_floor = is_on_floor()
	land_punch = lerp(land_punch, 0.0, 10.0 * delta)
	
	if not is_on_floor():
		velocity.y -= gravity * delta

	var photo = get_parent().find_child("PhotoViewer", true, false)
	var is_viewing_photo = (photo != null and photo.visible)
	if photo_is_open and is_viewing_photo:
		var t_breath = Time.get_ticks_msec() * 0.0022
		photo.position = photo_base_pos + Vector2(cos(t_breath * 0.8) * 4.0, sin(t_breath) * 5.0)
		photo.rotation_degrees = 1.2 + sin(t_breath * 0.7) * 0.6

	var is_busy = is_checking_ammo or console_open or is_viewing_photo or is_instance_valid(look_lock_target)

	var space_pressed = Input.is_key_pressed(KEY_SPACE)
	var space_just_pressed = space_pressed and not space_was_pressed
	space_was_pressed = space_pressed
	
	# Нельзя прыгать, пока смотришь фото, КПК, консоль или в кат-сцене
	if not is_busy and space_just_pressed and is_on_floor() and jump_cooldown <= 0.0 and stamina >= 25.0:
		velocity.y = jump_force
		stamina -= 25.0
		jump_cooldown = 0.7

	var move_x = 0.0
	var move_z = 0.0
	# Блокируем ходьбу (WASD), пока открыт снимок, КПК, консоль или поворот на оленя
	if not is_busy:
		if Input.is_key_pressed(KEY_W): move_z -= 1.0
		if Input.is_key_pressed(KEY_S): move_z += 1.0
		if Input.is_key_pressed(KEY_A): move_x -= 1.0
		if Input.is_key_pressed(KEY_D): move_x += 1.0
	var is_moving = (move_x != 0.0 or move_z != 0.0)

	# 1. Включаем одышку при 0 стамины и выключаем ровно на 70%
	if stamina <= 0.1:
		is_out_of_breath = true
	elif stamina >= 70.0:
		is_out_of_breath = false

	var is_sprinting = Input.is_key_pressed(KEY_SHIFT) and not is_aiming and is_moving and is_on_floor() and not is_out_of_breath and not console_open
	var speed = walk_speed
	
	# 2. Расход при беге и гарантированное восстановление в любое другое время
	if is_sprinting:
		speed = sprint_speed
		if not inf_stamina:
			stamina = max(0.0, stamina - 18.0 * delta)
	else:
		var regen = 14.0 if is_moving else 25.0
		stamina = min(max_stamina, stamina + regen * delta)

	# 3. Звук одышки (играет только при is_out_of_breath == true и плавно стихает после 70%)
	if sfx_breath and sfx_breath.stream:
		sfx_breath.pitch_scale = 1.0
		if is_out_of_breath:
			sfx_breath.volume_db = lerpf(sfx_breath.volume_db, 0.0, 6.0 * delta)
			if not sfx_breath.playing:
				sfx_breath.play()
		else:
			if sfx_breath.playing:
				sfx_breath.volume_db = lerpf(sfx_breath.volume_db, -45.0, 3.0 * delta)
				if sfx_breath.volume_db <= -38.0:
					sfx_breath.stop()

	if is_instance_valid(look_lock_target):
		var target_pos_3d = look_lock_target.global_position + Vector3(0, 1.1, 0)
		var dir_xz = target_pos_3d - global_position
		var desired_yaw = atan2(-dir_xz.x, -dir_xz.z)
		body_rot_y = lerp_angle(body_rot_y, desired_yaw, 6.5 * delta)
		
		var flat_dist = Vector2(dir_xz.x, dir_xz.z).length()
		var desired_pitch = atan2(target_pos_3d.y - head.global_position.y, flat_dist)
		head_rot_x = lerpf(head_rot_x, clamp(desired_pitch, -1.35, 1.35), 6.5 * delta)

	rotation.y = lerp_angle(rotation.y, body_rot_y, 5.5 * delta)
	head.rotation.x = lerp(head.rotation.x, head_rot_x, 5.5 * delta)


	rotation.y = lerp_angle(rotation.y, body_rot_y, 5.5 * delta)
	head.rotation.x = lerp(head.rotation.x, head_rot_x, 5.5 * delta)

	hand_offset = hand_offset.lerp(Vector2.ZERO, 3.2 * delta)
	hand.rotation.y = lerp(hand.rotation.y, hand_offset.x, 12.0 * delta)
	hand.rotation.x = lerp(hand.rotation.x, hand_offset.y, 12.0 * delta)

	var target_pos = gun_hip_pos
	var target_rot = gun_hip_rot
	var target_hand_roll = 0.0
	var target_pda_pos = Vector3(-0.15, -0.55, -0.25) # Спрятан в кармане снизу
	
	if is_checking_ammo and not is_reloading and not is_shooting:
		target_pos = gun_hip_pos + Vector3(0.05, -0.18, 0.0)
		target_rot = gun_hip_rot + Vector3(-15.0, 0.0, 0.0)
		target_pda_pos = Vector3(0.0, 0.0, -0.16)

	elif is_aiming and not is_reloading:
		is_checking_ammo = false
		target_pos = gun_hip_pos + gun_aim_offset
		target_rot = gun_hip_rot + gun_aim_rot
	elif is_sprinting and Vector2(velocity.x, velocity.z).length() > 0.5 and not is_reloading:
		is_checking_ammo = false
		target_pos = gun_hip_pos + Vector3(-0.05, -0.06, 0.04)
		target_hand_roll = 0.22

	if pda:
		pda.position = pda.position.lerp(target_pda_pos, 10.0 * delta)

	var dir = (transform.basis * Vector3(move_x, 0, move_z)).normalized()
	if dir:
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0, speed)
		velocity.z = move_toward(velocity.z, 0, speed)

	var flat_speed = Vector2(velocity.x, velocity.z).length()
	var step_offset = Vector3.ZERO
	if is_on_floor() and flat_speed > 0.15:
		var bob_mult = 4.6 if is_sprinting else 4.2
		# Минимальная естественная тряска камеры (без мультяшных прыжков)
		var cam_amp = 0.012 if is_aiming else (0.022 if is_sprinting else 0.014)
		bob_timer += delta * flat_speed * bob_mult
		
		var step_pulse = abs(sin(bob_timer * 0.5))
		if step_pulse > 0.92 and prev_step_wave <= 0.92:
			play_footstep(is_sprinting)
		prev_step_wave = step_pulse
		
		cam.position.y = lerp(cam.position.y, -step_pulse * cam_amp, 12.0 * delta)
		cam.position.x = lerp(cam.position.x, sin(bob_timer * 0.5) * cam_amp * 0.25, 12.0 * delta)
		
		# Едва заметное покачивание самого оружия в руках (убран эффект Майнкрафта)
		var gun_amp = 0.003 if is_aiming else (0.008 if is_sprinting else 0.004)
		step_offset.y = -step_pulse * gun_amp
		step_offset.x = -sin(bob_timer * 0.5) * (gun_amp * 0.5)
		
		if not is_reloading and not is_shooting:
			play_anim(anim_idle)
	else:
		prev_step_wave = 0.0
		bob_timer += delta * 1.2
		# В воздухе и в покое оружие и камера стоят максимально стабильно
		cam.position.y = lerp(cam.position.y, sin(bob_timer) * 0.004, 8.0 * delta)
		cam.position.x = lerp(cam.position.x, cos(bob_timer * 0.7) * 0.003, 8.0 * delta)
		if not is_reloading and not is_shooting:
			play_anim(anim_idle)

	# Плавная, тяжёлая инерция оружия в руках
	arms.position = arms.position.lerp(target_pos + step_offset, 10.0 * delta)
	arms.rotation_degrees = arms.rotation_degrees.lerp(target_rot, 10.0 * delta)
	var target_fov = 88.0 if is_aiming else 100.0
	cam.fov = lerpf(cam.fov, target_fov, 10.0 * delta)


	# Плавное переключение дневного и ночного леса + приглушение внутри ангара
	var is_night = false
	if env_node and "time_of_day" in env_node:
		var t = env_node.time_of_day
		is_night = (t >= 0.76 or t <= 0.26)
		
	var is_indoors = (indoor_zone != null and indoor_zone.overlaps_body(self))
	
	# Плавно убираем туман внутри здания и возвращаем на улице
	# Плавно убираем туман внутри здания (0.0) и возвращаем на улице (0.2)
	if env_node and env_node.environment:
		var env_res = env_node.environment
		if env_res.fog_enabled:
			var target_fog = 0.0 if is_indoors else 0.2
			env_res.fog_density = lerpf(env_res.fog_density, target_fog, 3.5 * delta)
		if env_res.volumetric_fog_enabled:
			var target_vol_fog = 0.0 if is_indoors else 0.2
			env_res.volumetric_fog_density = lerpf(env_res.volumetric_fog_density, target_vol_fog, 3.5 * delta)

	var indoor_offset = -13.0 if is_indoors else 0.0
	
	if sfx_day_amb and sfx_day_amb.stream:
		var target_day_db = (-45.0 if is_night else -10.0) + indoor_offset
		sfx_day_amb.volume_db = lerpf(sfx_day_amb.volume_db, target_day_db, 1.5 * delta)
		
	if sfx_night_amb and sfx_night_amb.stream:
		var target_night_db = (-8.0 if is_night else -45.0) + indoor_offset
		sfx_night_amb.volume_db = lerpf(sfx_night_amb.volume_db, target_night_db, 1.5 * delta)

	
	# Тактические наклоны на Q и E
	var lean_dir = 0.0
	if not is_checking_ammo:
		if Input.is_key_pressed(KEY_Q):
			lean_dir -= 1.0
		if Input.is_key_pressed(KEY_E):
			lean_dir += 1.0
	
	current_lean = lerpf(current_lean, lean_dir, 8.0 * delta)
	head.position.x = head_base_pos.x + current_lean * 0.32
	head.position.y = head_base_pos.y - abs(current_lean) * 0.06
	
	cam.rotation.z = lerp(cam.rotation.z, -move_x * 0.035 - current_lean * 0.26, 8.0 * delta)
	hand.rotation.z = lerp(hand.rotation.z, target_hand_roll - move_x * 0.03 - current_lean * 0.15, 10.0 * delta)
	
	move_and_slide()
	
var pause_panel : PanelContainer = null
var fps_label : Label = null
var show_fps : bool = true


func toggle_pause_menu():
	var canvas = get_parent().find_child("CanvasLayer", true, false)
	if not canvas:
		return

	if not pause_panel:
		create_pause_menu(canvas)

	var will_pause = not get_tree().paused
	get_tree().paused = will_pause
	pause_panel.visible = will_pause
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if will_pause else Input.MOUSE_MODE_CAPTURED

func create_pause_menu(canvas: Node):
	# 1. Счётчик FPS в стиле HUD нагрудной камеры Bodycam
	if not fps_label:
		fps_label = Label.new()
		fps_label.name = "FPSCounter"
		fps_label.process_mode = Node.PROCESS_MODE_ALWAYS
		fps_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		fps_label.offset_left = -160
		fps_label.offset_right = -24
		fps_label.offset_top = 18
		fps_label.offset_bottom = 46
		fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		fps_label.add_theme_color_override("font_color", Color(0.32, 0.92, 0.48, 0.85))
		fps_label.add_theme_font_size_override("font_size", 16)
		canvas.add_child(fps_label)

	# 2. Создаём общую тему в стиле тактического КПК / Bodycam
	var cam_theme = Theme.new()
	
	# Стиль кнопок и выпадающих списков (острые углы, тёмный фон, зелёная обводка при наведении)
	var btn_normal = StyleBoxFlat.new()
	btn_normal.bg_color = Color(0.06, 0.09, 0.07, 0.95)
	btn_normal.border_color = Color(0.22, 0.55, 0.34, 0.75)
	btn_normal.set_border_width_all(1)
	btn_normal.set_corner_radius_all(2)
	btn_normal.content_margin_left = 12
	btn_normal.content_margin_right = 12
	btn_normal.content_margin_top = 8
	btn_normal.content_margin_bottom = 8

	var btn_hover = StyleBoxFlat.new()
	btn_hover.bg_color = Color(0.12, 0.25, 0.16, 0.98)
	btn_hover.border_color = Color(0.35, 0.95, 0.52, 1.0)
	btn_hover.set_border_width_all(2)
	btn_hover.set_corner_radius_all(2)
	btn_hover.content_margin_left = 12
	btn_hover.content_margin_right = 12
	btn_hover.content_margin_top = 8
	btn_hover.content_margin_bottom = 8

	cam_theme.set_stylebox("normal", "Button", btn_normal)
	cam_theme.set_stylebox("hover", "Button", btn_hover)
	cam_theme.set_stylebox("pressed", "Button", btn_hover)
	cam_theme.set_stylebox("focus", "Button", btn_hover)
	cam_theme.set_color("font_color", "Button", Color(0.82, 0.95, 0.85))
	cam_theme.set_color("font_hover_color", "Button", Color(0.45, 1.0, 0.6))

	cam_theme.set_stylebox("normal", "OptionButton", btn_normal)
	cam_theme.set_stylebox("hover", "OptionButton", btn_hover)
	cam_theme.set_stylebox("pressed", "OptionButton", btn_hover)
	cam_theme.set_color("font_color", "OptionButton", Color(0.82, 0.95, 0.85))

	# Стиль ползунков (HSlider)
	var slider_bg = StyleBoxFlat.new()
	slider_bg.bg_color = Color(0.08, 0.12, 0.09, 1.0)
	slider_bg.border_color = Color(0.22, 0.55, 0.34, 0.6)
	slider_bg.set_border_width_all(1)
	slider_bg.content_margin_top = 4
	slider_bg.content_margin_bottom = 4

	var slider_fill = StyleBoxFlat.new()
	slider_fill.bg_color = Color(0.28, 0.85, 0.45, 0.9)
	slider_fill.content_margin_top = 4
	slider_fill.content_margin_bottom = 4

	cam_theme.set_stylebox("slider", "HSlider", slider_bg)
	cam_theme.set_stylebox("grabber_area", "HSlider", slider_fill)
	cam_theme.set_stylebox("grabber_area_highlight", "HSlider", slider_fill)
	cam_theme.set_color("font_color", "Label", Color(0.75, 0.88, 0.78))
	cam_theme.set_color("font_color", "CheckButton", Color(0.82, 0.95, 0.85))

	# 3. Главное окно терминала паузы
	pause_panel = PanelContainer.new()
	pause_panel.name = "PauseMenu"
	pause_panel.theme = cam_theme
	pause_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	pause_panel.offset_left = -245
	pause_panel.offset_right = 245
	pause_panel.offset_top = -295
	pause_panel.offset_bottom = 295

	var panel_style = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.03, 0.045, 0.035, 0.94)
	panel_style.border_color = Color(0.28, 0.82, 0.45, 0.85)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(3)
	panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.85)
	panel_style.shadow_size = 20
	panel_style.content_margin_left = 26
	panel_style.content_margin_right = 26
	panel_style.content_margin_top = 20
	panel_style.content_margin_bottom = 20
	pause_panel.add_theme_stylebox_override("panel", panel_style)

	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	pause_panel.add_child(vbox)

	# Шапка в стиле записи нагрудной камеры
	var rec_tag = Label.new()
	rec_tag.text = "[ REC • ПАУЗА ЗАПИСИ ]  //  AXON-BODY 3"
	rec_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rec_tag.add_theme_color_override("font_color", Color(0.95, 0.28, 0.25, 0.9))
	rec_tag.add_theme_font_size_override("font_size", 13)
	vbox.add_child(rec_tag)

	var title = Label.new()
	title.text = "КОНФИГУРАЦИЯ ТЕРМИНАЛА"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color(0.35, 0.96, 0.52))
	title.add_theme_font_size_override("font_size", 20)
	vbox.add_child(title)

	var sep1 = HSeparator.new()
	vbox.add_child(sep1)

	# Чувствительность мыши
	var sens_lbl = Label.new()
	sens_lbl.text = "▸ ЧУВСТВИТЕЛЬНОСТЬ ОПТИКИ: " + str(snapped(sens * 1000.0, 0.1))
	sens_lbl.add_theme_font_size_override("font_size", 14)
	vbox.add_child(sens_lbl)

	var sens_slider = HSlider.new()
	sens_slider.min_value = 0.0005
	sens_slider.max_value = 0.006
	sens_slider.step = 0.0001
	sens_slider.value = sens
	sens_slider.value_changed.connect(func(val):
		sens = val
		sens_lbl.text = "▸ ЧУВСТВИТЕЛЬНОСТЬ ОПТИКИ: " + str(snapped(val * 1000.0, 0.1))
	)
	vbox.add_child(sens_slider)

	# Громкость звука
	var vol_lbl = Label.new()
	vol_lbl.text = "▸ УРОВЕНЬ АУДИОКАНАЛА: 100%"
	vol_lbl.add_theme_font_size_override("font_size", 14)
	vbox.add_child(vol_lbl)

	var vol_slider = HSlider.new()
	vol_slider.min_value = 0.0
	vol_slider.max_value = 1.2
	vol_slider.step = 0.05
	vol_slider.value = 1.0
	vol_slider.value_changed.connect(func(val):
		AudioServer.set_bus_volume_db(0, linear_to_db(val))
		vol_lbl.text = "▸ УРОВЕНЬ АУДИОКАНАЛА: " + str(int(val * 100)) + "%"
	)
	vbox.add_child(vol_slider)

	# Разрешение экрана
	var res_lbl = Label.new()
	res_lbl.text = "▸ РАЗРЕШЕНИЕ МАТРИЦЫ:"
	res_lbl.add_theme_font_size_override("font_size", 14)
	vbox.add_child(res_lbl)

	var resolutions : Array[Vector2i] = [
		Vector2i(1280, 720),
		Vector2i(1600, 900),
		Vector2i(1920, 1080),
		Vector2i(2560, 1080),
		Vector2i(2560, 1440),
		Vector2i(3440, 1440)
	]

	var res_btn = OptionButton.new()
	res_btn.add_item("1280 x 720  [16:9 HD]", 0)
	res_btn.add_item("1600 x 900  [16:9]", 1)
	res_btn.add_item("1920 x 1080 [16:9 FULL HD]", 2)
	res_btn.add_item("2560 x 1080 [21:9 ULTRAWIDE]", 3)
	res_btn.add_item("2560 x 1440 [16:9 2K QHD]", 4)
	res_btn.add_item("3440 x 1440 [21:9 ULTRAWIDE 2K]", 5)
	res_btn.selected = 2
	res_btn.item_selected.connect(func(idx):
		var target_res = resolutions[idx]
		DisplayServer.window_set_size(target_res)
		if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
			var screen_center = DisplayServer.screen_get_position() + DisplayServer.screen_get_size() / 2
			DisplayServer.window_set_position(screen_center - target_res / 2)
	)
	vbox.add_child(res_btn)

	# Полноэкранный режим
	var fs_check = CheckButton.new()
	fs_check.text = "ПОЛНОЭКРАННЫЙ РЕЖИМ"
	fs_check.button_pressed = (DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN or DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	fs_check.toggled.connect(func(pressed):
		if pressed:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var cur_res = resolutions[res_btn.selected]
			DisplayServer.window_set_size(cur_res)
			var screen_center = DisplayServer.screen_get_position() + DisplayServer.screen_get_size() / 2
			DisplayServer.window_set_position(screen_center - cur_res / 2)
	)
	vbox.add_child(fs_check)

	# Качество графики
	var gfx_lbl = Label.new()
	gfx_lbl.text = "▸ ПРЕСЕТ ОБРАБОТКИ КАДРА:"
	gfx_lbl.add_theme_font_size_override("font_size", 14)
	vbox.add_child(gfx_lbl)

	var gfx_btn = OptionButton.new()
	gfx_btn.add_item("НИЗКИЙ [МАКС. FPS]", 0)
	gfx_btn.add_item("СРЕДНИЙ [БАЛАНС]", 1)
	gfx_btn.add_item("ВЫСОКИЙ [УЛЬТРА]", 2)
	gfx_btn.selected = 0
	gfx_btn.item_selected.connect(func(idx):
		var vp = get_viewport()
		if idx == 0:
			vp.msaa_3d = Viewport.MSAA_DISABLED
			RenderingServer.directional_shadow_atlas_set_size(1024, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
			if cam: cam.far = 20.0
		elif idx == 1:
			vp.msaa_3d = Viewport.MSAA_2X
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
			if cam: cam.far = 28.0
		else:
			vp.msaa_3d = Viewport.MSAA_4X
			RenderingServer.directional_shadow_atlas_set_size(4096, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
			if cam: cam.far = 40.0
	)
	vbox.add_child(gfx_btn)

	# Показ счётчика FPS
	var fps_check = CheckButton.new()
	fps_check.text = "ТЕЛЕМЕТРИЯ FPS В УГЛУ"
	fps_check.button_pressed = show_fps
	fps_check.toggled.connect(func(pressed):
		show_fps = pressed
	)
	vbox.add_child(fps_check)

	var sep2 = HSeparator.new()
	vbox.add_child(sep2)

	# Кнопка продолжить
	var resume_btn = Button.new()
	resume_btn.text = "[ ВОЗОБНОВИТЬ СМЕНУ ]"
	resume_btn.pressed.connect(toggle_pause_menu)
	vbox.add_child(resume_btn)

	# Кнопка выхода с красным акцентом
	var quit_btn = Button.new()
	quit_btn.text = "[ ПРЕРВАТЬ СЕАНС И ВЫЙТИ ]"
	var quit_hover = btn_hover.duplicate()
	quit_hover.bg_color = Color(0.28, 0.08, 0.08, 0.98)
	quit_hover.border_color = Color(0.95, 0.3, 0.3, 1.0)
	quit_btn.add_theme_stylebox_override("hover", quit_hover)
	quit_btn.pressed.connect(func(): get_tree().quit())
	vbox.add_child(quit_btn)

	canvas.add_child(pause_panel)


@onready var hud = get_parent().get_node("CanvasLayer")
var shift
var radio_busy := false
var messages := []
var cold := 0.0
var fear := 0.0

func begin_interaction(key):
	return not get_tree().paused and shift != null and shift.begin(key)

func startle(amount: float):
	fear = amount
	cam.rotation.z += amount * 0.06

func knock(day: int, last: bool):
	var sound := AudioStreamPlayer.new()
	sound.stream = sfx_step.stream if last else sfx_empty.stream
	sound.pitch_scale = 0.6 if last else (1.6 if day == 1 else 0.85)
	sound.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(sound)
	sound.finished.connect(sound.queue_free)
	if sound.stream:
		sound.play()
	else:
		sound.queue_free()
