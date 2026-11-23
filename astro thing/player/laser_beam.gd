extends Node2D

var owner_player_id := -1

@onready var hit_area: Area2D = $Area2D
@onready var duration: Timer = $Duration

func _ready():
	visible = false
	hit_area.monitorable = false
	hit_area.monitoring = false

func activate(player_id: int):
	owner_player_id = player_id
	visible = true
	hit_area.set_deferred("monitorable", true)
	hit_area.set_deferred("monitoring", true)
	duration.start()

func deactivate():
	visible = false
	hit_area.set_deferred("monitorable", false)
	hit_area.set_deferred("monitoring", false)
	duration.stop()

func _physics_process(_delta: float):
	if !multiplayer.is_server() || !hit_area.monitoring:
		return
	for area in hit_area.get_overlapping_areas():
		var target = area.get_parent()
		if target == get_parent() || !target.has_method("receive_hit"):
			continue
		target.call("receive_hit", owner_player_id)

func _on_area_2d_body_shape_entered(body_rid: RID, body: Node2D, _body_shape_index: int, _local_shape_index: int):
	if !multiplayer.is_server():
		return
	var tile_layer = body as TileMapLayer
	var level = get_tree().current_scene
	if tile_layer == null || tile_layer != level.get_node_or_null("TileMapLayer"):
		return
	if !level.has_method("destroy_breakable_tile"):
		return

	var coords = tile_layer.get_coords_for_body_rid(body_rid)
	if multiplayer.multiplayer_peer == null:
		level.call("destroy_breakable_tile", coords)
	else:
		level.rpc("destroy_breakable_tile", coords)
