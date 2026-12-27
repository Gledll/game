extends Area3D

var player_in_zone : bool = false
var is_lit : bool = false
var night_reached : bool = false

@onready var player = get_parent().find_child("Player", true, false)
@onready var fire_light : OmniLight3D = find_child("FireLight", true, false)
@onready var fire_sfx : AudioStreamPlayer3D = find_child("FireSound", true, false)
@onready var env = get_parent().find_child("WorldEnvironment", true, false)

func _ready():
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	# Зацикливаем звук огня: как только дорожка доиграла, запускаем заново, пока печь горит
	if fire_sfx:
		fire_sfx.finished.connect(func():
			if is_lit:
				fire_sfx.play()
		)

func _on_body_entered(body):
	if body == player and not is_lit and player.quest_target == self:
		player_in_zone = true
		if player.prompt_label:
			player.prompt_label.text = "[F] Растопить печь"
			player.prompt_label.visible = true

func _on_body_exited(body):
	if body == player:
		player_in_zone = false
		if player.prompt_label:
			player.prompt_label.visible = false

func _unhandled_input(event):
	if is_lit or not player_in_zone:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F:
		is_lit = true
		if player.prompt_label:
			player.prompt_label.visible = false
			
		if fire_light:
			fire_light.visible = true
		if fire_sfx and fire_sfx.stream:
			fire_sfx.play()
			
		if env and "day_duration_sec" in env:
			env.day_duration_sec = 70.0
			env.auto_time = true
			
		player.set_quest(1, "Печь горит.\nДождись наступления ночи", "")
		get_viewport().set_input_as_handled()

func _process(_delta):
	if not is_lit:
		return
		
	if fire_light:
		fire_light.light_energy = 2.4 + sin(Time.get_ticks_msec() * 0.015) * 0.35 + randf_range(-0.15, 0.15)
		
	# Как только наступила глубокая ночь — фиксируем время, чтобы не наступало утро без сна
	if not night_reached and env and "time_of_day" in env:
		var t = env.time_of_day
		if t >= 0.80 or t <= 0.25:
			night_reached = true
			if "auto_time" in env:
				env.auto_time = false
			player.set_quest(1, "Стемнело.\nЛожись спать до утра", "BedPoint")
