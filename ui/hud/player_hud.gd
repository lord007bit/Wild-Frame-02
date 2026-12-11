class_name PlayerHud
extends Control
## Quiet-chrome first-person field HUD (PLAN.md §9, §18, §23).
## UI craft adapted using `unslop` principles by Damir Sokolovsky (@heydamir, CC-BY-4.0):
## 4px spacing grid, single graphite-moss neutral ramp, one optical amber accent
## (#D69A43), sentence-case labels, tabular figures, zero glows/gradients/emojis.

const COLOR_TEXT_PRIMARY: Color = Color(0.902, 0.918, 0.906, 1.0)
const COLOR_TEXT_SECONDARY: Color = Color(0.616, 0.655, 0.627, 1.0)
const COLOR_TEXT_MUTED: Color = Color(0.420, 0.455, 0.431, 1.0)
const COLOR_ACCENT_AMBER: Color = Color(0.839, 0.604, 0.263, 1.0)
const COLOR_BAR_NEUTRAL: Color = Color(0.804, 0.835, 0.812, 0.92)
const COLOR_SEMANTIC_WARN: Color = Color(0.780, 0.435, 0.345, 0.95)

@export var suppress_camera_stub_overlay: bool = false

var displayed_state_label: String = "Idle"
var displayed_surface_label: String = "Meadow grass"
var displayed_compass_text: String = "000° N"
var displayed_atmosphere_text: String = "06:30 · Dawn · Clear · 3.2 m/s NE"
var is_optics_overlay_visible: bool = false
var active_optics_mode: StringName = &"none"
var last_toast_message: String = ""
var displayed_drive_text: String = ""

var _compass_label: Label
var _atmosphere_label: Label
var _status_label: Label
var _stamina_bar: ProgressBar
var _noise_bar: ProgressBar
var _breath_row: HBoxContainer
var _breath_bar: ProgressBar
var _interact_panel: PanelContainer
var _interact_action_label: Label
var _center_dot: ContrastReticle
var _scope_overlay: ScopeOverlay
var _scope_active: bool = false
var _optics_frame: Control
var _optics_meta_label: Label
var _tripod_tag_label: Label
var _wildlife_cue_label: Label
var _drive_panel: PanelContainer
var _drive_label: Label
var _stamina_fill_style: StyleBoxFlat
var _noise_fill_style: StyleBoxFlat
var _last_player_pos: Vector3 = Vector3.ZERO
var _wildlife_cue_timer: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if theme == null:
		theme = load("res://ui/theme/wf_theme.tres") as Theme
	_build_layout()
	_connect_signals()


func _exit_tree() -> void:
	_disconnect_signals()


func _process(delta: float) -> void:
	if _wildlife_cue_timer > 0.0:
		_wildlife_cue_timer -= delta
		if _wildlife_cue_timer <= 0.0 and _wildlife_cue_label != null:
			_wildlife_cue_label.visible = false


func _on_player_state_changed(_prev: StringName, new_state: StringName) -> void:
	displayed_state_label = _format_state_sentence_case(new_state)
	_refresh_status_line()


func _on_player_stamina_changed(current: float, maximum: float, exhausted: bool) -> void:
	if _stamina_bar == null:
		return
	_stamina_bar.max_value = maxf(maximum, 1.0)
	_stamina_bar.value = current
	if _stamina_fill_style != null:
		_stamina_fill_style.bg_color = COLOR_SEMANTIC_WARN if exhausted else COLOR_BAR_NEUTRAL


func _on_player_noise_changed(loudness: float, stance_id: StringName, surface_id: StringName) -> void:
	var profile: SurfaceAcousticProfile = SurfaceCatalog.get_profile(surface_id)
	displayed_surface_label = profile.display_name
	displayed_state_label = _format_state_sentence_case(stance_id)
	_refresh_status_line()

	if _noise_bar != null:
		_noise_bar.value = clampf(loudness * 100.0, 0.0, 100.0)
		if _noise_fill_style != null:
			_noise_fill_style.bg_color = COLOR_ACCENT_AMBER if loudness >= 0.70 else COLOR_BAR_NEUTRAL


func _on_equipment_changed(equipment_id: StringName, is_raised: bool) -> void:
	active_optics_mode = equipment_id if is_raised else &"none"
	var show_stub: bool = is_raised and not (suppress_camera_stub_overlay and equipment_id == &"camera")
	is_optics_overlay_visible = show_stub
	if _optics_frame != null:
		_optics_frame.visible = show_stub
	if _center_dot != null:
		_center_dot.visible = not _scope_active and not (suppress_camera_stub_overlay and is_raised and equipment_id == &"camera")
		_center_dot.core_color = COLOR_ACCENT_AMBER if is_raised else ContrastReticle.IDLE_CORE
	if _optics_meta_label != null and show_stub:
		if equipment_id == &"camera":
			_optics_meta_label.text = "105 mm · f/4.0 · 1/1000 s · ISO 400"
		elif equipment_id == &"binoculars":
			_optics_meta_label.text = "10×42 field · Stabilized observation"


func _on_tripod_state_changed(is_deployed: bool, _pos: Vector3) -> void:
	if _tripod_tag_label != null:
		if is_deployed:
			_tripod_tag_label.text = "Tripod planted"
		_tripod_tag_label.visible = is_deployed


func _on_breath_hold_changed(is_holding: bool, remaining_ratio: float) -> void:
	if _breath_row != null:
		_breath_row.visible = is_holding or remaining_ratio < 0.98
	if _breath_bar != null:
		_breath_bar.value = clampf(remaining_ratio * 100.0, 0.0, 100.0)


func _on_interaction_prompt_changed(prompt_text: String, _target_id: StringName, can_interact: bool) -> void:
	var has_prompt: bool = can_interact and prompt_text != "" and not _scope_active
	if _interact_panel != null:
		_interact_panel.visible = has_prompt
	if _interact_action_label != null and can_interact:
		_interact_action_label.text = prompt_text
	if _center_dot != null:
		_center_dot.is_focused = has_prompt


func _on_optics_view_changed(is_active: bool, _scope_id: StringName, _mag: float) -> void:
	_scope_active = is_active
	if _center_dot != null:
		_center_dot.visible = not is_active
	if _interact_panel != null and is_active:
		_interact_panel.visible = false


func _on_player_seat_changed(is_seated: bool, seat_kind: StringName) -> void:
	if is_seated and _interact_panel != null:
		_interact_panel.visible = false
	if _center_dot != null:
		_center_dot.is_focused = false
	if _tripod_tag_label != null:
		var hidden_in_blind: bool = is_seated and (seat_kind == &"portable_blind" or seat_kind == &"hide_port")
		_tripod_tag_label.text = "Concealed in blind" if hidden_in_blind else "Tripod planted"
		_tripod_tag_label.visible = hidden_in_blind


func _on_player_heading_changed(yaw_deg: float, world_pos: Vector3) -> void:
	_last_player_pos = world_pos
	var rounded: int = int(roundf(yaw_deg)) % 360
	var card: String = _cardinal_for_deg(yaw_deg)
	displayed_compass_text = "%03d° %s · %d, %d m" % [rounded, card, int(roundf(world_pos.x)), int(roundf(world_pos.z))]
	if _compass_label != null:
		_compass_label.text = displayed_compass_text


func _on_wildlife_observed(species_id: StringName, behavior_tag: StringName, distance_m: float) -> void:
	if _optics_meta_label != null and active_optics_mode == &"binoculars":
		var sp_label: String = String(species_id).replace("_", " ").capitalize()
		var bh_label: String = String(behavior_tag).replace("_", " ").capitalize()
		_optics_meta_label.text = "8×42 field · %s · %s · %d m" % [sp_label, bh_label, int(roundf(distance_m))]


func _on_wildlife_alerted(_creature_id: int, _species_id: StringName, alert_state: StringName, world_pos: Vector3) -> void:
	if _wildlife_cue_label == null or world_pos.distance_to(_last_player_pos) > 85.0:
		return
	if alert_state == &"flee":
		_wildlife_cue_label.text = "Wildlife spooked nearby"
		_wildlife_cue_label.add_theme_color_override("font_color", COLOR_SEMANTIC_WARN)
		_wildlife_cue_label.visible = true
		_wildlife_cue_timer = 2.6
	elif alert_state == &"alert":
		_wildlife_cue_label.text = "Wildlife alert nearby"
		_wildlife_cue_label.add_theme_color_override("font_color", COLOR_ACCENT_AMBER)
		_wildlife_cue_label.visible = true
		_wildlife_cue_timer = 2.0


func _refresh_status_line() -> void:
	if _status_label != null:
		_status_label.text = "%s · %s" % [displayed_state_label, displayed_surface_label]


func _format_state_sentence_case(state_id: StringName) -> String:
	match state_id:
		&"idle":
			return "Standing"
		&"walk":
			return "Walking"
		&"sprint":
			return "Sprinting"
		&"crouch":
			return "Crouched"
		&"careful":
			return "Careful step"
		&"air":
			return "Airborne"
		&"photo":
			return "Viewfinder"
		&"binoculars":
			return "Binoculars"
		&"land":
			return "Landing"
		_:
			return "Standing"


func _cardinal_for_deg(deg: float) -> String:
	var dirs: Array[String] = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	var idx: int = int(roundf(fposmod(deg, 360.0) / 45.0)) % 8
	return dirs[idx]


func _build_layout() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_compass_bar()
	_build_center_reticle_and_optics()
	_build_telemetry_card()
	_build_interaction_prompt()
	_build_drive_readout()


func _build_compass_bar() -> void:
	var top_margin: MarginContainer = MarginContainer.new()
	top_margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_margin.add_theme_constant_override("margin_top", 24)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_margin)

	var center_box: HBoxContainer = HBoxContainer.new()
	center_box.alignment = BoxContainer.ALIGNMENT_CENTER
	center_box.add_theme_constant_override("separation", 8)
	center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_margin.add_child(center_box)

	var pill: PanelContainer = PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_box.add_child(pill)

	_compass_label = Label.new()
	_compass_label.text = displayed_compass_text
	_compass_label.add_theme_color_override("font_color", COLOR_TEXT_SECONDARY)
	_compass_label.add_theme_font_size_override("font_size", 13)
	pill.add_child(_compass_label)

	var atmo_pill: PanelContainer = PanelContainer.new()
	atmo_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_box.add_child(atmo_pill)

	_atmosphere_label = Label.new()
	_atmosphere_label.text = displayed_atmosphere_text
	_atmosphere_label.add_theme_color_override("font_color", COLOR_TEXT_SECONDARY)
	_atmosphere_label.add_theme_font_size_override("font_size", 13)
	atmo_pill.add_child(_atmosphere_label)
	_refresh_atmosphere_pill()


func _build_center_reticle_and_optics() -> void:
	_center_dot = ContrastReticle.new()
	_center_dot.name = "CenterFocusDot"
	add_child(_center_dot)

	_scope_overlay = ScopeOverlay.new()
	_scope_overlay.name = "ScopeEyepieceOverlay"
	add_child(_scope_overlay)

	_optics_frame = Control.new()
	_optics_frame.name = "OpticsOverlayFrame"
	_optics_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_optics_frame.visible = false
	_optics_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_optics_frame)

	# Quiet hairline optical framing guide (no glow)
	var frame_box: ReferenceRect = ReferenceRect.new()
	frame_box.editor_only = false
	frame_box.border_color = Color(0.902, 0.918, 0.906, 0.22)
	frame_box.border_width = 1.0
	frame_box.anchor_left = 0.20
	frame_box.anchor_top = 0.16
	frame_box.anchor_right = 0.80
	frame_box.anchor_bottom = 0.84
	frame_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_optics_frame.add_child(frame_box)

	_optics_meta_label = Label.new()
	_optics_meta_label.text = "105 mm · f/4.0 · 1/1000 s · ISO 400"
	_optics_meta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_optics_meta_label.anchor_left = 0.20
	_optics_meta_label.anchor_right = 0.80
	_optics_meta_label.anchor_top = 0.85
	_optics_meta_label.anchor_bottom = 0.89
	_optics_meta_label.add_theme_color_override("font_color", COLOR_ACCENT_AMBER)
	_optics_meta_label.add_theme_font_size_override("font_size", 13)
	_optics_frame.add_child(_optics_meta_label)


func _build_telemetry_card() -> void:
	var bl_margin: MarginContainer = MarginContainer.new()
	bl_margin.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bl_margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bl_margin.add_theme_constant_override("margin_left", 24)
	bl_margin.add_theme_constant_override("margin_bottom", 24)
	bl_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bl_margin)

	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(236.0, 0.0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bl_margin.add_child(card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	card.add_child(vbox)

	_status_label = Label.new()
	_status_label.text = "Standing · Meadow grass"
	_status_label.add_theme_color_override("font_color", COLOR_TEXT_PRIMARY)
	_status_label.add_theme_font_size_override("font_size", 14)
	vbox.add_child(_status_label)

	_stamina_fill_style = StyleBoxFlat.new()
	_stamina_fill_style.bg_color = COLOR_BAR_NEUTRAL
	_stamina_fill_style.set_corner_radius_all(2)
	_stamina_bar = _make_bar_row(vbox, "Stamina", 100.0, _stamina_fill_style)

	_noise_fill_style = StyleBoxFlat.new()
	_noise_fill_style.bg_color = COLOR_BAR_NEUTRAL
	_noise_fill_style.set_corner_radius_all(2)
	_noise_bar = _make_bar_row(vbox, "Noise", 2.0, _noise_fill_style)

	var breath_style: StyleBoxFlat = StyleBoxFlat.new()
	breath_style.bg_color = COLOR_ACCENT_AMBER
	breath_style.set_corner_radius_all(2)
	_breath_row = HBoxContainer.new()
	_breath_row.add_theme_constant_override("separation", 8)
	_breath_row.visible = false
	vbox.add_child(_breath_row)
	var b_lbl: Label = Label.new()
	b_lbl.text = "Steady"
	b_lbl.custom_minimum_size = Vector2(64.0, 0.0)
	b_lbl.add_theme_color_override("font_color", COLOR_ACCENT_AMBER)
	b_lbl.add_theme_font_size_override("font_size", 12)
	_breath_row.add_child(b_lbl)
	_breath_bar = ProgressBar.new()
	_breath_bar.show_percentage = false
	_breath_bar.custom_minimum_size = Vector2(136.0, 4.0)
	_breath_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_breath_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_breath_bar.value = 100.0
	_breath_bar.add_theme_stylebox_override("fill", breath_style)
	_breath_row.add_child(_breath_bar)

	_tripod_tag_label = Label.new()
	_tripod_tag_label.text = "Tripod planted"
	_tripod_tag_label.visible = false
	_tripod_tag_label.add_theme_color_override("font_color", COLOR_ACCENT_AMBER)
	_tripod_tag_label.add_theme_font_size_override("font_size", 12)
	vbox.add_child(_tripod_tag_label)

	_wildlife_cue_label = Label.new()
	_wildlife_cue_label.text = "Wildlife alert nearby"
	_wildlife_cue_label.visible = false
	_wildlife_cue_label.add_theme_color_override("font_color", COLOR_ACCENT_AMBER)
	_wildlife_cue_label.add_theme_font_size_override("font_size", 12)
	vbox.add_child(_wildlife_cue_label)


func _make_bar_row(
	parent_vbox: VBoxContainer,
	title: String,
	initial_val: float,
	fill_style: StyleBoxFlat
) -> ProgressBar:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent_vbox.add_child(row)

	var lbl: Label = Label.new()
	lbl.text = title
	lbl.custom_minimum_size = Vector2(64.0, 0.0)
	lbl.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	lbl.add_theme_font_size_override("font_size", 12)
	row.add_child(lbl)

	var bar: ProgressBar = ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(136.0, 4.0)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.max_value = 100.0
	bar.value = initial_val
	bar.add_theme_stylebox_override("fill", fill_style)
	row.add_child(bar)
	return bar


func _build_interaction_prompt() -> void:
	# Sits just under the reticle (where the eye already is), not at the screen bottom.
	var bc_margin: MarginContainer = MarginContainer.new()
	bc_margin.anchor_left = 0.0
	bc_margin.anchor_right = 1.0
	bc_margin.anchor_top = 0.5
	bc_margin.anchor_bottom = 0.5
	bc_margin.offset_top = 30.0
	bc_margin.offset_bottom = 70.0
	bc_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bc_margin)

	var hbox_outer: HBoxContainer = HBoxContainer.new()
	hbox_outer.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox_outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bc_margin.add_child(hbox_outer)

	_interact_panel = PanelContainer.new()
	_interact_panel.visible = false
	_interact_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox_outer.add_child(_interact_panel)

	var inner: HBoxContainer = HBoxContainer.new()
	inner.add_theme_constant_override("separation", 8)
	_interact_panel.add_child(inner)

	var keycap: PanelContainer = PanelContainer.new()
	keycap.theme_type_variation = &"KeycapPanel"
	inner.add_child(keycap)

	var key_lbl: Label = Label.new()
	key_lbl.text = "E"
	key_lbl.add_theme_color_override("font_color", COLOR_TEXT_PRIMARY)
	key_lbl.add_theme_font_size_override("font_size", 12)
	keycap.add_child(key_lbl)

	_interact_action_label = Label.new()
	_interact_action_label.text = "Inspect"
	_interact_action_label.add_theme_color_override("font_color", COLOR_TEXT_PRIMARY)
	_interact_action_label.add_theme_font_size_override("font_size", 15)
	_interact_action_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.7))
	_interact_action_label.add_theme_constant_override("outline_size", 4)
	inner.add_child(_interact_action_label)


## Stage 8: speed readout while driving the cruiser (bottom centre, above prompts).
func _build_drive_readout() -> void:
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
	margin.add_theme_constant_override("margin_bottom", 112)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)
	_drive_panel = PanelContainer.new()
	_drive_panel.visible = false
	_drive_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_drive_panel)
	_drive_label = Label.new()
	_drive_label.theme_type_variation = &"MonoLabel"
	_drive_label.add_theme_color_override("font_color", COLOR_TEXT_PRIMARY)
	_drive_label.add_theme_font_size_override("font_size", 13)
	_drive_panel.add_child(_drive_label)


static func format_drive_readout(speed_mps: float) -> String:
	var kmh: int = roundi(absf(speed_mps) * 3.6)
	return "Cruiser  %3d km/h  %s" % [kmh, "R" if speed_mps < -0.2 else "D"]


func _on_vehicle_drive_state_changed(is_driving: bool, speed_mps: float) -> void:
	displayed_drive_text = format_drive_readout(speed_mps) if is_driving else ""
	if _drive_panel != null:
		_drive_panel.visible = is_driving
		_drive_label.text = displayed_drive_text


func _connect_signals() -> void:
	Signals.vehicle_drive_state_changed.connect(_on_vehicle_drive_state_changed)
	Signals.player_state_changed.connect(_on_player_state_changed)
	Signals.player_stamina_changed.connect(_on_player_stamina_changed)
	Signals.player_noise_level_changed.connect(_on_player_noise_changed)
	Signals.equipment_changed.connect(_on_equipment_changed)
	Signals.tripod_state_changed.connect(_on_tripod_state_changed)
	Signals.breath_hold_changed.connect(_on_breath_hold_changed)
	Signals.interaction_prompt_changed.connect(_on_interaction_prompt_changed)
	Signals.player_heading_changed.connect(_on_player_heading_changed)
	Signals.wildlife_observed.connect(_on_wildlife_observed)
	Signals.wildlife_alerted.connect(_on_wildlife_alerted)
	Signals.hud_toast_requested.connect(_on_hud_toast_requested)
	Signals.portable_blind_changed.connect(_on_portable_blind_changed)
	Signals.atmosphere_updated.connect(_on_atmosphere_updated)
	Signals.optics_view_changed.connect(_on_optics_view_changed)
	Signals.player_seat_changed.connect(_on_player_seat_changed)
	Signals.weather_changed.connect(_on_weather_or_wind_changed)
	Signals.wind_changed.connect(_on_wind_changed)


func _disconnect_signals() -> void:
	if Signals.vehicle_drive_state_changed.is_connected(_on_vehicle_drive_state_changed):
		Signals.vehicle_drive_state_changed.disconnect(_on_vehicle_drive_state_changed)
	if Signals.player_state_changed.is_connected(_on_player_state_changed):
		Signals.player_state_changed.disconnect(_on_player_state_changed)
	if Signals.player_stamina_changed.is_connected(_on_player_stamina_changed):
		Signals.player_stamina_changed.disconnect(_on_player_stamina_changed)
	if Signals.player_noise_level_changed.is_connected(_on_player_noise_changed):
		Signals.player_noise_level_changed.disconnect(_on_player_noise_changed)
	if Signals.equipment_changed.is_connected(_on_equipment_changed):
		Signals.equipment_changed.disconnect(_on_equipment_changed)
	if Signals.tripod_state_changed.is_connected(_on_tripod_state_changed):
		Signals.tripod_state_changed.disconnect(_on_tripod_state_changed)
	if Signals.breath_hold_changed.is_connected(_on_breath_hold_changed):
		Signals.breath_hold_changed.disconnect(_on_breath_hold_changed)
	if Signals.interaction_prompt_changed.is_connected(_on_interaction_prompt_changed):
		Signals.interaction_prompt_changed.disconnect(_on_interaction_prompt_changed)
	if Signals.player_heading_changed.is_connected(_on_player_heading_changed):
		Signals.player_heading_changed.disconnect(_on_player_heading_changed)
	if Signals.wildlife_observed.is_connected(_on_wildlife_observed):
		Signals.wildlife_observed.disconnect(_on_wildlife_observed)
	if Signals.wildlife_alerted.is_connected(_on_wildlife_alerted):
		Signals.wildlife_alerted.disconnect(_on_wildlife_alerted)
	if Signals.hud_toast_requested.is_connected(_on_hud_toast_requested):
		Signals.hud_toast_requested.disconnect(_on_hud_toast_requested)
	if Signals.portable_blind_changed.is_connected(_on_portable_blind_changed):
		Signals.portable_blind_changed.disconnect(_on_portable_blind_changed)
	if Signals.atmosphere_updated.is_connected(_on_atmosphere_updated):
		Signals.atmosphere_updated.disconnect(_on_atmosphere_updated)
	if Signals.optics_view_changed.is_connected(_on_optics_view_changed):
		Signals.optics_view_changed.disconnect(_on_optics_view_changed)
	if Signals.player_seat_changed.is_connected(_on_player_seat_changed):
		Signals.player_seat_changed.disconnect(_on_player_seat_changed)
	if Signals.weather_changed.is_connected(_on_weather_or_wind_changed):
		Signals.weather_changed.disconnect(_on_weather_or_wind_changed)
	if Signals.wind_changed.is_connected(_on_wind_changed):
		Signals.wind_changed.disconnect(_on_wind_changed)


func _on_hud_toast_requested(message: String) -> void:
	last_toast_message = message
	if _wildlife_cue_label != null:
		_wildlife_cue_label.text = message
		_wildlife_cue_label.add_theme_color_override("font_color", COLOR_ACCENT_AMBER)
		_wildlife_cue_label.visible = true
		_wildlife_cue_timer = 3.5


## Concealment now needs the player inside the blind (see `_on_player_seat_changed`);
## pitching or packing it only clears a stale tag.
func _on_portable_blind_changed(is_deployed: bool, _pos: Vector3) -> void:
	if _tripod_tag_label != null and not is_deployed and _tripod_tag_label.text == "Concealed in blind":
		_tripod_tag_label.text = "Tripod planted"
		_tripod_tag_label.visible = false


func _on_atmosphere_updated(_snapshot: Dictionary) -> void:
	_refresh_atmosphere_pill()


func _on_weather_or_wind_changed(_w_id: StringName, _intensity: float) -> void:
	_refresh_atmosphere_pill()


func _on_wind_changed(_dir: Vector2, _speed_mps: float) -> void:
	_refresh_atmosphere_pill()


func _refresh_atmosphere_pill() -> void:
	if GameClock == null:
		return
	var hhmm: String = GameClock.format_clock_hhmm()
	var ph_str: String = String(GameClock.get_phase()).capitalize()
	var w_str: String = String(GameClock.weather_id).capitalize()
	var w_spd: float = GameClock.wind_speed_mps + GameClock.wind_gust_mps
	var w_card: String = GameClock.get_wind_cardinal()
	displayed_atmosphere_text = "%s · %s · %s · %.1f m/s %s" % [hhmm, ph_str, w_str, w_spd, w_card]
	if _atmosphere_label != null:
		_atmosphere_label.text = displayed_atmosphere_text

