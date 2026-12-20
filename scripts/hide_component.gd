extends Node
class_name HideComponent

enum HideState { EXPOSED, ENTERING, HIDDEN, PEEKING, EXITING, DISCOVERED }

signal state_changed(old_state: StringName, new_state: StringName, spot_id: StringName)
signal fear_updated(value: float)
signal prompt_changed(text: String)

@export_range(0.0, 100.0, 1.0) var fear: float = 8.0
@export_range(0, 4, 1) var chapter_index: int = 1

var player: CharacterBody3D
var camera: Camera3D
var body_collision: CollisionShape3D
var hide_state: int = HideState.EXPOSED
var current_spot: HidingSpot
var lung_capacity: float = 100.0
var breath_locked: bool = false

var _e_pending: bool = false
var _e_action: StringName = &""
var _e_spot: HidingSpot
var _e_hold_time: float = 0.0
var _transition_time: float = 0.0
var _transition_duration: float = 0.0
var _transition_alignment: float = 0.0
var _transition_quiet: bool = false
var _transition_entering: bool = false
var _transition_cancelled: bool = false
var _transition_tween: Tween
var _cover_close_timer: SceneTreeTimer
var _saved_position: Vector3
var _saved_camera_position: Vector3
var _saved_camera_rotation: Vector3
var _saved_camera_fov: float = 76.0
var _saved_player_yaw: float = 0.0
var _hidden_yaw: float = 0.0
var _peek_cooldown: float = 0.0
var _posture_cooldown: float = 0.0
var _posture_down: bool = false
var _breath_held: bool = false
var _breath_recovery_delay: float = 0.0
var _overhold_grace: float = -1.0
var _gasp_lock_timer: float = 0.0
var _breathing_timer: float = 0.0
var _noise_generation: int = 0

func configure(player_node: CharacterBody3D, camera_node: Camera3D) -> void:
	player = player_node
	camera = camera_node
	body_collision = player.get_node_or_null("CollisionShape3D") as CollisionShape3D

func _process(delta: float) -> void:
	if _peek_cooldown > 0.0:
		_peek_cooldown = maxf(0.0, _peek_cooldown - delta)
	if _posture_cooldown > 0.0:
		_posture_cooldown = maxf(0.0, _posture_cooldown - delta)
	if _gasp_lock_timer > 0.0:
		_gasp_lock_timer = maxf(0.0, _gasp_lock_timer - delta)
	if _e_pending:
		_e_hold_time += delta
		if _e_hold_time >= 0.20:
			var action := _e_action
			var spot := _e_spot
			_e_pending = false
			_start_transition(action == &"enter", spot, true)
	if hide_state == HideState.ENTERING or hide_state == HideState.EXITING:
		_transition_time += delta
		return
	if hide_state == HideState.HIDDEN or hide_state == HideState.PEEKING:
		_update_breath(delta)
		_update_passive_breathing(delta)

func handle_e_pressed(target: Object) -> bool:
	if hide_state == HideState.ENTERING or hide_state == HideState.EXITING:
		if not _transition_cancelled and _transition_time <= _transition_alignment:
			_cancel_transition()
		return true
	if hide_state == HideState.DISCOVERED:
		return true
	if hide_state == HideState.HIDDEN or hide_state == HideState.PEEKING:
		_e_pending = true
		_e_action = &"exit"
		_e_spot = current_spot
		_e_hold_time = 0.0
		return true
	if hide_state != HideState.EXPOSED:
		return false
	var spot := _spot_from_target(target)
	if spot == null or not spot.can_enter(player):
		return false
	_e_pending = true
	_e_action = &"enter"
	_e_spot = spot
	_e_hold_time = 0.0
	return true

func handle_e_released() -> bool:
	if not _e_pending:
		return false
	var action := _e_action
	var spot := _e_spot
	var quick := _e_hold_time < 0.20
	_e_pending = false
	if quick:
		_start_transition(action == &"enter", spot, false)
	return true

func handle_context_key(event: InputEventKey) -> bool:
	if hide_state != HideState.HIDDEN and hide_state != HideState.PEEKING:
		return false
	if event.keycode == KEY_E:
		return true
	if event.keycode == KEY_SPACE:
		_breath_held = event.pressed and not event.echo and _gasp_lock_timer <= 0.0
		if not event.pressed:
			_breath_held = false
			_breath_recovery_delay = 0.75
		return true
	if event.keycode == KEY_Q:
		if event.pressed and not event.echo and hide_state == HideState.HIDDEN and _peek_cooldown <= 0.0:
			_set_state(HideState.PEEKING)
			_peek_cooldown = 2.0 if current_spot.spot_kind == &"counter" else 1.5
			var peek_pos := current_spot.peek_camera_anchor.position
			var tw := create_tween()
			tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tw.tween_property(camera, "position", peek_pos, 0.12)
		elif not event.pressed and hide_state == HideState.PEEKING:
			_set_state(HideState.HIDDEN)
			var tw := create_tween()
			tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw.tween_property(camera, "position", current_spot.hidden_camera_anchor.position, 0.20)
		return true
	if event.keycode == KEY_C and event.pressed and not event.echo and _posture_cooldown <= 0.0:
		_posture_down = not _posture_down
		_posture_cooldown = 1.2
		var target_pos := current_spot.hidden_camera_anchor.position + Vector3(0.0, -0.06 if _posture_down else 0.0, 0.0)
		var tw := create_tween()
		tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(camera, "position", target_pos, 0.30)
		var intensity := 0.12 if current_spot.spot_kind == &"counter" else 0.08
		var radius := 1.4 if current_spot.spot_kind == &"counter" else 1.0
		_emit_noise(&"posture_shift", intensity, radius)
		return true
	return false

func handle_mouse_motion(relative: Vector2) -> bool:
	if hide_state == HideState.ENTERING or hide_state == HideState.EXITING or hide_state == HideState.DISCOVERED:
		return true
	if hide_state != HideState.HIDDEN and hide_state != HideState.PEEKING:
		return false
	var yaw_limit := deg_to_rad(current_spot.look_yaw_limit_degrees if current_spot != null else 68.0)
	var pitch_min := deg_to_rad(current_spot.look_pitch_min_degrees if current_spot != null else -30.0)
	var pitch_max := deg_to_rad(current_spot.look_pitch_max_degrees if current_spot != null else 35.0)
	_hidden_yaw = clampf(_hidden_yaw - relative.x * 0.0019, -yaw_limit, yaw_limit)
	player.rotation.y = _saved_player_yaw + _hidden_yaw
	camera.rotation.x = clampf(camera.rotation.x - relative.y * 0.0019, pitch_min, pitch_max)
	return true

func _spot_from_target(target: Object) -> HidingSpot:
	if target is HidingSpot:
		return target as HidingSpot
	if target is Node:
		var node := target as Node
		if node.has_meta("hiding_spot"):
			return node.get_meta("hiding_spot") as HidingSpot
		if node is Area3D and (node as Area3D).get_parent() is HidingSpot:
			return (node as Area3D).get_parent() as HidingSpot
	return null

func _start_transition(entering: bool, spot: HidingSpot, quiet: bool) -> void:
	if spot == null or player == null or camera == null:
		return
	_noise_generation += 1
	_transition_entering = entering
	_transition_quiet = quiet
	_transition_time = 0.0
	_transition_cancelled = false
	_transition_alignment = spot.get_alignment_window(quiet)
	_transition_duration = spot.get_entry_time(quiet) if entering else spot.get_exit_time(quiet)
	_e_pending = false
	player.controls_enabled = false
	player.velocity = Vector3.ZERO
	if entering:
		current_spot = spot
		_saved_position = player.global_position
		_saved_camera_position = camera.position
		_saved_camera_rotation = camera.rotation
		_saved_camera_fov = camera.fov
		_saved_player_yaw = player.rotation.y
		_hidden_yaw = 0.0
		_posture_down = false
		_breath_held = false
		if body_collision != null:
			body_collision.set_deferred("disabled", true)
		_set_state(HideState.ENTERING)
		spot.open_cover(0.12 if quiet else 0.06)
		var close_delay := maxf(0.01, _transition_duration - spot.cover_duration)
		_cover_close_timer = get_tree().create_timer(close_delay)
		_cover_close_timer.timeout.connect(func() -> void:
			if is_instance_valid(spot) and hide_state == HideState.ENTERING:
				spot.close_cover(spot.cover_duration if quiet else 0.12)
		)
		var noise := spot.get_noise(quiet, true)
		var noise_delay := 0.62 if quiet and spot.spot_kind == &"counter" else 0.27 if not quiet and spot.spot_kind == &"table" else 0.32
		var noise_generation := _noise_generation
		get_tree().create_timer(noise_delay).timeout.connect(func() -> void:
			if noise_generation == _noise_generation and is_instance_valid(spot) and current_spot == spot and (hide_state == HideState.ENTERING or hide_state == HideState.HIDDEN):
				_emit_noise(&"hide_enter", float(noise["intensity"]), float(noise["radius"]), spot)
		)
		_transition_tween = create_tween()
		_transition_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_transition_tween.tween_property(player, "global_position", spot.global_position, _transition_duration)
		_transition_tween.parallel().tween_property(player, "rotation:y", spot.global_rotation.y, _transition_duration)
		_transition_tween.parallel().tween_property(camera, "position", spot.hidden_camera_anchor.position, _transition_duration)
		_transition_tween.parallel().tween_property(camera, "rotation", Vector3.ZERO, _transition_duration)
		_transition_tween.parallel().tween_property(camera, "fov", 56.0, minf(0.30, _transition_duration))
		_transition_tween.finished.connect(func() -> void:
			if hide_state != HideState.ENTERING:
				return
			_set_state(HideState.HIDDEN)
			spot.force_cover_closed()
			spot.mark_used(chapter_index)
			GameEventBus.hide_completed.emit(spot.spot_id, &"quiet" if quiet else &"quick")
			GameEventBus.fear_changed.emit(fear)
		)
	else:
		if current_spot != spot:
			current_spot = spot
		_set_state(HideState.EXITING)
		spot.open_cover(0.10 if quiet else 0.05)
		_transition_tween = create_tween()
		_transition_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_transition_tween.tween_property(player, "global_position", spot.exit_anchor.global_position, _transition_duration)
		_transition_tween.parallel().tween_property(player, "rotation:y", _saved_player_yaw, _transition_duration)
		_transition_tween.parallel().tween_property(camera, "position", _saved_camera_position, _transition_duration)
		_transition_tween.parallel().tween_property(camera, "rotation", _saved_camera_rotation, _transition_duration)
		_transition_tween.parallel().tween_property(camera, "fov", _saved_camera_fov, minf(0.30, _transition_duration))
		var noise := spot.get_noise(quiet, false)
		get_tree().create_timer(0.10).timeout.connect(func() -> void:
			if is_instance_valid(spot):
				_emit_noise(&"hide_exit", float(noise["intensity"]), float(noise["radius"]), spot)
		)
		_transition_tween.finished.connect(func() -> void:
			if hide_state != HideState.EXITING:
				return
			spot.close_cover(0.24)
			if body_collision != null:
				body_collision.set_deferred("disabled", false)
			_set_state(HideState.EXPOSED)
			current_spot = null
			player.controls_enabled = true
			_breath_held = false
		)
	var noise_on_commit := spot.get_noise(quiet, entering)
	GameEventBus.hide_committed.emit(spot.spot_id, &"quiet" if quiet else &"quick", float(noise_on_commit["intensity"]), float(noise_on_commit["radius"]))

func _cancel_transition() -> void:
	_noise_generation += 1
	_transition_cancelled = true
	if _transition_tween != null and _transition_tween.is_running():
		_transition_tween.kill()
	var spot := current_spot
	if _transition_entering:
		player.global_position = _saved_position
		player.rotation.y = _saved_player_yaw
		camera.position = _saved_camera_position
		camera.rotation = _saved_camera_rotation
		camera.fov = _saved_camera_fov
		if body_collision != null:
			body_collision.set_deferred("disabled", false)
		current_spot = null
		_set_state(HideState.EXPOSED)
		player.controls_enabled = true
	else:
		if spot != null:
			player.global_position = spot.global_position
		camera.position = spot.hidden_camera_anchor.position if spot != null else _saved_camera_position
		camera.rotation = Vector3.ZERO
		camera.fov = 56.0
		_set_state(HideState.HIDDEN)
		player.controls_enabled = false
	if spot != null:
		spot.force_cover_closed()
		_emit_noise(&"hide_cancel", 0.03, 0.8, spot)

func _update_breath(delta: float) -> void:
	if _breath_held and not breath_locked and _gasp_lock_timer <= 0.0:
		var base_seconds := [12.0, 11.0, 10.0, 9.0]
		var maximum: float = float(base_seconds[clampi(chapter_index - 1, 0, 3)]) * (1.0 - 0.55 * fear / 100.0)
		lung_capacity = maxf(0.0, lung_capacity - 100.0 * delta / maxf(0.1, maximum))
		if lung_capacity <= 0.0:
			if _overhold_grace < 0.0:
				_overhold_grace = 0.35
			else:
				_overhold_grace -= delta
				if _overhold_grace <= 0.0:
					_gasp()
	else:
		_overhold_grace = -1.0
		if _breath_recovery_delay > 0.0:
			_breath_recovery_delay = maxf(0.0, _breath_recovery_delay - delta)
		else:
			lung_capacity = minf(100.0, lung_capacity + 25.0 * delta)

func _gasp() -> void:
	_breath_held = false
	_overhold_grace = -1.0
	_gasp_lock_timer = 5.0
	lung_capacity = 0.0
	_add_fear(15.0)
	_emit_noise(&"breath_gasp", 1.0, 9.0)

func _update_passive_breathing(delta: float) -> void:
	if _breath_held:
		return
	_breathing_timer += delta
	var interval := 3.4 - 1.6 * fear / 100.0
	if _breathing_timer >= interval:
		_breathing_timer = 0.0
		var intensity := 0.04 + 0.0015 * fear
		var radius := 1.0 + 0.025 * fear
		_emit_noise(&"breathing", intensity, radius)

func _emit_noise(event_id: StringName, intensity: float, radius: float, spot: HidingSpot = null) -> void:
	var pos := player.global_position if player != null else Vector3.ZERO
	var id: StringName = spot.spot_id if spot != null else current_spot.spot_id if current_spot != null else &""
	GameEventBus.player_noise_emitted.emit(pos, event_id, intensity, radius, id)

func apply_fear_delta(delta: float) -> void:
	_add_fear(delta)

func _add_fear(delta: float) -> void:
	fear = clampf(fear + delta, 0.0, 100.0)
	fear_updated.emit(fear)
	GameEventBus.fear_changed.emit(fear)

func mark_discovered() -> void:
	if hide_state == HideState.DISCOVERED or current_spot == null:
		return
	var spot := current_spot
	_set_state(HideState.DISCOVERED)
	player.controls_enabled = false
	_breath_held = false
	if _transition_tween != null and _transition_tween.is_running():
		_transition_tween.kill()
	if body_collision != null:
		body_collision.set_deferred("disabled", true)
	spot.compromised = true
	spot.memory_score = 100.0
	spot.open_cover(0.12)
	_add_fear(16.0 if spot.spot_kind == &"counter" else 12.0)
	var fill := 100.0
	GameEventBus.discovery_committed.emit(spot.spot_id, fill, chapter_index)
	await get_tree().create_timer(2.4).timeout
	if not is_instance_valid(spot) or hide_state != HideState.DISCOVERED:
		return
	player.global_position = spot.exit_anchor.global_position
	player.rotation.y = spot.global_rotation.y
	camera.position = Vector3(0.0, 1.45, 0.0)
	camera.rotation = Vector3.ZERO
	camera.fov = _saved_camera_fov
	spot.close_cover(0.20)
	if body_collision != null:
		body_collision.set_deferred("disabled", false)
	current_spot = null
	_set_state(HideState.EXPOSED)
	player.controls_enabled = true

func is_hiding() -> bool:
	return hide_state == HideState.HIDDEN or hide_state == HideState.PEEKING

func is_control_locked() -> bool:
	return hide_state != HideState.EXPOSED

func detection_exposure(spot: HidingSpot) -> float:
	if spot == null or current_spot != spot:
		return 0.0
	match hide_state:
		HideState.ENTERING:
			var entry_progress := clampf(_transition_time / maxf(0.01, _transition_duration), 0.0, 1.0)
			return lerpf(1.0, spot.get_aperture(false), entry_progress)
		HideState.EXITING:
			var exit_progress := clampf(_transition_time / maxf(0.01, _transition_duration), 0.0, 1.0)
			return lerpf(spot.get_aperture(false), 1.0, exit_progress)
		HideState.PEEKING:
			return spot.get_aperture(true)
		HideState.HIDDEN:
			return spot.get_aperture(false)
		_:
			return 0.0

func detection_height() -> float:
	if current_spot == null:
		return 0.42
	return current_spot.hidden_camera_height + (0.10 if hide_state == HideState.PEEKING else 0.0)

func state_name() -> StringName:
	match hide_state:
		HideState.ENTERING: return &"entering"
		HideState.HIDDEN: return &"hidden"
		HideState.PEEKING: return &"peeking"
		HideState.EXITING: return &"exiting"
		HideState.DISCOVERED: return &"discovered"
		_: return &"exposed"

func _set_state(new_state: int) -> void:
	if hide_state == new_state:
		return
	var old_name := state_name()
	hide_state = new_state
	var spot_id: StringName = current_spot.spot_id if current_spot != null else &""
	var new_name := state_name()
	state_changed.emit(old_name, new_name, spot_id)
	GameEventBus.hide_state_changed.emit(spot_id, old_name, new_name)
