class_name PoiCatalog
extends RefCounted
## Pure primitive catalog of hand-authored Points of Interest across the 4 km x 4 km
## reserve (PLAN.md §22). Kept free of static Object/Resource references so headless
## exit leaks zero RIDs or RefCounted instances.

const ALL_IDS: Array[StringName] = [
	&"ranger_camp",
	&"tower_nw",
	&"tower_se",
	&"ranger_station_n",
	&"lakeshore_blind",
	&"marsh_boardwalk",
	&"river_ford",
	&"hidden_glade",
	&"eagle_aerie_cliff",
]

const DEFINITIONS: Dictionary = {
	&"ranger_camp": {
		"display_name": "Central Ranger Camp",
		"icon_kind": &"camp",
		"biome_id": &"mixed_woodland",
		"xz": Vector2(0.0, 0.0),
		"pad_radius_m": 26.0,
		"discover_radius_m": 48.0,
		"discovered_by_default": true,
		"model_key": &"ranger_camp_cabin",
		"yaw_deg": 180.0,
	},
	&"tower_nw": {
		"display_name": "Alpine Ridge Watchtower",
		"icon_kind": &"tower",
		"biome_id": &"mountain_cliff",
		"xz": Vector2(-1180.0, -1120.0),
		"pad_radius_m": 16.0,
		"discover_radius_m": 58.0,
		"discovered_by_default": false,
		"model_key": &"observation_tower",
		"yaw_deg": 135.0,
	},
	&"tower_se": {
		"display_name": "South Overlook Watchtower",
		"icon_kind": &"overlook",
		"biome_id": &"rolling_hills",
		"xz": Vector2(520.0, 1180.0),
		"pad_radius_m": 18.0,
		"discover_radius_m": 58.0,
		"discovered_by_default": false,
		"model_key": &"observation_tower",
		"yaw_deg": -35.0,
	},
	&"ranger_station_n": {
		"display_name": "North Pine Ranger Outpost",
		"icon_kind": &"camp",
		"biome_id": &"dense_forest",
		"xz": Vector2(80.0, -1480.0),
		"pad_radius_m": 18.0,
		"discover_radius_m": 46.0,
		"discovered_by_default": false,
		"model_key": &"ranger_station_cabin",
		"yaw_deg": 0.0,
	},
	&"lakeshore_blind": {
		"display_name": "Mirror Lake Photography Blind",
		"icon_kind": &"blind",
		"biome_id": &"wetland_lake",
		"xz": Vector2(790.0, -980.0),
		"pad_radius_m": 14.0,
		"discover_radius_m": 42.0,
		"discovered_by_default": false,
		"model_key": &"lakeshore_blind",
		"yaw_deg": 90.0,
	},
	&"marsh_boardwalk": {
		"display_name": "Southwest Reedbed Boardwalk",
		"icon_kind": &"blind",
		"biome_id": &"marsh_reedbeds",
		"xz": Vector2(-1080.0, 1060.0),
		"pad_radius_m": 18.0,
		"discover_radius_m": 46.0,
		"discovered_by_default": false,
		"model_key": &"timber_boardwalk",
		"yaw_deg": 32.0,
	},
	&"river_ford": {
		"display_name": "East Valley Gravel Ford",
		"icon_kind": &"overlook",
		"biome_id": &"river_valley",
		"xz": Vector2(1045.0, 120.0),
		"pad_radius_m": 12.0,
		"discover_radius_m": 42.0,
		"discovered_by_default": false,
		"model_key": &"ford_marker",
		"yaw_deg": 0.0,
	},
	&"hidden_glade": {
		"display_name": "Secluded Old-Growth Glade",
		"icon_kind": &"overlook",
		"biome_id": &"dense_forest",
		"xz": Vector2(-860.0, -780.0),
		"pad_radius_m": 20.0,
		"discover_radius_m": 36.0,
		"discovered_by_default": false,
		"model_key": &"hidden_glade",
		"yaw_deg": 0.0,
	},
	&"eagle_aerie_cliff": {
		"display_name": "Eagle Aerie Granite Crag",
		"icon_kind": &"overlook",
		"biome_id": &"remote_cliff",
		"xz": Vector2(1520.0, 1520.0),
		"pad_radius_m": 22.0,
		"discover_radius_m": 68.0,
		"discovered_by_default": false,
		"model_key": &"nordic_cliff",
		"yaw_deg": -135.0,
	},
}


static func get_definition(poi_id: StringName) -> Dictionary:
	if DEFINITIONS.has(poi_id):
		return DEFINITIONS[poi_id]
	return {}


static func has_poi(poi_id: StringName) -> bool:
	return DEFINITIONS.has(poi_id)


## Stage 8: "Near <landmark>" label for save cards / pause status (pure).
static func nearest_display_name(world_xz: Vector2) -> String:
	var best_name: String = "The Reserve"
	var best_d: float = INF
	for pid: StringName in ALL_IDS:
		var def: Dictionary = DEFINITIONS[pid]
		var d: float = world_xz.distance_to(def["xz"] as Vector2)
		if d < best_d:
			best_d = d
			best_name = str(def["display_name"])
	if best_d > 450.0:
		return "Near %s" % best_name
	return best_name
