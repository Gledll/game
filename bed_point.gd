extends "res://post_point.gd"

var is_sleeping_here := false

func start_sleep_cinematic():
	is_sleeping_here = true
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

	player.shift.next_morning()
	await get_tree().create_timer(2.2, false).timeout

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
	
	player.shift.wake()
