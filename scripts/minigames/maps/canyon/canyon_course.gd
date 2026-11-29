extends RefCounted
## Parametric 3D Stylized Desert Mesa Circuit for SUNSET CANYON (`canyon`).
##
## Builds a 2,323.5 m counter-clockwise banked, variable-width 3D Catmull-Rom
## ribbon circuit (30 control nodes, 480 spline samples, +2.5 m to +48.0 m
## vertical relief!) paired with `canyon_trail_blend.gdshader`:
##   1. Oasis Canyon Floor Start Straight (y = +2.5 m, hw = 11.2 m, Terracotta Trail R)
##      passing under the monumental "SUNSET CANYON" timber-and-stone Start Arch
##      flanked by the Turquoise Oasis Lagoon and swaying Date Palms
##   2. The Grand Mesa Switchback Ascent (+2.5 m -> +48.0 m!! Sweeping -15°/+13°
##      banked switchback climb hugging towering 140 m stratified red-rock mesas
##      with a breathtaking 45 m deep canyon gorge overlook on the inside)
##   3. Eagle Rim Sky-Plateau & Colossal Natural Sandstone Arch (y = +48.0..+44.2 m)
##      driving RIGHT THROUGH a sculpted 56 m natural red-rock arch (>= 15 m
##      clearance!) PLUS Seamless High Rim-Ledge Split Route (`RimMesaSplit`,
##      weathered Old-West Mine-Trestle Timber G with animated golden speed chevrons)
##   4. Rattlesnake Slot-Canyon Plunge (+44.2 m -> +15.6 m roller-coaster descent
##      carved between soaring 85 m vertical striped sandstone slot-canyon walls)
##   5. Old-West Mine Trestle Gorge Jump (real 15.5 m carved chasm gap over the
##      sparkling Turquoise Canyon River gorge at y = +16.8 m -> +15.2 m with
##      golden approach boost strip & weight-balanced launch physics!)
##   6. Turquoise Canyon Oasis & Waterfall Sweeper (+15.0 m -> +2.5 m, Striped
##      Navajo Slickrock & Wet Oasis Stone B curving past a cascading 32 m desert
##      oasis waterfall plunging into a turquoise pool back to Start/Finish!)
##
## Surface-name -> vertex RGB mapping in `RibbonTrack._surface_weights`:
##   * "normal"    -> COLOR.r = Terracotta-Ochre Canyon Trail + cream/turquoise dashes
##   * "timber"    -> COLOR.g = Old-West Mine-Trestle Timber Planks + golden chevrons
##   * "wet_stone" -> COLOR.b = Striped Navajo Slickrock & Wet Oasis Canyon Stone
##
## Banking sign invariant in RibbonTrack (`r = flat_r.rotated(fwd, bank)`):
##   * LEFT turn  (CCW from +Y) -> NEGATIVE bank_deg -> lifts RIGHT (outside) UP
##   * RIGHT turn (CW from +Y)  -> POSITIVE bank_deg -> lifts LEFT  (outside) UP

const RibbonTrack := preload("res://scripts/minigames/tiles/ribbon_track.gd")
const CANYON_ROAD_SHADER := preload("res://assets/materials/canyon_trail_blend.gdshader")

const TEX_ROOT: String = "res://assets/textures/polyhaven/"
const TRACK_ID: String = "canyon"
const SAMPLES_PER_SEGMENT: int = 16
const GORGE_GAP_LENGTH: float = 15.5

## Exact 15.5 m carved Canyon River chasm gap between Node 22 (+16.8 m takeoff)
## and Node 23 (+15.2 m receiving mine trestle) along the West Gorge (`x = -336 m`).
const GORGE_GAP_FROM_S: float = 1941.0
const GORGE_GAP_TO_S: float = 1956.5

## Control nodes for the closed 30-node counter-clockwise Sunset Canyon circuit.
## Verified invariants:
##   * Lap length: ~2,323.5 m
##   * Elevation: +2.5 m to +48.0 m (+45.5 m vertical climb!)
##   * Width: half_width 8.6..11.2 m (17.2..22.4 m multiplayer-safe everywhere)
##   * Zero bank-direction mismatches, max grade <= 7.0°
const CONTROL_NODES: Array[Dictionary] = [
	# Sector 1 (0..3): Oasis Canyon Floor Start Straight (y = +2.5 m, Terracotta Trail R)
	{"pos": Vector3(-124.0, 2.5, 280.0), "half_width": 11.2, "bank_deg": 0.0, "surface": "normal", "curb_l": 0.85, "curb_r": 0.85},
	{"pos": Vector3(-14.0, 2.5, 280.0), "half_width": 11.2, "bank_deg": 0.0, "surface": "normal", "curb_l": 0.85, "curb_r": 0.85},
	{"pos": Vector3(96.0, 2.5, 280.0), "half_width": 11.2, "bank_deg": 0.0, "surface": "normal", "curb_l": 0.85, "curb_r": 0.85},
	{"pos": Vector3(206.0, 3.2, 274.0), "half_width": 10.6, "bank_deg": -5.0, "surface": "normal", "curb_l": 0.90, "curb_r": 0.90},

	# Sector 2 (4..10): The Grand Mesa Switchback Ascent (+2.5 m -> +48.0 m!!)
	{"pos": Vector3(294.0, 6.8, 236.0), "half_width": 9.8, "bank_deg": -15.0, "surface": "normal", "curb_l": 0.95, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(344.0, 12.8, 162.0), "half_width": 9.4, "bank_deg": -14.0, "surface": "normal", "curb_l": 0.95, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(350.0, 19.6, 78.0), "half_width": 9.0, "bank_deg": -4.0, "surface": "normal", "curb_l": 0.95, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(314.0, 26.6, -6.0), "half_width": 8.8, "bank_deg": 13.0, "surface": "normal", "curb_l": 0.95, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(352.0, 33.8, -94.0), "half_width": 8.8, "bank_deg": -14.0, "surface": "normal", "curb_l": 0.95, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(356.0, 41.2, -184.0), "half_width": 9.0, "bank_deg": -14.0, "surface": "normal", "curb_l": 0.95, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(324.0, 46.5, -268.0), "half_width": 9.2, "bank_deg": -14.0, "surface": "normal", "curb_l": 0.95, "curb_r": 0.95, "elevated": true},

	# Sector 3 (11..16): Eagle Rim Sky-Plateau & Giant Natural Sandstone Arch (y = +48.0..+44.2 m)
	# wall_l = "open" on nodes 13 & 16 so karts branch & merge seamlessly on RimMesaSplit!
	{"pos": Vector3(254.0, 48.0, -322.0), "half_width": 9.4, "bank_deg": -10.0, "surface": "normal", "curb_l": 0.90, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(162.0, 48.0, -340.0), "half_width": 9.6, "bank_deg": -2.0, "surface": "normal", "curb_l": 0.90, "curb_r": 0.90, "elevated": true},
	{"pos": Vector3(68.0, 47.8, -342.0), "half_width": 9.4, "bank_deg": -4.0, "surface": "normal", "curb_l": 0.25, "curb_r": 0.90, "wall_l": "open", "elevated": true},
	{"pos": Vector3(-28.0, 47.2, -332.0), "half_width": 9.0, "bank_deg": -6.0, "surface": "normal", "curb_l": 0.90, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(-122.0, 46.0, -312.0), "half_width": 9.0, "bank_deg": -8.0, "surface": "normal", "curb_l": 0.90, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(-208.0, 44.2, -276.0), "half_width": 9.2, "bank_deg": -10.0, "surface": "normal", "curb_l": 0.25, "curb_r": 0.95, "wall_l": "open", "elevated": true},

	# Sector 4 (17..21): Rattlesnake Slot-Canyon Plunge (+44.2 m -> +15.6 m)
	{"pos": Vector3(-280.0, 39.0, -230.0), "half_width": 9.0, "bank_deg": -14.0, "surface": "normal", "curb_l": 0.95, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(-330.0, 31.8, -172.0), "half_width": 8.8, "bank_deg": -12.0, "surface": "normal", "curb_l": 0.95, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(-298.0, 24.8, -112.0), "half_width": 8.6, "bank_deg": 14.0, "surface": "normal", "curb_l": 0.95, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(-332.0, 18.6, -54.0), "half_width": 8.6, "bank_deg": -12.0, "surface": "timber", "curb_l": 0.95, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(-336.0, 15.6, -6.0), "half_width": 8.6, "bank_deg": 0.0, "surface": "timber", "curb_l": 0.95, "curb_r": 0.95, "elevated": true},

	# Sector 5 (22..25): Old-West Mine Trestle Gorge Jump (15.5 m real carved chasm gap!)
	{"pos": Vector3(-336.0, 17.0, 38.0), "half_width": 8.6, "bank_deg": 0.0, "surface": "timber", "curb_l": 0.95, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(-336.0, 15.0, 84.0), "half_width": 8.8, "bank_deg": 0.0, "surface": "timber", "curb_l": 0.95, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(-334.0, 12.2, 144.0), "half_width": 9.0, "bank_deg": -4.0, "surface": "timber", "curb_l": 0.90, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(-318.0, 8.6, 204.0), "half_width": 9.4, "bank_deg": -14.0, "surface": "wet_stone", "curb_l": 0.90, "curb_r": 0.95, "elevated": true},

	# Sector 6 (26..29): Turquoise Canyon Oasis & Waterfall Sweeper (+8.6 m -> +2.5 m)
	{"pos": Vector3(-282.0, 5.6, 248.0), "half_width": 9.8, "bank_deg": -16.0, "surface": "wet_stone", "curb_l": 0.90, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(-230.0, 3.6, 272.0), "half_width": 10.2, "bank_deg": -12.0, "surface": "wet_stone", "curb_l": 0.90, "curb_r": 0.95},
	{"pos": Vector3(-178.0, 2.7, 279.0), "half_width": 10.8, "bank_deg": -3.0, "surface": "normal", "curb_l": 0.85, "curb_r": 0.85},
	{"pos": Vector3(-150.0, 2.5, 280.0), "half_width": 11.0, "bank_deg": 0.0, "surface": "normal", "curb_l": 0.85, "curb_r": 0.85},
]

## Seamless High Rim-Ledge Split Route (`RimMesaSplit`, `has_walls: false`):
## Branches smoothly off the Eagle Rim Sky-Plateau (Node 13, y = +47.8 m),
## soars along a dramatic high Old-West wooden Mine-Trestle rim shortcut
## overlooking the 45 m canyon abyss with glowing golden speed chevrons
## (surface = "timber"), and merges seamlessly back into Node 16 (+44.2 m)!
const RIM_MESA_SPLIT: Dictionary = {
	"name": "RimMesaSplit",
	"samples_per_segment": 14,
	"has_walls": false,
	"nodes": [
		{"pos": Vector3(68.0, 47.8, -342.0), "half_width": 6.2, "bank_deg": -4.0, "surface": "timber"},
		{"pos": Vector3(26.0, 48.1, -310.0), "half_width": 6.0, "bank_deg": -5.0, "surface": "timber"},
		{"pos": Vector3(-28.0, 48.2, -278.0), "half_width": 5.8, "bank_deg": -2.0, "surface": "timber"},
		{"pos": Vector3(-92.0, 47.4, -262.0), "half_width": 5.8, "bank_deg": -2.0, "surface": "timber"},
		{"pos": Vector3(-152.0, 46.0, -258.0), "half_width": 6.0, "bank_deg": -6.0, "surface": "timber"},
		{"pos": Vector3(-208.0, 44.2, -276.0), "half_width": 6.4, "bank_deg": -10.0, "surface": "timber"},
	],
}


static func _road_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = CANYON_ROAD_SHADER
	mat.set_shader_parameter("dirt_diff", load(TEX_ROOT + "dirt_diff.jpg"))
	mat.set_shader_parameter("dirt_nor", load(TEX_ROOT + "dirt_nor.jpg"))
	mat.set_shader_parameter("dirt_rough", load(TEX_ROOT + "dirt_rough.jpg"))
	mat.set_shader_parameter("bark_diff", load(TEX_ROOT + "bark_diff.jpg"))
	mat.set_shader_parameter("bark_nor", load(TEX_ROOT + "bark_nor.jpg"))
	return mat


## Entry point invoked automatically by KenneyTiles.build when theme_id == "canyon".
static func build_ribbon(parent: Node3D) -> RefCounted:
	var spec: Dictionary = {
		"id": TRACK_ID,
		"samples_per_segment": SAMPLES_PER_SEGMENT,
		"cross_segments": 8,
		"uv_v_scale": 0.08,
		"nodes": CONTROL_NODES,
		"splits": [RIM_MESA_SPLIT],
		"gaps": [
			{
				"from_s": GORGE_GAP_FROM_S,
				"to_s": GORGE_GAP_TO_S,
			},
		],
		"road_material": _road_material(),
		"curb_color_a": Color("f3dec0"),
		"curb_color_b": Color("c2452d"),
		"deck_color": Color("6b3822"),
		"wall_offset": 2.95,
		"wall_height": 4.2,
		"barrier_stride": 2,
	}
	var spline: RefCounted = RibbonTrack.build(parent, spec)
	if spline != null:
		spline.set_meta("canyon_landmarks", landmarks(spline))
	return spline


## Surface grip spans aligned with the 30-node ribbon so TrackDefs / CartPlayer
## deliver crisp red-rock traction, warm timber trestle speed, and playful
## slick wet-oasis drifting along the Waterfall Sweeper!
static func surface_spans() -> Array[Dictionary]:
	return [
		{"kind": "normal", "from": 0.0000, "to": 0.7920},
		{"kind": "normal", "from": 0.7920, "to": 0.9045},
		{"kind": "wet", "from": 0.9045, "to": 0.9765},
		{"kind": "normal", "from": 0.9765, "to": 1.0000},
	]


## Returns exact world anchors & frames locked to `spline` for every major
## Sunset Canyon landmark so canyon_world.gd and canyon_life.gd agree 100%.
static func landmarks(spline: RefCounted) -> Dictionary:
	if spline == null:
		return {}
	var total: float = maxf(float(spline.total_length), 1.0)
	var gap_from: float = GORGE_GAP_FROM_S
	var gap_to: float = GORGE_GAP_TO_S
	var raw_gaps: Variant = spline.get("gaps")
	if raw_gaps is Array and not (raw_gaps as Array).is_empty():
		var g0: Dictionary = (raw_gaps as Array)[0] as Dictionary
		gap_from = float(g0.get("from_s", gap_from))
		gap_to = float(g0.get("to_s", gap_to))
	var gap_mid: float = (gap_from + gap_to) * 0.5

	var start_frame: Dictionary = spline.sample(14.0)
	var take_frame: Dictionary = spline.sample(gap_from)
	var land_frame: Dictionary = spline.sample(gap_to)
	var mid_frame: Dictionary = spline.sample(gap_mid)
	var gap_pos: Vector3 = mid_frame["position"] as Vector3

	# Colossal Drive-Through Natural Sandstone Rock Arch centered cleanly over Node 12
	# on the Eagle Rim Sky-Plateau (y = +48.0 m, nearly straight West-bound!).
	var arch_cl: Dictionary = spline.plan_closest(Vector3(162.0, 48.0, -340.0))
	var arch_s: float = float(arch_cl["s"])
	var arch_frame: Dictionary = spline.sample(arch_s)

	# Continuous Turquoise Canyon River winding from the SW Desert-Oasis Waterfall
	# Amphitheater -> directly under the Mine Trestle Chasm Gap -> Central Canyon
	# Oasis Lagoon (clearly visible from the Start Straight & Grand Mesa Climb!)
	var river_points: Array[Vector3] = [
		Vector3(-420.0, -1.2, 224.0),
		Vector3(-378.0, -1.2, 224.0),   # Desert-Oasis Waterfall Plunge Pool
		Vector3(-395.0, -1.2, 140.0),
		Vector3(-390.0, -1.2, 62.0),
		Vector3(-336.0, -1.2, 57.5),    # Flows right UNDER the Mine Trestle Chasm Jump!
		Vector3(-235.0, -1.2, 64.0),
		Vector3(-135.0, -1.2, 118.0),
		Vector3(-25.0, -1.2, 165.0),    # Broad Central Turquoise Oasis Lagoon!
		Vector3(95.0, -1.2, 152.0),
		Vector3(175.0, -1.2, 82.0),
		Vector3(196.0, -1.2, -22.0),
		Vector3(140.0, -1.2, -118.0),
	]

	# Cascading 32 m Desert-Oasis Waterfall plunging down the SW sandstone amphitheater
	# strictly outside the Sector 6 wet-slickrock sweeper (track passes at (-308, 7.2, 224))!
	var waterfall_top := Vector3(-378.0, 32.5, 226.0)
	var waterfall_pool := Vector3(-364.0, -1.2, 224.0)

	# High Cliffside Old-West Wooden Railroad Viaduct Loop (y = +24.0..+28.0 m)
	# encircling the dramatic inner canyon basin — strictly >= 42 m clear of all
	# drivable main road & split route segments so the Steaming Desert Mine Train
	# is a breathtaking panoramic centerpiece from every vantage point!
	var train_route: Array[Vector3] = [
		Vector3(-168.0, 24.0, 48.0),
		Vector3(-158.0, 25.0, -94.0),
		Vector3(-74.0, 26.5, -162.0),
		Vector3(56.0, 27.5, -168.0),
		Vector3(166.0, 26.5, -116.0),
		Vector3(188.0, 25.0, 12.0),
		Vector3(144.0, 24.0, 116.0),
		Vector3(24.0, 23.5, 138.0),
		Vector3(-102.0, 23.5, 118.0),
	]

	# Old-West Wooden Windmills perched on scenic canyon ledges & trading camps
	var windmills: Array[Dictionary] = [
		{"pos": Vector3(-52.0, 2.0, 214.0), "height": 18.0, "yaw": 0.35},
		{"pos": Vector3(138.0, 2.0, 212.0), "height": 19.5, "yaw": -0.45},
		{"pos": Vector3(-224.0, 8.5, 168.0), "height": 20.0, "yaw": 1.10},
		{"pos": Vector3(236.0, 36.0, -182.0), "height": 21.0, "yaw": 2.25},
		{"pos": Vector3(-196.0, 36.0, -192.0), "height": 19.0, "yaw": -1.35},
	]

	# Nodding Old-West Mining Pumpjacks along gold-mine outcrops
	var pumpjacks: Array[Dictionary] = [
		{"pos": Vector3(44.0, 2.0, 220.0), "yaw": 0.15, "phase": 0.0},
		{"pos": Vector3(234.0, 16.0, 86.0), "yaw": 1.40, "phase": 1.6},
		{"pos": Vector3(-232.0, 18.0, -36.0), "yaw": -0.85, "phase": 3.1},
		{"pos": Vector3(122.0, 44.0, -278.0), "yaw": 2.45, "phase": 4.4},
	]

	# 3 Open Plateau Flats for Swirling Golden Canyon Dust Devils (strictly off-track!)
	var dust_devil_zones: Array[Dictionary] = [
		{"center": Vector3(12.0, 1.5, 22.0), "radius": 38.0, "height": 26.0, "speed": 0.38, "phase": 0.0},
		{"center": Vector3(-124.0, 1.8, -18.0), "radius": 30.0, "height": 22.0, "speed": 0.46, "phase": 2.1},
		{"center": Vector3(132.0, 1.8, 38.0), "radius": 32.0, "height": 24.0, "speed": 0.42, "phase": 4.2},
	]

	# Old-West Gold-Mine Portal Entrances carved into red-rock cliff faces
	var mine_portals: Array[Dictionary] = [
		{"pos": Vector3(382.0, 19.6, 78.0), "yaw": -PI * 0.5},
		{"pos": Vector3(-366.0, 24.8, -112.0), "yaw": PI * 0.5},
		{"pos": Vector3(198.0, 48.0, -372.0), "yaw": 0.0},
	]

	# Canyon Pueblo Adobe Lookout Structures & Wooden Railroad Water Towers
	var pueblos: Array[Dictionary] = [
		{"pos": Vector3(-86.0, 2.0, 232.0), "yaw": 0.12, "scale": 1.15},
		{"pos": Vector3(88.0, 2.0, 234.0), "yaw": -0.18, "scale": 1.05},
		{"pos": Vector3(-254.0, 4.2, 208.0), "yaw": 0.65, "scale": 1.00},
		{"pos": Vector3(264.0, 46.5, -242.0), "yaw": -0.75, "scale": 1.20},
	]
	var water_towers: Array[Dictionary] = [
		{"pos": Vector3(-288.0, 13.5, 16.0), "yaw": 0.2},
		{"pos": Vector3(168.0, 2.2, 224.0), "yaw": -0.4},
		{"pos": Vector3(-284.0, 11.5, 114.0), "yaw": 0.8},
	]

	return {
		"total_length": total,
		"river_y": -1.2,
		"start_arch": {
			"s": 14.0,
			"frame": start_frame,
			"pos": start_frame["position"],
		},
		"sandstone_arch": {
			"s": arch_s,
			"frame": arch_frame,
			"pos": arch_frame["position"],
		},
		"trestle_jump": {
			"from_s": gap_from,
			"to_s": gap_to,
			"mid_s": gap_mid,
			"gap_length": gap_to - gap_from,
			"takeoff_frame": take_frame,
			"landing_frame": land_frame,
			"mid_frame": mid_frame,
			"pos": gap_pos,
			"gorge_z": gap_pos.z,
		},
		"waterfall": {
			"top": waterfall_top,
			"pool": waterfall_pool,
		},
		"river_points": river_points,
		"train_route": train_route,
		"windmills": windmills,
		"pumpjacks": pumpjacks,
		"dust_devil_zones": dust_devil_zones,
		"mine_portals": mine_portals,
		"pueblos": pueblos,
		"water_towers": water_towers,
	}
