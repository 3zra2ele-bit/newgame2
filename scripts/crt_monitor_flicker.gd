extends Node3D
class_name CRTMonitorFlicker

@export var screen_material: ShaderMaterial
@export var screen_light: SpotLight3D
@export var bounce_light: OmniLight3D

@export_range(0.0, 1.0, 0.01) var base_emission_energy: float = 0.95
@export_range(0.0, 5.0, 0.01) var base_screen_light_energy: float = 0.22
@export_range(0.0, 1.0, 0.005) var base_bounce_light_energy: float = 0.035

var _elapsed: float = 0.0
var _noise: FastNoiseLite = FastNoiseLite.new()
var _rare_dip: float = 1.0


func _ready() -> void:
    _noise.seed = 1307
    _noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
    _noise.frequency = 0.8

    if screen_material != null:
        screen_material.set_shader_parameter("emission_energy", base_emission_energy)
        screen_material.set_shader_parameter("crt_flicker", 1.0)
        screen_material.set_shader_parameter("crt_time", 0.0)


func _process(delta: float) -> void:
    _elapsed += delta

    # Slow phosphor fluctuation plus a much smaller high-frequency shimmer.
    var low_noise: float = _noise.get_noise_1d(_elapsed * 0.85)
    var shimmer: float = sin(_elapsed * 17.0) * 0.006 + sin(_elapsed * 31.0) * 0.003

    # Occasional tiny voltage dip. move_toward keeps the return smooth.
    if randf() < delta * 0.08:
        _rare_dip = randf_range(0.88, 0.96)
    _rare_dip = move_toward(_rare_dip, 1.0, delta * 2.4)

    var factor: float = clampf(1.0 + low_noise * 0.035 + shimmer, 0.86, 1.045) * _rare_dip
    var screen_factor: float = clampf(0.985 + low_noise * 0.018 + shimmer, 0.90, 1.03) * _rare_dip

    if screen_material != null:
        screen_material.set_shader_parameter("emission_energy", base_emission_energy * factor)
        screen_material.set_shader_parameter("crt_flicker", screen_factor)
        screen_material.set_shader_parameter("crt_time", _elapsed)

    if screen_light != null:
        screen_light.light_energy = base_screen_light_energy * factor

    if bounce_light != null:
        bounce_light.light_energy = base_bounce_light_energy * (0.99 + low_noise * 0.015)
