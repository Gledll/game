extends Area3D

var player_in_zone : bool = false
var is_sleeping_here : bool = false

@onready var player = get_parent().find_child("Player", true, false)
@onready var env = get_parent().find_child("WorldEnvironment", true, false)

func _ready():
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body):
	if body == player and not is_sleeping_here and player.quest_target == self:
		player_in_zone = true
		if player.prompt_label:
			player.prompt_label.text = "[F] Лечь спать"
			player.prompt_label.visible = true

func _on_body_exited(body):
	if body == player:
		player_in_zone = false
		if player.prompt_label:
			player.prompt_label.visible = false

func _unhandled_input(event):
	if is_sleeping_here or not player_in_zone:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F:
		is_sleeping_here = true
		if player.prompt_label:
			player.prompt_label.visible = false
		get_viewport().set_input_as_handled()
		start_sleep_cinematic()

func start_sleep_cinematic():
	if "is_sleeping" in player:
		player.is_sleeping = true
	if player.has_method("close_pda"):
		player.close_pda()

	player.set_physics_process(false)
	player.velocity = Vector3.ZERO

	var canvas = get_parent().find_child("CanvasLayer", true, false)
	var vp_size = get_viewport().get_visible_rect().size
	var half_h = vp_size.y * 0.52

	var top_lid = ColorRect.new()
	top_lid.color = Color.BLACK
	top_lid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_lid.size = Vector2(vp_size.x + 20, half_h)
	top_lid.position = Vector2(-10, -half_h)

	var bot_lid = ColorRect.new()
	bot_lid.color = Color.BLACK
	bot_lid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_lid.size = Vector2(vp_size.x + 20, half_h)
	bot_lid.position = Vector2(-10, vp_size.y)

	if canvas:
		canvas.add_child(top_lid)
		canvas.add_child(bot_lid)

	var head : Node3D = player.find_child("Head", true, false)
	var hand : Node3D = player.find_child("Hand", true, false)
	var sleep_spot : Node3D = find_child("SleepSpot", true, false)
	
	var orig_head_y = head.position.y if head else 1.65
	var orig_hand_y = hand.position.y if hand else 0.0
	var stand_pos = player.global_position
	var forward_shift = -player.global_transform.basis.z * 0.65
	var bed_pos = (sleep_spot.global_position if sleep_spot else (stand_pos + Vector3(0, 0.35, 0))) + forward_shift

	# 1. Прячем оружие (опускаем руки вниз) и ложимся головой на бок (72° завал на подушку)
	var tw1 = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if hand:
		tw1.tween_property(hand, "position:y", orig_hand_y - 0.5, 0.5)
	tw1.tween_property(player, "global_position", bed_pos, 1.3)
	if head:
		tw1.tween_property(head, "position:y", orig_head_y - 0.95, 1.3)
		tw1.tween_property(head, "rotation_degrees:z", 72.0, 1.3) # Завал головы на бок на подушку
		tw1.tween_property(head, "rotation_degrees:x", -6.0, 1.3)
	tw1.tween_property(top_lid, "position:y", -half_h * 0.25, 1.2)
	tw1.tween_property(bot_lid, "position:y", vp_size.y - half_h * 0.75, 1.2)
	await tw1.finished

	if hand:
		hand.visible = false # Полностью скрываем дробовик во сне

	# 2. Полудрёма и полное закрытие глаз
	var tw2 = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw2.tween_property(top_lid, "position:y", -half_h * 0.45, 0.35)
	tw2.tween_property(bot_lid, "position:y", vp_size.y - half_h * 0.55, 0.35)
	await tw2.finished

	var tw3 = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw3.tween_property(top_lid, "position:y", 0.0, 0.65)
	tw3.tween_property(bot_lid, "position:y", vp_size.y - half_h, 0.65)
	await tw3.finished

	# 3. Утро Дня 2, печь тухнет
	if env and "time_of_day" in env:
		env.time_of_day = 0.38
		env.auto_time = false
		env.day_duration_sec = 180.0

	var stove = get_parent().find_child("StovePoint", true, false)
	if stove:
		if "is_lit" in stove:
			stove.is_lit = false
		var fl = stove.find_child("FireLight", true, false)
		var fs = stove.find_child("FireSound", true, false)
		if fl: fl.visible = false
		if fs: fs.stop()

	player.set_quest(2, "День 2: Возьми дробовик\nиз оружейного шкафа", "GunLocker")
	await get_tree().create_timer(2.2).timeout

	# 4. Утреннее пробуждение: открываем веки, встаём на ноги и достаём оружие обратно
	if hand:
		hand.visible = true
	var tw4 = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw4.tween_property(player, "global_position", stand_pos, 1.3)
	tw4.tween_property(top_lid, "position:y", -half_h, 1.4)
	tw4.tween_property(bot_lid, "position:y", vp_size.y, 1.4)
	if head:
		tw4.tween_property(head, "position:y", orig_head_y, 1.3)
		tw4.tween_property(head, "rotation_degrees:z", 0.0, 1.3)
		tw4.tween_property(head, "rotation_degrees:x", 0.0, 1.3)
	if hand:
		tw4.tween_property(hand, "position:y", orig_hand_y, 1.1)
	await tw4.finished

	top_lid.queue_free()
	bot_lid.queue_free()
	player.set_physics_process(true)
	if "is_sleeping" in player:
		player.is_sleeping = false
	is_sleeping_here = false
	
	if player.has_method("play_radio_message"):
		var lines : Array[String] = [
			"Андрей, подъём! Слышишь меня? Приём!",
			"Ночью снова сработала сигнализация, теперь уже на северной вышке. Наверное, браконьеры забрели.",
			"Сходи проверь периметр, пока светло. И ружьё с собой возьми, на всякий случай. Конец связи."
		]
		var clips : Array[AudioStream] = [
			preload("res://res/sound/radio/d2_1.mp3"),
			preload("res://res/sound/radio/d2_2.mp3"),
			preload("res://res/sound/radio/d2_3.mp3")
		]
		player.play_radio_message("Диспетчер «Кордон-1»", lines, clips)
