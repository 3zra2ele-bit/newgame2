extends CanvasLayer

@export var pixel_resolution: Vector2 = Vector2(480.0, 270.0)
@export_range(8.0, 64.0, 1.0) var color_levels: float = 32.0
@export_range(0.0, 1.0) var dither_strength: float = 0.12
@export_range(0.0, 0.06, 0.001) var shadow_lift: float = 0.042

func _ready() -> void:
	layer = 100
	var screen := ColorRect.new()
	screen.name = "PSX_Dither_Pass"
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/psx_screen_dither.gdshader") as Shader
	material.set_shader_parameter("pixel_resolution", pixel_resolution)
	material.set_shader_parameter("color_levels", color_levels)
	material.set_shader_parameter("dither_strength", dither_strength)
	material.set_shader_parameter("shadow_lift", shadow_lift)
	screen.material = material
	add_child(screen)
