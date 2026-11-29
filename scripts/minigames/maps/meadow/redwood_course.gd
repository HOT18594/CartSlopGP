extends RefCounted
## Parametric 3D Mountain Canyon Circuit for REDWOOD VALLEY (`meadow`).
##
## Builds a ~2,332 m counter-clockwise banked, variable-width 3D Catmull-Rom
## ribbon circuit (29 control nodes, 464 spline samples) with ZERO grey asphalt:
##   1. Logging Camp & Timber Lodge Start Straight (+2.5 m, 20.4 m wide dirt)
##   2. The Great Mountain Ascent (+3.2 m -> +34.0 m, cliffs RIGHT / panoramic
##      Smoky Mountains autumn valley LEFT, 12°..18° banked curves)
##   3. Summit Overlook & Drive-Through Hollowed Giant Redwood (+34.0 -> +20.0 m)
##   4. Hero Landmark 1: Broken Stone-and-Timber Gorge Bridge with a real 16.0 m
##      carved chasm gap over the rushing river + Lower River-Ford Split Route
##   5. Hero Landmark 2: Towering 42 m Multi-Tiered Waterfall Cliffside Pass-By
##      (glistening wet mossy slate stone, banked right beside the cascade)
##   6. Timber Suspension Bridge past the Sawmill Waterwheel & Autumn Leaf Sprint
##
## Banking sign invariant in RibbonTrack (`r = flat_r.rotated(fwd, bank)`):
##   * LEFT turn  (CCW from +Y) -> NEGATIVE bank_deg -> lifts RIGHT (outside) UP
##   * RIGHT turn (CW from +Y)  -> POSITIVE bank_deg -> lifts LEFT  (outside) UP

const RibbonTrack := preload("res://scripts/minigames/tiles/ribbon_track.gd")
const AaaMaterials := preload("res://scripts/minigames/scenery/aaa_materials.gd")

const TRACK_ID: String = "meadow"
const SAMPLES_PER_SEGMENT: int = 16
const BRIDGE_GAP_LENGTH: float = 16.0

## Control nodes for the closed 29-node counter-clockwise mountain circuit.
## Every node enforces half_width >= 7.8 m (15.6 m..20.4 m multiplayer width)
## and mathematically verified outside-up banking.
const CONTROL_NODES: Array[Dictionary] = [
	# 0..3: Logging Camp & Timber Lodge Start Straight (y = +2.5 m, heading +X)
	{"pos": Vector3(-95.0, 2.5, 346.0), "half_width": 10.2, "bank_deg": 0.0, "surface": "dirt", "curb_l": 0.55, "curb_r": 0.55},
	{"pos": Vector3(0.0, 2.5, 346.0), "half_width": 10.2, "bank_deg": 0.0, "surface": "dirt", "curb_l": 0.55, "curb_r": 0.55},
	{"pos": Vector3(95.0, 2.5, 346.0), "half_width": 10.2, "bank_deg": 0.0, "surface": "dirt", "curb_l": 0.55, "curb_r": 0.55},
	{"pos": Vector3(190.0, 3.2, 340.0), "half_width": 9.6, "bank_deg": -5.0, "surface": "dirt", "curb_l": 0.65, "curb_r": 0.65},

	# 4..14: The Great Mountain Ascent (East & North-East rim, +3.2 m -> +34.0 m)
	# Cliffs & gnarled roots on RIGHT (+r); open Smoky Valley vista on LEFT (-r)!
	{"pos": Vector3(276.0, 6.2, 310.0), "half_width": 8.8, "bank_deg": -14.0, "surface": "dirt", "curb_l": 0.80, "curb_r": 0.70},
	{"pos": Vector3(348.0, 10.4, 250.0), "half_width": 8.4, "bank_deg": -16.0, "surface": "dirt", "curb_l": 0.85, "curb_r": 0.70},
	{"pos": Vector3(388.0, 15.0, 170.0), "half_width": 8.2, "bank_deg": -13.0, "surface": "dirt", "curb_l": 0.85, "curb_r": 0.70, "elevated": true},
	{"pos": Vector3(395.0, 19.4, 84.0), "half_width": 8.0, "bank_deg": -4.0, "surface": "dirt", "curb_l": 0.85, "curb_r": 0.70, "elevated": true},
	{"pos": Vector3(378.0, 23.2, -2.0), "half_width": 8.0, "bank_deg": 9.0, "surface": "dirt", "curb_l": 0.85, "curb_r": 0.75, "elevated": true},
	{"pos": Vector3(394.0, 26.8, -90.0), "half_width": 8.2, "bank_deg": -10.0, "surface": "dirt", "curb_l": 0.85, "curb_r": 0.75, "elevated": true},
	{"pos": Vector3(368.0, 30.0, -180.0), "half_width": 8.4, "bank_deg": -15.0, "surface": "dirt", "curb_l": 0.90, "curb_r": 0.75, "elevated": true},
	{"pos": Vector3(310.0, 32.5, -260.0), "half_width": 8.5, "bank_deg": -17.0, "surface": "dirt", "curb_l": 0.90, "curb_r": 0.75, "elevated": true},
	{"pos": Vector3(228.0, 33.8, -318.0), "half_width": 8.6, "bank_deg": -18.0, "surface": "dirt", "curb_l": 0.90, "curb_r": 0.75, "elevated": true},
	{"pos": Vector3(136.0, 34.0, -346.0), "half_width": 9.0, "bank_deg": -14.0, "surface": "dirt", "curb_l": 0.85, "curb_r": 0.70, "elevated": true},
	{"pos": Vector3(40.0, 33.0, -348.0), "half_width": 8.6, "bank_deg": -8.0, "surface": "dirt", "curb_l": 0.85, "curb_r": 0.70, "elevated": true},

	# 15..18: Drive-Through Hollowed Giant Redwood & Ridge Descent (+33 m -> +17.8 m)
	{"pos": Vector3(-56.0, 29.2, -326.0), "half_width": 8.4, "bank_deg": -13.0, "surface": "dirt", "curb_l": 0.80, "curb_r": 0.80, "elevated": true},
	{"pos": Vector3(-148.0, 24.4, -280.0), "half_width": 8.4, "bank_deg": -15.0, "surface": "dirt", "curb_l": 0.85, "curb_r": 0.75, "elevated": true},
	{"pos": Vector3(-224.0, 20.0, -218.0), "half_width": 8.4, "bank_deg": -14.0, "surface": "dirt", "curb_l": 0.85, "curb_r": 0.75, "elevated": true},
	{"pos": Vector3(-274.0, 17.8, -142.0), "half_width": 8.4, "bank_deg": -9.0, "surface": "dirt", "curb_l": 0.75, "curb_r": 0.75, "elevated": true},

	# 19..22: Hero Landmark 1 - Broken Bridge Gorge Jump + Lower River-Ford Split
	# wall_l = "open" at exit (node 19) & rejoin (node 22) so karts can smoothly
	# dive into the risky River-Ford creek shortcut on the left!
	{"pos": Vector3(-296.0, 17.0, -66.0), "half_width": 8.4, "bank_deg": 0.0, "surface": "dirt", "curb_l": 0.25, "curb_r": 0.75, "wall_l": "open", "elevated": true},
	{"pos": Vector3(-298.0, 16.0, -4.0), "half_width": 7.8, "bank_deg": 0.0, "surface": "timber", "curb_l": 0.85, "curb_r": 0.85, "elevated": true},
	{"pos": Vector3(-298.0, 13.6, 68.0), "half_width": 7.8, "bank_deg": 0.0, "surface": "timber", "curb_l": 0.85, "curb_r": 0.85, "elevated": true},
	{"pos": Vector3(-298.0, 11.2, 140.0), "half_width": 8.4, "bank_deg": -2.0, "surface": "dirt", "curb_l": 0.25, "curb_r": 0.75, "wall_l": "open", "elevated": true},

	# 23..25: Hero Landmark 2 - Towering 42 m Waterfall Cliffside Pass-By (Wet Stone!)
	{"pos": Vector3(-294.0, 9.0, 212.0), "half_width": 8.0, "bank_deg": -12.0, "surface": "wet_stone", "curb_l": 0.85, "curb_r": 0.55, "elevated": true},
	{"pos": Vector3(-272.0, 6.8, 274.0), "half_width": 8.0, "bank_deg": -15.0, "surface": "wet_stone", "curb_l": 0.85, "curb_r": 0.45, "elevated": true},
	{"pos": Vector3(-226.0, 5.0, 322.0), "half_width": 8.2, "bank_deg": -14.0, "surface": "wet_stone", "curb_l": 0.85, "curb_r": 0.55},

	# 26..28: Timber Suspension Bridge past Sawmill & Autumn Leaf Valley Sprint
	{"pos": Vector3(-172.0, 4.0, 344.0), "half_width": 8.2, "bank_deg": -4.0, "surface": "timber", "curb_l": 0.90, "curb_r": 0.90, "elevated": true},
	{"pos": Vector3(-140.0, 3.4, 346.0), "half_width": 8.6, "bank_deg": 0.0, "surface": "timber", "curb_l": 0.90, "curb_r": 0.90, "elevated": true},
	{"pos": Vector3(-115.0, 2.8, 346.0), "half_width": 9.6, "bank_deg": 0.0, "surface": "dirt", "curb_l": 0.60, "curb_r": 0.60},
]

## Secondary split route: Lower River-Ford Rock-Hop Shortcut.
## Branches smoothly off the main spline ~50 m before the Broken Bridge, drops
## down a mossy creek bank to y = +1.2 m, splashes across the shallow rocky
## creek bed (wet_stone), and climbs cleanly back onto the main road ~45 m past
## the bridge landing. `has_walls: false` keeps preview_verify SOLID_MARGIN clean.
const RIVER_FORD_SPLIT: Dictionary = {
	"name": "RiverFordShortcut",
	"samples_per_segment": 14,
	"has_walls": false,
	"nodes": [
		{"pos": Vector3(-292.0, 17.15, -82.0), "half_width": 6.4, "bank_deg": -2.0, "surface": "dirt"},
		{"pos": Vector3(-278.0, 13.6, -42.0), "half_width": 5.8, "bank_deg": -5.0, "surface": "dirt"},
		{"pos": Vector3(-250.0, 5.2, -4.0), "half_width": 5.6, "bank_deg": -4.0, "surface": "wet_stone"},
		{"pos": Vector3(-236.0, 1.2, 34.0), "half_width": 5.8, "bank_deg": 0.0, "surface": "wet_stone"},
		{"pos": Vector3(-246.0, 3.8, 76.0), "half_width": 5.6, "bank_deg": 4.0, "surface": "wet_stone"},
		{"pos": Vector3(-274.0, 8.6, 114.0), "half_width": 5.8, "bank_deg": 4.0, "surface": "dirt"},
		{"pos": Vector3(-297.0, 10.6, 158.0), "half_width": 6.4, "bank_deg": -3.0, "surface": "dirt"},
	],
}

## Exact gap arc-length span centered between Node 20 (s = 1846.6 m) and
## Node 21 (s = 1918.6 m): 16.0 m carved chasm directly over the whitewater river.
const BRIDGE_GAP_FROM_S: float = 1874.6
const BRIDGE_GAP_TO_S: float = 1890.6


## Entry point invoked automatically by KenneyTiles.build when theme_id == "meadow".
static func build_ribbon(parent: Node3D) -> RefCounted:
	var spec: Dictionary = {
		"id": TRACK_ID,
		"samples_per_segment": SAMPLES_PER_SEGMENT,
		"cross_segments": 8,
		"uv_v_scale": 0.075,
		"nodes": CONTROL_NODES,
		"splits": [RIVER_FORD_SPLIT],
		"gaps": [
			{
				"from_s": BRIDGE_GAP_FROM_S,
				"to_s": BRIDGE_GAP_TO_S,
			},
		],
		"road_material": AaaMaterials.redwood_road_material(),
		"curb_color_a": Color("7b5230"),
		"curb_color_b": Color("5e3e24"),
		"deck_color": Color("473b32"),
		"wall_offset": 2.95,
		"wall_height": 4.2,
		"barrier_stride": 2,
	}
	var spline: RefCounted = RibbonTrack.build(parent, spec)
	if spline != null:
		spline.set_meta("redwood_landmarks", landmarks(spline))
	return spline


## Surface grip spans aligned with the 29-node ribbon so TrackDefs / CartPlayer
## apply 0.86 dirt grip, 0.80 wet waterfall/creek grip, and 1.00 timber bridge grip.
static func surface_spans() -> Array[Dictionary]:
	return [
		{"kind": "dirt", "from": 0.000, "to": 0.788},
		{"kind": "normal", "from": 0.788, "to": 0.836},
		{"kind": "dirt", "from": 0.836, "to": 0.874},
		{"kind": "wet", "from": 0.874, "to": 0.952},
		{"kind": "normal", "from": 0.952, "to": 0.986},
		{"kind": "dirt", "from": 0.986, "to": 1.000},
	]


## Returns pixel-perfect world anchors & frames locked to `spline` for every
## major Redwood Valley landmark so redwood_world.gd and redwood_life.gd agree.
static func landmarks(spline: RefCounted) -> Dictionary:
	if spline == null:
		return {}
	var total: float = maxf(float(spline.total_length), 1.0)
	var gap_from: float = BRIDGE_GAP_FROM_S
	var gap_to: float = BRIDGE_GAP_TO_S
	var raw_gaps: Variant = spline.get("gaps")
	if raw_gaps is Array and not (raw_gaps as Array).is_empty():
		var g0: Dictionary = (raw_gaps as Array)[0] as Dictionary
		gap_from = float(g0.get("from_s", gap_from))
		gap_to = float(g0.get("to_s", gap_to))
	var gap_mid: float = (gap_from + gap_to) * 0.5

	var start_frame: Dictionary = spline.sample(6.0)
	var summit_s: float = total * 0.522
	var hollow_s: float = total * 0.606
	var bridge_takeoff_frame: Dictionary = spline.sample(gap_from)
	var bridge_landing_frame: Dictionary = spline.sample(gap_to)
	var bridge_mid_frame: Dictionary = spline.sample(gap_mid)
	var waterfall_s: float = total * 0.913
	var waterfall_frame: Dictionary = spline.sample(waterfall_s)
	var susp_s: float = total * 0.974
	var susp_frame: Dictionary = spline.sample(susp_s)

	# Plunge pool sits inside the waterfall curve, fed by both the 42 m waterfall
	# and the gorge river flowing south from beneath the Broken Bridge.
	var wf_pos: Vector3 = waterfall_frame["position"] as Vector3
	var wf_right: Vector3 = waterfall_frame["flat_right"] as Vector3
	var wf_cliff_pos: Vector3 = wf_pos + wf_right * 17.5
	wf_cliff_pos.y = wf_pos.y
	var plunge_pool_pos := Vector3(-212.0, -0.6, 232.0)
	var sawmill_pos := Vector3(-174.0, 0.25, 286.0)
	var river_ford_pos := Vector3(-236.0, 1.2, 34.0)

	# Continuous winding river centreline flowing from NW gorge -> under Broken Bridge
	# -> past River-Ford canyon -> into Plunge Pool -> past Sawmill -> under Timber
	# Suspension Bridge -> out South canyon.
	var river_points: Array[Vector3] = [
		Vector3(-378.0, -0.8, -14.0),
		Vector3(-336.0, -1.0, 14.0),
		Vector3(-298.0, -1.2, 32.0),   # Directly beneath Broken Bridge 16 m chasm!
		Vector3(-264.0, -1.1, 68.0),
		Vector3(-236.0, -0.9, 134.0),
		Vector3(-216.0, -0.7, 194.0),
		Vector3(-212.0, -0.6, 232.0),  # Foaming Emerald-Turquoise Plunge Pool!
		Vector3(-186.0, -0.8, 278.0),  # Past Rustic Sawmill Waterwheel!
		Vector3(-156.0, -1.0, 346.0),  # Directly beneath Timber Suspension Bridge!
		Vector3(-136.0, -1.3, 424.0),
		Vector3(-108.0, -1.6, 518.0),
	]

	return {
		"total_length": total,
		"start_arch": {
			"s": 6.0,
			"frame": start_frame,
			"pos": start_frame["position"],
		},
		"mountain_ascent_span": {
			"from_s": total * 0.135,
			"to_s": total * 0.565,
			"summit_s": summit_s,
			"summit_frame": spline.sample(summit_s),
		},
		"hollow_redwood": {
			"s": hollow_s,
			"frame": spline.sample(hollow_s),
			"pos": spline.sample(hollow_s)["position"],
		},
		"broken_bridge": {
			"from_s": gap_from,
			"to_s": gap_to,
			"mid_s": gap_mid,
			"gap_length": gap_to - gap_from,
			"takeoff_frame": bridge_takeoff_frame,
			"landing_frame": bridge_landing_frame,
			"mid_frame": bridge_mid_frame,
			"pos": bridge_mid_frame["position"],
		},
		"river_ford": {
			"pos": river_ford_pos,
			"exit_s": total * 0.765,
			"rejoin_s": total * 0.854,
			"creek_start": Vector3(-192.0, 3.8, 20.0),
			"creek_mid": river_ford_pos,
			"creek_end": Vector3(-264.0, -1.0, 62.0),
		},
		"waterfall_cliff": {
			"s": waterfall_s,
			"from_s": total * 0.880,
			"to_s": total * 0.946,
			"frame": waterfall_frame,
			"road_pos": wf_pos,
			"cliff_pos": wf_cliff_pos,
			"height": 42.0,
		},
		"plunge_pool": {
			"pos": plunge_pool_pos,
			"radius": 28.0,
		},
		"sawmill": {
			"pos": sawmill_pos,
			"wheel_pos": sawmill_pos + Vector3(-8.4, 0.35, -3.5),
			"yaw": -0.52,
		},
		"suspension_bridge": {
			"s": susp_s,
			"from_s": total * 0.958,
			"to_s": total * 0.986,
			"frame": susp_frame,
			"pos": susp_frame["position"],
		},
		"river_points": river_points,
	}
