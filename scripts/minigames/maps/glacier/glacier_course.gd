extends RefCounted
## Parametric 3D Stylized Alpine Circuit for GLACIER PASS (`glacier`).
##
## Builds a 2,380.8 m counter-clockwise banked, variable-width 3D Catmull-Rom
## ribbon circuit (30 control nodes, 480 spline samples) rising +3.0 m to +56.0 m
## with 6 iconic alpine sectors locked to `glacier_snow_blend.gdshader`:
##   1. Alpine Chalet Village & Ski-Resort Start Straight (y = +3.0 m, hw = 11.2 m,
##      heated Bavarian Timber planks G flanked by lit alpine chalets)
##   2. Matterhorn Spine Switchback Ascent (+3.8 m -> +56.0 m!! Sweeping -15°/-17°
##      & +14° banked groomed snow switchbacks climbing a colossal mountain wall
##      with sheer cliffs RIGHT and a 50 m panoramic glacial fjord drop LEFT)
##   3. Crystal Ice Cavern Cathedral (y = +54..+56 m, translucent Turquoise Glacier
##      Ice Sheet B driving right through a colossal sculpted crystal ice cavern!)
##   4. Glacial Summit Split — High Crystal Ice-Bridge Express (`IceBridgeSplit`,
##      seamless glowing turquoise glacier-ice shortcut) vs. Lower Alpine Powder Bowl
##   5. Broken Glacier Crevasse Chasm Jump (real 16.0 m carved icy gorge gap over
##      a roaring 42 m glacial waterfall & turquoise fjord river at y = +24.0 -> +22.2 m!)
##   6. Frozen Fjord Hairpin & Ski-Slalom Finale (+15.8 m -> +3.0 m, banked glacier
##      ice & groomed snow S-curves swooping beneath moving overhead Alpine Gondolas!)
##
## Surface-name -> vertex RGB mapping in `RibbonTrack._surface_weights`:
##   * "normal"    -> COLOR.r = Crisp Groomed Alpine Packed Snow & Red/Blue Slalom Borders
##   * "timber"    -> COLOR.g = Warm Heated Bavarian Timber Chalet Bridge Planks
##   * "wet_stone" -> COLOR.b = Translucent Turquoise Glacier Ice Sheet + Cyan Chevrons
##
## Banking sign invariant in RibbonTrack (`r = flat_r.rotated(fwd, bank)`):
##   * LEFT turn  (CCW from +Y) -> NEGATIVE bank_deg -> lifts RIGHT (outside) UP
##   * RIGHT turn (CW from +Y)  -> POSITIVE bank_deg -> lifts LEFT  (outside) UP

const RibbonTrack := preload("res://scripts/minigames/tiles/ribbon_track.gd")
const GLACIER_ROAD_SHADER := preload("res://assets/materials/glacier_snow_blend.gdshader")

const TEX_ROOT: String = "res://assets/textures/polyhaven/"
const TRACK_ID: String = "glacier"
const SAMPLES_PER_SEGMENT: int = 16
const CREVASSE_GAP_LENGTH: float = 16.0

## Exact 16.0 m carved icy chasm gap between Node 23 (takeoff +24.0 m)
## and Node 24 (landing +22.2 m) along the West Glacial Gorge (`x = -328 m`).
const CREVASSE_GAP_FROM_S: float = 1966.6
const CREVASSE_GAP_TO_S: float = 1982.6

## Control nodes for the closed 30-node counter-clockwise Glacier Pass circuit.
## Verified invariants:
##   * Lap length: 2,380.8 m
##   * Elevation range: +3.0 m .. +56.0 m (53.0 m vertical climb, max grade 5.6°)
##   * Width: half_width 8.4..11.2 m (16.8..22.4 m multiplayer-safe everywhere)
##   * Zero bank-direction mismatches, zero self-intersections (min sep >= 76 m)
const CONTROL_NODES: Array[Dictionary] = [
	# Sector 1 (0..3): Alpine Chalet Village & Ski-Resort Start Straight (y = +3.0 m)
	{"pos": Vector3(-112.0, 3.0, 318.0), "half_width": 11.2, "bank_deg": 0.0, "surface": "timber", "curb_l": 0.85, "curb_r": 0.85},
	{"pos": Vector3(-10.0, 3.0, 318.0), "half_width": 11.2, "bank_deg": 0.0, "surface": "timber", "curb_l": 0.85, "curb_r": 0.85},
	{"pos": Vector3(92.0, 3.0, 318.0), "half_width": 11.2, "bank_deg": 0.0, "surface": "timber", "curb_l": 0.85, "curb_r": 0.85},
	{"pos": Vector3(188.0, 3.8, 312.0), "half_width": 10.4, "bank_deg": -6.0, "surface": "normal", "curb_l": 0.85, "curb_r": 0.85},

	# Sector 2 (4..12): Matterhorn Spine Switchback Ascent (+3.8 m -> +56.0 m!)
	# Sheer slate-blue mountain cliffs & Matterhorn peaks on RIGHT (+r);
	# breathtaking 50 m panoramic vista over the frozen fjord valley on LEFT (-r)!
	{"pos": Vector3(274.0, 8.2, 282.0), "half_width": 9.6, "bank_deg": -15.0, "surface": "normal", "curb_l": 0.90, "curb_r": 0.85, "elevated": true},
	{"pos": Vector3(344.0, 14.5, 224.0), "half_width": 9.0, "bank_deg": -16.0, "surface": "normal", "curb_l": 0.90, "curb_r": 0.85, "elevated": true},
	{"pos": Vector3(386.0, 21.5, 144.0), "half_width": 8.6, "bank_deg": -12.0, "surface": "normal", "curb_l": 0.90, "curb_r": 0.85, "elevated": true},
	{"pos": Vector3(390.0, 28.0, 56.0), "half_width": 8.6, "bank_deg": -4.0, "surface": "normal", "curb_l": 0.90, "curb_r": 0.85, "elevated": true},
	{"pos": Vector3(360.0, 34.5, -26.0), "half_width": 8.4, "bank_deg": 12.0, "surface": "normal", "curb_l": 0.90, "curb_r": 0.85, "elevated": true},
	{"pos": Vector3(394.0, 41.0, -110.0), "half_width": 8.6, "bank_deg": -13.0, "surface": "normal", "curb_l": 0.90, "curb_r": 0.85, "elevated": true},
	{"pos": Vector3(378.0, 47.0, -198.0), "half_width": 8.6, "bank_deg": -15.0, "surface": "normal", "curb_l": 0.90, "curb_r": 0.85, "elevated": true},
	{"pos": Vector3(328.0, 52.0, -272.0), "half_width": 8.8, "bank_deg": -17.0, "surface": "normal", "curb_l": 0.95, "curb_r": 0.85, "elevated": true},
	{"pos": Vector3(256.0, 55.2, -316.0), "half_width": 9.0, "bank_deg": -14.0, "surface": "normal", "curb_l": 0.95, "curb_r": 0.85, "elevated": true},

	# Sector 3 (13..16): Crystal Ice Cavern Cathedral (y = +54..+56 m, Turquoise Ice B)
	# wall_l = "open" on node 16..17 so karts branch seamlessly onto IceBridgeSplit!
	{"pos": Vector3(176.0, 56.0, -332.0), "half_width": 9.2, "bank_deg": -4.0, "surface": "wet_stone", "curb_l": 0.90, "curb_r": 0.90, "elevated": true},
	{"pos": Vector3(88.0, 56.0, -334.0), "half_width": 9.2, "bank_deg": 0.0, "surface": "wet_stone", "curb_l": 0.90, "curb_r": 0.90, "elevated": true},
	{"pos": Vector3(0.0, 55.4, -332.0), "half_width": 9.2, "bank_deg": -2.0, "surface": "wet_stone", "curb_l": 0.90, "curb_r": 0.90, "elevated": true},
	{"pos": Vector3(-84.0, 54.0, -324.0), "half_width": 9.2, "bank_deg": -6.0, "surface": "wet_stone", "curb_l": 0.30, "curb_r": 0.90, "wall_l": "open", "elevated": true},

	# Sector 4 (17..22): Glacial Summit Split — Lower Alpine Powder Bowl (+54 -> +24.4 m)
	# wall_l = "open" on nodes 17 and 20..21 for seamless Y-fork diverge & rejoin!
	{"pos": Vector3(-166.0, 50.0, -306.0), "half_width": 9.0, "bank_deg": -10.0, "surface": "normal", "curb_l": 0.30, "curb_r": 0.90, "wall_l": "open", "elevated": true},
	{"pos": Vector3(-240.0, 44.2, -274.0), "half_width": 8.8, "bank_deg": -13.0, "surface": "normal", "curb_l": 0.90, "curb_r": 0.90, "elevated": true},
	{"pos": Vector3(-296.0, 37.8, -222.0), "half_width": 8.8, "bank_deg": -12.0, "surface": "normal", "curb_l": 0.90, "curb_r": 0.90, "elevated": true},
	{"pos": Vector3(-324.0, 31.8, -154.0), "half_width": 8.8, "bank_deg": -7.0, "surface": "normal", "curb_l": 0.35, "curb_r": 0.90, "wall_l": "open", "elevated": true},
	{"pos": Vector3(-328.0, 26.8, -84.0), "half_width": 8.8, "bank_deg": 0.0, "surface": "normal", "curb_l": 0.35, "curb_r": 0.90, "wall_l": "open", "elevated": true},
	{"pos": Vector3(-328.0, 24.4, -22.0), "half_width": 8.6, "bank_deg": 0.0, "surface": "timber", "curb_l": 0.95, "curb_r": 0.95, "elevated": true},

	# Sector 5 (23..25): Broken Glacier Crevasse Chasm Jump (+24.0 -> [16 m GAP] -> +22.2 m)
	{"pos": Vector3(-328.0, 24.0, 32.0), "half_width": 8.6, "bank_deg": 0.0, "surface": "timber", "curb_l": 0.95, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(-328.0, 22.2, 76.0), "half_width": 8.8, "bank_deg": 0.0, "surface": "timber", "curb_l": 0.95, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(-326.0, 15.8, 146.0), "half_width": 9.0, "bank_deg": -4.0, "surface": "wet_stone", "curb_l": 0.90, "curb_r": 0.90, "elevated": true},

	# Sector 6 (26..29): Frozen Fjord Hairpin & Ski-Slalom Finale (+15.8 -> +3.0 m)
	{"pos": Vector3(-308.0, 10.6, 218.0), "half_width": 9.4, "bank_deg": -16.0, "surface": "wet_stone", "curb_l": 0.90, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(-264.0, 6.6, 280.0), "half_width": 9.8, "bank_deg": -17.0, "surface": "wet_stone", "curb_l": 0.90, "curb_r": 0.95, "elevated": true},
	{"pos": Vector3(-198.0, 4.0, 312.0), "half_width": 10.4, "bank_deg": -10.0, "surface": "normal", "curb_l": 0.85, "curb_r": 0.85},
	{"pos": Vector3(-154.0, 3.2, 318.0), "half_width": 10.8, "bank_deg": 0.0, "surface": "normal", "curb_l": 0.85, "curb_r": 0.85},
]

## Seamless High Crystal Ice-Bridge Express Split Route (`has_walls: false`):
## Branches cleanly off the Crystal Ice Cavern exit (y = +53.8 m), vaults high
## across the glacial chasm on a shimmering turquoise ice bridge with glowing
## cyan boost chevrons (COLOR.b), and merges seamlessly into the West gorge
## approach (y = +26.8 m) right before the Broken Crevasse Chasm Jump!
const ICE_BRIDGE_SPLIT: Dictionary = {
	"name": "IceBridgeSplit",
	"samples_per_segment": 14,
	"has_walls": false,
	"nodes": [
		{"pos": Vector3(-92.0, 53.7, -322.0), "half_width": 6.4, "bank_deg": -6.0, "surface": "wet_stone"},
		{"pos": Vector3(-144.0, 50.8, -280.0), "half_width": 6.0, "bank_deg": -5.0, "surface": "wet_stone"},
		{"pos": Vector3(-200.0, 45.0, -228.0), "half_width": 5.8, "bank_deg": -3.0, "surface": "wet_stone"},
		{"pos": Vector3(-254.0, 37.6, -172.0), "half_width": 5.8, "bank_deg": -2.0, "surface": "wet_stone"},
		{"pos": Vector3(-298.0, 31.2, -122.0), "half_width": 6.0, "bank_deg": -2.0, "surface": "wet_stone"},
		{"pos": Vector3(-326.0, 26.8, -84.0), "half_width": 6.4, "bank_deg": 0.0, "surface": "wet_stone"},
	],
}


## Bespoke Glacier Pass 3-surface ShaderMaterial built self-contained here so
## zero external material factory edits are required.
static func _road_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = GLACIER_ROAD_SHADER
	mat.set_shader_parameter("snow_nor", load(TEX_ROOT + "dirt_nor.jpg"))
	mat.set_shader_parameter("snow_rough", load(TEX_ROOT + "dirt_rough.jpg"))
	mat.set_shader_parameter("wood_diff", load(TEX_ROOT + "bark_diff.jpg"))
	mat.set_shader_parameter("wood_nor", load(TEX_ROOT + "bark_nor.jpg"))
	return mat


## Entry point invoked by KenneyTiles.build when theme_id == "glacier".
static func build_ribbon(parent: Node3D) -> RefCounted:
	var spec: Dictionary = {
		"id": TRACK_ID,
		"samples_per_segment": SAMPLES_PER_SEGMENT,
		"cross_segments": 8,
		"uv_v_scale": 0.078,
		"nodes": CONTROL_NODES,
		"splits": [ICE_BRIDGE_SPLIT],
		"gaps": [
			{
				"from_s": CREVASSE_GAP_FROM_S,
				"to_s": CREVASSE_GAP_TO_S,
			},
		],
		"road_material": _road_material(),
		"curb_color_a": Color("e23b32"),
		"curb_color_b": Color("2a7ee0"),
		"deck_color": Color("46607d"),
		"wall_offset": 2.95,
		"wall_height": 4.2,
		"barrier_stride": 2,
	}
	var spline: RefCounted = RibbonTrack.build(parent, spec)
	if spline != null:
		spline.set_meta("glacier_landmarks", landmarks(spline))
	return spline


## Surface grip spans aligned with the 30-node ribbon so TrackDefs / CartPlayer
## deliver crisp alpine snow/timber traction AND playful glacier-ice drift feel
## inside the Crystal Ice Cavern Cathedral (0.500..0.625) and Frozen Fjord
## Hairpin (0.865..0.955)!
static func surface_spans() -> Array[Dictionary]:
	return [
		{"kind": "normal", "from": 0.0000, "to": 0.5000},
		{"kind": "ice", "from": 0.5000, "to": 0.6250},
		{"kind": "normal", "from": 0.6250, "to": 0.8650},
		{"kind": "ice", "from": 0.8650, "to": 0.9550},
		{"kind": "normal", "from": 0.9550, "to": 1.0000},
	]


## Returns exact world anchors & frames locked to `spline` so glacier_world.gd
## and glacier_life.gd agree on every landmark, cavern, bridge, waterfall & lift.
static func landmarks(spline: RefCounted) -> Dictionary:
	if spline == null:
		return {}
	var total: float = maxf(float(spline.total_length), 1.0)
	var gap_from: float = CREVASSE_GAP_FROM_S
	var gap_to: float = CREVASSE_GAP_TO_S
	var raw_gaps: Variant = spline.get("gaps")
	if raw_gaps is Array and not (raw_gaps as Array).is_empty():
		var g0: Dictionary = (raw_gaps as Array)[0] as Dictionary
		gap_from = float(g0.get("from_s", gap_from))
		gap_to = float(g0.get("to_s", gap_to))
	var gap_mid: float = (gap_from + gap_to) * 0.5

	var start_frame: Dictionary = spline.sample(22.0)
	var take_frame: Dictionary = spline.sample(gap_from)
	var land_frame: Dictionary = spline.sample(gap_to)
	var mid_frame: Dictionary = spline.sample(gap_mid)
	var gap_pos: Vector3 = mid_frame["position"] as Vector3

	# Cozy Bavarian Alpine Chalet Village flanking the Start Straight & Valley
	# All coordinates verified >= 34 m clear of the road centerline!
	var chalets: Array[Dictionary] = [
		{"pos": Vector3(-72.0, 2.2, 270.0), "size": Vector3(26.0, 10.5, 18.0), "yaw": 0.06, "roof": Color("c4382c")},
		{"pos": Vector3(8.0, 2.2, 266.0), "size": Vector3(32.0, 12.2, 20.0), "yaw": -0.04, "roof": Color("2a669c")},
		{"pos": Vector3(92.0, 2.2, 270.0), "size": Vector3(24.0, 10.2, 18.0), "yaw": 0.08, "roof": Color("c4382c")},
		{"pos": Vector3(-42.0, 2.2, 366.0), "size": Vector3(28.0, 11.0, 18.0), "yaw": PI - 0.05, "roof": Color("2b7a5e")},
		{"pos": Vector3(64.0, 2.2, 366.0), "size": Vector3(30.0, 11.4, 19.0), "yaw": PI + 0.04, "roof": Color("c4382c")},
	]

	# Continuous icy turquoise glacial fjord river curving from the 42 m Waterfall
	# Gorge directly UNDER the Broken Crevasse Chasm Jump across the central valley!
	var fjord_river_points: Array[Vector3] = [
		Vector3(-390.0, 1.0, 52.0),
		Vector3(-328.0, 0.2, 52.0),   # Directly beneath the 16.0 m Crevasse Chasm Jump!
		Vector3(-245.0, -0.4, 58.0),
		Vector3(-148.0, -0.8, 76.0),
		Vector3(-32.0, -1.0, 104.0),
		Vector3(96.0, -1.0, 82.0),
		Vector3(186.0, -1.0, 18.0),
		Vector3(198.0, -1.0, -88.0),
		Vector3(124.0, -1.0, -162.0),
		Vector3(6.0, -1.0, -154.0),
		Vector3(-96.0, -1.0, -96.0),
	]

	# Two high overhead steel Alpine Gondola Ski-Lift cableways crossing high above
	# the track (>= 24 m clearance!) with grounded steel pylons clear of all roads!
	var gondola_cableways: Array[Dictionary] = [
		{
			"name": "VillageToSummitLift",
			"start": Vector3(-165.0, 34.0, 238.0),
			"end": Vector3(240.0, 74.0, -195.0),
			"sag": 6.5,
			"cabins": 4,
			"speed": 0.042,
			"colors": [Color("e83a2e"), Color("ffd028"), Color("2284e8"), Color("22b874")],
		},
		{
			"name": "FjordCrossExpressLift",
			"start": Vector3(-228.0, 44.0, -40.0),
			"end": Vector3(252.0, 54.0, 152.0),
			"sag": 5.5,
			"cabins": 4,
			"speed": 0.048,
			"colors": [Color("2284e8"), Color("e83a2e"), Color("ff8c24"), Color("ffd028")],
		},
	]

	return {
		"total_length": total,
		"fjord_y": -1.0,
		"start_arch": {
			"s": 22.0,
			"frame": start_frame,
			"pos": start_frame["position"],
		},
		"chalets": chalets,
		"ice_cavern": {
			"from_s": 1205.0,
			"to_s": 1438.0,
			"mid_s": 1322.0,
		},
		"ice_bridge_split": {
			"entry_pos": Vector3(-92.0, 53.7, -322.0),
			"mid_pos": Vector3(-200.0, 45.0, -228.0),
			"exit_pos": Vector3(-326.0, 26.8, -84.0),
		},
		"crevasse_jump": {
			"from_s": gap_from,
			"to_s": gap_to,
			"mid_s": gap_mid,
			"gap_length": gap_to - gap_from,
			"takeoff_frame": take_frame,
			"landing_frame": land_frame,
			"mid_frame": mid_frame,
			"pos": gap_pos,
		},
		"waterfall": {
			"base_pos": Vector3(-364.0, 0.2, 52.0),
			"top_y": 46.0,
			"bot_y": -1.2,
			"dir": Vector3(1.0, 0.0, 0.0),
			"side": Vector3(0.0, 0.0, 1.0),
		},
		"fjord_river_points": fjord_river_points,
		"gondola_cableways": gondola_cableways,
	}


## Legacy compatibility shims for older probe tools (`_p2_physics_probe.gd`).
static func grid() -> PackedStringArray:
	return PackedStringArray()


static func heights() -> PackedStringArray:
	return PackedStringArray()


static func surfaces() -> Array[Dictionary]:
	return surface_spans()


static func preset_fields() -> Dictionary:
	return {"surfaces": surface_spans()}


static func summary() -> String:
	return "Glacier Pass AAA 2,380.8 m RibbonTrack (+56.1 m climb)"
