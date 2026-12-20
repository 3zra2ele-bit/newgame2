extends CharacterBody3D
class_name PlayerController

signal interaction_requested(target: Object)
signal footstep_requested(world_position: Vector3)
signal pause_requested
signal terminal_camera_settled

const HIDE_COMPONENT_SCRIPT = preload("res://scripts/hide_component.gd")

@export var walk_speed: float = 2.7
@export var sprint_speed: float = 4.4
@export var crouch_speed: float = 1.45
@export var mouse_sensitivity: float = 0.0019
@export var gravity_force: float = 15.0

var camera: Camera3D
var raycast: RayCast3D
var hide_component: Node
var controls_enabled: bool = true
var terminal_mode: bool = false
var external_ui_active: bool = false
var _bob_time: float = 0.0
var _footstep_timer: float = 0.0
var _is_crouching: bool = false
var _saved_position: Vector3 = Vector3.ZERO
var _saved_camera_rotation: Vector3 = Vector3.ZERO
var _saved_camera_position: Vector3 = Vector3(0.0, 1.45, 0.0)
var _standing_camera_y: float = 1.45
var _saved_fov: float = 76.0
var _terminal_move_tween: Tween
var _terminal_look_tween: Tween

func _ready() -> void:
	name = "Player"
	floor_snap_length = 0.18
	floor_max_angle = deg_to_rad(48.0)
	_build_controller_nodes()
	hide_component = HIDE_COMPONENT_SCRIPT.new()
	hide_component.name = "HideComponent"
	add_child(hide_component)
	hide_component.call("configure", self, camera)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _build_controller_nodes() -> void:
	var collision := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision == null:
		collision = CollisionShape3D.new()
		collision.name = "CollisionShape3D"
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.26
		capsule.height = 1.50
		collision.shape = capsule
		collision.position = Vector3(0.0, 0.75, 0.0)
		add_child(collision)
	var camera_node := get_node_or_null("Camera3D") as Camera3D
	if camera_node == null:
		camera_node = Camera3D.new()
		camera_node.name = "Camera3D"
		camera_node.position = Vector3(0.0, _standing_camera_y, 0.0)
		camera_node.current = true
		camera_node.fov = 76.0
		add_child(camera_node)
	camera = camera_node
	camera_node.near = 0.03
	camera_node.far = 80.0
	camera_node.cull_mask = 0xFFFFF
	var ray := camera.get_node_or_null("InteractionRay") as RayCast3D
	if ray == null:
		ray = RayCast3D.new()
		ray.name = "InteractionRay"
		ray.target_position = Vector3(0.0, 0.0, -2.5)
		ray.collision_mask = 3
		ray.collide_with_areas = true
		ray.collide_with_bodies = true
		ray.enabled = true
		camera.add_child(ray)
	raycast = ray

func _input(event: InputEvent) -> void:
	if external_ui_active or terminal_mode:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if hide_component != null and bool(hide_component.call("handle_mouse_motion", event.relative)):
			get_viewport().set_input_as_handled()
			return
		if controls_enabled:
			rotate_y(-event.relative.x * mouse_sensitivity)
			camera.rotate_x(-event.relative.y * mouse_sensitivity)
			camera.rotation.x = clamp(camera.rotation.x, deg_to_rad(-84.0), deg_to_rad(84.0))
	elif event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.keycode == KEY_E:
			if key_event.pressed and not key_event.echo:
				if hide_component != null and bool(hide_component.call("handle_e_pressed", get_look_target())):
					get_viewport().set_input_as_handled()
					return
				if controls_enabled:
					_try_interact()
			elif not key_event.pressed:
				if hide_component != null and bool(hide_component.call("handle_e_released")):
					get_viewport().set_input_as_handled()
					return
		elif hide_component != null and bool(hide_component.call("handle_context_key", key_event)):
			get_viewport().set_input_as_handled()
			return
		if key_event.pressed and not key_event.echo and key_event.keycode == KEY_ESCAPE:
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				controls_enabled = false
				pause_requested.emit()
			else:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				controls_enabled = hide_component == null or not bool(hide_component.call("is_control_locked"))
				pause_requested.emit()

func _physics_process(delta: float) -> void:
	if not controls_enabled or terminal_mode:
		velocity = Vector3.ZERO
		return
	var input_vector := Vector2.ZERO
	if Input.is_key_pressed(KEY_A):
		input_vector.x -= 1.0
	if Input.is_key_pressed(KEY_D):
		input_vector.x += 1.0
	if Input.is_key_pressed(KEY_W):
		input_vector.y -= 1.0
	if Input.is_key_pressed(KEY_S):
		input_vector.y += 1.0
	input_vector = input_vector.normalized()
	var wish_direction := (global_basis * Vector3(input_vector.x, 0.0, input_vector.y)).normalized()
	_is_crouching = Input.is_key_pressed(KEY_CTRL)
	var speed := walk_speed
	if _is_crouching:
		speed = crouch_speed
	elif Input.is_key_pressed(KEY_SHIFT) and input_vector.length() > 0.1:
		speed = sprint_speed
	velocity.x = wish_direction.x * speed
	velocity.z = wish_direction.z * speed
	if not is_on_floor():
		velocity.y -= gravity_force * delta
	else:
		velocity.y = -0.4
	move_and_slide()
	_update_body_height(delta)
	_update_head_bob(delta, input_vector.length() > 0.1, speed)

func _update_body_height(delta: float) -> void:
	var collision := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision == null:
		return
	var capsule := collision.shape as CapsuleShape3D
	if capsule == null:
		return
	var target_height := 1.00 if _is_crouching else 1.50
	capsule.height = move_toward(capsule.height, target_height, delta * 3.5)
	collision.position.y = capsule.height * 0.5

func _update_head_bob(_delta: float, _moving: bool, _speed: float) -> void:
	var base_camera_y := 0.96 if _is_crouching else _standing_camera_y
	camera.position.y = base_camera_y

func is_crouching() -> bool:
	return _is_crouching

func _try_interact() -> void:
	if raycast == null:
		return
	ray_cast_refresh()
	if raycast.is_colliding():
		var target := raycast.get_collider()
		if target != null:
			interaction_requested.emit(target)

func ray_cast_refresh() -> void:
	raycast.force_raycast_update()

func get_look_target() -> Object:
	if raycast == null:
		return null
	raycast.force_raycast_update()
	if raycast.is_colliding():
		return raycast.get_collider()
	return null

func enter_terminal(seat_position: Vector3, screen_position: Vector3, seated_camera_local_y: float = 1.05, seated_fov: float = 90.0) -> void:
	if terminal_mode:
		return
	terminal_mode = true
	controls_enabled = false
	_saved_position = global_position
	_saved_camera_rotation = camera.rotation
	_saved_camera_position = camera.position
	_saved_fov = camera.fov
	velocity = Vector3.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var seated_camera_position := Vector3(0.0, seated_camera_local_y, 0.0)
	_terminal_move_tween = create_tween()
	_terminal_move_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_terminal_move_tween.tween_property(self, "global_position", seat_position, 0.55)
	_terminal_move_tween.parallel().tween_property(camera, "position", seated_camera_position, 0.55)
	_terminal_move_tween.parallel().tween_property(camera, "fov", seated_fov, 0.55)
	_terminal_move_tween.tween_callback(func() -> void:
		var target_world_basis := camera.global_transform.looking_at(screen_position, Vector3.UP).basis
		var local_basis := global_transform.basis.inverse() * target_world_basis
		var target_local_rotation := local_basis.get_euler()
		_terminal_look_tween = create_tween()
		_terminal_look_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_terminal_look_tween.tween_property(camera, "rotation", target_local_rotation, 0.34)
		_terminal_look_tween.finished.connect(func() -> void:
			if terminal_mode:
				terminal_camera_settled.emit()
		)
	)

func exit_terminal() -> void:
	if not terminal_mode:
		return
	if _terminal_move_tween != null and _terminal_move_tween.is_running():
		_terminal_move_tween.kill()
	if _terminal_look_tween != null and _terminal_look_tween.is_running():
		_terminal_look_tween.kill()
	_terminal_move_tween = create_tween()
	_terminal_move_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_terminal_move_tween.tween_property(self, "global_position", _saved_position, 0.50)
	_terminal_move_tween.parallel().tween_property(camera, "position", _saved_camera_position, 0.40)
	_terminal_move_tween.parallel().tween_property(camera, "rotation", _saved_camera_rotation, 0.40)
	_terminal_move_tween.parallel().tween_property(camera, "fov", _saved_fov, 0.40)
	_terminal_move_tween.tween_callback(func() -> void:
		terminal_mode = false
		controls_enabled = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	)
