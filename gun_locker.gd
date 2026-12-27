extends Area3D

var player_in_zone : bool = false
var taken : bool = false

@onready var player = get_parent().find_child("Player", true, false)

func _ready():
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body):
	if taken:
		return
	if body == player and player.quest_target == self:
		player_in_zone = true
		if player.prompt_label:
			player.prompt_label.text = "[F] Взять дробовик 12-го калибра"
			player.prompt_label.visible = true

func _on_body_exited(body):
	if body == player:
		player_in_zone = false
		if player.prompt_label:
			player.prompt_label.visible = false

func _unhandled_input(event):
	if taken or not player_in_zone:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F:
		taken = true
		if player.prompt_label:
			player.prompt_label.visible = false
			
		# Выдаём дробовик игроку и прячем модель в шкафу
		if player.has_method("equip_gun"):
			player.equip_gun()
		var display_gun = find_child("DisplayGun", true, false)
		if display_gun:
			display_gun.visible = false
			
		# Ставим следующую задачу Дня 2 — идти к северной вышке!
		player.set_quest(2, "День 2: Проверь датчик\nна северной вышке", "QuestPoint_2")
		get_viewport().set_input_as_handled()
