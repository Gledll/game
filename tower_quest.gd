extends Area3D

var player_in_zone : bool = false
var completed : bool = false

@onready var player = get_parent().find_child("Player", true, false)

func _ready():
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body):
	if completed:
		return
	if body == player and player.quest_target == self:
		player_in_zone = true
		if player.prompt_label:
			player.prompt_label.text = "[F] Осмотреть датчик вышки"
			player.prompt_label.visible = true

func _on_body_exited(body):
	if body == player:
		player_in_zone = false
		if player.prompt_label:
			player.prompt_label.visible = false

func _unhandled_input(event):
	if completed or not player_in_zone:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F:
		completed = true
		if player.prompt_label:
			player.prompt_label.visible = false
			
		# Запускаем скрытое преследование на всю обратную дорогу!
		var watcher = get_parent().find_child("ForestWatcher", true, false)
		if watcher and watcher.has_method("spawn_watcher"):
			watcher.spawn_watcher()
			
		# Сразу отправляем игрока обратно в ангар и запускаем закат
		player.set_quest(2, "Датчик вырван с корнем...\nВернись в ангар до темноты!", "StovePoint")
		var env = get_parent().find_child("WorldEnvironment", true, false)
		if env and "auto_time" in env:
			env.time_of_day = 0.68
			env.auto_time = true
			
		get_viewport().set_input_as_handled()
