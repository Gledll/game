extends Node3D

var is_staring : bool = false
var is_running_away : bool = false
var phase_timer : float = 0.0

@onready var player : Node3D = get_parent().find_child("Player", true, false)
@onready var bush_sfx : AudioStreamPlayer3D = find_child("BushSound", true, false)

func _ready():
	visible = false

func trigger_deer_watch():
	visible = true
	is_staring = true
	phase_timer = 2.2 # Олень 2.2 секунды стоит и смотрит прямо на тебя
	
	if bush_sfx and bush_sfx.stream:
		bush_sfx.play()
		
	if is_instance_valid(player):
		look_at(Vector3(player.global_position.x, global_position.y, player.global_position.z), Vector3.UP)
		rotate_y(PI)
		if "look_lock_target" in player:
			player.look_lock_target = self

func _process(delta):
	if not is_instance_valid(player):
		return

	if is_staring:
		phase_timer -= delta
		if phase_timer <= 0.0:
			is_staring = false
			is_running_away = true
			phase_timer = 4.5
			if bush_sfx and bush_sfx.stream:
				bush_sfx.pitch_scale = 1.15
				bush_sfx.play()

	elif is_running_away:
		phase_timer -= delta
		var away_dir = (global_position - player.global_position)
		away_dir.y = 0.0
		away_dir = away_dir.normalized()
		
		var target_yaw = atan2(away_dir.x, away_dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 4.0 * delta)
		# Спокойная, естественная скорость бега сквозь чащу (2.4 м/с)
		global_position.x += away_dir.x * 2.4 * delta
		global_position.z += away_dir.z * 2.4 * delta
		
		if phase_timer <= 3.3 and "look_lock_target" in player and player.look_lock_target == self:
			player.look_lock_target = null
			
		if phase_timer <= 0.0:
			queue_free()
