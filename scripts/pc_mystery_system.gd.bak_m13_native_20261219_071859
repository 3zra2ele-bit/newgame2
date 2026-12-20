extends Node
class_name PCMysterySystem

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
var _focus_layer: CanvasLayer
var _ending_layer: CanvasLayer
var _screen_viewport: SubViewport
var _focus_texture_rect: TextureRect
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

const PAGE_NAMES := ["HOME", "RECEIPTS", "MAIL", "LOGS", "CAMERA", "VOICE", "DECRYPT"]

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
	var fallback_camera_position := monitor_center + front_dir * 0.66 + Vector3.UP * -0.025
	_seat_position = Vector3(fallback_camera_position.x, 0.03, fallback_camera_position.z)
	_seated_camera_local_y = fallback_camera_position.y - 0.03
	_screen_position = monitor_center + Vector3(0.0, -0.04, 0.0)

	_screen_viewport = terminal_scene.get_node_or_null("ScreenViewport") as SubViewport
	if _screen_viewport == null:
		push_error("PC terminal scene is missing ScreenViewport.")
		return
	var viewport_ui := _screen_viewport.get_node_or_null("TerminalUI") as Control
	if viewport_ui == null:
		push_error("PC terminal scene is missing TerminalUI.")
		return

	_screen_ui = _build_modern_terminal_ui(viewport_ui)
	_focus_ui = {}
	_build_focus_layer(_screen_viewport)
	_refresh_all()
	_apply_viewport_to_monitor(_screen_viewport)

	retro_login = terminal_scene.get_node_or_null("RetroOSLogin") as RetroOSLogin
	if retro_login != null:
		retro_login.configure(viewport_ui, _screen_ui, "1998", false)
	computer_controller = terminal_scene.get_node_or_null("CRTComputerController") as CRTComputerController
	if computer_controller != null:
		computer_controller.configure(player, self, _screen_viewport, screen_mesh, _focus_texture_rect, monitor_center, front_dir, right_dir)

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
	material.set_shader_parameter("screen_brightness", 0.98)
	material.set_shader_parameter("screen_tint", Vector3(0.90, 0.95, 1.0))
	material.set_shader_parameter("emission_tint", Vector3(0.32, 0.84, 0.91))
	material.set_shader_parameter("crt_flicker", 1.0)
	material.set_shader_parameter("scanline_strength", 0.0)
	material.set_shader_parameter("vignette_strength", 0.12)
	material.set_shader_parameter("static_strength", 0.0)
	material.set_shader_parameter("crt_time", 0.0)
	material.set_shader_parameter("barrel_curvature", 0.045)
	material.set_shader_parameter("glare_strength", 0.10)
	material.set_shader_parameter("bottom_reflection", 0.05)
	material.set_shader_parameter("bezel_darkness", 1.0)
	mesh_instance.material_override = material

func _build_focus_layer(viewport: SubViewport) -> void:
	_focus_layer = CanvasLayer.new()
	_focus_layer.name = "TerminalFocusLayer"
	_focus_layer.layer = 30
	_focus_layer.visible = false
	_focus_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_focus_layer)

	var shade := ColorRect.new()
	shade.name = "FocusShade"
	shade.color = Color(0.005, 0.008, 0.009, 0.96)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_focus_layer.add_child(shade)

	_focus_texture_rect = TextureRect.new()
	_focus_texture_rect.name = "LiveCRTZoom"
	_focus_texture_rect.texture = viewport.get_texture()
	_focus_texture_rect.set_anchors_preset(Control.PRESET_CENTER)
	_focus_texture_rect.position = Vector2(-360.0, -270.0)
	_focus_texture_rect.size = Vector2(720.0, 540.0)
	_focus_texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_focus_texture_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_focus_texture_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_focus_texture_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_focus_layer.add_child(_focus_texture_rect)

	var hint := Label.new()
	hint.name = "FocusHint"
	hint.text = "F  RETURN TO CRT     |     ESC  STAND UP"
	hint.set_anchors_preset(Control.PRESET_CENTER)
	hint.position = Vector2(-220.0, 278.0)
	hint.add_theme_color_override("font_color", Color(0.62, 0.69, 0.65, 0.85))
	hint.add_theme_font_size_override("font_size", 12)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_focus_layer.add_child(hint)

func _build_terminal_ui(parent: Control, focus: bool) -> Dictionary:
	# A period-correct Windows 98-inspired desktop rendered directly on the CRT.
	var desktop := ColorRect.new()
	desktop.name = "Win98DesktopWallpaper"
	desktop.color = Color(0.0706, 0.2353, 0.2588, 1.0)
	desktop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desktop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(desktop)

	var wallpaper_caption := Label.new()
	wallpaper_caption.text = "M-13   //   LOCAL WORKSTATION"
	wallpaper_caption.position = Vector2(12, 4)
	wallpaper_caption.add_theme_color_override("font_color", Color(0.58, 0.79, 0.76, 0.52))
	wallpaper_caption.add_theme_font_size_override("font_size", 9 if not focus else 13)
	wallpaper_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(wallpaper_caption)

	# Desktop shortcuts remain visible when the Explorer window is closed.
	var icons := VBoxContainer.new()
	icons.name = "DesktopShortcuts"
	icons.position = Vector2(7, 18 if not focus else 28)
	icons.custom_minimum_size = Vector2(82 if not focus else 116, 0)
	icons.add_theme_constant_override("separation", 3 if not focus else 7)
	parent.add_child(icons)

	var shortcuts := [
		{"symbol": "[PC]", "label": "My Computer", "page": "HOME"},
		{"symbol": "[TXT]", "label": "Notes.txt", "page": "RECEIPTS"},
		{"symbol": "[LOG]", "label": "System_Log.txt", "page": "LOGS"},
		{"symbol": "[LOCK]", "label": "Private_Folder", "page": "CAMERA"},
		{"symbol": "[MAIL]", "label": "Mail", "page": "MAIL"},
		{"symbol": "[BIN]", "label": "Recycle Bin", "page": "DECRYPT"}
	]
	for shortcut in shortcuts:
		var icon_button := Button.new()
		icon_button.flat = true
		icon_button.custom_minimum_size = Vector2(82 if not focus else 112, 49 if not focus else 64)
		icon_button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		icon_button.add_theme_stylebox_override("hover", _make_win98_style(Color(0.10, 0.42, 0.47, 0.65), Color(0.48, 0.70, 0.74)))
		icon_button.add_theme_stylebox_override("pressed", _make_win98_style(Color(0.05, 0.28, 0.33, 0.82), Color(0.78, 0.88, 0.86)))
		var icon_stack := VBoxContainer.new()
		icon_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_stack.add_theme_constant_override("separation", 1)
		var icon_texture := TextureRect.new()
		icon_texture.texture = _make_win98_icon(str(shortcut["symbol"]))
		icon_texture.custom_minimum_size = Vector2(22 if not focus else 28, 22 if not focus else 28)
		icon_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon_texture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		icon_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_stack.add_child(icon_texture)
		var icon_label := Label.new()
		icon_label.text = str(shortcut["label"])
		icon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon_label.add_theme_font_size_override("font_size", 8 if not focus else 12)
		icon_label.add_theme_color_override("font_color", Color(0.97, 0.98, 0.94))
		icon_label.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.72))
		icon_stack.add_child(icon_label)
		icon_button.add_child(icon_stack)
		icon_button.pressed.connect(_select_page.bind(str(shortcut["page"])))
		icons.add_child(icon_button)

	# Explorer window: classic blue title bar, menu strip, address bar and client pane.
	var window := PanelContainer.new()
	window.name = "M13SystemWarningWindow"
	window.anchor_left = 0.19
	window.anchor_top = 0.075
	window.anchor_right = 0.985
	window.anchor_bottom = 0.925
	window.add_theme_stylebox_override("panel", _make_win98_style(Color(0.76, 0.77, 0.75), Color(0.20, 0.20, 0.20)))
	window.visible = true
	parent.add_child(window)

	var window_column := VBoxContainer.new()
	window_column.add_theme_constant_override("separation", 0)
	window.add_child(window_column)

	var title_bar := PanelContainer.new()
	title_bar.custom_minimum_size = Vector2(0, 25 if not focus else 35)
	title_bar.add_theme_stylebox_override("panel", _make_win98_style(Color(0.02, 0.10, 0.36), Color(0.02, 0.10, 0.36)))
	window_column.add_child(title_bar)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 4)
	title_bar.add_child(title_row)

	var window_title := Label.new()
	window_title.text = "System Warning - M-13"
	window_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	window_title.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	window_title.add_theme_font_size_override("font_size", 12 if not focus else 17)
	title_row.add_child(window_title)

	var minimize_button := Button.new()
	minimize_button.text = "_"
	minimize_button.custom_minimum_size = Vector2(22 if not focus else 30, 19 if not focus else 26)
	minimize_button.add_theme_font_size_override("font_size", 11 if not focus else 15)
	_style_win98_button(minimize_button)
	minimize_button.pressed.connect(_hide_terminal_window.bind(window))
	title_row.add_child(minimize_button)

	var close_button := Button.new()
	close_button.text = "X"
	close_button.custom_minimum_size = Vector2(22 if not focus else 30, 19 if not focus else 26)
	close_button.add_theme_font_size_override("font_size", 10 if not focus else 14)
	_style_win98_button(close_button)
	close_button.pressed.connect(_hide_terminal_window.bind(window))
	title_row.add_child(close_button)

	var menu_bar := PanelContainer.new()
	menu_bar.add_theme_stylebox_override("panel", _make_win98_style(Color(0.76, 0.77, 0.75), Color(0.88, 0.89, 0.87)))
	window_column.add_child(menu_bar)
	var menu_row := HBoxContainer.new()
	menu_row.add_theme_constant_override("separation", 15 if not focus else 22)
	menu_bar.add_child(menu_row)
	for menu_name in ["File", "Edit", "View", "Favorites", "Tools", "Help"]:
		var menu_label := Label.new()
		menu_label.text = menu_name
		menu_label.add_theme_color_override("font_color", Color(0.08, 0.08, 0.08))
		menu_label.add_theme_font_size_override("font_size", 10 if not focus else 14)
		menu_row.add_child(menu_label)

	var address_bar := PanelContainer.new()
	address_bar.add_theme_stylebox_override("panel", _make_win98_style(Color(0.80, 0.81, 0.79), Color(0.88, 0.89, 0.87)))
	window_column.add_child(address_bar)
	var address_row := HBoxContainer.new()
	address_row.add_theme_constant_override("separation", 6)
	address_bar.add_child(address_row)
	var address_label := Label.new()
	address_label.text = "Address:"
	address_label.add_theme_color_override("font_color", Color(0.10, 0.10, 0.10))
	address_label.add_theme_font_size_override("font_size", 9 if not focus else 13)
	address_row.add_child(address_label)
	var address_value := Label.new()
	address_value.text = "C:\\M13\\LOCAL"
	address_value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	address_value.add_theme_color_override("font_color", Color(0.08, 0.08, 0.08))
	address_value.add_theme_font_size_override("font_size", 9 if not focus else 13)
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
		tab.add_theme_font_size_override("font_size", 8 if not focus else 12)
		_style_win98_button(tab)
		tab.pressed.connect(_select_page.bind(page_name))
		tabs.add_child(tab)
	tabs.visible = false

	var client_frame := PanelContainer.new()
	client_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	client_frame.add_theme_stylebox_override("panel", _make_win98_style(Color(0.93, 0.93, 0.91), Color(0.45, 0.45, 0.45)))
	window_column.add_child(client_frame)

	var content := RichTextLabel.new()
	content.name = "ExplorerContent"
	content.bbcode_enabled = true
	content.scroll_active = true
	content.scroll_following = true
	content.selection_enabled = true
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.custom_minimum_size = Vector2(0, 154 if not focus else 260)
	content.add_theme_color_override("default_color", Color(0.10, 0.10, 0.10))
	content.add_theme_color_override("font_selected_color", Color(1.0, 1.0, 1.0))
	content.add_theme_font_size_override("normal_font_size", 12 if not focus else 18)
	content.add_theme_font_size_override("bold_font_size", 13 if not focus else 20)
	content.add_theme_stylebox_override("normal", _make_win98_style(Color(0.94, 0.94, 0.92), Color(0.94, 0.94, 0.92)))
	client_frame.add_child(content)

	var entry_row := HBoxContainer.new()
	entry_row.add_theme_constant_override("separation", 5)
	window_column.add_child(entry_row)
	var entry := LineEdit.new()
	entry.placeholder_text = "Enter the dead-drop phrase..."
	entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entry.custom_minimum_size = Vector2(0, 26 if not focus else 36)
	entry.add_theme_font_size_override("font_size", 11 if not focus else 16)
	entry.add_theme_color_override("font_color", Color(0.08, 0.08, 0.08))
	entry.text_submitted.connect(_submit_phrase)
	entry_row.add_child(entry)
	var submit := Button.new()
	submit.text = "DECRYPT"
	submit.custom_minimum_size = Vector2(76 if not focus else 112, 26 if not focus else 36)
	submit.add_theme_font_size_override("font_size", 10 if not focus else 14)
	_style_win98_button(submit)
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
		ending_button.add_theme_font_size_override("font_size", 9 if not focus else 13)
		_style_win98_button(ending_button)
		ending_button.pressed.connect(_choose_ending.bind(ending_name))
		ending_buttons.add_child(ending_button)
	ending_buttons.visible = false

	var status_bar := PanelContainer.new()
	status_bar.add_theme_stylebox_override("panel", _make_win98_style(Color(0.76, 0.77, 0.75), Color(0.88, 0.89, 0.87)))
	window_column.add_child(status_bar)
	var status := Label.new()
	status.text = "Ready"
	status.add_theme_color_override("font_color", Color(0.12, 0.12, 0.12))
	status.add_theme_font_size_override("font_size", 9 if not focus else 13)
	status_bar.add_child(status)

	# Windows-style taskbar and Start menu.
	var taskbar := PanelContainer.new()
	taskbar.name = "Win98Taskbar"
	taskbar.anchor_left = 0.0
	taskbar.anchor_right = 1.0
	taskbar.anchor_top = 1.0
	taskbar.anchor_bottom = 1.0
	taskbar.offset_top = -29 if not focus else -40
	taskbar.offset_bottom = 0
	taskbar.add_theme_stylebox_override("panel", _make_win98_style(Color(0.76, 0.77, 0.75), Color(0.96, 0.96, 0.94)))
	parent.add_child(taskbar)

	var task_row := HBoxContainer.new()
	task_row.add_theme_constant_override("separation", 5)
	taskbar.add_child(task_row)

	var start_button := Button.new()
	start_button.text = "Start"
	start_button.custom_minimum_size = Vector2(58 if not focus else 82, 22 if not focus else 30)
	start_button.add_theme_font_size_override("font_size", 10 if not focus else 14)
	_style_win98_button(start_button)
	task_row.add_child(start_button)

	var task_app_button := Button.new()
	task_app_button.text = "M-13 File Explorer"
	task_app_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	task_app_button.custom_minimum_size = Vector2(0, 22 if not focus else 30)
	task_app_button.add_theme_font_size_override("font_size", 9 if not focus else 13)
	_style_win98_button(task_app_button)
	task_app_button.visible = false
	task_app_button.pressed.connect(_restore_terminal_window.bind(window))
	task_row.add_child(task_app_button)

	var clock := Label.new()
	clock.name = "SystemClock"
	clock.text = "03:07 AM"
	clock.custom_minimum_size = Vector2(65 if not focus else 88, 0)
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	clock.add_theme_color_override("font_color", Color(0.10, 0.10, 0.10))
	clock.add_theme_font_size_override("font_size", 9 if not focus else 12)
	task_row.add_child(clock)

	var start_menu := PanelContainer.new()
	start_menu.name = "Win98StartMenu"
	start_menu.anchor_left = 0.0
	start_menu.anchor_right = 0.0
	start_menu.anchor_top = 1.0
	start_menu.anchor_bottom = 1.0
	start_menu.offset_left = 6
	start_menu.offset_right = 186 if not focus else 250
	start_menu.offset_top = -224 if not focus else -300
	start_menu.offset_bottom = -31 if not focus else -42
	start_menu.visible = false
	start_menu.add_theme_stylebox_override("panel", _make_win98_style(Color(0.76, 0.77, 0.75), Color(0.96, 0.96, 0.94)))
	parent.add_child(start_menu)

	var start_column := VBoxContainer.new()
	start_column.add_theme_constant_override("separation", 2)
	start_menu.add_child(start_column)
	var start_banner := Label.new()
	start_banner.text = "M-13  |  LOCAL SYSTEM"
	start_banner.add_theme_color_override("font_color", Color(0.02, 0.10, 0.36))
	start_banner.add_theme_font_size_override("font_size", 10 if not focus else 14)
	start_column.add_child(start_banner)
	for item in [
		{"label": "My Computer", "page": "HOME"},
		{"label": "Inbox", "page": "MAIL"},
		{"label": "Receipts", "page": "RECEIPTS"},
		{"label": "Boot Logs", "page": "LOGS"},
		{"label": "Camera Cache", "page": "CAMERA"},
		{"label": "Voice Memos", "page": "VOICE"},
		{"label": "M-13 Decrypt", "page": "DECRYPT"}
	]:
		var start_item := Button.new()
		start_item.text = str(item["label"])
		start_item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		start_item.custom_minimum_size = Vector2(0, 20 if not focus else 27)
		start_item.add_theme_font_size_override("font_size", 9 if not focus else 13)
		_style_win98_button(start_item)
		start_item.pressed.connect(_start_menu_open_page.bind(start_menu, str(item["page"])))
		start_column.add_child(start_item)

	var shutdown := Button.new()
	shutdown.text = "Shut Down..."
	shutdown.alignment = HORIZONTAL_ALIGNMENT_LEFT
	shutdown.custom_minimum_size = Vector2(0, 22 if not focus else 30)
	shutdown.add_theme_font_size_override("font_size", 9 if not focus else 13)
	_style_win98_button(shutdown)
	shutdown.pressed.connect(_start_menu_shutdown.bind(start_menu))
	start_column.add_child(shutdown)

	start_button.pressed.connect(_toggle_start_menu.bind(start_menu))

	return {
		"desktop": desktop,
		"wallpaper_caption": wallpaper_caption,
		"icons": icons,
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


func _make_win98_icon(kind: String) -> Texture2D:
	# 16x16 pixel art. The viewport and the material both use nearest filtering.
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
		_:
			_fill_icon_rect(image, 3, 3, 12, 12, green)
			_fill_icon_rect(image, 4, 4, 11, 11, cyan)
	return ImageTexture.create_from_image(image)


func _make_win98_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.content_margin_left = 5.0
	style.content_margin_top = 2.0
	style.content_margin_right = 5.0
	style.content_margin_bottom = 2.0
	return style


func _style_win98_button(button: Button) -> void:
	button.add_theme_stylebox_override("normal", _make_win98_style(Color(0.76, 0.77, 0.75), Color(0.98, 0.98, 0.96)))
	button.add_theme_stylebox_override("hover", _make_win98_style(Color(0.83, 0.84, 0.82), Color(0.98, 0.98, 0.96)))
	button.add_theme_stylebox_override("pressed", _make_win98_style(Color(0.62, 0.63, 0.61), Color(0.40, 0.40, 0.40)))
	button.add_theme_color_override("font_color", Color(0.08, 0.08, 0.08))
	button.add_theme_color_override("font_hover_color", Color(0.02, 0.02, 0.02))
	button.add_theme_color_override("font_pressed_color", Color(0.02, 0.02, 0.02))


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
	for ui in [_screen_ui, _focus_ui]:
		if not ui.is_empty() and ui.has("task_app_button"):
			(ui["task_app_button"] as Control).visible = true


func _restore_terminal_window(window: Control) -> void:
	if window != null:
		window.visible = true
	for ui in [_screen_ui, _focus_ui]:
		if not ui.is_empty() and ui.has("start_menu"):
			(ui["start_menu"] as Control).visible = false

func enter_pc() -> void:
	if active or player == null:
		return
	active = true
	current_page = "HOME"
	_set_seated_props_hidden(true)
	_focus_layer.visible = false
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
	_set_seated_props_hidden(false)
	_focus_layer.visible = false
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
	if not active or _focus_layer == null:
		return
	_focus_layer.visible = not _focus_layer.visible

func is_focus_overlay_visible() -> bool:
	return active and _focus_layer != null and _focus_layer.visible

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
	for ui in [_screen_ui, _focus_ui]:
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
			return "[color=#9b1d18][b]SYSTEM WARNING[/b][/color]       [color=#8b1c18]M-13 / LOCAL DEVICE[/color]\n\nWindows has detected an unexpected device state.\n\n[b]DEVICE SERIAL:[/b] M-13\n[b]NETWORK:[/b] DISCONNECTED\n[b]SESSION:[/b] LOCAL / 03:07 AM\n[b]LAST OWNER:[/b] UNKNOWN\n\n[color=#315b50]The system is operating in restricted offline mode. Some files may have been recovered from a previous user profile.[/color]\n\nOpen NOTES.TXT, Mail and the recovered folders to inspect the previous owner's files.\n\n[color=#777777]Press F to toggle focus view. Press ESC to leave the computer.[/color]"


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
		_:
			return "M-13 File Explorer"


func _refresh_all() -> void:
	for ui in [_screen_ui, _focus_ui]:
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

func _set_status(message: String) -> void:
	for ui in [_screen_ui, _focus_ui]:
		if ui.is_empty():
			continue
		var status := ui["status"] as Label
		status.text = message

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
	_focus_layer.visible = false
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
func _build_modern_terminal_ui(parent: Control) -> Dictionary:
	var accent := Color(0.322, 0.839, 0.910)
	var bg_deep := Color(0.047, 0.071, 0.094)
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
	root.add_theme_constant_override("margin_left", 26)
	root.add_theme_constant_override("margin_right", 26)
	root.add_theme_constant_override("margin_top", 24)
	root.add_theme_constant_override("margin_bottom", 24)
	parent.add_child(root)

	var shell := HBoxContainer.new()
	shell.add_theme_constant_override("separation", 20)
	root.add_child(shell)

	# Left slim navigation rail (dictionary key "icons").
	var rail := PanelContainer.new()
	rail.name = "NavRail"
	rail.custom_minimum_size = Vector2(104, 0)
	rail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail.add_theme_stylebox_override("panel", _glass_style(card, line, 20))
	shell.add_child(rail)

	var rail_col := VBoxContainer.new()
	rail_col.add_theme_constant_override("separation", 10)
	rail_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail.add_child(rail_col)

	var menu_item := _make_rail_item("MENU", accent, dim, false)
	rail_col.add_child(menu_item["item"])
	var rail_gap := Control.new()
	rail_gap.custom_minimum_size = Vector2(0, 10)
	rail_col.add_child(rail_gap)

	var rail_defs := [
		{"label": "Home", "page": "HOME"},
		{"label": "Apps", "page": "CAMERA"},
		{"label": "Files", "page": "RECEIPTS"},
		{"label": "Cfg", "page": "LOGS"},
		{"label": "Inbox", "page": "MAIL"}
	]
	for rdef in rail_defs:
		var is_active := str(rdef["page"]) == current_page
		var ri := _make_rail_item(str(rdef["label"]), accent, dim, is_active)
		rail_col.add_child(ri["item"])
		(ri["button"] as Button).pressed.connect(_ui_navigate.bind(str(rdef["page"])))
		nav_rows.append({"page": str(rdef["page"]), "button": ri["button"], "indicator": ri["indicator"]})

	var rail_grow := Control.new()
	rail_grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail_col.add_child(rail_grow)

	var user_item := _make_rail_item("User", accent, dim, false)
	rail_col.add_child(user_item["item"])
	var power_item := _make_rail_item("Power", Color(0.95, 0.52, 0.48), Color(0.78, 0.44, 0.42), false)
	rail_col.add_child(power_item["item"])
	(power_item["button"] as Button).pressed.connect(_ui_power)

	# Right column: header bar + dual-pane workspace.
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 16)
	shell.add_child(right_col)

	# Top header bar (dictionary key "taskbar").
	var header := PanelContainer.new()
	header.name = "HeaderBar"
	header.custom_minimum_size = Vector2(0, 62)
	header.add_theme_stylebox_override("panel", _glass_style(card, line, 16))
	right_col.add_child(header)

	var header_row := HBoxContainer.new()
	header.add_child(header_row)
	var header_title := Label.new()
	header_title.text = "M-13  //  LOCAL WORKSTATION"
	header_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header_title.add_theme_font_size_override("font_size", 26)
	header_title.add_theme_color_override("font_color", Color(0.86, 0.92, 0.96))
	header_row.add_child(header_title)
	var header_clock := Label.new()
	header_clock.text = "03:07 AM"
	header_clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header_clock.add_theme_font_size_override("font_size", 22)
	header_clock.add_theme_color_override("font_color", Color(0.46, 0.56, 0.62))
	header_row.add_child(header_clock)

	# Dual-pane workspace (dictionary key "window").
	var panes := HBoxContainer.new()
	panes.name = "Workspace"
	panes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panes.add_theme_constant_override("separation", 16)
	right_col.add_child(panes)

	# Left card: File Explorer.
	var explorer_card := PanelContainer.new()
	explorer_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	explorer_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	explorer_card.add_theme_stylebox_override("panel", _glass_style(card, line, 16))
	panes.add_child(explorer_card)

	var explorer_col := VBoxContainer.new()
	explorer_col.add_theme_constant_override("separation", 6)
	explorer_card.add_child(explorer_col)

	var explorer_header := Label.new()
	explorer_header.text = "M-13 File Explorer"
	explorer_header.add_theme_font_size_override("font_size", 20)
	explorer_header.add_theme_color_override("font_color", Color(0.72, 0.82, 0.88))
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
	for edef in explorer_defs:
		var is_active := str(edef["page"]) == current_page
		var er := _make_explorer_row(str(edef["label"]), accent, dim, is_active)
		explorer_col.add_child(er["row"])
		(er["button"] as Button).pressed.connect(_ui_navigate.bind(str(edef["page"])))
		nav_rows.append({"page": str(edef["page"]), "button": er["button"], "indicator": er["indicator"]})

	# Right card: active viewer / editor.
	var viewer_card := PanelContainer.new()
	viewer_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	viewer_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	viewer_card.add_theme_stylebox_override("panel", _glass_style(card, line, 16))
	panes.add_child(viewer_card)

	var viewer_col := VBoxContainer.new()
	viewer_col.add_theme_constant_override("separation", 6)
	viewer_card.add_child(viewer_col)

	var viewer_header := HBoxContainer.new()
	viewer_header.add_theme_constant_override("separation", 6)
	viewer_col.add_child(viewer_header)
	var window_title := Label.new()
	window_title.text = "NOTES.TXT"
	window_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	window_title.add_theme_font_size_override("font_size", 22)
	window_title.add_theme_color_override("font_color", Color(0.90, 0.95, 0.98))
	viewer_header.add_child(window_title)
	var caret := Label.new()
	caret.text = "|"
	caret.add_theme_font_size_override("font_size", 22)
	caret.add_theme_color_override("font_color", accent)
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
	content.add_theme_font_size_override("normal_font_size", 21)
	content.add_theme_font_size_override("bold_font_size", 22)
	viewer_col.add_child(content)

	var entry_row := HBoxContainer.new()
	entry_row.add_theme_constant_override("separation", 8)
	viewer_col.add_child(entry_row)
	var entry := LineEdit.new()
	entry.placeholder_text = "Enter the dead-drop phrase..."
	entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entry.custom_minimum_size = Vector2(0, 38)
	entry.add_theme_font_size_override("font_size", 18)
	entry.text_submitted.connect(_submit_phrase)
	entry_row.add_child(entry)
	var submit := Button.new()
	submit.text = "DECRYPT"
	submit.custom_minimum_size = Vector2(120, 38)
	submit.add_theme_font_size_override("font_size", 16)
	submit.pressed.connect(_submit_from_entry.bind(entry))
	entry_row.add_child(submit)

	var ending_buttons := HBoxContainer.new()
	ending_buttons.add_theme_constant_override("separation", 8)
	viewer_col.add_child(ending_buttons)
	for ending_name in ["EXPOSE", "ERASE", "SURVIVE THE KNOCK"]:
		var ending_button := Button.new()
		ending_button.text = ending_name
		ending_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ending_button.custom_minimum_size = Vector2(0, 40)
		ending_button.add_theme_font_size_override("font_size", 16)
		ending_button.pressed.connect(_choose_ending.bind(ending_name))
		ending_buttons.add_child(ending_button)
	ending_buttons.visible = false

	var status := Label.new()
	status.text = "Ready"
	status.add_theme_font_size_override("font_size", 16)
	status.add_theme_color_override("font_color", Color(0.55, 0.64, 0.70))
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
		"click_player": click_player
	}


func _make_rail_item(text_label: String, accent: Color, dim: Color, is_active: bool) -> Dictionary:
	var item := HBoxContainer.new()
	item.add_theme_constant_override("separation", 4)
	item.custom_minimum_size = Vector2(0, 40)
	var indicator := ColorRect.new()
	indicator.color = accent
	indicator.custom_minimum_size = Vector2(3, 24)
	indicator.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	indicator.visible = is_active
	item.add_child(indicator)
	var button := Button.new()
	button.flat = true
	button.text = text_label
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(0, 38)
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_color_override("font_color", accent if is_active else dim)
	button.add_theme_color_override("font_hover_color", accent)
	button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	item.add_child(button)
	return {"item": item, "button": button, "indicator": indicator}


func _make_explorer_row(label_text: String, accent: Color, dim: Color, is_active: bool) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.custom_minimum_size = Vector2(0, 42)
	var indicator := ColorRect.new()
	indicator.color = accent
	indicator.custom_minimum_size = Vector2(3, 26)
	indicator.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	indicator.visible = is_active
	row.add_child(indicator)
	var button := Button.new()
	button.flat = true
	button.text = "•  " + label_text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(0, 38)
	button.add_theme_font_size_override("font_size", 20)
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


func _ui_navigate(page_name: String) -> void:
	_play_click()
	_select_page(page_name)
	_update_active_highlight()


func _ui_power() -> void:
	_play_click()
	exit_pc()


func _update_active_highlight() -> void:
	if not _screen_ui.has("nav_rows"):
		return
	var accent := Color(0.322, 0.839, 0.910)
	var dim := Color(0.62, 0.70, 0.76)
	for row in _screen_ui["nav_rows"]:
		var row_page := str(row.get("page", ""))
		var indicator := row.get("indicator") as ColorRect
		if indicator != null:
			indicator.visible = row_page == current_page
		var button := row.get("button") as Button
		if button != null:
			button.add_theme_color_override("font_color", accent if row_page == current_page else dim)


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

