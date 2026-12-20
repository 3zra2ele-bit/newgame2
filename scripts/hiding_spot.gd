extends Node3D
class_name HidingSpot

@export var spot_id: StringName = &""
@export var spot_label: String = "Hiding spot"
@export var spot_kind: StringName = &"table"
@export var entry_offset: Vector3 = Vector3(0.0, 0.95, 1.0)
@export var peek_offset: Vector3 = Vector3(0.0, 0.52, 0.56)
@export var look_yaw_limit_degrees: float = 68.0
@export var look_pitch_min_degrees: float = -30.0
@export var look_pitch_max_degrees: float = 35.0
@export var hidden_camera_height: float = 0.42
@export var noise_quiet_entry: float = 0.16
@export var noise_quick_entry: float = 0.42
@export var noise_quiet_exit: float = 0.20
@export var noise_quick_exit: float = 0.48
@export var radius_quiet_entry: float = 2.2
@export var radius_quick_entry: float = 4.5
@export var radius_quiet_exit: float = 2.4
@export var radius_quick_exit: float = 4.8
@export var quiet_entry_time: float = 1.27
@export var quick_entry_time: float = 0.52
@export var quiet_exit_time: float = 1.23
@export var quick_exit_time: float = 0.56
@export var alignment_window_quiet: float = 0.18
@export var alignment_window_quick: float = 0.06
@export var cover_duration: float = 0.35
@export var closed_aperture: float = 0.03
@export_range(0.0, 1.0, 0.01) var crt_visibility_factor: float = 0.4

var interact_area: Area3D
var entry_anchor: Marker3D
var hidden_camera_anchor: Marker3D
var peek_camera_anchor: Marker3D
var exit_anchor: Marker3D
var search_anchor: Marker3D
var cover_pivot: Node3D
var memory_score: float = 0.0
var uses_this_chapter: int = 0
var compromised: bool = false
var aperture_override: float = -1.0
var _cover_tween: Tween
var _cover_open: bool = false

func _ready() -> void:
	_build_anchors_and_interaction()
	_build_cover_visual()

func _build_anchors_and_interaction() -> void:
	entry_anchor = Marker3D.new()
	entry_anchor.name = "EntryAnchor"
	entry_anchor.position = entry_offset
	add_child(entry_anchor)

	exit_anchor = Marker3D.new()
	exit_anchor.name = "ExitAnchor"
	exit_anchor.position = entry_offset + Vector3(0.0, -0.89, 0.34)
	add_child(exit_anchor)

	hidden_camera_anchor = Marker3D.new()
	hidden_camera_anchor.name = "HiddenCameraAnchor"
	hidden_camera_anchor.position = Vector3(0.0, hidden_camera_height, 0.0)
	add_child(hidden_camera_anchor)

	peek_camera_anchor = Marker3D.new()
	peek_camera_anchor.name = "PeekCameraAnchor"
	peek_camera_anchor.position = peek_offset
	add_child(peek_camera_anchor)

	search_anchor = Marker3D.new()
	search_anchor.name = "ThreatSearchAnchor"
	search_anchor.position = entry_offset + Vector3(0.0, -0.90, -0.15)
	add_child(search_anchor)

	interact_area = Area3D.new()
	interact_area.name = "SpotInteractionArea"
	interact_area.position = entry_offset
	interact_area.collision_layer = 2
	interact_area.collision_mask = 0
	interact_area.monitoring = false
	interact_area.monitorable = true
	interact_area.input_ray_pickable = true
	interact_area.set_meta("kind", "hide_spot")
	interact_area.set_meta("hiding_spot", self)
	var collision := CollisionShape3D.new()
	collision.name = "InteractionShape"
	var sphere := SphereShape3D.new()
	sphere.radius = 0.54
	collision.shape = sphere
	interact_area.add_child(collision)
	add_child(interact_area)

func _build_cover_visual() -> void:
	# Hiding spots are open spaces. There is no door, curtain, or panel to open.
	cover_pivot = null
	return

func can_enter(player_node: Node3D) -> bool:
	if player_node == null or not is_instance_valid(entry_anchor):
		return false
	var anchor_delta := entry_anchor.global_position - player_node.global_position
	var horizontal_to_anchor := Vector2(anchor_delta.x, anchor_delta.z)
	if horizontal_to_anchor.length() > 1.80 or absf(anchor_delta.y) > 1.6:
		return false
	if horizontal_to_anchor.length() <= 0.20:
		return true
	var horizontal_forward := Vector2(-player_node.global_basis.z.x, -player_node.global_basis.z.z)
	if horizontal_forward.length_squared() < 0.001:
		return false
	return horizontal_forward.normalized().dot(horizontal_to_anchor.normalized()) >= cos(deg_to_rad(65.0))

func get_entry_time(quiet: bool) -> float:
	return quiet_entry_time if quiet else quick_entry_time

func get_exit_time(quiet: bool) -> float:
	return quiet_exit_time if quiet else quick_exit_time

func get_alignment_window(quiet: bool) -> float:
	return alignment_window_quiet if quiet else alignment_window_quick

func get_noise(quiet: bool, entering: bool) -> Dictionary:
	if entering:
		return {"intensity": noise_quiet_entry if quiet else noise_quick_entry, "radius": radius_quiet_entry if quiet else radius_quick_entry}
	return {"intensity": noise_quiet_exit if quiet else noise_quick_exit, "radius": radius_quiet_exit if quiet else radius_quick_exit}

func get_aperture(is_peeking: bool) -> float:
	if aperture_override >= 0.0:
		return aperture_override
	if is_peeking:
		return 0.80 if spot_kind == &"table" else 0.72
	if compromised:
		return 0.28 if spot_kind == &"table" else 0.10
	return 0.12 if spot_kind == &"table" else closed_aperture

func get_detection_point(height: float = 0.42) -> Vector3:
	return global_position + Vector3(0.0, height, 0.08)

func mark_used(chapter_index: int = 1) -> void:
	var multipliers := [1.0, 1.15, 1.30, 1.45]
	var multiplier: float = float(multipliers[clampi(chapter_index - 1, 0, 3)])
	memory_score = minf(100.0, memory_score + 20.0 * multiplier * (1.0 + 0.25 * float(mini(uses_this_chapter, 3))))
	uses_this_chapter += 1

func decay_memory(delta: float, chapter_index: int = 1) -> void:
	if compromised or memory_score <= 0.0:
		return
	var decay_minutes := [6.0, 8.0, 10.0, 12.0]
	var duration_seconds: float = float(decay_minutes[clampi(chapter_index - 1, 0, 3)]) * 60.0
	memory_score = maxf(0.0, memory_score - 100.0 * delta / duration_seconds)

func open_cover(duration: float = 0.18) -> void:
	_set_cover_open(true, duration)

func close_cover(duration: float = 0.24) -> void:
	_set_cover_open(false, duration)

func _set_cover_open(open: bool, duration: float) -> void:
	if cover_pivot == null:
		return
	if _cover_tween != null and _cover_tween.is_running():
		_cover_tween.kill()
	_cover_open = open
	var target_rotation := -1.18 if open else 0.0
	_cover_tween = create_tween()
	_cover_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_cover_tween.tween_property(cover_pivot, "rotation:y", target_rotation, maxf(0.01, duration))

func force_cover_closed() -> void:
	if _cover_tween != null and _cover_tween.is_running():
		_cover_tween.kill()
	_cover_open = false
	if cover_pivot != null:
		cover_pivot.rotation.y = 0.0
