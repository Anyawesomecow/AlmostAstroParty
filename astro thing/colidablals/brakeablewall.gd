extends Node2D


# Called when the node enters the scene tree for the first time.
func _ready():
	pass # Replace with function body.



func _on_hitbox_area_entered(_area):
	if multiplayer.is_server() and !is_queued_for_deletion():
		call_deferred("queue_free")
