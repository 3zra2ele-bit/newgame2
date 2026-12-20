extends Node
class_name RetroOSLogin

@export var clue_password: String = "1998"

var has_found_tariq_clue: bool = false
var is_unlocked: bool = false
var _pending_password: String = "1998"
var _ui_sets: Array = []
var _login_overlays: Array[Control] = []
var _boot_overlays: Array[Control] = []
var _password_inputs: Array[LineEdit] = []
var _status_labels: Array[Label] = []
var _gate_metrics: Array[Dictionary] = []
var _audio_player: AudioStreamPlayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_audio_player = AudioStreamPlayer.new()
	_audio_player.name = "M13LoginUISounds"
	add_child(_audio_player)

func configure_workstation(ui_roots: Array, ui_sets: Array, initial_password: String = "1998", clue_found: bool = false) -> void:
	_ui_sets = ui_sets
	_pending_password = initial_password
	clue_password = initial_password
	has_found_tariq_clue = clue_found
	_login_overlays.clear()
	_boot_overlays.clear()
	_password_inputs.clear()
	_status_labels.clear()
	_gate_metrics.clear()
	for i in range(mini(ui_roots.size(), ui_sets.size())):
		var ui_root := ui_roots[i] as Control
		if ui_root == null:
			continue
		_build_access_gate(ui_root, i)
		_build_boot_screen(ui_root)
	_set_desktop_visible(is_unlocked)
	_start_boot_sequence()

func set_clue_state(password: String, clue_found: bool) -> void:
	if not password.is_empty():
		clue_password = password
		_pending_password = password
	has_found_tariq_clue = clue_found
	if clue_found:
		_set_gate_status("TARIQ PROFILE KEY AVAILABLE // ENTER ACCESS KEY.", false)

func show_login_if_locked() -> void:
	for boot in _boot_overlays:
		if is_instance_valid(boot):
			boot.visible = false
	if is_unlocked:
		_set_desktop_visible(true)
		return
	_set_desktop_visible(false)
	for password_input in _password_inputs:
		if is_instance_valid(password_input):
			password_input.clear()

func focus_active_gate() -> void:
	if is_unlocked or _password_inputs.is_empty():
		return
	var active_input := _password_inputs[_password_inputs.size() - 1]
	if is_instance_valid(active_input):
		active_input.call_deferred("grab_focus")

func _build_boot_screen(ui_root: Control) -> void:
	var boot := Control.new()
	boot.name = "Union10BootSequence"
	boot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	boot.mouse_filter = Control.MOUSE_FILTER_STOP
	boot.process_mode = Node.PROCESS_MODE_ALWAYS
	ui_root.add_child(boot)
	_boot_overlays.append(boot)

	var background := ColorRect.new()
	background.color = Color("#071018")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boot.add_child(background)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boot.add_child(center)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(560, 0)
	column.add_theme_constant_override("separation", 10)
	center.add_child(column)
	var brand := Label.new()
	brand.text = "UNION10"
	brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brand.add_theme_font_size_override("font_size", 42)
	brand.add_theme_color_override("font_color", Color("#52d6e8"))
	column.add_child(brand)
	var device := Label.new()
	device.text = "M-13 LOCAL WORKSTATION  //  BIOS 1.0"
	device.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	device.add_theme_font_size_override("font_size", 16)
	device.add_theme_color_override("font_color", Color("#9cacb6"))
	column.add_child(device)
	var rule := ColorRect.new()
	rule.color = Color("#2b3a46")
	rule.custom_minimum_size = Vector2(0, 1)
	column.add_child(rule)
	var status := Label.new()
	status.text = "CHECKING LOCAL DEVICES..."
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_font_size_override("font_size", 14)
	status.add_theme_color_override("font_color", Color("#75d99a"))
	column.add_child(status)
	var progress := ProgressBar.new()
	progress.value = 68.0
	progress.show_percentage = false
	progress.custom_minimum_size = Vector2(0, 8)
	column.add_child(progress)

func _start_boot_sequence() -> void:
	for boot in _boot_overlays:
		if is_instance_valid(boot):
			boot.visible = true
	for overlay in _login_overlays:
		if is_instance_valid(overlay):
			overlay.visible = false
	_finish_boot_sequence()

func _finish_boot_sequence() -> void:
	await get_tree().create_timer(0.85).timeout
	for boot in _boot_overlays:
		if is_instance_valid(boot):
			boot.visible = false
	if not is_unlocked:
		for overlay in _login_overlays:
			if is_instance_valid(overlay):
				overlay.visible = true

func _build_access_gate(ui_root: Control, ui_index: int) -> void:
	var overlay := Control.new()
	overlay.name = "M13_AccessGate"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	ui_root.add_child(overlay)
	_login_overlays.append(overlay)

	var shade := ColorRect.new()
	shade.color = Color(0.008, 0.014, 0.021, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(shade)

	var center := CenterContainer.new()
	center.name = "M13AccessCenter"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	overlay.add_child(center)

	var card := PanelContainer.new()
	card.name = "M13AccessCard"
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.custom_minimum_size = Vector2(672, 0)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", _make_card_style())
	center.add_child(card)

	var card_margin := MarginContainer.new()
	card_margin.name = "M13AccessCardContent"
	card_margin.add_theme_constant_override("margin_left", 20)
	card_margin.add_theme_constant_override("margin_right", 20)
	card_margin.add_theme_constant_override("margin_top", 18)
	card_margin.add_theme_constant_override("margin_bottom", 18)
	card.add_child(card_margin)

	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 12)
	card_margin.add_child(column)

	var eyebrow := Label.new()
	eyebrow.text = "UNION10 ACCESS GATE  /  PROFILE TARIQ"
	eyebrow.add_theme_font_size_override("font_size", 16)
	eyebrow.add_theme_color_override("font_color", Color("#52d6e8"))
	column.add_child(eyebrow)

	var title := Label.new()
	title.text = "UNION10  //  M-13 LOCAL WORKSTATION"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color("#e4edf2"))
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(title)

	var description := Label.new()
	description.text = "AUTH REQUIRED — ENTER ACCESS KEY"
	description.autowrap_mode = TextServer.AUTOWRAP_OFF
	description.add_theme_font_size_override("font_size", 18)
	description.add_theme_color_override("font_color", Color("#9cacb6"))
	column.add_child(description)

	var separator := ColorRect.new()
	separator.color = Color("#2b3a46")
	separator.custom_minimum_size = Vector2(0, 1)
	column.add_child(separator)

	var user_label := Label.new()
	user_label.text = "USER PROFILE     TARIQ"
	user_label.add_theme_font_size_override("font_size", 18)
	user_label.add_theme_color_override("font_color", Color("#c5d4dc"))
	column.add_child(user_label)

	var key_label := Label.new()
	key_label.text = "ACCESS PASSWORD"
	key_label.add_theme_font_size_override("font_size", 16)
	key_label.add_theme_color_override("font_color", Color("#7f929e"))
	column.add_child(key_label)

	var password_input := LineEdit.new()
	password_input.name = "M13_AccessKey"
	password_input.secret = true
	password_input.secret_character = "•"
	password_input.placeholder_text = "Enter access key..."
	password_input.custom_minimum_size = Vector2(0, 52)
	password_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	password_input.focus_mode = Control.FOCUS_ALL
	password_input.add_theme_font_size_override("font_size", 19)
	password_input.add_theme_color_override("font_color", Color("#e4edf2"))
	password_input.add_theme_color_override("font_placeholder_color", Color("#687d89"))
	password_input.add_theme_stylebox_override("normal", _make_input_style(false))
	password_input.add_theme_stylebox_override("focus", _make_input_style(true))
	password_input.text_submitted.connect(_on_password_submitted.bind(ui_index))
	var password_row := HBoxContainer.new()
	password_row.add_theme_constant_override("separation", 8)
	password_row.add_child(password_input)
	var visibility_toggle := Button.new()
	visibility_toggle.text = "SHOW"
	visibility_toggle.custom_minimum_size = Vector2(82, 52)
	visibility_toggle.add_theme_font_size_override("font_size", 13)
	visibility_toggle.add_theme_color_override("font_color", Color("#52d6e8"))
	visibility_toggle.add_theme_stylebox_override("normal", _make_input_style(false))
	visibility_toggle.add_theme_stylebox_override("hover", _make_input_style(true))
	visibility_toggle.pressed.connect(func() -> void:
		password_input.secret = not password_input.secret
		visibility_toggle.text = "HIDE" if not password_input.secret else "SHOW"
	)
	password_row.add_child(visibility_toggle)
	column.add_child(password_row)
	_password_inputs.append(password_input)

	var unlock := Button.new()
	unlock.name = "M13_Unlock"
	unlock.text = "UNLOCK WORKSTATION"
	unlock.custom_minimum_size = Vector2(0, 52)
	unlock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	unlock.add_theme_font_size_override("font_size", 18)
	unlock.add_theme_color_override("font_color", Color("#061116"))
	unlock.add_theme_stylebox_override("normal", _make_button_style(false))
	unlock.add_theme_stylebox_override("hover", _make_button_style(true))
	unlock.add_theme_stylebox_override("pressed", _make_button_style(true))
	unlock.pressed.connect(_try_login.bind(ui_index))
	column.add_child(unlock)

	var status := Label.new()
	status.text = "ENTER THE ACCESS KEY TO CONTINUE."
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_font_size_override("font_size", 16)
	status.add_theme_color_override("font_color", Color("#8498a3"))
	column.add_child(status)
	_status_labels.append(status)
	_gate_metrics.append({
		"root": ui_root,
		"card": card,
		"card_margin": card_margin,
		"eyebrow": eyebrow,
		"title": title,
		"description": description,
		"user": user_label,
		"key": key_label,
		"password": password_input,
		"unlock": unlock,
		"status": status
	})

func update_seated_metrics(glass_size: Vector2) -> Dictionary:
	var glass_h := maxf(glass_size.y, 1.0)
	var glass_w := maxf(glass_size.x, 1.0)
	var title_px := clampi(int(glass_h * 0.062), 18, 28)
	var section_px := clampi(int(glass_h * 0.050), 15, 22)
	var body_px := clampi(int(glass_h * 0.044), 14, 19)
	var small_px := clampi(int(glass_h * 0.036), 12, 16)
	for gate in _gate_metrics:
		var root := gate.get("root") as Control
		if root == null or root.name != "M13_NativeResolutionRoot":
			continue
		var card := gate.get("card") as Control
		if card != null:
			card.custom_minimum_size = Vector2(maxf(glass_w * 0.84, 320.0), 0.0)
		_set_font(gate.get("eyebrow") as Control, small_px)
		_set_font(gate.get("title") as Control, title_px)
		_set_font(gate.get("description") as Control, body_px)
		_set_font(gate.get("user") as Control, body_px)
		_set_font(gate.get("key") as Control, small_px)
		_set_font(gate.get("password") as Control, body_px)
		_set_font(gate.get("unlock") as Control, body_px)
		_set_font(gate.get("status") as Control, small_px)
		var password := gate.get("password") as Control
		if password != null:
			password.custom_minimum_size.y = maxf(38.0, float(body_px + 20))
		var unlock := gate.get("unlock") as Control
		if unlock != null:
			unlock.custom_minimum_size.y = maxf(40.0, float(body_px + 22))
	return {"title": title_px, "section": section_px, "body": body_px, "small": small_px}

func _set_font(control: Control, size: int) -> void:
	if control != null:
		control.add_theme_font_size_override("font_size", size)

func _on_password_submitted(_value: String, ui_index: int) -> void:
	_try_login(ui_index)

func _try_login(ui_index: int) -> void:
	if is_unlocked or ui_index < 0 or ui_index >= _password_inputs.size():
		return
	var password_input := _password_inputs[ui_index]
	if not has_found_tariq_clue:
		_set_gate_status("ACCESS LOCKED // FIND TARIQ'S NOTE IN THE KITCHEN FIRST.", true)
		_play_tone_sequence([690.0], 0.12, 0.12)
		focus_active_gate()
		return
	if password_input.text != _pending_password:
		_set_gate_status("ACCESS DENIED // INCORRECT KEY. TRY AGAIN.", true)
		password_input.select_all()
		password_input.grab_focus()
		_play_tone_sequence([690.0], 0.12, 0.12)
		return
	is_unlocked = true
	_set_desktop_visible(true)
	_set_gate_status("ACCESS GRANTED // LOCAL SESSION OPEN.", false)
	_play_tone_sequence([440.0, 660.0], 0.10, 0.18)

func _set_desktop_visible(visible_state: bool) -> void:
	for ui_variant in _ui_sets:
		var ui: Dictionary = ui_variant
		for key in ["wallpaper_caption", "icons", "icon_dock", "window", "taskbar"]:
			if ui.has(key):
				var control := ui[key] as Control
				if control != null:
					control.visible = visible_state
		if ui.has("start_menu"):
			var menu := ui["start_menu"] as Control
			if menu != null:
				menu.visible = false
	for overlay in _login_overlays:
		if is_instance_valid(overlay):
			overlay.visible = not visible_state

func _set_gate_status(message: String, is_error: bool) -> void:
	var tint := Color("#f08f87") if is_error else Color("#52d6e8")
	for label in _status_labels:
		if is_instance_valid(label):
			label.text = message
			label.add_theme_color_override("font_color", tint)

func _make_card_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#101923")
	style.border_color = Color("#2b3a46")
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 16.0
	style.content_margin_bottom = 16.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	style.shadow_size = 12
	return style

func _make_input_style(focused: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#0b1219")
	style.border_color = Color("#52d6e8") if focused else Color("#2b3a46")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style

func _make_button_style(hovered: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#70e2ee") if hovered else Color("#52d6e8")
	style.border_color = Color("#8aeaf3")
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 9.0
	style.content_margin_bottom = 9.0
	return style

func _play_tone_sequence(frequencies: Array[float], note_seconds: float, gap_seconds: float) -> void:
	var sample_rate := 22050
	var pcm := PackedByteArray()
	for frequency in frequencies:
		var note_frames := int(float(sample_rate) * note_seconds)
		for i in range(note_frames):
			var t := float(i) / float(sample_rate)
			var fade_in := minf(1.0, float(i) / 180.0)
			var fade_out := minf(1.0, float(note_frames - i) / 500.0)
			var amplitude := 0.13 * fade_in * fade_out
			var sample_value := int(clampf(sin(TAU * frequency * t) * amplitude * 32767.0, -32768.0, 32767.0))
			if sample_value < 0:
				sample_value += 65536
			pcm.append(sample_value & 255)
			pcm.append((sample_value >> 8) & 255)
		var silence_frames := int(float(sample_rate) * gap_seconds)
		for _i in range(silence_frames):
			pcm.append(0)
			pcm.append(0)
	var stream := AudioStreamWAV.new()
	stream.mix_rate = sample_rate
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.stereo = false
	stream.data = pcm
	_audio_player.stream = stream
	_audio_player.play()


func submit_html_login(value: String) -> String:
	if is_unlocked:
		return ""
	if not has_found_tariq_clue:
		return "Find Tariq's note in the kitchen first."
	if value != _pending_password:
		return "Incorrect access key. Try again."
	is_unlocked = true
	_set_desktop_visible(true)
	_play_tone_sequence([440.0, 660.0], 0.10, 0.18)
	return ""
