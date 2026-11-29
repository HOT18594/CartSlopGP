extends RefCounted
## Monumental AAA stylized desert-mesa world & landmark builder for
## SUNSET CANYON (`canyon`).
##
## Builds every iconic red-rock canyon landmark anchored to CanyonCourse.landmarks:
##   1. 360° Towering 100-170 m Multi-Tiered Stratified Red-Rock Mesas, Colossal
##      Flat-Topped Plateaus, Sculpted Hoodoo Spires & Warm Sunset Cumulus Clouds
##   2. Continuous Sculpted 3D Canyon Floor & Stratified Plateau Terrain Grid
##      strictly carved >= 1.2 m below every banked main-road and split-route edge
##      and recessed into the Turquoise Canyon River Gorge & Oasis Lagoon
##   3. Realistic Turquoise Canyon River, Central Oasis Lagoon & Cascading 32 m
##      Desert-Oasis Waterfall with Multi-Tiered Red-Rock Amphitheater Cliffs
##   4. Colossal Drive-Through Natural Sandstone Rock Arch spanning Eagle Rim
##      Sky-Plateau (>= 15.5 m vertical & >= 6.5 m lateral clearance!)
##   5. Towering Old-West Wooden Mine Trestle Gorge Bridge framing the 15.5 m
##      chasm jump + Golden Approach Boost Strip + High Cliffside Railroad Viaduct
##   6. Grand Mesa Switchback 140 m Cliff Walls, Rattlesnake Slot-Canyon 85 m
##      Striped Walls, Exact Banked Viaduct Piers (soffit-locked!) & Rim Split Piers
##   7. Monumental "SUNSET CANYON" Old-West Timber & Stone Start/Finish Arch,
##      Pueblo Adobe Lookouts, Gold-Mine Portals, Railroad Water Towers, Trail
##      Lantern Guardrails, Saguaro Cacti, Agave Clusters & Oasis Date Palms
##
## Invariants enforced:
##   * ALL materials use CULL_DISABLED (zero invisible backfaces!)
##   * ZERO dark diffuse texture multiplication (white base + triplanar normal map)
##   * ZERO extra physics body colliders near the track (RibbonTrack owns collisions!)
##   * Exact banked soffit pier math (`-u * (DECK_THICKNESS + 0.65)`, `col_top_y = att.y - 0.14`)

const CanyonCourse := preload("res://scripts/minigames/maps/canyon/canyon_course.gd")
const AaaMaterials := preload("res://scripts/minigames/scenery/aaa_materials.gd")
const PropBatch := preload("res://scripts/minigames/scenery/prop_batch.gd")
const SceneryKit := preload("res://scripts/minigames/scenery/scenery_kit.gd")
const RibbonTrack := preload("res://scripts/minigames/tiles/ribbon_track.gd")

const SEED: int = 20261201
const TERRAIN_EXTENT: float = 680.0
const TERRAIN_SUBDIVS: int = 96
const RIVER_Y: float = -1.2

## Rich stratified red-rock palette (terracotta, burnt sienna, warm ochre, desert cream)
const STRATA_PALETTE: Array[Color] = [
	Color("a84428"),  # Deep Burnt Sienna
	Color("c85e36"),  # Iconic Canyon Terracotta
	Color("db8b48"),  # Sunlit Warm Ochre
	Color("e0b482"),  # Desert Cream-Sand Band
	Color("b94e2c"),  # Rust Red Sandstone
	Color("d4743e"),  # Amber Mesa Band
]


static func build(holder: Node3D, spline: RefCounted) -> Dictionary:
	var stats: Dictionary = {
		"objects": 0,
		"draws": 0,
		"mesas": 0,
		"arches": 1,
		"cliffs": 0,
		"barriers": 0,
		"palms": 0,
		"cacti": 0,
		"props": 0,
		"lap": 0.0,
		"elevation": 48.0,
	}
	var context: Dictionary = {
		"stats": stats,
		"train_route": [],
		"windmill_anchors": [],
		"pumpjack_anchors": [],
		"dust_devil_zones": [],
		"eagle_zones": [],
		"bird_sites": [],
		"lantern_positions": [],
		"palm_crown_anchors": [],
	}
	if holder == null or spline == null:
		return context

	var lm: Dictionary = CanyonCourse.landmarks(spline)
	var river_pts: Array[Vector3] = []
	for pt_v: Variant in lm.get("river_points", []) as Array:
		if pt_v is Vector3:
			river_pts.append(pt_v as Vector3)

	var rng := RandomNumberGenerator.new()
	rng.seed = SEED

	# Crisp stylized double-sided materials (CULL_DISABLED + vertex color,
	# ZERO dark diffuse texture multiplication, metallic = 0.0!).
	var rock_mat: StandardMaterial3D = AaaMaterials.textured_material(
		"", "concrete_floor_worn_001_nor.jpg",
		Color.WHITE, Vector3(0.11, 0.11, 0.11), 0.84, 0.0, true)
	rock_mat.normal_scale = 0.42
	var timber_mat: StandardMaterial3D = AaaMaterials.textured_material(
		"", "bark_nor.jpg",
		Color.WHITE, Vector3(0.30, 0.30, 0.30), 0.78, 0.0, true)
	timber_mat.normal_scale = 0.42
	var adobe_mat: StandardMaterial3D = AaaMaterials.textured_material(
		"", "concrete_floor_worn_001_nor.jpg",
		Color.WHITE, Vector3(0.20, 0.20, 0.20), 0.82, 0.0, true)
	adobe_mat.normal_scale = 0.36
	var metal_mat: StandardMaterial3D = SceneryKit.vertex_material()
	metal_mat.roughness = 0.56
	metal_mat.metallic = 0.0

	_build_horizon_mesas_hoodoos_and_clouds(holder, rng, stats)
	_build_sculpted_canyon_terrain(holder, spline, lm, river_pts, stats)
	_build_turquoise_river_and_waterfall(holder, lm, river_pts, rock_mat, rng, stats)
	_build_canyon_cliffs_slot_walls_and_arch(holder, spline, lm, rock_mat, context, rng, stats)
	_build_mine_trestle_jump_and_railroad_viaduct(holder, spline, lm, timber_mat, rock_mat, metal_mat, context, stats)
	_build_start_arch_rails_and_viaduct_piers(holder, spline, lm, river_pts, timber_mat, rock_mat, metal_mat, context, stats)
	_build_pueblos_mines_towers_and_desert_flora(holder, spline, lm, river_pts, adobe_mat, timber_mat, rock_mat, context, rng, stats)

	context["train_route"] = lm.get("train_route", [])
	context["dust_devil_zones"] = lm.get("dust_devil_zones", [])
	context["eagle_zones"] = [
		{"center": Vector3(20.0, 92.0, -30.0), "rx": 180.0, "rz": 150.0},
		{"center": Vector3(-160.0, 86.0, 40.0), "rx": 140.0, "rz": 125.0},
		{"center": Vector3(180.0, 98.0, -140.0), "rx": 155.0, "rz": 130.0},
	]

	stats["lap"] = float(spline.total_length)
	stats["elevation"] = 48.0
	stats["objects"] = int(stats["mesas"]) + int(stats["cliffs"]) + int(stats["barriers"]) \
		+ int(stats["palms"]) + int(stats["cacti"]) + int(stats["props"]) + 48
	stats["draws"] = _count_draws(holder)
	return context


# --------------------------------------------------------------------------
# Shared Terrain Height & Split-Route Clearance Math (ZERO track pokes!)
# --------------------------------------------------------------------------


static func base_canyon_height_at(wx: float, wz: float, river_pts: Array[Vector3]) -> float:
	# Gentle desert canyon floor undulations in central valley (y = 0.6..2.8 m)
	var roll: float = sin(wx * 0.013 + 0.5) * cos(wz * 0.011 - 0.4) * 1.35 \
		+ sin(wx * 0.029 - wz * 0.024) * 0.65
	var base_y: float = 1.4 + roll

	# Rise dramatically toward outer stratified canyon rim & northern mesa plateau!
	var north_plateau: float = smoothstep(-210.0, -360.0, wz) * 34.0
	var east_rise: float = smoothstep(320.0, 520.0, wx) * 30.0
	var west_rise: float = smoothstep(-360.0, -540.0, wx) * 26.0
	var south_rise: float = smoothstep(340.0, 540.0, wz) * 20.0
	base_y += north_plateau + east_rise + west_rise + south_rise

	# Carve continuous deep canyon river gorge along river_pts & Central Oasis Lagoon
	var min_rd: float = INF
	for i in range(river_pts.size() - 1):
		var a: Vector3 = river_pts[i]
		var b: Vector3 = river_pts[i + 1]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var ap := Vector2(wx - a.x, wz - a.z)
		var t: float = clampf(ap.dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		var c := Vector2(a.x, a.z) + ab * t
		min_rd = minf(min_rd, Vector2(wx - c.x, wz - c.y).length())

	var lagoon_d: float = Vector2((wx - 22.0) * 0.72, wz - 156.0).length()
	var pool_d: float = Vector2(wx + 366.0, wz - 224.0).length()
	var river_carve: float = 1.0 - smoothstep(16.0, 42.0, min_rd)
	var lagoon_carve: float = 1.0 - smoothstep(32.0, 74.0, lagoon_d)
	var pool_carve: float = 1.0 - smoothstep(20.0, 48.0, pool_d)
	var water_carve: float = maxf(river_carve, maxf(lagoon_carve, pool_carve))
	return lerpf(base_y, -4.4, water_carve)


static func split_route_closest(wx: float, wz: float, spline: RefCounted) -> Dictionary:
	var best_d: float = INF
	var best_y: float = 0.0
	var best_hw: float = 6.0
	var best_bank: float = 0.0
	if spline == null:
		return {"distance": best_d, "y": best_y, "half_width": best_hw, "bank_rad": best_bank}
	var raw_splits: Variant = spline.get("split_routes")
	if not (raw_splits is Array):
		return {"distance": best_d, "y": best_y, "half_width": best_hw, "bank_rad": best_bank}
	for route_v: Variant in raw_splits as Array:
		if not (route_v is Dictionary):
			continue
		var route: Dictionary = route_v as Dictionary
		var pts: PackedVector3Array = route.get("points", PackedVector3Array()) as PackedVector3Array
		var hws: PackedFloat32Array = route.get("half_widths", PackedFloat32Array()) as PackedFloat32Array
		var banks: PackedFloat32Array = route.get("bank_rads", PackedFloat32Array()) as PackedFloat32Array
		for i in range(pts.size() - 1):
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			var ab := Vector2(b.x - a.x, b.z - a.z)
			var ap := Vector2(wx - a.x, wz - a.z)
			var t: float = clampf(ap.dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
			var c := Vector2(a.x, a.z) + ab * t
			var d: float = Vector2(wx - c.x, wz - c.y).length()
			if d < best_d:
				best_d = d
				best_y = lerpf(a.y, b.y, t)
				best_hw = lerpf(hws[i], hws[i + 1], t) if i + 1 < hws.size() else 6.0
				best_bank = lerpf(banks[i], banks[i + 1], t) if i + 1 < banks.size() else 0.0
	return {"distance": best_d, "y": best_y, "half_width": best_hw, "bank_rad": best_bank}


## Exact sculpted canyon terrain height guaranteed >= 1.2 m strictly BELOW every
## banked main-road edge AND RimMesaSplit edge, and deeply carved under the
## Old-West Mine Trestle Gorge Jump so the Turquoise River shines clearly below!
static func sculpted_terrain_height_at(wx: float, wz: float, spline: RefCounted,
		river_pts: Array[Vector3]) -> float:
	var ty: float = base_canyon_height_at(wx, wz, river_pts)
	if spline == null:
		return ty

	var cl: Dictionary = spline.plan_closest(Vector3(wx, 0.0, wz))
	var rd: float = float(cl["distance"])
	var rs: float = float(cl["s"])
	var over_trestle_gorge: bool = rs >= 1898.0 and rs <= 1995.0

	if not over_trestle_gorge and rd < 44.0:
		var road_y: float = float(spline.height_at(rs))
		var bank_rad: float = float(spline.bank_at(rs)) if spline.has_method("bank_at") else 0.0
		var hw: float = float(spline.half_width_at(rs)) if spline.has_method("half_width_at") else 9.5
		var bank_drop: float = absf(sin(bank_rad)) * (hw + 3.0) + 1.95
		var target_y: float = road_y - bank_drop - 0.50
		# Only pull terrain DOWN or blend gentle terraced roadbeds (keep gorge drop dramatic!)
		if ty > target_y:
			var blend: float = 1.0 - smoothstep(18.0, 44.0, rd)
			ty = lerpf(ty, target_y, blend)
		if rd < hw + 16.0:
			ty = minf(ty, target_y)
	elif over_trestle_gorge and rd < 34.0:
		ty = minf(ty, -4.2)

	# Strictly depress below every RimMesaSplit edge so ZERO terrain ever pokes!
	var sc: Dictionary = split_route_closest(wx, wz, spline)
	var sd: float = float(sc["distance"])
	if sd < 34.0:
		var sy: float = float(sc["y"])
		var shw: float = float(sc["half_width"])
		var sbank: float = float(sc["bank_rad"])
		var sdrop: float = absf(sin(sbank)) * (shw + 2.6) + 2.10
		var s_target: float = sy - sdrop
		if ty > s_target:
			var sblend: float = 1.0 - smoothstep(14.0, 34.0, sd)
			ty = lerpf(ty, s_target, sblend)
		if sd < shw + 15.0:
			ty = minf(ty, s_target)

	return ty


# --------------------------------------------------------------------------
# 1. 360° Towering 100-170 m Stratified Red-Rock Mesas, Plateaus & Hoodoos
# --------------------------------------------------------------------------


static func _build_horizon_mesas_hoodoos_and_clouds(parent: Node3D,
		rng: RandomNumberGenerator, stats: Dictionary) -> void:
	var mesa_batch := PropBatch.new()
	var hoodoo_batch := PropBatch.new()

	# Two colossal concentric rings of flat-topped Monument-Valley style mesas:
	#   Inner Hero Ring (r = 560..690 m, height 105..148 m)
	#   Outer Grand Horizon Ring (r = 860..1120 m, height 135..178 m)
	var rings: Array[Dictionary] = [
		{"count": 20, "r_min": 565.0, "r_max": 685.0, "h_min": 102.0, "h_max": 146.0, "w_min": 95.0, "w_max": 165.0, "haze": 0.0},
		{"count": 24, "r_min": 860.0, "r_max": 1100.0, "h_min": 132.0, "h_max": 176.0, "w_min": 145.0, "w_max": 240.0, "haze": 0.28},
	]
	var haze_col := Color("d98c62")
	for r_idx in rings.size():
		var rd: Dictionary = rings[r_idx]
		var cnt: int = int(rd["count"])
		var haze: float = float(rd["haze"])
		for i in cnt:
			var ang: float = TAU * float(i) / float(cnt) + float(r_idx) * 0.17 + rng.randf_range(-0.07, 0.07)
			var dist: float = rng.randf_range(float(rd["r_min"]), float(rd["r_max"]))
			var cx: float = cos(ang) * dist
			var cz: float = sin(ang) * dist
			var h: float = rng.randf_range(float(rd["h_min"]), float(rd["h_max"]))
			var rad: float = rng.randf_range(float(rd["w_min"]), float(rd["w_max"]))
			_add_stratified_mesa(mesa_batch, Vector3(cx, -18.0, cz), rad, h, ang + PI * 0.5, haze, haze_col, rng)
			stats["mesas"] = int(stats["mesas"]) + 1

	# Sculpted Monument-Valley Hoodoo Rock Spires & Balanced Buttes around outer rim!
	for hi in 22:
		var ang: float = TAU * float(hi) / 22.0 + rng.randf_range(-0.10, 0.10)
		var dist: float = rng.randf_range(445.0, 555.0)
		var hx: float = cos(ang) * dist
		var hz: float = sin(ang) * dist
		var hh: float = rng.randf_range(38.0, 74.0)
		var hr: float = rng.randf_range(10.0, 18.0)
		_add_hoodoo_spire(hoodoo_batch, Vector3(hx, -8.0, hz), hr, hh, rng)
		stats["mesas"] = int(stats["mesas"]) + 1

	mesa_batch.flush_to(parent, "SunsetCanyonMonumentMesas", false, SceneryKit.vertex_material())
	hoodoo_batch.flush_to(parent, "SunsetCanyonHoodooSpires", true, SceneryKit.vertex_material())

	# Warm Golden-Peach Stylized Cumulus Sunset Clouds drifting high above the mesas!
	var puff := SphereMesh.new()
	puff.radius = 1.0
	puff.height = 1.50
	puff.radial_segments = 10
	puff.rings = 6
	var cloud_xforms: Array = []
	for c_i in 32:
		var ang: float = TAU * float(c_i) / 32.0 + rng.randf_range(-0.08, 0.08)
		var dist: float = rng.randf_range(310.0, 940.0)
		var cy: float = rng.randf_range(135.0, 210.0)
		var base_sc: float = rng.randf_range(18.0, 34.0)
		var c_basis := Basis(Vector3.UP, rng.randf() * TAU)
		var center := Vector3(cos(ang) * dist, cy, sin(ang) * dist)
		var offsets: Array[Vector4] = [
			Vector4(0.0, 0.12, 0.0, 1.0),
			Vector4(-0.96, -0.05, 0.20, 0.78),
			Vector4(0.94, -0.08, -0.16, 0.80),
			Vector4(0.28, 0.42, -0.12, 0.68),
			Vector4(-0.36, 0.36, 0.24, 0.62),
		]
		for pf: Vector4 in offsets:
			var off: Vector3 = c_basis * Vector3(pf.x * base_sc, pf.y * base_sc * 0.46, pf.z * base_sc * 0.72)
			var sc_v := Vector3(pf.w * base_sc * 1.28, pf.w * base_sc * 0.54, pf.w * base_sc * 0.90)
			cloud_xforms.append(Transform3D(c_basis.scaled(sc_v), center + off))
	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.albedo_color = Color("ffe6c2")
	cloud_mat.roughness = 0.94
	cloud_mat.emission_enabled = true
	cloud_mat.emission = Color("ffba7a")
	cloud_mat.emission_energy_multiplier = 0.30
	parent.add_child(SceneryKit.multimesh(puff, cloud_mat, cloud_xforms, "SunsetCanyonClouds", false))


static func _add_stratified_mesa(batch: PropBatch, base_center: Vector3, base_rad: float,
		height: float, yaw: float, haze: float, haze_col: Color, rng: RandomNumberGenerator) -> void:
	# Multi-tiered flat-topped Monument Valley mesa:
	#   Tier 0: Broad talus apron slope (0%..34% height)
	#   Tier 1: Sheer stepped terracotta cliff face (34%..68% height)
	#   Tier 2: Cream-ochre sandstone band (68%..84% height)
	#   Tier 3: Caprock crown & flat mesa plateau top (84%..100% height)
	var sides: int = 10
	var rot := Basis(Vector3.UP, yaw)
	var sx: float = rng.randf_range(1.15, 1.75)
	var sz: float = rng.randf_range(0.65, 1.05)
	var tiers: Array[Vector2] = [
		Vector2(0.00, 1.18),
		Vector2(0.34, 0.78),
		Vector2(0.68, 0.70),
		Vector2(0.84, 0.64),
		Vector2(1.00, 0.58),
	]
	var tier_cols: Array[Color] = [
		Color("b4502d"),
		Color("c85e36"),
		Color("e0b482"),
		Color("a84428"),
	]
	var ring_pts: Array = []
	for ti in tiers.size():
		var h_frac: float = tiers[ti].x
		var r_frac: float = tiers[ti].y
		var y: float = base_center.y + height * h_frac
		var pts: Array[Vector3] = []
		for s in sides:
			var a: float = TAU * float(s) / float(sides)
			var jig: float = 1.0 + 0.14 * sin(a * 3.0 + float(ti) * 0.5) + 0.08 * cos(a * 5.0)
			var loc := Vector3(cos(a) * base_rad * sx * r_frac * jig, 0.0, sin(a) * base_rad * sz * r_frac * jig)
			var wp: Vector3 = base_center + rot * loc
			wp.y = y
			pts.append(wp)
		ring_pts.append(pts)

	for ti in range(tiers.size() - 1):
		var lo: Array = ring_pts[ti] as Array
		var hi: Array = ring_pts[ti + 1] as Array
		var base_c: Color = tier_cols[ti].lerp(haze_col, haze)
		for s in sides:
			var sn: int = (s + 1) % sides
			var shade: Color = base_c.darkened(0.06) if s % 2 == 0 else base_c.lightened(0.05)
			batch.add_quad(lo[s], hi[s], hi[sn], lo[sn], shade)

	# Flat sunlit mesa plateau cap!
	var top_ring: Array = ring_pts[tiers.size() - 1] as Array
	var cap_center := Vector3(base_center.x, base_center.y + height + 0.8, base_center.z)
	var cap_col: Color = Color("db8b48").lerp(haze_col, haze)
	for s in sides:
		var sn: int = (s + 1) % sides
		batch.add_triangle(top_ring[s], cap_center, top_ring[sn], cap_col)


static func _add_hoodoo_spire(batch: PropBatch, base: Vector3, rad: float, height: float,
		rng: RandomNumberGenerator) -> void:
	# Iconic desert hoodoo: flared base, narrow eroded waist, dramatic overhanging caprock!
	var segs: int = 8
	var profile: Array[Vector2] = [
		Vector2(0.00, 1.35),
		Vector2(0.28, 0.88),
		Vector2(0.58, 0.52),
		Vector2(0.76, 0.44),
		Vector2(0.88, 0.86),
		Vector2(1.00, 0.68),
	]
	var cols: Array[Color] = [
		Color("a84428"),
		Color("c85e36"),
		Color("e0b482"),
		Color("db8b48"),
		Color("a84428"),
	]
	var yaw: float = rng.randf() * TAU
	var rings: Array = []
	for pi in profile.size():
		var pts: Array[Vector3] = []
		var y: float = base.y + height * profile[pi].x
		var r: float = rad * profile[pi].y
		for s in segs:
			var a: float = yaw + TAU * float(s) / float(segs)
			var mod: float = 1.0 + 0.14 * sin(a * 3.0 + float(pi))
			pts.append(Vector3(base.x + cos(a) * r * mod, y, base.z + sin(a) * r * mod))
		rings.append(pts)
	for pi in range(profile.size() - 1):
		var lo: Array = rings[pi] as Array
		var hi: Array = rings[pi + 1] as Array
		var c: Color = cols[pi]
		for s in segs:
			var sn: int = (s + 1) % segs
			batch.add_quad(lo[s], hi[s], hi[sn], lo[sn], c.darkened(0.05) if s % 2 == 0 else c)
	var top_r: Array = rings[profile.size() - 1] as Array
	var apex := Vector3(base.x, base.y + height + 1.2, base.z)
	for s in segs:
		var sn: int = (s + 1) % segs
		batch.add_triangle(top_r[s], apex, top_r[sn], Color("db8b48"))


# --------------------------------------------------------------------------
# 2. Sculpted 3D Canyon Floor & Stratified Plateau Terrain Grid
# --------------------------------------------------------------------------


static func _build_sculpted_canyon_terrain(parent: Node3D, spline: RefCounted,
		_lm: Dictionary, river_pts: Array[Vector3], stats: Dictionary) -> void:
	var n: int = TERRAIN_SUBDIVS
	var stride: int = n + 1
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var indices := PackedInt32Array()
	verts.resize(stride * stride)
	cols.resize(stride * stride)

	var col_sand := Color("db8b48")
	var col_terra := Color("c85e36")
	var col_sienna := Color("a84428")
	var col_cream := Color("e0b482")
	var col_riverbed := Color("7a5a3a")
	var col_oasis_bank := Color("78944a")

	for iz in stride:
		var tz: float = float(iz) / float(n)
		var wz: float = lerpf(-TERRAIN_EXTENT, TERRAIN_EXTENT, tz)
		for ix in stride:
			var tx: float = float(ix) / float(n)
			var wx: float = lerpf(-TERRAIN_EXTENT, TERRAIN_EXTENT, tx)
			var idx: int = iz * stride + ix

			var ty: float = sculpted_terrain_height_at(wx, wz, spline, river_pts)
			verts[idx] = Vector3(wx, ty, wz)

			# Rich desert strata coloring by elevation + warm sand dunes + oasis greenery along river!
			var n1: float = 0.5 + 0.5 * sin(wx * 0.026 + 0.8) * cos(wz * 0.022 - 0.5)
			var n2: float = 0.5 + 0.5 * sin(wx * 0.058 - wz * 0.049)
			var c: Color = col_sand.lerp(col_terra, n1 * 0.65)
			c = c.lerp(col_cream, smoothstep(0.55, 0.92, n2) * 0.35)
			if ty < -1.0:
				c = c.lerp(col_riverbed, smoothstep(-0.8, -3.5, ty))
			elif ty < 1.2:
				# Lush sage-oasis strip right along the turquoise canyon water edge!
				var bank_t: float = 1.0 - smoothstep(-0.6, 1.2, ty)
				c = c.lerp(col_oasis_bank, bank_t * 0.62)
			elif ty > 8.0:
				var band: float = 0.5 + 0.5 * sin(ty * 0.42)
				var rock_c: Color = col_sienna.lerp(col_cream, band * 0.52)
				c = c.lerp(rock_c, smoothstep(8.0, 26.0, ty) * 0.78)
			cols[idx] = c

	indices.resize(n * n * 6)
	var ptr: int = 0
	for iz in n:
		for ix in n:
			var a: int = iz * stride + ix
			var b: int = a + 1
			var c_i: int = a + stride
			var d: int = c_i + 1
			indices[ptr] = a; indices[ptr + 1] = c_i; indices[ptr + 2] = d
			indices[ptr + 3] = a; indices[ptr + 4] = d; indices[ptr + 5] = b
			ptr += 6

	var mesh: ArrayMesh = SceneryKit.mesh_from(verts, cols, indices, false)
	var mi := MeshInstance3D.new()
	mi.name = "SunsetCanyonTerrain"
	mi.mesh = mesh
	mi.material_override = SceneryKit.fluid_ground_material(
		Color(1.02, 0.96, 0.90), Color(0.96, 0.92, 0.88), 0.032, 0.14, 0.88)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

	# Far outer desert floor skirt sealing horizon beneath distant monument mesas
	var skirt := PropBatch.new()
	var far_ext: float = 1650.0
	var fy: float = -18.0
	skirt.add_quad(
		Vector3(-far_ext, fy, -far_ext), Vector3(-far_ext, fy, far_ext),
		Vector3(far_ext, fy, far_ext), Vector3(far_ext, fy, -far_ext),
		Color("ba623a"))
	skirt.flush_to(parent, "FarDesertFloorSkirt", false, SceneryKit.vertex_material())
	stats["props"] = int(stats["props"]) + 2


# --------------------------------------------------------------------------
# 3. Realistic Turquoise Canyon River, Central Oasis Lagoon & 32 m Waterfall
# --------------------------------------------------------------------------


static func _build_turquoise_river_and_waterfall(parent: Node3D, lm: Dictionary,
		river_pts: Array[Vector3], rock_mat: Material, rng: RandomNumberGenerator,
		stats: Dictionary) -> void:
	var water_mat: ShaderMaterial = AaaMaterials.water_material(
		Color("45d8c8"), Color("18989e"), Color("0d5263"), Color("ffdcb0"))
	water_mat.set_shader_parameter("flow_speed", 0.58)
	water_mat.set_shader_parameter("wave_scale", 0.18)
	water_mat.set_shader_parameter("wave_height", 0.12)
	water_mat.set_shader_parameter("clarity_depth", 3.8)

	# Smooth high-density river ribbon mesh winding from Waterfall Plunge Pool ->
	# directly under the Mine Trestle Gorge Jump -> Central Turquoise Oasis Lagoon!
	var smooth_pts: Array[Vector3] = []
	var rc: int = river_pts.size()
	for i in range(rc - 1):
		var p0: Vector3 = river_pts[maxi(i - 1, 0)]
		var p1: Vector3 = river_pts[i]
		var p2: Vector3 = river_pts[i + 1]
		var p3: Vector3 = river_pts[mini(i + 2, rc - 1)]
		for j in 8:
			smooth_pts.append(_catmull_v3(p0, p1, p2, p3, float(j) / 8.0))
	smooth_pts.append(river_pts[rc - 1])

	var w_verts := PackedVector3Array()
	var w_norms := PackedVector3Array()
	var w_uvs := PackedVector2Array()
	var w_cols := PackedColorArray()
	var w_idx := PackedInt32Array()
	var v_accum: float = 0.0
	var cross_n: int = 6

	for i in smooth_pts.size():
		var p: Vector3 = smooth_pts[i]
		var prev_p: Vector3 = smooth_pts[maxi(i - 1, 0)]
		var next_p: Vector3 = smooth_pts[mini(i + 1, smooth_pts.size() - 1)]
		if i > 0:
			v_accum += p.distance_to(prev_p)
		var f: Vector3 = (next_p - prev_p)
		f.y = 0.0
		f = f.normalized() if f.length_squared() > 0.001 else Vector3.RIGHT
		var r: Vector3 = f.cross(Vector3.UP).normalized()
		# Widen dramatically at the Central Oasis Lagoon (x ~ -25..+95, z ~ +155)
		var lagoon_w: float = 1.0 - smoothstep(28.0, 95.0, Vector2(p.x - 28.0, p.z - 156.0).length())
		var pool_w: float = 1.0 - smoothstep(18.0, 50.0, Vector2(p.x + 368.0, p.z - 224.0).length())
		var half_w: float = 20.0 + lagoon_w * 34.0 + pool_w * 16.0

		for k in cross_n + 1:
			var u: float = float(k) / float(cross_n)
			var lat: float = (u - 0.5) * 2.0 * half_w
			var wp: Vector3 = p + r * lat
			wp.y = RIVER_Y
			var edge_t: float = absf(u - 0.5) * 2.0
			var depth_r: float = clampf(1.0 - edge_t * edge_t * 0.85, 0.10, 0.94)
			var foam_b: float = smoothstep(0.65, 1.0, edge_t) * 0.85 + pool_w * 0.55
			w_verts.append(wp)
			w_norms.append(Vector3.UP)
			w_uvs.append(Vector2(u * 2.4, v_accum * 0.032))
			w_cols.append(Color(depth_r, 0.78, clampf(foam_b, 0.0, 1.0), 1.0))

	var stride: int = cross_n + 1
	for i in range(smooth_pts.size() - 1):
		for k in cross_n:
			var a: int = i * stride + k
			var b: int = a + 1
			var c: int = a + stride
			var d: int = c + 1
			w_idx.append_array([a, b, d, a, d, c])

	var r_mesh := ArrayMesh.new()
	var r_arr: Array = []
	r_arr.resize(Mesh.ARRAY_MAX)
	r_arr[Mesh.ARRAY_VERTEX] = w_verts
	r_arr[Mesh.ARRAY_NORMAL] = w_norms
	r_arr[Mesh.ARRAY_TEX_UV] = w_uvs
	r_arr[Mesh.ARRAY_COLOR] = w_cols
	r_arr[Mesh.ARRAY_INDEX] = w_idx
	r_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r_arr)
	var r_mi := MeshInstance3D.new()
	r_mi.name = "TurquoiseCanyonRiverAndOasis"
	r_mi.mesh = r_mesh
	r_mi.material_override = water_mat
	r_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(r_mi)

	# Cascading 32 m Desert-Oasis Waterfall & Stratified Red-Rock Amphitheater!
	var wf: Dictionary = lm["waterfall"] as Dictionary
	var wf_top: Vector3 = wf["top"] as Vector3
	var wf_pool: Vector3 = wf["pool"] as Vector3
	var wf_cliff := PropBatch.new()
	var wf_foam := PropBatch.new()

	# Towering red-rock amphitheater backdrop behind the waterfall (x = -415..-382, z = 185..268)
	var amp_blocks: Array[Array] = [
		[Vector3(-396.0, 17.5, 226.0), Vector3(26.0, 44.0, 56.0), Color("c85e36")],
		[Vector3(-406.0, 29.0, 226.0), Vector3(32.0, 22.0, 68.0), Color("e0b482")],
		[Vector3(-392.0, 21.0, 192.0), Vector3(28.0, 50.0, 26.0), Color("a84428")],
		[Vector3(-390.0, 22.0, 260.0), Vector3(28.0, 52.0, 28.0), Color("b94e2c")],
		[Vector3(-414.0, 42.0, 224.0), Vector3(36.0, 32.0, 82.0), Color("db8b48")],
	]
	for ab: Array in amp_blocks:
		wf_cliff.add_box(Transform3D(Basis.IDENTITY, ab[0] as Vector3), ab[1] as Vector3, ab[2] as Color)
		stats["cliffs"] = int(stats["cliffs"]) + 1

	# Sculpted red-rock boulders ringing the turquoise plunge pool
	for bi in 14:
		var ba: float = lerpf(-1.2, 1.2, float(bi) / 13.0)
		var b_pos := Vector3(wf_pool.x - 10.0 + cos(ba) * rng.randf_range(12.0, 19.0),
			RIVER_Y + rng.randf_range(0.5, 2.2), wf_pool.z + sin(ba) * rng.randf_range(16.0, 26.0))
		if b_pos.x < -340.0:
			wf_cliff.add_box(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), b_pos),
				Vector3(rng.randf_range(3.5, 6.5), rng.randf_range(2.8, 5.2), rng.randf_range(3.5, 6.5)),
				STRATA_PALETTE[bi % STRATA_PALETTE.size()])
	wf_cliff.flush_to(parent, "OasisWaterfallAmphitheater", true, rock_mat)

	# Translucent multi-layered cascading waterfall sheet plunging 33.7 m into the pool!
	var wf_mat: ShaderMaterial = AaaMaterials.waterfall_material(1.85)
	var sheet_h: float = wf_top.y - wf_pool.y + 1.2
	for layer in 2:
		var pm := PlaneMesh.new()
		pm.size = Vector2(21.0 - float(layer) * 4.0, sheet_h)
		pm.subdivide_width = 8
		pm.subdivide_depth = 14
		var wmi := MeshInstance3D.new()
		wmi.name = "DesertOasisWaterfallSheet_%d" % layer
		wmi.mesh = pm
		wmi.material_override = wf_mat
		var mid_p: Vector3 = wf_top.lerp(wf_pool, 0.5) + Vector3(float(layer) * 1.15, 0.0, 0.0)
		wmi.position = mid_p
		# Orient sheet facing East (+X) toward the Sector 6 slickrock sweeper!
		wmi.rotation_degrees = Vector3(0.0, 90.0, 12.0)
		wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(wmi)

	# Glowing whitewater foam crest & splash boil at the base of the 32 m waterfall
	for fi in 8:
		var fz: float = wf_pool.z + lerpf(-10.0, 10.0, float(fi) / 7.0)
		wf_foam.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(wf_pool.x - 1.5 + rng.randf_range(-1.8, 2.2),
			RIVER_Y + 0.45, fz)), rng.randf_range(2.8, 4.6), 1.4, 8, Color("e8fffc"))
	var foam_mat := StandardMaterial3D.new()
	foam_mat.vertex_color_use_as_albedo = true
	foam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	foam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	foam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	foam_mat.albedo_color = Color(0.92, 1.0, 0.98, 0.78)
	wf_foam.flush_to(parent, "WaterfallPlungeFoam", false, foam_mat)
	stats["props"] = int(stats["props"]) + 10


# --------------------------------------------------------------------------
# 4. Grand Mesa Cliffs, Rattlesnake Slot-Canyon 85 m Walls & Sandstone Arch
# --------------------------------------------------------------------------


static func _build_canyon_cliffs_slot_walls_and_arch(parent: Node3D, spline: RefCounted,
		lm: Dictionary, rock_mat: Material, context: Dictionary,
		rng: RandomNumberGenerator, stats: Dictionary) -> void:
	var cliff_batch := PropBatch.new()
	var arch_batch := PropBatch.new()
	var total: float = float(lm["total_length"])

	# A. Grand Mesa Switchback Ascent: Towering 90-140 m Stratified Red-Rock Cliffs
	#    hugging the RIGHT (outside, +flat_right) of Sector 2 (s = 380..1080 m) while
	#    keeping the inside canyon chasm wide open for jaw-dropping valley views!
	var s: float = 380.0
	var c_idx: int = 0
	while s <= 1085.0:
		var fr: Dictionary = spline.sample(s)
		var pos: Vector3 = fr["position"] as Vector3
		var fwd: Vector3 = fr["forward"] as Vector3
		var right: Vector3 = fr["flat_right"] as Vector3
		var hw: float = float(fr["half_width"])
		var yaw: float = atan2(-fwd.x, -fwd.z)

		# 4 stratified sandstone tiers soaring up to +60..+92 m above road (peak ~140 m!)
		var step_l: float = 28.0
		var base_y: float = -12.0
		for t_i in 4:
			var lat: float = hw + 13.5 + float(t_i) * 8.5 + rng.randf_range(-0.8, 1.8)
			var top_y: float = pos.y + lerpf(16.0, 88.0, float(t_i + 1) / 4.0) + rng.randf_range(-4.0, 7.0)
			var w_b: float = rng.randf_range(16.0, 24.0)
			var l_b: float = step_l * rng.randf_range(1.14, 1.34)
			var h_b: float = maxf(top_y - base_y, 12.0)
			var ctr: Vector3 = pos + right * (lat + w_b * 0.5)
			ctr.y = base_y + h_b * 0.5
			# Safety guard: ensure cliff never crowds any neighboring road segment!
			if float(spline.plan_distance(Vector3(ctr.x, 0.0, ctr.z))) < hw + w_b * 0.5 + 3.2:
				continue
			var col: Color = STRATA_PALETTE[(c_idx + t_i) % STRATA_PALETTE.size()]
			var xf := Transform3D(Basis(Vector3.UP, yaw + rng.randf_range(-0.08, 0.08)), ctr)
			cliff_batch.add_box(xf, Vector3(w_b, h_b, l_b), col)
			stats["cliffs"] = int(stats["cliffs"]) + 1
		s += 26.0
		c_idx += 1

	# B. Rattlesnake Slot-Canyon Plunge (s = 1565..1825 m): Soaring 75-88 m Vertical
	#    Striped Sandstone Slot-Canyon Walls flanking BOTH sides of the plunge!
	s = 1568.0
	while s <= 1820.0:
		var fr: Dictionary = spline.sample(s)
		var pos: Vector3 = fr["position"] as Vector3
		var fwd: Vector3 = fr["forward"] as Vector3
		var right: Vector3 = fr["flat_right"] as Vector3
		var hw: float = float(fr["half_width"])
		var yaw: float = atan2(-fwd.x, -fwd.z)

		for side: float in [-1.0, 1.0]:
			var w_b: float = rng.randf_range(13.0, 19.0)
			var lat: float = hw + 9.5 + w_b * 0.5
			var ctr: Vector3 = pos + right * (side * lat)
			# Check BOTH main spline and split route clearance!
			if float(spline.plan_distance(Vector3(ctr.x, 0.0, ctr.z))) < hw + w_b * 0.5 + 3.0:
				continue
			if float(split_route_closest(ctr.x, ctr.z, spline)["distance"]) < w_b * 0.5 + 9.5:
				continue
			# Build 4 crisp horizontal color strata bands from y = -10 m up to y = +84 m!
			var strata_ys: Array[float] = [-10.0, 16.0, 38.0, 60.0, 84.0 + rng.randf_range(-6.0, 8.0)]
			for bi in 4:
				var y0: float = strata_ys[bi]
				var y1: float = strata_ys[bi + 1]
				var inset: float = float(bi) * 1.15
				var band_c := Vector3(ctr.x + right.x * side * inset, (y0 + y1) * 0.5, ctr.z + right.z * side * inset)
				var col: Color = STRATA_PALETTE[(bi + (0 if side > 0.0 else 2)) % STRATA_PALETTE.size()]
				var xf := Transform3D(Basis(Vector3.UP, yaw + rng.randf_range(-0.07, 0.07)), band_c)
				cliff_batch.add_box(xf, Vector3(w_b, y1 - y0 + 0.4, 26.5), col)
			stats["cliffs"] = int(stats["cliffs"]) + 1
		s += 22.0

	# C. Colossal Drive-Through Natural Sandstone Rock Arch on Eagle Rim Sky-Plateau!
	#    Spans cleanly across Node 12 (y = +48.0 m) with >= 16.0 m vertical clearance
	#    and >= 7.0 m lateral clearance on BOTH sides!
	var arch_d: Dictionary = lm["sandstone_arch"] as Dictionary
	var afr: Dictionary = arch_d["frame"] as Dictionary
	var apos: Vector3 = afr["position"] as Vector3
	var afwd: Vector3 = afr["forward"] as Vector3
	var ahw: float = float(afr["half_width"])
	var ayaw: float = atan2(-afwd.x, -afwd.z)
	var axf := Transform3D(Basis(Vector3.UP, ayaw), apos)

	# Massive twin natural red-rock arch abutments grounded down to y = -12 m (60 m deep!)
	var abut_x: float = ahw + 13.5  # Inner edge at hw + 7.0 m -> huge lateral safety!
	for side: float in [-1.0, 1.0]:
		var sx: float = side * abut_x
		# Lower foundation cliff buttress (y = -12..+50 m -> local -60..+2 m)
		arch_batch.add_box(axf * Transform3D(Basis.IDENTITY, Vector3(sx, -29.0, 0.0)),
			Vector3(14.5, 62.0, 22.0), Color("a84428"))
		# Rising sculpted sandstone arch legs (local y = +2..+22 m)
		arch_batch.add_box(axf * Transform3D(Basis(Vector3.FORWARD, side * 0.14), Vector3(sx - side * 1.2, 12.0, 0.0)),
			Vector3(12.2, 22.0, 18.5), Color("c85e36"))
		arch_batch.add_box(axf * Transform3D(Basis.IDENTITY, Vector3(sx + side * 2.2, 8.0, 0.0)),
			Vector3(8.5, 16.0, 24.0), Color("db8b48"))
		# Warm lantern brackets flanking the grand arch entrance (collected for canyon_life.gd!)
		var lp_w: Vector3 = axf * Vector3(side * (ahw + 4.8), 6.2, 8.0)
		(context["lantern_positions"] as Array).append(lp_w)

	# Sculpted 11-segment soaring natural sandstone arch vault overhead!
	# Vault underside peaks at local y = +24.5 m (minimum overhead y >= +17.5 m over road!)
	var vault_segs: int = 11
	for vi in vault_segs:
		var t: float = float(vi) / float(vault_segs - 1)
		var ang: float = lerpf(0.22, PI - 0.22, t)
		var rx: float = cos(ang) * (abut_x - 0.5)
		var ry: float = 16.8 + sin(ang) * 14.5  # Lowest edge at sides = +20.0 m, crown = +31.3 m!
		var tilt: float = -(ang - PI * 0.5) * 0.68
		var seg_h: float = lerpf(6.5, 9.8, sin(ang))
		var seg_z: float = lerpf(16.0, 13.0, sin(ang)) + sin(float(vi) * 1.7) * 1.4
		var col: Color = STRATA_PALETTE[vi % STRATA_PALETTE.size()]
		var s_xf := axf * Transform3D(Basis(Vector3.FORWARD, tilt), Vector3(rx, ry, 0.0))
		arch_batch.add_box(s_xf, Vector3(8.4, seg_h, seg_z), col)
	# Flat eroded ochre caprock ridge crowning the top of the colossal 56 m arch!
	arch_batch.add_box(axf * Transform3D(Basis.IDENTITY, Vector3(0.0, 35.8, 0.0)),
		Vector3(abut_x * 1.65, 5.2, 13.5), Color("e0b482"))
	arch_batch.add_box(axf * Transform3D(Basis.IDENTITY, Vector3(0.0, 39.2, 0.0)),
		Vector3(abut_x * 1.18, 3.4, 10.2), Color("c85e36"))

	# Register 5 scenic desert bird overlook perch sites!
	var bird_fracs: Array[float] = [0.05, 0.24, 0.50, 0.72, 0.94]
	var bird_sites: Array = []
	for bi in bird_fracs.size():
		var bfr: Dictionary = spline.sample(total * bird_fracs[bi])
		var bp: Vector3 = bfr["position"] as Vector3
		var br: Vector3 = bfr["flat_right"] as Vector3
		var bhw: float = float(bfr["half_width"])
		var bside: float = 1.0 if bi % 2 == 0 else -1.0
		bird_sites.append({
			"pos": bp + br * (bside * (bhw * 0.56)) + Vector3.UP * (RibbonTrack.ROAD_SURFACE + 0.08),
			"count": 6,
			"spread": 3.2,
			"fly_dir": br * bside + Vector3.UP * 0.90,
		})
	context["bird_sites"] = bird_sites

	cliff_batch.flush_to(parent, "CanyonMesaAndSlotCliffs", true, rock_mat)
	arch_batch.flush_to(parent, "ColossalNaturalSandstoneArch", true, rock_mat)
	stats["props"] = int(stats["props"]) + 18


# --------------------------------------------------------------------------
# 5. Old-West Wooden Mine Trestle Gorge Jump & High Cliffside Railroad Viaduct
# --------------------------------------------------------------------------


static func _build_mine_trestle_jump_and_railroad_viaduct(parent: Node3D, spline: RefCounted,
		lm: Dictionary, timber_mat: Material, rock_mat: Material, metal_mat: Material,
		context: Dictionary, stats: Dictionary) -> void:
	var tj: Dictionary = lm["trestle_jump"] as Dictionary
	var take_fr: Dictionary = tj["takeoff_frame"] as Dictionary
	var land_fr: Dictionary = tj["landing_frame"] as Dictionary
	var take_pos: Vector3 = take_fr["position"] as Vector3
	var land_pos: Vector3 = land_fr["position"] as Vector3
	var fwd: Vector3 = take_fr["forward"] as Vector3
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.BACK
	var yaw: float = atan2(-fwd.x, -fwd.z)
	var hw: float = float(take_fr["half_width"])

	var wood_batch := PropBatch.new()
	var stone_batch := PropBatch.new()
	var iron_batch := PropBatch.new()
	var glow_batch := PropBatch.new()

	var ends: Array[Dictionary] = [
		{"pos": take_pos, "dir_sign": -1.0, "is_takeoff": true},
		{"pos": land_pos, "dir_sign": 1.0, "is_takeoff": false},
	]
	for end_d: Dictionary in ends:
		var ep: Vector3 = end_d["pos"] as Vector3
		var ds: float = float(end_d["dir_sign"])
		var xf := Transform3D(Basis(Vector3.UP, yaw), ep + Vector3.UP * RibbonTrack.ROAD_SURFACE)

		# Massive Old-West Timber-Crib Trestle Bent Towers anchored into riverbed (-6.0 m)!
		var top_y: float = -RibbonTrack.DECK_THICKNESS - 0.25
		var bot_y: float = -ep.y - 6.0
		var col_h: float = top_y - bot_y
		var mid_y: float = (top_y + bot_y) * 0.5

		# Red sandstone bridge abutment foundation plinths in the gorge
		stone_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, bot_y + 4.0, -ds * 5.2)),
			Vector3(hw * 2.55, 8.0, 9.5), Color("a84428"))

		# Heavy timber trestle bents (4 vertical logs + horizontal cross-beams + diagonal X-bracing)
		for row_z: float in [-ds * 2.4, -ds * 7.8]:
			for lx: float in [-hw * 0.85, -hw * 0.30, hw * 0.30, hw * 0.85]:
				wood_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(lx, mid_y, row_z)),
					Vector3(1.15, col_h, 1.15), Color("7a4926"))
			# Horizontal timber ledger beams every 5 m
			var steps_h: int = 3
			for hi in steps_h:
				var ly: float = lerpf(bot_y + 7.0, top_y - 1.2, float(hi) / float(steps_h - 1))
				wood_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, ly, row_z)),
					Vector3(hw * 2.15, 0.85, 1.35), Color("8f5830"))
			# Diagonal X-brace cross timbers
			_add_beam(wood_batch, xf * Vector3(-hw * 0.85, bot_y + 7.5, row_z),
				xf * Vector3(hw * 0.85, top_y - 1.5, row_z), 0.65, Color("6b3f20"))
			_add_beam(wood_batch, xf * Vector3(hw * 0.85, bot_y + 7.5, row_z),
				xf * Vector3(-hw * 0.85, top_y - 1.5, row_z), 0.65, Color("6b3f20"))

		# Towering Old-West Red-Iron & Timber Overhead Trestle Portal Frame (clearance >= 14.5 m!)
		var post_x: float = hw + 3.9
		var portal_h: float = 17.5
		for side: float in [-1.0, 1.0]:
			var px: float = side * post_x
			wood_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(px, portal_h * 0.5 - 1.5, -ds * 4.5)),
				Vector3(1.45, portal_h + 3.0, 1.45), Color("7a4926"))
			iron_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(px, portal_h * 0.5, -ds * 4.5)),
				Vector3(1.65, 1.2, 1.65), Color("b83c28"))
			# Warm hanging Old-West mine lanterns at both chasm corners!
			var lan_pos: Vector3 = xf * Vector3(side * (hw + 2.8), 4.6, ds * 0.4)
			(context["lantern_positions"] as Array).append(lan_pos)
			glow_batch.add_cylinder(Transform3D(Basis.IDENTITY, lan_pos), 0.52, 0.95, 8, Color("ffbe44"))
			wood_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(side * (hw + 3.2), 2.3, ds * 0.4)),
				Vector3(0.45, 5.2, 0.45), Color("6b3f20"))

		# Overhead timber-and-iron portal truss beam (bottom at y = +14.8 m above road!)
		wood_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 15.6, -ds * 4.5)),
			Vector3(post_x * 2.0 + 3.2, 1.65, 1.8), Color("8f5830"))
		iron_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 17.0, -ds * 4.5)),
			Vector3(post_x * 2.0 + 3.6, 0.85, 2.0), Color("c44028"))

		# Crisp golden-amber jump lip hazard beam capping the exact chasm edge!
		iron_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.30, ds * 0.24)),
			Vector3(hw * 2.08, 0.52, 0.72), Color("ffb828"))
		stats["props"] = int(stats["props"]) + 12

	# Approach Golden Speed-Boost Chevron Strip 26 m before takeoff lip (100% flush!)
	var pad_s: float = float(tj["from_s"]) - 26.0
	var pad_fr: Dictionary = spline.sample(pad_s)
	var pad_p: Vector3 = pad_fr["position"] as Vector3
	var pad_r: Vector3 = pad_fr["right"] as Vector3
	var pad_u: Vector3 = pad_fr["up"] as Vector3
	var pad_f: Vector3 = pad_fr["forward"] as Vector3
	var pad_xf := Transform3D(Basis(pad_r, pad_u, -pad_f), pad_p + pad_u * (RibbonTrack.ROAD_SURFACE + 0.045))
	iron_batch.add_box(pad_xf, Vector3(8.4, 0.06, 9.8), Color("36241a"))
	for ch_i in 4:
		var cz: float = -3.4 + float(ch_i) * 2.25
		for side: float in [-1.0, 1.0]:
			var wing := pad_xf * Transform3D(Basis(Vector3.UP, -side * 0.52), Vector3(side * 1.65, 0.045, cz))
			glow_batch.add_box(wing, Vector3(3.6, 0.05, 0.65), Color("ffc228"))

	# High Cliffside Old-West Wooden Railroad Viaduct Loop for the Animated Steam Train!
	var train_ctrl: Array = lm.get("train_route", []) as Array
	var tc: int = train_ctrl.size()
	if tc >= 4:
		var rail_pts: Array[Vector3] = []
		for i in tc:
			var p0: Vector3 = train_ctrl[(i - 1 + tc) % tc] as Vector3
			var p1: Vector3 = train_ctrl[i] as Vector3
			var p2: Vector3 = train_ctrl[(i + 1) % tc] as Vector3
			var p3: Vector3 = train_ctrl[(i + 2) % tc] as Vector3
			for j in 8:
				rail_pts.append(_catmull_v3(p0, p1, p2, p3, float(j) / 8.0))
		var r_cnt: int = rail_pts.size()
		for i in r_cnt:
			var a: Vector3 = rail_pts[i]
			var b: Vector3 = rail_pts[(i + 1) % r_cnt]
			var seg: Vector3 = b - a
			var slen: float = seg.length()
			if slen < 0.2:
				continue
			var dir: Vector3 = seg / slen
			var side_v: Vector3 = dir.cross(Vector3.UP).normalized()
			var up_v: Vector3 = side_v.cross(dir).normalized()
			var rxf := Transform3D(Basis(side_v, up_v, -dir), (a + b) * 0.5)
			# Timber railroad deck & dual steel rails
			wood_batch.add_box(rxf * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.55, 0.0)),
				Vector3(5.6, 0.85, slen + 0.35), Color("7a4926"))
			for rx: float in [-1.65, 1.65]:
				iron_batch.add_box(rxf * Transform3D(Basis.IDENTITY, Vector3(rx, -0.02, 0.0)),
					Vector3(0.28, 0.28, slen + 0.2), Color("58504c"))
			# Tall wooden railroad trestle bents every 2 segments dropping into canyon floor!
			if i % 2 == 0:
				var leg_top: float = a.y - 0.9
				var leg_bot: float = -6.0
				var leg_h: float = leg_top - leg_bot
				var leg_mid: float = (leg_top + leg_bot) * 0.5
				for side: float in [-1.0, 1.0]:
					var lx: Vector3 = a + side_v * (side * 2.2)
					wood_batch.add_box(Transform3D(Basis(side_v, Vector3.UP, -dir), Vector3(lx.x, leg_mid, lx.z)),
						Vector3(0.82, leg_h, 0.82), Color("6e4122"))
				# Cross-beam & diagonal brace on trestle bent
				var brace_a := Vector3(a.x - side_v.x * 2.2, leg_top - 4.0, a.z - side_v.z * 2.2)
				var brace_b := Vector3(a.x + side_v.x * 2.2, leg_top - 12.0, a.z + side_v.z * 2.2)
				_add_beam(wood_batch, brace_a, brace_b, 0.42, Color("84502b"))
				stats["props"] = int(stats["props"]) + 1

	wood_batch.flush_to(parent, "MineTrestleAndRailroadViaduct", true, timber_mat)
	stone_batch.flush_to(parent, "MineTrestleStoneAbutments", true, rock_mat)
	iron_batch.flush_to(parent, "MineTrestleIronworkAndRails", false, metal_mat)

	var glow_mat := StandardMaterial3D.new()
	glow_mat.vertex_color_use_as_albedo = true
	glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.emission_enabled = true
	glow_mat.emission = Color("ffbf38")
	glow_mat.emission_energy_multiplier = 2.6
	glow_batch.flush_to(parent, "MineTrestleBoostAndLanterns", false, glow_mat)


# --------------------------------------------------------------------------
# 6. Monumental "SUNSET CANYON" Start Arch, Safety Rails & Banked Viaduct Piers
# --------------------------------------------------------------------------


static func _build_start_arch_rails_and_viaduct_piers(parent: Node3D, spline: RefCounted,
		lm: Dictionary, river_pts: Array[Vector3], timber_mat: Material, rock_mat: Material,
		_metal_mat: Material, _context: Dictionary, stats: Dictionary) -> void:
	var sa: Dictionary = lm["start_arch"] as Dictionary
	var fr: Dictionary = sa["frame"] as Dictionary
	var pos: Vector3 = fr["position"] as Vector3
	var fwd: Vector3 = fr["forward"] as Vector3
	var hw: float = float(fr["half_width"])
	var yaw: float = atan2(-fwd.x, -fwd.z)
	var xf := Transform3D(Basis(Vector3.UP, yaw), pos)

	var arch_wood := PropBatch.new()
	var arch_stone := PropBatch.new()
	var rail_batch := PropBatch.new()
	var pier_batch := PropBatch.new()
	var glow_batch := PropBatch.new()

	# A. Monumental "SUNSET CANYON" Old-West Red-Rock & Heavy Timber Start Arch!
	var post_x: float = hw + 4.0
	for side: float in [-1.0, 1.0]:
		var px: float = side * post_x
		# Stratified red-rock masonry tower piers flanking Start Straight
		arch_stone.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(px, 2.2, 0.0)),
			Vector3(4.6, 5.6, 5.2), Color("a84428"))
		arch_stone.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(px, 5.6, 0.0)),
			Vector3(4.1, 1.4, 4.7), Color("e0b482"))
		# Twin heavy weathered canyon timber columns rising to +13.5 m
		for dz: float in [-1.25, 1.25]:
			arch_wood.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(px, 9.2, dz)),
				Vector3(1.05, 9.2, 1.05), Color("7a4926"))
		# Angled timber knee-brace supporting overhead signboard
		arch_wood.add_box(xf * Transform3D(Basis(Vector3.FORWARD, side * 0.65), Vector3(side * (post_x - 2.2), 8.2, 0.0)),
			Vector3(0.65, 4.4, 0.72), Color("8f5830"))
		# Warm lantern globe atop each red-rock pier
		glow_batch.add_cylinder(xf * Transform3D(Basis.IDENTITY, Vector3(px, 14.2, 0.0)),
			0.58, 1.15, 8, Color("ffbe42"))

	# Overhead heavy timber & turquoise Route-66 desert signboard (clearance >= +8.6 m!)
	var span_w: float = post_x * 2.0 + 4.8
	arch_wood.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 10.2, 0.0)),
		Vector3(span_w, 2.8, 2.0), Color("8a4d28"))
	arch_stone.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 11.9, 0.0)),
		Vector3(span_w + 1.0, 0.72, 2.4), Color("24a89e"))
	arch_stone.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 8.65, 0.0)),
		Vector3(span_w + 0.6, 0.58, 2.2), Color("e0b482"))

	# Desert cream & terracotta checkered racing banner below the signboard
	var check_n: int = 16
	for ci in check_n:
		var cx: float = lerpf(-hw * 0.94, hw * 0.94, (float(ci) + 0.5) / float(check_n))
		var ch_w: float = (hw * 1.88) / float(check_n)
		for row in 2:
			var col_c: Color = Color("fff3dc") if (ci + row) % 2 == 0 else Color("b83c24")
			arch_stone.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(cx, 8.15 - float(row) * 0.42, 0.0)),
				Vector3(ch_w * 0.98, 0.40, 0.25), col_c)

	# Bold 3D "SUNSET CANYON" lettering on BOTH front & back faces!
	for dir_s: float in [-1.0, 1.0]:
		var lbl := Label3D.new()
		lbl.name = "SunsetCanyonStartLabel_%s" % ("F" if dir_s > 0.0 else "B")
		lbl.text = "SUNSET CANYON"
		lbl.font_size = 164
		lbl.pixel_size = 0.0118
		lbl.modulate = Color("fff5dc")
		lbl.outline_modulate = Color("42180c")
		lbl.outline_size = 20
		lbl.transform = xf * Transform3D(Basis(Vector3.UP, 0.0 if dir_s > 0.0 else PI),
			Vector3(0.0, 10.25, dir_s * 1.12))
		parent.add_child(lbl)

	# B. Continuous Rustic Old-West Timber Safety Guardrails & Canyon Lantern Posts!
	var pts: PackedVector3Array = spline.points
	var rs: PackedVector3Array = spline.rights
	var us: PackedVector3Array = spline.ups
	var hws: PackedFloat32Array = spline.half_widths
	var cum: PackedFloat32Array = spline.cumulative
	var wall_ls: PackedStringArray = spline.wall_lefts
	var wall_rs: PackedStringArray = spline.wall_rights
	var count: int = pts.size()
	var barrier_segs: int = 0

	for side: float in [-1.0, 1.0]:
		var last_post_s: float = -100.0
		for i in count:
			var nxt: int = (i + 1) % count
			var s_mid: float = (cum[i] + (float(spline.total_length) if nxt == 0 else cum[nxt])) * 0.5
			if spline.is_in_gap(s_mid):
				continue
			var wk: String = wall_ls[i] if side < 0.0 else wall_rs[i]
			if wk == "none" or wk == "open":
				continue
			var p0: Vector3 = pts[i]
			var p1: Vector3 = pts[nxt]
			var r0: Vector3 = rs[i]
			var r1: Vector3 = rs[nxt]
			var u0: Vector3 = us[i]
			var u1: Vector3 = us[nxt]
			var lat0: float = hws[i] + 2.25
			var lat1: float = hws[nxt] + 2.25
			var top0: Vector3 = p0 + r0 * (lat0 * side) + u0 * 1.15
			var top1: Vector3 = p1 + r1 * (lat1 * side) + u1 * 1.15
			var mid0: Vector3 = p0 + r0 * (lat0 * side) + u0 * 0.58
			var mid1: Vector3 = p1 + r1 * (lat1 * side) + u1 * 0.58
			var rail_c: Color = Color("9c6438") if (i / 4) % 2 == 0 else Color("85502a")
			_add_beam(rail_batch, top0, top1, 0.22, rail_c)
			_add_beam(rail_batch, mid0, mid1, 0.16, Color("6e4022"))
			if cum[i] - last_post_s >= 10.5:
				last_post_s = cum[i]
				var bot0: Vector3 = p0 + r0 * (lat0 * side) - u0 * 0.40
				_add_beam(rail_batch, bot0, top0 + u0 * 0.22, 0.26, Color("6b3d20"))
				# Warm glowing canyon trail lantern every 6th post on elevated overlooks!
				if barrier_segs % 6 == 0 and p0.y > 12.0:
					glow_batch.add_cylinder(Transform3D(Basis.IDENTITY, top0 + u0 * 0.55),
						0.22, 0.42, 6, Color("ffbe48"))
				barrier_segs += 1

	# C. Exact Banked Viaduct Support Piers under EVERY elevated main-road climb/rim
	#    AND under RimMesaSplit!
	#    Strict invariant: cap_center = p - u * (DECK_THICKNESS + 0.65),
	#    col_top_y = att.y - 0.14, and _pier_xz_clear verified against BOTH splines!
	var last_pier_s: float = -100.0
	var tj_from: float = float((lm["trestle_jump"] as Dictionary)["from_s"]) - 18.0
	var tj_to: float = float((lm["trestle_jump"] as Dictionary)["to_s"]) + 18.0
	for i in count:
		var p: Vector3 = pts[i]
		var s_now: float = cum[i]
		if s_now >= tj_from and s_now <= tj_to:
			continue
		if p.y < 5.5 or s_now - last_pier_s < 28.0:
			continue
		var nxt_i: int = (i + 1) % count
		var r: Vector3 = rs[i]
		var u: Vector3 = us[i]
		var fwd_i: Vector3 = (pts[nxt_i] - p).normalized()
		var hw_i: float = hws[i]
		var cap_center: Vector3 = p - u * (RibbonTrack.DECK_THICKNESS + 0.65)
		var att_l: Vector3 = cap_center - r * (hw_i * 0.48)
		var att_r: Vector3 = cap_center + r * (hw_i * 0.48)
		if not _pier_xz_clear(pts, hws, i, Vector2(att_l.x, att_l.z), spline) \
				or not _pier_xz_clear(pts, hws, i, Vector2(att_r.x, att_r.z), spline):
			continue
		last_pier_s = s_now
		var cap_basis := Basis(r, u, -fwd_i)
		pier_batch.add_box(Transform3D(cap_basis, cap_center),
			Vector3(hw_i * 1.26, 0.92, 1.75), Color("a84428"))
		pier_batch.add_box(Transform3D(cap_basis, cap_center - u * 0.56),
			Vector3(hw_i * 1.12, 0.32, 1.35), Color("e0b482"))
		for att: Vector3 in [att_l, att_r]:
			var col_top_y: float = att.y - 0.14
			var ground_y: float = minf(sculpted_terrain_height_at(att.x, att.z, spline, river_pts) - 3.5, -5.0)
			var col_h: float = col_top_y - ground_y
			if col_h > 1.8:
				pier_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(att.x, (col_top_y + ground_y) * 0.5, att.z)),
					Vector3(2.2, col_h, 2.2), Color("c85e36"))
				# Stratified cream sandstone collar ring mid-pier
				if col_h > 16.0:
					pier_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(att.x, col_top_y - 9.0, att.z)),
						Vector3(2.6, 1.2, 2.6), Color("e0b482"))

	# RimMesaSplit Timber-Trestle Handrails & Tall Canyon Support Pylons!
	var raw_splits: Variant = spline.get("split_routes")
	if raw_splits is Array:
		for route_v: Variant in raw_splits as Array:
			if not (route_v is Dictionary):
				continue
			var route: Dictionary = route_v as Dictionary
			var s_pts: PackedVector3Array = route["points"] as PackedVector3Array
			var s_rs: PackedVector3Array = route["rights"] as PackedVector3Array
			var s_us: PackedVector3Array = route["ups"] as PackedVector3Array
			var s_hws: PackedFloat32Array = route["half_widths"] as PackedFloat32Array
			var last_sp := Vector3(1e9, 0.0, 1e9)
			for i in range(s_pts.size() - 1):
				var p0: Vector3 = s_pts[i]
				var p1: Vector3 = s_pts[i + 1]
				# Timber mine-trestle side guard timbers + warm golden accent strip
				for side: float in [-1.0, 1.0]:
					var g0: Vector3 = p0 + s_rs[i] * ((s_hws[i] + 0.45) * side) + s_us[i] * 0.72
					var g1: Vector3 = p1 + s_rs[i + 1] * ((s_hws[i + 1] + 0.45) * side) + s_us[i + 1] * 0.72
					_add_beam(rail_batch, g0, g1, 0.24, Color("8a522a"))
					_add_beam(glow_batch, g0 + s_us[i] * 0.24, g1 + s_us[i + 1] * 0.24, 0.14, Color("ffbe28"))
				# Tall timber-crib support towers strictly clear of main road!
				if p0.distance_to(last_sp) >= 36.0 and float(spline.plan_distance(Vector3(p0.x, 0.0, p0.z))) >= 20.0:
					last_sp = p0
					var sr: Vector3 = s_rs[i]
					var su: Vector3 = s_us[i]
					var sfwd: Vector3 = (p1 - p0).normalized()
					var s_cap: Vector3 = p0 - su * (RibbonTrack.DECK_THICKNESS + 0.65)
					var s_basis := Basis(sr, su, -sfwd)
					pier_batch.add_box(Transform3D(s_basis, s_cap),
						Vector3(s_hws[i] * 1.65, 0.90, 1.85), Color("7a4926"))
					for p_side: float in [-1.0, 1.0]:
						var att_s: Vector3 = s_cap + sr * (p_side * s_hws[i] * 0.56)
						var top_y: float = att_s.y - 0.14
						var bot_y: float = -6.0
						var ph: float = top_y - bot_y
						if ph > 2.0:
							pier_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(att_s.x, (top_y + bot_y) * 0.5, att_s.z)),
								Vector3(1.45, ph, 1.45), Color("8c552e"))

	stats["barriers"] = barrier_segs
	arch_wood.flush_to(parent, "SunsetCanyonStartArchTimber", true, timber_mat)
	arch_stone.flush_to(parent, "SunsetCanyonStartArchStone", true, rock_mat)
	rail_batch.flush_to(parent, "SunsetCanyonGuardrails", false, timber_mat)
	pier_batch.flush_to(parent, "SunsetCanyonViaductPiers", true, rock_mat)

	var glow_mat := StandardMaterial3D.new()
	glow_mat.vertex_color_use_as_albedo = true
	glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.emission_enabled = true
	glow_mat.emission = Color("ffc644")
	glow_mat.emission_energy_multiplier = 2.4
	glow_batch.flush_to(parent, "SunsetCanyonTrailLanterns", false, glow_mat)


# --------------------------------------------------------------------------
# 7. Pueblos, Gold-Mine Portals, Water Towers, Windmills, Cacti & Date Palms
# --------------------------------------------------------------------------


static func _build_pueblos_mines_towers_and_desert_flora(parent: Node3D, spline: RefCounted,
		lm: Dictionary, river_pts: Array[Vector3], adobe_mat: Material, timber_mat: Material,
		_rock_mat: Material, context: Dictionary, rng: RandomNumberGenerator,
		stats: Dictionary) -> void:
	var adobe_batch := PropBatch.new()
	var wood_batch := PropBatch.new()
	var cacti_batch := PropBatch.new()
	var palm_trunk_batch := PropBatch.new()
	var palm_frond_batch := PropBatch.new()
	var glow_batch := PropBatch.new()

	# A. Stepped Terracotta Canyon Pueblo Adobe Lookout Structures!
	for pv: Variant in lm.get("pueblos", []) as Array:
		if not (pv is Dictionary):
			continue
		var pd: Dictionary = pv as Dictionary
		var pp: Vector3 = pd["pos"] as Vector3
		var sc: float = float(pd.get("scale", 1.0))
		var pyaw: float = float(pd.get("yaw", 0.0))
		var gy: float = maxf(sculpted_terrain_height_at(pp.x, pp.z, spline, river_pts), pp.y - 2.0)
		var xf := Transform3D(Basis(Vector3.UP, pyaw).scaled(Vector3.ONE * sc), Vector3(pp.x, gy, pp.z))
		# Tier 1 adobe ground block (grounded -3 m below surface)
		adobe_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.0, 0.0)),
			Vector3(16.0, 10.0, 12.0), Color("e0a978"))
		# Tier 2 upper adobe watchtower room
		adobe_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(-2.6, 8.8, -1.2)),
			Vector3(9.0, 5.4, 8.4), Color("d69664"))
		# Turquoise painted desert doors, adobe roof parapets & protruding timber vigas!
		adobe_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(2.8, 2.2, 6.12)),
			Vector3(2.6, 4.0, 0.28), Color("209e98"))
		for wx: float in [-4.5, -1.2, 4.8]:
			glow_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(wx, 4.6, 6.12)),
				Vector3(1.5, 1.4, 0.24), Color("ffcf68"))
		for vi in 6:
			var vx: float = lerpf(-6.6, 6.6, float(vi) / 5.0)
			wood_batch.add_cylinder(xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(vx, 6.4, 6.4)),
				0.22, 1.6, 6, Color("6e4022"))
		# Wooden pueblo roof ladder leaning against facade
		for lx: float in [-0.55, 0.55]:
			wood_batch.add_box(xf * Transform3D(Basis(Vector3.RIGHT, -0.22), Vector3(5.6 + lx, 4.2, 6.7)),
				Vector3(0.18, 8.6, 0.18), Color("8a542c"))
		stats["props"] = int(stats["props"]) + 8

	# B. Old-West Gold-Mine Portal Entrances framed with Heavy Timbers & Ore Rails!
	for mv: Variant in lm.get("mine_portals", []) as Array:
		if not (mv is Dictionary):
			continue
		var md: Dictionary = mv as Dictionary
		var mp: Vector3 = md["pos"] as Vector3
		var myaw: float = float(md.get("yaw", 0.0))
		var mxf := Transform3D(Basis(Vector3.UP, myaw), mp)
		# Dark recessed mine tunnel interior box + heavy timber portal posts & lintel
		adobe_batch.add_box(mxf * Transform3D(Basis.IDENTITY, Vector3(0.0, 3.6, -2.0)),
			Vector3(7.4, 7.2, 5.0), Color("281812"))
		for side: float in [-1.0, 1.0]:
			wood_batch.add_box(mxf * Transform3D(Basis.IDENTITY, Vector3(side * 4.2, 3.8, 0.8)),
				Vector3(1.2, 8.2, 1.2), Color("7a4926"))
		wood_batch.add_box(mxf * Transform3D(Basis.IDENTITY, Vector3(0.0, 8.0, 0.8)),
			Vector3(10.6, 1.4, 1.6), Color("8f5830"))
		# Glowing warm gold-mine lantern hanging in the portal arch!
		glow_batch.add_cylinder(mxf * Transform3D(Basis.IDENTITY, Vector3(0.0, 6.8, 1.4)),
			0.48, 0.90, 8, Color("ffbe38"))
		# Wooden ore cart parked outside the portal
		wood_batch.add_box(mxf * Transform3D(Basis.IDENTITY, Vector3(1.4, 1.6, 5.2)),
			Vector3(2.4, 1.8, 3.6), Color("945a2e"))
		glow_batch.add_box(mxf * Transform3D(Basis.IDENTITY, Vector3(1.4, 2.55, 5.2)),
			Vector3(2.0, 0.75, 3.0), Color("ffcf44"))
		stats["props"] = int(stats["props"]) + 6

	# C. Classic Old-West Wooden Railroad Water Towers (with conical roof & spout!)
	for wtv: Variant in lm.get("water_towers", []) as Array:
		if not (wtv is Dictionary):
			continue
		var wtd: Dictionary = wtv as Dictionary
		var wp: Vector3 = wtd["pos"] as Vector3
		var wyaw: float = float(wtd.get("yaw", 0.0))
		var gy: float = maxf(sculpted_terrain_height_at(wp.x, wp.z, spline, river_pts), wp.y - 3.0)
		var wxf := Transform3D(Basis(Vector3.UP, wyaw), Vector3(wp.x, gy, wp.z))
		for lx: float in [-2.6, 2.6]:
			for lz: float in [-2.6, 2.6]:
				wood_batch.add_box(wxf * Transform3D(Basis.IDENTITY, Vector3(lx, 5.0, lz)),
					Vector3(0.75, 13.0, 0.75), Color("6e4022"))
		# Cylindrical timber water tank barrel + iron hoops + conical roof
		wood_batch.add_cylinder(wxf * Transform3D(Basis.IDENTITY, Vector3(0.0, 14.5, 0.0)),
			4.4, 7.6, 12, Color("9c6438"))
		for hy: float in [11.8, 14.5, 17.2]:
			adobe_batch.add_cylinder(wxf * Transform3D(Basis.IDENTITY, Vector3(0.0, hy, 0.0)),
				4.55, 0.34, 12, Color("443834"))
		wood_batch.add_cone(wxf * Transform3D(Basis.IDENTITY, Vector3(0.0, 20.5, 0.0)),
			5.0, 4.4, 12, Color("b84428"))
		# Water spout pipe
		adobe_batch.add_box(wxf * Transform3D(Basis(Vector3.FORWARD, 0.55), Vector3(4.6, 12.2, 0.0)),
			Vector3(3.6, 0.65, 0.65), Color("524640"))
		stats["props"] = int(stats["props"]) + 5

	# D. Old-West Windmill Towers (rotor blades animated in canyon_life.gd!)
	var wm_anchors: Array = []
	for wmv: Variant in lm.get("windmills", []) as Array:
		if not (wmv is Dictionary):
			continue
		var wmd: Dictionary = wmv as Dictionary
		var wp: Vector3 = wmd["pos"] as Vector3
		var wh: float = float(wmd.get("height", 19.0))
		var wyaw: float = float(wmd.get("yaw", 0.0))
		var gy: float = maxf(sculpted_terrain_height_at(wp.x, wp.z, spline, river_pts), wp.y - 2.0)
		var base_p := Vector3(wp.x, gy, wp.z)
		var wxf := Transform3D(Basis(Vector3.UP, wyaw), base_p)
		for lx: float in [-1.8, 1.8]:
			for lz: float in [-1.8, 1.8]:
				var bot_l := Vector3(lx, -2.0, lz)
				var top_l := Vector3(lx * 0.25, wh, lz * 0.25)
				_add_beam(wood_batch, wxf * bot_l, wxf * top_l, 0.38, Color("7a4926"))
		for ly: float in [wh * 0.35, wh * 0.68]:
			var s_r: float = lerpf(3.6, 1.2, ly / wh)
			wood_batch.add_box(wxf * Transform3D(Basis.IDENTITY, Vector3(0.0, ly, 0.0)),
				Vector3(s_r, 0.36, s_r), Color("8f5830"))
		wm_anchors.append({
			"pos": base_p + Vector3.UP * (wh + 0.5),
			"yaw": wyaw,
			"phase": rng.randf() * TAU,
		})
		stats["props"] = int(stats["props"]) + 4
	context["windmill_anchors"] = wm_anchors

	# E. Pumpjack Base Frames (nodding horsehead walking beams animated in canyon_life.gd!)
	var pj_anchors: Array = []
	for pjv: Variant in lm.get("pumpjacks", []) as Array:
		if not (pjv is Dictionary):
			continue
		var pjd: Dictionary = pjv as Dictionary
		var pp: Vector3 = pjd["pos"] as Vector3
		var pyaw: float = float(pjd.get("yaw", 0.0))
		var gy: float = maxf(sculpted_terrain_height_at(pp.x, pp.z, spline, river_pts), pp.y - 2.0)
		var base_p := Vector3(pp.x, gy, pp.z)
		var pxf := Transform3D(Basis(Vector3.UP, pyaw), base_p)
		adobe_batch.add_box(pxf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.4, 0.0)),
			Vector3(4.2, 2.2, 11.5), Color("5e4b40"))
		for side: float in [-1.0, 1.0]:
			_add_beam(wood_batch, pxf * Vector3(side * 1.4, 1.0, -2.4), pxf * Vector3(side * 0.5, 8.2, 0.0), 0.48, Color("c44028"))
			_add_beam(wood_batch, pxf * Vector3(side * 1.4, 1.0, 2.4), pxf * Vector3(side * 0.5, 8.2, 0.0), 0.48, Color("c44028"))
		pj_anchors.append({
			"pos": base_p + Vector3.UP * 8.4,
			"yaw": pyaw,
			"phase": float(pjd.get("phase", 0.0)),
		})
		stats["props"] = int(stats["props"]) + 4
	context["pumpjack_anchors"] = pj_anchors

	# F. Lush Desert-Oasis Date Palms lining the Start Straight Oasis Lagoon & River Banks!
	var palm_spots: Array[Vector2] = [
		Vector2(-98.0, 242.0), Vector2(-72.0, 244.0), Vector2(-34.0, 240.0), Vector2(18.0, 238.0),
		Vector2(66.0, 242.0), Vector2(118.0, 244.0), Vector2(162.0, 242.0),
		Vector2(-128.0, 168.0), Vector2(-84.0, 188.0), Vector2(-36.0, 196.0), Vector2(22.0, 198.0),
		Vector2(76.0, 190.0), Vector2(124.0, 174.0), Vector2(158.0, 128.0),
		Vector2(-104.0, 124.0), Vector2(-58.0, 116.0), Vector2(4.0, 112.0), Vector2(68.0, 118.0),
		Vector2(-248.0, 234.0), Vector2(-212.0, 238.0), Vector2(-176.0, 246.0),
		Vector2(-276.0, 184.0), Vector2(-264.0, 146.0), Vector2(-348.0, 258.0),
		Vector2(-328.0, 266.0), Vector2(-296.0, 278.0),
	]
	var palm_crowns: Array = []
	for ps: Vector2 in palm_spots:
		if float(spline.plan_distance(Vector3(ps.x, 0.0, ps.y))) < 17.5:
			continue
		if float(split_route_closest(ps.x, ps.y, spline)["distance"]) < 14.0:
			continue
		var gy: float = sculpted_terrain_height_at(ps.x, ps.y, spline, river_pts)
		if gy < -0.9:
			gy = -0.6
		var ph: float = rng.randf_range(11.5, 16.5)
		var lean_ang: float = rng.randf() * TAU
		var lean_amt: float = rng.randf_range(1.2, 2.6)
		var crown_pos: Vector3 = _add_date_palm(palm_trunk_batch, palm_frond_batch,
			Vector3(ps.x, gy - 0.6, ps.y), ph, lean_ang, lean_amt, rng)
		palm_crowns.append({"pos": crown_pos, "phase": rng.randf() * TAU})
		stats["palms"] = int(stats["palms"]) + 1
	context["palm_crown_anchors"] = palm_crowns

	# G. Iconic Stylized Saguaro Cacti & Desert Agave Rosettes scattered cleanly off-track!
	for ci in 150:
		var cx: float = rng.randf_range(-420.0, 420.0)
		var cz: float = rng.randf_range(-380.0, 340.0)
		# Strictly outside drivable main road, split route, and turquoise river!
		if float(spline.plan_distance(Vector3(cx, 0.0, cz))) < 19.5:
			continue
		if float(split_route_closest(cx, cz, spline)["distance"]) < 16.5:
			continue
		var gy: float = sculpted_terrain_height_at(cx, cz, spline, river_pts)
		if gy < 0.2 or gy > 52.0:
			continue
		var ch: float = rng.randf_range(5.2, 9.8)
		_add_saguaro_cactus(cacti_batch, Vector3(cx, gy - 0.3, cz), ch, rng.randf() * TAU, rng)
		stats["cacti"] = int(stats["cacti"]) + 1

	# Low desert boulders & golden-sage scrub tufts dotting the canyon floor
	for bi in 95:
		var bx: float = rng.randf_range(-410.0, 410.0)
		var bz: float = rng.randf_range(-360.0, 330.0)
		if float(spline.plan_distance(Vector3(bx, 0.0, bz))) < 19.0:
			continue
		if float(split_route_closest(bx, bz, spline)["distance"]) < 15.0:
			continue
		var gy: float = sculpted_terrain_height_at(bx, bz, spline, river_pts)
		if gy < 0.0 or gy > 50.0:
			continue
		var bs: float = rng.randf_range(1.8, 4.6)
		adobe_batch.add_box(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(bx, gy + bs * 0.25, bz)),
			Vector3(bs * 1.3, bs * 0.85, bs), STRATA_PALETTE[bi % STRATA_PALETTE.size()])
		stats["props"] = int(stats["props"]) + 1

	adobe_batch.flush_to(parent, "CanyonPueblosAndDesertRocks", true, adobe_mat)
	wood_batch.flush_to(parent, "CanyonMinesTowersAndWindmills", true, timber_mat)
	cacti_batch.flush_to(parent, "CanyonSaguaroCacti", true, SceneryKit.vertex_material())
	palm_trunk_batch.flush_to(parent, "OasisDatePalmTrunks", true, timber_mat)
	palm_frond_batch.flush_to(parent, "OasisDatePalmFronds", false, SceneryKit.vertex_material())

	var win_glow := StandardMaterial3D.new()
	win_glow.vertex_color_use_as_albedo = true
	win_glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	win_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	win_glow.emission_enabled = true
	win_glow.emission = Color("ffc848")
	win_glow.emission_energy_multiplier = 2.2
	glow_batch.flush_to(parent, "CanyonPuebloAndMineGlow", false, win_glow)


static func _add_saguaro_cactus(batch: PropBatch, base: Vector3, height: float, yaw: float,
		rng: RandomNumberGenerator) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), base)
	var c_main: Color = Color("3c8c42") if rng.randf() > 0.4 else Color("4a9c48")
	var c_arm: Color = c_main.lightened(0.06)
	var rad: float = 0.56 + height * 0.025
	# Ribbed central cactus trunk
	batch.add_cylinder(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, height * 0.5, 0.0)),
		rad, height, 7, c_main)
	# Iconic curved left & right saguaro arms
	var arm_h1: float = height * rng.randf_range(0.42, 0.56)
	var arm_l1: float = height * rng.randf_range(0.28, 0.40)
	batch.add_cylinder(xf * Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(rad + 0.65, arm_h1, 0.0)),
		rad * 0.72, 1.5, 6, c_arm)
	batch.add_cylinder(xf * Transform3D(Basis.IDENTITY, Vector3(rad + 1.32, arm_h1 + arm_l1 * 0.5, 0.0)),
		rad * 0.70, arm_l1, 6, c_arm)
	if rng.randf() > 0.25:
		var arm_h2: float = height * rng.randf_range(0.52, 0.68)
		var arm_l2: float = height * rng.randf_range(0.24, 0.36)
		batch.add_cylinder(xf * Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-rad - 0.60, arm_h2, 0.0)),
			rad * 0.68, 1.4, 6, c_arm)
		batch.add_cylinder(xf * Transform3D(Basis.IDENTITY, Vector3(-rad - 1.24, arm_h2 + arm_l2 * 0.5, 0.0)),
			rad * 0.66, arm_l2, 6, c_arm)
	# Small desert agave leaves around base
	for ai in 5:
		var aa: float = TAU * float(ai) / 5.0
		var axf := xf * Transform3D(Basis(Vector3.UP, aa) * Basis(Vector3.RIGHT, 0.78),
			Vector3(cos(aa) * 0.9, 0.55, sin(aa) * 0.9))
		batch.add_cone(axf, 0.32, 1.6, 4, Color("569e54"))


static func _add_date_palm(trunk_batch: PropBatch, frond_batch: PropBatch, base: Vector3,
		height: float, lean_ang: float, lean_amt: float, rng: RandomNumberGenerator) -> Vector3:
	var segs: int = 5
	var prev_p: Vector3 = base
	for s in segs:
		var t1: float = float(s + 1) / float(segs)
		var curve: float = t1 * t1 * lean_amt
		var next_p: Vector3 = base + Vector3(cos(lean_ang) * curve, height * t1, sin(lean_ang) * curve)
		var rad: float = lerpf(0.62, 0.34, t1)
		_add_beam(trunk_batch, prev_p, next_p, rad * 1.65, Color("8a5c34") if s % 2 == 0 else Color("754b28"))
		prev_p = next_p
	# Arching lush emerald-green palm fronds radiating from crown!
	var frond_n: int = 9
	for fi in frond_n:
		var fa: float = TAU * float(fi) / float(frond_n) + rng.randf_range(-0.14, 0.14)
		var dir := Vector3(cos(fa), 0.0, sin(fa))
		var side := Vector3(-dir.z, 0.0, dir.x)
		var flen: float = rng.randf_range(4.2, 5.8)
		var p0: Vector3 = prev_p
		var p1: Vector3 = prev_p + dir * (flen * 0.50) + Vector3.UP * 1.45
		var p2: Vector3 = prev_p + dir * flen - Vector3.UP * 0.75
		var col: Color = Color("3a9c46") if fi % 2 == 0 else Color("54b448")
		frond_batch.add_triangle(p0 - side * 0.25, p1 - side * 0.82, p1 + side * 0.82, col)
		frond_batch.add_triangle(p0 - side * 0.25, p1 + side * 0.82, p0 + side * 0.25, col)
		frond_batch.add_triangle(p1 - side * 0.82, p2, p1 + side * 0.82, col.lightened(0.08))
	return prev_p


# --------------------------------------------------------------------------
# Shared Geometry & Clearance Helpers
# --------------------------------------------------------------------------


static func _pier_xz_clear(pts: PackedVector3Array, hws: PackedFloat32Array,
		self_idx: int, xz: Vector2, spline: RefCounted) -> bool:
	var n: int = pts.size()
	for j in n:
		var di: int = absi(j - self_idx)
		if mini(di, n - di) <= 18:
			continue
		var pj: Vector3 = pts[j]
		if Vector2(pj.x - xz.x, pj.z - xz.y).length() < hws[j] + 3.6:
			return false
	# Also verify strictly clear of RimMesaSplit!
	var sc: Dictionary = split_route_closest(xz.x, xz.y, spline)
	if float(sc["distance"]) < float(sc["half_width"]) + 3.2:
		return false
	return true


static func _add_beam(batch: PropBatch, a: Vector3, b: Vector3, thickness: float,
		col: Color) -> void:
	var seg: Vector3 = b - a
	var seg_len: float = seg.length()
	if seg_len < 0.05:
		return
	var dir: Vector3 = seg / seg_len
	var ref: Vector3 = Vector3.UP if absf(dir.y) < 0.92 else Vector3.RIGHT
	var side: Vector3 = dir.cross(ref).normalized()
	var up: Vector3 = side.cross(dir).normalized()
	batch.add_box(Transform3D(Basis(side, up, -dir), (a + b) * 0.5),
		Vector3(thickness, thickness, seg_len), col)


static func _catmull_v3(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2: float = t * t
	var t3: float = t2 * t
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)


static func _count_draws(root: Node) -> int:
	var count: int = 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D or cur is MultiMeshInstance3D:
			count += 1
		for child: Node in cur.get_children():
			stack.append(child)
	return count
