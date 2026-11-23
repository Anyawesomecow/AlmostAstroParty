extends Area2D

var collected := false

func _ready():
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D):
	if !multiplayer.is_server() || collected || !body.has_method("arm_powerup") || body.get("dead"):
		return

	collected = true
	body.rpc("arm_powerup", scene_file_path)
	rpc("consume")

func use(_player: Node) -> void:
	push_error("Powerup subclasses must implement use(player).")

@rpc("authority", "call_local", "reliable")
func consume():
	queue_free()
