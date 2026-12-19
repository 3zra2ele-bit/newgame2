extends Node
class_name AudioHorrorManager

var _streams: Dictionary = {}
var _fridge_player: AudioStreamPlayer3D
var _master_muted: bool = false

func _ready() -> void:
	var names: Array[String] = ["footstep", "door_knock", "object_fall", "fridge_hum", "crt_static", "keyboard", "heartbeat", "door_creak"]
	for sound_name: String in names:
		var path: String = "res://assets/audio/" + sound_name + ".wav"
		if ResourceLoader.exists(path):
			var loaded_stream: AudioStream = load(path) as AudioStream
			if loaded_stream != null:
				_streams[sound_name] = loaded_stream

func play_at(sound_name: String, world_position: Vector3, occluded: bool = false, pitch_override: float = -1.0) -> void:
	if not _streams.has(sound_name):
		return
	var player := AudioStreamPlayer3D.new()
	player.name = "SFX_" + sound_name
	player.stream = _streams[sound_name] as AudioStream
	player.unit_size = 4.5
	player.max_distance = 28.0
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	player.volume_db = -9.0 if occluded else -2.0
	player.attenuation_filter_cutoff_hz = 1500.0 if occluded else 5000.0
	player.attenuation_filter_db = -30.0 if occluded else -24.0
	player.pitch_scale = pitch_override * randf_range(0.97, 1.03) if pitch_override > 0.0 else randf_range(0.94, 1.06)
	add_child(player)
	player.global_position = world_position
	player.finished.connect(player.queue_free)
	player.play()

func start_fridge_hum(world_position: Vector3) -> void:
	if not _streams.has("fridge_hum") or is_instance_valid(_fridge_player):
		return
	_fridge_player = AudioStreamPlayer3D.new()
	_fridge_player.name = "FridgeHum"
	_fridge_player.stream = _streams["fridge_hum"] as AudioStream
	var wav: AudioStreamWAV = _fridge_player.stream as AudioStreamWAV
	if wav != null:
		wav.loop_begin = 0
		wav.loop_end = int(wav.data.size() / 2)
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_fridge_player.volume_db = -17.0
	_fridge_player.unit_size = 3.0
	_fridge_player.max_distance = 15.0
	_fridge_player.attenuation_filter_cutoff_hz = 3200.0
	add_child(_fridge_player)
	_fridge_player.global_position = world_position
	_fridge_player.play()

func play_heartbeat(world_position: Vector3) -> void:
	play_at("heartbeat", world_position, false)

func toggle_mute() -> bool:
	_master_muted = not _master_muted
	var master_index := AudioServer.get_bus_index("Master")
	if master_index >= 0:
		AudioServer.set_bus_mute(master_index, _master_muted)
	return _master_muted


func _exit_tree() -> void:
	if is_instance_valid(_fridge_player):
		_fridge_player.stop()
		_fridge_player.stream = null
		_fridge_player = null
