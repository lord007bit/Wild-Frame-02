class_name SpeciesCatalog
extends RefCounted
## Pure primitive registry + `SpeciesResource` builder for all 18 rigged reserve
## species: the 10 Stage 6 hero species (`SPECS`) plus 8 Stage 7 additions
## (`SpeciesSpecsStage7.SPECS`: kingfisher, eagle-owl, robin, red squirrel, otter,
## badger, common frog, great spotted woodpecker), merged via `get_spec()`
## (`res://data/wildlife/`, PLAN.md §7.1, §8.3, §13 Stage 6–7, §22, §23).
## Zero static Object/Resource caches so headless shutdown never leaks.

const SPECIES_ROE_DEER: StringName = &"roe_deer"
const SPECIES_RED_DEER: StringName = &"red_deer"
const SPECIES_RED_FOX: StringName = &"red_fox"
const SPECIES_EURASIAN_LYNX: StringName = &"eurasian_lynx"
const SPECIES_EURASIAN_MOOSE: StringName = &"eurasian_moose"
const SPECIES_EUROPEAN_HARE: StringName = &"european_hare"
const SPECIES_GREY_HERON: StringName = &"grey_heron"
const SPECIES_WILD_BOAR: StringName = &"wild_boar"
const SPECIES_MALLARD: StringName = &"mallard"
const SPECIES_WHITE_TAILED_EAGLE: StringName = &"white_tailed_eagle"
const SPECIES_COMMON_KINGFISHER: StringName = &"common_kingfisher"
const SPECIES_EURASIAN_EAGLE_OWL: StringName = &"eurasian_eagle_owl"
const SPECIES_EUROPEAN_ROBIN: StringName = &"european_robin"
const SPECIES_RED_SQUIRREL: StringName = &"red_squirrel"
const SPECIES_EURASIAN_OTTER: StringName = &"eurasian_otter"
const SPECIES_EUROPEAN_BADGER: StringName = &"european_badger"
const SPECIES_COMMON_FROG: StringName = &"common_frog"
const SPECIES_GREAT_SPOTTED_WOODPECKER: StringName = &"great_spotted_woodpecker"

const ALL_STAGE3_IDS: Array[StringName] = [
	SPECIES_ROE_DEER,
	SPECIES_RED_FOX,
	SPECIES_EUROPEAN_HARE,
	SPECIES_GREY_HERON,
]

const ALL_SPECIES_IDS: Array[StringName] = [
	SPECIES_ROE_DEER,
	SPECIES_RED_DEER,
	SPECIES_RED_FOX,
	SPECIES_EURASIAN_LYNX,
	SPECIES_EURASIAN_MOOSE,
	SPECIES_EUROPEAN_HARE,
	SPECIES_GREY_HERON,
	SPECIES_WILD_BOAR,
	SPECIES_MALLARD,
	SPECIES_WHITE_TAILED_EAGLE,
	SPECIES_COMMON_KINGFISHER,
	SPECIES_EURASIAN_EAGLE_OWL,
	SPECIES_EUROPEAN_ROBIN,
	SPECIES_RED_SQUIRREL,
	SPECIES_EURASIAN_OTTER,
	SPECIES_EUROPEAN_BADGER,
	SPECIES_COMMON_FROG,
	SPECIES_GREAT_SPOTTED_WOODPECKER,
]

const RIGGED_GLB_SPECIES_IDS: Array[StringName] = [
	SPECIES_ROE_DEER,
	SPECIES_RED_DEER,
	SPECIES_RED_FOX,
	SPECIES_EURASIAN_LYNX,
	SPECIES_EURASIAN_MOOSE,
	SPECIES_EUROPEAN_HARE,
	SPECIES_GREY_HERON,
	SPECIES_WILD_BOAR,
	SPECIES_MALLARD,
	SPECIES_WHITE_TAILED_EAGLE,
	SPECIES_COMMON_KINGFISHER,
	SPECIES_EURASIAN_EAGLE_OWL,
	SPECIES_EUROPEAN_ROBIN,
	SPECIES_RED_SQUIRREL,
	SPECIES_EURASIAN_OTTER,
	SPECIES_EUROPEAN_BADGER,
	SPECIES_COMMON_FROG,
	SPECIES_GREAT_SPOTTED_WOODPECKER,
]

const STAGE7_SPECIES_IDS: Array[StringName] = [
	SPECIES_COMMON_KINGFISHER,
	SPECIES_EURASIAN_EAGLE_OWL,
	SPECIES_EUROPEAN_ROBIN,
	SPECIES_RED_SQUIRREL,
	SPECIES_EURASIAN_OTTER,
	SPECIES_EUROPEAN_BADGER,
	SPECIES_COMMON_FROG,
	SPECIES_GREAT_SPOTTED_WOODPECKER,
]

## Species that take to the air (flight altitude, wingbeat SFX, flee takeoff).
const AVIAN_SPECIES_IDS: Array[StringName] = [
	SPECIES_GREY_HERON,
	SPECIES_MALLARD,
	SPECIES_WHITE_TAILED_EAGLE,
	SPECIES_COMMON_KINGFISHER,
	SPECIES_EURASIAN_EAGLE_OWL,
	SPECIES_EUROPEAN_ROBIN,
	SPECIES_GREAT_SPOTTED_WOODPECKER,
]

## Species that float/swim at the waterline instead of being pushed out of water.
const SWIMMING_SPECIES_IDS: Array[StringName] = [SPECIES_MALLARD, SPECIES_EURASIAN_OTTER]

## Species whose activity rises (or holds) in rain.
const RAIN_TOLERANT_IDS: Array[StringName] = [
	SPECIES_MALLARD,
	SPECIES_GREY_HERON,
	SPECIES_COMMON_KINGFISHER,
	SPECIES_EURASIAN_OTTER,
	SPECIES_COMMON_FROG,
]

## Cruise altitude (m above ground) while airborne; default 4.2 m.
const FLIGHT_ALTITUDE_M: Dictionary = {
	&"white_tailed_eagle": 14.0,
	&"eurasian_eagle_owl": 7.5,
	&"common_kingfisher": 1.6,
	&"european_robin": 2.6,
	&"great_spotted_woodpecker": 5.5,
}

const SPECS: Dictionary = {
	&"roe_deer": {
		"common_name": "Roe Deer",
		"scientific_name": "Capreolus capreolus",
		"diet_type": &"grazer",
		"order": "Artiodactyla",
		"family": "Cervidae",
		"status": "Least Concern (IUCN)",
		"hours": "Crepuscular · Peak dawn (05:00–08:30) & dusk (17:30–21:00)",
		"track": "Narrow cloven heart-shaped hoofprint (4.5 cm); dark cylindrical pellets.",
		"notes": "Nimble woodland browser with a bright white caudal rump patch and short three-tined pearled antlers.",
		"credits": 45,
		"has_glb": true,
		"body_length_m": 1.22,
		"shoulder_height_m": 0.78,
		"primary_color": Color(0.55, 0.36, 0.21, 1.0),
		"secondary_color": Color(0.87, 0.83, 0.74, 1.0),
		"walk_speed_mps": 1.65,
		"trot_speed_mps": 3.8,
		"flee_speed_mps": 9.6,
		"turn_rate_rad": 4.4,
		"zig_zag_flee": false,
		"biomes": [&"mixed_woodland", &"dense_forest", &"grassland", &"rolling_hills"],
		"is_herding": true,
		"is_flocking": false,
		"water_affinity": 0.50,
		"group_min": 2,
		"group_max": 4,
		"home_radius_m": 68.0,
		"rarity": 1.0,
		"dawn": 1.0,
		"day": 0.58,
		"dusk": 1.0,
		"night": 0.36,
		"sight_range_m": 62.0,
		"sight_fov_deg": 240.0,
		"hearing": 1.12,
		"scent_range_m": 52.0,
		"curiosity": 0.24,
		"comfort_m": 36.0,
		"curious_th": 0.20,
		"suspicious_th": 0.38,
		"alert_th": 0.60,
		"flee_th": 0.80,
	},
	&"red_deer": {
		"common_name": "European Red Deer",
		"scientific_name": "Cervus elaphus",
		"diet_type": &"grazer",
		"order": "Artiodactyla",
		"family": "Cervidae",
		"status": "Least Concern (IUCN)",
		"hours": "Crepuscular & early morning · Peak dawn (05:00–09:00) & dusk (17:00–20:30)",
		"track": "Broad parallel cloven hoofprint (8.5 cm) with deep heel cushion; frayed sapling antler rubs.",
		"notes": "Regal royal-antlered stag with a thick dark neck mane; grazes open upland meadows before retreating to timber.",
		"credits": 65,
		"has_glb": true,
		"body_length_m": 1.92,
		"shoulder_height_m": 1.32,
		"primary_color": Color(0.50, 0.31, 0.18, 1.0),
		"secondary_color": Color(0.79, 0.72, 0.60, 1.0),
		"walk_speed_mps": 1.75,
		"trot_speed_mps": 4.2,
		"flee_speed_mps": 10.4,
		"turn_rate_rad": 3.8,
		"zig_zag_flee": false,
		"biomes": [&"rolling_hills", &"mixed_woodland", &"grassland", &"dense_forest"],
		"is_herding": true,
		"is_flocking": false,
		"water_affinity": 0.55,
		"group_min": 2,
		"group_max": 5,
		"home_radius_m": 85.0,
		"rarity": 0.72,
		"dawn": 1.0,
		"day": 0.52,
		"dusk": 0.98,
		"night": 0.40,
		"sight_range_m": 68.0,
		"sight_fov_deg": 245.0,
		"hearing": 1.18,
		"scent_range_m": 60.0,
		"curiosity": 0.22,
		"comfort_m": 42.0,
		"curious_th": 0.20,
		"suspicious_th": 0.38,
		"alert_th": 0.58,
		"flee_th": 0.78,
	},
	&"red_fox": {
		"common_name": "Red Fox",
		"scientific_name": "Vulpes vulpes",
		"diet_type": &"omnivore_predator",
		"order": "Carnivora",
		"family": "Canidae",
		"status": "Least Concern (IUCN)",
		"hours": "Nocturnal & crepuscular · Peak dusk (18:00–23:30) & pre-dawn (04:00–07:00)",
		"track": "Neat linear four-pad oval print with fine claw marks (5.0 cm); twisted berry/hair scat on trail stones.",
		"notes": "Inquisitive predator with acute high-frequency hearing for meadow voles; often pauses to inspect soft squeaks.",
		"credits": 60,
		"has_glb": true,
		"body_length_m": 0.74,
		"shoulder_height_m": 0.42,
		"primary_color": Color(0.68, 0.30, 0.13, 1.0),
		"secondary_color": Color(0.92, 0.90, 0.86, 1.0),
		"walk_speed_mps": 1.85,
		"trot_speed_mps": 4.1,
		"flee_speed_mps": 8.9,
		"turn_rate_rad": 5.6,
		"zig_zag_flee": false,
		"biomes": [&"dense_forest", &"grassland", &"mixed_woodland"],
		"is_herding": false,
		"is_flocking": false,
		"water_affinity": 0.35,
		"group_min": 1,
		"group_max": 1,
		"home_radius_m": 82.0,
		"rarity": 0.75,
		"dawn": 0.94,
		"day": 0.36,
		"dusk": 0.98,
		"night": 0.90,
		"sight_range_m": 54.0,
		"sight_fov_deg": 200.0,
		"hearing": 1.32,
		"scent_range_m": 58.0,
		"curiosity": 0.82,
		"comfort_m": 28.0,
		"curious_th": 0.16,
		"suspicious_th": 0.44,
		"alert_th": 0.66,
		"flee_th": 0.85,
	},
	&"eurasian_lynx": {
		"common_name": "Eurasian Lynx",
		"scientific_name": "Lynx lynx",
		"diet_type": &"omnivore_predator",
		"order": "Carnivora",
		"family": "Felidae",
		"status": "Least Concern · Regionally Protected",
		"hours": "Twilight & nocturnal · Peak dusk (18:30–22:00) & dawn (04:30–07:30)",
		"track": "Asymmetric round four-toe pad print with retracted claws (7.5 cm) along rocky game trails.",
		"notes": "Elusive tufted-eared forest felid haunting old-growth timber and granite crags; demands silent downwind blind patience.",
		"credits": 110,
		"has_glb": true,
		"body_length_m": 1.12,
		"shoulder_height_m": 0.68,
		"primary_color": Color(0.64, 0.49, 0.35, 1.0),
		"secondary_color": Color(0.86, 0.83, 0.78, 1.0),
		"walk_speed_mps": 1.70,
		"trot_speed_mps": 4.4,
		"flee_speed_mps": 10.8,
		"turn_rate_rad": 5.8,
		"zig_zag_flee": false,
		"biomes": [&"dense_forest", &"mountain_cliff", &"remote_cliff", &"mixed_woodland"],
		"is_herding": false,
		"is_flocking": false,
		"water_affinity": 0.28,
		"group_min": 1,
		"group_max": 1,
		"home_radius_m": 96.0,
		"rarity": 0.36,
		"dawn": 0.92,
		"day": 0.24,
		"dusk": 0.96,
		"night": 0.88,
		"sight_range_m": 72.0,
		"sight_fov_deg": 210.0,
		"hearing": 1.48,
		"scent_range_m": 54.0,
		"curiosity": 0.58,
		"comfort_m": 44.0,
		"curious_th": 0.18,
		"suspicious_th": 0.36,
		"alert_th": 0.56,
		"flee_th": 0.75,
	},
	&"eurasian_moose": {
		"common_name": "Eurasian Moose",
		"scientific_name": "Alces alces",
		"diet_type": &"grazer",
		"order": "Artiodactyla",
		"family": "Cervidae",
		"status": "Least Concern (IUCN)",
		"hours": "Crepuscular & cool daylight · Peak dawn (05:00–09:30) & late afternoon (16:00–20:00)",
		"track": "Massive splayed cloven print (14.5 cm) with deep dewclaw impressions in marsh mud; woody browse pellets.",
		"notes": "Towering palmate-antlered bull with a pendulous bell; wades reed-lined marshes and river valleys for aquatic macrophytes.",
		"credits": 90,
		"has_glb": true,
		"body_length_m": 2.58,
		"shoulder_height_m": 1.92,
		"primary_color": Color(0.32, 0.23, 0.16, 1.0),
		"secondary_color": Color(0.68, 0.62, 0.54, 1.0),
		"walk_speed_mps": 1.55,
		"trot_speed_mps": 3.9,
		"flee_speed_mps": 9.2,
		"turn_rate_rad": 3.1,
		"zig_zag_flee": false,
		"biomes": [&"marsh_reedbeds", &"river_valley", &"dense_forest"],
		"is_herding": false,
		"is_flocking": false,
		"water_affinity": 0.82,
		"group_min": 1,
		"group_max": 2,
		"home_radius_m": 78.0,
		"rarity": 0.48,
		"dawn": 0.96,
		"day": 0.62,
		"dusk": 0.94,
		"night": 0.42,
		"sight_range_m": 56.0,
		"sight_fov_deg": 235.0,
		"hearing": 1.22,
		"scent_range_m": 66.0,
		"curiosity": 0.30,
		"comfort_m": 38.0,
		"curious_th": 0.22,
		"suspicious_th": 0.42,
		"alert_th": 0.64,
		"flee_th": 0.82,
	},
	&"european_hare": {
		"common_name": "European Hare",
		"scientific_name": "Lepus europaeus",
		"diet_type": &"browser_prey",
		"order": "Lagomorpha",
		"family": "Leporidae",
		"status": "Least Concern (IUCN)",
		"hours": "Crepuscular & nocturnal · Peak dusk (17:30–22:00) & dawn (05:00–08:00)",
		"track": "Paired elongated hind-foot bounds ahead of smaller staggered foreprints in soft meadow loam.",
		"notes": "Black-tipped long-eared grassland sprinter; freezes flat in tussock forms before erupting into high-speed zig-zag flight.",
		"credits": 50,
		"has_glb": true,
		"body_length_m": 0.54,
		"shoulder_height_m": 0.30,
		"primary_color": Color(0.52, 0.43, 0.30, 1.0),
		"secondary_color": Color(0.84, 0.81, 0.74, 1.0),
		"walk_speed_mps": 1.35,
		"trot_speed_mps": 4.2,
		"flee_speed_mps": 11.4,
		"turn_rate_rad": 7.2,
		"zig_zag_flee": true,
		"biomes": [&"grassland", &"rolling_hills", &"mixed_woodland"],
		"is_herding": false,
		"is_flocking": false,
		"water_affinity": 0.25,
		"group_min": 1,
		"group_max": 2,
		"home_radius_m": 46.0,
		"rarity": 0.95,
		"dawn": 0.96,
		"day": 0.30,
		"dusk": 0.98,
		"night": 0.82,
		"sight_range_m": 50.0,
		"sight_fov_deg": 300.0,
		"hearing": 1.38,
		"scent_range_m": 36.0,
		"curiosity": 0.14,
		"comfort_m": 30.0,
		"curious_th": 0.18,
		"suspicious_th": 0.34,
		"alert_th": 0.54,
		"flee_th": 0.72,
	},
	&"grey_heron": {
		"common_name": "Grey Heron",
		"scientific_name": "Ardea cinerea",
		"diet_type": &"wading_bird",
		"order": "Pelecaniformes",
		"family": "Ardeidae",
		"status": "Least Concern (IUCN)",
		"hours": "Diurnal & dawn · Peak morning (05:30–11:30) & late afternoon (15:00–19:00)",
		"track": "Large four-toed anisodactyl wading print (13 cm) etched in shallow lake-margin silt.",
		"notes": "Patient slate-winged shoreline stalker with a dagger bill; stands motionless in shallows before striking fish.",
		"credits": 55,
		"has_glb": true,
		"body_length_m": 0.86,
		"shoulder_height_m": 0.92,
		"primary_color": Color(0.46, 0.50, 0.55, 1.0),
		"secondary_color": Color(0.90, 0.91, 0.92, 1.0),
		"walk_speed_mps": 0.95,
		"trot_speed_mps": 3.4,
		"flee_speed_mps": 10.6,
		"turn_rate_rad": 4.0,
		"zig_zag_flee": false,
		"biomes": [&"wetland_lake", &"river_valley", &"marsh_reedbeds"],
		"is_herding": false,
		"is_flocking": true,
		"water_affinity": 0.95,
		"group_min": 2,
		"group_max": 5,
		"home_radius_m": 74.0,
		"rarity": 0.88,
		"dawn": 0.96,
		"day": 0.92,
		"dusk": 0.88,
		"night": 0.14,
		"sight_range_m": 68.0,
		"sight_fov_deg": 220.0,
		"hearing": 0.96,
		"scent_range_m": 14.0,
		"curiosity": 0.22,
		"comfort_m": 40.0,
		"curious_th": 0.22,
		"suspicious_th": 0.42,
		"alert_th": 0.62,
		"flee_th": 0.80,
	},
	&"wild_boar": {
		"common_name": "Wild Boar",
		"scientific_name": "Sus scrofa",
		"diet_type": &"omnivore_forager",
		"order": "Artiodactyla",
		"family": "Suidae",
		"status": "Least Concern (IUCN)",
		"hours": "Crepuscular & nocturnal · Peak dusk (18:00–23:00) & early dawn (04:30–07:30)",
		"track": "Rounded cloven print (6.8 cm) with wide lateral dewclaw marks and plowed rooting furrows in forest humus.",
		"notes": "Bristle-maned woodland sounder omnivore with upturned tusks; roots oak leaf-litter and wallows near marsh mud.",
		"credits": 65,
		"has_glb": true,
		"body_length_m": 1.56,
		"shoulder_height_m": 0.94,
		"primary_color": Color(0.24, 0.20, 0.17, 1.0),
		"secondary_color": Color(0.46, 0.40, 0.34, 1.0),
		"walk_speed_mps": 1.50,
		"trot_speed_mps": 4.1,
		"flee_speed_mps": 9.8,
		"turn_rate_rad": 4.8,
		"zig_zag_flee": false,
		"biomes": [&"dense_forest", &"mixed_woodland", &"marsh_reedbeds"],
		"is_herding": true,
		"is_flocking": false,
		"water_affinity": 0.58,
		"group_min": 2,
		"group_max": 5,
		"home_radius_m": 62.0,
		"rarity": 0.72,
		"dawn": 0.90,
		"day": 0.36,
		"dusk": 0.98,
		"night": 0.88,
		"sight_range_m": 38.0,
		"sight_fov_deg": 210.0,
		"hearing": 1.32,
		"scent_range_m": 74.0,
		"curiosity": 0.28,
		"comfort_m": 28.0,
		"curious_th": 0.22,
		"suspicious_th": 0.40,
		"alert_th": 0.60,
		"flee_th": 0.78,
	},
	&"mallard": {
		"common_name": "Mallard",
		"scientific_name": "Anas platyrhynchos",
		"diet_type": &"waterfowl",
		"order": "Anseriformes",
		"family": "Anatidae",
		"status": "Least Concern (IUCN)",
		"hours": "Diurnal & crepuscular · Peak dawn (05:30–10:30) & golden hour (16:30–20:00)",
		"track": "Palmate three-toed webbed print (6.0 cm) along muddy lake margins and reedbed channels.",
		"notes": "Iridescent bottle-green-headed dabbling drake and mottled hen; paddles calm coves and erupts in whistling flocks.",
		"credits": 45,
		"has_glb": true,
		"body_length_m": 0.62,
		"shoulder_height_m": 0.42,
		"primary_color": Color(0.18, 0.38, 0.28, 1.0),
		"secondary_color": Color(0.76, 0.73, 0.68, 1.0),
		"walk_speed_mps": 0.85,
		"trot_speed_mps": 2.1,
		"flee_speed_mps": 12.2,
		"turn_rate_rad": 5.2,
		"zig_zag_flee": false,
		"biomes": [&"wetland_lake", &"marsh_reedbeds", &"river_valley"],
		"is_herding": false,
		"is_flocking": true,
		"water_affinity": 0.96,
		"group_min": 3,
		"group_max": 6,
		"home_radius_m": 58.0,
		"rarity": 0.96,
		"dawn": 0.98,
		"day": 0.86,
		"dusk": 0.94,
		"night": 0.32,
		"sight_range_m": 54.0,
		"sight_fov_deg": 280.0,
		"hearing": 1.05,
		"scent_range_m": 12.0,
		"curiosity": 0.26,
		"comfort_m": 26.0,
		"curious_th": 0.24,
		"suspicious_th": 0.44,
		"alert_th": 0.64,
		"flee_th": 0.82,
	},
	&"white_tailed_eagle": {
		"common_name": "White-tailed Eagle",
		"scientific_name": "Haliaeetus albicilla",
		"diet_type": &"raptor",
		"order": "Accipitriformes",
		"family": "Accipitridae",
		"status": "Least Concern · Flagship Apex Raptor",
		"hours": "Diurnal thermal soarer · Peak mid-morning to afternoon (07:00–18:00)",
		"track": "Powerful four-talon raptor print (14 cm) with fish-scale castings below cliffside snags.",
		"notes": "Broad-winged sea and lake eagle with a heavy yellow hooked bill and wedge-shaped white tail; rides cliff thermals.",
		"credits": 125,
		"has_glb": true,
		"body_length_m": 0.94,
		"shoulder_height_m": 0.64,
		"primary_color": Color(0.34, 0.26, 0.19, 1.0),
		"secondary_color": Color(0.92, 0.90, 0.84, 1.0),
		"walk_speed_mps": 0.75,
		"trot_speed_mps": 6.8,
		"flee_speed_mps": 15.4,
		"turn_rate_rad": 3.4,
		"zig_zag_flee": false,
		"biomes": [&"remote_cliff", &"mountain_cliff", &"wetland_lake"],
		"is_herding": false,
		"is_flocking": false,
		"water_affinity": 0.72,
		"group_min": 1,
		"group_max": 2,
		"home_radius_m": 135.0,
		"rarity": 0.34,
		"dawn": 0.88,
		"day": 0.98,
		"dusk": 0.74,
		"night": 0.10,
		"sight_range_m": 96.0,
		"sight_fov_deg": 240.0,
		"hearing": 1.08,
		"scent_range_m": 10.0,
		"curiosity": 0.20,
		"comfort_m": 54.0,
		"curious_th": 0.20,
		"suspicious_th": 0.40,
		"alert_th": 0.60,
		"flee_th": 0.78,
	},
}


static func has_species(species_id: StringName) -> bool:
	return SPECS.has(species_id) or SpeciesSpecsStage7.SPECS.has(species_id)


static func get_spec(species_id: StringName) -> Dictionary:
	if SPECS.has(species_id):
		return SPECS[species_id] as Dictionary
	if SpeciesSpecsStage7.SPECS.has(species_id):
		return SpeciesSpecsStage7.SPECS[species_id] as Dictionary
	return SPECS[SPECIES_ROE_DEER] as Dictionary


static func is_avian(species_id: StringName) -> bool:
	return AVIAN_SPECIES_IDS.has(species_id)


static func is_swimmer(species_id: StringName) -> bool:
	return SWIMMING_SPECIES_IDS.has(species_id)


static func flight_altitude_m(species_id: StringName) -> float:
	return float(FLIGHT_ALTITUDE_M.get(species_id, 4.2))


static func create_species_resource(species_id: StringName) -> SpeciesResource:
	var key: StringName = species_id if has_species(species_id) else SPECIES_ROE_DEER
	var d: Dictionary = get_spec(key)
	var res := SpeciesResource.new()
	res.species_id = key
	res.common_name = str(d["common_name"])
	res.scientific_name = str(d["scientific_name"])
	res.diet_type = d["diet_type"] as StringName
	res.taxonomic_order = str(d.get("order", "Mammalia"))
	res.taxonomic_family = str(d.get("family", "Cervidae"))
	res.conservation_status = str(d.get("status", "Least Concern"))
	res.active_hours_summary = str(d.get("hours", "Crepuscular"))
	res.track_description = str(d.get("track", ""))
	res.field_notes = str(d.get("notes", ""))
	res.base_photo_credits = int(d.get("credits", 45))
	res.has_rigged_glb = bool(d.get("has_glb", false))
	res.body_length_m = float(d["body_length_m"])
	res.shoulder_height_m = float(d["shoulder_height_m"])
	res.primary_coat_color = d["primary_color"] as Color
	res.secondary_coat_color = d["secondary_color"] as Color
	res.walk_speed_mps = float(d["walk_speed_mps"])
	res.trot_speed_mps = float(d["trot_speed_mps"])
	res.flee_speed_mps = float(d["flee_speed_mps"])
	res.turn_rate_rad = float(d["turn_rate_rad"])
	res.zig_zag_flee = bool(d["zig_zag_flee"])

	var biomes: Array[StringName] = []
	for b: Variant in d["biomes"]:
		biomes.append(b as StringName)
	res.preferred_biomes = biomes

	res.is_herding = bool(d["is_herding"])
	res.is_flocking = bool(d["is_flocking"])
	res.water_affinity = float(d["water_affinity"])
	res.group_size_min = int(d["group_min"])
	res.group_size_max = int(d["group_max"])
	res.home_radius_m = float(d["home_radius_m"])
	res.rarity_weight = float(d["rarity"])
	res.dawn_activity = float(d["dawn"])
	res.day_activity = float(d["day"])
	res.dusk_activity = float(d["dusk"])
	res.night_activity = float(d["night"])
	res.sight_range_m = float(d["sight_range_m"])
	res.sight_fov_deg = float(d["sight_fov_deg"])
	res.hearing_sensitivity = float(d["hearing"])
	res.scent_range_m = float(d["scent_range_m"])
	res.curiosity = float(d["curiosity"])
	res.comfort_distance_m = float(d["comfort_m"])
	res.curious_threshold = float(d["curious_th"])
	res.suspicious_threshold = float(d["suspicious_th"])
	res.alert_threshold = float(d["alert_th"])
	res.flee_threshold = float(d["flee_th"])
	return res


static func pick_species_for_biome(biome_id: StringName, rng: RandomNumberGenerator) -> StringName:
	var candidates: Array[StringName] = []
	var weights: PackedFloat32Array = PackedFloat32Array()
	var total_w: float = 0.0
	for sp_id: StringName in ALL_SPECIES_IDS:
		var spec: Dictionary = get_spec(sp_id)
		var biomes: Array = spec["biomes"]
		if biomes.has(biome_id):
			var w: float = float(spec["rarity"])
			candidates.append(sp_id)
			weights.append(w)
			total_w += w
	if candidates.is_empty():
		return SPECIES_ROE_DEER
	var pick: float = rng.randf() * total_w
	var accum: float = 0.0
	for idx: int in range(candidates.size()):
		accum += weights[idx]
		if pick <= accum:
			return candidates[idx]
	return candidates[0]


static func weather_activity_modifier(
	species_id: StringName,
	weather_id: StringName,
	intensity: float
) -> float:
	var t: float = clampf(intensity, 0.0, 1.0)
	var is_waterbird: bool = RAIN_TOLERANT_IDS.has(species_id)
	var is_raptor: bool = (species_id == SPECIES_WHITE_TAILED_EAGLE)
	match weather_id:
		&"rain":
			return lerpf(1.0, 1.12, t) if is_waterbird else lerpf(1.0, 0.68, t)
		&"storm":
			if is_raptor:
				return lerpf(0.85, 0.22, t)
			return lerpf(0.95, 0.62, t) if is_waterbird else lerpf(0.90, 0.35, t)
		&"wind":
			return lerpf(1.0, 1.24, t) if is_raptor else lerpf(1.0, 0.90, t)
		&"fog":
			return lerpf(1.0, 0.78, t) if is_raptor else lerpf(1.0, 1.05, t)
		&"overcast":
			return lerpf(1.0, 1.06, t)
	return 1.0

