extends Node
class_name PCMysterySystem

class M13VirtualCursor extends Control:
	var hover_active: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = 1000
		custom_minimum_size = Vector2(24.0, 32.0)
		size = custom_minimum_size
		queue_redraw()

	func set_hover_active(active: bool) -> void:
		if hover_active == active:
			return
		hover_active = active
		queue_redraw()

	func _draw() -> void:
		var shadow := PackedVector2Array([
			Vector2(4.0, 5.0), Vector2(4.0, 29.0), Vector2(10.0, 23.0),
			Vector2(15.0, 31.0), Vector2(19.0, 28.0), Vector2(14.0, 20.0),
			Vector2(21.0, 20.0)
		])
		draw_colored_polygon(shadow, Color(0.0, 0.05, 0.08, 0.68))
		var pointer := PackedVector2Array([
			Vector2(1.0, 1.0), Vector2(1.0, 25.0), Vector2(7.0, 19.0),
			Vector2(12.0, 28.0), Vector2(16.0, 25.0), Vector2(11.0, 17.0),
			Vector2(19.0, 17.0)
		])
		var fill := Color("#eafcff") if not hover_active else Color("#8ff3ff")
		draw_colored_polygon(pointer, fill)
		draw_polyline(PackedVector2Array([
			Vector2(1.0, 1.0), Vector2(1.0, 25.0), Vector2(7.0, 19.0),
			Vector2(12.0, 28.0), Vector2(16.0, 25.0), Vector2(11.0, 17.0),
			Vector2(19.0, 17.0), Vector2(1.0, 1.0)
		]), Color("#07131a"), 1.5, true)

class M13NavIcon extends Control:
	var kind: String = ""
	var tint: Color = Color.WHITE

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(28.0, 28.0)
		size = custom_minimum_size
		queue_redraw()

	func set_tint(color: Color) -> void:
		tint = color
		queue_redraw()

	func _draw() -> void:
		var stroke := 2.0
		var center := Vector2(14.0, 14.0)
		match kind:
			"≡":
				draw_line(Vector2(6, 8), Vector2(22, 8), tint, stroke, true)
				draw_line(Vector2(6, 14), Vector2(22, 14), tint, stroke, true)
				draw_line(Vector2(6, 20), Vector2(22, 20), tint, stroke, true)
			"⌂":
				draw_colored_polygon(PackedVector2Array([Vector2(4, 13), Vector2(14, 4), Vector2(24, 13)]), tint)
				draw_rect(Rect2(8, 12, 12, 10), tint, false, stroke, true)
				draw_line(Vector2(14, 22), Vector2(14, 16), tint, stroke, true)
			"▦":
				for y in [7.0, 14.0, 21.0]:
					draw_line(Vector2(6, y), Vector2(22, y), tint, stroke, true)
				for x in [7.0, 14.0, 21.0]:
					draw_line(Vector2(x, 6), Vector2(x, 22), tint, stroke, true)
			"▣":
				draw_rect(Rect2(5, 6, 18, 15), tint, false, stroke, true)
				draw_line(Vector2(5, 11), Vector2(23, 11), tint, stroke, true)
				draw_line(Vector2(9, 15), Vector2(19, 15), tint, stroke, true)
				draw_line(Vector2(9, 19), Vector2(16, 19), tint, stroke, true)
			"⚙":
				draw_circle(center, 7.0, tint, false, stroke, true)
				draw_circle(center, 2.5, tint, false, stroke, true)
				for angle in range(0, 360, 45):
					var direction := Vector2.from_angle(deg_to_rad(float(angle)))
					draw_line(center + direction * 8.0, center + direction * 11.0, tint, stroke, true)
			"✉":
				draw_rect(Rect2(4, 7, 20, 14), tint, false, stroke, true)
				draw_line(Vector2(5, 8), Vector2(14, 15), tint, stroke, true)
				draw_line(Vector2(23, 8), Vector2(14, 15), tint, stroke, true)
			"◉":
				draw_circle(center, 8.0, tint, false, stroke, true)
				draw_circle(center, 2.5, tint, true)
			"⏻":
				draw_arc(center, 8.0, deg_to_rad(45.0), deg_to_rad(315.0), 24, tint, stroke, true)
				draw_line(Vector2(14, 4), Vector2(14, 14), tint, stroke, true)

signal ending_completed(choice: String)

var apartment: Node
var player: PlayerController
var terminal_scene: Node3D
var monitor_screen: Node3D
var active: bool = false
var solved: bool = false
var selected_ending: String = ""
var current_page: String = "HOME"

var kitchen_note_found: bool = false
var bathroom_note_found: bool = false
var logs_read: bool = false
var voice_memo_read: bool = false

var _screen_ui: Dictionary = {}
var _focus_ui: Dictionary = {}
var _seated_ui: Dictionary = {}
var _seated_overlay_layer: CanvasLayer
var _seated_overlay_frame: Control
var _seated_ui_root: Control
var _html_web_view: Control
var _html_ui_enabled: bool = false
var _ending_layer: CanvasLayer
var _screen_viewport: SubViewport
var _virtual_cursor: M13VirtualCursor
var retro_login: RetroOSLogin
var computer_controller: CRTComputerController
var monitor_center: Vector3 = Vector3.ZERO
var screen_center: Vector3 = Vector3.ZERO
var keyboard_center: Vector3 = Vector3.ZERO
var front_dir: Vector3 = Vector3.ZERO
var right_dir: Vector3 = Vector3.ZERO
var _seat_position: Vector3 = Vector3.ZERO
var _screen_position: Vector3 = Vector3.ZERO
var _seated_camera_local_y: float = 1.05
var _seated_visibility_states: Dictionary = {}

const PAGE_NAMES := ["HOME", "RECEIPTS", "MAIL", "LOGS", "CAMERA", "VOICE", "DECRYPT", "SETTINGS"]

func configure(apartment_node: Node, player_node: PlayerController, terminal_node: Node3D, screen_node: Node3D) -> void:
	apartment = apartment_node
	player = player_node
	terminal_scene = terminal_node
	monitor_screen = screen_node

	var screen_mesh := monitor_screen as MeshInstance3D
	if screen_mesh == null:
		screen_mesh = monitor_screen.get_node_or_null("ScreenMesh") as MeshInstance3D
	if screen_mesh == null:
		push_error("PC mystery system could not resolve the CRT glass mesh.")
		return

	var screen_bounds: AABB = screen_mesh.get_aabb()
	screen_center = screen_mesh.global_transform * screen_bounds.get_center()

	# The front direction is derived from the imported CRT body toward its actual keyboard.
	# This is the shared source of truth used by the camera, click mapping, LED and lights.
	var monitor_shell := apartment.find_child("CRT_90s_Chunky_Sculpted_Cathode_Shell", true, false) as MeshInstance3D
	if monitor_shell != null:
		monitor_center = monitor_shell.global_transform * monitor_shell.get_aabb().get_center()
	else:
		monitor_center = screen_center
		push_warning("CRT shell mesh was not found; using the glass center as monitor_center.")

	var keyboard_mesh := apartment.find_child("Keyboard_90s_Sloped_Chassis", true, false) as MeshInstance3D
	if keyboard_mesh != null:
		keyboard_center = keyboard_mesh.global_transform * keyboard_mesh.get_aabb().get_center()
	else:
		var chair_seat := apartment.find_child("Office_Chair_Sagging_Dark_Fabric_Seat", true, false) as MeshInstance3D
		if chair_seat != null:
			keyboard_center = chair_seat.global_transform * chair_seat.get_aabb().get_center()
			push_warning("Keyboard mesh was not found; deriving CRT front from the desk-chair seat.")
		elif is_instance_valid(player):
			keyboard_center = player.global_position
			push_warning("Keyboard and chair meshes were not found; deriving CRT front from the player position.")

	var front_delta := Vector3(
		keyboard_center.x - monitor_center.x,
		0.0,
		keyboard_center.z - monitor_center.z
	)
	if front_delta.length_squared() < 0.000001:
		push_error("Cannot derive the CRT front direction: keyboard/chair center overlaps monitor center.")
		return
	front_dir = front_delta.normalized()
	right_dir = Vector3.UP.cross(front_dir).normalized()

	# Fallback seat values are based on the same measured frame (used only if the controller is absent).
	var fallback_camera_position := screen_center + front_dir * 0.55
	_seat_position = Vector3(fallback_camera_position.x, 0.03, fallback_camera_position.z)
	_seated_camera_local_y = fallback_camera_position.y - 0.03
	_screen_position = screen_center

	_screen_viewport = terminal_scene.get_node_or_null("ScreenViewport") as SubViewport
	if _screen_viewport == null:
		push_error("PC terminal scene is missing ScreenViewport.")
		return
	var viewport_ui := _screen_viewport.get_node_or_null("TerminalUI") as Control
	if viewport_ui == null:
		push_error("PC terminal scene is missing TerminalUI.")
		return

	_screen_ui = _build_terminal_ui(viewport_ui, true)
	viewport_ui.theme = _make_crisp_ui_theme()
	viewport_ui.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	viewport_ui.clip_contents = true
	_focus_ui = {}
	_build_seated_native_overlay()
	_virtual_cursor = M13VirtualCursor.new()
	_virtual_cursor.name = "M13VirtualPCursor"
	_virtual_cursor.visible = false
	viewport_ui.add_child(_virtual_cursor)
	_virtual_cursor.position = _screen_viewport.size * 0.5 - Vector2(1.0, 1.0)
	_refresh_all()
	_apply_viewport_to_monitor(_screen_viewport)

	retro_login = terminal_scene.get_node_or_null("RetroOSLogin") as RetroOSLogin
	if retro_login != null:
		retro_login.configure_workstation([viewport_ui, _seated_ui_root], [_screen_ui, _seated_ui], "1998", false)
	computer_controller = terminal_scene.get_node_or_null("CRTComputerController") as CRTComputerController
	if computer_controller != null:
		computer_controller.configure(player, self, _screen_viewport, screen_mesh, null, monitor_center, front_dir, right_dir, _seated_overlay_layer, _seated_overlay_frame, _seated_ui_root)

func _apply_viewport_to_monitor(viewport: SubViewport) -> void:
	if monitor_screen == null:
		return
	var mesh_instance := monitor_screen as MeshInstance3D
	if mesh_instance == null:
		mesh_instance = monitor_screen.get_node_or_null("ScreenMesh") as MeshInstance3D
	if mesh_instance == null:
		return

	viewport.size = Vector2i(1280, 960)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	viewport.handle_input_locally = true
	viewport.gui_disable_input = false
	viewport.msaa_2d = Viewport.MSAA_4X
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	var screen_texture := viewport.get_texture()
	var crt_shader := load("res://shaders/psx_crt_monitor.gdshader") as Shader
	if crt_shader == null:
		push_error("CRT monitor shader could not be loaded.")
		return

	var material := ShaderMaterial.new()
	material.shader = crt_shader
	material.set_shader_parameter("screen_texture", screen_texture)
	# Crisp, bright modern dark-UI look with a cool cyan-white bevel glow.
	material.set_shader_parameter("emission_energy", 1.05)
	material.set_shader_parameter("screen_brightness", 1.08)
	material.set_shader_parameter("screen_tint", Vector3(0.90, 0.95, 1.0))
	material.set_shader_parameter("emission_tint", Vector3(0.32, 0.84, 0.91))
	material.set_shader_parameter("crt_flicker", 1.0)
	material.set_shader_parameter("scanline_strength", 0.0)
	material.set_shader_parameter("vignette_strength", 0.06)
	material.set_shader_parameter("static_strength", 0.0)
	material.set_shader_parameter("crt_time", 0.0)
	material.set_shader_parameter("barrel_curvature", 0.015)
	material.set_shader_parameter("glare_strength", 0.04)
	material.set_shader_parameter("bottom_reflection", 0.02)
	material.set_shader_parameter("bezel_darkness", 1.0)
	mesh_instance.material_override = material

func _build_seated_native_overlay() -> void:
	var host: Node = get_tree().current_scene
	if host == null:
		host = apartment
	if host == null:
		push_error("Cannot attach the seated CRT overlay: main scene root is missing.")
		return

	_seated_overlay_layer = CanvasLayer.new()
	_seated_overlay_layer.name = "M13_SeatedNativeCanvas"
	_seated_overlay_layer.layer = 50
	_seated_overlay_layer.visible = false
	_seated_overlay_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	host.add_child(_seated_overlay_layer)

	_seated_overlay_frame = Control.new()
	_seated_overlay_frame.name = "M13_ProjectedGlassRect"
	_seated_overlay_frame.position = Vector2.ZERO
	_seated_overlay_frame.size = Vector2.ZERO
	_seated_overlay_frame.clip_contents = true
	_seated_overlay_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	_seated_overlay_layer.add_child(_seated_overlay_frame)

	var glass_backplate := Panel.new()
	glass_backplate.name = "RoundedGlassBackplate"
	glass_backplate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glass_backplate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var backplate_style := StyleBoxFlat.new()
	backplate_style.bg_color = Color("#080e13")
	backplate_style.border_color = Color("#2b3a46")
	backplate_style.set_border_width_all(2)
	backplate_style.set_corner_radius_all(16)
	glass_backplate.add_theme_stylebox_override("panel", backplate_style)
	_seated_overlay_frame.add_child(glass_backplate)

	_seated_ui_root = Control.new()
	_seated_ui_root.name = "M13_NativeResolutionRoot"
	_seated_ui_root.position = Vector2.ZERO
	_seated_ui_root.size = Vector2(800.0, 600.0)
	_seated_ui_root.mouse_filter = Control.MOUSE_FILTER_PASS
	_seated_ui_root.theme = _make_crisp_ui_theme()
	_seated_overlay_frame.add_child(_seated_ui_root)
	_seated_ui = _build_terminal_ui(_seated_ui_root, true)
	# Native browser is created only after the seated camera has settled.

	var glass_bevel := Panel.new()
	glass_bevel.name = "RoundedGlassBevel"
	glass_bevel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glass_bevel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bevel_style := StyleBoxFlat.new()
	bevel_style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	bevel_style.border_color = Color(0.32, 0.49, 0.56, 0.52)
	bevel_style.set_border_width_all(2)
	bevel_style.set_corner_radius_all(16)
	bevel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.32)
	bevel_style.shadow_size = 7
	glass_bevel.add_theme_stylebox_override("panel", bevel_style)
	_seated_overlay_frame.add_child(glass_bevel)


func _build_html_union10_ui() -> void:
	if is_instance_valid(_html_web_view) or DisplayServer.get_name() == "headless":
		return
	if not ClassDB.class_exists("WebView"):
		push_error("Union10 requires the installed Godot WRY extension.")
		return
	_html_web_view = ClassDB.instantiate("WebView") as Control
	_html_web_view.name = "Union10HtmlWebView"
	_html_web_view.set("full_window_size", false)
	_html_web_view.set("url", "res://ui/union10/index.html")
	_html_web_view.set("focused_when_created", false)
	_html_web_view.set("forward_input_events", false)
	_html_web_view.set("zoom_hotkeys", false)
	_html_web_view.set("devtools", false)
	_html_web_view.set("transparent", false)
	_html_web_view.visible = false
	_html_web_view.position = Vector2(-10000, -10000)
	_html_web_view.size = Vector2(1, 1)
	_html_web_view.connect("ipc_message", _on_html_ipc_message)
	_html_web_view.connect("page_load_finished", _on_html_page_loaded)
	# WRY uses physical child-window pixels. This node must not inherit the
	# logical 800x600 overlay scale or the projected frame's position.
	_seated_overlay_layer.add_child(_html_web_view)
	_html_web_view.call("update_visibility")
	_html_ui_enabled = true
	sync_html_rect(_seated_overlay_frame.get_global_rect())


func sync_html_rect(glass_rect: Rect2) -> void:
	if not is_instance_valid(_html_web_view):
		return
	var transform := get_viewport().get_final_transform()
	var physical_rect := Rect2(transform * glass_rect.position, glass_rect.size * transform.get_scale())
	_html_web_view.position = physical_rect.position.round()
	_html_web_view.size = physical_rect.size.floor()
	_html_web_view.call("resize")


func _on_html_page_loaded(_url: String = "") -> void:
	if not active or not is_instance_valid(_html_web_view):
		return
	_refresh_html_ui()
	sync_html_rect(_seated_overlay_frame.get_global_rect())
	_html_web_view.show()
	_html_web_view.call("update_visibility")
	_html_web_view.call("focus")


func hide_html_ui() -> void:
	if is_instance_valid(_html_web_view):
		_html_web_view.hide()
		_html_web_view.call("update_visibility")
		_html_web_view.call("focus_parent")


func _on_html_ipc_message(message: String) -> void:
	if not active:
		return
	var payload: Variant = JSON.parse_string(message)
	if not payload is Dictionary:
		return
	var kind := str(payload.get("type", ""))
	if kind == "exit":
		exit_pc()
		return
	if kind == "login":
		if retro_login != null:
			var result := retro_login.submit_html_login(str(payload.get("value", "")))
			_html_web_view.call("post_message", JSON.stringify({"type": "login_result", "message": result}))
			_refresh_html_ui()
		return
	if retro_login != null and not retro_login.is_unlocked:
		return
	match kind:
		"page":
			var page := str(payload.get("page", "HOME"))
			if page in PAGE_NAMES:
				_select_page(page)
		"submit_phrase":
			_submit_phrase(str(payload.get("value", "")))
		"ending":
			var choice := str(payload.get("choice", ""))
			if choice in ["EXPOSE", "ERASE", "LEAVE"]:
				_choose_ending(choice)


func _html_narrative_runs(source: String) -> Array[Dictionary]:
	# Serialize text and formatting separately. No markup crosses the bridge.
	var runs: Array[Dictionary] = []
	var tags := RegEx.new()
	tags.compile(r"\[(/?)([a-zA-Z]+)(?:=([^\]]*))?\]")
	for line in source.split("\n"):
		var offset := 0
		var color := "#d7e9ed"
		var bold := false
		var italic := false
		for tag in tags.search_all(line):
			if tag.get_start() > offset:
				runs.append({"text": line.substr(offset, tag.get_start() - offset), "color": color, "bold": bold, "italic": italic})
			var closing: bool = tag.get_string(1) == "/"
			match tag.get_string(2).to_lower():
				"color":
					color = "#d7e9ed" if closing else tag.get_string(3)
				"b":
					bold = not closing
				"i":
					italic = not closing
			offset = tag.get_end()
		runs.append({"text": line.substr(offset) + "\n", "color": color, "bold": bold, "italic": italic})
	return runs


func _refresh_html_ui(status_message: String = "") -> void:
	if not _html_ui_enabled or not is_instance_valid(_html_web_view):
		return
	var state := {
		"type": "state", "page": current_page,
		"runs": _html_narrative_runs(_render_page_text()),
		"clues": _requirements_count(), "solved": solved,
		"locked": retro_login != null and not retro_login.is_unlocked,
		"status": status_message if not status_message.is_empty() else "CLUES %d/4 · SESSION OFFLINE · ESC TO STEP AWAY" % _requirements_count()
	}
	_html_web_view.call("post_message", JSON.stringify(state))


func on_seated_overlay_ready() -> void:
	set_virtual_cursor_visible(false)
	_build_html_union10_ui()
	if is_instance_valid(_html_web_view):
		_on_html_page_loaded()
	elif retro_login != null:
		retro_login.focus_active_gate()

func on_seated_screen_ready() -> void:
	if retro_login != null:
		retro_login.focus_active_gate()


func set_virtual_cursor_position(position: Vector2) -> void:
	if not is_instance_valid(_virtual_cursor):
		return
	_virtual_cursor.visible = active
	_virtual_cursor.position = position - Vector2(1.0, 1.0)
	_virtual_cursor.set_hover_active(false)


func set_virtual_cursor_visible(visible_state: bool) -> void:
	if is_instance_valid(_virtual_cursor):
		_virtual_cursor.visible = visible_state

func _build_terminal_ui(parent: Control, focus: bool) -> Dictionary:
	# A period-correct Windows 10-inspired desktop rendered directly on the CRT.
	var desktop := ColorRect.new()
	desktop.name = "Union10DesktopWallpaper"
	desktop.color = Color("#101923")
	desktop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desktop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(desktop)

	var wallpaper_caption := Label.new()
	wallpaper_caption.text = "UNION10   //   M-13 LOCAL WORKSTATION"
	wallpaper_caption.position = Vector2(12, 4)
	wallpaper_caption.add_theme_color_override("font_color", Color(0.58, 0.79, 0.76, 0.52))
	wallpaper_caption.add_theme_font_size_override("font_size", 12 if not focus else 18)
	wallpaper_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(wallpaper_caption)

	# Desktop shortcuts remain visible when the Explorer window is closed.
	var icon_dock := Panel.new()
	icon_dock.name = "Union10DesktopDock"
	icon_dock.anchor_left = 1.0
	icon_dock.anchor_right = 1.0
	icon_dock.anchor_top = 0.0
	icon_dock.anchor_bottom = 1.0
	icon_dock.offset_left = -264 if focus else -190
	icon_dock.offset_right = -4
	icon_dock.offset_top = 10
	icon_dock.offset_bottom = -42
	icon_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dock_style := StyleBoxFlat.new()
	dock_style.bg_color = Color(0.025, 0.09, 0.14, 0.78)
	dock_style.border_color = Color(0.32, 0.84, 0.91, 0.52)
	dock_style.set_border_width_all(1)
	dock_style.set_corner_radius_all(10)
	dock_style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	dock_style.shadow_size = 8
	icon_dock.add_theme_stylebox_override("panel", dock_style)
	parent.add_child(icon_dock)

	var icons := GridContainer.new()
	icons.name = "DesktopShortcuts"
	icons.columns = 2
	icons.anchor_left = 1.0
	icons.anchor_right = 1.0
	icons.anchor_top = 0.0
	icons.anchor_bottom = 1.0
	icons.offset_left = -178 if not focus else -250
	icons.offset_right = -8
	icons.offset_top = 18 if not focus else 26
	icons.offset_bottom = -34 if not focus else -48
	icons.custom_minimum_size = Vector2(170 if not focus else 242, 0)
	icons.add_theme_constant_override("h_separation", 6 if not focus else 10)
	icons.add_theme_constant_override("v_separation", 5 if not focus else 9)
	parent.add_child(icons)

	var shortcuts := [
		{"symbol": "[PC]", "label": "My Computer", "page": "HOME"},
		{"symbol": "[TXT]", "label": "Documents", "page": "RECEIPTS"},
		{"symbol": "[TXT]", "label": "NOTES.TXT", "page": "RECEIPTS"},
		{"symbol": "[MAIL]", "label": "Mail", "page": "MAIL"},
		{"symbol": "[LOG]", "label": "Boot Logs", "page": "LOGS"},
		{"symbol": "[LOCK]", "label": "Camera Cache", "page": "CAMERA"},
		{"symbol": "[VOICE]", "label": "Voice Memos", "page": "VOICE"},
		{"symbol": "[BIN]", "label": "Recycle Bin", "page": "DECRYPT"},
		{"symbol": "[GEAR]", "label": "System Settings", "page": "SETTINGS"}
	]
	for shortcut in shortcuts:
		var icon_button := Button.new()
		icon_button.flat = true
		icon_button.custom_minimum_size = Vector2(82 if not focus else 116, 68 if not focus else 82)
		icon_button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		icon_button.add_theme_stylebox_override("hover", _make_union10_style(Color(0.10, 0.42, 0.47, 0.65), Color(0.48, 0.70, 0.74)))
		icon_button.add_theme_stylebox_override("pressed", _make_union10_style(Color(0.05, 0.28, 0.33, 0.82), Color(0.78, 0.88, 0.86)))
		var icon_stack := VBoxContainer.new()
		icon_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_stack.add_theme_constant_override("separation", 3 if not focus else 5)
		var icon_texture := TextureRect.new()
		icon_texture.texture = _make_union10_icon(str(shortcut["symbol"]))
		icon_texture.custom_minimum_size = Vector2(32 if not focus else 44, 32 if not focus else 44)
		icon_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_texture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		icon_texture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		icon_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_stack.add_child(icon_texture)
		var icon_label := Label.new()
		icon_label.text = str(shortcut["label"])
		icon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon_label.add_theme_font_size_override("font_size", 13 if not focus else 18)
		icon_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		icon_label.custom_minimum_size = Vector2(76 if not focus else 108, 24 if not focus else 30)
		icon_label.add_theme_color_override("font_color", Color(0.97, 0.98, 0.94))
		icon_label.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.72))
		icon_stack.add_child(icon_label)
		icon_button.add_child(icon_stack)
		icon_button.set_meta("union10_label", str(shortcut["label"]))
		icon_button.set_meta("union10_page", str(shortcut["page"]))
		icon_button.pressed.connect(_select_page.bind(str(shortcut["page"])))
		icon_button.gui_input.connect(_desktop_icon_gui_input.bind(icon_button, str(shortcut["page"]), str(shortcut["label"])))
		icons.add_child(icon_button)

	# Explorer window: dark Union10 title bar, menu strip, address bar and client pane.
	var window := PanelContainer.new()
	window.name = "M13SystemWarningWindow"
	window.anchor_left = 0.03
	window.anchor_top = 0.075
	window.anchor_right = 0.68
	window.anchor_bottom = 0.925
	window.add_theme_stylebox_override("panel", _make_union10_style(Color(0.76, 0.77, 0.75), Color(0.20, 0.20, 0.20)))
	window.visible = true
	parent.add_child(window)

	var window_column := VBoxContainer.new()
	window_column.add_theme_constant_override("separation", 0)
	window.add_child(window_column)

	var title_bar := PanelContainer.new()
	title_bar.custom_minimum_size = Vector2(0, 25 if not focus else 35)
	title_bar.add_theme_stylebox_override("panel", _make_union10_style(Color(0.02, 0.10, 0.36), Color(0.02, 0.10, 0.36)))
	window_column.add_child(title_bar)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 4)
	title_bar.add_child(title_row)
	title_bar.gui_input.connect(_window_title_gui_input.bind(window))

	var window_title := Label.new()
	window_title.text = "Union10 System Warning - M-13"
	window_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	window_title.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	window_title.add_theme_font_size_override("font_size", 16 if not focus else 24)
	title_row.add_child(window_title)

	var minimize_button := Button.new()
	minimize_button.text = "_"
	minimize_button.custom_minimum_size = Vector2(22 if not focus else 30, 19 if not focus else 26)
	minimize_button.add_theme_font_size_override("font_size", 14 if not focus else 19)
	_style_union10_button(minimize_button)
	minimize_button.pressed.connect(_hide_terminal_window.bind(window))
	title_row.add_child(minimize_button)

	var maximize_button := Button.new()
	maximize_button.text = "□"
	maximize_button.custom_minimum_size = Vector2(22 if not focus else 30, 19 if not focus else 26)
	maximize_button.add_theme_font_size_override("font_size", 13 if not focus else 18)
	_style_union10_button(maximize_button)
	maximize_button.pressed.connect(_toggle_terminal_maximize.bind(window, maximize_button))
	title_row.add_child(maximize_button)

	var close_button := Button.new()
	close_button.text = "X"
	close_button.custom_minimum_size = Vector2(22 if not focus else 30, 19 if not focus else 26)
	close_button.add_theme_font_size_override("font_size", 13 if not focus else 18)
	_style_union10_button(close_button)
	close_button.pressed.connect(_hide_terminal_window.bind(window))
	title_row.add_child(close_button)

	var menu_bar := PanelContainer.new()
	menu_bar.add_theme_stylebox_override("panel", _make_union10_style(Color(0.76, 0.77, 0.75), Color(0.88, 0.89, 0.87)))
	window_column.add_child(menu_bar)
	var menu_row := HBoxContainer.new()
	menu_row.add_theme_constant_override("separation", 15 if not focus else 22)
	menu_bar.add_child(menu_row)
	for menu_name in ["File", "Edit", "View", "Favorites", "Tools", "Help"]:
		var menu_label := Label.new()
		menu_label.text = menu_name
		menu_label.add_theme_color_override("font_color", Color("#c9d7df"))
		menu_label.add_theme_font_size_override("font_size", 13 if not focus else 18)
		menu_row.add_child(menu_label)

	var address_bar := PanelContainer.new()
	address_bar.add_theme_stylebox_override("panel", _make_union10_style(Color(0.80, 0.81, 0.79), Color(0.88, 0.89, 0.87)))
	window_column.add_child(address_bar)
	var address_row := HBoxContainer.new()
	address_row.add_theme_constant_override("separation", 6)
	address_bar.add_child(address_row)
	var address_label := Label.new()
	address_label.text = "Address:"
	address_label.add_theme_color_override("font_color", Color("#9cacb6"))
	address_label.add_theme_font_size_override("font_size", 12 if not focus else 17)
	address_row.add_child(address_label)
	var address_value := Label.new()
	address_value.text = "C:\\UNION10\\M13\\LOCAL"
	address_value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	address_value.add_theme_color_override("font_color", Color("#e4edf2"))
	address_value.add_theme_font_size_override("font_size", 12 if not focus else 17)
	address_row.add_child(address_value)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 2)
	tabs.add_theme_constant_override("margin_left", 3)
	tabs.add_theme_constant_override("margin_right", 3)
	window_column.add_child(tabs)
	for page_name in PAGE_NAMES:
		var tab := Button.new()
		tab.text = page_name
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size = Vector2(0, 24 if not focus else 34)
		tab.add_theme_font_size_override("font_size", 11 if not focus else 16)
		_style_union10_button(tab)
		tab.pressed.connect(_select_page.bind(page_name))
		tabs.add_child(tab)
	tabs.visible = false

	var client_frame := PanelContainer.new()
	client_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	client_frame.add_theme_stylebox_override("panel", _make_union10_style(Color(0.93, 0.93, 0.91), Color(0.45, 0.45, 0.45)))
	window_column.add_child(client_frame)
	var client_row := HBoxContainer.new()
	client_row.add_theme_constant_override("separation", 8)
	client_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	client_frame.add_child(client_row)
	var explorer_nav := VBoxContainer.new()
	explorer_nav.custom_minimum_size = Vector2(142 if not focus else 190, 0)
	explorer_nav.add_theme_constant_override("separation", 4)
	client_row.add_child(explorer_nav)
	var nav_title := Label.new()
	nav_title.text = "QUICK ACCESS"
	nav_title.add_theme_color_override("font_color", Color("#52d6e8"))
	nav_title.add_theme_font_size_override("font_size", 11 if not focus else 15)
	explorer_nav.add_child(nav_title)
	for nav_item in [
		{"label": "This PC", "page": "HOME"},
		{"label": "Documents", "page": "RECEIPTS"},
		{"label": "Mail", "page": "MAIL"},
		{"label": "Boot Logs", "page": "LOGS"},
		{"label": "Camera Cache", "page": "CAMERA"},
		{"label": "Voice Memos", "page": "VOICE"},
		{"label": "Settings", "page": "SETTINGS"}
	]:
		var nav_button := Button.new()
		nav_button.text = "  " + str(nav_item["label"])
		nav_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		nav_button.custom_minimum_size = Vector2(0, 32 if not focus else 40)
		nav_button.add_theme_font_size_override("font_size", 12 if not focus else 16)
		_style_union10_button(nav_button)
		nav_button.pressed.connect(_select_page.bind(str(nav_item["page"])))
		explorer_nav.add_child(nav_button)

	var content := RichTextLabel.new()
	content.name = "ExplorerContent"
	content.bbcode_enabled = true
	content.scroll_active = true
	content.scroll_following = true
	content.selection_enabled = true
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.custom_minimum_size = Vector2(0, 154 if not focus else 260)
	content.add_theme_color_override("default_color", Color("#d7e2e8"))
	content.add_theme_color_override("font_selected_color", Color(1.0, 1.0, 1.0))
	content.add_theme_font_size_override("normal_font_size", 15 if not focus else 24)
	content.add_theme_font_size_override("bold_font_size", 16 if not focus else 26)
	content.add_theme_stylebox_override("normal", _make_union10_style(Color(0.94, 0.94, 0.92), Color(0.94, 0.94, 0.92)))
	client_row.add_child(content)

	var entry_row := HBoxContainer.new()
	entry_row.add_theme_constant_override("separation", 5)
	window_column.add_child(entry_row)
	var entry := LineEdit.new()
	entry.placeholder_text = "Enter the dead-drop phrase..."
	entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entry.custom_minimum_size = Vector2(0, 26 if not focus else 36)
	entry.add_theme_font_size_override("font_size", 14 if not focus else 20)
	entry.add_theme_color_override("font_color", Color("#e4edf2"))
	entry.text_submitted.connect(_submit_phrase)
	entry_row.add_child(entry)
	var submit := Button.new()
	submit.text = "DECRYPT"
	submit.custom_minimum_size = Vector2(76 if not focus else 112, 26 if not focus else 36)
	submit.add_theme_font_size_override("font_size", 13 if not focus else 18)
	_style_union10_button(submit)
	submit.pressed.connect(_submit_from_entry.bind(entry))
	entry_row.add_child(submit)

	var ending_buttons := HBoxContainer.new()
	ending_buttons.add_theme_constant_override("separation", 5)
	window_column.add_child(ending_buttons)
	for ending_name in ["EXPOSE", "ERASE", "SURVIVE THE KNOCK"]:
		var ending_button := Button.new()
		ending_button.text = ending_name
		ending_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ending_button.custom_minimum_size = Vector2(0, 27 if not focus else 38)
		ending_button.add_theme_font_size_override("font_size", 12 if not focus else 17)
		_style_union10_button(ending_button)
		ending_button.pressed.connect(_choose_ending.bind(ending_name))
		ending_buttons.add_child(ending_button)
	ending_buttons.visible = false

	var status_bar := PanelContainer.new()
	status_bar.add_theme_stylebox_override("panel", _make_union10_style(Color(0.76, 0.77, 0.75), Color(0.88, 0.89, 0.87)))
	window_column.add_child(status_bar)
	var status := Label.new()
	status.text = "Ready"
	status.add_theme_color_override("font_color", Color("#9cacb6"))
	status.add_theme_font_size_override("font_size", 12 if not focus else 17)
	status_bar.add_child(status)

	# Windows-style taskbar and Start menu.
	var taskbar := PanelContainer.new()
	taskbar.name = "Union10Taskbar"
	taskbar.anchor_left = 0.0
	taskbar.anchor_right = 1.0
	taskbar.anchor_top = 1.0
	taskbar.anchor_bottom = 1.0
	taskbar.offset_top = -29 if not focus else -40
	taskbar.offset_bottom = 0
	taskbar.add_theme_stylebox_override("panel", _make_union10_style(Color(0.76, 0.77, 0.75), Color(0.96, 0.96, 0.94)))
	parent.add_child(taskbar)

	var task_row := HBoxContainer.new()
	task_row.add_theme_constant_override("separation", 5)
	taskbar.add_child(task_row)

	var start_button := Button.new()
	start_button.text = "⊞  Union10"
	start_button.custom_minimum_size = Vector2(58 if not focus else 82, 22 if not focus else 30)
	start_button.add_theme_font_size_override("font_size", 13 if not focus else 18)
	_style_union10_button(start_button)
	task_row.add_child(start_button)

	var search := LineEdit.new()
	search.name = "Union10Search"
	search.placeholder_text = "Type here to search"
	search.custom_minimum_size = Vector2(120 if not focus else 190, 22 if not focus else 30)
	search.add_theme_font_size_override("font_size", 12 if not focus else 16)
	search.text_changed.connect(_filter_desktop_shortcuts.bind(icons))
	task_row.add_child(search)

	var task_app_button := Button.new()
	task_app_button.text = "Union10 File Explorer"
	task_app_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	task_app_button.custom_minimum_size = Vector2(0, 22 if not focus else 30)
	task_app_button.add_theme_font_size_override("font_size", 12 if not focus else 16)
	_style_union10_button(task_app_button)
	task_app_button.visible = false
	task_app_button.pressed.connect(_restore_terminal_window.bind(window))
	task_row.add_child(task_app_button)

	var network_status := Label.new()
	network_status.name = "NetworkStatus"
	network_status.text = "OFFLINE  |  M-13"
	network_status.custom_minimum_size = Vector2(112 if not focus else 150, 0)
	network_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	network_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	network_status.add_theme_color_override("font_color", Color("#9cacb6"))
	network_status.add_theme_font_size_override("font_size", 11 if not focus else 15)
	task_row.add_child(network_status)

	var clock := Label.new()
	clock.name = "SystemClock"
	clock.text = "03:07 AM"
	clock.custom_minimum_size = Vector2(65 if not focus else 88, 0)
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	clock.add_theme_color_override("font_color", Color("#d7e2e8"))
	clock.add_theme_font_size_override("font_size", 12 if not focus else 16)
	task_row.add_child(clock)

	var start_menu := PanelContainer.new()
	start_menu.name = "Union10StartMenu"
	start_menu.anchor_left = 0.0
	start_menu.anchor_right = 0.0
	start_menu.anchor_top = 1.0
	start_menu.anchor_bottom = 1.0
	start_menu.offset_left = 6
	start_menu.offset_right = 186 if not focus else 250
	start_menu.offset_top = -224 if not focus else -300
	start_menu.offset_bottom = -31 if not focus else -42
	start_menu.visible = false
	start_menu.add_theme_stylebox_override("panel", _make_union10_style(Color(0.76, 0.77, 0.75), Color(0.96, 0.96, 0.94)))
	parent.add_child(start_menu)

	var start_column := VBoxContainer.new()
	start_column.add_theme_constant_override("separation", 2)
	start_menu.add_child(start_column)
	var start_banner := Label.new()
	start_banner.text = "UNION10  |  M-13 LOCAL SYSTEM"
	start_banner.add_theme_color_override("font_color", Color(0.02, 0.10, 0.36))
	start_banner.add_theme_font_size_override("font_size", 13 if not focus else 18)
	start_column.add_child(start_banner)
	for item in [
		{"label": "My Computer", "page": "HOME"},
		{"label": "Inbox", "page": "MAIL"},
		{"label": "Receipts", "page": "RECEIPTS"},
		{"label": "Boot Logs", "page": "LOGS"},
		{"label": "Camera Cache", "page": "CAMERA"},
		{"label": "Voice Memos", "page": "VOICE"},
		{"label": "M-13 Decrypt", "page": "DECRYPT"},
		{"label": "System Settings", "page": "SETTINGS"}
	]:
		var start_item := Button.new()
		start_item.text = str(item["label"])
		start_item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		start_item.custom_minimum_size = Vector2(0, 20 if not focus else 27)
		start_item.add_theme_font_size_override("font_size", 12 if not focus else 17)
		_style_union10_button(start_item)
		start_item.pressed.connect(_start_menu_open_page.bind(start_menu, str(item["page"])))
		start_column.add_child(start_item)

	var shutdown := Button.new()
	shutdown.text = "Shut Down..."
	shutdown.alignment = HORIZONTAL_ALIGNMENT_LEFT
	shutdown.custom_minimum_size = Vector2(0, 22 if not focus else 30)
	shutdown.add_theme_font_size_override("font_size", 12 if not focus else 17)
	_style_union10_button(shutdown)
	shutdown.pressed.connect(_start_menu_shutdown.bind(start_menu))
	start_column.add_child(shutdown)

	start_button.pressed.connect(_toggle_start_menu.bind(start_menu))

	return {
		"desktop": desktop,
		"wallpaper_caption": wallpaper_caption,
		"icons": icons,
		"icon_dock": icon_dock,
		"content": content,
		"entry": entry,
		"entry_row": entry_row,
		"ending_buttons": ending_buttons,
		"status": status,
		"window": window,
		"window_title": window_title,
		"taskbar": taskbar,
		"task_app_button": task_app_button,
		"start_menu": start_menu
	}


func _fill_icon_rect(image: Image, left: int, top: int, right: int, bottom: int, tint: Color) -> void:
	for y in range(top, bottom + 1):
		for x in range(left, right + 1):
			image.set_pixel(x, y, tint)


func _make_union10_icon(kind: String) -> Texture2D:
	# Small source icons are rendered with linear filtering so the monitor stays clean.
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))
	var shadow := Color(0.12, 0.15, 0.16, 1.0)
	var silver := Color(0.78, 0.79, 0.74, 1.0)
	var white := Color(0.96, 0.95, 0.84, 1.0)
	var blue := Color(0.08, 0.25, 0.55, 1.0)
	var cyan := Color(0.20, 0.67, 0.78, 1.0)
	var yellow := Color(0.86, 0.71, 0.28, 1.0)
	var green := Color(0.20, 0.48, 0.28, 1.0)
	match kind:
		"[PC]":
			_fill_icon_rect(image, 1, 2, 14, 10, shadow)
			_fill_icon_rect(image, 2, 3, 13, 9, silver)
			_fill_icon_rect(image, 4, 4, 11, 8, blue)
			_fill_icon_rect(image, 5, 5, 10, 7, cyan)
			_fill_icon_rect(image, 7, 10, 8, 12, shadow)
			_fill_icon_rect(image, 4, 13, 11, 14, silver)
		"[TXT]":
			_fill_icon_rect(image, 3, 1, 12, 14, shadow)
			_fill_icon_rect(image, 2, 1, 11, 13, white)
			_fill_icon_rect(image, 9, 1, 11, 3, silver)
			_fill_icon_rect(image, 4, 5, 9, 5, blue)
			_fill_icon_rect(image, 4, 7, 9, 7, blue)
			_fill_icon_rect(image, 4, 9, 8, 9, blue)
			_fill_icon_rect(image, 4, 11, 9, 11, blue)
		"[MAIL]":
			_fill_icon_rect(image, 1, 4, 14, 12, shadow)
			_fill_icon_rect(image, 2, 5, 13, 11, white)
			_fill_icon_rect(image, 2, 5, 7, 9, yellow)
			_fill_icon_rect(image, 8, 5, 13, 9, yellow)
			_fill_icon_rect(image, 3, 6, 8, 10, blue)
			_fill_icon_rect(image, 7, 6, 12, 10, blue)
			_fill_icon_rect(image, 6, 8, 9, 9, white)
		"[BIN]":
			_fill_icon_rect(image, 3, 2, 12, 3, shadow)
			_fill_icon_rect(image, 5, 1, 10, 2, silver)
			_fill_icon_rect(image, 4, 4, 11, 14, shadow)
			_fill_icon_rect(image, 5, 5, 10, 13, cyan)
			_fill_icon_rect(image, 6, 6, 6, 12, silver)
			_fill_icon_rect(image, 8, 6, 8, 12, silver)
			_fill_icon_rect(image, 10, 6, 10, 12, silver)
		"[VOICE]":
			_fill_icon_rect(image, 6, 2, 9, 4, shadow)
			_fill_icon_rect(image, 4, 4, 11, 11, blue)
			_fill_icon_rect(image, 5, 5, 10, 10, cyan)
			_fill_icon_rect(image, 7, 11, 8, 14, shadow)
		"[GEAR]":
			_fill_icon_rect(image, 5, 3, 10, 12, silver)
			_fill_icon_rect(image, 3, 5, 12, 10, silver)
			_fill_icon_rect(image, 7, 6, 8, 9, blue)
		_:
			_fill_icon_rect(image, 3, 3, 12, 12, green)
			_fill_icon_rect(image, 4, 4, 11, 11, cyan)
	return ImageTexture.create_from_image(image)


func _make_union10_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	var is_accent := background.g > 0.35 and background.b > 0.35
	style.bg_color = Color("#1b3440") if is_accent else Color("#18232d")
	style.border_color = Color("#52d6e8") if is_accent else Color("#334653")
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.set_corner_radius_all(4)
	style.content_margin_left = 10.0
	style.content_margin_top = 6.0
	style.content_margin_right = 10.0
	style.content_margin_bottom = 6.0
	return style


func _style_union10_button(button: Button) -> void:
	button.add_theme_stylebox_override("normal", _make_union10_style(Color(0.76, 0.77, 0.75), Color(0.98, 0.98, 0.96)))
	button.add_theme_stylebox_override("hover", _make_union10_style(Color(0.83, 0.84, 0.82), Color(0.98, 0.98, 0.96)))
	button.add_theme_stylebox_override("pressed", _make_union10_style(Color(0.62, 0.63, 0.61), Color(0.40, 0.40, 0.40)))
	button.add_theme_color_override("font_color", Color("#d7e2e8"))
	button.add_theme_color_override("font_hover_color", Color("#ffffff"))
	button.add_theme_color_override("font_pressed_color", Color("#52d6e8"))


func _toggle_start_menu(menu: Control) -> void:
	if menu != null:
		menu.visible = not menu.visible


func _start_menu_open_page(menu: Control, page_name: String) -> void:
	if menu != null:
		menu.visible = false
	_select_page(page_name)


func _start_menu_shutdown(menu: Control) -> void:
	if menu != null:
		menu.visible = false
	exit_pc()


func _hide_terminal_window(window: Control) -> void:
	if window != null:
		window.visible = false
	for ui in [_screen_ui, _focus_ui, _seated_ui]:
		if not ui.is_empty() and ui.has("task_app_button"):
			(ui["task_app_button"] as Control).visible = true


func _window_title_gui_input(event: InputEvent, window: Control) -> void:
	if window == null:
		return
	if event is InputEventMouseButton:
		var button_event := event as InputEventMouseButton
		if button_event.button_index != MOUSE_BUTTON_LEFT:
			return
		if button_event.pressed:
			var size_before := window.size
			var position_before := window.position
			window.anchor_left = 0.0
			window.anchor_top = 0.0
			window.anchor_right = 0.0
			window.anchor_bottom = 0.0
			window.offset_left = position_before.x
			window.offset_top = position_before.y
			window.offset_right = position_before.x + size_before.x
			window.offset_bottom = position_before.y + size_before.y
			window.set_meta("union10_dragging", true)
		else:
			window.set_meta("union10_dragging", false)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and bool(window.get_meta("union10_dragging", false)):
		var motion := event as InputEventMouseMotion
		window.position += motion.relative
		get_viewport().set_input_as_handled()


func _toggle_terminal_maximize(window: Control, button: Button) -> void:
	if window == null:
		return
	var maximized := bool(window.get_meta("union10_maximized", false))
	if maximized:
		window.anchor_left = 0.03
		window.anchor_top = 0.075
		window.anchor_right = 0.68
		window.anchor_bottom = 0.925
		window.offset_left = 0.0
		window.offset_top = 0.0
		window.offset_right = 0.0
		window.offset_bottom = 0.0
		window.set_meta("union10_maximized", false)
		if button != null:
			button.text = "□"
	else:
		window.anchor_left = 0.02
		window.anchor_top = 0.02
		window.anchor_right = 0.98
		window.anchor_bottom = 0.94
		window.offset_left = 0.0
		window.offset_top = 0.0
		window.offset_right = 0.0
		window.offset_bottom = 0.0
		window.set_meta("union10_maximized", true)
		if button != null:
			button.text = "❐"


func _restore_terminal_window(window: Control) -> void:
	if window != null:
		window.visible = true
	for ui in [_screen_ui, _focus_ui, _seated_ui]:
		if not ui.is_empty() and ui.has("start_menu"):
			(ui["start_menu"] as Control).visible = false

func enter_pc() -> void:
	if active or player == null:
		return
	active = true
	current_page = "HOME"
	set_virtual_cursor_visible(computer_controller == null)
	_set_seated_props_hidden(true)
	_refresh_all()
	if apartment != null and apartment.has_method("set_crt_seated_lighting"):
		apartment.call("set_crt_seated_lighting", true)
	if retro_login != null:
		retro_login.show_login_if_locked()
	if computer_controller != null:
		computer_controller.enter_computer()
	else:
		player.enter_terminal(_seat_position, _screen_position, _seated_camera_local_y, 90.0)

func exit_pc() -> void:
	if not active:
		return
	active = false
	set_virtual_cursor_visible(false)
	_set_seated_props_hidden(false)
	if _ending_layer != null:
		_ending_layer.queue_free()
		_ending_layer = null
	if apartment != null and apartment.has_method("set_crt_seated_lighting"):
		apartment.call("set_crt_seated_lighting", false)
	if computer_controller != null:
		computer_controller.exit_computer()
	elif player != null:
		player.exit_terminal()

func toggle_focus_overlay() -> void:
	# Focus mode was a floating CanvasLayer. The CRT is now always diegetic.
	return

func is_focus_overlay_visible() -> bool:
	return false

func set_login_password(password: String, clue_found: bool) -> void:
	if retro_login != null:
		retro_login.set_clue_state(password, clue_found)

func register_apartment_clue(clue_id: String) -> void:
	match clue_id:
		"kitchen_note":
			kitchen_note_found = true
		"bathroom_note":
			bathroom_note_found = true
		_:
			return
	_refresh_all()

func _select_page(page_name: String) -> void:
	current_page = page_name
	for ui in [_screen_ui, _focus_ui, _seated_ui]:
		if not ui.is_empty():
			if ui.has("window"):
				(ui["window"] as Control).visible = true
			if ui.has("task_app_button"):
				(ui["task_app_button"] as Control).visible = true
			if ui.has("start_menu"):
				(ui["start_menu"] as Control).visible = false
	if page_name == "LOGS":
		logs_read = true
	elif page_name == "VOICE":
		voice_memo_read = true
	_refresh_all()
	if apartment != null and apartment.has_method("on_terminal_page_read"):
		apartment.on_terminal_page_read(page_name)

func _submit_from_entry(entry: LineEdit) -> void:
	_submit_phrase(entry.text)

func _submit_phrase(value: String) -> void:
	var phrase := value.strip_edges().to_upper()
	if not kitchen_note_found or not bathroom_note_found or not logs_read or not voice_memo_read:
		_set_status("LOCKED // COLLECT BOTH APARTMENT NOTES AND READ LOGS + VOICE.")
		return
	if phrase != "BLUE THURSDAY":
		_set_status("ACCESS DENIED // PHRASE DOES NOT MATCH.")
		return
	solved = true
	_set_status("DEAD-DROP DECRYPTED // THREE OWNERS LINKED.")
	_refresh_all()

func _requirements_count() -> int:
	var count := 0
	if kitchen_note_found:
		count += 1
	if bathroom_note_found:
		count += 1
	if logs_read:
		count += 1
	if voice_memo_read:
		count += 1
	return count

func _requirements_met() -> bool:
	return kitchen_note_found and bathroom_note_found and logs_read and voice_memo_read

func _render_page_text() -> String:
	match current_page:
		"RECEIPTS":
			return "[color=#75d99a]ARCHIVED PURCHASE RECEIPTS[/color]\n\nBUYER #01 — KARIM N.\nDate: 14 JUN 2024  |  Unit: M-13\nPaid cash. Seller field: [color=#e6c77b]NORTH DOCK / LOCKER 04[/color]\nStatus: buyer later confirmed deceased; device resold 6 days later.\n\nBUYER #02 — SAMIR H.\nDate: 02 SEP 2024  |  Unit: M-13\nPaid cash. Same seller code. Investigation later marked buyer deceased.\n\nBUYER #03 — WAEL S.\nDate: 19 JAN 2025  |  Unit: M-13\nPaid cash. Same seller code. Last support request: 'It boots by itself.' Buyer later confirmed deceased.\n\n[color=#8ea99a]The serial number never changes. The buyer record does.[/color]"
		"MAIL":
			return "[color=#75d99a]RECOVERED MAIL // LOCAL CACHE[/color]\n\nFROM: dockrunner@relay.local\nTO: seller-04@relay.local\nSUBJECT: resale protocol\n\nDo not wipe the M-13 tower. The beacon is part of the agreement. It only reports after a clean second boot and ties the tower to its new buyer. The crew uses that confirmation to locate each buyer. Buyers think they purchased a computer; they actually confirm that the dead-drop is still active.\n\nFROM: unknown\nSUBJECT: stop asking about the buyers\n\nThe ledger is safer than the people who carry it. Keep the phrase off the network."
		"LOGS":
			return "[color=#75d99a]BOOT / NETWORK DIAGNOSTICS[/color]\n\n00:12:57  POWER STATE: STANDBY\n00:12:59  BOOT COUNT: 01\n00:13:00  BOOT COUNT: 02  [color=#ffcc72]BEACON ARMED[/color]\n00:13:01  PAYLOAD: DEAD-DROP PING\n00:13:02  DESTINATION: NORTH DOCK / LOCKER 04\n\nNOTICE: The beacon is emitted on the [b]second boot[/b] at 00:13. The machine's serial M-13 is the tracking key.\n\n[color=#8ea99a]The apartment notes may explain how to stop it.[/color]"
		"CAMERA":
			return "[color=#75d99a]CAMERA CACHE // LAST KNOWN FRAMES[/color]\n\nCAM 01 — NORTH DOCK: a delivery van returns to the same loading bay.\nCAM 02 — STAIRWELL: three separate buyers carry an identical tower.\nCAM 03 — APARTMENT DOOR: an empty hallway; the timestamp jumps from 00:12 to 00:14.\n\nFRAME CORRUPTION: [color=#ffcc72]M-13 / REPEAT EVENT[/color]\n\nNo faces are stored. Only the serial number and the beacon time."
		"VOICE":
			return "[color=#75d99a]VOICE MEMO // RECOVERED FROM CACHE[/color]\n\n[PLAYBACK TRANSCRIPT — 00:41]\n\n'If this is still playing, the second boot happened. They never needed to follow the buyer. They follow the tower's ping. The note from the kitchen has the phrase. The bathroom note has the timing. Keep it offline, and don't let the machine call home again. Blue Thursday. That's the dead-drop phrase.'\n\n[END OF TRANSCRIPT]"
		"SETTINGS":
			return "[color=#75d99a]UNION10 SYSTEM SETTINGS[/color]\n\nDISPLAY\nResolution: 1280 x 960 logical\nCRT projection: ACTIVE\nScanlines: disabled for readability\n\nSOUND\nUI feedback: ENABLED\nAmbient apartment audio: ENABLED\n\nSYSTEM INFORMATION\nOperating System: Union10\nComputer Name: M-13\nUser: Tariq\nNetwork: DISCONNECTED\nStatus: RESTRICTED OFFLINE MODE\n\nPOWER\nUse the Start menu power option or press ESC to leave the workstation."
		"DECRYPT":
			if solved:
				return "[color=#75d99a]DEAD-DROP UNLOCKED[/color]\n\nThe phrase matches. The receipts, beacon log, and apartment notes resolve into one chain: the M-13 tower was used to identify each new buyer and pass a confirmation ping to the same locker.\n\nChoose what to do with the ledger. There is no clean answer."
			var missing := PackedStringArray()
			if not kitchen_note_found:
				missing.append("KITCHEN NOTE")
			if not bathroom_note_found:
				missing.append("BATHROOM NOTE")
			if not logs_read:
				missing.append("BOOT LOG")
			if not voice_memo_read:
				missing.append("VOICE MEMO")
			return "[color=#75d99a]DEAD-DROP ACCESS // LOCKED[/color]\n\nClues confirmed: %d / 4\nMissing: %s\n\nWhen all clues are collected, enter the dead-drop phrase.\n\nHint: the receipt code is not the password. Look for the repeated phrase in the apartment." % [_requirements_count(), ", ".join(missing)]
		_:
			return "[color=#9b1d18][b]SYSTEM WARNING[/b][/color]       [color=#8b1c18]M-13 / LOCAL DEVICE[/color]\n\nUnion10 has detected an unexpected device state.\n\n[b]DEVICE SERIAL:[/b] M-13\n[b]NETWORK:[/b] DISCONNECTED\n[b]SESSION:[/b] LOCAL / 03:07 AM\n[b]LAST OWNER:[/b] UNKNOWN\n\n[color=#315b50]The system is operating in restricted offline mode. Some files may have been recovered from a previous user profile.[/color]\n\nOpen NOTES.TXT, Mail and the recovered folders to inspect the previous owner's files.\n\n[color=#777777]Press ESC to leave the computer.[/color]"


func _page_window_title() -> String:
	match current_page:
		"HOME":
			return "System Warning - M-13"
		"RECEIPTS":
			return "C:\\M13\\Receipts"
		"MAIL":
			return "Inbox - Local Mail"
		"LOGS":
			return "Boot and Network Logs"
		"CAMERA":
			return "Camera Cache"
		"VOICE":
			return "Voice Memo Archive"
		"DECRYPT":
			return "Recycle Bin - M-13 Recovery"
		"SETTINGS":
			return "Union10 System Settings"
		_:
			return "Union10 File Explorer"


func _refresh_all() -> void:
	for ui in [_screen_ui, _focus_ui, _seated_ui]:
		if ui.is_empty():
			continue
		var content := ui["content"] as RichTextLabel
		content.text = _render_page_text()
		if ui.has("window_title"):
			(ui["window_title"] as Label).text = _page_window_title()
		var entry := ui["entry"] as LineEdit
		entry.visible = current_page == "DECRYPT" and not solved
		if ui.has("entry_row"):
			(ui["entry_row"] as Control).visible = current_page == "DECRYPT" and not solved
		var buttons := ui["ending_buttons"] as HBoxContainer
		buttons.visible = current_page == "DECRYPT" and solved
		var status := ui["status"] as Label
		status.text = "CLUES %d/4  |  SESSION OFFLINE  |  FOCUS: F" % _requirements_count()
	_refresh_html_ui()

func _set_status(message: String) -> void:
	for ui in [_screen_ui, _focus_ui, _seated_ui]:
		if ui.is_empty():
			continue
		var status := ui["status"] as Label
		status.text = message
	if _html_ui_enabled and is_instance_valid(_html_web_view):
		_html_web_view.call("post_message", JSON.stringify({"type": "state", "page": current_page, "text": _render_page_text().replace("[color=#75d99a]", "").replace("[/color]", "").replace("[b]", "").replace("[/b]", ""), "clues": _requirements_count(), "solved": solved, "status": message}))

func _choose_ending(choice: String) -> void:
	if not solved or _ending_layer != null:
		return
	selected_ending = choice
	var ending_text := ""
	match choice:
		"EXPOSE":
			ending_text = "You copy the ledger and schedule an offline handoff to a journalist. The tower is still humming, but its secrets are no longer private. Somewhere beyond the apartment, a phone begins to ring."
		"ERASE":
			ending_text = "You destroy the payload and wipe the local cache. The receipts remain as proof, but the beacon is silent. For the first time tonight, the refrigerator is the loudest thing in the apartment."
		_:
			ending_text = "You pull the network cable and leave the tower dark. Three knocks answer from the other side of the front door. You do not open it. The screen stays black."
	_show_ending(choice, ending_text)
	ending_completed.emit(choice)

func _show_ending(title_text: String, body_text: String) -> void:
	_ending_layer = CanvasLayer.new()
	_ending_layer.name = "DemoEnding"
	_ending_layer.layer = 50
	_ending_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_ending_layer)
	var background := ColorRect.new()
	background.color = Color(0.005, 0.008, 0.01, 0.98)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ending_layer.add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ending_layer.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(680, 360)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	panel.add_child(column)
	var overline := Label.new()
	overline.text = "BLUE THURSDAY // DEMO ENDING"
	overline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overline.add_theme_color_override("font_color", Color(0.42, 0.86, 0.58))
	column.add_child(overline)
	var title := Label.new()
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color(0.82, 0.92, 0.84))
	column.add_child(title)
	var body := Label.new()
	body.text = body_text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_theme_font_size_override("font_size", 16)
	body.add_theme_color_override("font_color", Color(0.68, 0.76, 0.7))
	column.add_child(body)
	var close_button := Button.new()
	close_button.text = "RETURN TO APARTMENT"
	close_button.custom_minimum_size = Vector2(0, 44)
	close_button.pressed.connect(_close_ending)
	column.add_child(close_button)

func _close_ending() -> void:
	if _ending_layer != null:
		_ending_layer.queue_free()
		_ending_layer = null
	exit_pc()


# ---------------------------------------------------------------------------
# Modern dark glassmorphic "M-13 // LOCAL WORKSTATION" UI.
# Returns the same dictionary keys the rest of the system (and RetroOSLogin)
# expect, so page navigation, decrypt entry, endings and login still work.
# ---------------------------------------------------------------------------
func _make_crisp_ui_theme() -> Theme:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Segoe UI", "Inter", "Roboto", "Noto Sans", "Arial"])
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	font.hinting = TextServer.HINTING_NORMAL
	font.oversampling = 0.0
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 16
	return theme


func _ui_font(base_size: int, compact: bool) -> int:
	var factor := 0.78 if compact else 1.0
	return maxi(10, int(round(float(base_size) * factor)))


func _ui_px(base_size: int, compact: bool) -> int:
	var factor := 0.72 if compact else 1.0
	return maxi(6, int(round(float(base_size) * factor)))


func _mark_metric(control: Control, metric: String) -> void:
	if control != null:
		control.set_meta("m13_font_metric", metric)


func _build_modern_terminal_ui(parent: Control, compact: bool = false) -> Dictionary:
	var accent := Color(0.322, 0.839, 0.910)
	var bg_deep := Color("#0e141a")
	var card := Color(0.075, 0.106, 0.137)
	var line := Color(0.169, 0.227, 0.275)
	var dim := Color(0.62, 0.70, 0.76)
	var nav_rows: Array = []

	var desktop := ColorRect.new()
	desktop.name = "WorkstationBackground"
	desktop.color = bg_deep
	desktop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desktop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(desktop)

	var overlay := _build_geo_overlay(accent)
	parent.add_child(overlay)

	var click_player := AudioStreamPlayer.new()
	click_player.name = "UIClickPlayer"
	click_player.stream = _make_click_stream()
	click_player.volume_db = -12.0
	parent.add_child(click_player)

	var root := MarginContainer.new()
	root.name = "WorkstationRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("margin_left", _ui_px(10, compact))
	root.add_theme_constant_override("margin_right", _ui_px(10, compact))
	root.add_theme_constant_override("margin_top", _ui_px(10, compact))
	root.add_theme_constant_override("margin_bottom", _ui_px(10, compact))
	parent.add_child(root)

	var shell := Control.new()
	shell.name = "WorkstationShell"
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shell)

	# Left slim navigation rail (dictionary key "icons").
	var rail := PanelContainer.new()
	rail.name = "NavRail"
	rail.custom_minimum_size = Vector2(_ui_px(64, compact), 0)
	rail.anchor_right = 0.0
	rail.anchor_bottom = 1.0
	rail.offset_left = 0.0
	rail.offset_top = 0.0
	rail.offset_right = _ui_px(64, compact)
	rail.offset_bottom = 0.0
	var rail_style := _glass_style(card, line, 20)
	rail_style.content_margin_left = 4.0
	rail_style.content_margin_right = 4.0
	rail_style.content_margin_top = 8.0
	rail_style.content_margin_bottom = 8.0
	rail.add_theme_stylebox_override("panel", rail_style)
	shell.add_child(rail)

	var rail_col := VBoxContainer.new()
	rail_col.add_theme_constant_override("separation", _ui_px(10, compact))
	rail_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail.add_child(rail_col)

	var menu_item := _make_rail_item("≡", accent, dim, false, compact)
	(menu_item["button"] as Button).tooltip_text = "Navigation / Home"
	(menu_item["button"] as Button).pressed.connect(_ui_navigate.bind("HOME"))
	rail_col.add_child(menu_item["item"])
	var rail_gap := Control.new()
	rail_gap.custom_minimum_size = Vector2(0, _ui_px(10, compact))
	rail_col.add_child(rail_gap)

	var rail_defs := [
		{"label": "⌂", "tip": "Home", "page": "HOME"},
		{"label": "▦", "tip": "Apps / Camera", "page": "CAMERA"},
		{"label": "▣", "tip": "Files / NOTES.TXT", "page": "RECEIPTS"},
		{"label": "⚙", "tip": "Settings / Logs", "page": "LOGS"},
		{"label": "✉", "tip": "Inbox / Mail", "page": "MAIL"}
	]
	for rdef in rail_defs:
		var is_active := str(rdef["page"]) == current_page
		var ri := _make_rail_item(str(rdef["label"]), accent, dim, is_active, compact)
		(ri["button"] as Button).tooltip_text = str(rdef["tip"])
		rail_col.add_child(ri["item"])
		(ri["button"] as Button).pressed.connect(_ui_navigate.bind(str(rdef["page"])))
		nav_rows.append({"page": str(rdef["page"]), "button": ri["button"], "indicator": ri["indicator"]})

	var rail_grow := Control.new()
	rail_grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail_col.add_child(rail_grow)

	var user_item := _make_rail_item("◉", accent, dim, false, compact)
	(user_item["button"] as Button).tooltip_text = "User profile"
	(user_item["button"] as Button).pressed.connect(_ui_navigate.bind("HOME"))
	rail_col.add_child(user_item["item"])
	var power_item := _make_rail_item("⏻", Color(0.95, 0.52, 0.48), Color(0.78, 0.44, 0.42), false, compact)
	(power_item["button"] as Button).tooltip_text = "Power / Stand up"
	rail_col.add_child(power_item["item"])
	(power_item["button"] as Button).pressed.connect(_ui_power)

	# Right column: header bar + dual-pane workspace.
	var right_col := Control.new()
	right_col.name = "WorkstationRightColumn"
	right_col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	right_col.offset_left = _ui_px(64, compact) + _ui_px(10, compact)
	shell.add_child(right_col)

	# Top header bar (dictionary key "taskbar").
	var header := PanelContainer.new()
	header.name = "HeaderBar"
	header.custom_minimum_size = Vector2(0, _ui_px(48, compact))
	header.anchor_right = 1.0
	header.anchor_bottom = 0.0
	header.offset_left = 0.0
	header.offset_top = 0.0
	header.offset_right = 0.0
	header.offset_bottom = _ui_px(48, compact)
	header.add_theme_stylebox_override("panel", _glass_style(card, line, 16))
	right_col.add_child(header)

	var header_row := HBoxContainer.new()
	header.add_child(header_row)
	var header_title := Label.new()
	header_title.text = "UNION10  //  M-13 LOCAL WORKSTATION"
	header_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header_title.add_theme_font_size_override("font_size", _ui_font(26, compact))
	header_title.add_theme_color_override("font_color", Color(0.86, 0.92, 0.96))
	_mark_metric(header_title, "title")
	header_row.add_child(header_title)
	var header_clock := Label.new()
	header_clock.text = "03:07 AM"
	header_clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header_clock.add_theme_font_size_override("font_size", _ui_font(16, compact))
	header_clock.add_theme_color_override("font_color", Color(0.46, 0.56, 0.62))
	_mark_metric(header_clock, "small")
	header_row.add_child(header_clock)

	# Dual-pane workspace (dictionary key "window").
	var panes := Control.new()
	panes.name = "Workspace"
	panes.anchor_right = 1.0
	panes.anchor_bottom = 1.0
	panes.offset_left = 0.0
	panes.offset_top = _ui_px(48, compact) + _ui_px(10, compact)
	panes.offset_right = 0.0
	panes.offset_bottom = 0.0
	right_col.add_child(panes)

	# Left card: File Explorer.
	var explorer_card := PanelContainer.new()
	explorer_card.anchor_right = 0.38
	explorer_card.anchor_bottom = 1.0
	explorer_card.offset_right = -_ui_px(6, compact)
	explorer_card.add_theme_stylebox_override("panel", _glass_style(card, line, 16))
	panes.add_child(explorer_card)

	var explorer_col := VBoxContainer.new()
	explorer_col.add_theme_constant_override("separation", _ui_px(6, compact))
	explorer_card.add_child(explorer_col)

	var explorer_header := Label.new()
	explorer_header.text = "Union10 File Explorer"
	explorer_header.add_theme_font_size_override("font_size", _ui_font(20, compact))
	explorer_header.add_theme_color_override("font_color", Color(0.72, 0.82, 0.88))
	_mark_metric(explorer_header, "section")
	explorer_col.add_child(explorer_header)
	var explorer_rule := ColorRect.new()
	explorer_rule.color = line
	explorer_rule.custom_minimum_size = Vector2(0, 1)
	explorer_col.add_child(explorer_rule)

	var explorer_defs := [
		{"label": "My Computer", "page": "HOME"},
		{"label": "NOTES.TXT", "page": "RECEIPTS"},
		{"label": "Mail", "page": "MAIL"},
		{"label": "Boot Logs", "page": "LOGS"},
		{"label": "Camera Cache", "page": "CAMERA"},
		{"label": "Voice Memos", "page": "VOICE"},
		{"label": "Recycle Bin", "page": "DECRYPT"}
	]
	var explorer_rows: Array[Control] = []
	for edef in explorer_defs:
		var is_active := str(edef["page"]) == current_page
		var er := _make_explorer_row(str(edef["label"]), accent, dim, is_active, compact)
		explorer_col.add_child(er["row"])
		explorer_rows.append(er["row"] as Control)
		(er["button"] as Button).pressed.connect(_ui_navigate.bind(str(edef["page"])))
		nav_rows.append({"page": str(edef["page"]), "button": er["button"], "indicator": er["indicator"]})

	# Right card: active viewer / editor.
	var viewer_card := PanelContainer.new()
	viewer_card.anchor_left = 0.38
	viewer_card.anchor_right = 1.0
	viewer_card.anchor_bottom = 1.0
	viewer_card.offset_left = _ui_px(6, compact)
	viewer_card.add_theme_stylebox_override("panel", _glass_style(card, line, 16))
	panes.add_child(viewer_card)

	var viewer_col := VBoxContainer.new()
	viewer_col.add_theme_constant_override("separation", _ui_px(6, compact))
	viewer_card.add_child(viewer_col)

	var viewer_header := HBoxContainer.new()
	viewer_header.add_theme_constant_override("separation", _ui_px(6, compact))
	viewer_col.add_child(viewer_header)
	var window_title := Label.new()
	window_title.text = "NOTES.TXT"
	window_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	window_title.add_theme_font_size_override("font_size", _ui_font(22, compact))
	window_title.add_theme_color_override("font_color", Color(0.90, 0.95, 0.98))
	_mark_metric(window_title, "section")
	viewer_header.add_child(window_title)
	var caret := Label.new()
	caret.text = "|"
	caret.add_theme_font_size_override("font_size", _ui_font(22, compact))
	caret.add_theme_color_override("font_color", accent)
	_mark_metric(caret, "section")
	viewer_header.add_child(caret)

	var accent_underline := ColorRect.new()
	accent_underline.color = accent
	accent_underline.custom_minimum_size = Vector2(0, 2)
	viewer_col.add_child(accent_underline)

	var content := RichTextLabel.new()
	content.name = "ViewerContent"
	content.bbcode_enabled = true
	content.scroll_active = true
	content.selection_enabled = true
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_color_override("default_color", Color(0.82, 0.88, 0.92))
	content.add_theme_font_size_override("normal_font_size", _ui_font(19, compact))
	content.add_theme_font_size_override("bold_font_size", _ui_font(20, compact))
	_mark_metric(content, "rich_body")
	viewer_col.add_child(content)

	var entry_row := HBoxContainer.new()
	entry_row.add_theme_constant_override("separation", _ui_px(8, compact))
	viewer_col.add_child(entry_row)
	var entry := LineEdit.new()
	entry.placeholder_text = "Enter the dead-drop phrase..."
	entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entry.custom_minimum_size = Vector2(0, _ui_px(38, compact))
	entry.add_theme_font_size_override("font_size", _ui_font(18, compact))
	_mark_metric(entry, "body")
	entry.text_submitted.connect(_submit_phrase)
	entry_row.add_child(entry)
	var submit := Button.new()
	submit.text = "DECRYPT"
	submit.custom_minimum_size = Vector2(_ui_px(120, compact), _ui_px(38, compact))
	submit.add_theme_font_size_override("font_size", _ui_font(18, compact))
	_mark_metric(submit, "body")
	submit.pressed.connect(_submit_from_entry.bind(entry))
	entry_row.add_child(submit)

	var ending_buttons := HBoxContainer.new()
	ending_buttons.add_theme_constant_override("separation", _ui_px(8, compact))
	viewer_col.add_child(ending_buttons)
	for ending_name in ["EXPOSE", "ERASE", "SURVIVE THE KNOCK"]:
		var ending_button := Button.new()
		ending_button.text = ending_name
		ending_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ending_button.custom_minimum_size = Vector2(0, _ui_px(40, compact))
		ending_button.add_theme_font_size_override("font_size", _ui_font(18, compact))
		_mark_metric(ending_button, "body")
		ending_button.pressed.connect(_choose_ending.bind(ending_name))
		ending_buttons.add_child(ending_button)
	ending_buttons.visible = false

	var status := Label.new()
	status.text = "Ready"
	status.add_theme_font_size_override("font_size", _ui_font(16, compact))
	status.add_theme_color_override("font_color", Color(0.55, 0.64, 0.70))
	_mark_metric(status, "small")
	viewer_col.add_child(status)

	# Hidden compatibility nodes for the legacy start-menu / taskbar handlers.
	var start_menu := PanelContainer.new()
	start_menu.name = "LegacyStartMenu"
	start_menu.visible = false
	parent.add_child(start_menu)
	var task_app_button := Button.new()
	task_app_button.name = "LegacyTaskButton"
	task_app_button.visible = false
	start_menu.add_child(task_app_button)

	_start_caret_blink(caret)

	return {
		"desktop": desktop,
		"wallpaper_caption": header_title,
		"icons": rail,
		"content": content,
		"entry": entry,
		"entry_row": entry_row,
		"ending_buttons": ending_buttons,
		"status": status,
		"window": panes,
		"window_title": window_title,
		"taskbar": header,
		"task_app_button": task_app_button,
		"start_menu": start_menu,
		"nav_rows": nav_rows,
		"rail": rail,
		"right_col": right_col,
		"header": header,
		"panes": panes,
		"explorer_rows": explorer_rows,
		"click_player": click_player
	}


func _make_rail_item(text_label: String, accent: Color, dim: Color, is_active: bool, compact: bool = false) -> Dictionary:
	var item := HBoxContainer.new()
	item.add_theme_constant_override("separation", _ui_px(4, compact))
	item.custom_minimum_size = Vector2(0, _ui_px(40, compact))
	var indicator := ColorRect.new()
	indicator.color = accent
	indicator.custom_minimum_size = Vector2(maxi(2, _ui_px(3, compact)), _ui_px(24, compact))
	indicator.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	indicator.visible = is_active
	item.add_child(indicator)
	var button := Button.new()
	button.flat = true
	button.text = ""
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(0, _ui_px(38, compact))
	button.add_theme_color_override("font_color", accent if is_active else dim)
	button.add_theme_color_override("font_hover_color", accent)
	button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	var icon := M13NavIcon.new()
	icon.kind = text_label
	icon.tint = accent if is_active else dim
	icon.set_anchors_preset(Control.PRESET_CENTER)
	icon.position = Vector2(-14.0, -14.0)
	button.add_child(icon)
	item.add_child(button)
	return {"item": item, "button": button, "indicator": indicator, "icon": icon}


func _make_explorer_row(label_text: String, accent: Color, dim: Color, is_active: bool, compact: bool = false) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", _ui_px(8, compact))
	row.custom_minimum_size = Vector2(0, _ui_px(42, compact))
	var indicator := ColorRect.new()
	indicator.color = accent
	indicator.custom_minimum_size = Vector2(maxi(2, _ui_px(3, compact)), _ui_px(26, compact))
	indicator.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	indicator.visible = is_active
	row.add_child(indicator)
	var button := Button.new()
	button.flat = true
	button.text = "•  " + label_text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(0, _ui_px(38, compact))
	button.add_theme_font_size_override("font_size", _ui_font(20, compact))
	_mark_metric(button, "body")
	button.add_theme_color_override("font_color", accent if is_active else dim)
	button.add_theme_color_override("font_hover_color", accent)
	button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	var hover_style := StyleBoxFlat.new()
	hover_style.bg_color = Color(0.13, 0.18, 0.22, 0.55)
	hover_style.set_corner_radius_all(8)
	button.add_theme_stylebox_override("hover", hover_style)
	button.add_theme_stylebox_override("pressed", hover_style)
	row.add_child(button)
	return {"row": row, "button": button, "indicator": indicator}


func _glass_style(bg: Color, border: Color, radius: int, border_w: int = 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14.0
	s.content_margin_right = 14.0
	s.content_margin_top = 12.0
	s.content_margin_bottom = 12.0
	return s


func _build_geo_overlay(accent: Color) -> Control:
	var holder := Control.new()
	holder.name = "GeoOverlay"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var faint := Color(accent.r, accent.g, accent.b, 0.05)
	for i in range(8):
		var seg := Line2D.new()
		seg.width = 1.0
		seg.default_color = faint
		var x := 90.0 + float(i) * 170.0
		seg.add_point(Vector2(x, 0.0))
		seg.add_point(Vector2(x - 150.0, 960.0))
		holder.add_child(seg)
	return holder


func _desktop_icon_gui_input(event: InputEvent, button: Button, page_name: String, label_text: String) -> void:
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_RIGHT and mouse.pressed:
			var menu := PopupMenu.new()
			menu.add_item("Open", 1)
			menu.add_item("Properties", 2)
			menu.id_pressed.connect(func(id: int) -> void:
				if id == 1:
					_select_page(page_name)
				elif id == 2:
					_set_status("%s  |  Union10 shortcut  |  M-13 local disk" % label_text)
			)
			button.add_child(menu)
			menu.position = Vector2i(int(mouse.position.x), int(mouse.position.y))
			menu.popup()
			get_viewport().set_input_as_handled()
		elif mouse.button_index == MOUSE_BUTTON_LEFT and mouse.double_click:
			_select_page(page_name)

func _filter_desktop_shortcuts(query: String, icons: Control) -> void:
	var needle := query.strip_edges().to_lower()
	for child in icons.get_children():
		if child is Button:
			var label := str((child as Button).get_meta("union10_label", "")).to_lower()
			(child as Button).visible = needle.is_empty() or label.contains(needle)


func _ui_navigate(page_name: String) -> void:
	_play_click()
	_select_page(page_name)
	_update_active_highlight()


func _ui_power() -> void:
	_play_click()
	exit_pc()


func _update_active_highlight() -> void:
	var accent := Color(0.322, 0.839, 0.910)
	var dim := Color(0.62, 0.70, 0.76)
	for ui in [_screen_ui, _seated_ui]:
		if not ui.has("nav_rows"):
			continue
		for row in ui["nav_rows"]:
			var row_page := str(row.get("page", ""))
			var indicator := row.get("indicator") as ColorRect
			if indicator != null:
				indicator.visible = row_page == current_page
			var button := row.get("button") as Button
			if button != null:
				button.add_theme_color_override("font_color", accent if row_page == current_page else dim)
			var icon := row.get("icon") as M13NavIcon
			if icon != null:
				icon.set_tint(accent if row_page == current_page else dim)


func _play_click() -> void:
	if _screen_ui.has("click_player"):
		var p := _screen_ui["click_player"] as AudioStreamPlayer
		if p != null and p.stream != null:
			p.play()


func _make_click_stream() -> AudioStreamWAV:
	var sample_rate := 22050
	var count := int(sample_rate * 0.045)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(sample_rate)
		var env := exp(-t * 95.0)
		var sample := sin(TAU * 1500.0 * t) * env * 0.4
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	return wav


func _start_caret_blink(node: Control) -> void:
	if node == null or not node.is_inside_tree():
		return
	var tw := node.create_tween()
	tw.set_loops()
	tw.tween_property(node, "modulate:a", 0.15, 0.55)
	tw.tween_property(node, "modulate:a", 1.0, 0.55)


func _set_seated_props_hidden(hidden: bool) -> void:
	if apartment == null:
		return
	var obstruction_names := [
		"ChairBack",
		"Office_Chair_Curved_Backrest",
		"Office_Chair_Backrest_Frame"
	]
	if hidden:
		for node_name in obstruction_names:
			var obstruction := apartment.find_child(node_name, true, false) as Node3D
			if obstruction != null:
				if not _seated_visibility_states.has(obstruction):
					_seated_visibility_states[obstruction] = obstruction.visible
				obstruction.visible = false
	else:
		for obstruction in _seated_visibility_states.keys():
			if is_instance_valid(obstruction) and obstruction is Node3D:
				(obstruction as Node3D).visible = bool(_seated_visibility_states[obstruction])
		_seated_visibility_states.clear()
