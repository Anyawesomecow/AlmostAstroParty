extends Node2D

const BOOST_SPEED_MULTIPLIER := 1.6
const BOOST_INITIAL_SPEED := 360.0

@onready var player: CharacterBody2D = get_parent() as CharacterBody2D
@onready var left_sword: Area2D = $LeftSword
@onready var right_sword: Area2D = $RightSword
@onready var boost_duration: Timer = $BoostDuration

var owner_player_id := -1
var left_active := false
var right_active := false
var boost_active := false
var base_speed := 0.0

func _ready():
	_set_sword_active("LeftSword", false)
	_set_sword_active("RightSword", false)

func activate(player_id: int):
	owner_player_id = player_id
	_set_sword_active("LeftSword", true)
	_set_sword_active("RightSword", true)
	if !boost_active:
		base_speed = float(player.speed)
	boost_active = true
	player.speed = base_speed * BOOST_SPEED_MULTIPLIER
	player.velocity = Vector2.RIGHT.rotated(player.global_rotation) * BOOST_INITIAL_SPEED
	boost_duration.start()

func deactivate():
	_set_sword_active("LeftSword", false)
	_set_sword_active("RightSword", false)
	boost_duration.stop()
	_finish_speed_boost()

func _set_sword_active(sword_name: String, active: bool):
	var sword: Area2D
	match sword_name:
		"LeftSword":
			sword = left_sword
			left_active = active
		"RightSword":
			sword = right_sword
			right_active = active
		_:
			return
	sword.visible = active
	sword.set_deferred("monitoring", active)
	sword.set_deferred("monitorable", active)

func _physics_process(_delta: float):
	if !multiplayer.is_server() || player.dead:
		return
	_check_sword_hit(left_sword, left_active)
	_check_sword_hit(right_sword, right_active)

func _check_sword_hit(sword: Area2D, active: bool):
	if !active || !sword.monitoring:
		return
	for hit_area in sword.get_overlapping_areas():
		var target = hit_area.get_parent()
		if target == player || !target.has_method("receive_hit") || target.get("dead"):
			continue
		target.call("receive_hit", owner_player_id)
		set_sword_active.rpc(sword.name, false)
		return

@rpc("authority", "call_local", "reliable")
func set_sword_active(sword_name: String, active: bool):
	_set_sword_active(sword_name, active)

func _on_left_sword_body_shape_entered(body_rid: RID, body: Node2D, _body_shape_index: int, _local_shape_index: int):
	_handle_sword_body_hit("LeftSword", body_rid, body)

func _on_right_sword_body_shape_entered(body_rid: RID, body: Node2D, _body_shape_index: int, _local_shape_index: int):
	_handle_sword_body_hit("RightSword", body_rid, body)

func _handle_sword_body_hit(sword_name: String, body_rid: RID, body: Node2D):
	if !multiplayer.is_server():
		return
	if (sword_name == "LeftSword" && !left_active) || (sword_name == "RightSword" && !right_active):
		return

	if body is TileMapLayer:
		var level = get_tree().current_scene
		if body != level.get_node_or_null("TileMapLayer") || !level.has_method("destroy_breakable_tile"):
			return
		var coords = (body as TileMapLayer).get_coords_for_body_rid(body_rid)
		if multiplayer.multiplayer_peer == null:
			level.call("destroy_breakable_tile", coords)
		else:
			level.rpc("destroy_breakable_tile", coords)
	elif !(body is StaticBody2D):
		return

	set_sword_active.rpc(sword_name, false)

func _on_boost_duration_timeout():
	_finish_speed_boost()

func _finish_speed_boost():
	if !boost_active:
		return
	player.speed = base_speed
	boost_active = false
