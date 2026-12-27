extends "res://post_point.gd"

@export var prompt_text : String = "[F] Осмотреть фотоловушку"
@export var next_day : int = 1
@export_multiline var next_quest_text : String = "До сумерек ещё успею.\nВернуться к печке"
@export var next_target_name : String = "BedPoint"

var completed : bool = false
var waiting_photo_close : bool = false

func interact():
	if completed or player.quest_target != self:
		return
	completed = true
	var marker = find_child("MarkerMesh", true, false)
	if marker:
		marker.visible = false
	player.open_photo()
	waiting_photo_close = true

func _process(_delta):
	if not waiting_photo_close or player.photo_is_open or player.photo_closing:
		return
	waiting_photo_close = false
	var deer = get_parent().find_child("ForestDeer", true, false)
	if deer and deer.has_method("trigger_deer_watch"):
		deer.trigger_deer_watch()
	if name == &"QuestPoint_1":
		player.shift.photo_read()
	else:
		player.set_quest(next_day, next_quest_text, next_target_name)
