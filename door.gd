extends Node3D

var target_y : float = 0.0
var open_angle : float = 80.0 # Угол открытия (не задевает стены)

@onready var area = $Area3D
@onready var door_mesh = $CSGBox3D

func _ready():
	area.body_entered.connect(_on_body_entered)

func _on_body_entered(body):
	if body.name == "Player" or body.name.begins_with("Monster"):
		# Направление от игрока к самой створке двери
		var push_dir = (door_mesh.global_position - body.global_position).normalized()
		# Вектор от петли к центру двери
		var hinge_to_door = (door_mesh.global_position - global_position).normalized()
		
		# Определяем, в какую сторону крутить дверь ОТ игрока
		var cross_y = hinge_to_door.cross(push_dir).y
		var sign_dir = 1.0 if cross_y > 0 else -1.0
		
		target_y = sign_dir * open_angle
		
		await get_tree().create_timer(1.5).timeout
		target_y = 0.0

func _process(delta):
	rotation_degrees.y = lerpf(rotation_degrees.y, target_y, 8.0 * delta)
