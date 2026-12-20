extends Node3D
class_name ApartmentGenerator

const PLAYER_SCRIPT = preload("res://scripts/player_controller.gd")
const AUDIO_SCRIPT = preload("res://scripts/audio_horror_manager.gd")
const MYSTERY_SCRIPT = preload("res://scripts/pc_mystery_system.gd")
const TERMINAL_SCENE = preload("res://scenes/pc_terminal.tscn")
const CRT_FLICKER_SCRIPT = preload("res://scripts/crt_monitor_flicker.gd")
const TARIQ_CLUE_SCRIPT = preload("res://scripts/tariq_clue.gd")
const HIDING_SPOT_SCRIPT = preload("res://scripts/hiding_spot.gd")
const THREAT_DIRECTOR_SCRIPT = preload("res://scripts/threat_director.gd")

var player: PlayerController
var audio_manager: AudioHorrorManager
var mystery: PCMysterySystem
var threat_director: ThreatDirector
var hiding_spots: Array[HidingSpot] = []
var game_light: float = 72.0
var game_disk: float = 100.0
var game_trust: float = 35.0
var game_clock_seconds: float = 3.0 * 3600.0 + 12.0 * 60.0
var game_fear: float = 8.0
var tariq_clue: TariqClue
var has_found_tariq_clue: bool = false
@export var tariq_clue_password: String = "1998"
var post_process: CanvasLayer
var _materials: Dictionary = {}
var _grunge_texture: Texture2D
var _bulb_light: OmniLight3D
var _window_light: OmniLight3D
var _fridge_position := Vector3(0.62, 0.90, -3.90)
var _front_door_position := Vector3(3.80, 1.05, -7.00)
var _falling_mug: RigidBody3D
var _message_label: Label
var _prompt_label: Label
var _reticle_dot: ColorRect
var _reticle_focus: float = 0.0
var _ecg_line: Line2D
var _message_timer: float = 0.0
var _scare_clock: float = 0.0
var _scare_stage: int = 0
var _stress: float = 0.0
var _pause_layer: CanvasLayer
var _pause_column: VBoxContainer
var _pause_open: bool = false
var _scanlines_on: bool = true
var _audio_muted: bool = false
var _door_bodies: Array[StaticBody3D] = []
var _terminal: Node3D
var _monitor_screen: Node3D
var _blender_set: Node3D
var _crt_seated_fill: OmniLight3D
var _crt_fill_tween: Tween

func _ready() -> void:
	randomize()
	post_process = get_node_or_null("PSXPostProcess") as CanvasLayer
	_build_world_environment()
	_build_blender_apartment()
	_build_player()
	_build_hiding_spots()
	_create_tariq_clue()
	_build_psx_apartment_lights()
	_build_audio()
	_build_threat_director()
	_start_ambience()
	_build_terminal()
	_create_pc_interactable()
	_build_hud()
	_build_pause_menu()
	if player != null:
		player.interaction_requested.connect(_on_interaction_requested)
		player.footstep_requested.connect(_on_footstep_requested)
		player.pause_requested.connect(_open_pause_menu)


func _process(delta: float) -> void:
	if not _pause_open:
		game_clock_seconds = minf(5.0 * 3600.0, game_clock_seconds + delta)
	_update_hud(delta)
	if threat_director != null:
		threat_director.crt_brightness = _get_crt_screen_brightness()
	if not _pause_open and (player == null or not player.external_ui_active) and (mystery == null or not mystery.active):
		_update_scary_events(delta)

func _get_crt_screen_brightness() -> float:
	if mystery == null or not mystery.active:
		return 0.18
	match mystery.current_page:
		"HOME": return 1.0
		"DECRYPT": return 0.92
		"LOGS", "VOICE", "MAIL": return 0.78
		_: return 0.58

func _build_psx_apartment_lights() -> void:
	# Existing kitchen practical.
	var kitchen_key := OmniLight3D.new()
	kitchen_key.name = "Kitchen_Warm_Key"
	kitchen_key.position = Vector3(1.55, 2.14, -4.34)
	kitchen_key.light_color = Color(1.0, 0.82, 0.62, 1.0)
	kitchen_key.light_energy = 1.0
	kitchen_key.omni_range = 13.5
	kitchen_key.omni_attenuation = 1.1
	kitchen_key.light_specular = 0.18
	kitchen_key.shadow_enabled = true
	kitchen_key.shadow_bias = 0.08
	kitchen_key.shadow_normal_bias = 1.0
	kitchen_key.shadow_blur = 0.35
	kitchen_key.light_cull_mask = 0xFFFFFFFF
	add_child(kitchen_key)

	# Window-side low-energy bounce.
	var cool_bounce := OmniLight3D.new()
	cool_bounce.name = "Window_Cool_Bounce"
	cool_bounce.position = Vector3(-0.36, 1.76, -2.20)
	cool_bounce.light_color = Color(0.38, 0.44, 0.58, 1.0)
	cool_bounce.light_energy = 0.18
	cool_bounce.omni_range = 3.8
	cool_bounce.omni_attenuation = 1.5
	cool_bounce.light_specular = 0.0
	cool_bounce.shadow_enabled = false
	cool_bounce.light_cull_mask = 0xFFFFFFFF
	add_child(cool_bounce)

	# Broad living-room bounce fill.
	var living_fill := OmniLight3D.new()
	living_fill.name = "LivingRoom_Bounce_Fill"
	living_fill.position = Vector3(3.30, 1.55, -2.60)
	living_fill.light_color = Color(0.72, 0.66, 0.56, 1.0)
	living_fill.light_energy = 0.32
	living_fill.omni_range = 8.5
	living_fill.omni_attenuation = 1.25
	living_fill.light_specular = 0.0
	living_fill.shadow_enabled = false
	living_fill.light_cull_mask = 0xFFFFFFFF
	add_child(living_fill)

	# Ceiling fan is centered at (3.6, 2.4, -2.8) in the imported Godot map.
	# The lower motor cap ends at Y=2.2875, so this tiny bulb hangs just below it.
	var fan_fixture := Node3D.new()
	fan_fixture.name = "LivingRoom_FanFixture"
	fan_fixture.position = Vector3(3.60, 0.0, -2.80)
	add_child(fan_fixture)

	var fan_bulb := MeshInstance3D.new()
	fan_bulb.name = "LivingRoom_Fan_Bulb"
	var bulb_mesh := SphereMesh.new()
	bulb_mesh.radius = 0.052
	bulb_mesh.height = 0.104
	bulb_mesh.radial_segments = 8
	bulb_mesh.rings = 4
	fan_bulb.mesh = bulb_mesh
	fan_bulb.position = Vector3(0.0, 2.18, 0.0)

	var bulb_material := StandardMaterial3D.new()
	bulb_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	bulb_material.albedo_color = Color(1.0, 0.78, 0.48, 1.0)
	bulb_material.roughness = 0.78
	bulb_material.emission_enabled = true
	bulb_material.emission = Color(1.0, 0.62, 0.28, 1.0)
	bulb_material.emission_energy_multiplier = 1.15
	fan_bulb.material_override = bulb_material
	fan_fixture.add_child(fan_bulb)

	# Soft, shadowless tungsten OmniLight directly beneath the fan motor.
	# Shadows are disabled to avoid hard fan-blade shadow clipping on the couch and floor.
	var fan_light := OmniLight3D.new()
	fan_light.name = "LivingRoom_CeilingFan_TungstenLight"
	fan_light.position = Vector3(0.0, 2.08, 0.0)
	fan_light.light_color = Color(1.0, 0.85, 0.66, 1.0)
	fan_light.light_energy = 0.68
	fan_light.omni_range = 5.8
	fan_light.omni_attenuation = 1.4
	fan_light.light_specular = 0.12
	fan_light.shadow_enabled = false
	fan_light.light_cull_mask = 0xFFFFFFFF
	fan_fixture.add_child(fan_light)

func _build_blender_apartment() -> void:
	# Import the complete procedural Blender set without rebuilding a second apartment.
	var model_resource: Resource = load("res://assets/3d/blue_thursday_apartment_live_v2.glb")
	if model_resource == null or not (model_resource is PackedScene):
		push_error("Blender apartment GLB could not be loaded. Falling back to the procedural apartment.")
		_build_apartment_shell()
		_build_furniture_and_props()
		return

	_blender_set = (model_resource as PackedScene).instantiate() as Node3D
	if _blender_set == null:
		push_error("Blender apartment scene root is not Node3D.")
		_build_apartment_shell()
		_build_furniture_and_props()
		return

	_blender_set.name = "BlenderApartmentSet"
	add_child(_blender_set)
	_apply_blender_psx_textures()
	_hide_first_person_tim_meshes()
	_build_blender_collisions()
	_bind_blender_doors()

	var screen_node := _blender_set.find_child("CRT_Glass_Screen", true, false) as MeshInstance3D
	if screen_node == null:
		screen_node = _blender_set.find_child("CRT glass face", true, false) as MeshInstance3D
	if screen_node == null:
		screen_node = _blender_set.find_child("CRT glass face_Mesh", true, false) as MeshInstance3D
	_monitor_screen = screen_node
	if _monitor_screen == null:
		push_error("Could not find CRT_Glass_Screen in the imported Blender apartment.")



func _hide_first_person_tim_meshes() -> void:
	if _blender_set == null:
		return
	var hidden_names: Array[String] = [
		"Tim hoodie torso",
		"Tim hood and head",
		"Tim face in screen shadow",
		"Hood shadow brim",
		"Tim left sleeve",
		"Tim right sleeve",
		"Tim left hand",
		"Tim right hand"
	]
	for node_name: String in hidden_names:
		var visual := _blender_set.find_child(node_name, true, false) as VisualInstance3D
		if visual != null:
			visual.visible = false


func _apply_blender_psx_textures() -> void:
	if _blender_set == null:
		return

	var shader := load("res://shaders/psx_shaded_material.gdshader") as Shader
	if shader == null:
		push_error("Could not load PSX shaded material shader.")
		return

	var mesh_count := 0
	var surface_count := 0
	for node in _blender_set.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue

		# These are static apartment meshes; protect them from erroneous occlusion bounds.
		mesh_instance.ignore_occlusion_culling = true
		mesh_instance.extra_cull_margin = 2.0
		mesh_instance.layers = mesh_instance.layers | 1

		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var source_material := mesh_instance.get_active_material(surface_index)
			var source_name := source_material.resource_name if source_material != null else ""

			var material := ShaderMaterial.new()
			material.shader = shader
			material.set_shader_parameter("base_color", _blender_surface_color(source_name))
			material.set_shader_parameter("use_albedo_texture", false)
			material.set_shader_parameter("use_roughness_texture", false)
			material.set_shader_parameter("use_normal_texture", false)
			material.set_shader_parameter("roughness_value", 0.92)
			material.set_shader_parameter("normal_strength", 0.28)
			material.set_shader_parameter("vertex_snap_resolution", Vector2(480.0, 270.0))
			material.set_shader_parameter("vertex_snap_strength", 0.0)
			material.set_shader_parameter("vertex_jitter_pixels", 0.0)
			mesh_instance.set_surface_override_material(surface_index, material)
			surface_count += 1

		mesh_count += 1

	print("PSX SHADED MATERIALS: ", surface_count, " surfaces on ", mesh_count, " meshes")

func _blender_surface_color(material_name: String) -> Color:
	var palette: Dictionary = {
		"PSX | oxidized dark steel and brass": Color(0.18, 0.17, 0.14),
		"PSX | old stained dark timber": Color(0.105, 0.066, 0.040),
		"PSX | faded olive mustard vertical striped damp wallpaper": Color(0.27, 0.235, 0.135),
		"PSX | bathroom stained plaster interior": Color(0.205, 0.188, 0.151),
		"PSX | damp charcoal bathroom tile and grout": Color(0.092, 0.105, 0.108),
		"PSX | yellowed pawn paper and notebook stock": Color(0.43, 0.345, 0.225),
		"PSX | dark smoked reflective mirror glass": Color(0.035, 0.047, 0.047),
		"PSX | stained aged porcelain": Color(0.37, 0.355, 0.292),
		"PSX | faded thrift upholstery cloth": Color(0.18, 0.165, 0.132),
		"PSX | charcoal soot ceiling": Color(0.060, 0.064, 0.060),
		"PSX | yellowed 90s ABS plastic": Color(0.35, 0.292, 0.198),
		"MAT_CRT_Screen_GodotOverlay": Color(0.005, 0.007, 0.009),
		"CRT UI | warning red": Color(0.90, 0.018, 0.012),
		"PSX | dark worn varnished wood planks": Color(0.135, 0.078, 0.040),
		"PartB | fridge yellowed enamel": Color(0.46, 0.43, 0.34),
		"PartB | fridge door enamel": Color(0.53, 0.49, 0.38),
		"PartB | fridge door gasket": Color(0.065, 0.060, 0.050),
		"PartB | oxidized fridge handles": Color(0.15, 0.15, 0.13),
		"PartB | old yellow sticky paper": Color(0.56, 0.46, 0.27),
		"PartB | grey duct tape": Color(0.25, 0.24, 0.21),
		"PartB | cereal carton faded red": Color(0.43, 0.12, 0.085),
		"PartB | cereal carton faded blue": Color(0.15, 0.205, 0.235),
		"PartB | cereal carton print": Color(0.18, 0.16, 0.12),
		"PartB | can aluminium rims": Color(0.28, 0.29, 0.27),
		"PartB | lamp cloth cord": Color(0.075, 0.068, 0.055),
		"PartB | dull stainless steel": Color(0.20, 0.21, 0.19),
		"PartB | tungsten bulb amber": Color(0.95, 0.34, 0.065),
		"PartB | can faded print": Color(0.42, 0.35, 0.24),
		"PartB | black drip coffee maker": Color(0.035, 0.040, 0.038),
		"PartB | coffee pot smoked glass": Color(0.060, 0.068, 0.065),
		"PartB | dark coffee": Color(0.045, 0.022, 0.010),
		"PartB | utensil jar cream ceramic": Color(0.39, 0.35, 0.27),
		"PartB | cabinet recessed shadow": Color(0.035, 0.030, 0.024),
		"PartB | utensil dark metal": Color(0.105, 0.11, 0.10),
		"PartB | detergent faded plastic": Color(0.32, 0.31, 0.24),
		"PartB | soap pump dark plastic": Color(0.045, 0.050, 0.045),
		"PartB | stainless double sink": Color(0.24, 0.25, 0.23),
		"PartB | sink dark enamel basin": Color(0.035, 0.045, 0.045),
		"PartB | off-white stained cabinet": Color(0.42, 0.39, 0.31),
		"PartB | worn laminate countertop": Color(0.30, 0.26, 0.19),
		"PartB | laminate chipped edge": Color(0.17, 0.125, 0.075),
		"PartB | aged cabinet dishes": Color(0.40, 0.37, 0.30),
		"PSX | stained cork and bottle caps": Color(0.24, 0.15, 0.075),
		"PSX | rusted toolbox red enamel": Color(0.36, 0.075, 0.045),
		"PSX | oxidized tool steel": Color(0.14, 0.15, 0.14),
		"PSX | damp battered cardboard": Color(0.28, 0.20, 0.12),
		"PSX | dirty kraft packing tape": Color(0.34, 0.26, 0.15),
		"PSX | damp yellowed newsprint": Color(0.40, 0.32, 0.20),
		"PSX | filthy frayed cotton rag": Color(0.18, 0.17, 0.14),
		"PSX | faded desaturated blue aluminium": Color(0.14, 0.18, 0.20),
		"PSX | faded oxide-red aluminium": Color(0.32, 0.085, 0.055),
		"PSX | tarnished dull aluminium": Color(0.20, 0.20, 0.18),
		"PSX | dusty dark bottle glass": Color(0.035, 0.07, 0.060),
		"PSX | faded mustard flashlight enamel": Color(0.38, 0.29, 0.095),
		"PSX | muddy cracked workboot leather": Color(0.16, 0.095, 0.055),
		"PSX | old newspaper ink": Color(0.10, 0.095, 0.080),
		"PSX | yellowed beige heater enamel": Color(0.34, 0.29, 0.19),
		"PSX | stained charcoal refuse bin": Color(0.075, 0.080, 0.073),
		"PSX | crinkled black refuse polyethylene": Color(0.025, 0.030, 0.028),
		"CRT UI | phosphor green": Color(0.20, 0.84, 0.40)
	}
	if palette.has(material_name):
		return palette[material_name]
	var key := material_name.to_lower()
	if key.contains("curve") or key.contains("cable") or key.contains("cord"):
		return Color(0.035, 0.040, 0.038)
	if key.contains("wood") or key.contains("timber") or key.contains("plank"):
		return Color(0.12, 0.075, 0.045)
	if key.contains("metal") or key.contains("steel") or key.contains("aluminium"):
		return Color(0.16, 0.17, 0.16)
	if key.contains("paper") or key.contains("news") or key.contains("cardboard"):
		return Color(0.38, 0.30, 0.19)
	if key.contains("cloth") or key.contains("fabric") or key.contains("rag"):
		return Color(0.18, 0.17, 0.14)
	return Color(0.22, 0.205, 0.17)


func _blender_surface_profile(material_name: String) -> float:
	var key := material_name.to_lower()
	if key.contains("wood") or key.contains("timber") or key.contains("plank"):
		return 1.0
	if key.contains("wallpaper"):
		return 2.0
	if key.contains("tile") or key.contains("grout"):
		return 3.0
	if key.contains("cloth") or key.contains("fabric") or key.contains("rag") or key.contains("upholstery") or key.contains("cotton"):
		return 4.0
	if key.contains("metal") or key.contains("steel") or key.contains("aluminium"):
		return 5.0
	if key.contains("paper") or key.contains("news") or key.contains("cardboard") or key.contains("tape"):
		return 6.0
	return 0.0


func _build_blender_collisions() -> void:
	if _blender_set == null:
		return

	# Colliders are derived from the current 7.60m x 7.20m Blender apartment.
	# Structural surfaces use triangle meshes to preserve the actual doorways and L-shaped divider.
	var collision_names: Array[String] = [
		"Wall_Left_Front",
		"Wall_Left_Rear",
		"Wall_Left_Window_Sill_Block",
		"Wall_Left_Window_Header_Block",
		"Wall_Right_Exterior",
		"Wall_Back_Left",
		"Wall_Back_Right",
		"Wall_Back_Exit_Header",
		"Wall_Front_Exterior_Toggle",
		"Hall_Left_Full_Wall",
		"Hall_Right_Wall_Front_Pier",
		"Hall_Right_Wall_Back_Pier",
		"Hall_Right_Wall_Door_Header",
		"Bathroom_Front_Enclosure_Wall_Y4.60",
		"Kitchen_Half_Wall_Right",
		"Kitchen_Half_Wall_Right_Return_To_Hallway",
		"Kitchen_Half_Wall_Dark_Wood_Ledge",
		"Kitchen_Half_Wall_Right_Return_Wood_Cap",
		"Apartment_Exit_Door_Locked",
		"Bathroom_Door_Slab_0.83x2.06_15deg_Ajar"
	]

	var triangle_prefixes: Array[String] = [
		"Wall_",
		"Hall_",
		"Bathroom_Front_",
		"Kitchen_Half_Wall",
		"Kitchen | L-shaped"
	]
	var added_count: int = 0
	for mesh_name: String in collision_names:
		var mesh_node := _blender_set.find_child(mesh_name, true, false) as MeshInstance3D
		if mesh_node == null or mesh_node.mesh == null:
			continue

		var local_bounds: AABB = mesh_node.get_aabb()
		if local_bounds.size.length() < 0.02:
			continue

		var body := StaticBody3D.new()
		body.name = "Collision_" + mesh_name.replace(" ", "_").replace("|", "")
		body.collision_layer = 1
		body.collision_mask = 1
		add_child(body)
		body.global_transform = mesh_node.global_transform

		var collision := CollisionShape3D.new()
		collision.name = "GeometryCollision"
		var shape: Shape3D = null
		var use_triangle_mesh: bool = false
		for prefix: String in triangle_prefixes:
			if mesh_name.begins_with(prefix):
				use_triangle_mesh = true
				break

		if use_triangle_mesh:
			shape = mesh_node.mesh.create_trimesh_shape()
		if shape == null:
			var box := BoxShape3D.new()
			box.size = local_bounds.size
			shape = box
			collision.position = local_bounds.position + local_bounds.size * 0.5

		collision.shape = shape
		body.add_child(collision)
		body.set_meta("source_mesh", mesh_name)
		body.add_to_group("apartment_collision")
		added_count += 1

	if added_count == 0:
		push_error("No Blender apartment colliders were created; check imported GLB mesh names.")
	else:
		print("Blender apartment collision meshes: ", added_count)

	# Reliable floor collider independent of imported GLB triangulation/orientation.
	# The visible Blender floor remains untouched; this thin box sits directly beneath it.
	var floor_body := StaticBody3D.new()
	floor_body.name = "Apartment_Floor_Safety_Collision"
	floor_body.collision_layer = 1
	floor_body.collision_mask = 1
	floor_body.position = Vector3(3.80, -0.105, -3.60)
	var floor_shape := CollisionShape3D.new()
	floor_shape.name = "FullApartmentFloorShape"
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(7.72, 0.21, 7.32)
	floor_shape.shape = floor_box
	floor_body.add_child(floor_shape)
	floor_body.add_to_group("apartment_collision")
	add_child(floor_body)
	print("Apartment safety floor collider: active (7.72m x 7.32m)")


func _add_box_collision(parent_body: StaticBody3D, shape_name: String, center: Vector3, dimensions: Vector3) -> void:
	var collision := CollisionShape3D.new()
	collision.name = shape_name
	var box_shape := BoxShape3D.new()
	box_shape.size = dimensions
	collision.shape = box_shape
	collision.position = center
	parent_body.add_child(collision)


func _bind_blender_doors() -> void:
	# The apartment exit is permanently locked and the bathroom door is authored ajar.
	# Both imported meshes remain static; their collision shapes are created from the GLB.
	var exit_mesh := _blender_set.find_child("Apartment_Exit_Door_Locked", true, false)
	if exit_mesh != null:
		exit_mesh.set_meta("Locked_Exit", true)
		exit_mesh.set_meta("Can_Open", false)


func _bind_blender_door(hinge_name: String, door_name: String, width: float, local_center: Vector3, base_rotation: float, open_delta: float, initial_rotation: float) -> void:
	if _blender_set == null:
		return
	var hinge := _blender_set.find_child(hinge_name, true, false) as Node3D
	if hinge == null:
		push_warning("Missing imported door hinge: " + hinge_name)
		return

	hinge.rotation.y = initial_rotation
	var body := AnimatableBody3D.new()
	body.name = door_name
	body.sync_to_physics = true
	body.collision_layer = 1
	body.collision_mask = 1
	body.position = local_center
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, 2.12, 0.12)
	collision.shape = box
	body.add_child(collision)

	body.set_meta("kind", "door")
	body.set_meta("door_node", hinge)
	body.set_meta("door_base_rotation", base_rotation)
	body.set_meta("door_open_delta", open_delta)
	body.set_meta("door_open", true)
	hinge.add_child(body)
	_door_bodies.append(body)


func _create_pc_interactable() -> void:
	if _monitor_screen == null or not (_monitor_screen is MeshInstance3D):
		push_warning("PC interaction collider skipped: CRT_Glass_Screen is unavailable.")
		return

	var screen_mesh := _monitor_screen as MeshInstance3D
	var screen_bounds: AABB = screen_mesh.get_aabb()
	# Use the imported local transforms: descendants may not have completed enter-tree
	# notifications yet while the apartment generator is inside _ready().
	var screen_transform: Transform3D = _blender_set.transform * screen_mesh.transform
	var screen_center: Vector3 = screen_transform * screen_bounds.get_center()
	var pc_body := StaticBody3D.new()
	pc_body.name = "M13ComputerInteraction"
	pc_body.position = screen_center + Vector3(-0.09, 0.0, 0.0)
	pc_body.collision_layer = 1
	pc_body.collision_mask = 1

	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.20, 0.46, 0.58)
	collision.shape = box
	pc_body.add_child(collision)
	pc_body.set_meta("kind", "pc")
	add_child(pc_body)


func _build_blender_practicals() -> void:
	# Godot-side practicals follow the imported Blender room (Blender Y -> Godot -Z).
	_bulb_light = _add_omni("KitchenBareBulb", Vector3(1.55, 2.14, -4.34), Color(1.0, 0.48, 0.23), 1.10, 4.8)
	_window_light = _add_omni("StreetlightThroughBlinds", Vector3(-0.36, 1.76, -2.20), Color(0.34, 0.47, 0.72), 0.90, 5.8)
	_add_omni("CRTColdCyanBounce", Vector3(6.72, 1.28, -2.15), Color(0.22, 0.72, 1.0), 0.75, 2.2)
	_add_omni("ATXBlueStatusBounce", Vector3(7.12, 1.04, -2.85), Color(0.10, 0.43, 1.0), 0.28, 1.2)
	_add_omni("LivingRoomLowWarmPractical", Vector3(3.20, 1.55, -2.25), Color(0.74, 0.43, 0.22), 0.38, 4.0)
	_add_omni("BathroomWeakGreenPractical", Vector3(5.50, 1.75, -6.75), Color(0.48, 0.60, 0.43), 0.42, 2.6)
	_add_omni("HallwayColdFill", Vector3(3.80, 1.65, -6.65), Color(0.32, 0.43, 0.50), 0.18, 2.8)


func _create_grunge_texture() -> void:
	var image := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 130013
	for y in range(256):
		for x in range(256):
			var coarse := sin(float(x) * 0.075) * cos(float(y) * 0.057)
			var noise := rng.randf_range(-0.24, 0.24)
			var value := clampf(0.63 + coarse * 0.08 + noise, 0.2, 0.94)
			if rng.randf() > 0.996:
				value *= 0.35
			image.set_pixel(x, y, Color(value, value, value, 1.0))
	_grunge_texture = ImageTexture.create_from_image(image)

func _material(tint: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/psx_spatial.gdshader") as Shader
	material.set_shader_parameter("albedo_tex", _grunge_texture)
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("vertex_grid", 300.0)
	material.set_shader_parameter("texture_wobble", 0.0011)
	material.set_shader_parameter("surface_grain", 0.04)
	return material

func _build_world_environment() -> void:
	var world := WorldEnvironment.new()
	world.name = "ApartmentWorld"

	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.0, 0.0, 0.0, 1.0)

	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# Cool charcoal-blue ambient light: readable furniture silhouettes without flattening.
	environment.ambient_light_color = Color(0.44, 0.49, 0.60, 1.0)
	environment.ambient_light_energy = 0.19
	environment.ambient_light_sky_contribution = 0.0

	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.0
	environment.glow_enabled = false

	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = Color(0.035, 0.040, 0.055, 1.0)
	environment.fog_light_energy = 0.70
	environment.fog_density = 0.012
	environment.fog_depth_begin = 9.0
	environment.fog_depth_end = 18.0
	environment.fog_depth_curve = 1.15
	environment.fog_sky_affect = 0.0

	world.environment = environment
	add_child(world)

func _build_apartment_shell() -> void:
	_make_box("ApartmentFloor", Vector3(0.0, -0.14, 0.0), Vector3(14.0, 0.28, 12.0), Color(0.22, 0.19, 0.16), true)
	_make_box("Ceiling", Vector3(0.0, 2.86, 0.0), Vector3(14.0, 0.18, 12.0), Color(0.16, 0.17, 0.16), false)
	var wall := Color(0.25, 0.23, 0.20)
	var dirty_wall := Color(0.20, 0.22, 0.20)
	_make_box("OuterWestWall", Vector3(-6.95, 1.4, 0.0), Vector3(0.2, 2.8, 12.0), wall, true)
	_make_box("OuterEastWall", Vector3(6.95, 1.4, 0.0), Vector3(0.2, 2.8, 12.0), wall, true)
	_make_box("OuterNorthWall", Vector3(0.0, 1.4, -5.95), Vector3(14.0, 2.8, 0.2), wall, true)
	# Centered entrance: easy to find from the starting position, with a clear exit landing outside.
	_make_box("FrontWallLeft", Vector3(-3.85, 1.4, 5.95), Vector3(6.3, 2.8, 0.2), wall, true)
	_make_box("FrontWallRight", Vector3(3.75, 1.4, 5.95), Vector3(6.5, 2.8, 0.2), wall, true)
	_create_door("FrontDoor", Vector3(-0.7, 0.0, 5.84), 1.2, 0.0, -1.22)
	_make_box("ExteriorLanding", Vector3(-0.1, -0.14, 7.85), Vector3(3.6, 0.28, 4.0), Color(0.12, 0.13, 0.13), true)
	_make_box("ExteriorStep", Vector3(-0.1, -0.28, 6.15), Vector3(2.0, 0.12, 0.55), Color(0.16, 0.15, 0.13), true)

	# Kitchen divider with a narrow doorway.
	_make_box("KitchenDividerA", Vector3(-3.8, 1.4, -1.35), Vector3(6.2, 2.8, 0.16), dirty_wall, true)
	_make_box("KitchenDividerB", Vector3(0.65, 1.4, -1.35), Vector3(0.5, 2.8, 0.16), dirty_wall, true)
	_create_door("KitchenDoor", Vector3(-0.7, 0.0, -1.35), 1.1, 0.0, 1.18, true)

	# Bedroom partition. The doorway is intentionally tight.
	_make_box("BedroomDividerA", Vector3(0.8, 1.4, -2.4), Vector3(0.16, 2.8, 2.1), wall, true)
	_make_box("BedroomDividerB", Vector3(0.8, 1.4, 3.0), Vector3(0.16, 2.8, 5.0), wall, true)
	_create_door("BedroomDoor", Vector3(0.8, 0.0, -1.35), 1.65, -PI * 0.5, 1.15, true)

	# Bathroom is connected to the bedroom through one door.
	_make_box("BathroomBackWall", Vector3(4.8, 1.4, 5.65), Vector3(4.2, 2.8, 0.16), dirty_wall, true)
	_make_box("BathroomSideWall", Vector3(2.75, 1.4, 3.9), Vector3(0.16, 2.8, 3.5), dirty_wall, true)
	_make_box("BathroomPartitionA", Vector3(3.0, 1.4, 2.15), Vector3(0.6, 2.8, 0.16), dirty_wall, true)
	_make_box("BathroomPartitionB", Vector3(5.7, 1.4, 2.15), Vector3(2.4, 2.8, 0.16), dirty_wall, true)
	_create_door("BathroomDoor", Vector3(3.3, 0.0, 2.15), 1.15, 0.0, 1.22, true)

	# Worn floorboard seams and a few cracked plaster patches.
	for i in range(12):
		var x := -6.0 + float(i) * 1.05
		_make_box("FloorboardSeam_%02d" % i, Vector3(x, 0.008, 0.0), Vector3(0.018, 0.01, 11.5), Color(0.16, 0.14, 0.12), false)
	for i in range(7):
		var patch := _make_box("PlasterPatch_%02d" % i, Vector3(-6.82, 1.2 + float(i % 3) * 0.38, -4.6 + float(i) * 1.3), Vector3(0.012, 0.38, 0.62), Color(0.22, 0.23, 0.21), false)
		patch.rotation.z = deg_to_rad(float(i % 2) * 5.0 - 2.5)

func _build_furniture_and_props() -> void:
	_build_kitchen()
	_build_living_room()
	_build_bedroom_and_pc()
	_build_bathroom()
	_create_window()
	_create_hanging_bulbs()
	_create_notes()

func _build_kitchen() -> void:
	var wood := Color(0.28, 0.21, 0.16)
	var top := Color(0.39, 0.36, 0.29)
	# L-shaped cheap counter.
	_make_box("KitchenCounterLong", Vector3(-3.5, 0.42, -5.12), Vector3(4.4, 0.84, 0.78), wood, true)
	_make_box("KitchenCounterTop", Vector3(-3.5, 0.87, -5.12), Vector3(4.48, 0.08, 0.84), top, true)
	_make_box("KitchenCounterSide", Vector3(-5.72, 0.42, -3.75), Vector3(0.82, 0.84, 2.65), wood, true)
	_make_box("KitchenCounterSideTop", Vector3(-5.72, 0.87, -3.75), Vector3(0.88, 0.08, 2.72), top, true)
	_make_box("SinkBasin", Vector3(-3.5, 0.925, -5.1), Vector3(0.94, 0.045, 0.52), Color(0.13, 0.16, 0.15), false)
	_make_cylinder("FaucetStem", Vector3(-3.5, 1.08, -5.42), 0.025, 0.22, Color(0.35, 0.37, 0.34), 8)
	_make_box("FaucetSpout", Vector3(-3.5, 1.19, -5.32), Vector3(0.24, 0.025, 0.025), Color(0.36, 0.38, 0.35), false)
	_make_box("DirtyDishStack", Vector3(-2.45, 0.99, -5.05), Vector3(0.44, 0.05, 0.34), Color(0.47, 0.43, 0.35), false)
	_make_cylinder("OldPan", Vector3(-1.65, 0.99, -5.08), 0.2, 0.045, Color(0.12, 0.13, 0.12), 12)
	# crooked mini-fridge with a strip of yellowed tape.
	_make_box("MiniFridge", _fridge_position, Vector3(0.86, 1.82, 0.78), Color(0.37, 0.38, 0.34), true)
	_make_box("FridgeDoor", Vector3(-5.15, 1.0, -2.13), Vector3(0.79, 1.72, 0.045), Color(0.42, 0.43, 0.38), false)
	_make_box("FridgeTape", Vector3(-5.15, 1.38, -2.096), Vector3(0.44, 0.12, 0.02), Color(0.61, 0.53, 0.3), false)
	_make_box("FridgeHandle", Vector3(-4.82, 1.02, -2.075), Vector3(0.035, 0.42, 0.04), Color(0.15, 0.16, 0.15), false)
	# A tipped chair and stained wall shelves.
	_make_box("KitchenShelf", Vector3(-2.7, 1.85, -5.7), Vector3(1.8, 0.08, 0.35), Color(0.22, 0.18, 0.14), false)
	_make_box("KitchenChairSeat", Vector3(-1.05, 0.5, -3.6), Vector3(0.62, 0.12, 0.62), wood, false)
	_make_box("KitchenChairBack", Vector3(-1.05, 0.95, -3.88), Vector3(0.62, 0.78, 0.12), wood, false).rotation.x = deg_to_rad(-8.0)
	_falling_mug = _create_fall_prop("OldMug", Vector3(-2.1, 1.05, -4.8), Color(0.39, 0.31, 0.24))

func _build_living_room() -> void:
	# Cheap sagging couch built from simple low-poly blocks.
	_make_box("CouchBase", Vector3(-3.7, 0.42, 1.5), Vector3(2.65, 0.72, 1.0), Color(0.22, 0.24, 0.22), false)
	_make_box("CouchBack", Vector3(-3.7, 0.98, 2.0), Vector3(2.65, 1.2, 0.28), Color(0.19, 0.22, 0.2), false)
	_make_box("CouchSeatLeft", Vector3(-4.35, 0.84, 1.38), Vector3(1.25, 0.24, 0.92), Color(0.28, 0.29, 0.25), false)
	_make_box("CouchSeatRight", Vector3(-3.05, 0.76, 1.38), Vector3(1.25, 0.22, 0.92), Color(0.24, 0.25, 0.22), false)
	_make_box("CouchArmLeft", Vector3(-5.0, 0.72, 1.47), Vector3(0.25, 0.62, 1.05), Color(0.18, 0.2, 0.18), false)
	_make_box("CouchArmRight", Vector3(-2.4, 0.72, 1.47), Vector3(0.25, 0.62, 1.05), Color(0.18, 0.2, 0.18), false)
	# Warped coffee table with clutter.
	_make_box("CoffeeTableTop", Vector3(-3.55, 0.52, -0.15), Vector3(2.1, 0.14, 0.95), Color(0.28, 0.21, 0.15), false).rotation.z = deg_to_rad(2.0)
	for x in [-4.35, -2.8]:
		for z in [-0.45, 0.15]:
			_make_box("CoffeeTableLeg", Vector3(x, 0.25, z), Vector3(0.1, 0.5, 0.1), Color(0.19, 0.15, 0.12), false)
	_make_box("Newspaper", Vector3(-3.3, 0.61, -0.12), Vector3(0.66, 0.025, 0.42), Color(0.58, 0.53, 0.42), false).rotation.y = deg_to_rad(16.0)
	_make_cylinder("EmptyCan", Vector3(-4.12, 0.72, -0.16), 0.07, 0.22, Color(0.3, 0.35, 0.32), 8)
	_make_box("OldRemote", Vector3(-2.9, 0.65, -0.28), Vector3(0.24, 0.05, 0.12), Color(0.12, 0.13, 0.12), false)
	# A damaged standing lamp.
	_make_cylinder("LampPole", Vector3(-1.25, 1.1, 2.1), 0.025, 1.75, Color(0.15, 0.15, 0.13), 6)
	_make_cylinder("LampShade", Vector3(-1.25, 2.03, 2.1), 0.22, 0.25, Color(0.33, 0.28, 0.2), 8)
	_make_box("CreakBoard", Vector3(-4.9, 0.012, 3.9), Vector3(2.2, 0.02, 0.25), Color(0.14, 0.12, 0.1), false).rotation.y = deg_to_rad(4.0)

func _build_bedroom_and_pc() -> void:
	# A tired mattress and a slightly open wardrobe.
	_make_box("BedFrame", Vector3(5.55, 0.34, 0.35), Vector3(1.55, 0.48, 2.8), Color(0.23, 0.18, 0.15), false)
	_make_box("Mattress", Vector3(5.55, 0.68, 0.35), Vector3(1.62, 0.38, 2.82), Color(0.42, 0.39, 0.32), false)
	_make_box("Pillow", Vector3(5.55, 0.91, -0.65), Vector3(0.9, 0.17, 0.62), Color(0.5, 0.48, 0.4), false).rotation.y = deg_to_rad(-8.0)
	_make_box("WardrobeBody", Vector3(1.75, 1.25, -0.15), Vector3(1.35, 2.5, 0.76), Color(0.22, 0.17, 0.13), false)
	_make_box("WardrobeDoor", Vector3(2.38, 1.23, -0.55), Vector3(0.08, 2.35, 0.8), Color(0.27, 0.2, 0.15), false).rotation.y = deg_to_rad(-13.0)
	_make_box("WardrobeDarkGap", Vector3(2.35, 1.2, -0.16), Vector3(0.035, 2.1, 0.48), Color(0.025, 0.023, 0.021), false)
	# Desk against the north bedroom wall.
	_make_box("DeskTop", Vector3(4.25, 0.82, -3.73), Vector3(2.55, 0.12, 0.82), Color(0.27, 0.2, 0.15), true)
	for x in [3.15, 5.35]:
		_make_box("DeskLeg", Vector3(x, 0.41, -3.73), Vector3(0.12, 0.82, 0.72), Color(0.18, 0.14, 0.11), false)
	# Chunky stolen ATX tower and CRT monitor.
	var tower := _make_box("StolenMafiaPC", Vector3(5.15, 1.3, -3.78), Vector3(0.62, 0.9, 0.65), Color(0.12, 0.13, 0.13), true)
	tower.set_meta("kind", "pc")	
	_make_box("PCFrontBays", Vector3(5.15, 1.45, -3.435), Vector3(0.48, 0.24, 0.025), Color(0.2, 0.21, 0.2), false)
	_make_box("PCTapeBay", Vector3(5.15, 1.58, -3.412), Vector3(0.3, 0.055, 0.018), Color(0.59, 0.48, 0.3), false)
	_make_box("MafiaTallyMark", Vector3(5.15, 1.08, -3.41), Vector3(0.24, 0.13, 0.018), Color(0.48, 0.12, 0.09), false)
	# Simple scratch/tally bars.
	for i in range(4):
		_make_box("Tally_%d" % i, Vector3(5.06 + float(i) * 0.055, 1.08, -3.395), Vector3(0.018, 0.10, 0.008), Color(0.82, 0.65, 0.52), false).rotation.z = deg_to_rad(-13.0)
	var monitor := _make_box("CRTMonitor", Vector3(3.95, 1.32, -3.72), Vector3(1.02, 0.78, 0.18), Color(0.16, 0.18, 0.16), true)
	monitor.set_meta("kind", "pc")
	var screen_glass := _make_box("ScreenGlass", Vector3(3.95, 1.34, -3.615), Vector3(0.86, 0.59, 0.025), Color(0.01, 0.03, 0.025), false)
	screen_glass.name = "ScreenMeshHolder"
	_monitor_screen = screen_glass
	var screen_mesh := screen_glass.get_node_or_null("MeshInstance3D") as MeshInstance3D
	if screen_mesh == null and screen_glass is MeshInstance3D:
		screen_mesh = screen_glass as MeshInstance3D
	if screen_mesh != null:
		screen_mesh.name = "ScreenMesh"
	_make_box("MonitorStand", Vector3(3.95, 0.9, -3.72), Vector3(0.18, 0.12, 0.18), Color(0.13, 0.14, 0.13), false)
	_make_box("Keyboard", Vector3(3.95, 0.92, -3.02), Vector3(0.74, 0.045, 0.25), Color(0.11, 0.12, 0.11), false)
	_make_box("Mouse", Vector3(4.58, 0.93, -3.0), Vector3(0.16, 0.07, 0.22), Color(0.1, 0.11, 0.1), false)
	_make_box("DeskPaperClutter", Vector3(3.1, 0.9, -3.56), Vector3(0.28, 0.02, 0.42), Color(0.52, 0.48, 0.39), false)
	_make_cable("CablePower", Vector3(5.4, 0.92, -3.65), Vector3(5.9, 0.08, -3.15), 0.022, Color(0.035, 0.04, 0.04))
	_make_cable("CableMonitor", Vector3(4.0, 0.94, -3.62), Vector3(4.5, 0.07, -3.05), 0.018, Color(0.045, 0.05, 0.045))
	_make_box("ChairSeat", Vector3(4.1, 0.42, -2.25), Vector3(0.62, 0.16, 0.62), Color(0.18, 0.17, 0.14), false)
	_make_box("ChairBack", Vector3(4.1, 0.88, -1.98), Vector3(0.62, 0.85, 0.12), Color(0.19, 0.18, 0.15), false)

func _build_bathroom() -> void:
	# Grimy low-poly bathroom fixtures.
	_make_box("BathroomTileBand", Vector3(4.75, 1.12, 5.55), Vector3(3.75, 1.65, 0.025), Color(0.22, 0.27, 0.24), false)
	for i in range(7):
		_make_box("TileLine_%d" % i, Vector3(3.0 + float(i) * 0.55, 1.0, 5.52), Vector3(0.018, 1.45, 0.012), Color(0.12, 0.16, 0.14), false)
	_make_box("BathroomSinkCabinet", Vector3(3.45, 0.48, 4.5), Vector3(0.92, 0.84, 0.55), Color(0.27, 0.22, 0.17), false)
	_make_box("BathroomSinkBowl", Vector3(3.45, 0.92, 4.5), Vector3(0.92, 0.12, 0.58), Color(0.44, 0.45, 0.39), false)
	_make_box("BathroomMirror", Vector3(3.45, 1.72, 5.34), Vector3(0.78, 0.96, 0.035), Color(0.08, 0.12, 0.12), false)
	_make_box("ToiletTank", Vector3(5.85, 0.86, 4.95), Vector3(0.55, 0.82, 0.28), Color(0.42, 0.43, 0.38), false)
	_make_cylinder("ToiletBowl", Vector3(5.85, 0.38, 4.56), 0.34, 0.38, Color(0.4, 0.42, 0.37), 10)
	_make_box("ShowerCurtainRail", Vector3(6.15, 2.25, 3.0), Vector3(0.08, 0.06, 1.5), Color(0.24, 0.24, 0.2), false)
	_make_box("ShowerCurtain", Vector3(6.12, 1.35, 3.45), Vector3(0.08, 1.75, 0.88), Color(0.35, 0.38, 0.34), false)
	_make_box("MoldPatch", Vector3(2.86, 1.45, 4.2), Vector3(0.018, 0.82, 1.0), Color(0.08, 0.14, 0.1), false)

func _create_window() -> void:
	# Shuttered window on the living-room west wall; the cool light is only an illusion of streetlight.
	_make_box("WindowGlass", Vector3(-6.82, 1.78, 0.25), Vector3(0.035, 1.28, 1.9), Color(0.08, 0.13, 0.17), false)
	_make_box("WindowFrameTop", Vector3(-6.78, 2.48, 0.25), Vector3(0.12, 0.08, 2.08), Color(0.17, 0.15, 0.12), false)
	_make_box("WindowFrameBottom", Vector3(-6.78, 1.08, 0.25), Vector3(0.12, 0.08, 2.08), Color(0.17, 0.15, 0.12), false)
	for i in range(5):
		var shutter := _make_box("WindowShutter_%d" % i, Vector3(-6.75, 1.78, -0.45 + float(i) * 0.35), Vector3(0.09, 0.12, 0.32), Color(0.19, 0.17, 0.14), false)
		shutter.rotation.x = deg_to_rad(-8.0)
	_window_light = _add_omni("MoonlightThroughShutters", Vector3(-5.95, 1.9, 0.25), Color(0.38, 0.53, 0.64), 0.85, 6.0)

func _create_hanging_bulbs() -> void:
	_make_cable("KitchenBulbCord", Vector3(-3.7, 2.7, -3.1), Vector3(-3.7, 2.1, -3.1), 0.012, Color(0.03, 0.03, 0.025))
	_make_cylinder("KitchenBulb", Vector3(-3.7, 2.02, -3.1), 0.08, 0.16, Color(0.7, 0.62, 0.42), 8)
	_bulb_light = _add_omni("BareKitchenBulb", Vector3(-3.7, 2.0, -3.1), Color(1.0, 0.72, 0.42), 1.45, 6.5)
	_make_cable("BedroomBulbCord", Vector3(4.1, 2.7, -0.8), Vector3(4.1, 2.15, -0.8), 0.012, Color(0.03, 0.03, 0.025))
	_make_cylinder("BedroomBulb", Vector3(4.1, 2.05, -0.8), 0.065, 0.13, Color(0.55, 0.53, 0.42), 8)
	_add_omni("BedroomWeakBulb", Vector3(4.1, 2.02, -0.8), Color(0.8, 0.72, 0.56), 0.85, 5.5)
	_add_omni("LivingRoomFloorLampGlow", Vector3(-1.25, 1.9, 2.1), Color(0.72, 0.6, 0.42), 0.95, 6.0)
	_add_omni("BathroomWeakBulb", Vector3(4.8, 2.3, 3.8), Color(0.58, 0.68, 0.55), 0.8, 4.5)
	# Subtle bounce near the spawn point makes the first room readable immediately.
	_add_omni("LivingRoomAmbientBounce", Vector3(-0.15, 2.25, 3.15), Color(0.58, 0.66, 0.61), 0.72, 4.8)

func _create_notes() -> void:
	_create_note("KitchenNote", "kitchen_note", Vector3(2.05, 0.93, -6.05), "DELIVERY SLIP\\n\\nBLUE THURSDAY is the dead-drop phrase. Do not connect the tower to the network after the second boot.")
	_create_note("BathroomNote", "bathroom_note", Vector3(5.42, 0.055, -6.28), "PENCIL SCRATCH\\n\\nM-13 / SECOND BOOT / 00:13. They do not track the buyer. They track the tower's beacon.")

func _build_hiding_spots() -> void:
	var spot_root := Node3D.new()
	spot_root.name = "HidingSpots"
	add_child(spot_root)
	var imported_layout := _blender_set != null


	var table := HIDING_SPOT_SCRIPT.new() as HidingSpot
	table.name = "SPOT_TABLE"
	table.spot_id = &"SPOT_TABLE"
	table.spot_label = "Under the coffee table"
	table.spot_kind = &"table"
	table.position = Vector3(2.20, 0.02, -2.10) if imported_layout else Vector3(-3.55, 0.02, -0.15)
	table.entry_offset = Vector3(0.0, 0.93, 0.78)
	table.peek_offset = Vector3(0.0, 0.48, 0.58)
	table.hidden_camera_height = 0.28
	table.noise_quiet_entry = 0.13
	table.noise_quick_entry = 0.34
	table.noise_quiet_exit = 0.17
	table.noise_quick_exit = 0.43
	table.radius_quiet_entry = 1.6
	table.radius_quick_entry = 3.2
	table.radius_quiet_exit = 2.0
	table.radius_quick_exit = 4.0
	table.quiet_entry_time = 1.08
	table.quick_entry_time = 0.45
	table.quiet_exit_time = 1.08
	table.quick_exit_time = 0.50
	table.cover_duration = 0.31
	table.closed_aperture = 0.12
	table.crt_visibility_factor = 0.72
	spot_root.add_child(table)
	hiding_spots = [table]

func _build_threat_director() -> void:
	threat_director = THREAT_DIRECTOR_SCRIPT.new() as ThreatDirector
	threat_director.name = "ThreatDirector"
	add_child(threat_director)
	if player != null and player.hide_component != null:
		threat_director.configure(player, player.hide_component as HideComponent, hiding_spots)
		player.hide_component.connect("state_changed", _on_hide_component_state_changed)
	GameEventBus.threat_cue.connect(_on_threat_cue)
	GameEventBus.threat_all_clear.connect(_on_threat_all_clear)
	GameEventBus.discovery_committed.connect(_on_discovery_committed)
	GameEventBus.fear_changed.connect(_on_fear_changed)
	threat_director.global_light = game_light

func _on_hide_component_state_changed(_old_state: StringName, new_state: StringName, spot_id: StringName) -> void:
	if audio_manager != null:
		var hidden := new_state == &"hidden" or new_state == &"peeking"
		var cutoff := 900.0
		if spot_id == &"SPOT_TABLE":
			cutoff = 1400.0
		audio_manager.set_hidden_listening(hidden, cutoff)
	if new_state == &"hidden":
		_show_message("Q PEEK   SPACE HOLD BREATH   C SHIFT   E EXIT")
	elif new_state == &"discovered":
		_show_message("The chair is no longer where you left it.")

func _on_threat_cue(tier: int, world_position: Vector3) -> void:
	if audio_manager == null:
		return
	var sound := "footstep" if tier < 4 else "door_creak"
	var pitch := 1.08 - float(tier) * 0.045
	audio_manager.play_at(sound, world_position, false, pitch)

func _on_threat_all_clear() -> void:
	if audio_manager != null:
		audio_manager.play_at("door_creak", _front_door_position, true, 1.04)

func _on_fear_changed(value: float) -> void:
	game_fear = clampf(value, 0.0, 100.0)
	_stress = game_fear / 100.0

func _on_discovery_committed(_spot_id: StringName, _fill: float, _chapter: int) -> void:
	game_disk = maxf(0.0, game_disk - 3.0)
	game_trust = maxf(0.0, game_trust - 3.0)
	game_light = maxf(0.0, game_light - 5.0)
	game_clock_seconds = minf(5.0 * 3600.0, game_clock_seconds + 60.0)
	if threat_director != null:
		threat_director.global_light = game_light
	if _bulb_light != null:
		_bulb_light.light_energy = 1.45 * game_light / 72.0
	_show_message("DISK %03d%%   TRUST %03d" % [roundi(game_disk), roundi(game_trust)])

func _build_player() -> void:
	player = PLAYER_SCRIPT.new() as PlayerController
	player.name = "Player"
	player.position = Vector3(3.80, 0.06, -0.85)
	player.rotation.y = 0.0
	add_child(player)

func _create_tariq_clue() -> void:
	if get_node_or_null("DRAWER_KITCHEN_CLUE") != null:
		return
	tariq_clue = TARIQ_CLUE_SCRIPT.new() as TariqClue
	tariq_clue.name = "DRAWER_KITCHEN_CLUE"
	tariq_clue.position = Vector3(1.72, 0.006, -5.45)
	tariq_clue.clue_password = tariq_clue_password
	tariq_clue.clue_discovered.connect(_on_tariq_clue_discovered)
	add_child(tariq_clue)

func _on_tariq_clue_discovered(password: String) -> void:
	has_found_tariq_clue = true
	if mystery != null:
		mystery.register_apartment_clue("kitchen_note")
		mystery.set_login_password(password, true)
	_stress = minf(1.0, _stress + 0.12)
	if audio_manager != null and player != null:
		audio_manager.play_at("crt_static", player.global_position, false)

func _build_audio() -> void:
	audio_manager = AUDIO_SCRIPT.new() as AudioHorrorManager
	audio_manager.name = "AudioHorrorManager"
	add_child(audio_manager)

func _build_terminal() -> void:
	_terminal = TERMINAL_SCENE.instantiate() as Node3D
	_terminal.name = "PCTerminalData"
	add_child(_terminal)
	mystery = MYSTERY_SCRIPT.new() as PCMysterySystem
	mystery.name = "PCMysterySystem"
	add_child(mystery)
	if _monitor_screen != null:
		mystery.configure(self, player, _terminal, _monitor_screen)
		if tariq_clue != null:
			mystery.set_login_password(tariq_clue.clue_password, has_found_tariq_clue)
		_setup_crt_monitor_lighting()


func _setup_crt_monitor_lighting() -> void:
	if _monitor_screen == null or not (_monitor_screen is MeshInstance3D):
		return

	var screen_mesh := _monitor_screen as MeshInstance3D
	var screen_center: Vector3 = screen_mesh.global_transform * screen_mesh.get_aabb().get_center()
	var monitor_center: Vector3 = mystery.monitor_center if mystery != null else screen_center
	var keyboard_center: Vector3 = mystery.keyboard_center if mystery != null else screen_center
	var front_dir: Vector3 = mystery.front_dir if mystery != null else Vector3.ZERO
	var right_dir: Vector3 = mystery.right_dir if mystery != null else Vector3.ZERO
	if front_dir.length_squared() < 0.9 or right_dir.length_squared() < 0.9:
		push_error("CRT monitor lighting skipped: geometry-derived front/right frame is invalid.")
		return

	var screen_material := screen_mesh.material_override as ShaderMaterial
	if screen_material == null:
		push_warning("CRT monitor material is missing; screen flicker rig was not created.")
		return

	var rig := Node3D.new()
	rig.name = "CRTMonitorRig"
	rig.set_script(CRT_FLICKER_SCRIPT)

	var crt_light_color := Color(0.46, 0.74, 0.84, 1.0)
	var spot := SpotLight3D.new()
	spot.name = "CRT_Screen_Spill"
	spot.position = to_local(screen_center + front_dir * 0.08 + Vector3.UP * 0.06)
	spot.light_color = crt_light_color
	spot.light_energy = 0.55
	spot.spot_range = 1.15
	spot.spot_angle = 26.0
	spot.spot_angle_attenuation = 1.1
	spot.spot_attenuation = 2.0
	spot.light_specular = 0.12
	spot.light_size = 0.06
	spot.shadow_enabled = true
	spot.shadow_bias = 0.045
	spot.shadow_normal_bias = 1.0
	spot.light_cull_mask = 0xFFFFFFFF
	rig.add_child(spot)

	var bounce := OmniLight3D.new()
	bounce.name = "CRT_Wide_Bounce"
	bounce.position = to_local(screen_center + front_dir * 0.14 + Vector3.UP * 0.04)
	bounce.light_color = crt_light_color
	bounce.light_energy = 0.03
	bounce.omni_range = 0.45
	bounce.omni_attenuation = 3.0
	bounce.light_specular = 0.05
	bounce.shadow_enabled = false
	bounce.light_cull_mask = 0xFFFFFFFF
	rig.add_child(bounce)

	rig.set("screen_material", screen_material)
	rig.set("screen_light", spot)
	rig.set("bounce_light", bounce)
	add_child(rig)
	spot.look_at(keyboard_center + Vector3.UP * 0.025, Vector3.UP)

	# A separate, short-range cyan-white fill is ramped only during the seated close-up.
	if is_instance_valid(_crt_seated_fill):
		_crt_seated_fill.queue_free()
	_crt_seated_fill = OmniLight3D.new()
	_crt_seated_fill.name = "CRT_Seated_Closeup_Fill"
	_crt_seated_fill.position = to_local(screen_center + front_dir * 0.22 + Vector3.UP * 0.07)
	_crt_seated_fill.light_color = Color8(184, 232, 245)
	_crt_seated_fill.light_energy = 0.0
	_crt_seated_fill.omni_range = 1.5
	_crt_seated_fill.omni_attenuation = 2.1
	_crt_seated_fill.light_specular = 0.06
	_crt_seated_fill.shadow_enabled = false
	_crt_seated_fill.visible = false
	add_child(_crt_seated_fill)

	# Screen-right is derived from UP x front_dir, so this lands on the FRONT lower-right chin.
	_make_led(
		"CRT_Power_LED",
		screen_center + front_dir * 0.02 + right_dir * 0.205 + Vector3.UP * -0.225,
		Color(0.33, 0.86, 0.95),
		0.016
	)
	_make_led(
		"KeyboardLED_A",
		keyboard_center + right_dir * 0.16 + Vector3.UP * 0.045,
		Color(0.24, 0.72, 0.68),
		0.012
	)
	_make_led(
		"KeyboardLED_B",
		keyboard_center + right_dir * 0.205 + Vector3.UP * 0.045,
		Color(0.24, 0.72, 0.68),
		0.012
	)

func _make_led(object_name: String, world_position: Vector3, glow: Color, led_size: float) -> MeshInstance3D:
	var led := MeshInstance3D.new()
	led.name = object_name
	led.position = to_local(world_position)
	var box := BoxMesh.new()
	box.size = Vector3(led_size, led_size, led_size)
	led.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = glow
	mat.emission_enabled = true
	mat.emission = glow
	mat.emission_energy_multiplier = 3.5
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	led.material_override = mat
	led.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(led)
	return led


func set_crt_seated_lighting(enabled: bool) -> void:
	if not is_instance_valid(_crt_seated_fill):
		return
	if is_instance_valid(_crt_fill_tween) and _crt_fill_tween.is_running():
		_crt_fill_tween.kill()
	if enabled:
		_crt_seated_fill.visible = true
		_crt_fill_tween = create_tween()
		_crt_fill_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_crt_fill_tween.tween_property(_crt_seated_fill, "light_energy", 1.0, 0.45)
	else:
		_crt_fill_tween = create_tween()
		_crt_fill_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_crt_fill_tween.tween_property(_crt_seated_fill, "light_energy", 0.0, 0.40)
		_crt_fill_tween.tween_callback(func() -> void:
			if is_instance_valid(_crt_seated_fill):
				_crt_seated_fill.visible = false
		)


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "ApartmentHUD"
	canvas.layer = 10
	add_child(canvas)
	# Tiny, low-opacity reticle: nearly invisible while freely exploring.
	# It grows and becomes a little clearer only when the look ray sees a valid E target.
	_reticle_dot = ColorRect.new()
	_reticle_dot.name = "SubtleInteractionDot"
	_reticle_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reticle_dot.color = Color(0.72, 0.78, 0.80, 0.18)
	_reticle_dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_reticle_dot.position = Vector2(-1.0, -1.0)
	_reticle_dot.size = Vector2(2.0, 2.0)
	canvas.add_child(_reticle_dot)
	_prompt_label = Label.new()
	_prompt_label.text = ""
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_color_override("font_color", Color(0.83, 0.88, 0.82, 0.9))
	_prompt_label.add_theme_font_size_override("font_size", 15)
	_prompt_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_label.position = Vector2(-280, -85)
	_prompt_label.size = Vector2(560, 28)
	canvas.add_child(_prompt_label)
	_message_label = Label.new()
	_message_label.text = ""
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.add_theme_color_override("font_color", Color(0.84, 0.84, 0.75))
	_message_label.add_theme_font_size_override("font_size", 16)
	_message_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_message_label.position = Vector2(-420, -145)
	_message_label.size = Vector2(840, 48)
	canvas.add_child(_message_label)
	_ecg_line = Line2D.new()
	_ecg_line.name = "HeartbeatECG"
	_ecg_line.width = 2.0
	_ecg_line.default_color = Color(0.78, 0.9, 0.82, 0.78)
	_ecg_line.position = Vector2(32, 610)
	_ecg_line.points = PackedVector2Array([Vector2(0, 12), Vector2(22, 12), Vector2(30, 12), Vector2(36, 2), Vector2(43, 25), Vector2(51, 12), Vector2(94, 12)])
	canvas.add_child(_ecg_line)
	var hint := Label.new()
	hint.text = "WASD MOVE   SHIFT SPRINT   CTRL CROUCH   E INTERACT   ESC PAUSE"
	hint.add_theme_color_override("font_color", Color(0.5, 0.57, 0.52, 0.65))
	hint.add_theme_font_size_override("font_size", 10)
	hint.position = Vector2(32, 673)
	canvas.add_child(hint)

func _build_pause_menu() -> void:
	_pause_layer = CanvasLayer.new()
	_pause_layer.name = "PauseMenu"
	_pause_layer.layer = 40
	_pause_layer.visible = false
	_pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_pause_layer)
	var shade := ColorRect.new()
	shade.color = Color(0.005, 0.008, 0.009, 0.86)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_layer.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_layer.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(360, 300)
	center.add_child(panel)
	_pause_column = VBoxContainer.new()
	_pause_column.add_theme_constant_override("separation", 12)
	panel.add_child(_pause_column)
	var heading := Label.new()
	heading.text = "PAUSED // BLUE THURSDAY"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 22)
	_pause_column.add_child(heading)
	_add_pause_button("RESUME", _resume_game)
	_add_pause_button("TOGGLE CRT SCANLINES", _toggle_scanlines)
	_add_pause_button("TOGGLE MASTER AUDIO", _toggle_audio)
	_add_pause_button("CLOSE MENU", _resume_game)

func _add_pause_button(label_text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = label_text
	button.custom_minimum_size = Vector2(0, 42)
	button.pressed.connect(action)
	_pause_column.add_child(button)

func _start_ambience() -> void:
	if audio_manager != null:
		audio_manager.start_fridge_hum(_fridge_position)

func _make_box(object_name: String, world_position: Vector3, size: Vector3, tint: Color, collidable: bool = false) -> Node3D:
	var root: Node3D
	if collidable:
		var body := StaticBody3D.new()
		body.name = object_name
		body.collision_layer = 1
		body.collision_mask = 1
		body.position = world_position
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		body.add_child(collision)
		root = body
	else:
		var holder := Node3D.new()
		holder.name = object_name
		holder.position = world_position
		root = holder
	var visual := MeshInstance3D.new()
	visual.name = "MeshInstance3D"
	var box := BoxMesh.new()
	box.size = size
	visual.mesh = box
	visual.material_override = _material(tint)
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(visual)
	if collidable:
		add_child(root)
	else:
		add_child(root)
	return root

func _make_cylinder(object_name: String, world_position: Vector3, radius: float, height: float, tint: Color, radial_segments: int = 8) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = object_name
	mesh_instance.position = world_position
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = height
	cylinder.radial_segments = radial_segments
	mesh_instance.mesh = cylinder
	mesh_instance.material_override = _material(tint)
	add_child(mesh_instance)
	return mesh_instance

func _make_cable(object_name: String, start: Vector3, finish: Vector3, radius: float, tint: Color) -> void:
	var direction := finish - start
	if direction.length() < 0.01:
		return
	var cable := MeshInstance3D.new()
	cable.name = object_name
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = direction.length()
	cylinder.radial_segments = 5
	cable.mesh = cylinder
	cable.material_override = _material(tint)
	cable.position = (start + finish) * 0.5
	cable.quaternion = Quaternion(Vector3.UP, direction.normalized())
	add_child(cable)

func _add_omni(light_name: String, position: Vector3, tint: Color, energy: float, radius: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = light_name
	light.position = position
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = radius
	light.shadow_enabled = true
	add_child(light)
	return light

func _create_door(door_name: String, hinge_position: Vector3, width: float, base_rotation: float, open_delta: float, start_open: bool = false) -> void:
	var hinge := Node3D.new()
	hinge.name = door_name + "Hinge"
	hinge.position = hinge_position
	hinge.rotation.y = base_rotation + open_delta if start_open else base_rotation
	add_child(hinge)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = true
	body.name = door_name
	body.position = Vector3(width * 0.5, 1.06, 0.0)
	body.collision_layer = 1
	body.collision_mask = 1
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, 2.12, 0.12)
	collision.shape = shape
	body.add_child(collision)
	var visual := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(width, 2.12, 0.12)
	visual.mesh = box
	visual.material_override = _material(Color(0.26, 0.19, 0.14))
	body.add_child(visual)
	body.set_meta("kind", "door")
	body.set_meta("door_node", hinge)
	body.set_meta("door_base_rotation", base_rotation)
	body.set_meta("door_open_delta", open_delta)
	body.set_meta("door_open", start_open)
	hinge.add_child(body)
	_door_bodies.append(body)

func _create_note(note_name: String, clue_id: String, position: Vector3, note_text: String) -> void:
	var body := StaticBody3D.new()
	body.name = note_name
	body.position = position
	body.collision_layer = 1
	body.collision_mask = 1
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.46, 0.04, 0.34)
	collision.shape = shape
	body.add_child(collision)
	var paper := MeshInstance3D.new()
	var paper_mesh := BoxMesh.new()
	paper_mesh.size = Vector3(0.48, 0.025, 0.36)
	paper.mesh = paper_mesh
	paper.material_override = _material(Color(0.57, 0.52, 0.39))
	body.add_child(paper)
	var label := Label3D.new()
	label.text = "READ"
	label.font_size = 24
	label.pixel_size = 0.0018
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color(0.13, 0.15, 0.12)
	label.position = Vector3(0.0, 0.03, 0.0)
	body.add_child(label)
	body.set_meta("kind", "note")
	body.set_meta("clue_id", clue_id)
	body.set_meta("note_text", note_text)
	add_child(body)

func _create_fall_prop(prop_name: String, position: Vector3, tint: Color) -> RigidBody3D:
	var prop := RigidBody3D.new()
	prop.name = prop_name
	prop.position = position
	prop.mass = 0.25
	prop.collision_layer = 1
	prop.collision_mask = 1
	prop.sleeping = true
	var collision := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.075
	shape.height = 0.2
	collision.shape = shape
	prop.add_child(collision)
	var visual := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.075
	cylinder.bottom_radius = 0.075
	cylinder.height = 0.2
	cylinder.radial_segments = 8
	visual.mesh = cylinder
	visual.material_override = _material(tint)
	prop.add_child(visual)
	prop.set_meta("kind", "prop")
	prop.set_meta("fallen", false)
	prop.set_meta("inspect_text", "The mug is chipped. There is a greasy fingerprint on the handle, and the bottom is stamped M-13.")
	add_child(prop)
	return prop

func _on_interaction_requested(target: Object) -> void:
	if target == null or not (target is Node):
		return
	var node := target as Node
	var kind := str(node.get_meta("kind", ""))
	match kind:
		"hide_spot":
			pass
		"door":
			_toggle_door(node as StaticBody3D)
		"note":
			_read_note(node)
		"tariq_clue":
			if node.has_method("open_note"):
				node.call("open_note", player)
		"pc":
			if mystery != null:
				mystery.enter_pc()
		"prop":
			if bool(node.get_meta("fallen", false)):
				_show_message(str(node.get_meta("inspect_text", "A fallen object.")))
				if audio_manager != null:
					audio_manager.play_at("keyboard", player.global_position, false)
		_:
			pass

func _toggle_door(body: StaticBody3D) -> void:
	if body == null:
		return
	var hinge := body.get_meta("door_node") as Node3D
	if hinge == null:
		return
	var is_open := bool(body.get_meta("door_open", false))
	var base_rotation := float(body.get_meta("door_base_rotation", 0.0))
	var delta_rotation := float(body.get_meta("door_open_delta", 1.2))
	var target_rotation := base_rotation if is_open else base_rotation + delta_rotation
	body.set_meta("door_open", not is_open)
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(hinge, "rotation:y", target_rotation, 0.42)
	if audio_manager != null:
		audio_manager.play_at("door_creak", body.global_position, false)
	_stress = minf(1.0, _stress + 0.2)

func _read_note(note: Node) -> void:
	var clue_id := str(note.get_meta("clue_id", ""))
	var note_text := str(note.get_meta("note_text", ""))
	if mystery != null:
		mystery.register_apartment_clue(clue_id)
	_show_message(note_text)
	_stress = minf(1.0, _stress + 0.12)
	if audio_manager != null:
		audio_manager.play_at("crt_static", player.global_position, false)

func on_terminal_page_read(page_name: String) -> void:
	if page_name == "LOGS" or page_name == "VOICE":
		_stress = minf(1.0, _stress + 0.17)
		GameEventBus.room_event_started.emit(StringName("union10_" + page_name.to_lower()), player.global_position, 0.18, 4.0)
		if audio_manager != null:
			audio_manager.play_at("keyboard", player.global_position, false)

func _on_footstep_requested(position: Vector3) -> void:
	if audio_manager == null:
		return
	var room := _room_for(position)
	var room_pitch := 0.98
	match room:
		"kitchen":
			room_pitch = 1.06
		"bathroom":
			room_pitch = 1.12
		"bedroom":
			room_pitch = 0.93
		_:
			room_pitch = 0.98
	audio_manager.play_at("footstep", position, false, room_pitch)
	var intensity := 0.14 if player != null and player.is_crouching() else 0.24
	var radius := 2.2 if player != null and player.is_crouching() else 3.2
	GameEventBus.player_noise_emitted.emit(position, &"footstep", intensity, radius, &"")

func _room_for(position: Vector3) -> String:
	# Room zones follow the imported Blender plan: kitchen left, corridor center,
	# bathroom right, all in the rear half of the apartment.
	if position.z < -4.55:
		if position.x < 3.20:
			return "kitchen"
		if position.x < 4.45:
			return "hallway"
		return "bathroom"
	return "living"

func _is_occluded(source_position: Vector3) -> bool:
	if player == null:
		return false
	if _room_for(source_position) == _room_for(player.global_position):
		return false
	for body in _door_bodies:
		if is_instance_valid(body) and not bool(body.get_meta("door_open", false)):
			return true
	return false

func _update_scary_events(delta: float) -> void:
	_scare_clock += delta
	if _scare_stage == 0 and _scare_clock > 18.0:
		_scare_stage = 1
		_trigger_knock()
	elif _scare_stage == 1 and _scare_clock > 36.0:
		_scare_stage = 2
		_trigger_object_fall()
	elif _scare_stage == 2 and _scare_clock > 64.0:
		_scare_stage = 3
		_trigger_knock()
	elif _scare_stage == 3 and _scare_clock > 92.0:
		_scare_stage = 4
		_show_message("The tower's fan slows. Something taps once from inside the wall.")
		_stress = 0.72

func _trigger_knock() -> void:
	if audio_manager != null:
		audio_manager.play_at("door_knock", _front_door_position, _is_occluded(_front_door_position))
		audio_manager.play_heartbeat(player.global_position)
	_stress = 1.0
	_show_message("Three slow knocks. Nobody should know you are home.")
	GameEventBus.room_event_started.emit(&"front_door_knock", _front_door_position, 0.75, 8.0)
	if _bulb_light != null:
		var tween := create_tween()
		tween.tween_property(_bulb_light, "light_energy", 0.12, 0.08)
		tween.tween_property(_bulb_light, "light_energy", 0.84, 0.12)
		tween.tween_property(_bulb_light, "light_energy", 0.18, 0.06)
		tween.tween_property(_bulb_light, "light_energy", 0.78, 0.25)

func _trigger_object_fall() -> void:
	if _falling_mug != null:
		_falling_mug.sleeping = false
		_falling_mug.apply_impulse(Vector3(0.9, 0.0, 1.4))
		_falling_mug.set_meta("fallen", true)
		if audio_manager != null:
			audio_manager.play_at("object_fall", _falling_mug.global_position, _is_occluded(_falling_mug.global_position))
	_stress = 0.92
	_show_message("A mug crashes in the kitchen. The sound arrives a moment late.")
	GameEventBus.room_event_started.emit(&"kitchen_object_fall", _falling_mug.global_position if _falling_mug != null else _fridge_position, 0.82, 7.0)
	if _window_light != null:
		_window_light.light_energy = 0.1
		var tween := create_tween()
		tween.tween_property(_window_light, "light_energy", 0.32, 0.9)

func _show_message(message: String) -> void:
	if _message_label == null:
		return
	_message_label.text = message
	_message_timer = 5.0

func _update_hud(delta: float) -> void:
	if player == null:
		return
	if _message_timer > 0.0:
		_message_timer -= delta
		if _message_timer <= 0.0 and _message_label != null:
			_message_label.text = ""
	var target: Object = null
	var prompt := ""
	if not player.external_ui_active and (mystery == null or not mystery.active):
		target = player.get_look_target()
	var hide_state := StringName("exposed")
	if player.hide_component != null:
		hide_state = StringName(player.hide_component.call("state_name"))
	if hide_state == &"hidden" or hide_state == &"peeking":
		prompt = "Q PEEK   SPACE HOLD BREATH   C SHIFT   E EXIT"
	elif hide_state == &"entering" or hide_state == &"exiting":
		prompt = ""
	elif target is Node:
		var node := target as Node
		var kind := str(node.get_meta("kind", ""))
		match kind:
			"door":
				prompt = "[E] OPEN / CLOSE DOOR"
			"note":
				prompt = "[E] READ NOTE"
			"tariq_clue":
				prompt = "[E] READ TARIQ'S NOTE"
			"pc":
				prompt = "[E] SIT AT THE COMPUTER"
			"hide_spot":
				var spot := node.get_meta("hiding_spot") as HidingSpot
				prompt = "[E] QUICK HIDE   HOLD E FOR QUIET ENTRY" if spot != null and spot.can_enter(player) else "[E] MOVE CLOSER TO HIDE"
			"prop":
				if bool(node.get_meta("fallen", false)):
					prompt = "[E] INSPECT OBJECT"
	if _prompt_label != null:
		_prompt_label.text = prompt

	# Match the reticle state to the exact same valid-target test that drives [E].
	var interaction_available := not prompt.is_empty()
	_reticle_focus = move_toward(_reticle_focus, 1.0 if interaction_available else 0.0, delta * 9.0)
	if _reticle_dot != null:
		var dot_size := lerpf(2.0, 4.0, _reticle_focus)
		_reticle_dot.size = Vector2.ONE * dot_size
		_reticle_dot.position = Vector2(-dot_size * 0.5, -dot_size * 0.5)
		var dot_alpha := lerpf(0.18, 0.72, _reticle_focus)
		_reticle_dot.color = Color(0.72, 0.80, 0.82, dot_alpha)

	if _ecg_line != null:
		var points := PackedVector2Array()
		var pulse_speed := 1.8 + _stress * 5.5
		var pulse := absf(sin(Time.get_ticks_msec() * 0.001 * pulse_speed))
		var amplitude := 4.0 + _stress * 15.0
		for i in range(24):
			var x := float(i) * 6.0
			var y := 12.0 + sin(float(i) * 0.42 + Time.get_ticks_msec() * 0.002 * pulse_speed) * 1.2
			if i % 12 == 5:
				y -= amplitude * pulse
			elif i % 12 == 6:
				y += amplitude * 0.65 * pulse
			points.append(Vector2(x, y))
		_ecg_line.points = points
		_ecg_line.default_color = Color(0.82, 0.92, 0.83, 0.45 + _stress * 0.45)

func _open_pause_menu() -> void:
	if mystery != null and mystery.active:
		return
	if _pause_open:
		_resume_game()
		return
	_pause_open = true
	_pause_layer.visible = true

func _resume_game() -> void:
	_pause_open = false
	_pause_layer.visible = false
	if player != null:
		player.controls_enabled = player.hide_component == null or not bool(player.hide_component.call("is_control_locked"))
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _toggle_scanlines() -> void:
	if post_process != null and post_process.has_method("toggle_scanlines"):
		_scanlines_on = bool(post_process.toggle_scanlines())
		_show_message("CRT scanlines: %s" % ("ON" if _scanlines_on else "OFF"))

func _toggle_audio() -> void:
	if audio_manager != null:
		_audio_muted = bool(audio_manager.toggle_mute())
		_show_message("Master audio: %s" % ("MUTED" if _audio_muted else "ON"))

