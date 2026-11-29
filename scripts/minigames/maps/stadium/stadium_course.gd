extends RefCounted
## Bespoke AAA banked, variable-width 3D spline course for STADIUM CIRCUIT.
##
## Called automatically by `KenneyTiles._try_build_ribbon("stadium")` before
## `StadiumTheme.build` dresses the surrounding mega-stadium bowl.
##
## Layout overview (~2,107 m lap, 0.0..15.0 m main elevation, +18.6 m Skywalk):
##   1. Grand Championship Start/Finish Straight (y = 0.0 m, hw = 11.2 m, >200 m flat)
##   2. Turn 1-2 "Colosseum Bowl" (sweeping 180° -21° banked LEFT climb 0 -> +11.2 m)
##   3. Upper Concourse Skyway (+11.2 -> +15.0 m) + elevated Skywalk Jump Split Route
##      (branches off the infield side up to +18.6 m with glowing cyan boost chevrons)
##   4. Infield Rallycross Chicane (contrasting terracotta clay downhill S-bends +6 -> 0 m)
##   5. Turn 6-7 "Nitro Bowl" (sweeping -22° banked mega-bowl launching onto home straight)
##
## Banking sign invariant (verified against RibbonTrack):
##   `flat_r = flat_f.cross(UP)`, `r = flat_r.rotated(f, bank)`
##   -> LEFT turn (CCW in XZ): `bank_deg < 0` tilts right (+r, outside) UP.
##   -> RIGHT turn (CW in XZ): `bank_deg > 0` tilts left (-r, outside) UP.

const RibbonTrack := preload("res://scripts/minigames/tiles/ribbon_track.gd")
const AaaMaterials := preload("res://scripts/minigames/scenery/aaa_materials.gd")

## Superellipse inner concourse wall semi-axes & exponent shared with StadiumArena
## and StadiumLife so architecture hugs the circuit with >= 22 m clearance everywhere.
const BOWL_RX_IN: float = 274.0
const BOWL_RZ_IN: float = 188.0
const BOWL_SUPER_P: float = 3.2

## Rallycross clay sector lap-fraction interval (computed from spline arc length).
const RALLYCROSS_FROM: float = 0.5127
const RALLYCROSS_TO: float = 0.8680


## Evaluates a point on the stadium's superellipse bowl perimeter at `angle` (rad)
## expanded radially outward by `radius_offset` metres.
static func bowl_point(angle: float, radius_offset: float = 0.0) -> Vector2:
	var ca: float = cos(angle)
	var sa: float = sin(angle)
	var exp_val: float = 2.0 / BOWL_SUPER_P
	var rx: float = BOWL_RX_IN + radius_offset
	var rz: float = BOWL_RZ_IN + radius_offset
	var px: float = rx * signf(ca) * pow(absf(ca), exp_val)
	var pz: float = rz * signf(sa) * pow(absf(sa), exp_val)
	return Vector2(px, pz)


## Evaluates the outward unit normal of the stadium superellipse perimeter at `angle`.
static func bowl_outward(angle: float) -> Vector2:
	var p0: Vector2 = bowl_point(angle - 0.015, 0.0)
	var p1: Vector2 = bowl_point(angle + 0.015, 0.0)
	var tan_v: Vector2 = (p1 - p0).normalized()
	# Counter-clockwise perimeter tangent -> outward normal is (tan.y, -tan.x)
	var n := Vector2(tan_v.y, -tan_v.x)
	var center_dir: Vector2 = bowl_point(angle, 0.0).normalized()
	if n.dot(center_dir) < 0.0:
		n = -n
	return n.normalized()


## Returns normalized superellipse radius (<= 1.0 strictly inside the inner wall).
static func bowl_norm(wx: float, wz: float, radius_offset: float = 0.0) -> float:
	var rx: float = maxf(BOWL_RX_IN + radius_offset, 1.0)
	var rz: float = maxf(BOWL_RZ_IN + radius_offset, 1.0)
	return pow(absf(wx) / rx, BOWL_SUPER_P) + pow(absf(wz) / rz, BOWL_SUPER_P)


## Surface grip spans for TrackDefs matching the terracotta rallycross sector.
static func surface_spans() -> Array[Dictionary]:
	return [
		{"kind": "normal", "from": 0.0, "to": RALLYCROSS_FROM},
		{"kind": "dirt", "from": RALLYCROSS_FROM, "to": RALLYCROSS_TO},
		{"kind": "normal", "from": RALLYCROSS_TO, "to": 1.0},
	]


## Main ribbon builder entry point called automatically by KenneyTiles.build.
static func build_ribbon(parent: Node3D) -> RefCounted:
	var spec: Dictionary = {
		"id": "stadium",
		"samples_per_segment": 16,
		"cross_segments": 10,
		"uv_v_scale": 0.08,
		"road_material": AaaMaterials.stadium_road_material(),
		"curb_color_a": Color("e03628"),
		"curb_color_b": Color("fff9ee"),
		"curb_color_accent": Color("ffcf38"),
		"curb_gold_accent": true,
		"deck_color": Color("242b42"),
		"wall_offset": 2.65,
		"wall_height": 4.2,
		"barrier_stride": 2,
		"nodes": _main_nodes(),
		"splits": [_skywalk_jump_split()],
	}
	return RibbonTrack.build(parent, spec)


static func _main_nodes() -> Array[Dictionary]:
	return [
		# 1. Grand Championship Start/Finish Straight (z = +142, y = +0.35, heading +X)
		_node(Vector3(-58.0, 0.35, 142.0), 11.2, 0.0, "tarmac", 1.0, 1.0),
		_node(Vector3(18.0, 0.35, 142.0), 11.2, 0.0, "tarmac", 1.0, 1.0),
		_node(Vector3(98.0, 0.45, 142.0), 11.2, 0.0, "tarmac", 1.0, 1.0),
		_node(Vector3(164.0, 2.35, 134.0), 10.8, -10.0, "tarmac", 1.0, 1.0),

		# 2. Turn 1-2 "Colosseum Bowl" (sweeping 180° banked LEFT climb 2.35 -> +11.2 m)
		_node(Vector3(216.0, 4.6, 92.0), 10.6, -20.0, "tarmac", 1.0, 1.0, true),
		_node(Vector3(234.0, 6.8, 24.0), 10.6, -21.0, "tarmac", 1.0, 1.0, true),
		_node(Vector3(230.0, 9.4, -52.0), 10.4, -20.0, "tarmac", 1.0, 1.0, true),
		_node(Vector3(192.0, 11.2, -114.0), 9.6, -16.0, "tarmac", 1.0, 1.0, true),

		# 3. Upper Concourse Skyway (+11.2 -> +15.0 -> +13.4 m, heading -X)
		# wall_l = "open" along infield (+Z) side so karts smoothly enter/exit Skywalk Jump
		_node(Vector3(128.0, 12.6, -142.0), 8.8, -5.0, "tarmac", 0.5, 1.0, true, "open", "auto"),
		_node(Vector3(50.0, 14.2, -144.0), 8.4, 0.0, "tarmac", 0.35, 1.0, true, "open", "auto"),
		_node(Vector3(-34.0, 15.0, -144.0), 8.4, 0.0, "tarmac", 0.35, 1.0, true, "open", "auto"),
		_node(Vector3(-116.0, 13.4, -140.0), 8.6, 0.0, "tarmac", 0.5, 1.0, true, "open", "auto"),

		# NW Descending Banked Sweeper into the Infield
		_node(Vector3(-186.0, 10.8, -116.0), 9.2, -16.0, "tarmac", 1.0, 1.0, true),
		_node(Vector3(-226.0, 8.2, -72.0), 9.4, -18.0, "tarmac", 1.0, 1.0, true),
		_node(Vector3(-208.0, 6.2, -30.0), 9.0, -16.0, "tarmac", 1.0, 1.0, true),

		# 4. Infield Rallycross Chicane (terracotta-ochre compacted clay banked S-bends,
		#    elevated cleanly so every banked inside edge stays above GroundCollision y=0!)
		_node(Vector3(-146.0, 4.6, -58.0), 8.4, 6.0, "rallycross", 0.75, 0.75, true),
		_node(Vector3(-78.0, 3.6, -80.0), 8.0, 10.0, "rallycross", 0.7, 0.7),
		_node(Vector3(-4.0, 2.8, -62.0), 8.2, -8.0, "rallycross", 0.7, 0.7),
		_node(Vector3(68.0, 2.8, -76.0), 8.4, 10.0, "rallycross", 0.7, 0.7),
		_node(Vector3(140.0, 3.2, -46.0), 8.8, 16.0, "rallycross", 0.85, 0.85),
		_node(Vector3(156.0, 3.4, 12.0), 9.0, 17.0, "rallycross", 0.85, 0.85),
		_node(Vector3(126.0, 3.1, 58.0), 8.8, 15.0, "rallycross", 0.85, 0.85),
		_node(Vector3(62.0, 2.0, 68.0), 8.4, 6.0, "rallycross", 0.75, 0.75),
		_node(Vector3(-6.0, 1.4, 40.0), 8.0, 2.0, "rallycross", 0.75, 0.75),
		_node(Vector3(-70.0, 2.0, 10.0), 8.2, -9.0, "rallycross", 0.75, 0.75),
		_node(Vector3(-130.0, 1.8, 26.0), 8.8, 6.0, "rallycross", 0.85, 0.85),

		# 5. Turn 6-7 "Nitro Bowl" (sweeping -22° banked mega-bowl -> downhill home launch)
		_node(Vector3(-184.0, 3.2, 36.0), 9.8, -14.0, "tarmac", 1.0, 1.0, true),
		_node(Vector3(-228.0, 5.2, 66.0), 10.8, -22.0, "tarmac", 1.0, 1.0, true),
		_node(Vector3(-224.0, 5.0, 114.0), 11.0, -22.0, "tarmac", 1.0, 1.0, true),
		_node(Vector3(-176.0, 3.2, 140.0), 11.2, -14.0, "tarmac", 1.0, 1.0),
		_node(Vector3(-120.0, 0.35, 142.0), 11.2, 0.0, "tarmac", 1.0, 1.0),
	]


## Secondary elevated Skywalk Jump Split Route branching off the infield side of
## the Upper Concourse Skyway, soaring +3.6 m higher over glowing cyan boost
## chevrons, and rejoining smoothly downstream.
static func _skywalk_jump_split() -> Dictionary:
	return {
		"name": "SkywalkJumpSplit",
		"samples_per_segment": 14,
		"has_walls": false,
		"wall_height": 1.6,
		"nodes": [
			{"pos": Vector3(106.0, 13.05, -143.0), "half_width": 5.8, "bank_deg": -2.0, "surface": "boost_deck"},
			{"pos": Vector3(56.0, 15.25, -133.0), "half_width": 5.6, "bank_deg": -3.0, "surface": "boost_deck"},
			{"pos": Vector3(6.0, 18.25, -123.5), "half_width": 5.6, "bank_deg": 0.0, "surface": "boost_deck"},
			{"pos": Vector3(-38.0, 18.60, -123.5), "half_width": 5.6, "bank_deg": 0.0, "surface": "boost_deck"},
			{"pos": Vector3(-82.0, 16.05, -130.5), "half_width": 5.6, "bank_deg": 3.0, "surface": "boost_deck"},
			{"pos": Vector3(-124.0, 13.15, -139.0), "half_width": 5.8, "bank_deg": -2.0, "surface": "boost_deck"},
		],
	}


static func _node(pos: Vector3, hw: float, bank_deg: float, surface: String,
		curb_l: float = 1.0, curb_r: float = 1.0, elevated: bool = false,
		wall_l: String = "auto", wall_r: String = "auto") -> Dictionary:
	return {
		"pos": pos,
		"half_width": hw,
		"bank_deg": bank_deg,
		"surface": surface,
		"curb_l": curb_l,
		"curb_r": curb_r,
		"elevated": elevated,
		"wall_l": wall_l,
		"wall_r": wall_r,
	}
