extends Node2D


@onready var bullet = preload("res://player/bullet.tscn")
@onready var Player = preload("res://player/player.tscn")
@onready var breakableWall = preload("res://colidablals/brakeablewall.tscn")
@onready var leval = $"."

const BREAKABLE_TILE_SOURCE_ID = 4
const BREAKABLE_TILE_ATLAS_COORDS = Vector2i(7, 5)
const POWERUP_SCRIPT = preload("res://collectables/powerup.gd")

var dropped_powerup_count := 0

func _ready():
	Lobby.scene_loaded()

func _is_powerup(node: Node) -> bool:
	var script := node.get_script() as Script
	while script != null:
		if script == POWERUP_SCRIPT:
			return true
		script = script.get_base_script()
	return false

func drop_powerup(scene_path: String, world_position: Vector2):
	if !multiplayer.is_server():
		return
	dropped_powerup_count += 1
	if multiplayer.multiplayer_peer == null:
		spawn_dropped_powerup(scene_path, world_position, dropped_powerup_count)
	else:
		rpc("spawn_dropped_powerup", scene_path, world_position, dropped_powerup_count)

@rpc("authority", "call_local", "reliable")
func spawn_dropped_powerup(scene_path: String, world_position: Vector2, drop_id: int):
	var packed_scene := load(scene_path) as PackedScene
	if packed_scene == null:
		push_error("Could not load dropped power-up scene: {path}".format({"path": scene_path}))
		return
	var powerup = packed_scene.instantiate()
	if !_is_powerup(powerup):
		powerup.free()
		push_error("Dropped power-up scene must inherit Powerup: {path}".format({"path": scene_path}))
		return
	powerup.name = "DroppedPowerup_{id}".format({"id": drop_id})
	add_child(powerup)
	powerup.global_position = world_position

@rpc("authority", "call_local", "reliable")
func destroy_breakable_tile(coords: Vector2i):
	var tile_layer = get_node_or_null("TileMapLayer") as TileMapLayer
	if tile_layer == null:
		return
	if tile_layer.get_cell_source_id(coords) != BREAKABLE_TILE_SOURCE_ID:
		return
	if tile_layer.get_cell_atlas_coords(coords) != BREAKABLE_TILE_ATLAS_COORDS:
		return
	tile_layer.erase_cell(coords)
