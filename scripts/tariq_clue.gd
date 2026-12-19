extends StaticBody3D
class_name TariqClue

signal clue_discovered(password: String)

@export var clue_password: String = "1998"
@export_multiline var note_message: String = "Tariq:\n\nI left this machine in a hurry. The username is still mine. The password is the four-digit code written on this note: {PASSWORD}.\n\nDon't save it anywhere near the computer. If someone else is reading this, the old files explain what happened.\n\n— T"

var has_found_tariq_clue: bool = false
var _player: PlayerController
var _overlay: CanvasLayer
var _opened: bool = false
var _previous_controls_enabled: bool = true
var _ignore_input_frame: int = -1

func _ready() -> void:
    name = "DRAWER_KITCHEN_CLUE"
    collision_layer = 1
    collision_mask = 1
    set_meta("kind", "tariq_clue")
    _build_collision()
    _build_crumpled_paper()
    _build_note_overlay()
    set_process_input(false)

func _build_collision() -> void:
    var collision := CollisionShape3D.new()
    collision.name = "ClueCollision"
    var shape := BoxShape3D.new()
    shape.size = Vector3(0.58, 0.045, 0.42)
    collision.shape = shape
    collision.position.y = 0.014
    add_child(collision)

func _build_crumpled_paper() -> void:
    var paper_mat := StandardMaterial3D.new()
    paper_mat.albedo_color = Color(0.48, 0.43, 0.32)
    paper_mat.roughness = 1.0
    var pale_fold := StandardMaterial3D.new()
    pale_fold.albedo_color = Color(0.62, 0.56, 0.42)
    pale_fold.roughness = 1.0
    var dark_ink := StandardMaterial3D.new()
    dark_ink.albedo_color = Color(0.16, 0.15, 0.12)
    dark_ink.roughness = 1.0

    _add_paper_piece("MainTornPaper", Vector3(0.43, 0.012, 0.29), Vector3(0.0, 0.022, 0.0), Vector3(0.0, 0.05, 0.0), paper_mat)
    _add_paper_piece("FoldedCornerA", Vector3(0.13, 0.009, 0.10), Vector3(-0.13, 0.031, -0.085), Vector3(0.0, -0.30, 0.0), pale_fold)
    _add_paper_piece("FoldedCornerB", Vector3(0.12, 0.009, 0.08), Vector3(0.15, 0.032, 0.075), Vector3(0.0, 0.42, 0.0), pale_fold)
    _add_paper_piece("WrinkleRidgeA", Vector3(0.23, 0.006, 0.025), Vector3(-0.02, 0.036, 0.025), Vector3(0.06, 0.18, 0.10), pale_fold)
    _add_paper_piece("WrinkleRidgeB", Vector3(0.19, 0.006, 0.022), Vector3(0.04, 0.037, -0.055), Vector3(-0.04, -0.27, -0.08), pale_fold)
    _add_paper_piece("InkStroke01", Vector3(0.16, 0.003, 0.008), Vector3(-0.045, 0.041, -0.025), Vector3(0.0, 0.12, 0.0), dark_ink)
    _add_paper_piece("InkStroke02", Vector3(0.11, 0.003, 0.008), Vector3(-0.02, 0.041, 0.005), Vector3(0.0, -0.18, 0.0), dark_ink)
    _add_paper_piece("InkStroke03", Vector3(0.14, 0.003, 0.008), Vector3(0.015, 0.041, 0.035), Vector3(0.0, 0.08, 0.0), dark_ink)

func _add_paper_piece(piece_name: String, piece_size: Vector3, piece_position: Vector3, piece_rotation: Vector3, material: Material) -> void:
    var mesh_instance := MeshInstance3D.new()
    mesh_instance.name = piece_name
    var mesh := BoxMesh.new()
    mesh.size = piece_size
    mesh_instance.mesh = mesh
    mesh_instance.material_override = material
    mesh_instance.position = piece_position
    mesh_instance.rotation = piece_rotation
    add_child(mesh_instance)

func _build_note_overlay() -> void:
    _overlay = CanvasLayer.new()
    _overlay.name = "TariqNoteOverlay"
    _overlay.layer = 40
    _overlay.visible = false
    _overlay.process_mode = Node.PROCESS_MODE_ALWAYS
    add_child(_overlay)

    var shade := ColorRect.new()
    shade.name = "DimBackground"
    shade.color = Color(0.012, 0.014, 0.013, 0.86)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.mouse_filter = Control.MOUSE_FILTER_STOP
    _overlay.add_child(shade)

    var center := CenterContainer.new()
    center.name = "NoteCenter"
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    center.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _overlay.add_child(center)

    var panel := PanelContainer.new()
    panel.name = "TariqLetterPanel"
    panel.custom_minimum_size = Vector2(560, 360)
    panel.add_theme_stylebox_override("panel", _make_note_style())
    center.add_child(panel)

    var column := VBoxContainer.new()
    column.name = "NoteColumn"
    column.add_theme_constant_override("separation", 12)
    panel.add_child(column)

    var title_bar := PanelContainer.new()
    title_bar.add_theme_stylebox_override("panel", _make_title_style())
    column.add_child(title_bar)
    var title := Label.new()
    title.text = "FOUND NOTE  //  KITCHEN DRAWER"
    title.add_theme_color_override("font_color", Color(0.88, 0.91, 0.83))
    title.add_theme_font_size_override("font_size", 16)
    title_bar.add_child(title)

    var body := RichTextLabel.new()
    body.name = "TariqNoteText"
    body.bbcode_enabled = true
    body.fit_content = true
    body.scroll_active = false
    body.text = "[color=#25241e][font_size=19]" + note_message.replace("{PASSWORD}", clue_password) + "[/font_size][/color]"
    body.add_theme_font_size_override("normal_font_size", 19)
    body.custom_minimum_size = Vector2(500, 220)
    body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(body)

    var footer := Label.new()
    footer.text = "[ E ] / [ ESC ]   CLOSE NOTE"
    footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    footer.add_theme_color_override("font_color", Color(0.30, 0.31, 0.27))
    footer.add_theme_font_size_override("font_size", 13)
    column.add_child(footer)

func _make_note_style() -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.67, 0.63, 0.49)
    style.border_width_left = 4
    style.border_width_top = 4
    style.border_width_right = 4
    style.border_width_bottom = 4
    style.border_color = Color(0.20, 0.19, 0.15)
    style.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
    style.shadow_size = 10
    style.content_margin_left = 24
    style.content_margin_right = 24
    style.content_margin_top = 18
    style.content_margin_bottom = 18
    return style

func _make_title_style() -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.12, 0.16, 0.16)
    style.border_width_left = 2
    style.border_width_top = 2
    style.border_width_right = 2
    style.border_width_bottom = 2
    style.border_color = Color(0.35, 0.35, 0.29)
    style.content_margin_left = 10
    style.content_margin_right = 10
    style.content_margin_top = 6
    style.content_margin_bottom = 6
    return style

func open_note(player: PlayerController) -> void:
    if _opened or player == null:
        return
    _opened = true
    _player = player
    _previous_controls_enabled = player.controls_enabled
    player.external_ui_active = true
    player.controls_enabled = false
    player.velocity = Vector3.ZERO
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    var note_label := _overlay.get_node_or_null("NoteCenter/TariqLetterPanel/NoteColumn/TariqNoteText") as RichTextLabel
    if note_label != null:
        note_label.text = "[color=#25241e][font_size=19]" + note_message.replace("{PASSWORD}", clue_password) + "[/font_size][/color]"
    _overlay.visible = true
    _ignore_input_frame = Engine.get_process_frames()
    set_process_input(true)

func _input(event: InputEvent) -> void:
    if not _opened or Engine.get_process_frames() <= _ignore_input_frame:
        return
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_E or event.keycode == KEY_ESCAPE or event.keycode == KEY_ENTER:
            get_viewport().set_input_as_handled()
            close_note()

func close_note() -> void:
    if not _opened:
        return
    _opened = false
    has_found_tariq_clue = true
    _overlay.visible = false
    set_process_input(false)
    if is_instance_valid(_player):
        _player.external_ui_active = false
        _player.controls_enabled = _previous_controls_enabled
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    clue_discovered.emit(clue_password)
