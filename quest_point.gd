extends Area3D

@export var prompt_text : String = "[F] Осмотреть фотоловушку"
@export var next_day : int = 1
@export_multiline var next_quest_text : String = "Показалось...\nВернись в ангар и ложись спать"
@export var next_target_name : String = "BedPoint"

var player_in_zone : bool = false
var completed : bool = false
var waiting_photo_close : bool = false

@onready var player = get_parent().find_child("Player", true, false)

func _ready():
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body):
	if completed:
		return
	if body == player:
		player_in_zone = true
		if player.prompt_label:
			player.prompt_label.text = prompt_text
			player.prompt_label.visible = true

func _on_body_exited(body):
	if body == player:
		player_in_zone = false
		if player.prompt_label:
			player.prompt_label.visible = false

func _unhandled_input(event):
	if completed or not player_in_zone:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_F:
		completed = true
		if player.prompt_label:
			player.prompt_label.visible = false
			
		var photo = get_parent().find_child("PhotoViewer", true, false)
		if photo:
			photo.visible = true
			waiting_photo_close = true
			
		var marker = find_child("MarkerMesh", true, false)
		if marker:
			marker.visible = false
			
		get_viewport().set_input_as_handled()

func _process(_delta):
	if waiting_photo_close:
		var photo = get_parent().find_child("PhotoViewer", true, false)
		if photo and not photo.visible:
			waiting_photo_close = false
			var deer = get_parent().find_child("ForestDeer", true, false)
			if deer and deer.has_method("trigger_deer_watch"):
				deer.trigger_deer_watch()
			player.set_quest(next_day, next_quest_text, next_target_name)
			
			# Задание выполнено — солнце начинает опускаться в вечерний закат!
			var env = get_parent().find_child("WorldEnvironment", true, false)
			if env and "auto_time" in env:
				env.time_of_day = 0.68
				env.auto_time = true
