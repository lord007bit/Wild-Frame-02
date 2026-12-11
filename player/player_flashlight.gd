class_name PlayerFlashlight
extends SpotLight3D
## Head torch on `toggle_flashlight` (R). A warm, soft-edged spot parented to the eye
## camera with slight lag so it sways naturally; shadows only on High+ presets.
## Wildlife notice a lit torch: while on, a faint visual-noise ping is emitted.

const ON_ENERGY: float = 2.6
const FADE_PER_SEC: float = 9.0
const NOISE_INTERVAL_SEC: float = 1.5

var is_on: bool = false
var _noise_accum: float = 0.0


func _ready() -> void:
	name = "Flashlight"
	light_color = Color(1.0, 0.93, 0.82)
	light_energy = 0.0
	spot_range = 38.0
	spot_angle = 26.0
	spot_angle_attenuation = 0.85
	spot_attenuation = 1.15
	light_specular = 0.35
	light_volumetric_fog_energy = 0.4
	position = Vector3(0.12, -0.12, 0.05)
	shadow_enabled = false
	visible = false


func toggle() -> void:
	set_on(not is_on)


func set_on(on: bool) -> void:
	if on == is_on:
		return
	is_on = on
	shadow_enabled = on and int(AppConfig.quality_preset) >= int(AppConfig.QualityPreset.HIGH)
	if on:
		visible = true
	Signals.flashlight_toggled.emit(on)
	Signals.ui_feedback_requested.emit(&"tick")


func tick(delta: float, world_pos: Vector3) -> void:
	var target: float = ON_ENERGY if is_on else 0.0
	light_energy = move_toward(light_energy, target, FADE_PER_SEC * delta)
	if not is_on and light_energy <= 0.001:
		visible = false
	if is_on:
		_noise_accum += delta
		if _noise_accum >= NOISE_INTERVAL_SEC:
			_noise_accum = 0.0
			Signals.noise_emitted.emit(world_pos, 0.05, &"flashlight")
