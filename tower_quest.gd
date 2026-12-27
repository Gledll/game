extends "res://post_point.gd"

var completed : bool = false
var last_inspection := 0

func interact():
	if player.quest_target != self or last_inspection == player.current_day:
		return
	last_inspection = player.current_day
	completed = true
	player.shift.inspect_tower()

# Азимут, а не точка в пространстве — огонь может быть за деревьями
# или гораздо ниже площадки наблюдателя.
func home_bearing(home: Node3D) -> float:
	var sight: Vector3 = -player.cam.global_basis.z
	var direction: Vector3 = home.global_position - player.global_position
	sight.y = 0.0
	direction.y = 0.0
	if direction.length_squared() < 0.25:
		return 0.0
	return sight.normalized().signed_angle_to(direction.normalized(), Vector3.UP)
