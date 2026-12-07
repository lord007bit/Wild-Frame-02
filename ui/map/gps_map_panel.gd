class_name GpsMapPanel
extends Control
## Quiet-chrome fogged GPS Reserve Map (`[M]`, PLAN.md §2.1, §9, §13 Stage 2, §20).
## Crafted with `unslop` rules (single dark graphite-moss ramp, one `#D69A43`
## amber accent on active player cursor, sentence-case copy, tabular `MonoLabel`
## coordinates, monochrome 1.75px SVG line markers, zero gradients/glows).

const MAP_TEX_SIZE: int = 256
const FOG_GRID_SIZE: int = 64
const DEFAULT_REVEAL_RADIUS_M: float = 220.0

const COLOR_SURFACE: Color = Color(0.067, 0.078, 0.071, 0.94)
const COLOR_FOG_VEIL: Color = Color(0.055, 0.067, 0.059, 1.0)
const COLOR_TEXT_PRIMARY: Color = Color(0.902, 0.918, 0.906, 1.0)
const COLOR_TEXT_SECONDARY: Color = Color(0.616, 0.655, 0.627, 1.0)
const COLOR_ACCENT_AMBER: Color = Color(0.839, 0.604, 0.263, 1.0)

const ICON_PATHS: Dictionary = {
	&"camp": "res://ui/icons/map/icon_camp.svg",
	&"tower": "res://ui/icons/map/icon_tower.svg",
	&"blind": "res://ui/icons/map/icon_blind.svg",
	&"overlook": "res://ui/icons/map/icon_overlook.svg",
	&"player": "res://ui/icons/map/icon_player_arrow.svg",
}

var is_map_open: bool = false
var revealed_cell_count: int = 0
var discovered_pois: Dictionary = {} # StringName -> Dictionary
var current_biome_label: String = "Central Mixed Woodland"

var _base_image: Image
var _composite_image: Image
var _map_texture: ImageTexture
var _fog_mask: PackedByteArray = PackedByteArray()
var _map_canvas: Control
var _coords_label: Label
var _summary_label: Label
var _biome_label: Label
var _icon_textures: Dictionary = {}
var _player_world_pos: Vector3 = Vector3.ZERO
var _player_yaw_deg: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if theme == null:
		theme = load("res://ui/theme/wf_theme.tres") as Theme
	_load_icons()
	_init_fog_and_base_map()
	_init_default_pois()
	_build_ui()
	_connect_signals()
	visible = is_map_open


func _exit_tree() -> void:
	_disconnect_signals()
	_icon_textures.clear()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_map"):
		set_map_open(not is_map_open)
		get_viewport().set_input_as_handled()


func set_map_open(open_state: bool) -> void:
	if is_map_open == open_state and visible == open_state:
		return
	is_map_open = open_state
	visible = open_state
	if is_map_open:
		_refresh_composite_texture()
		if _map_canvas != null:
			_map_canvas.queue_redraw()
	Signals.map_toggled.emit(is_map_open)


func reveal_at_world_position(world_pos: Vector3, radius_m: float = DEFAULT_REVEAL_RADIUS_M) -> int:
	var cell_m: float = ReserveLayout.WORLD_SIZE_M / float(FOG_GRID_SIZE)
	var cx: float = (world_pos.x + ReserveLayout.WORLD_HALF_EXTENT_M) / cell_m
	var cz: float = (world_pos.z + ReserveLayout.WORLD_HALF_EXTENT_M) / cell_m
	var r_cells: float = maxf(1.0, radius_m / cell_m)
	var r_sq: float = r_cells * r_cells

	var min_gx: int = clampi(int(floor(cx - r_cells)), 0, FOG_GRID_SIZE - 1)
	var max_gx: int = clampi(int(ceil(cx + r_cells)), 0, FOG_GRID_SIZE - 1)
	var min_gz: int = clampi(int(floor(cz - r_cells)), 0, FOG_GRID_SIZE - 1)
	var max_gz: int = clampi(int(ceil(cz + r_cells)), 0, FOG_GRID_SIZE - 1)

	var newly_revealed: int = 0
	for gz: int in range(min_gz, max_gz + 1):
		var dz: float = (float(gz) + 0.5) - cz
		for gx: int in range(min_gx, max_gx + 1):
			var dx: float = (float(gx) + 0.5) - cx
			if dx * dx + dz * dz <= r_sq:
				var idx: int = gz * FOG_GRID_SIZE + gx
				if _fog_mask[idx] == 0:
					_fog_mask[idx] = 1
					revealed_cell_count += 1
					newly_revealed += 1

	if newly_revealed > 0 and is_map_open:
		_refresh_composite_texture()
	_refresh_labels()
	return newly_revealed


func is_world_position_revealed(world_pos: Vector3) -> bool:
	var cell_m: float = ReserveLayout.WORLD_SIZE_M / float(FOG_GRID_SIZE)
	var gx: int = clampi(int(floor((world_pos.x + ReserveLayout.WORLD_HALF_EXTENT_M) / cell_m)), 0, FOG_GRID_SIZE - 1)
	var gz: int = clampi(int(floor((world_pos.z + ReserveLayout.WORLD_HALF_EXTENT_M) / cell_m)), 0, FOG_GRID_SIZE - 1)
	return _fog_mask[gz * FOG_GRID_SIZE + gx] > 0


func get_exploration_ratio() -> float:
	return float(revealed_cell_count) / float(FOG_GRID_SIZE * FOG_GRID_SIZE)


func to_save_dict() -> Dictionary:
	var poi_list: Array[String] = []
	for pid: StringName in discovered_pois.keys():
		poi_list.append(String(pid))
	return {
		"fog_mask_hex": _fog_mask.hex_encode(),
		"discovered_pois": poi_list,
	}


func apply_save_dict(d: Dictionary) -> void:
	var hex_str: String = str(d.get("fog_mask_hex", ""))
	if not hex_str.is_empty():
		var decoded: PackedByteArray = hex_str.hex_decode()
		if decoded.size() == FOG_GRID_SIZE * FOG_GRID_SIZE:
			_fog_mask = decoded
			revealed_cell_count = 0
			for b: int in _fog_mask:
				if b > 0:
					revealed_cell_count += 1
	_init_default_pois()
	var saved_pois: Array = d.get("discovered_pois", []) as Array
	for p_v: Variant in saved_pois:
		var pid := StringName(str(p_v))
		if PoiCatalog.DEFINITIONS.has(pid):
			var def: Dictionary = PoiCatalog.DEFINITIONS[pid]
			discovered_pois[pid] = {
				"name": str(def.get("display_name", String(pid))),
				"icon_kind": def.get("icon_kind", &"camp"),
				"xz": def["xz"],
			}
	_refresh_composite_texture()
	_refresh_labels()
	if is_map_open and _map_canvas != null:
		_map_canvas.queue_redraw()


func _load_icons() -> void:
	for key: StringName in ICON_PATHS.keys():
		var path: String = str(ICON_PATHS[key])
		if ResourceLoader.exists(path):
			var tex: Texture2D = load(path) as Texture2D
			if tex != null:
				_icon_textures[key] = tex


func _init_default_pois() -> void:
	discovered_pois.clear()
	for poi_id: StringName in PoiCatalog.ALL_IDS:
		var def: Dictionary = PoiCatalog.DEFINITIONS[poi_id]
		if bool(def.get("discovered_by_default", false)):
			var xz: Vector2 = def["xz"]
			discovered_pois[poi_id] = {
				"name": str(def.get("display_name", String(poi_id))),
				"icon_kind": def.get("icon_kind", &"camp"),
				"xz": xz,
			}


func _init_fog_and_base_map() -> void:
	_fog_mask.resize(FOG_GRID_SIZE * FOG_GRID_SIZE)
	_fog_mask.fill(0)
	revealed_cell_count = 0

	var seed_val: int = DeterministicRng.get_master_seed() if DeterministicRng != null else 472026
	var noise: FastNoiseLite = ReserveLayout.make_terrain_noise(seed_val)
	var step_m: float = ReserveLayout.WORLD_SIZE_M / float(MAP_TEX_SIZE)
	var pixels := PackedByteArray()
	pixels.resize(MAP_TEX_SIZE * MAP_TEX_SIZE * 4)

	for pz: int in range(MAP_TEX_SIZE):
		var wz: float = -ReserveLayout.WORLD_HALF_EXTENT_M + (float(pz) + 0.5) * step_m
		for px: int in range(MAP_TEX_SIZE):
			var wx: float = -ReserveLayout.WORLD_HALF_EXTENT_M + (float(px) + 0.5) * step_m
			var h: float = ReserveLayout.sample_raw_elevation(wx, wz, noise)
			var col: Color = _topographic_color_for_sample(wx, wz, h)
			var off: int = (pz * MAP_TEX_SIZE + px) * 4
			pixels[off] = clampi(int(col.r * 255.0), 0, 255)
			pixels[off + 1] = clampi(int(col.g * 255.0), 0, 255)
			pixels[off + 2] = clampi(int(col.b * 255.0), 0, 255)
			pixels[off + 3] = 255

	_base_image = Image.create_from_data(MAP_TEX_SIZE, MAP_TEX_SIZE, false, Image.FORMAT_RGBA8, pixels)
	_composite_image = _base_image.duplicate() as Image
	_map_texture = ImageTexture.create_from_image(_composite_image)
	reveal_at_world_position(Vector3.ZERO, DEFAULT_REVEAL_RADIUS_M)
	_refresh_composite_texture()


func _topographic_color_for_sample(wx: float, wz: float, h: float) -> Color:
	if h <= ReserveLayout.WATER_LEVEL_Y:
		return Color(0.082, 0.165, 0.184, 1.0)
	if ReserveLayout.get_trail_distance(wx, wz) < 12.0:
		return Color(0.310, 0.295, 0.255, 1.0)
	var elev_t: float = clampf((h - 14.0) / 145.0, 0.0, 1.0)
	var base: Color = Color(0.125, 0.165, 0.137, 1.0).lerp(Color(0.290, 0.310, 0.298, 1.0), elev_t)
	var contour: float = fmod(maxf(h, 0.0), 16.0)
	if contour < 1.35:
		base = base.lightened(0.10)
	return base


func _refresh_composite_texture() -> void:
	if _base_image == null or _map_texture == null:
		return
	var src: PackedByteArray = _base_image.get_data()
	var dst: PackedByteArray = src.duplicate()
	var scale_div: int = MAP_TEX_SIZE / FOG_GRID_SIZE

	for pz: int in range(MAP_TEX_SIZE):
		var gz: int = mini(FOG_GRID_SIZE - 1, pz / scale_div)
		var row_f: int = gz * FOG_GRID_SIZE
		var row_p: int = pz * MAP_TEX_SIZE
		for px: int in range(MAP_TEX_SIZE):
			var gx: int = mini(FOG_GRID_SIZE - 1, px / scale_div)
			if _fog_mask[row_f + gx] == 0:
				var off: int = (row_p + px) * 4
				dst[off] = int(lerpf(float(dst[off]), COLOR_FOG_VEIL.r * 255.0, 0.86))
				dst[off + 1] = int(lerpf(float(dst[off + 1]), COLOR_FOG_VEIL.g * 255.0, 0.86))
				dst[off + 2] = int(lerpf(float(dst[off + 2]), COLOR_FOG_VEIL.b * 255.0, 0.86))

	_composite_image.set_data(MAP_TEX_SIZE, MAP_TEX_SIZE, false, Image.FORMAT_RGBA8, dst)
	_map_texture.update(_composite_image)


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560.0, 628.0)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)

	var title := Label.new()
	title.theme_type_variation = &"HeadingLabel"
	title.text = "Reserve field map"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	_biome_label = Label.new()
	_biome_label.text = current_biome_label
	_biome_label.add_theme_color_override("font_color", COLOR_TEXT_SECONDARY)
	header.add_child(_biome_label)

	var keycap := PanelContainer.new()
	keycap.theme_type_variation = &"KeycapPanel"
	var key_lbl := Label.new()
	key_lbl.theme_type_variation = &"MonoLabel"
	key_lbl.text = "M"
	keycap.add_child(key_lbl)
	header.add_child(keycap)

	_map_canvas = Control.new()
	_map_canvas.name = "MapViewportCanvas"
	_map_canvas.custom_minimum_size = Vector2(520.0, 520.0)
	_map_canvas.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_map_canvas.draw.connect(_on_draw_map_canvas)
	vbox.add_child(_map_canvas)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	vbox.add_child(footer)

	_coords_label = Label.new()
	_coords_label.theme_type_variation = &"MonoLabel"
	_coords_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_coords_label.add_theme_color_override("font_color", COLOR_TEXT_PRIMARY)
	footer.add_child(_coords_label)

	_summary_label = Label.new()
	_summary_label.theme_type_variation = &"MonoLabel"
	_summary_label.add_theme_color_override("font_color", COLOR_TEXT_SECONDARY)
	footer.add_child(_summary_label)
	_refresh_labels()


func _on_draw_map_canvas() -> void:
	if _map_canvas == null or _map_texture == null:
		return
	var rect := Rect2(Vector2.ZERO, _map_canvas.size)
	_map_canvas.draw_texture_rect(_map_texture, rect, false)
	_map_canvas.draw_rect(rect, Color(0.902, 0.918, 0.906, 0.14), false, 1.0)

	# Draw discovered POI markers
	for poi_id: StringName in discovered_pois.keys():
		var info: Dictionary = discovered_pois[poi_id]
		var xz: Vector2 = info["xz"]
		var uv: Vector2 = _world_xz_to_canvas(xz, rect.size)
		var ikind: StringName = info["icon_kind"]
		var itex: Texture2D = _icon_textures.get(ikind) as Texture2D
		if itex != null:
			var irec := Rect2(uv - Vector2(10.0, 18.0), Vector2(20.0, 20.0))
			_map_canvas.draw_texture_rect(itex, irec, false, COLOR_TEXT_PRIMARY)
		else:
			_map_canvas.draw_circle(uv, 4.0, COLOR_TEXT_PRIMARY)

	# Draw rotated live player cursor in single warm amber accent (#D69A43)
	var p_uv: Vector2 = _world_xz_to_canvas(Vector2(_player_world_pos.x, _player_world_pos.z), rect.size)
	var p_tex: Texture2D = _icon_textures.get(&"player") as Texture2D
	var yaw_rad: float = deg_to_rad(_player_yaw_deg)
	_map_canvas.draw_set_transform(p_uv, yaw_rad, Vector2.ONE)
	if p_tex != null:
		_map_canvas.draw_texture_rect(p_tex, Rect2(Vector2(-11.0, -11.0), Vector2(22.0, 22.0)), false, COLOR_ACCENT_AMBER)
	else:
		_map_canvas.draw_circle(Vector2.ZERO, 5.0, COLOR_ACCENT_AMBER)
	_map_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _world_xz_to_canvas(xz: Vector2, canvas_size: Vector2) -> Vector2:
	var nx: float = clampf((xz.x + ReserveLayout.WORLD_HALF_EXTENT_M) / ReserveLayout.WORLD_SIZE_M, 0.0, 1.0)
	var nz: float = clampf((xz.y + ReserveLayout.WORLD_HALF_EXTENT_M) / ReserveLayout.WORLD_SIZE_M, 0.0, 1.0)
	return Vector2(nx * canvas_size.x, nz * canvas_size.y)


func _refresh_labels() -> void:
	if _coords_label != null:
		_coords_label.text = "X %+05d m · Z %+05d m · EL %+04d m" % [
			int(roundf(_player_world_pos.x)),
			int(roundf(_player_world_pos.z)),
			int(roundf(_player_world_pos.y)),
		]
	if _summary_label != null:
		var pct: float = get_exploration_ratio() * 100.0
		_summary_label.text = "Explored %4.1f%% · POIs %d/%d" % [
			pct, discovered_pois.size(), PoiCatalog.ALL_IDS.size()
		]
	if _biome_label != null:
		_biome_label.text = current_biome_label


func _connect_signals() -> void:
	Signals.player_heading_changed.connect(_on_player_heading_changed)
	Signals.region_entered.connect(_on_region_entered)
	Signals.poi_discovered.connect(_on_poi_discovered)


func _disconnect_signals() -> void:
	if Signals.player_heading_changed.is_connected(_on_player_heading_changed):
		Signals.player_heading_changed.disconnect(_on_player_heading_changed)
	if Signals.region_entered.is_connected(_on_region_entered):
		Signals.region_entered.disconnect(_on_region_entered)
	if Signals.poi_discovered.is_connected(_on_poi_discovered):
		Signals.poi_discovered.disconnect(_on_poi_discovered)


func _on_player_heading_changed(yaw_deg: float, world_pos: Vector3) -> void:
	_player_yaw_deg = yaw_deg
	var moved_m: float = Vector2(_player_world_pos.x, _player_world_pos.z).distance_to(Vector2(world_pos.x, world_pos.z))
	_player_world_pos = world_pos
	if moved_m >= 12.0:
		reveal_at_world_position(world_pos, DEFAULT_REVEAL_RADIUS_M)
	else:
		_refresh_labels()
	if is_map_open and _map_canvas != null:
		_map_canvas.queue_redraw()


func _on_region_entered(region_id: StringName, _world_pos: Vector3) -> void:
	current_biome_label = ReserveLayout.get_biome_display_name(region_id)
	_refresh_labels()


func _on_poi_discovered(
	poi_id: StringName,
	display_name: String,
	icon_kind: StringName,
	world_pos: Vector3
) -> void:
	discovered_pois[poi_id] = {
		"name": display_name,
		"icon_kind": icon_kind,
		"xz": Vector2(world_pos.x, world_pos.z),
	}
	_refresh_labels()
	if is_map_open and _map_canvas != null:
		_map_canvas.queue_redraw()
