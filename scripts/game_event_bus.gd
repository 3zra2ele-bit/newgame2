extends Node

signal hide_state_changed(spot_id: StringName, old_state: StringName, new_state: StringName)
signal hide_committed(spot_id: StringName, mode: StringName, intensity: float, radius_m: float)
signal hide_completed(spot_id: StringName, mode: StringName)
signal player_noise_emitted(source_position: Vector3, event_id: StringName, intensity: float, radius_m: float, spot_id: StringName)
signal room_event_started(event_id: StringName, source_position: Vector3, intensity: float, radius_m: float)
signal threat_state_changed(state_name: StringName)
signal threat_cue(tier: int, world_position: Vector3)
signal threat_all_clear
signal discovery_committed(spot_id: StringName, fill_at_discovery: float, chapter_index: int)
signal fear_changed(fear_value: float)
