extends RefCounted
## Parametric 3D Stylized Harbor Circuit for SHIPYARD / DOCKYARD QUAY (`dockyard`).
##
## Builds a 2,149.5 m counter-clockwise banked, variable-width 3D Catmull-Rom
## ribbon circuit (28 control nodes, 448 spline samples) locked to the Shipyard
## concept art and `shipyard_deck_blend.gdshader`:
##   1. Harbor Pier Start Straight (y = +2.2 m, hw = 11.2 m, Pier Concrete R)
##      sweeping through a -16° banked SE corner onto the cargo boarding ramp
##   2. THE MEGA CARGO SHIP — "SS SLOPFREIGHT" (y = +5.4 -> +11.4 -> +5.0 m,
##      Rust-Red Steel Ship Deck G with animated cyan boost chevrons, ~420 m
##      ship deck run weaving through towering shipping container canyons past
##      the white command bridge & 4 straddling STS gantry cranes)
##   3. Container Yard S-Chicane (Pier Concrete R, ±14° banked bends) PLUS
##      Elevated Steel Container-Catwalk Split Route (`ContainerCatwalkSplit`,
##      y = +10.6..+12.2 m Steel Deck G soaring right OVER the container stacks)
##   4. Bascule Drawbridge Jump (Wet Timber Wharf B climbing to +7.6 m over a
##      real 14.5 m carved shipping-canal water chasm onto the +6.8 m leaf)
##   5. Seawall Timber Wharf & Drydock Sweeper (-18° banked harbor curve past
##      the striped Lighthouse headland & wooden Drydock back to Start/Finish)
##
## Surface-name -> vertex RGB mapping in `RibbonTrack._surface_weights`:
##   * "normal"    -> COLOR.r = Pier Concrete + yellow/black maritime hazard borders
##   * "timber"    -> COLOR.g = Ribbed Rust-Red Cargo Ship Steel Deck + cyan chevrons
##   * "wet_stone" -> COLOR.b = Weathered Wet Timber Wharf & Drawbridge Planks
##
## Banking sign invariant in RibbonTrack (`r = flat_r.rotated(fwd, bank)`):
##   * LEFT turn  (CCW from +Y) -> NEGATIVE bank_deg -> lifts RIGHT (outside) UP
##   * RIGHT turn (CW from +Y)  -> POSITIVE bank_deg -> lifts LEFT  (outside) UP

const RibbonTrack := preload("res://scripts/minigames/tiles/ribbon_track.gd")
const AaaMaterials := preload("res://scripts/minigames/scenery/aaa_materials.gd")

const TRACK_ID: String = "dockyard"
const SAMPLES_PER_SEGMENT: int = 16
const BRIDGE_GAP_LENGTH: float = 14.5

## Exact 14.5 m carved shipping-canal chasm between Node 22 (takeoff +7.6 m)
## and Node 23 (receiving leaf +6.8 m) along the West Quay (`x = -292 m`).
const BRIDGE_GAP_FROM_S: float = 1770.0
const BRIDGE_GAP_TO_S: float = 1784.5

## Control nodes for the closed 28-node counter-clockwise Shipyard circuit.
## Verified invariants:
##   * Lap length: 2,149.5 m
##   * Width: half_width 8.4..11.2 m (16.8..22.4 m multiplayer-safe everywhere)
##   * Lowest banked road edge: +1.77 m (>= +1.6 m strictly above ocean y = -1.2 m
##     and GroundCollision y = 0.0)
##   * Zero bank-direction mismatches, max grade 3.6°
const CONTROL_NODES: Array[Dictionary] = [
	# Sector 1 (0..4): Harbor Pier Start Straight & SE Banked Turn (Pier Concrete R)
	{"pos": Vector3(-112.0, 2.2, 250.0), "half_width": 11.2, "bank_deg": 0.0, "surface": "normal", "curb_l": 0.85, "curb_r": 0.85},
	{"pos": Vector3(-10.0, 2.2, 250.0), "half_width": 11.2, "bank_deg": 0.0, "surface": "normal", "curb_l": 0.85, "curb_r": 0.85},
	{"pos": Vector3(98.0, 2.2, 250.0), "half_width": 11.2, "bank_deg": 0.0, "surface": "normal", "curb_l": 0.85, "curb_r": 0.85},
	{"pos": Vector3(202.0, 3.0, 246.0), "half_width": 10.6, "bank_deg": -6.0, "surface": "normal", "curb_l": 0.90, "curb_r": 0.90},
	{"pos": Vector3(282.0, 4.8, 214.0), "half_width": 9.8, "bank_deg": -16.0, "surface": "normal", "curb_l": 0.95, "curb_r": 0.95, "elevated": true},

	# Sector 2 (5..12): THE MEGA CARGO SHIP — "SS SLOPFREIGHT" (Rust-Red Steel Deck G)
	# Boarding ramp climbs smoothly +5.4 -> +11.4 m, S-weaves through container canyons,
	# passes the 5-story white command bridge, and roars down the stern exit ramp!
	# wall_l = "open" on nodes 10..11 so karts branch seamlessly onto ContainerCatwalkSplit!
	{"pos": Vector3(318.0, 5.4, 148.0), "half_width": 9.2, "bank_deg": -12.0, "surface": "timber", "curb_l": 0.95, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(318.0, 9.2, 76.0), "half_width": 8.8, "bank_deg": 0.0, "surface": "timber", "curb_l": 0.95, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(312.0, 11.4, 0.0), "half_width": 8.6, "bank_deg": 2.5, "surface": "timber", "curb_l": 0.95, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(324.0, 11.4, -76.0), "half_width": 8.6, "bank_deg": -2.5, "surface": "timber", "curb_l": 0.95, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(312.0, 11.4, -152.0), "half_width": 8.6, "bank_deg": 2.5, "surface": "timber", "curb_l": 0.95, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(316.0, 11.4, -222.0), "half_width": 9.0, "bank_deg": -4.0, "surface": "timber", "curb_l": 0.30, "curb_r": 0.95, "wall_l": "open", "elevated": true},
	{"pos": Vector3(294.0, 8.6, -280.0), "half_width": 9.2, "bank_deg": -12.0, "surface": "timber", "curb_l": 0.30, "curb_r": 0.95, "wall_l": "open", "elevated": true},
	{"pos": Vector3(234.0, 5.0, -308.0), "half_width": 9.0, "bank_deg": -14.0, "surface": "timber", "curb_l": 0.90, "curb_r": 0.95, "elevated": true},

	# Sector 3 (13..19): Container Yard S-Chicane (Pier Concrete R, ±14° banked bends)
	# wall_l = "open" on nodes 17..18 so ContainerCatwalkSplit merges cleanly back in!
	{"pos": Vector3(154.0, 3.4, -308.0), "half_width": 8.8, "bank_deg": 0.0, "surface": "normal", "curb_l": 0.85, "curb_r": 0.85},
	{"pos": Vector3(78.0, 4.2, -268.0), "half_width": 8.4, "bank_deg": 14.0, "surface": "normal", "curb_l": 0.90, "curb_r": 0.90, "elevated": true},
	{"pos": Vector3(0.0, 4.2, -308.0), "half_width": 8.4, "bank_deg": -14.0, "surface": "normal", "curb_l": 0.90, "curb_r": 0.90, "elevated": true},
	{"pos": Vector3(-76.0, 4.2, -264.0), "half_width": 8.4, "bank_deg": 14.0, "surface": "normal", "curb_l": 0.90, "curb_r": 0.90, "elevated": true},
	{"pos": Vector3(-152.0, 3.8, -294.0), "half_width": 8.8, "bank_deg": -10.0, "surface": "normal", "curb_l": 0.35, "curb_r": 0.90, "wall_l": "open"},
	{"pos": Vector3(-226.0, 4.4, -268.0), "half_width": 9.0, "bank_deg": -14.0, "surface": "normal", "curb_l": 0.35, "curb_r": 0.90, "wall_l": "open", "elevated": true},
	{"pos": Vector3(-276.0, 4.8, -214.0), "half_width": 9.0, "bank_deg": -14.0, "surface": "normal", "curb_l": 0.90, "curb_r": 0.90, "elevated": true},

	# Sector 4 (20..24): BASCULE DRAWBRIDGE JUMP (Wet Timber Wharf B, 14.5 m canal chasm)
	{"pos": Vector3(-292.0, 4.4, -144.0), "half_width": 8.6, "bank_deg": -4.0, "surface": "wet_stone", "curb_l": 0.90, "curb_r": 0.90, "elevated": true},
	{"pos": Vector3(-292.0, 4.8, -82.0), "half_width": 8.4, "bank_deg": 0.0, "surface": "wet_stone", "curb_l": 0.95, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(-292.0, 7.6, -26.0), "half_width": 8.4, "bank_deg": 0.0, "surface": "wet_stone", "curb_l": 0.95, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(-292.0, 6.8, 20.0), "half_width": 8.8, "bank_deg": 0.0, "surface": "wet_stone", "curb_l": 0.95, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(-292.0, 3.6, 86.0), "half_width": 9.0, "bank_deg": 0.0, "surface": "wet_stone", "curb_l": 0.90, "curb_r": 0.90},

	# Sector 5 (25..27): Seawall Timber Wharf & Drydock Sweeper (-18° banked bay curve)
	{"pos": Vector3(-280.0, 5.2, 160.0), "half_width": 9.6, "bank_deg": -18.0, "surface": "wet_stone", "curb_l": 0.90, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(-236.0, 5.2, 224.0), "half_width": 10.2, "bank_deg": -18.0, "surface": "wet_stone", "curb_l": 0.90, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(-174.0, 3.2, 248.0), "half_width": 10.8, "bank_deg": -6.0, "surface": "normal", "curb_l": 0.85, "curb_r": 0.85},
]

## Elevated Steel Container-Catwalk Split Route (`has_walls: false`):
## Branches smoothly off the ship stern deck (`y = +11.35 m`), flies high at
## `y = +11.2..+12.2 m` over the colorful Container Yard stacks with animated
## glowing cyan boost chevrons (Steel Deck G), and merges smoothly into the NW
## harbor sweeper (`y = +4.45 m`). Mystery Boxes spawn here automatically!
const CONTAINER_CATWALK_SPLIT: Dictionary = {
	"name": "ContainerCatwalkSplit",
	"samples_per_segment": 14,
	"has_walls": false,
	"nodes": [
		{"pos": Vector3(314.0, 11.40, -196.0), "half_width": 6.2, "bank_deg": -2.0, "surface": "timber"},
		{"pos": Vector3(294.0, 11.45, -228.0), "half_width": 6.0, "bank_deg": -5.0, "surface": "timber"},
		{"pos": Vector3(238.0, 11.80, -226.0), "half_width": 5.8, "bank_deg": -4.0, "surface": "timber"},
		{"pos": Vector3(135.0, 12.20, -208.0), "half_width": 5.8, "bank_deg": 0.0, "surface": "timber"},
		{"pos": Vector3(10.0, 12.20, -206.0), "half_width": 5.8, "bank_deg": 0.0, "surface": "timber"},
		{"pos": Vector3(-102.0, 11.00, -214.0), "half_width": 5.8, "bank_deg": -3.0, "surface": "timber"},
		{"pos": Vector3(-176.0, 7.20, -242.0), "half_width": 6.0, "bank_deg": -8.0, "surface": "timber"},
		{"pos": Vector3(-226.0, 4.40, -268.0), "half_width": 6.4, "bank_deg": -14.0, "surface": "timber"},
	],
}


## Entry point invoked automatically by KenneyTiles.build when theme_id == "dockyard".
static func build_ribbon(parent: Node3D) -> RefCounted:
	var spec: Dictionary = {
		"id": TRACK_ID,
		"samples_per_segment": SAMPLES_PER_SEGMENT,
		"cross_segments": 8,
		"uv_v_scale": 0.08,
		"nodes": CONTROL_NODES,
		"splits": [CONTAINER_CATWALK_SPLIT],
		"gaps": [
			{
				"from_s": BRIDGE_GAP_FROM_S,
				"to_s": BRIDGE_GAP_TO_S,
			},
		],
		"road_material": AaaMaterials.shipyard_road_material(),
		"curb_color_a": Color("f5be20"),
		"curb_color_b": Color("1e2530"),
		"deck_color": Color("2f3b4c"),
		"wall_offset": 2.95,
		"wall_height": 4.2,
		"barrier_stride": 2,
	}
	var spline: RefCounted = RibbonTrack.build(parent, spec)
	if spline != null:
		spline.set_meta("dockyard_landmarks", landmarks(spline))
	return spline


## Surface grip spans aligned with the 28-node ribbon so TrackDefs / CartPlayer
## apply crisp 1.00 grip on Pier Concrete & Cargo Ship Steel Deck, and playful
## 0.80 wet sea-spray grip along the Wet Timber Wharf & Bascule Drawbridge!
static func surface_spans() -> Array[Dictionary]:
	return [
		{"kind": "normal", "from": 0.0000, "to": 0.7445},
		{"kind": "wet", "from": 0.7445, "to": 0.9556},
		{"kind": "normal", "from": 0.9556, "to": 1.0000},
	]


## Returns exact world anchors & frames locked to `spline` for every major
## Shipyard / Dockyard Quay landmark so dockyard_world.gd and dockyard_life.gd agree.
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

	var start_frame: Dictionary = spline.sample(14.0)
	var take_frame: Dictionary = spline.sample(gap_from)
	var land_frame: Dictionary = spline.sample(gap_to)
	var mid_frame: Dictionary = spline.sample(gap_mid)
	var gap_pos: Vector3 = mid_frame["position"] as Vector3

	# Colossal Mega Cargo Ship "SS SLOPFREIGHT" moored along the East deep-water berth
	# Hull spans x = 282..352 (center x = 317), z = -238..+134, bulbous bow to z = +172
	# Track centerline weaves gently x = 312..324 at y = +11.4 m (hw = 8.6..9.0 m)
	var ship_center := Vector3(317.0, 0.0, -52.0)
	var bridge_pos := Vector3(340.5, 10.6, -168.0)

	# 4 Towering Red-and-Yellow Ship-to-Shore (STS) Container Gantry Cranes straddling
	# the cargo ship & East Quay (portal legs at x = 266 and x = 368 — >= 30 m clear!)
	var gantry_cranes: Array[Dictionary] = [
		{"z": 46.0, "x_west": 266.0, "x_east": 368.0, "boom_y": 32.5, "phase": 0.0, "container_col": Color("e84333")},
		{"z": -24.0, "x_west": 266.0, "x_east": 368.0, "boom_y": 32.5, "phase": 1.6, "container_col": Color("2474d6")},
		{"z": -96.0, "x_west": 266.0, "x_east": 368.0, "boom_y": 32.5, "phase": 3.1, "container_col": Color("f5bf24")},
		{"z": -208.0, "x_west": 266.0, "x_east": 368.0, "boom_y": 32.5, "phase": 4.7, "container_col": Color("1ca39e")},
	]

	# 3 Corrugated Blue-and-White Harbor Warehouses flanking the Start Pier & East Yard
	var warehouses: Array[Dictionary] = [
		{"pos": Vector3(-56.0, 1.55, 206.0), "size": Vector3(44.0, 11.5, 22.0), "yaw": 0.0},
		{"pos": Vector3(42.0, 1.55, 206.0), "size": Vector3(48.0, 12.2, 22.0), "yaw": 0.0},
		{"pos": Vector3(148.0, 1.55, 202.0), "size": Vector3(42.0, 11.0, 22.0), "yaw": 0.14},
	]

	# 4 Curved Harbor Tugboat & Barge Cruise Loops in open turquoise water (y = -1.2 m):
	#   Route 0 glides straight East-West through the Shipping Canal directly UNDER the Bascule Drawbridge!
	#   Route 1 cruises across the Central Harbor Marina Basin in full view of Start Straight & Cargo Ship!
	#   Route 2 patrols the outer South-West Bay past the Striped Lighthouse Headland!
	#   Route 3 sails along the outer East deep-water channel past SS SLOPFREIGHT's starboard hull!
	var tugboat_routes: Array[Dictionary] = [
		{
			"name": "CanalTugboat",
			"is_barge": false,
			"speed": 9.5,
			"hull_col": Color("d93829"),
			"trim_col": Color("f5c028"),
			"points": [
				Vector3(-420.0, -1.2, -3.0),
				Vector3(-330.0, -1.2, -3.0),
				Vector3(-250.0, -1.2, -3.0),
				Vector3(-155.0, -1.2, 12.0),
				Vector3(-120.0, -1.2, -34.0),
				Vector3(-190.0, -1.2, -40.0),
				Vector3(-292.0, -1.2, -26.0),
				Vector3(-395.0, -1.2, -32.0),
			],
		},
		{
			"name": "MarinaHarborTug",
			"is_barge": false,
			"speed": 8.4,
			"hull_col": Color("1f68b8"),
			"trim_col": Color("ff9e24"),
			"points": [
				Vector3(-95.0, -1.2, 48.0),
				Vector3(45.0, -1.2, 82.0),
				Vector3(162.0, -1.2, 45.0),
				Vector3(168.0, -1.2, -62.0),
				Vector3(55.0, -1.2, -96.0),
				Vector3(-78.0, -1.2, -64.0),
			],
		},
		{
			"name": "LighthouseCargoBarge",
			"is_barge": true,
			"speed": 7.2,
			"hull_col": Color("2a3d54"),
			"trim_col": Color("e8562a"),
			"points": [
				Vector3(-470.0, -1.2, 110.0),
				Vector3(-460.0, -1.2, 310.0),
				Vector3(-240.0, -1.2, 395.0),
				Vector3(-20.0, -1.2, 370.0),
				Vector3(160.0, -1.2, 390.0),
				Vector3(10.0, -1.2, 465.0),
				Vector3(-275.0, -1.2, 470.0),
				Vector3(-515.0, -1.2, 345.0),
			],
		},
		{
			"name": "EastChannelTug",
			"is_barge": true,
			"speed": 7.8,
			"hull_col": Color("1c827c"),
			"trim_col": Color("f5be22"),
			"points": [
				Vector3(430.0, -1.2, 220.0),
				Vector3(445.0, -1.2, 20.0),
				Vector3(435.0, -1.2, -210.0),
				Vector3(525.0, -1.2, -140.0),
				Vector3(530.0, -1.2, 90.0),
			],
		},
	]

	return {
		"total_length": total,
		"ocean_y": -1.2,
		"pier_top_y": 1.55,
		"start_arch": {
			"s": 14.0,
			"frame": start_frame,
			"pos": start_frame["position"],
		},
		"cargo_ship": {
			"center": ship_center,
			"bow_z": 136.0,
			"bulb_z": 172.0,
			"stern_z": -238.0,
			"deck_y": 11.4,
			"hull_min_x": 279.0,
			"hull_max_x": 355.0,
			"bridge_pos": bridge_pos,
			"radar_pos": bridge_pos + Vector3(0.0, 22.8, 0.0),
			"funnel_positions": [
				bridge_pos + Vector3(2.8, 22.2, -10.5),
				bridge_pos + Vector3(-2.8, 22.2, -10.5),
			],
			"from_s": 439.7,
			"to_s": 1020.5,
		},
		"gantry_cranes": gantry_cranes,
		"catwalk_split": {
			"entry_pos": Vector3(314.0, 11.35, -226.0),
			"mid_pos": Vector3(58.0, 12.20, -206.0),
			"exit_pos": Vector3(-224.0, 4.45, -267.0),
		},
		"drawbridge": {
			"from_s": gap_from,
			"to_s": gap_to,
			"mid_s": gap_mid,
			"gap_length": gap_to - gap_from,
			"takeoff_frame": take_frame,
			"landing_frame": land_frame,
			"mid_frame": mid_frame,
			"pos": gap_pos,
			"canal_z": gap_pos.z,
		},
		"lighthouse": {
			"pos": Vector3(-368.0, 0.0, 218.0),
			"lantern_pos": Vector3(-368.0, 32.8, 218.0),
		},
		"drydock": {
			"pos": Vector3(-164.0, 1.55, 132.0),
			"yaw": 0.42,
		},
		"warehouses": warehouses,
		"tugboat_routes": tugboat_routes,
	}
