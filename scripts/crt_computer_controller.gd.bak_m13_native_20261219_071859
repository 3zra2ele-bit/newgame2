extends Node
class_name CRTComputerController

@export_range(0.55, 0.75, 0.01) var seated_distance: float = 0.66
@export_range(-0.15, 0.15, 0.005) var seated_height_offset: float = -0.025
@export_range(70.0, 110.0, 0.5) var seated_fov: float = 83.5
@export var seated_player_floor_y: float = 0.03

var _player: PlayerController
var _mystery: PCMysterySystem
var _screen_viewport: SubViewport
var _screen_mesh: MeshInstance3D
var _focus_texture_rect: TextureRect
var _computer_active: bool = false
var _mouse_button_down_on_screen: bool = false
var _last_viewport_mouse_position: Vector2 = Vector2.ZERO
var _screen_bounds: AABB
var _screen_center: Vector3 = Vector3.ZERO
var _monitor_center: Vector3 = Vector3.ZERO
var _front_dir: Vector3 = Vector3.ZERO
var _right_dir: Vector3 = Vector3.ZERO
var _screen_right_min: float = 0.0
var _screen_right_max: float = 0.0
var _screen_up_min: float = 0.0
var _screen_up_max: float = 0.0
var _seat_position: Vector3 = Vector3.ZERO
var _look_target: Vector3 = Vector3.ZERO
var _seated_camera_local_y: float = 1.05
var _ignore_input_frame: int = -1

# The complete CanvasLayer is hidden while seated; its original state is restored on exit.
var _psx_post_process: CanvasLayer
var _psx_original_visible: bool = true
var _psx_visibility_saved: bool = false

func _ready() -> void:
    process_priority = -10
    set_process_input(true)

func configure(player: PlayerController, mystery: PCMysterySystem, viewport: SubViewport, screen_mesh: MeshInstance3D, focus_rect: TextureRect, monitor_center: Vector3, front_dir: Vector3, right_dir: Vector3) -> void:
    _player = player
    _mystery = mystery
    _screen_viewport = viewport
    _screen_mesh = screen_mesh
    _focus_texture_rect = focus_rect
    _monitor_center = monitor_center
    _front_dir = front_dir.normalized()
    _right_dir = right_dir.normalized()

    if is_instance_valid(_screen_mesh):
        _screen_bounds = _screen_mesh.get_aabb()
        _screen_center = _screen_mesh.global_transform * _screen_bounds.get_center()
        _cache_screen_projection_bounds()

    # Seat directly along the geometry-derived front vector; no mesh-local axis assumption.
    var camera_world_position := _monitor_center + _front_dir * seated_distance + Vector3.UP * seated_height_offset
    _seat_position = Vector3(camera_world_position.x, seated_player_floor_y, camera_world_position.z)
    _seated_camera_local_y = camera_world_position.y - seated_player_floor_y
    _look_target = _monitor_center + Vector3(0.0, -0.04, 0.0)

func _cache_screen_projection_bounds() -> void:
    if not is_instance_valid(_screen_mesh):
        return
    _screen_right_min = INF
    _screen_right_max = -INF
    _screen_up_min = INF
    _screen_up_max = -INF
    # Project the eight actual glass AABB corners into the shared right/up frame.
    for x_value in [_screen_bounds.position.x, _screen_bounds.end.x]:
        for y_value in [_screen_bounds.position.y, _screen_bounds.end.y]:
            for z_value in [_screen_bounds.position.z, _screen_bounds.end.z]:
                var local_corner := Vector3(x_value, y_value, z_value)
                var world_corner: Vector3 = _screen_mesh.global_transform * local_corner
                var relative := world_corner - _screen_center
                var screen_right := relative.dot(_right_dir)
                var screen_up := relative.dot(Vector3.UP)
                _screen_right_min = minf(_screen_right_min, screen_right)
                _screen_right_max = maxf(_screen_right_max, screen_right)
                _screen_up_min = minf(_screen_up_min, screen_up)
                _screen_up_max = maxf(_screen_up_max, screen_up)

func enter_computer() -> void:
    if _computer_active or not is_instance_valid(_player):
        return
    if _front_dir.length_squared() < 0.9 or _right_dir.length_squared() < 0.9:
        push_error("CRT camera frame is not configured from the monitor/keyboard geometry.")
        return
    _computer_active = true
    _mouse_button_down_on_screen = false
    _ignore_input_frame = Engine.get_process_frames()
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    _apply_seated_screen_clarity(true)
    _player.enter_terminal(_seat_position, _look_target, _seated_camera_local_y, seated_fov)

func exit_computer() -> void:
    if not _computer_active:
        return
    _computer_active = false
    _mouse_button_down_on_screen = false
    _apply_seated_screen_clarity(false)
    if is_instance_valid(_player):
        _player.exit_terminal()

func _input(event: InputEvent) -> void:
    if not _computer_active or Engine.get_process_frames() <= _ignore_input_frame:
        return

    if event is InputEventKey:
        var key_event := event as InputEventKey
        if key_event.pressed and not key_event.echo:
            if key_event.keycode == KEY_ESCAPE:
                get_viewport().set_input_as_handled()
                if is_instance_valid(_mystery):
                    _mystery.exit_pc()
                else:
                    exit_computer()
                return
            if key_event.keycode == KEY_F:
                get_viewport().set_input_as_handled()
                if is_instance_valid(_mystery):
                    _mystery.toggle_focus_overlay()
                return
        if is_instance_valid(_screen_viewport):
            _screen_viewport.push_input(key_event.duplicate(), true)
            get_viewport().set_input_as_handled()
        return

    if event is InputEventMouseMotion:
        _forward_mouse_motion(event as InputEventMouseMotion)
        return

    if event is InputEventMouseButton:
        _forward_mouse_button(event as InputEventMouseButton)
        return

func _forward_mouse_motion(event: InputEventMouseMotion) -> void:
    if not is_instance_valid(_screen_viewport):
        return
    var mapped := _map_mouse_to_screen(event.position)
    if mapped.x >= 0.0:
        _last_viewport_mouse_position = mapped
        var forwarded := event.duplicate() as InputEventMouseMotion
        forwarded.position = mapped
        forwarded.global_position = mapped
        var factor := Vector2(_screen_viewport.size) / Vector2(get_viewport().get_visible_rect().size)
        if is_instance_valid(_focus_texture_rect) and is_instance_valid(_mystery) and _mystery.is_focus_overlay_visible():
            factor = Vector2(_screen_viewport.size) / _focus_texture_rect.size
        forwarded.relative = event.relative * factor
        forwarded.velocity = event.velocity * factor
        _screen_viewport.push_input(forwarded, true)
        get_viewport().set_input_as_handled()
    elif _mouse_button_down_on_screen:
        var forwarded := event.duplicate() as InputEventMouseMotion
        forwarded.position = _last_viewport_mouse_position
        forwarded.global_position = _last_viewport_mouse_position
        _screen_viewport.push_input(forwarded, true)
        get_viewport().set_input_as_handled()

func _forward_mouse_button(event: InputEventMouseButton) -> void:
    if not is_instance_valid(_screen_viewport):
        return
    var mapped := _map_mouse_to_screen(event.position)
    var should_forward := mapped.x >= 0.0 or _mouse_button_down_on_screen
    if not should_forward:
        return
    if mapped.x >= 0.0:
        _last_viewport_mouse_position = mapped
    var forwarded := event.duplicate() as InputEventMouseButton
    forwarded.position = _last_viewport_mouse_position
    forwarded.global_position = _last_viewport_mouse_position
    _screen_viewport.push_input(forwarded, true)
    if event.pressed:
        _mouse_button_down_on_screen = true
    elif event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT or event.button_index == MOUSE_BUTTON_MIDDLE:
        _mouse_button_down_on_screen = false
    get_viewport().set_input_as_handled()

func _map_mouse_to_screen(window_position: Vector2) -> Vector2:
    if not is_instance_valid(_screen_viewport):
        return Vector2(-1.0, -1.0)

    if is_instance_valid(_focus_texture_rect) and is_instance_valid(_mystery) and _mystery.is_focus_overlay_visible():
        var rect := _focus_texture_rect.get_global_rect()
        if rect.has_point(window_position) and rect.size.x > 0.0 and rect.size.y > 0.0:
            var uv := (window_position - rect.position) / rect.size
            return Vector2(uv.x * _screen_viewport.size.x, uv.y * _screen_viewport.size.y)

    if not is_instance_valid(_screen_mesh) or not is_instance_valid(_player) or not is_instance_valid(_player.camera):
        return Vector2(-1.0, -1.0)
    if _front_dir.length_squared() < 0.9 or _right_dir.length_squared() < 0.9:
        return Vector2(-1.0, -1.0)

    var camera := _player.camera
    var ray_origin := camera.project_ray_origin(window_position)
    var ray_direction := camera.project_ray_normal(window_position)
    var denominator := _front_dir.dot(ray_direction)
    if absf(denominator) < 0.00001:
        return Vector2(-1.0, -1.0)
    var distance := _front_dir.dot(_screen_center - ray_origin) / denominator
    if distance <= 0.0:
        return Vector2(-1.0, -1.0)

    var world_hit := ray_origin + ray_direction * distance
    var relative_hit := world_hit - _screen_center
    var right_value := relative_hit.dot(_right_dir)
    var up_value := relative_hit.dot(Vector3.UP)
    var right_span := _screen_right_max - _screen_right_min
    var up_span := _screen_up_max - _screen_up_min
    if right_span <= 0.0001 or up_span <= 0.0001:
        return Vector2(-1.0, -1.0)

    var horizontal_value := (right_value - _screen_right_min) / right_span
    var top_value := 1.0 - ((up_value - _screen_up_min) / up_span)
    if horizontal_value < -0.015 or horizontal_value > 1.015 or top_value < -0.015 or top_value > 1.015:
        return Vector2(-1.0, -1.0)
    return Vector2(
        clampf(horizontal_value, 0.0, 1.0) * _screen_viewport.size.x,
        clampf(top_value, 0.0, 1.0) * _screen_viewport.size.y
    )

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

