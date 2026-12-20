extends Node
class_name CRTComputerController

@export_range(0.30, 0.75, 0.01) var seated_distance: float = 0.42
@export_range(-0.15, 0.20, 0.005) var seated_height_offset: float = 0.0
@export_range(55.0, 100.0, 0.5) var seated_fov: float = 68.0
@export var seated_player_floor_y: float = 0.03

var _player: PlayerController
var _mystery: PCMysterySystem
var _screen_viewport: SubViewport
var _screen_mesh: MeshInstance3D
var _focus_texture_rect: TextureRect
var _overlay_layer: CanvasLayer
var _overlay_frame: Control
var _overlay_logical_root: Control
var _computer_active: bool = false
var _screen_bounds: AABB
var _screen_center: Vector3 = Vector3.ZERO
var _monitor_center: Vector3 = Vector3.ZERO
var _front_dir: Vector3 = Vector3.ZERO
var _right_dir: Vector3 = Vector3.ZERO
var _seat_position: Vector3 = Vector3.ZERO
var _look_target: Vector3 = Vector3.ZERO
var _seated_camera_local_y: float = 1.05
var _activation_id: int = 0
var _last_projected_rect: Rect2 = Rect2()
var _mouse_click_player: AudioStreamPlayer

var _psx_post_process: CanvasLayer
var _psx_original_visible: bool = true
var _psx_visibility_saved: bool = false

const UI_LOGICAL_SIZE := Vector2(800.0, 600.0)

func _ready() -> void:
	process_priority = -10
	set_process_input(true)
	set_process(true)
	_mouse_click_player = AudioStreamPlayer.new()
	_mouse_click_player.name = "Union10PhysicalMouseClick"
	_mouse_click_player.stream = _make_mouse_click_stream()
	_mouse_click_player.volume_db = -15.0
	add_child(_mouse_click_player)

func configure(player: PlayerController, mystery: PCMysterySystem, viewport: SubViewport, screen_mesh: MeshInstance3D, focus_rect: TextureRect, monitor_center: Vector3, front_dir: Vector3, right_dir: Vector3, overlay_layer: CanvasLayer, overlay_frame: Control, overlay_logical_root: Control) -> void:
	_player = player
	_mystery = mystery
	_screen_viewport = viewport
	_screen_mesh = screen_mesh
	_focus_texture_rect = focus_rect
	_monitor_center = monitor_center
	_front_dir = front_dir.normalized()
	_right_dir = right_dir.normalized()
	_overlay_layer = overlay_layer
	_overlay_frame = overlay_frame
	_overlay_logical_root = overlay_logical_root

	if is_instance_valid(_screen_mesh):
		_screen_bounds = _screen_mesh.get_aabb()
		_screen_center = _screen_mesh.global_transform * _screen_bounds.get_center()

	# Fit the actual front of the beige housing to 75% of viewport height.
	var shell := _mystery.apartment.find_child("CRT_90s_Chunky_Sculpted_Cathode_Shell", true, false) as MeshInstance3D
	if shell != null:
		var bounds := shell.get_aabb()
		var low := INF
		var high := -INF
		var front_depth := -INF
		for i in range(8):
			var point: Vector3 = shell.global_transform * bounds.get_endpoint(i)
			low = minf(low, point.y)
			high = maxf(high, point.y)
			front_depth = maxf(front_depth, (point - _screen_center).dot(_front_dir))
		seated_distance = front_depth + (high - low) / (1.5 * tan(deg_to_rad(seated_fov * 0.5)))
	var camera_world_position := _screen_center + _front_dir * seated_distance + Vector3.UP * seated_height_offset
	_seat_position = Vector3(camera_world_position.x, seated_player_floor_y, camera_world_position.z)
	_seated_camera_local_y = camera_world_position.y - seated_player_floor_y
	_look_target = _screen_center

func enter_computer() -> void:
	if _computer_active or not is_instance_valid(_player):
		return
	if _front_dir.length_squared() < 0.9 or _right_dir.length_squared() < 0.9:
		push_error("CRT camera frame is not configured from the monitor/keyboard geometry.")
		return
	if not is_instance_valid(_overlay_frame) or not is_instance_valid(_overlay_layer) or not is_instance_valid(_overlay_logical_root):
		push_error("M-13 native overlay nodes were not built.")
		return

	_computer_active = true
	_activation_id += 1
	var this_activation := _activation_id
	_overlay_layer.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_apply_seated_screen_clarity(true)

	_player.terminal_camera_settled.connect(_on_terminal_camera_settled.bind(this_activation), CONNECT_ONE_SHOT)
	_player.enter_terminal(_seat_position, _look_target, _seated_camera_local_y, seated_fov)

func _on_terminal_camera_settled(activation_id: int) -> void:
	if not _computer_active or activation_id != _activation_id:
		return
	await get_tree().process_frame
	if not _computer_active or activation_id != _activation_id:
		return
	_update_projected_overlay_rect()
	_overlay_layer.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if is_instance_valid(_mystery):
		_mystery.on_seated_overlay_ready()

func exit_computer() -> void:
	if not _computer_active:
		return
	_computer_active = false
	_activation_id += 1
	if is_instance_valid(_overlay_layer):
		_overlay_layer.visible = false
	_apply_seated_screen_clarity(false)
	if is_instance_valid(_player):
		_player.exit_terminal()

func _process(_delta: float) -> void:
	if _computer_active and is_instance_valid(_overlay_layer) and _overlay_layer.visible:
		_update_projected_overlay_rect()

func _input(event: InputEvent) -> void:
	if not _computer_active:
		return
	if event is InputEventMouseButton:
		var mouse_button := event as InputEventMouseButton
		if mouse_button.pressed and mouse_button.button_index == MOUSE_BUTTON_LEFT and _mouse_click_player != null:
			_mouse_click_player.play()
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo and key_event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			if is_instance_valid(_mystery):
				_mystery.exit_pc()
			else:
				exit_computer()

func _get_front_glass_corners() -> Array[Vector3]:
	var corners: Array[Vector3] = []
	if not is_instance_valid(_screen_mesh):
		return corners

	var local_front_normal: Vector3 = _screen_mesh.global_transform.basis.inverse() * _front_dir
	var normal_axis := 0
	if absf(local_front_normal.y) > absf(local_front_normal.x):
		normal_axis = 1
	if absf(local_front_normal.z) > absf(local_front_normal[normal_axis]):
		normal_axis = 2

	var local_min := [_screen_bounds.position.x, _screen_bounds.position.y, _screen_bounds.position.z]
	var local_max := [_screen_bounds.end.x, _screen_bounds.end.y, _screen_bounds.end.z]
	var normal_component := local_front_normal[normal_axis]
	var face_coordinate: float = local_max[normal_axis] if normal_component >= 0.0 else local_min[normal_axis]
	var tangent_axes: Array[int] = []
	for axis in range(3):
		if axis != normal_axis:
			tangent_axes.append(axis)

	for first_value in [local_min[tangent_axes[0]], local_max[tangent_axes[0]]]:
		for second_value in [local_min[tangent_axes[1]], local_max[tangent_axes[1]]]:
			var coordinates := [0.0, 0.0, 0.0]
			coordinates[normal_axis] = face_coordinate
			coordinates[tangent_axes[0]] = first_value
			coordinates[tangent_axes[1]] = second_value
			var local_corner := Vector3(coordinates[0], coordinates[1], coordinates[2])
			corners.append(_screen_mesh.global_transform * local_corner)
	return corners

func _update_projected_overlay_rect() -> void:
	if not is_instance_valid(_player) or not is_instance_valid(_player.camera):
		return
	var world_corners := _get_front_glass_corners()
	if world_corners.size() != 4:
		return

	var camera := _player.camera
	var min_point := Vector2(INF, INF)
	var max_point := Vector2(-INF, -INF)
	for world_corner in world_corners:
		if camera.is_position_behind(world_corner):
			return
		var projected := camera.unproject_position(world_corner)
		min_point.x = minf(min_point.x, projected.x)
		min_point.y = minf(min_point.y, projected.y)
		max_point.x = maxf(max_point.x, projected.x)
		max_point.y = maxf(max_point.y, projected.y)

	var projected_rect := Rect2(min_point, max_point - min_point).grow(-3.0)
	if projected_rect.size.x < 80.0 or projected_rect.size.y < 60.0:
		return
	if is_instance_valid(_mystery):
		_mystery.sync_html_rect(projected_rect)
	if absf(projected_rect.position.x - _last_projected_rect.position.x) < 0.15 and absf(projected_rect.position.y - _last_projected_rect.position.y) < 0.15 and absf(projected_rect.size.x - _last_projected_rect.size.x) < 0.15 and absf(projected_rect.size.y - _last_projected_rect.size.y) < 0.15:
		return

	_last_projected_rect = projected_rect
	_overlay_frame.position = projected_rect.position
	_overlay_frame.size = projected_rect.size
	_overlay_logical_root.position = Vector2.ZERO
	_overlay_logical_root.size = UI_LOGICAL_SIZE
	_overlay_logical_root.scale = Vector2(projected_rect.size.x / UI_LOGICAL_SIZE.x, projected_rect.size.y / UI_LOGICAL_SIZE.y)

func _apply_seated_screen_clarity(enabled: bool) -> void:
	_resolve_psx_post_process()
	if not is_instance_valid(_psx_post_process):
		return
	if enabled:
		if not _psx_visibility_saved:
			_psx_original_visible = _psx_post_process.visible
			_psx_visibility_saved = true
		_psx_post_process.visible = false
	elif _psx_visibility_saved:
		_psx_post_process.visible = _psx_original_visible
		_psx_visibility_saved = false

func _resolve_psx_post_process() -> void:
	if is_instance_valid(_psx_post_process):
		return
	var tree := get_tree()
	if tree == null or tree.root == null:
		return
	var node := tree.root.find_child("PSXPostProcess", true, false)
	if node is CanvasLayer:
		_psx_post_process = node as CanvasLayer


func _make_mouse_click_stream() -> AudioStreamWAV:
	var sample_rate := 22050
	var sample_count := int(float(sample_rate) * 0.035)
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	for i in range(sample_count):
		var t := float(i) / float(sample_rate)
		var envelope := exp(-t * 150.0)
		var sample := sin(TAU * 1150.0 * t) * envelope * 0.22
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.mix_rate = sample_rate
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.stereo = false
	stream.data = data
	return stream

