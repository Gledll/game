extends "res://post_point.gd"

var taken : bool = false
var sealed := false

func interact():
	if player.quest_target != self:
		return
	if not taken and player.current_day == 2:
		taken = true
		player.equip_gun()
		var display_gun = find_child("DisplayGun", true, false)
		if display_gun:
			display_gun.visible = false
	else:
		sealed = not sealed
	player.shift.check_locker()
