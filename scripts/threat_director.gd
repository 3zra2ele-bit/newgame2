extends Node
class_name ThreatDirector

@export_range(1, 4, 1) var chapter_index: int = 1
@export var global_light: float = 72.0
@export_range(0.0, 1.0, 0.01) var crt_brightness: float = 0.18

var player: CharacterBody3D
var hide_component: HideComponent
var spots: Array[HidingSpot] = []
var threat_anchor: Marker3D
var state_name: StringName = &"idle"
var _goal: Vector3 = Vector3.ZERO
var _investigation_spot: HidingSpot
var _search_elapsed: float = 0.0
var _fill: float = 0.0
var _suspicion_announced: bool = false
var _approach_cues: Array[bool] = [false, false, false, false]
var _move_speed: float = 1.25
var _search_time: float = 16.0
var _minimum_search: float = 5.0

func _ready() -> void:
	threat_anchor = Marker3D.new()
	threat_anchor.name = "OffAngleThreatAnchor"
	threat_anchor.position = Vector3(3.80, 0.0, -7.0)
	add_child(threat_anchor)
	GameEventBus.player_noise_emitted.connect(_on_player_noise)
	GameEventBus.room_event_started.connect(_on_room_event)

func configure(player_node: CharacterBody3D, component: HideComponent, hiding_spots: Array[HidingSpot]) -> void:
	player = player_node
	hide_component = component
	spots = hiding_spots

func _process(delta: float) -> void:
	for spot in spots:
		if is_instance_valid(spot):
			spot.decay_memory(delta, chapter_index)
	if state_name == &"approaching":
		_move_toward_goal(delta)
		_update_approach_cues()
	elif state_name == &"searching":
		_search_elapsed += delta
		_update_detection(delta)
		if _search_elapsed >= _search_time and _search_elapsed >= _minimum_search:
			_finish_search()
	elif state_name == &"withdrawing":
		var retreat := _goal - threat_anchor.global_position
		var flat_retreat := Vector3(retreat.x, 0.0, retreat.z)
		if flat_retreat.length() > 0.28:
			threat_anchor.global_position += flat_retreat.normalized() * _move_speed * delta
			threat_anchor.look_at(Vector3(_goal.x, threat_anchor.global_position.y, _goal.z), Vector3.UP)
		else:
			_set_state(&"idle")
			GameEventBus.threat_all_clear.emit()

func _on_player_noise(source_position: Vector3, event_id: StringName, intensity: float, radius_m: float, spot_id: StringName) -> void:
	if radius_m <= 0.0:
		return
	var distance := threat_anchor.global_position.distance_to(source_position)
	if distance >= radius_m:
		return
	var mask := 0.82
	if event_id == &"hide_enter" and spot_id == &"SPOT_KITCHEN_COUNTER":
		mask = 0.55
	var heard := intensity * mask * pow(1.0 - distance / radius_m, 2.0)
	if heard < 0.05:
		return
	var associated := _find_spot(spot_id)
	if associated == null:
		associated = _nearest_spot(source_position)
	_begin_investigation(source_position, associated, event_id)

func _on_room_event(event_id: StringName, source_position: Vector3, _intensity: float, _radius_m: float) -> void:
	_begin_investigation(source_position, _select_room_event_spot(source_position), event_id)

func _select_room_event_spot(source_position: Vector3) -> HidingSpot:
	var known_spot: HidingSpot
	var highest_memory := 40.0
	for spot in spots:
		if is_instance_valid(spot) and spot.memory_score >= highest_memory:
			highest_memory = spot.memory_score
			known_spot = spot
	if known_spot != null:
		return known_spot
	return _nearest_spot(source_position, 3.6)

func _begin_investigation(source_position: Vector3, spot: HidingSpot, event_id: StringName) -> void:
	if state_name == &"searching" and _search_elapsed < _minimum_search:
		return
	_investigation_spot = spot
	if spot != null:
		_goal = spot.search_anchor.global_position
	else:
		_goal = source_position
	_search_elapsed = 0.0
	_fill = 0.0
	_suspicion_announced = false
	_approach_cues = [false, false, false, false]
	var fill_times := [8.0, 7.0, 6.0, 5.0]
	_search_time = [16.0, 20.0, 24.0, 28.0][clampi(chapter_index - 1, 0, 3)]
	_minimum_search = [5.0, 7.0, 9.0, 11.0][clampi(chapter_index - 1, 0, 3)]
	_move_speed = 1.25
	set_meta("base_fill_time", fill_times[clampi(chapter_index - 1, 0, 3)])
	_set_state(&"approaching")

func _move_toward_goal(delta: float) -> void:
	var delta_to_goal := _goal - threat_anchor.global_position
	var flat := Vector3(delta_to_goal.x, 0.0, delta_to_goal.z)
	if flat.length() > 0.28:
		threat_anchor.global_position += flat.normalized() * _move_speed * delta
		threat_anchor.look_at(Vector3(_goal.x, threat_anchor.global_position.y, _goal.z), Vector3.UP)
		return
	if _investigation_spot != null:
		var look_target := _investigation_spot.get_detection_point(0.42)
		threat_anchor.look_at(Vector3(look_target.x, threat_anchor.global_position.y, look_target.z), Vector3.UP)
	_set_state(&"searching")
	_search_elapsed = 0.0

func _update_approach_cues() -> void:
	if player == null:
		return
	var distance := threat_anchor.global_position.distance_to(player.global_position)
	var thresholds := [6.0, 3.0, 1.5, 0.8]
	for i in range(thresholds.size()):
		if not _approach_cues[i] and distance <= float(thresholds[i]):
			_approach_cues[i] = true
			GameEventBus.threat_cue.emit(i + 1, threat_anchor.global_position)
			if i == 2 and hide_component != null:
				hide_component.apply_fear_delta(4.0)

func _update_detection(delta: float) -> void:
	if hide_component == null or _investigation_spot == null:
		_fill = maxf(0.0, _fill - delta * 18.0)
		return
	var aperture := hide_component.detection_exposure(_investigation_spot)
	if aperture <= 0.0:
		_fill = maxf(0.0, _fill - delta * 18.0)
		return
	var target := _investigation_spot.get_detection_point(hide_component.detection_height())
	var eye := threat_anchor.global_position + Vector3(0.0, 1.62, 0.0)
	var to_target := target - eye
	if to_target.length() <= 0.01:
		return
	var gaze := -threat_anchor.global_basis.z
	var within_cone := gaze.angle_to(to_target.normalized()) <= deg_to_rad(35.0)
	var visible := within_cone and _line_clear(eye, target)
	if visible:
		var crt_spill := crt_brightness * _investigation_spot.crt_visibility_factor
		if player != null and player.terminal_mode:
			crt_spill *= 1.15
		var visibility_multiplier := clampf(0.25 + 0.005 * global_light + 0.30 * crt_spill, 0.25, 1.05)
		var memory_reduction := 1.0 - 0.45 * _investigation_spot.memory_score / 100.0
		var fill_time := float(get_meta("base_fill_time", 8.0)) * memory_reduction
		_fill = minf(100.0, _fill + delta * (100.0 / maxf(0.1, fill_time)) * visibility_multiplier * aperture)
		if _fill >= 20.0 and not _suspicion_announced:
			_suspicion_announced = true
			GameEventBus.threat_cue.emit(4, threat_anchor.global_position)
		if _fill >= 100.0:
			hide_component.mark_discovered()
	else:
		_fill = maxf(0.0, _fill - delta * [18.0, 16.0, 14.0, 12.0][clampi(chapter_index - 1, 0, 3)])

func _line_clear(origin: Vector3, target: Vector3) -> bool:
	var world: World3D = player.get_world_3d() if player != null else get_viewport().world_3d
	if world == null:
		return true
	var query := PhysicsRayQueryParameters3D.create(origin, target, 1)
	if player is CollisionObject3D:
		query.exclude = [player.get_rid()]
	query.collide_with_areas = false
	query.collide_with_bodies = true
	return world.direct_space_state.intersect_ray(query).is_empty()

func _finish_search() -> void:
	_investigation_spot = null
	_fill = 0.0
	_goal = Vector3(3.80, 0.0, -7.0)
	_set_state(&"withdrawing")

func _find_spot(id: StringName) -> HidingSpot:
	for spot in spots:
		if is_instance_valid(spot) and spot.spot_id == id:
			return spot
	return null

func _nearest_spot(position: Vector3, max_distance: float = 1.35) -> HidingSpot:
	var best: HidingSpot
	var best_distance := INF
	for spot in spots:
		if not is_instance_valid(spot):
			continue
		var distance := spot.global_position.distance_to(position)
		if distance < best_distance:
			best = spot
			best_distance = distance
	return best if best_distance <= max_distance else null

func _set_state(next_state: StringName) -> void:
	if state_name == next_state:
		return
	state_name = next_state
	GameEventBus.threat_state_changed.emit(state_name)
