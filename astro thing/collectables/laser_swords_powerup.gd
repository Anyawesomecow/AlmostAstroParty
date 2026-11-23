extends "res://collectables/powerup.gd"

func use(player: Node) -> void:
	player.rpc("activate_laser_swords")
