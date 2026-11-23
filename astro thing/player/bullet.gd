extends Node2D

@export var id = -1
const SPEED = 300.0

@onready var camera: Camera2D = get_tree().current_scene.get_node_or_null("Camera2D")

func _physics_process(delta):
	if !multiplayer.is_server():
		return

	global_position += Vector2.RIGHT.rotated(global_rotation) * SPEED * delta

	if camera:
		var viewport_size = get_viewport_rect().size / camera.zoom
		var wrap_origin = camera.global_position
		if camera.anchor_mode != Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT:
			wrap_origin -= viewport_size * 0.5
		global_position = Vector2(
			wrapf(global_position.x, wrap_origin.x, wrap_origin.x + viewport_size.x),
			wrapf(global_position.y, wrap_origin.y, wrap_origin.y + viewport_size.y)
		)

func _on_area_2d_area_entered(_area):
	_remove_on_server()

func _on_area_2d_body_shape_entered(body_rid: RID, body: Node2D, _body_shape_index: int, _local_shape_index: int):
	if !multiplayer.is_server():
		return
	var tile_layer = body as TileMapLayer
	var level = get_tree().current_scene
	if tile_layer != null && tile_layer == level.get_node_or_null("TileMapLayer") \
	&& level.has_method("destroy_breakable_tile"):
		var coords = tile_layer.get_coords_for_body_rid(body_rid)
		if multiplayer.multiplayer_peer == null:
			level.call("destroy_breakable_tile", coords)
		else:
			level.rpc("destroy_breakable_tile", coords)
	_remove_on_server()

func _remove_on_server():
	if multiplayer.is_server() and !is_queued_for_deletion():
		call_deferred("queue_free")
