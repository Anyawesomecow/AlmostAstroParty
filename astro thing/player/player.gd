extends CharacterBody2D

const BULLET_SCRIPT = preload("res://player/bullet.gd")
const POWERUP_SCRIPT = preload("res://collectables/powerup.gd")
const GEOMETRY_CHECK_INSET = 0.5
const DEATH_FRAGMENT_LIFETIME = 1000000.0
const DEATH_FRAGMENTS = {
	"purple": [
		preload("res://player/textures/Purple_Arm_Left.png"),
		preload("res://player/textures/Purple_Arm_Right.png"),
		preload("res://player/textures/Purple_Face_Right.png"),
		preload("res://player/textures/Purple_Jaw.png"),
		preload("res://player/textures/Purple_Leg_Left.png"),
		preload("res://player/textures/Purple_Leg_Right.png"),
		preload("res://player/textures/Purple_Side_Right.png"),
		preload("res://player/textures/Purple_Top_Head.png"),
		preload("res://player/textures/Purple_Torso.png")
	],
	"green": [
		preload("res://player/textures/Green_Fleshy_Bits-1.png.png"),
		preload("res://player/textures/Green_Fleshy_Bits-2.png.png"),
		preload("res://player/textures/Green_Fleshy_Bits-3.png.png"),
		preload("res://player/textures/Green_Fleshy_Bits-4.png.png"),
		preload("res://player/textures/Green_Fleshy_Bits-5.png.png"),
		preload("res://player/textures/Green_Fleshy_Bits-6.png.png"),
		preload("res://player/textures/Green_Fleshy_Bits-7.png.png"),
		preload("res://player/textures/Green_Fleshy_Bits-8.png.png")
	],
	"red": [
		preload("res://player/textures/Red_Fleshy_Bits-1.png.png"),
		preload("res://player/textures/Red_Fleshy_Bits-2.png.png"),
		preload("res://player/textures/Red_Fleshy_Bits-3.png.png"),
		preload("res://player/textures/Red_Fleshy_Bits-4.png.png"),
		preload("res://player/textures/Red_Fleshy_Bits-5.png.png"),
		preload("res://player/textures/Red_Fleshy_Bits-6.png.png"),
		preload("res://player/textures/Red_Fleshy_Bits-7.png.png"),
		preload("res://player/textures/Red_Fleshy_Bits-8.png.png"),
		preload("res://player/textures/Red_Fleshy_Bits-9.png.png"),
		preload("res://player/textures/Red_Fleshy_Bits-10.png.png"),
		preload("res://player/textures/Red_Fleshy_Bits-11.png.png")
	],
	"blue": [
		preload("res://player/textures/Blue_Fleshy_Bits-1.png.png"),
		preload("res://player/textures/Blue_Fleshy_Bits-2.png.png"),
		preload("res://player/textures/Blue_Fleshy_Bits-4.png.png"),
		preload("res://player/textures/Blue_Fleshy_Bits-5.png.png"),
		preload("res://player/textures/Blue_Fleshy_Bits-6.png.png"),
		preload("res://player/textures/Blue_Fleshy_Bits-7.png.png"),
		preload("res://player/textures/Blue_Fleshy_Bits-8.png.png"),
		preload("res://player/textures/Blue_Fleshy_Bits-9.png.png"),
		preload("res://player/textures/Blue_Fleshy_Bits-10.png.png"),
		preload("res://player/textures/Blue_Fleshy_Bits-11.png.png")
	]
}

var dead = false:
	set(value):
		dead = value
		if dead:
			velocity = Vector2.ZERO
		if is_node_ready():
			if dead:
				_start_death_effect()
			else:
				visible = true
				_update_ship_visuals()
				_update_booster_particles()
var is_noodle = false:
	set(value):
		is_noodle = value
		if is_node_ready():
			if is_noodle:
				$LaserSwords.deactivate()
			_update_ship_visuals()
			_update_booster_particles()
var angleBefore = 0
var speed = 200
var turnDirection = 1
var turnConstant = PI
var defaultBurtAmount = 50
var defaultBurtAmountBurst = 100
var do_boost_visuals = false
var stop_boost_visuals = false
var armed_powerup_scene_path := ""
var death_effect_playing := false
@export var score = 0
@export var amo = 3
@export var color = "unassigned":
	set(value):
		color = value
		if is_node_ready():
			_update_ship_visuals()
@onready var bullet = preload("res://player/bullet.tscn")
@onready var colors = {
	"purple": $Purp.get_children(),
	"green": $Green.get_children(),
	"red": $Red.get_children(),
	"blue": $Blue.get_children()
}
@onready var death_animations = {
	"purple": $DeathAnimations/Purple,
	"green": $DeathAnimations/Green,
	"red": $DeathAnimations/Red,
	"blue": $DeathAnimations/Blue
}
@onready var ship_particles: Node2D = $particals_ship
@onready var shipParticals1 = $particals_ship/CPUParticles2D
@onready var shipParticals2 = $particals_ship/CPUParticles2D2
@onready var shipParticals3 = $particals_ship/CPUParticles2D3
@onready var shipParticals4 = $particals_ship/CPUParticles2D4
@onready var camera: Camera2D = get_tree().current_scene.get_node("Camera2D")
@onready var dashTimer = $dashTimer
@onready var dashCooldown = $dashCooldown
@onready var shootSound = $shootSound
@onready var body_collision_shape: CollisionShape2D = $CollisionShape2D
@onready var geometry_check_shape: Shape2D = _create_geometry_check_shape()

@onready var input = $PlayerInput

var player_name

@export var player_id := 1 :
	set(id):
		player_id = id
		%PlayerInput.set_multiplayer_authority(id)

func _is_powerup(node: Node) -> bool:
	var script := node.get_script() as Script
	while script != null:
		if script == POWERUP_SCRIPT:
			return true
		script = script.get_base_script()
	return false

func _ready(): # onreadythings
	%PlayerInput.set_multiplayer_authority(player_id)
	var client = Lobby.get_client(player_id)
	if client:
		score = client.get("score", 0)
		client.dead = false

	_update_ship_visuals()
	shipParticals1.amount = defaultBurtAmount
	shipParticals2.amount = defaultBurtAmount
	shipParticals3.amount = defaultBurtAmountBurst
	shipParticals4.amount = defaultBurtAmountBurst
	_update_booster_particles()
	if dead:
		_start_death_effect()
	else:
		visible = true

@rpc("authority", "call_local", "reliable")
func arm_powerup(scene_path: String):
	if dead:
		return
	var packed_scene := load(scene_path) as PackedScene
	if packed_scene == null:
		push_error("Could not load power-up scene: {path}".format({"path": scene_path}))
		return
	var powerup = packed_scene.instantiate()
	if !_is_powerup(powerup):
		powerup.free()
		push_error("Power-up scene must inherit Powerup: {path}".format({"path": scene_path}))
		return
	powerup.free()
	armed_powerup_scene_path = scene_path

func use_powerup() -> bool:
	if !multiplayer.is_server() || armed_powerup_scene_path.is_empty():
		return false
	var packed_scene := load(armed_powerup_scene_path) as PackedScene
	if packed_scene == null:
		push_error("Could not load armed power-up scene: {path}".format({"path": armed_powerup_scene_path}))
		rpc("clear_powerup")
		return false
	var powerup = packed_scene.instantiate()
	if !_is_powerup(powerup):
		powerup.free()
		push_error("Armed power-up scene must inherit Powerup: {path}".format({"path": armed_powerup_scene_path}))
		rpc("clear_powerup")
		return false
	rpc("clear_powerup")
	powerup.use(self)
	powerup.free()
	return true

@rpc("authority", "call_local", "reliable")
func clear_powerup():
	armed_powerup_scene_path = ""

func _drop_armed_powerup():
	if armed_powerup_scene_path.is_empty():
		return
	var level = get_tree().current_scene
	if !level.has_method("drop_powerup"):
		push_error("Current level cannot replicate dropped power-ups.")
		return
	var drop_position = global_position - Vector2.RIGHT.rotated(global_rotation) * 28.0
	level.call("drop_powerup", armed_powerup_scene_path, drop_position)
	rpc("clear_powerup")

@rpc("authority", "call_local", "reliable")
func teleport_to_safe_position(position: Vector2):
	global_position = position
	velocity = Vector2.ZERO

func _create_geometry_check_shape() -> Shape2D:
	if body_collision_shape.shape == null:
		return null
	var check_shape := body_collision_shape.shape.duplicate() as Shape2D
	if check_shape is CircleShape2D:
		var circle := check_shape as CircleShape2D
		circle.radius = maxf(circle.radius - GEOMETRY_CHECK_INSET, 0.0)
	return check_shape

func _is_overlapping_solid_geometry() -> bool:
	if geometry_check_shape == null || body_collision_shape.disabled:
		return false
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = geometry_check_shape
	query.transform = body_collision_shape.global_transform
	query.collision_mask = collision_mask
	query.collide_with_areas = false
	query.exclude = [get_rid()]
	for overlap in get_world_2d().direct_space_state.intersect_shape(query, 8):
		var collider = overlap.get("collider")
		if collider is TileMapLayer || collider is StaticBody2D:
			return true
	return false

func _teleport_out_of_solid_geometry():
	if !multiplayer.is_server() || dead || !_is_overlapping_solid_geometry():
		return
	var spawn_parent = get_parent() as Node2D
	if spawn_parent == null:
		return
	var safe_position: Vector2 = Lobby.call(
		"_find_safe_spawn_position",
		self,
		spawn_parent,
		global_position
	)
	if !safe_position.is_equal_approx(global_position):
		rpc("teleport_to_safe_position", safe_position)

@rpc("authority", "call_local", "reliable")
func activate_laser():
	$LaserBeam.activate(player_id)

@rpc("authority", "call_local", "reliable")
func activate_laser_swords():
	$LaserSwords.activate(player_id)

func _update_ship_visuals():
	for color_id in colors:
		var i = colors[color_id]
		for j in i:
			j.hide()
	if dead:
		return
	var display_color = color
	if !colors.has(display_color):
		if color != "unassigned":
			push_warning("Ignoring invalid player color: {color}".format({"color": color}))
		display_color = "purple"

	var visual_index = 0
	if is_noodle:
		visual_index = 2
	elif dashCooldown.time_left > 0.0:
		visual_index = 1
	colors[display_color][visual_index].show()
	if visual_index < 2:
		colors[display_color][visual_index].play()
		colors[display_color][1].play()

func _update_booster_particles():
	var active = !dead && !is_noodle
	ship_particles.visible = active
	shipParticals1.emitting = active
	shipParticals2.emitting = active
	shipParticals3.emitting = false
	shipParticals4.emitting = false

func _start_death_effect():
	if !is_node_ready() || death_effect_playing:
		return
	death_effect_playing = true
	visible = true
	armed_powerup_scene_path = ""
	$denoodling.stop()
	body_collision_shape.set_deferred("disabled", true)
	$Area2D/CollisionShape2D.set_deferred("disabled", true)
	$Area2D.set_deferred("monitoring", false)
	$Area2D.set_deferred("monitorable", false)
	$LaserBeam.deactivate()
	$LaserSwords.deactivate()
	_update_booster_particles()
	_update_ship_visuals()

	var death_color = color if death_animations.has(color) else "purple"
	var death_sprite: AnimatedSprite2D = death_animations[death_color]
	death_sprite.show()
	death_sprite.play("death")
	_emit_death_fragments(death_color)
	_finish_death_effect(death_sprite)

func _emit_death_fragments(death_color: String):
	for fragment_texture in DEATH_FRAGMENTS[death_color]:
		var particles := GPUParticles2D.new()
		particles.texture = fragment_texture
		particles.amount = 1
		particles.lifetime = DEATH_FRAGMENT_LIFETIME
		particles.one_shot = true
		particles.explosiveness = 1.0
		var process_material := ParticleProcessMaterial.new()
		process_material.direction = Vector3(0, -1, 0)
		process_material.spread = 180.0
		process_material.initial_velocity_min = 25.0
		process_material.initial_velocity_max = 80.0
		process_material.angular_velocity_min = -360.0
		process_material.angular_velocity_max = 360.0
		process_material.gravity = Vector3.ZERO
		process_material.scale_min = 0.65
		process_material.scale_max = 1.0
		process_material.turbulence_enabled = true
		process_material.turbulence_noise_scale = 2.0
		process_material.turbulence_noise_speed = Vector3(0.3, 0.3, 0.0)
		process_material.turbulence_noise_strength = 3.0
		process_material.turbulence_influence_min = 0.15
		process_material.turbulence_influence_max = 0.8
		particles.process_material = process_material
		add_child(particles)
		particles.emitting = true

func _finish_death_effect(death_sprite: AnimatedSprite2D):
	await death_sprite.animation_finished
	death_sprite.hide()

func boostVisuals(): # change particals when boosting
	if multiplayer.get_unique_id() == player_id || multiplayer.multiplayer_peer:
		%PlayerInput.dash_visuals.rpc()
		shipParticals1.emitting = false
		shipParticals2.emitting = false
		shipParticals3.emitting = true
		shipParticals4.emitting = true
	
	
func dash(): #dash
	%PlayerInput.dash()

func _on_denoodling_timeout(): # un noodling
	if dead:
		return
	is_noodle = false

func die(hitter):
	if dead:
		return
	dead = true
	Lobby.debug("{player}: umm died?: {hitter}".format({ "player": player_id, "hitter": hitter }))
	if multiplayer.is_server():
		if hitter == player_id:
			score -= 1
			Lobby.debug("new player score: {score}".format({ "score": score }))
		else:
			var client = Lobby.clients[hitter]
			client.instance.score += 1
			Lobby.debug("new peer score: peer {peer} ({username}) to {score}".format({ "peer": hitter, "username": client.info.name, "score": client.instance.score }))
		Lobby.kill_player(player_id)

func _on_area_2d_area_entered(area): # getting hit stuff
	if !multiplayer.is_server() || dead:
		return
	var hitter = area.get_parent()
	if hitter.get_script() != BULLET_SCRIPT:
		return

	receive_hit(hitter.id)

func receive_hit(hitter_id: int):
	if !multiplayer.is_server() || dead:
		return
	if hitter_id < 0:
		return
	
	if is_noodle == true:
		die(hitter_id)
	else:
		$dashCooldown.stop()
		$denoodling.start()
		_drop_armed_powerup()
		is_noodle = true
		_check_touching_ships()

func _on_area_2d_body_entered(body):
	if !multiplayer.is_server() || is_noodle || dead:
		return
	if body == self || body.get_script() != get_script():
		return
	if body.get("is_noodle") && !body.get("dead"):
		body.call("die", player_id)

func _check_touching_ships():
	if !multiplayer.is_server() || !is_noodle || dead:
		return
	for body in $Area2D.get_overlapping_bodies():
		if body == self || body.get_script() != get_script() || body.get("is_noodle") || body.get("dead"):
			continue
		die(body.player_id)
		return


func _on_dash_cooldown_timeout_visuals():
	
	shipParticals1.emitting = true
	shipParticals2.emitting = true
	shipParticals3.emitting = false
	shipParticals4.emitting = false
	%PlayerInput.undash_visuals.rpc()
	
func _on_dash_cooldown_timeout(): # puts partcals back to normal after dash
	%PlayerInput.stop_boost()



func _input(event):
	if amo < 3 and $amorecharge.time_left == 0:
		$amorecharge.start()
	
	if event.is_action_pressed("esc"):
		# TODO: disconnecting, closing server
		get_tree().quit()
		
func _physics_process(delta):
	_teleport_out_of_solid_geometry()
	if %PlayerInput.get_multiplayer_authority() != multiplayer.get_unique_id():
		return

	if !dead:
		var collisionInfo = move_and_collide(velocity * delta)
		
		if do_boost_visuals == true:
			boostVisuals()
			do_boost_visuals = false
		
		if stop_boost_visuals == true:
			_on_dash_cooldown_timeout_visuals()
			stop_boost_visuals = false
		
		if Input.is_action_just_pressed("turn"):
			if dashTimer.time_left > 0 and dashCooldown.time_left == 0 and is_noodle == false:
				dash()
			else:
				angleBefore = rotation
				dashTimer.start()
		
		rotation = %PlayerInput.server_rotation
		
		if collisionInfo:
			velocity = velocity.slide(collisionInfo.get_normal())
			
		if is_noodle == false:
				velocity = Vector2(lerp(velocity.x, cos(rotation) * speed, delta * .6), lerp(velocity.y, sin(rotation) * speed, delta * .6))
		else:
			if Input.is_action_pressed("shoot"):
				velocity = Vector2(lerp(velocity.x, cos(rotation) * speed, delta * .6), lerp(velocity.y, sin(rotation) * speed, delta * .6))
				
		if velocity.x > 0 or velocity.x < 0:
			velocity.x = lerp(velocity.x, float(0), delta * .8)
			
		if velocity.y > 0 or velocity.y < 0:
			velocity.y = lerp(velocity.y, float(0), delta * .8)
			
		var viewport_size = get_viewport().get_visible_rect().size
		var wrap_origin = camera.global_position
		if camera.anchor_mode != Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT:
			wrap_origin -= viewport_size * 0.5
		position = Vector2(
			wrapf(position.x, wrap_origin.x, wrap_origin.x + viewport_size.x),
			wrapf(position.y, wrap_origin.y, wrap_origin.y + viewport_size.y)
		)
