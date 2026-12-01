# handles all of the boring lobby-related networking logic
extends Node

const PORT = 27015
const MAX_CONNECTIONS = 8
const MAIN_MENU_SCENE = "res://UI/Menus/Main Menue.tscn"
const CHARACTER_SELECT_SCENE = "res://UI/Menus/charecterSelection.tscn"
const PLAYER_SCENE = preload("res://player/player.tscn")
const SPAWN_SEARCH_STEP = 16.0
const SPAWN_SEARCH_MAX_RADIUS = 256.0

const COLORS = {
	purple = {},
	green = {},
	blue = {},
	red = {}
}
# other players player info
var clients = {
}
var scene_loaded_peers = {}
var players_spawned_for_scene = false
var standings_check_pending = false
var is_dedicated_server := false

# local player info
var player_info = {"name": null, "color": "unassigned", "score": null} # RAJA MAKKE THIS WORK ILL GIVE YOU HEAD PLEAZZZZE

signal player_connected(id: int, info: Dictionary)
signal player_disconnected(id: int)
signal player_color_assigned(id: int, color: String)
signal server_closed()
signal connection_error(message: String)

func _ready():
	multiplayer.peer_connected.connect(_on_player_connected)
	multiplayer.peer_disconnected.connect(_on_player_disconnected)
	multiplayer.server_disconnected.connect(_on_server_closed)
	multiplayer.connected_to_server.connect(_on_connection_established)
	multiplayer.connection_failed.connect(_on_connection_disestablished)
	if OS.get_cmdline_user_args().has("--dedicated-server"):
		var error = start_dedicated_server()
		if error != OK:
			push_error("Could not start dedicated server: {error}".format({"error": error_string(error)}))
			get_tree().quit(1)
			return
		call_deferred("_change_scene_deferred", CHARACTER_SELECT_SCENE)

func debug(str):
	if multiplayer.multiplayer_peer == null:
		return
	var id = multiplayer.get_unique_id()
	var client = clients[id]
	print("[peer {id} - \"{name}\"] {str}".format({"id": id, "name": client.info.name, "str": str}))

func get_or_create_client(id: int):
	if clients.has(id):
		return clients[id]
	clients[id] = {}
	return clients[id]

func get_client(id: int):
	return clients.get(id)

func get_client_instance(id: int):
	var client = get_client(id)
	if !client: return null
	return client.instance

func get_client_name(client_id: int) -> String:
	var client = get_client(client_id)
	if client == null || !client.has("info") || !client.info.has("name"):
		return "unknown"
	return client.info.name
	
func get_client_color(client_id: int) -> String:
	var client = get_client(client_id)
	if client == null || !client.has("info") || !client.info.has("color"):
		return "unassigned"
	return client.info.color

func get_available_colors():
	var available_colors = COLORS.keys()
	for client_id in clients:
		var client = get_client(client_id)
		if client.has("info") && client.info.has("color"):
			available_colors.erase(client.info.color)
	return available_colors

func can_start_game():
	if !multiplayer.is_server():
		return false
	if clients.size() < 2:
		return false
	return true

func kick_client(client_id: int):
	if !multiplayer.is_server():
		return
	var peer = multiplayer.multiplayer_peer
	peer.disconnect_peer(client_id)
	clients.erase(client_id)

func start_game():
	if !can_start_game(): return
	standings_check_pending = false
	for client_id in clients:
		var client = get_client(client_id)
		if !client.has("info"):
			force_update_client.rpc(client_id, {"name": "weirdo", "color": "unassigned"})
		if client.info.color == "unassigned":
			var available_colors = get_available_colors()
			if available_colors.is_empty():
				push_warning("Out of colors, disconnecting client {name} ({id})".format({ "name": client.info.name, "id": client_id }))
				kick_client(client_id)
				continue
			client.info.color = available_colors.pick_random()
	change_scene.rpc("res://levals/leval.tscn")

@rpc("any_peer", "call_remote", "reliable")
func request_start_game():
	if !multiplayer.is_server():
		return
	var client_id = multiplayer.get_remote_sender_id()
	if !clients.has(client_id):
		return
	if !can_start_game():
		start_game_rejected.rpc_id(client_id)
		return
	start_game()

@rpc("authority", "call_remote", "reliable")
func start_game_rejected():
	connection_error.emit("At least two players must be connected before the game can start.")
	
func join_game(addr = ""):
	addr = addr.strip_edges()
	if addr.is_empty():
		connection_error.emit("Enter the server's public IP or hostname to join over the Internet.")
		return ERR_INVALID_PARAMETER
	var peer = ENetMultiplayerPeer.new()
	var error = peer.create_client(addr, PORT)
	if error:
		connection_error.emit("Could not start connection: {error}".format({"error": error_string(error)}))
		return error
	multiplayer.multiplayer_peer = peer

func _start_server_peer() -> Error:
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		return ERR_ALREADY_IN_USE
	var peer = ENetMultiplayerPeer.new()
	var error = peer.create_server(PORT, MAX_CONNECTIONS)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	return OK

func create_game() -> Error:
	var error = _start_server_peer()
	if error != OK:
		connection_error.emit("Could not host game: {error}".format({"error": error_string(error)}))
		return error

	# pid 1 is server host by default
	is_dedicated_server = false
	var client = get_or_create_client(1)
	client.info = player_info
	player_connected.emit(1, player_info)
	return OK

func start_dedicated_server() -> Error:
	var error = _start_server_peer()
	if error != OK:
		return error
	is_dedicated_server = true
	clients.clear()
	scene_loaded_peers.clear()
	players_spawned_for_scene = false
	print("Dedicated server listening on UDP port {port}".format({"port": PORT}))
	return OK

func get_lan_addresses() -> PackedStringArray:
	var addresses: PackedStringArray = []
	for address in IP.get_local_addresses():
		if _is_lan_ipv4(address):
			addresses.append(address)
	return addresses

func _is_lan_ipv4(address: String) -> bool:
	var parts = address.split(".")
	if parts.size() != 4:
		return false
	var octets: Array[int] = []
	for part in parts:
		if !part.is_valid_int():
			return false
		var octet = part.to_int()
		if octet < 0 || octet > 255:
			return false
		octets.append(octet)

	if octets[0] == 10 || octets[0] == 192 && octets[1] == 168:
		return true
	if octets[0] == 172 && octets[1] >= 16 && octets[1] <= 31:
		return true
	return octets[0] == 100 && octets[1] >= 64 && octets[1] <= 127

@rpc("authority", "call_local", "reliable")
func update_client_score(client_id: int, new_score: int):
	var client = get_client(client_id)
	if !client: return
	client.score = new_score

func check_standings():
	if !multiplayer.is_server(): return
	if standings_check_pending: return
	var standing = 0
	for client_id in clients:
		var client = get_client(client_id)
		if client:
			var instance = client.instance
			if instance:
				update_client_score.rpc(client_id, instance.score)
			if !client.get("dead"):
				standing += 1
				if standing > 1:
					return
	standings_check_pending = true
	await get_tree().create_timer(1.8).timeout
	if !multiplayer.is_server():
		standings_check_pending = false
		return
	standing = 0
	for client_id in clients:
		var client = get_client(client_id)
		if client:
			var instance = client.instance
			if instance:
				update_client_score.rpc(client_id, instance.score)
			if !client.get("dead"):
				standing += 1
				if standing > 1:
					standings_check_pending = false
					return
	change_scene.rpc("res://UI/Menus/scores.tscn")

func kill_player(id: int):
	if !multiplayer.is_server(): return
	var client = get_client(id)
	if !client: return
	client.dead = true
	check_standings()
	
func disconnect_peer():
	multiplayer.multiplayer_peer = null
	is_dedicated_server = false

func spawn_player(id: int):
	if !multiplayer.is_server(): return
	var client = get_client(id)
	if client == null: return
	var player_instance = PLAYER_SCENE.instantiate()
	player_instance.player_id = id
	player_instance.player_name = get_client_name(id)
	player_instance.color = client.info.color
	var player_ids = clients.keys()
	player_ids.sort()
	var player_index = player_ids.find(id)
	var current_scene = get_tree().get_current_scene()
	var shipspawn_node = current_scene.get_node("shipholder") as Node2D
	var spawn_position = shipspawn_node.global_position
	var camera = current_scene.get_node_or_null("Camera2D")
	if camera:
		var spawn_center = camera.global_position
		if camera.anchor_mode == Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT:
			spawn_center += get_viewport().get_visible_rect().size / 2.0
		var spawn_angle = -PI / 2.0 + TAU * player_index / player_ids.size()
		spawn_position = spawn_center + Vector2.from_angle(spawn_angle) * 48.0
	await get_tree().physics_frame
	if !clients.has(id) || get_tree().get_current_scene() != current_scene || !shipspawn_node.is_inside_tree():
		player_instance.free()
		return
	player_instance.position = shipspawn_node.to_local(
		_find_safe_spawn_position(player_instance, shipspawn_node, spawn_position)
	)
	client.instance = player_instance
	shipspawn_node.add_child(player_instance, true)

func _find_safe_spawn_position(player: CharacterBody2D, spawn_parent: Node2D, desired_position: Vector2) -> Vector2:
	var collision_shape = player.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if collision_shape == null || collision_shape.shape == null:
		push_error("Cannot find a safe spawn position without the player's collision shape.")
		return desired_position

	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = collision_shape.shape
	query.collision_mask = player.collision_mask
	query.collide_with_areas = false
	query.exclude = [player.get_rid()]
	var space_state = spawn_parent.get_world_2d().direct_space_state
	var max_steps = int(SPAWN_SEARCH_MAX_RADIUS / SPAWN_SEARCH_STEP)

	for ring in range(max_steps + 1):
		var offsets: Array[Vector2i] = []
		for y in range(-ring, ring + 1):
			for x in range(-ring, ring + 1):
				if maxi(abs(x), abs(y)) == ring:
					offsets.append(Vector2i(x, y))
		offsets.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return a.length_squared() < b.length_squared()
		)

		for offset in offsets:
			var candidate = desired_position + Vector2(offset) * SPAWN_SEARCH_STEP
			var player_transform = spawn_parent.global_transform * Transform2D(
				player.rotation,
				spawn_parent.to_local(candidate)
			)
			query.transform = player_transform * collision_shape.transform
			if space_state.intersect_shape(query, 1).is_empty():
				return candidate

	push_error("No collision-free player spawn position found within {radius} pixels.".format({
		"radius": SPAWN_SEARCH_MAX_RADIUS
	}))
	return desired_position

@rpc("authority", "call_local", "reliable")
func change_scene(path: String):
	if multiplayer.is_server():
		scene_loaded_peers.clear()
		players_spawned_for_scene = false
	call_deferred("_change_scene_deferred", path)

func _change_scene_deferred(path: String):
	var error = get_tree().change_scene_to_file(path)
	if error != OK:
		push_error("Failed to change scene to {path}: {error}".format({"path": path, "error": error}))

@rpc("authority", "call_local", "reliable")
# forcefully updates a clients info table to be correct on all clients
func force_update_client(client_id: int, info):
	var client = get_or_create_client(client_id)
	client.info = info
	if client.info.has("color"):
		player_color_assigned.emit(client_id, client.info.get("color"))

@rpc("any_peer", "call_remote", "reliable")
func request_update_client():
	if !multiplayer.is_server():
		return
	var target_client_id = multiplayer.get_remote_sender_id()
	if !clients.has(target_client_id):
		return
	_send_client_list(target_client_id)

func _send_client_list(target_client_id: int, excluded_client_id: int = -1):
	for client_id in clients:
		if client_id == excluded_client_id:
			continue
		var client = get_client(client_id)
		if client && client.has("info"):
			force_update_client.rpc_id(target_client_id, client_id, client.info)

@rpc("any_peer", "call_local", "reliable")
func claim_color(color: String):
	if color != "unassigned" && !COLORS.has(color): return
	var client_id = multiplayer.get_remote_sender_id()
	var client = get_client(client_id)

	if client == null: return
	if color != "unassigned":
		for other_client_id in clients:
			var other_client = clients[other_client_id]
			if !other_client.has("info") || !other_client.info.has("color"):
				continue
			if other_client.info.color == color:
				return
	client.info.color = color
	player_color_assigned.emit(client_id, client.info.color)

func scene_loaded():
	if multiplayer.multiplayer_peer == null:
		return
	if multiplayer.is_server():
		_mark_scene_loaded(multiplayer.get_unique_id())
	else:
		player_loaded.rpc_id(1)

@rpc("any_peer", "call_remote", "reliable")
func player_loaded():
	if !multiplayer.is_server():
		return
	_mark_scene_loaded(multiplayer.get_remote_sender_id())

func _mark_scene_loaded(client_id: int):
	if !clients.has(client_id):
		return
	scene_loaded_peers[client_id] = true
	_try_spawn_players()

func _try_spawn_players():
	if !multiplayer.is_server() || players_spawned_for_scene:
		return
	for client_id in clients:
		if !scene_loaded_peers.has(client_id):
			return
	players_spawned_for_scene = true
	for client_id in clients:
		spawn_player(client_id)

# Exchanges player registration through the server.
@rpc("any_peer", "reliable")
func _register_player(info):
	var client_id = multiplayer.get_remote_sender_id()
	var client = get_or_create_client(client_id)
	if !client.has("info"):
		client.info = {}
	client.info.name = info.name
	client.info.color = info.color # someone could probably exploit this to claim two colors
	client.info.score = 0
	if client.info.color == null:
		client.info.color = "unassigned"
	if multiplayer.is_server():
		force_update_client.rpc(client_id, client.info)
		_send_client_list(client_id, client_id)
	player_connected.emit(client_id, client.info)
	player_color_assigned.emit(client_id, client.info.color)

# The server configures each joining peer and sends host info for player-hosted games.
func _on_player_connected(id: int):
	if !multiplayer.is_server():
		return
	set_dedicated_server_mode.rpc_id(id, is_dedicated_server)
	if !is_dedicated_server:
		_register_player.rpc_id(id, player_info)

@rpc("authority", "call_remote", "reliable")
func set_dedicated_server_mode(enabled: bool):
	is_dedicated_server = enabled
	
# called on all other peers
func _on_player_disconnected(id: int):
	clients.erase(id)
	scene_loaded_peers.erase(id)
	_try_spawn_players()
	player_disconnected.emit(id)
	player_color_assigned.emit(id, null)

# client-side
func _on_server_closed():
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
	multiplayer.multiplayer_peer = null
	is_dedicated_server = false
	clients.clear()
	server_closed.emit()

# client-side, when connected to server
func _on_connection_established():
	var client_id = multiplayer.get_unique_id()
	var client = get_or_create_client(client_id)
	client.info = player_info.duplicate(true)
	player_connected.emit(client_id, player_info)
	_register_player.rpc_id(1, player_info)

# client-side, disconnect from server
func _on_connection_disestablished():
	multiplayer.multiplayer_peer = null
	is_dedicated_server = false
	connection_error.emit("Could not connect. Check the server address, UDP {port} access, and firewall.".format({"port": PORT}))
