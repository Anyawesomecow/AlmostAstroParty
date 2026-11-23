extends MultiplayerSynchronizer

var server_rotation = 0
var turnConstant = PI
var turnDirection = 1


@onready var shipParticals1 = $"../particals_ship/CPUParticles2D"
@onready var shipParticals2 = $"../particals_ship/CPUParticles2D2"
@onready var shipParticals3 = $"../particals_ship/CPUParticles2D3"
@onready var shipParticals4 = $"../particals_ship/CPUParticles2D4"
@onready var player = $".."


func _ready():
	server_rotation += turnConstant * turnDirection
	if multiplayer.is_server():
		$"../amorecharge".start()

func _process(delta):
	pass

func stop_boost():
	stop_boost_particals.rpc_id(1)

@rpc("call_local")
func stop_boost_particals():
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == player.player_id:
		player.stop_boost_visuals = true

func boostVisuals(): # change particals when boosting
	boost_particals.rpc_id(1)

@rpc("call_local")
func shoot():
	if !multiplayer.is_server() || multiplayer.get_remote_sender_id() != player.player_id:
		return
	if player.is_noodle || player.dead:
		return

	if !player.armed_powerup_scene_path.is_empty():
		player.use_powerup()
		player.shootSound.play()
		return

	if player.amo <= 0:
		return

	var bullet_ready = player.bullet.instantiate()
	bullet_ready.id = player.player_id
	var bullet_holder = player.get_parent().get_parent().get_node("bullet_holder")
	var spawn_position = player.global_position + Vector2.RIGHT.rotated(player.global_rotation) * 20.0
	bullet_ready.position = bullet_holder.to_local(spawn_position)
	bullet_ready.rotation = player.global_rotation - bullet_holder.global_rotation
	bullet_holder.add_child(bullet_ready, true)
	player.shootSound.play()
	$"../amorecharge".start()
	player.amo -= 1

@rpc("call_local")
func dash_visuals():
	player.colors[player.color][2].hide()
	player.colors[player.color][0].hide()
	player.colors[player.color][1].show()

@rpc("call_local")
func undash_visuals():
	player.colors[player.color][1].hide()
	player.colors[player.color][0].show()


@rpc("call_local")
func boost_particals():
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == player.player_id:
		player.do_boost_visuals = true


func dash(): #dash
	
	%PlayerInput.boostVisuals()
	server_rotation = server_rotation + turnConstant/4
	player.velocity = Vector2(150 * cos(server_rotation), 150 * sin(server_rotation))
	player.dashCooldown.start()


func _physics_process(delta):
	if get_multiplayer_authority() != multiplayer.get_unique_id():
		return
	if player.dead:
		return

	if Input.is_action_just_pressed("shoot"):
		shoot.rpc_id(1)
	
	if Input.is_action_pressed("turn"):
		server_rotation += turnConstant * turnDirection * delta

func _on_amorecharge_timeout():
	if player.amo >= 3: return
	player.amo += 1
