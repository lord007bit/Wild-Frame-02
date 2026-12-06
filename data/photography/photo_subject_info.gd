class_name PhotoSubjectInfo
extends Resource
## Framed wildlife/landmark subject ground-truth metadata captured at shutter
## release (`res://data/photography/`, PLAN.md §5.3, §5.4, §21.3).

@export var has_subject: bool = false
@export var species_id: StringName = &""
@export var common_name: String = ""
@export var behavior_tag: StringName = &""
@export var alert_state: StringName = &"calm"
@export var distance_m: float = 0.0
@export var subject_speed_mps: float = 0.0
@export var screen_velocity_dir: Vector2 = Vector2(1.0, 0.0)
@export var bbox_norm: Rect2 = Rect2(0.0, 0.0, 0.0, 0.0)
@export var centroid_norm: Vector2 = Vector2(0.5, 0.5)
@export var is_occluded: bool = false
@export var visible_fraction: float = 0.0
@export var eye_level_score: float = 0.5
@export var rarity_weight: float = 1.0
@export var comfort_distance_m: float = 35.0
@export var was_spooked: bool = false
@export var coat_color: Color = Color(0.55, 0.36, 0.21, 1.0)
@export var secondary_color: Color = Color(0.87, 0.83, 0.74, 1.0)


func to_dict() -> Dictionary:
	return {
		"has_subject": has_subject,
		"species_id": String(species_id),
		"common_name": common_name,
		"behavior_tag": String(behavior_tag),
		"alert_state": String(alert_state),
		"distance_m": snappedf(distance_m, 0.01),
		"subject_speed_mps": snappedf(subject_speed_mps, 0.01),
		"bbox_norm": [bbox_norm.position.x, bbox_norm.position.y, bbox_norm.size.x, bbox_norm.size.y],
		"centroid_norm": [centroid_norm.x, centroid_norm.y],
		"is_occluded": is_occluded,
		"visible_fraction": snappedf(visible_fraction, 0.01),
		"eye_level_score": snappedf(eye_level_score, 0.01),
		"rarity_weight": snappedf(rarity_weight, 0.01),
		"comfort_distance_m": snappedf(comfort_distance_m, 0.01),
		"was_spooked": was_spooked,
	}


static func from_dict(d: Dictionary) -> PhotoSubjectInfo:
	var info := PhotoSubjectInfo.new()
	info.has_subject = bool(d.get("has_subject", false))
	info.species_id = StringName(str(d.get("species_id", "")))
	info.common_name = str(d.get("common_name", ""))
	info.behavior_tag = StringName(str(d.get("behavior_tag", "")))
	info.alert_state = StringName(str(d.get("alert_state", "calm")))
	info.distance_m = float(d.get("distance_m", 0.0))
	info.subject_speed_mps = float(d.get("subject_speed_mps", 0.0))
	var bb: Array = d.get("bbox_norm", [0.0, 0.0, 0.0, 0.0]) as Array
	if bb.size() == 4:
		info.bbox_norm = Rect2(float(bb[0]), float(bb[1]), float(bb[2]), float(bb[3]))
	var cn: Array = d.get("centroid_norm", [0.5, 0.5]) as Array
	if cn.size() == 2:
		info.centroid_norm = Vector2(float(cn[0]), float(cn[1]))
	info.is_occluded = bool(d.get("is_occluded", false))
	info.visible_fraction = float(d.get("visible_fraction", 0.0))
	info.eye_level_score = float(d.get("eye_level_score", 0.5))
	info.rarity_weight = float(d.get("rarity_weight", 1.0))
	info.comfort_distance_m = float(d.get("comfort_distance_m", 35.0))
	info.was_spooked = bool(d.get("was_spooked", false))
	return info
