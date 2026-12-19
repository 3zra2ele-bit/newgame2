extends Node
class_name RetroOSLogin

@export var clue_password: String = "1998"

var has_found_tariq_clue: bool = false
var is_unlocked: bool = false
var _ui_root: Control
var _ui_nodes: Dictionary = {}
var _login_window: PanelContainer
var _password_input: LineEdit
var _error_popup: PanelContainer
var _audio_player: AudioStreamPlayer
var _pending_password: String = "1998"

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    _audio_player = AudioStreamPlayer.new()
    _audio_player.name = "RetroOSUISounds"
    add_child(_audio_player)

func configure(ui_root: Control, ui_nodes: Dictionary, initial_password: String = "1998", clue_found: bool = false) -> void:
    _ui_root = ui_root
    _ui_nodes = ui_nodes
    _pending_password = initial_password
    clue_password = initial_password
    has_found_tariq_clue = clue_found
    _build_login_window()
    _set_desktop_visible(false)

func set_clue_state(password: String, clue_found: bool) -> void:
    if not password.is_empty():
        clue_password = password
        _pending_password = password
    has_found_tariq_clue = clue_found

func show_login_if_locked() -> void:
    if is_unlocked or _login_window == null:
        return
    _login_window.visible = true
    if _password_input != null:
        _password_input.clear()
        _password_input.grab_focus()

func _build_login_window() -> void:
    if _ui_root == null:
        return

    _login_window = PanelContainer.new()
    _login_window.name = "WindowsLogonDialog"
    _login_window.custom_minimum_size = Vector2(300, 190)
    _login_window.size = Vector2(300, 190)
    _login_window.add_theme_stylebox_override("panel", _make_window_style())
    _login_window.set_anchors_preset(Control.PRESET_CENTER)
    _login_window.position = Vector2(-150, -95)
    _ui_root.add_child(_login_window)

    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 7)
    _login_window.add_child(column)

    var title_bar := PanelContainer.new()
    title_bar.add_theme_stylebox_override("panel", _make_title_style())
    column.add_child(title_bar)
    var title := Label.new()
    title.text = "Enter Network Password"
    title.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
    title.add_theme_font_size_override("font_size", 13)
    title_bar.add_child(title)

    var description := Label.new()
    description.text = "Type your network password to connect to this computer."
    description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    description.add_theme_color_override("font_color", Color(0.10, 0.10, 0.10))
    description.add_theme_font_size_override("font_size", 10)
    column.add_child(description)

    var username_row := HBoxContainer.new()
    username_row.add_theme_constant_override("separation", 8)
    column.add_child(username_row)
    var username_label := Label.new()
    username_label.text = "User name:"
    username_label.custom_minimum_size.x = 76
    username_label.add_theme_color_override("font_color", Color(0.08, 0.08, 0.08))
    username_label.add_theme_font_size_override("font_size", 11)
    username_row.add_child(username_label)

    var username_input := LineEdit.new()
    username_input.name = "Username_Tariq"
    username_input.text = "Tariq"
    username_input.editable = false
    username_input.focus_mode = Control.FOCUS_NONE
    username_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    username_input.custom_minimum_size.y = 26
    username_input.add_theme_font_size_override("font_size", 12)
    username_row.add_child(username_input)

    var password_row := HBoxContainer.new()
    password_row.add_theme_constant_override("separation", 8)
    column.add_child(password_row)
    var password_label := Label.new()
    password_label.text = "Password:"
    password_label.custom_minimum_size.x = 76
    password_label.add_theme_color_override("font_color", Color(0.08, 0.08, 0.08))
    password_label.add_theme_font_size_override("font_size", 11)
    password_row.add_child(password_label)

    _password_input = LineEdit.new()
    _password_input.name = "PasswordInput"
    _password_input.secret = true
    _password_input.secret_character = "*"
    _password_input.placeholder_text = "Password"
    _password_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _password_input.custom_minimum_size.y = 27
    _password_input.add_theme_font_size_override("font_size", 12)
    _password_input.text_submitted.connect(_on_password_submitted)
    password_row.add_child(_password_input)

    var button_row := HBoxContainer.new()
    button_row.alignment = BoxContainer.ALIGNMENT_END
    button_row.add_theme_constant_override("separation", 8)
    column.add_child(button_row)
    var ok_button := Button.new()
    ok_button.name = "LoginOK"
    ok_button.text = "OK"
    ok_button.custom_minimum_size = Vector2(76, 26)
    _style_button(ok_button)
    ok_button.pressed.connect(_try_login)
    button_row.add_child(ok_button)

    var footer := Label.new()
    footer.text = "Windows 98 Network Logon"
    footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    footer.add_theme_color_override("font_color", Color(0.24, 0.24, 0.22))
    footer.add_theme_font_size_override("font_size", 9)
    column.add_child(footer)

func _on_password_submitted(_value: String) -> void:
    _try_login()

func _try_login() -> void:
    if is_unlocked or _password_input == null:
        return
    if not has_found_tariq_clue:
        _show_error("Find Tariq's note in the kitchen before signing in.")
        return
    if _password_input.text != _pending_password:
        _show_error("Incorrect password. Try again.")
        _password_input.select_all()
        _password_input.grab_focus()
        return
    is_unlocked = true
    if _login_window != null:
        _login_window.visible = false
    _set_desktop_visible(true)
    _play_tone_sequence([440.0, 660.0], 0.10, 0.18)

func _set_desktop_visible(visible_state: bool) -> void:
    for key in ["wallpaper_caption", "icons", "window", "taskbar"]:
        if _ui_nodes.has(key):
            var control := _ui_nodes[key] as Control
            if control != null:
                control.visible = visible_state
    if _ui_nodes.has("start_menu"):
        var menu := _ui_nodes["start_menu"] as Control
        if menu != null:
            menu.visible = false

func _show_error(message: String) -> void:
    _play_tone_sequence([690.0], 0.12, 0.12)
    if _error_popup != null and is_instance_valid(_error_popup):
        _error_popup.queue_free()
        _error_popup = null

    _error_popup = PanelContainer.new()
    _error_popup.name = "WindowsLogonError"
    _error_popup.custom_minimum_size = Vector2(245, 112)
    _error_popup.size = Vector2(245, 112)
    _error_popup.add_theme_stylebox_override("panel", _make_window_style())
    _error_popup.set_anchors_preset(Control.PRESET_CENTER)
    _error_popup.position = Vector2(-122, -56)
    _error_popup.z_index = 20
    _ui_root.add_child(_error_popup)

    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 8)
    _error_popup.add_child(column)
    var title_bar := PanelContainer.new()
    title_bar.add_theme_stylebox_override("panel", _make_title_style())
    column.add_child(title_bar)
    var title := Label.new()
    title.text = "Logon Message"
    title.add_theme_color_override("font_color", Color.WHITE)
    title.add_theme_font_size_override("font_size", 12)
    title_bar.add_child(title)

    var message_label := Label.new()
    message_label.text = message
    message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    message_label.add_theme_color_override("font_color", Color(0.08, 0.08, 0.08))
    message_label.add_theme_font_size_override("font_size", 11)
    column.add_child(message_label)

    var row := HBoxContainer.new()
    row.alignment = BoxContainer.ALIGNMENT_END
    column.add_child(row)
    var ok := Button.new()
    ok.text = "OK"
    ok.custom_minimum_size = Vector2(62, 24)
    _style_button(ok)
    ok.pressed.connect(_close_error)
    row.add_child(ok)

func _close_error() -> void:
    if _error_popup != null:
        _error_popup.queue_free()
        _error_popup = null
    if _password_input != null:
        _password_input.grab_focus()

func _make_window_style() -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.76, 0.76, 0.73)
    style.border_width_left = 2
    style.border_width_top = 2
    style.border_width_right = 2
    style.border_width_bottom = 2
    style.border_color = Color(0.24, 0.24, 0.22)
    style.shadow_color = Color(0, 0, 0, 0.55)
    style.shadow_size = 4
    style.content_margin_left = 13
    style.content_margin_right = 13
    style.content_margin_top = 8
    style.content_margin_bottom = 8
    return style

func _make_title_style() -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.02, 0.13, 0.39)
    style.content_margin_left = 7
    style.content_margin_right = 7
    style.content_margin_top = 4
    style.content_margin_bottom = 4
    return style

func _style_button(button: Button) -> void:
    button.add_theme_font_size_override("font_size", 11)
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color(0.78, 0.78, 0.75)
    normal.border_width_left = 2
    normal.border_width_top = 2
    normal.border_width_right = 2
    normal.border_width_bottom = 2
    normal.border_color = Color(0.36, 0.36, 0.34)
    button.add_theme_stylebox_override("normal", normal)
    var pressed := normal.duplicate() as StyleBoxFlat
    pressed.bg_color = Color(0.63, 0.64, 0.61)
    button.add_theme_stylebox_override("pressed", pressed)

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
