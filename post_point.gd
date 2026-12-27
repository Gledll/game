extends Area3D

# Доступность действия меняется и тогда, когда человек уже стоит у предмета.
var player_in_zone: bool = false
@onready var player = get_parent().find_child("Player", true, false)

func _ready():
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)

func _on_body_entered(body):
	if body == player:
		player_in_zone = true

func _on_body_exited(body):
	if body == player:
		player_in_zone = false

func _unhandled_input(event):
	# Одинаковое решение при любом порядке обхода узлов в сцене.
	if player_in_zone and player and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F and player.begin_interaction(KEY_F):
			get_viewport().set_input_as_handled()
