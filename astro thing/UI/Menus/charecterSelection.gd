extends Control


@export var player_id := 1 :
	set(id):
		player_id = id

# @onready var lables = [$MarginContainer/PanelContainer/VBoxContainer/HBoxContainer2/greenbox/Label,
# $MarginContainer/PanelContainer/VBoxContainer/HBoxContainer2/purpbox/Label]

@onready var labels = {
	purple = $MarginContainer/PanelContainer/VBoxContainer/HBoxContainer2/purpbox/Label,
	green = $MarginContainer/PanelContainer/VBoxContainer/HBoxContainer2/greenbox/Label,
	red = $MarginContainer/PanelContainer/VBoxContainer/HBoxContainer2/redbox/Label,
	blue = $MarginContainer/PanelContainer/VBoxContainer/HBoxContainer2/bluebox/Label,
}

@onready var buttons = {
	purple = $MarginContainer/PanelContainer/VBoxContainer/HBoxContainer2/purpbox/purp,
	green = $MarginContainer/PanelContainer/VBoxContainer/HBoxContainer2/greenbox/green,
	red = $MarginContainer/PanelContainer/VBoxContainer/HBoxContainer2/redbox/red,
	blue = $MarginContainer/PanelContainer/VBoxContainer/HBoxContainer2/bluebox/blue
}

# Called when the node enters the scene tree for the first time.
func _ready():
	var start_button = $MarginContainer/PanelContainer/VBoxContainer/start
	start_button.hide()
	var lan_address = $MarginContainer/PanelContainer/VBoxContainer/lan_address
	if multiplayer.is_server():
		if Lobby.is_dedicated_server:
			lan_address.hide()
		else:
			var addresses = Lobby.get_lan_addresses()
			if addresses.is_empty():
				lan_address.text = "No LAN IPv4 found. Forward UDP port {port} to this device and allow it through the firewall. Remote players need your public IP.".format({
					"port": Lobby.PORT
				})
			else:
				lan_address.text = "Router destination (host LAN IP):\n{addresses}\nForward UDP port {port} to this device and allow it through the firewall. Remote players enter your public IP (search \"what is my IP\"). Port forwarding may not work behind CGNAT.".format({
					"addresses": ", ".join(addresses),
					"port": Lobby.PORT
				})
			start_button.show()
		Lobby.player_connected.connect(_on_player_connected)
	elif Lobby.is_dedicated_server:
		lan_address.text = "Connected to the dedicated server. Any player can start when at least two players are connected."
		start_button.show()
	else:
		lan_address.hide()
	Lobby.connection_error.connect(_on_lobby_error)
	Lobby.player_color_assigned.connect(_on_player_color_assigned)
	Lobby.request_update_client.rpc()

func _on_lobby_error(message: String):
	var lan_address = $MarginContainer/PanelContainer/VBoxContainer/lan_address
	lan_address.text = message
	lan_address.show()

func _on_player_color_assigned(id, _color):
	Lobby.debug("{id}->{color}".format({"id": id, "color": _color}))
	for label_id in labels:
		var label = labels[label_id]
		var button = buttons[label_id]
		label.text = ""
		button.disabled = false
	for client_id in Lobby.clients:
		var client = Lobby.clients[client_id]
		var color = client.info.get("color")
		if labels.has(color):
			labels[color].text = client.info.name 
			buttons[color].disabled = true

func _on_player_connected(id, _info):
	Lobby.change_scene.rpc_id(id, "res://UI/Menus/charecterSelection.tscn")

func _on_gray_pressed():
	Lobby.claim_color.rpc("unassigned")

func _on_blue_pressed():
	Lobby.claim_color.rpc("blue")

func _on_red_pressed():
	Lobby.claim_color.rpc("red")

func _on_green_pressed():
	Lobby.claim_color.rpc("green")

func _on_purp_pressed():
	Lobby.claim_color.rpc("purple")

func _on_start_pressed():
	if multiplayer.is_server():
		Lobby.start_game()
	else:
		Lobby.request_start_game.rpc_id(1)
	
