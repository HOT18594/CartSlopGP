extends RefCounted
## Monumental Great Smoky Mountains wilderness & landmark builder for
## REDWOOD VALLEY (`meadow`).
##
## Builds a dense, vertical, architecturally sealed autumn mountain valley with:
##   * 360-degree 3-tier misty Great Smoky Mountains ridges & sunlit cloud bank
##   * Continuous sculpted valley terrain with depressed rocky river gorge
##   * Towering stratified mossy granite cliffs on the RIGHT of the mountain
##     climb & Waterfall amphitheater (grounded below y = -8 m)
##   * Monumental 45-70 m fluted cinnamon-bark ancient redwoods + vibrant fiery
##     autumn maples/oaks + exposed gnarled 3D cliff roots + hollowed redwood arch
##   * Hero Landmark 1: Broken Stone-and-Timber Gorge Bridge over 16 m chasm
##   * Hero Landmark 2: 42 m multi-tiered cascading waterfall + realistic
##     vertex-coded whitewater river, emerald plunge pool, and creek tributary
##   * Logging Camp Cedar Start/Finish Arch, Rustic Sawmill & Elevated Flume,
##     Timber Suspension Bridge towers/cables, and continuous timber-and-rope
##     trail lantern guardrails along cliff edges.
##
## All decorative meshes avoid adding redundant StaticBody3D colliders near the
## road (RibbonTrack owns RibbonBarriers & RoadCollision) so preview_verify's
## SOLID_MARGIN invariant is guaranteed clean.

const RedwoodCourse := preload("res://scripts/minigames/maps/meadow/redwood_course.gd")
const AaaMaterials := preload("res://scripts/minigames/scenery/aaa_materials.gd")
const PropBatch := preload("res://scripts/minigames/scenery/prop_batch.gd")
const SceneryKit := preload("res://scripts/minigames/scenery/scenery_kit.gd")
const RibbonTrack := preload("res://scripts/minigames/tiles/ribbon_track.gd")

const SEED: int = 20261127
const TERRAIN_EXTENT: float = 640.0
const TERRAIN_SUBDIVS: int = 96


static func build(holder: Node3D, spline: RefCounted) -> Dictionary:
	var stats: Dictionary = {
		"objects": 0,
		"draws": 0,
		"trees": 0,
		"cliffs": 0,
		"guardrails": 0,
		"props": 0,
	}
	if holder == null or spline == null:
		return stats

	var lm: Dictionary = RedwoodCourse.landmarks(spline)
	var river_pts: Array[Vector3] = []
	for pt: Variant in lm.get("river_points", []) as Array:
		if pt is Vector3:
			river_pts.append(pt as Vector3)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED

	# World-space triplanar double-sided materials with normal-only relief
	# (ZERO dark diffuse texture multiplication so cliffs, boulders & bark never go black!)
	var rock_mat: StandardMaterial3D = AaaMaterials.textured_material(
		"", "concrete_floor_worn_001_nor.jpg",
		Color.WHITE, Vector3(0.14, 0.14, 0.14), 0.86, 0.0, true)
	rock_mat.normal_scale = 0.44
	var bark_mat: StandardMaterial3D = AaaMaterials.textured_material(
		"", "pinebark_nor.jpg",
		Color.WHITE, Vector3(0.24, 0.18, 0.24), 0.84, 0.0, true)
	bark_mat.normal_scale = 0.45
	var timber_mat: StandardMaterial3D = AaaMaterials.textured_material(
		"", "bark_nor.jpg",
		Color.WHITE, Vector3(0.36, 0.36, 0.36), 0.78, 0.0, true)
	timber_mat.normal_scale = 0.40
	var stone_mat: StandardMaterial3D = AaaMaterials.textured_material(
		"", "concrete_floor_worn_001_nor.jpg",
		Color.WHITE, Vector3(0.22, 0.22, 0.22), 0.84, 0.0, true)
	stone_mat.normal_scale = 0.42

	_build_smoky_horizon_and_clouds(holder, rng, stats)
	_build_sculpted_valley_terrain(holder, spline, river_pts, stats)
	_build_mountain_cliffs_and_retaining(holder, spline, lm, rock_mat, timber_mat, rng, stats)
	_build_realistic_river_and_pool(holder, lm, river_pts, rock_mat, rng, stats)
	_build_waterfall_landmark(holder, lm, rock_mat, rng, stats)
	_build_waterfall_bridge(holder, spline, lm, stone_mat, timber_mat, stats)
	_build_broken_bridge_landmark(holder, spline, lm, stone_mat, timber_mat, rng, stats)
	_build_hollow_redwood_arch(holder, lm, bark_mat, rng, stats)
	_build_start_arch_and_camp(holder, spline, lm, river_pts, timber_mat, stone_mat, rng, stats)
	_build_sawmill_and_suspension_bridge(holder, spline, lm, timber_mat, stone_mat, stats)
	_build_guardrails_and_gnarled_roots(holder, spline, lm, bark_mat, timber_mat, rng, stats)
	_build_redwood_and_autumn_forest(holder, spline, lm, river_pts, bark_mat, rng, stats)

	stats["objects"] = int(stats["trees"]) + int(stats["cliffs"]) \
		+ int(stats["guardrails"]) + int(stats["props"]) + 18
	stats["draws"] = _count_draws(holder)
	return stats


## Shared terrain elevation helper so trees, ferns, boulders, and cliffs sit
## solidly grounded on the sculpted valley floor.
static func terrain_height_at(wx: float, wz: float, river_pts: Array[Vector3]) -> float:
	# Gentle rolling woodland basin across the interior valley
	var roll: float = sin(wx * 0.011 + 0.4) * cos(wz * 0.010 - 0.3) * 2.4 \
		+ sin(wx * 0.025 - wz * 0.021) * 1.15
	var base_y: float = 1.6 + roll

	# Subtle foothills rising gently beyond the Eastern & Northern track rim
	var east_rise: float = smoothstep(370.0, 560.0, wx) * 28.0
	var north_rise: float = smoothstep(-320.0, -540.0, wz) * 32.0
	var sw_cliff_rise: float = smoothstep(260.0, 420.0, -wx) * smoothstep(140.0, 290.0, wz) * 26.0
	base_y += east_rise + north_rise + sw_cliff_rise

	# Depress a continuous rocky river gorge channel along river_pts
	var min_rd: float = INF
	for i in range(river_pts.size() - 1):
		var a: Vector3 = river_pts[i]
		var b: Vector3 = river_pts[i + 1]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var ap := Vector2(wx - a.x, wz - a.z)
		var lsq: float = ab.length_squared()
		var t: float = clampf(ap.dot(ab) / maxf(lsq, 0.001), 0.0, 1.0)
		var c := Vector2(a.x, a.z) + ab * t
		min_rd = minf(min_rd, Vector2(wx - c.x, wz - c.y).length())

	# Plunge pool depression around (-212, 232)
	var pool_d: float = Vector2(wx + 212.0, wz - 232.0).length()
	var pool_carve: float = 1.0 - smoothstep(18.0, 44.0, pool_d)
	var river_carve: float = 1.0 - smoothstep(12.0, 34.0, min_rd)
	var water_carve: float = maxf(river_carve, pool_carve)
	return lerpf(base_y, -3.4, water_carve)


## Plan-view closest distance & elevation to any split route (e.g. River-Ford
## shortcut) on `spline` so terrain, trees, and ferns never encroach on it.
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
	var splits: Array = raw_splits as Array
	for route_v: Variant in splits:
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


## Exact sculpted terrain elevation including main-road & split-route roadbed
## depressions so flora/props sit flush on the sculpted ground and never poke
## through or float above banked mountain curves.
static func sculpted_terrain_height_at(wx: float, wz: float, spline: RefCounted,
		river_pts: Array[Vector3]) -> float:
	var ty: float = terrain_height_at(wx, wz, river_pts)
	if spline == null:
		return ty

	# Blend cleanly under drivable main road (except inside Broken Bridge gorge,
	# Waterfall Overlook Bridge gorge, and Timber Suspension Bridge so open water
	# channels & stone bridge arches remain cleanly visible beneath the decks!).
	var cl: Dictionary = spline.plan_closest(Vector3(wx, 0.0, wz))
	var rd: float = float(cl["distance"])
	var rs: float = float(cl["s"])
	var total_len: float = maxf(float(spline.total_length), 1.0)
	var over_bridge: bool = (rs >= 1844.0 and rs <= 1922.0) \
		or (rs >= total_len * 0.883 and rs <= total_len * 0.943) \
		or (rs >= 2248.0 and rs <= 2298.0)
	if not over_bridge and rd < 40.0:
		var road_y: float = float(spline.height_at(rs))
		var bank_rad: float = float(spline.bank_at(rs)) if spline.has_method("bank_at") else 0.0
		var hw: float = float(spline.half_width_at(rs)) if spline.has_method("half_width_at") else 9.0
		var bank_drop: float = absf(sin(bank_rad)) * (hw + 2.5) + 1.55
		var blend: float = 1.0 - smoothstep(14.0, 40.0, rd)
		var target_y: float = road_y - bank_drop - 0.55
		ty = lerpf(ty, target_y, blend)
		if rd < 22.0:
			ty = minf(ty, road_y - bank_drop - 0.55)
	elif over_bridge and rd < 22.0:
		ty = minf(ty, -2.4)

	# Depress cleanly below every River-Ford split route segment so zero green
	# terrain triangles ever poke through the lower split road!
	var sc: Dictionary = split_route_closest(wx, wz, spline)
	var sd: float = float(sc["distance"])
	if sd < 30.0:
		var sy: float = float(sc["y"])
		var shw: float = float(sc["half_width"])
		var sbank: float = float(sc["bank_rad"])
		var sdrop: float = absf(sin(sbank)) * (shw + 2.0) + 1.55
		var sblend: float = 1.0 - smoothstep(11.0, 30.0, sd)
		ty = lerpf(ty, sy - sdrop, sblend)
		if sd < shw + 15.0:
			ty = minf(ty, sy - sdrop)

	# Extra basin depression at the shallow wet-stone creek crossing
	var ford_d: float = Vector2(wx + 236.0, wz - 34.0).length()
	if ford_d < 22.0:
		ty = minf(ty, 0.35)
	return ty


# --------------------------------------------------------------------------
# 1. Great Smoky Mountains 360-degree layered misty ridges & cloud bank
# --------------------------------------------------------------------------


static func _build_smoky_horizon_and_clouds(parent: Node3D,
		rng: RandomNumberGenerator, stats: Dictionary) -> void:
	var ridge_batch := PropBatch.new()
	# Three concentric atmospheric perspective tiers:
	#   Tier 0: Foreground fiery autumn forested ridges (crimson / burnt orange / sage)
	#   Tier 1: Midground misty Smoky sage-gold ridges
	#   Tier 2: Far Great Smoky Mountains hazy blue-grey peaks
	var tiers: Array[Dictionary] = [
		{
			"radius": 610.0, "width": 175.0, "h_min": 58.0, "h_max": 108.0,
			"count": 28, "base_y": -14.0,
			"col_lo": Color("6a7840"), "col_mid": Color("c75c24"), "col_hi": Color("e3922e"),
		},
		{
			"radius": 870.0, "width": 235.0, "h_min": 96.0, "h_max": 168.0,
			"count": 32, "base_y": -18.0,
			"col_lo": Color("7d9182"), "col_mid": Color("a69b7c"), "col_hi": Color("c7ae82"),
		},
		{
			"radius": 1180.0, "width": 310.0, "h_min": 148.0, "h_max": 248.0,
			"count": 36, "base_y": -22.0,
			"col_lo": Color("8299ab"), "col_mid": Color("9cb0be"), "col_hi": Color("bdccd6"),
		},
	]

	for t_idx in tiers.size():
		var td: Dictionary = tiers[t_idx]
		var cnt: int = int(td["count"])
		var rad: float = float(td["radius"])
		var wid: float = float(td["width"])
		var h_min: float = float(td["h_min"])
		var h_max: float = float(td["h_max"])
		var base_y: float = float(td["base_y"])
		var col_lo: Color = td["col_lo"] as Color
		var col_mid: Color = td["col_mid"] as Color
		var col_hi: Color = td["col_hi"] as Color

		for i in cnt:
			var ang: float = TAU * float(i) / float(cnt) + float(t_idx) * 0.19
			var r_var: float = rad + rng.randf_range(-34.0, 38.0)
			var cx: float = cos(ang) * r_var
			var cz: float = sin(ang) * r_var
			var pk_h: float = rng.randf_range(h_min, h_max)
			var base_r: float = wid * rng.randf_range(0.55, 0.85)
			_add_layered_ridge_peak(ridge_batch, Vector3(cx, base_y, cz),
				base_r, pk_h, ang + PI * 0.5, col_lo, col_mid, col_hi, rng)
			stats["cliffs"] = int(stats["cliffs"]) + 1

	ridge_batch.flush_to(parent, "SmokyMountainHorizons", false, SceneryKit.vertex_material())

	# Soft luminous Great Smoky Mountains layered cloud bank high overhead
	var cloud_batch := PropBatch.new()
	var cloud_warm := Color("f7efde")
	var cloud_lit := Color("fffaf0")
	var cloud_belly := Color("d6dde2")
	for c_i in 34:
		var ang: float = TAU * float(c_i) / 34.0 + rng.randf_range(-0.08, 0.08)
		var dist: float = rng.randf_range(340.0, 960.0)
		var cy: float = rng.randf_range(148.0, 215.0)
		var center := Vector3(cos(ang) * dist, cy, sin(ang) * dist)
		var yaw: float = rng.randf_range(0.0, TAU)
		for p_i in 5:
			var off := Vector3(
				rng.randf_range(-38.0, 38.0),
				rng.randf_range(-5.5, 9.5),
				rng.randf_range(-24.0, 24.0)
			)
			var sx: float = rng.randf_range(34.0, 68.0)
			var sy: float = rng.randf_range(11.0, 22.0)
			var sz: float = rng.randf_range(26.0, 52.0)
			var col: Color = cloud_lit if off.y > 3.5 else (cloud_warm if off.y > -1.0 else cloud_belly)
			var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sx, sy, sz)), center + off)
			cloud_batch.add_box(xf, Vector3.ONE, col)
	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.vertex_color_use_as_albedo = true
	cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloud_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.72)
	cloud_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloud_batch.flush_to(parent, "SmokyCloudBank", false, cloud_mat)


static func _add_layered_ridge_peak(batch: PropBatch, center: Vector3,
		base_radius: float, peak_height: float, ridge_yaw: float,
		col_lo: Color, col_mid: Color, col_hi: Color,
		rng: RandomNumberGenerator) -> void:
	var sides: int = 10
	var rings: int = 4
	var stretch_x: float = rng.randf_range(1.25, 1.85)
	var stretch_z: float = rng.randf_range(0.62, 0.92)
	var rot := Basis(Vector3.UP, ridge_yaw)
	var ring_pts: Array = []
	for r_i in rings:
		var t: float = float(r_i) / float(rings)
		var y: float = center.y + peak_height * pow(t, 0.82)
		var scale_r: float = lerpf(1.15, 0.22, t)
		var pts: Array[Vector3] = []
		for s in sides:
			var a: float = TAU * float(s) / float(sides)
			var n_mod: float = 1.0 + 0.18 * sin(a * 3.0 + float(r_i) * 0.7)
			var loc := Vector3(
				cos(a) * base_radius * stretch_x * scale_r * n_mod,
				0.0,
				sin(a) * base_radius * stretch_z * scale_r * n_mod
			)
			var wp: Vector3 = center + rot * loc
			wp.y = y + sin(a * 2.0) * peak_height * 0.05 * (1.0 - t)
			pts.append(wp)
		ring_pts.append(pts)
	var summit := Vector3(center.x, center.y + peak_height * 1.04, center.z)
	for r_i in rings - 1:
		var lo: Array = ring_pts[r_i] as Array
		var hi: Array = ring_pts[r_i + 1] as Array
		var shade_base: Color = col_lo.lerp(col_mid, float(r_i) / float(rings - 1))
		if r_i == rings - 2:
			shade_base = col_mid.lerp(col_hi, 0.65)
		for s in sides:
			var sn: int = (s + 1) % sides
			var shade: Color = shade_base.darkened(0.06) if s % 2 == 0 else shade_base.lightened(0.04)
			var mid: Vector3 = (lo[s] + lo[sn] + hi[s] + hi[sn]) * 0.25
			var out_v: Vector3 = Vector3(mid.x - center.x, base_radius * 0.35, mid.z - center.z).normalized()
			_quad_out(batch, lo[s], hi[s], hi[sn], lo[sn], shade, out_v)
	var top_ring: Array = ring_pts[rings - 1] as Array
	for s in sides:
		var sn: int = (s + 1) % sides
		var mid: Vector3 = (top_ring[s] + top_ring[sn] + summit) / 3.0
		var out_v: Vector3 = Vector3(mid.x - center.x, base_radius * 0.45, mid.z - center.z).normalized()
		_tri_out(batch, top_ring[s], summit, top_ring[sn], col_hi, out_v)


# --------------------------------------------------------------------------
# 2. Continuous sculpted autumn valley floor & far basin skirt
# --------------------------------------------------------------------------


static func _build_sculpted_valley_terrain(parent: Node3D, spline: RefCounted,
		river_pts: Array[Vector3], stats: Dictionary) -> void:
	var n: int = TERRAIN_SUBDIVS
	var stride: int = n + 1
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var indices := PackedInt32Array()
	verts.resize(stride * stride)
	cols.resize(stride * stride)

	var col_moss := Color("3e6429")
	var col_forest := Color("4f7432")
	var col_autumn_floor := Color("8d5e2b")
	var col_gold_glade := Color("a97d32")
	var col_riverbed := Color("4a473a")
	var col_rock_slope := Color("62685d")

	for iz in stride:
		var tz: float = float(iz) / float(n)
		var wz: float = lerpf(-TERRAIN_EXTENT, TERRAIN_EXTENT, tz)
		for ix in stride:
			var tx: float = float(ix) / float(n)
			var wx: float = lerpf(-TERRAIN_EXTENT, TERRAIN_EXTENT, tx)
			var idx: int = iz * stride + ix

			var ty: float = sculpted_terrain_height_at(wx, wz, spline, river_pts)

			verts[idx] = Vector3(wx, ty, wz)

			# Rich organic autumn forest floor colouring
			var n1: float = 0.5 + 0.5 * sin(wx * 0.032 + 1.1) * cos(wz * 0.029 - 0.7)
			var n2: float = 0.5 + 0.5 * sin(wx * 0.071 - wz * 0.058)
			var c: Color = col_moss.lerp(col_forest, n1)
			c = c.lerp(col_autumn_floor, smoothstep(0.42, 0.85, n2) * 0.58)
			c = c.lerp(col_gold_glade, smoothstep(0.68, 0.96, n1 * n2) * 0.45)
			if ty < -0.5:
				c = c.lerp(col_riverbed, smoothstep(-0.3, -2.4, ty))
			elif ty > 14.0:
				c = c.lerp(col_rock_slope, smoothstep(14.0, 32.0, ty) * 0.65)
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
	mi.name = "RedwoodSculptedValley"
	mi.mesh = mesh
	mi.material_override = SceneryKit.fluid_ground_material(
		Color(0.96, 0.99, 0.90), Color(1.06, 0.95, 0.82), 0.028, 0.16, 0.92)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

	# Far valley basin floor skirt sealing horizon beneath distant ridges
	var skirt := PropBatch.new()
	var far_ext: float = 1550.0
	var fy: float = -16.0
	skirt.add_quad(
		Vector3(-far_ext, fy, -far_ext), Vector3(-far_ext, fy, far_ext),
		Vector3(far_ext, fy, far_ext), Vector3(far_ext, fy, -far_ext),
		Color("4b5e3c"))
	skirt.flush_to(parent, "FarValleySkirt", false, SceneryKit.vertex_material())
	stats["props"] = int(stats["props"]) + 2


# --------------------------------------------------------------------------
# 3. Towering stratified mossy granite cliffs (RIGHT of climb + Waterfall)
#    and sealed under-road stone/timber retaining buttresses
# --------------------------------------------------------------------------


static func _build_mountain_cliffs_and_retaining(parent: Node3D, spline: RefCounted,
		lm: Dictionary, rock_mat: Material, timber_mat: Material,
		rng: RandomNumberGenerator, stats: Dictionary) -> void:
	var cliff_batch := PropBatch.new()
	var moss_batch := PropBatch.new()
	var brace_batch := PropBatch.new()
	var total: float = float(lm["total_length"])

	# A. Continuous towering stratified granite cliff wall on the RIGHT (+r)
	#    of The Great Mountain Ascent (s = 300 .. 1540 m)!
	var climb_start: float = total * 0.13
	var climb_end: float = total * 0.66
	var step_m: float = 24.0
	var s: float = climb_start
	var c_idx: int = 0
	while s <= climb_end:
		var fr: Dictionary = spline.sample(s)
		var pos: Vector3 = fr["position"] as Vector3
		var fwd: Vector3 = fr["forward"] as Vector3
		var right: Vector3 = fr["flat_right"] as Vector3
		var hw: float = float(fr["half_width"])
		var yaw: float = atan2(-fwd.x, -fwd.z)

		# 3 tiered rock strata rising up to +22..+34 m above the road (peak ~ +58 m!)
		var wall_h: float = rng.randf_range(22.0, 34.0)
		var base_y: float = -8.0
		var tier_count: int = 3
		for t_i in tier_count:
			var frac: float = float(t_i) / float(tier_count)
			var lat: float = hw + 12.2 + float(t_i) * 5.2 + rng.randf_range(-0.6, 1.2)
			var t_top: float = pos.y + lerpf(9.5, wall_h, float(t_i + 1) / float(tier_count))
			var h_box: float = t_top - base_y
			var w_box: float = rng.randf_range(13.0, 18.0)
			var l_box: float = step_m * rng.randf_range(1.12, 1.32)
			var center: Vector3 = pos + right * (lat + w_box * 0.50)
			center.y = base_y + h_box * 0.5
			var tilt_z: float = rng.randf_range(-0.07, 0.07)
			var xf := Transform3D(Basis(Vector3.UP, yaw + rng.randf_range(-0.10, 0.10))
				* Basis(Vector3.FORWARD, tilt_z), center)
			var rock_col: Color = Color("70766c").lerp(Color("5b6158"), frac)
			cliff_batch.add_box(xf, Vector3(w_box, h_box, l_box), rock_col)

			# Thick mossy green cap slab resting atop each granite terrace
			var cap_c: Vector3 = center + Vector3.UP * (h_box * 0.5 + 0.35)
			var cap_xf := Transform3D(Basis(Vector3.UP, yaw), cap_c)
			var moss_c: Color = Color("4c7b2c") if (c_idx + t_i) % 2 == 0 else Color("638c34")
			moss_batch.add_box(cap_xf, Vector3(w_box * 1.02, 1.1, l_box * 0.94), moss_c)
			stats["cliffs"] = int(stats["cliffs"]) + 1

		# Seal underneath the elevated outer cliffside road with rustic stone
		# retaining walls & timber diagonal struts (strictly below the lowered
		# banked left soffit so ZERO rock or timber ever pokes through -18° curves!).
		if pos.y > 5.5:
			var banked_r: Vector3 = fr["right"] as Vector3
			var banked_u: Vector3 = fr["up"] as Vector3
			var left_soffit_y: float = (pos - banked_r * (hw + 0.85) - banked_u * (RibbonTrack.DECK_THICKNESS + 0.22)).y
			var ret_bot_y: float = -8.0
			var ret_h: float = maxf(left_soffit_y - ret_bot_y, 2.0)
			var ret_c: Vector3 = pos - right * (hw + 1.25)
			ret_c.y = ret_bot_y + ret_h * 0.5
			var ret_xf := Transform3D(Basis(Vector3.UP, yaw), ret_c)
			cliff_batch.add_box(ret_xf, Vector3(3.4, ret_h, step_m * 1.08), Color("625f57"))
			# Heavy cedar cantilever trestle knee-brace anchored cleanly below left soffit
			var brace_top_p: Vector3 = pos - banked_r * (hw + 0.65) - banked_u * (RibbonTrack.DECK_THICKNESS + 0.28)
			var brace_bot_p: Vector3 = pos - right * (hw + 2.95)
			brace_bot_p.y = left_soffit_y - 4.4
			_add_segment_beam(brace_batch, brace_bot_p, brace_top_p, 0.72, Color("5e3c22"))
		s += step_m
		c_idx += 1

	# B. Dramatic Amphitheater Cliffs wrapping the 42 m Waterfall Pass-By (s = 1990..2230 m)
	var wf_start: float = total * 0.855
	var wf_end: float = total * 0.955
	var ws: float = wf_start
	while ws <= wf_end:
		var fr: Dictionary = spline.sample(ws)
		var pos: Vector3 = fr["position"] as Vector3
		var fwd: Vector3 = fr["forward"] as Vector3
		var right: Vector3 = fr["flat_right"] as Vector3
		var hw: float = float(fr["half_width"])
		var yaw: float = atan2(-fwd.x, -fwd.z)
		var dist_to_wf: float = absf(ws - total * 0.913)
		var wf_peak: float = lerpf(46.0, 26.0, clampf(dist_to_wf / 110.0, 0.0, 1.0))

		for t_i in 3:
			var lat: float = hw + 12.4 + float(t_i) * 5.2
			var top_y: float = pos.y + wf_peak * lerpf(0.45, 1.0, float(t_i + 1) / 3.0)
			var h_b: float = top_y + 8.0
			var w_b: float = rng.randf_range(14.0, 20.0)
			var c_pt: Vector3 = pos + right * (lat + w_b * 0.50)
			c_pt.y = -8.0 + h_b * 0.5
			var xf := Transform3D(Basis(Vector3.UP, yaw + rng.randf_range(-0.08, 0.08)), c_pt)
			cliff_batch.add_box(xf, Vector3(w_b, h_b, 26.0), Color("5c6760"))
			moss_batch.add_box(Transform3D(Basis(Vector3.UP, yaw), c_pt + Vector3.UP * (h_b * 0.5 + 0.3)),
				Vector3(w_b * 1.02, 1.2, 24.5), Color("45752a"))
			stats["cliffs"] = int(stats["cliffs"]) + 1
		ws += 21.0

	# C. Gorge Canyon Walls framing the Broken Bridge riverbanks
	var gorge_bluffs: Array[Array] = [
		[Vector3(-335.0, 12.0, -4.0), Vector3(24.0, 38.0, 32.0), 0.2],
		[Vector3(-338.0, 11.0, 68.0), Vector3(24.0, 36.0, 34.0), -0.15],
		[Vector3(-262.0, 9.0, 18.0), Vector3(16.0, 22.0, 20.0), 0.35],
		[Vector3(-262.0, 8.0, 52.0), Vector3(16.0, 20.0, 20.0), -0.25],
	]
	for gb: Array in gorge_bluffs:
		var p: Vector3 = gb[0] as Vector3
		var sz: Vector3 = gb[1] as Vector3
		var yw: float = float(gb[2])
		var xf := Transform3D(Basis(Vector3.UP, yw), Vector3(p.x, p.y - sz.y * 0.25, p.z))
		cliff_batch.add_box(xf, sz, Color("666d63"))
		moss_batch.add_box(Transform3D(Basis(Vector3.UP, yw), xf.origin + Vector3.UP * (sz.y * 0.5 + 0.3)),
			Vector3(sz.x * 1.02, 1.1, sz.z * 1.02), Color("527d30"))
		stats["cliffs"] = int(stats["cliffs"]) + 1

	cliff_batch.flush_to(parent, "MountainGraniteCliffs", true, rock_mat)
	moss_batch.flush_to(parent, "CliffMossCaps", false, SceneryKit.vertex_material())
	brace_batch.flush_to(parent, "CliffRetainingBraces", false, timber_mat)


# --------------------------------------------------------------------------
# 4. Realistic winding whitewater river, emerald plunge pool, creek ford & boulders
# --------------------------------------------------------------------------


static func _build_realistic_river_and_pool(parent: Node3D, lm: Dictionary,
		river_pts: Array[Vector3], rock_mat: Material,
		rng: RandomNumberGenerator, stats: Dictionary) -> void:
	var water_mat: ShaderMaterial = AaaMaterials.water_material(
		Color("c28f3d"), Color("24a8a3"), Color("0d4057"), Color("dce8f2"))

	# Sample smooth Catmull-Rom river centerline
	var smooth_pts := PackedVector3Array()
	var n_r: int = river_pts.size()
	for i in range(n_r - 1):
		var p0: Vector3 = river_pts[maxi(i - 1, 0)]
		var p1: Vector3 = river_pts[i]
		var p2: Vector3 = river_pts[i + 1]
		var p3: Vector3 = river_pts[mini(i + 2, n_r - 1)]
		var steps: int = 12 + (1 if i == n_r - 2 else 0)
		for j in steps:
			var t: float = float(j) / 12.0
			smooth_pts.append(_catmull(p0, p1, p2, p3, t))

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var cross_segs: int = 12
	var pool_pos: Vector3 = (lm["plunge_pool"] as Dictionary)["pos"] as Vector3
	var bridge_pos: Vector3 = (lm["broken_bridge"] as Dictionary)["pos"] as Vector3
	var v_accum: float = 0.0

	for i in range(smooth_pts.size() - 1):
		var a: Vector3 = smooth_pts[i]
		var b: Vector3 = smooth_pts[i + 1]
		var seg_len: float = a.distance_to(b)
		var f0: Vector3 = (smooth_pts[mini(i + 1, smooth_pts.size() - 1)] - smooth_pts[maxi(i - 1, 0)])
		f0.y = 0.0
		f0 = f0.normalized() if f0.length_squared() > 0.001 else Vector3.FORWARD
		var f1: Vector3 = (smooth_pts[mini(i + 2, smooth_pts.size() - 1)] - smooth_pts[i])
		f1.y = 0.0
		f1 = f1.normalized() if f1.length_squared() > 0.001 else f0
		var r0: Vector3 = f0.cross(Vector3.UP).normalized()
		var r1: Vector3 = f1.cross(Vector3.UP).normalized()

		# Widen naturally into the Foaming Emerald Plunge Pool around (-212, 232)
		var dp0: float = Vector2(a.x - pool_pos.x, a.z - pool_pos.z).length()
		var dp1: float = Vector2(b.x - pool_pos.x, b.z - pool_pos.z).length()
		var hw0: float = 15.5 + (1.0 - smoothstep(10.0, 48.0, dp0)) * 22.0
		var hw1: float = 15.5 + (1.0 - smoothstep(10.0, 48.0, dp1)) * 22.0

		var db0: float = Vector2(a.x - bridge_pos.x, a.z - bridge_pos.z).length()
		var db1: float = Vector2(b.x - bridge_pos.x, b.z - bridge_pos.z).length()
		var rapids0: float = clampf((1.0 - smoothstep(8.0, 40.0, db0)) * 0.92 + (1.0 - smoothstep(6.0, 32.0, dp0)) * 0.75 + 0.18, 0.15, 1.0)
		var rapids1: float = clampf((1.0 - smoothstep(8.0, 40.0, db1)) * 0.92 + (1.0 - smoothstep(6.0, 32.0, dp1)) * 0.75 + 0.18, 0.15, 1.0)
		var spd0: float = lerpf(0.75, 1.95, rapids0)
		var spd1: float = lerpf(0.75, 1.95, rapids1)

		var v0: float = v_accum * 0.045
		var v1: float = (v_accum + seg_len) * 0.045
		v_accum += seg_len

		for k in cross_segs:
			var ua: float = float(k) / float(cross_segs)
			var ub: float = float(k + 1) / float(cross_segs)
			var la: float = lerpf(-1.0, 1.0, ua)
			var lb: float = lerpf(-1.0, 1.0, ub)
			var depth_a: float = clampf(sin(ua * PI) * 0.95, 0.04, 0.96)
			var depth_b: float = clampf(sin(ub * PI) * 0.95, 0.04, 0.96)
			var foam_a0: float = clampf(rapids0 * (0.45 + 0.55 * (1.0 - depth_a)), 0.0, 1.0)
			var foam_b0: float = clampf(rapids0 * (0.45 + 0.55 * (1.0 - depth_b)), 0.0, 1.0)
			var foam_a1: float = clampf(rapids1 * (0.45 + 0.55 * (1.0 - depth_a)), 0.0, 1.0)
			var foam_b1: float = clampf(rapids1 * (0.45 + 0.55 * (1.0 - depth_b)), 0.0, 1.0)

			var p00: Vector3 = a + r0 * (hw0 * la)
			var p10: Vector3 = a + r0 * (hw0 * lb)
			var p01: Vector3 = b + r1 * (hw1 * la)
			var p11: Vector3 = b + r1 * (hw1 * lb)

			var c00 := Color(depth_a, spd0, foam_a0, 1.0)
			var c10 := Color(depth_b, spd0, foam_b0, 1.0)
			var c01 := Color(depth_a, spd1, foam_a1, 1.0)
			var c11 := Color(depth_b, spd1, foam_b1, 1.0)

			_push_water_tri(verts, norms, uvs, cols, p00, p01, p10, Vector2(ua, v0), Vector2(ua, v1), Vector2(ub, v0), c00, c01, c10)
			_push_water_tri(verts, norms, uvs, cols, p10, p01, p11, Vector2(ub, v0), Vector2(ua, v1), Vector2(ub, v1), c10, c01, c11)

	# Add the shallow shimmering crystal tributary creek flowing across the
	# River-Ford shortcut at (-236, 1.28, 34) and tumbling into the main gorge!
	var ford: Dictionary = lm["river_ford"] as Dictionary
	var creek_pts: Array[Vector3] = [
		ford["creek_start"] as Vector3,
		Vector3(-214.0, 1.85, 27.0),
		Vector3(-236.0, 1.32, 34.0),  # Right across the wet-stone River-Ford deck!
		Vector3(-250.0, 0.35, 46.0),
		ford["creek_end"] as Vector3,
	]
	for i in range(creek_pts.size() - 1):
		var a: Vector3 = creek_pts[i]
		var b: Vector3 = creek_pts[i + 1]
		var f: Vector3 = (b - a)
		f.y = 0.0
		f = f.normalized() if f.length_squared() > 0.001 else Vector3.LEFT
		var r: Vector3 = f.cross(Vector3.UP).normalized()
		var hw_c: float = 9.5
		for k in 6:
			var ua: float = float(k) / 6.0
			var ub: float = float(k + 1) / 6.0
			var p00: Vector3 = a + r * lerpf(-hw_c, hw_c, ua)
			var p10: Vector3 = a + r * lerpf(-hw_c, hw_c, ub)
			var p01: Vector3 = b + r * lerpf(-hw_c, hw_c, ua)
			var p11: Vector3 = b + r * lerpf(-hw_c, hw_c, ub)
			var cc := Color(0.18, 1.65, 0.72, 1.0)
			_push_water_tri(verts, norms, uvs, cols, p00, p01, p10, Vector2(ua, float(i) * 0.5), Vector2(ua, float(i + 1) * 0.5), Vector2(ub, float(i) * 0.5), cc, cc, cc)
			_push_water_tri(verts, norms, uvs, cols, p10, p01, p11, Vector2(ub, float(i) * 0.5), Vector2(ua, float(i + 1) * 0.5), Vector2(ub, float(i + 1) * 0.5), cc, cc, cc)

	var river_mesh := ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	river_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	river_mesh.surface_set_material(0, water_mat)
	var river_mi := MeshInstance3D.new()
	river_mi.name = "RedwoodWhitewaterRiver"
	river_mi.mesh = river_mesh
	river_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(river_mi)

	# Mossy granite river boulders breaking the current along rapids & plunge pool
	var boulder_batch := PropBatch.new()
	var moss_b_batch := PropBatch.new()
	for i in range(1, smooth_pts.size() - 2, 3):
		var rp: Vector3 = smooth_pts[i]
		for _b in 2:
			var ang: float = rng.randf() * TAU
			var rad: float = rng.randf_range(3.5, 16.5)
			var bp := Vector3(rp.x + cos(ang) * rad, rp.y - 0.35, rp.z + sin(ang) * rad)
			# Keep River-Ford driving lane clear of large boulders!
			if Vector2(bp.x + 236.0, bp.z - 34.0).length() < 9.5:
				continue
			var sx: float = rng.randf_range(2.2, 5.2)
			var sy: float = rng.randf_range(1.6, 3.4)
			var sz: float = rng.randf_range(2.0, 4.8)
			var yw: float = rng.randf() * TAU
			var xf := Transform3D(Basis(Vector3.UP, yw) * Basis(Vector3.RIGHT, rng.randf_range(-0.18, 0.18)), bp)
			boulder_batch.add_box(xf, Vector3(sx, sy, sz), Color("676d65"))
			moss_b_batch.add_box(Transform3D(Basis(Vector3.UP, yw), bp + Vector3.UP * (sy * 0.48)),
				Vector3(sx * 0.84, sy * 0.22, sz * 0.84), Color("4f7d2e"))
			stats["props"] = int(stats["props"]) + 1
	boulder_batch.flush_to(parent, "RiverGraniteBoulders", false, rock_mat)
	moss_b_batch.flush_to(parent, "RiverBoulderMoss", false, SceneryKit.vertex_material())


# --------------------------------------------------------------------------
# 5. Hero Landmark 2: Towering 42 m Multi-Tiered Cascading Waterfall & Mist
# --------------------------------------------------------------------------


static func _build_waterfall_landmark(parent: Node3D, lm: Dictionary,
		rock_mat: Material, rng: RandomNumberGenerator, stats: Dictionary) -> void:
	var wf: Dictionary = lm["waterfall_cliff"] as Dictionary
	var frame: Dictionary = wf["frame"] as Dictionary
	var road_pos: Vector3 = wf["road_pos"] as Vector3
	var fwd: Vector3 = frame["forward"] as Vector3
	var right: Vector3 = frame["flat_right"] as Vector3
	var hw: float = float(frame["half_width"])
	var yaw: float = atan2(-fwd.x, -fwd.z)

	# 3 overlapping gracefully curved waterfall sheets pouring down the 42 m cliff
	# right beside the glistening wet-stone curve!
	var wf_root := Node3D.new()
	wf_root.name = "RedwoodWaterfall42m"
	parent.add_child(wf_root)

	# Upper sheer main plunge (y = +49 m -> +28 m), mid tiered cascade (y = +30 m -> +15 m),
	# broad lower spray curtain plunging all the way down into the gorge catch-basin beneath
	# the Waterfall Overlook Bridge!
	var sheets: Array[Dictionary] = [
		{"name": "WaterfallUpper", "y_top": road_pos.y + 42.5, "y_bot": road_pos.y + 21.0, "lat_top": hw + 17.5, "lat_bot": hw + 14.2, "width": 22.0, "z_off": -2.0, "speed": 1.48},
		{"name": "WaterfallMid", "y_top": road_pos.y + 23.0, "y_bot": road_pos.y + 8.5, "lat_top": hw + 14.8, "lat_bot": hw + 10.6, "width": 28.0, "z_off": 1.5, "speed": 1.85},
		{"name": "WaterfallLower", "y_top": road_pos.y + 11.5, "y_bot": -1.2, "lat_top": hw + 11.4, "lat_bot": hw + 6.4, "width": 34.0, "z_off": 0.0, "speed": 2.22},
		{"name": "WaterfallSideVeil", "y_top": road_pos.y + 34.0, "y_bot": -1.0, "lat_top": hw + 16.0, "lat_bot": hw + 8.6, "width": 16.0, "z_off": -22.0, "speed": 1.65},
	]

	for sd: Dictionary in sheets:
		var mesh: ArrayMesh = _curved_waterfall_sheet(
			float(sd["y_top"]), float(sd["y_bot"]),
			float(sd["lat_top"]), float(sd["lat_bot"]),
			float(sd["width"]), float(sd["z_off"]),
			road_pos, right, fwd)
		var mi := MeshInstance3D.new()
		mi.name = str(sd["name"])
		mi.mesh = mesh
		mi.material_override = AaaMaterials.waterfall_material(float(sd["speed"]))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wf_root.add_child(mi)
		stats["props"] = int(stats["props"]) + 1

	# Lower spillover cascade rushing cleanly OUT through the open stone arches
	# beneath the Waterfall Overlook Bridge into the Emerald-Turquoise Plunge Pool!
	var pool_pos: Vector3 = (lm["plunge_pool"] as Dictionary)["pos"] as Vector3
	var to_pool: Vector3 = (pool_pos - road_pos)
	to_pool.y = 0.0
	var pool_dir: Vector3 = to_pool.normalized()
	var pool_side: Vector3 = Vector3.UP.cross(pool_dir).normalized()
	var spill_mesh: ArrayMesh = _curved_waterfall_sheet(
		1.85, pool_pos.y - 0.55,
		hw + 1.8, hw + 14.5,
		26.0, 0.0,
		road_pos, pool_dir, pool_side)
	var spill_mi := MeshInstance3D.new()
	spill_mi.name = "WaterfallPlungeSpillover"
	spill_mi.mesh = spill_mesh
	spill_mi.material_override = AaaMaterials.waterfall_material(1.95)
	spill_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wf_root.add_child(spill_mi)

	# Foaming under-bridge gorge spillway water sheet linking the 42 m waterfall
	# base on the RIGHT directly through the stone bridge arches into the Plunge Pool!
	var gorge_verts := PackedVector3Array()
	var gorge_norms := PackedVector3Array()
	var gorge_uvs := PackedVector2Array()
	var gorge_cols := PackedColorArray()
	var ch_u: int = 8
	var ch_v: int = 6
	for iv in ch_v:
		var va: float = float(iv) / float(ch_v)
		var vb: float = float(iv + 1) / float(ch_v)
		var la: float = lerpf(-hw - 16.0, hw + 14.0, va)
		var lb: float = lerpf(-hw - 16.0, hw + 14.0, vb)
		var ya: float = lerpf(pool_pos.y - 0.05, 0.15, va)
		var yb: float = lerpf(pool_pos.y - 0.05, 0.15, vb)
		for iu in ch_u:
			var ua: float = float(iu) / float(ch_u)
			var ub: float = float(iu + 1) / float(ch_u)
			var wa: float = lerpf(-38.0, 38.0, ua)
			var wb: float = lerpf(-38.0, 38.0, ub)
			var p00: Vector3 = Vector3(road_pos.x, ya, road_pos.z) + right * la + fwd * wa
			var p10: Vector3 = Vector3(road_pos.x, ya, road_pos.z) + right * la + fwd * wb
			var p01: Vector3 = Vector3(road_pos.x, yb, road_pos.z) + right * lb + fwd * wa
			var p11: Vector3 = Vector3(road_pos.x, yb, road_pos.z) + right * lb + fwd * wb
			var col_w := Color(0.55, 1.85, 0.88, 1.0)
			_push_water_tri(gorge_verts, gorge_norms, gorge_uvs, gorge_cols,
				p00, p01, p10, Vector2(ua, va * 2.0), Vector2(ua, vb * 2.0), Vector2(ub, va * 2.0), col_w, col_w, col_w)
			_push_water_tri(gorge_verts, gorge_norms, gorge_uvs, gorge_cols,
				p10, p01, p11, Vector2(ub, va * 2.0), Vector2(ua, vb * 2.0), Vector2(ub, vb * 2.0), col_w, col_w, col_w)
	var gorge_mesh := ArrayMesh.new()
	var g_arr: Array = []
	g_arr.resize(Mesh.ARRAY_MAX)
	g_arr[Mesh.ARRAY_VERTEX] = gorge_verts
	g_arr[Mesh.ARRAY_NORMAL] = gorge_norms
	g_arr[Mesh.ARRAY_TEX_UV] = gorge_uvs
	g_arr[Mesh.ARRAY_COLOR] = gorge_cols
	gorge_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, g_arr)
	gorge_mesh.surface_set_material(0, AaaMaterials.water_material(
		Color("c28f3d"), Color("24a8a3"), Color("0d4057"), Color("dce8f2")))
	var gorge_mi := MeshInstance3D.new()
	gorge_mi.name = "WaterfallUnderBridgeSpillway"
	gorge_mi.mesh = gorge_mesh
	gorge_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wf_root.add_child(gorge_mi)

	# Mossy rock ledges splitting the waterfall tiers
	var ledge_batch := PropBatch.new()
	for l_i in 5:
		var ly: float = road_pos.y + lerpf(2.5, 31.0, float(l_i) / 4.0)
		var lat: float = hw + lerpf(9.6, 16.5, float(l_i) / 4.0)
		var lp: Vector3 = road_pos + right * lat + fwd * rng.randf_range(-12.0, 12.0)
		lp.y = ly
		ledge_batch.add_box(Transform3D(Basis(Vector3.UP, yaw + rng.randf_range(-0.2, 0.2)), lp),
			Vector3(rng.randf_range(5.5, 9.5), rng.randf_range(3.2, 5.2), rng.randf_range(8.0, 14.0)),
			Color("515b54"))
	ledge_batch.flush_to(wf_root, "WaterfallLedgeRocks", false, rock_mat)

	# Rising GPU volumetric mist & spray clouds billowing across the wet road & plunge pool
	if DisplayServer.get_name() != "headless":
		_spawn_waterfall_mist(wf_root, road_pos + right * (hw + 4.5) + Vector3.UP * 2.2, 22.0, 88)
		_spawn_waterfall_mist(wf_root, pool_pos + Vector3.UP * 2.5, 24.0, 72)


static func _curved_waterfall_sheet(y_top: float, y_bot: float,
		lat_top: float, lat_bot: float, width: float, along_off: float,
		origin: Vector3, out_dir: Vector3, tangent_dir: Vector3) -> ArrayMesh:
	var seg_u: int = 12
	var seg_v: int = 16
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var stride: int = seg_u + 1
	verts.resize(stride * (seg_v + 1))
	norms.resize(stride * (seg_v + 1))
	uvs.resize(stride * (seg_v + 1))

	for iv in range(seg_v + 1):
		var v: float = float(iv) / float(seg_v)
		# Parabolic gravity arc bulging outward as water falls
		var y: float = lerpf(y_top, y_bot, v)
		var lat: float = lerpf(lat_top, lat_bot, pow(v, 0.72)) - sin(v * PI) * 2.4
		for iu in range(seg_u + 1):
			var u: float = float(iu) / float(seg_u)
			var w_off: float = (u - 0.5) * width
			# Gentle organic horseshoe curve across the cliff face
			var bow: float = cos((u - 0.5) * PI) * 2.1
			var pt: Vector3 = origin + out_dir * (lat - bow) + tangent_dir * (along_off + w_off)
			pt.y = y
			var idx: int = iv * stride + iu
			verts[idx] = pt
			norms[idx] = (-out_dir + Vector3.UP * 0.25).normalized()
			uvs[idx] = Vector2(u, v)

	for iv in seg_v:
		for iu in seg_u:
			var a: int = iv * stride + iu
			var b: int = a + 1
			var c: int = a + stride
			var d: int = c + 1
			indices.append_array([a, c, d, a, d, b])

	var mesh := ArrayMesh.new()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


static func _spawn_waterfall_mist(parent: Node3D, pos: Vector3, spread: float, amount: int) -> void:
	var p := GPUParticles3D.new()
	p.name = "WaterfallMistCloud"
	p.position = pos
	p.amount = amount
	p.lifetime = 3.6
	p.preprocess = 2.0
	p.visibility_aabb = AABB(Vector3(-spread * 1.4, -8.0, -spread * 1.4),
		Vector3(spread * 2.8, 32.0, spread * 2.8))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(spread * 0.65, 2.2, spread * 0.65)
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 48.0
	pm.initial_velocity_min = 2.2
	pm.initial_velocity_max = 5.2
	pm.gravity = Vector3(0.0, 0.35, 0.0)
	pm.scale_min = 3.8
	pm.scale_max = 9.2
	var grad := Gradient.new()
	grad.set_color(0, Color(0.92, 0.97, 0.99, 0.0))
	grad.add_point(0.25, Color(0.94, 0.98, 1.0, 0.24))
	grad.add_point(0.75, Color(0.94, 0.98, 1.0, 0.14))
	grad.set_color(1, Color(0.95, 0.99, 1.0, 0.0))
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	pm.color_ramp = grad_tex
	p.process_material = pm

	var quad := QuadMesh.new()
	quad.size = Vector2(2.8, 2.8)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if ResourceLoader.exists("res://assets/textures/foliage/dust_puff.png"):
		mat.albedo_texture = load("res://assets/textures/foliage/dust_puff.png") as Texture2D
	quad.material = mat
	p.draw_pass_1 = quad
	parent.add_child(p)


# --------------------------------------------------------------------------
# 5b. Arched Stone-and-Timber Waterfall Overlook Bridge (Hero Landmark 2)
# --------------------------------------------------------------------------


static func _build_waterfall_bridge(parent: Node3D, spline: RefCounted,
		lm: Dictionary, stone_mat: Material, timber_mat: Material,
		stats: Dictionary) -> void:
	var wf_d: Dictionary = lm["waterfall_cliff"] as Dictionary
	var total: float = float(lm["total_length"])
	var s_from: float = float(wf_d["from_s"])
	var s_to: float = float(wf_d["to_s"])
	var span_len: float = maxf(s_to - s_from, 40.0)

	var stone_batch := PropBatch.new()
	var timber_batch := PropBatch.new()
	var glow_batch := PropBatch.new()

	var col_stone_dark := Color("5d645d")
	var col_stone_mid := Color("737871")
	var col_stone_light := Color("888b80")
	var col_stone_cap := Color("697360")
	var col_cedar_dark := Color("4c2e19")
	var col_cedar_mid := Color("674023")
	var col_cedar_warm := Color("7c4d2a")
	var col_iron := Color("332a23")

	# A. 7 Arched Cobblestone Masonry Viaduct Pier Bents (6 open archways)
	#    descending cleanly from beneath the banked wet-stone deck down to y = -8.0 m
	#    so the 42 m waterfall spillover visibly rushes right through the arches!
	var bent_count: int = 7
	var bent_s: Array[float] = []
	for b_i in bent_count:
		var t_b: float = float(b_i) / float(bent_count - 1)
		bent_s.append(lerpf(s_from + 4.0, s_to - 4.0, t_b))

	var col_w: float = 2.35
	var col_l: float = 2.95
	var base_floor_y: float = -8.0

	for b_i in bent_count:
		var sb: float = bent_s[b_i]
		var fr: Dictionary = spline.sample(sb)
		var pos: Vector3 = fr["position"] as Vector3
		var fwd: Vector3 = fr["forward"] as Vector3
		var r: Vector3 = fr["right"] as Vector3
		var u: Vector3 = fr["up"] as Vector3
		var hw: float = float(fr["half_width"])
		var yaw: float = atan2(-fwd.x, -fwd.z)

		# Banked masonry bolster cap beam hugging underside strictly below
		# -(DECK_THICKNESS + 0.19) across the full deck width (ZERO poke!)
		var banked_b := Basis(r, u, -fwd)
		var bolster_c: Vector3 = pos - u * (RibbonTrack.DECK_THICKNESS + 0.56)
		stone_batch.add_box(Transform3D(banked_b, bolster_c),
			Vector3((hw + 1.38) * 2.0, 0.72, 2.85), col_stone_mid)
		# Heavy wet-cedar underside girder beam running just beneath the bolster
		timber_batch.add_box(Transform3D(banked_b, pos - u * (RibbonTrack.DECK_THICKNESS + 1.12)),
			Vector3((hw + 1.65) * 2.0, 0.48, 0.78), col_cedar_dark)

		# 3 Vertical Cobblestone Masonry Pier Columns per bent (LEFT, CENTER, RIGHT)
		var lat_cols: Array[float] = [-(hw + 0.45), 0.0, hw + 0.45]
		var col_tops: Array[float] = []
		for lat_c: float in lat_cols:
			# Conservative minimum soffit Y across the column's full (s, lat) footprint
			var top_y: float = INF
			for ds_c: float in [-col_l * 0.54, 0.0, col_l * 0.54]:
				var fc: Dictionary = spline.sample(sb + ds_c)
				var cp: Vector3 = fc["position"] as Vector3
				var cr: Vector3 = fc["right"] as Vector3
				var cu: Vector3 = fc["up"] as Vector3
				for dl_c: float in [-col_w * 0.54, col_w * 0.54]:
					var sp_pt: Vector3 = cp + cr * (lat_c + dl_c) - cu * (RibbonTrack.DECK_THICKNESS + 0.24)
					top_y = minf(top_y, sp_pt.y)
			col_tops.append(top_y)

			var col_xz: Vector3 = pos + r * lat_c
			var shaft_h: float = maxf(top_y - base_floor_y, 2.0)
			var shaft_c := Vector3(col_xz.x, base_floor_y + shaft_h * 0.5, col_xz.z)
			stone_batch.add_box(Transform3D(Basis(Vector3.UP, yaw), shaft_c),
				Vector3(col_w, shaft_h, col_l), col_stone_mid)

			# Stepped wet-granite river cutwater footing anchored deep in gorge floor
			var foot_top: float = minf(top_y - 0.85, -0.35)
			if foot_top > base_floor_y + 1.0:
				var foot_h: float = foot_top - base_floor_y
				var foot_c := Vector3(col_xz.x, base_floor_y + foot_h * 0.5, col_xz.z)
				stone_batch.add_box(Transform3D(Basis(Vector3.UP, yaw), foot_c),
					Vector3(col_w + 0.82, foot_h, col_l + 0.95), col_stone_dark)

			# Carved projecting stone cornice collar right beneath the bolster
			var collar_c := Vector3(col_xz.x, top_y - 0.45, col_xz.z)
			stone_batch.add_box(Transform3D(Basis(Vector3.UP, yaw), collar_c),
				Vector3(col_w + 0.42, 0.44, col_l + 0.44), col_stone_light)
			stats["props"] = int(stats["props"]) + 2

		# Heavy Wet-Cedar Trestle Cross-Bracing & Cantilevered Knee-Braces per bent
		var p_l: Vector3 = pos - r * (hw + 0.45)
		var p_m: Vector3 = pos
		var p_r: Vector3 = pos + r * (hw + 0.45)
		var y_l_hi: float = col_tops[0] - 0.55
		var y_m_hi: float = col_tops[1] - 0.55
		var y_r_hi: float = col_tops[2] - 0.55
		var y_l_lo: float = maxf(y_l_hi - 3.0, -0.5)
		var y_m_lo: float = maxf(y_m_hi - 3.2, -0.5)
		var y_r_lo: float = maxf(y_r_hi - 3.4, -0.5)
		_add_segment_beam(timber_batch, Vector3(p_l.x, y_l_lo, p_l.z), Vector3(p_m.x, y_m_hi, p_m.z), 0.46, col_cedar_mid)
		_add_segment_beam(timber_batch, Vector3(p_l.x, y_l_hi, p_l.z), Vector3(p_m.x, y_m_lo, p_m.z), 0.46, col_cedar_mid)
		_add_segment_beam(timber_batch, Vector3(p_m.x, y_m_lo, p_m.z), Vector3(p_r.x, y_r_hi, p_r.z), 0.46, col_cedar_mid)
		_add_segment_beam(timber_batch, Vector3(p_m.x, y_m_hi, p_m.z), Vector3(p_r.x, y_r_lo, p_r.z), 0.46, col_cedar_mid)

		# Diagonal cedar corbel knee-braces supporting the cantilevered parapet ledges
		for side: float in [-1.0, 1.0]:
			var top_col_y: float = col_tops[0] if side < 0.0 else col_tops[2]
			var out_corbel: Vector3 = pos + r * (side * (hw + 1.62)) - u * (RibbonTrack.DECK_THICKNESS + 0.25)
			var in_pier_p: Vector3 = pos + r * (side * (hw + 0.25))
			in_pier_p.y = top_col_y - 2.35
			_add_segment_beam(timber_batch, in_pier_p, out_corbel, 0.44, col_cedar_dark)

	# B. 6 Graceful Open Cobblestone Spandrel Arches & Voussoir Rings between bents
	#    on BOTH outer viaduct faces (plunge-pool left face & waterfall right face)
	var arch_segs: int = 10
	for b_i in bent_count - 1:
		var s0: float = bent_s[b_i] + col_l * 0.42
		var s1: float = bent_s[b_i + 1] - col_l * 0.42
		var bay_len: float = maxf(s1 - s0, 8.0)
		var seg_l: float = (bay_len / float(arch_segs)) * 1.16

		for side: float in [-1.0, 1.0]:
			var f_mid: Dictionary = spline.sample((s0 + s1) * 0.5)
			var mid_hw: float = float(f_mid["half_width"])
			var mid_soffit: float = ((f_mid["position"] as Vector3) \
				+ (f_mid["right"] as Vector3) * (side * (mid_hw + 0.45)) \
				- (f_mid["up"] as Vector3) * (RibbonTrack.DECK_THICKNESS + 0.24)).y
			var arch_rise: float = clampf((mid_soffit - 0.15) * 0.62, 1.25, 3.65)
			var ring_thick: float = 0.68
			var arch_w: float = 1.65

			for k in arch_segs:
				var tk: float = (float(k) + 0.5) / float(arch_segs)
				var sk: float = lerpf(s0, s1, tk)
				var fk: Dictionary = spline.sample(sk)
				var kp: Vector3 = fk["position"] as Vector3
				var kf: Vector3 = fk["forward"] as Vector3
				var kr: Vector3 = fk["right"] as Vector3
				var ku: Vector3 = fk["up"] as Vector3
				var khw: float = float(fk["half_width"])
				var kyaw: float = atan2(-kf.x, -kf.z)

				# Conservative minimum soffit Y across the arch ring's inner & outer edges
				var lat_a: float = side * (khw + 0.45)
				var sof_out: float = (kp + kr * (lat_a + arch_w * 0.52) - ku * (RibbonTrack.DECK_THICKNESS + 0.22)).y
				var sof_in: float = (kp + kr * (lat_a - arch_w * 0.52) - ku * (RibbonTrack.DECK_THICKNESS + 0.22)).y
				var safe_soffit_y: float = minf(sof_out, sof_in)

				# Parabolic arch curve (0 at piers -> 1 at crown) with exact tangent pitch
				var u_arch: float = 2.0 * tk - 1.0
				var curve: float = 1.0 - u_arch * u_arch
				var dy_ds: float = (-4.0 * u_arch * arch_rise) / bay_len
				var crown_y: float = safe_soffit_y - ring_thick * 0.62 - 0.08
				var ring_y: float = crown_y - arch_rise * (1.0 - curve)
				var pitch: float = atan(dy_ds)
				var pt_xz: Vector3 = kp + kr * lat_a

				var is_key: bool = (k == 4 or k == 5)
				var v_col: Color = col_stone_light if is_key else (col_stone_mid if k % 2 == 0 else col_stone_dark)
				var v_w: float = arch_w + (0.22 if is_key else 0.0)
				var v_h: float = ring_thick + (0.14 if is_key else 0.0)
				var v_xf := Transform3D(Basis(Vector3.UP, kyaw) * Basis(Vector3.RIGHT, pitch),
					Vector3(pt_xz.x, ring_y, pt_xz.z))
				stone_batch.add_box(v_xf, Vector3(v_w, v_h, seg_l), v_col)

				# Masonry spandrel wall sealing cleanly between arch ring top & deck soffit
				var spandrel_bot: float = ring_y + ring_thick * 0.25
				var spandrel_top: float = safe_soffit_y - 0.04
				var spandrel_h: float = spandrel_top - spandrel_bot
				if spandrel_h > 0.14:
					var sp_xf := Transform3D(Basis(Vector3.UP, kyaw),
						Vector3(pt_xz.x, spandrel_bot + spandrel_h * 0.5, pt_xz.z))
					stone_batch.add_box(sp_xf, Vector3(arch_w * 0.88, spandrel_h, seg_l * 0.96), col_stone_mid)
			stats["props"] = int(stats["props"]) + 4

	# C. Continuous Wet-Stone & Cedar Bridge Side Parapets + Brass Bridge Lanterns
	#    spanning total * 0.880..0.946 along BOTH edges (strictly outside hw + 1.25 m!)
	var rail_bays: int = 20
	var rail_step: float = span_len / float(rail_bays)
	var prev_top_l := Vector3.ZERO
	var prev_mid_l := Vector3.ZERO
	var prev_top_r := Vector3.ZERO
	var prev_mid_r := Vector3.ZERO
	var has_rail_prev: bool = false

	for p_i in range(rail_bays + 1):
		var sp: float = lerpf(s_from, s_to, float(p_i) / float(rail_bays))
		var fr: Dictionary = spline.sample(sp)
		var pos: Vector3 = fr["position"] as Vector3
		var fwd: Vector3 = fr["forward"] as Vector3
		var r: Vector3 = fr["right"] as Vector3
		var u: Vector3 = fr["up"] as Vector3
		var hw: float = float(fr["half_width"])
		var b_frame := Basis(r, u, -fwd)

		var cur_top_l := Vector3.ZERO
		var cur_mid_l := Vector3.ZERO
		var cur_top_r := Vector3.ZERO
		var cur_mid_r := Vector3.ZERO

		for side: float in [-1.0, 1.0]:
			var lat_p: float = side * (hw + 1.58)
			var base_p: Vector3 = pos + r * lat_p + u * RibbonTrack.ROAD_SURFACE
			var top_p: Vector3 = base_p + u * 1.48
			var mid_p: Vector3 = base_p + u * 0.96
			if side < 0.0:
				cur_top_l = top_p
				cur_mid_l = mid_p
			else:
				cur_top_r = top_p
				cur_mid_r = mid_p

			# Continuous wet-granite parapet curb wall sealing the outer deck fascia
			if p_i < rail_bays:
				var sp_mid: float = lerpf(s_from, s_to, (float(p_i) + 0.5) / float(rail_bays))
				var fm: Dictionary = spline.sample(sp_mid)
				var fm_pos: Vector3 = fm["position"] as Vector3
				var fm_r: Vector3 = fm["right"] as Vector3
				var fm_u: Vector3 = fm["up"] as Vector3
				var fm_f: Vector3 = fm["forward"] as Vector3
				var fm_hw: float = float(fm["half_width"])
				var curb_b := Basis(fm_r, fm_u, -fm_f)
				var curb_h: float = RibbonTrack.DECK_THICKNESS + RibbonTrack.ROAD_SURFACE + 0.62
				var curb_c: Vector3 = fm_pos + fm_r * (side * (fm_hw + 1.58)) \
					+ fm_u * (RibbonTrack.ROAD_SURFACE + 0.48 - curb_h * 0.5)
				stone_batch.add_box(Transform3D(curb_b, curb_c),
					Vector3(0.58, curb_h, rail_step * 1.08), col_stone_mid)
				# Mossy stone coping cap lip
				stone_batch.add_box(Transform3D(curb_b, fm_pos + fm_r * (side * (fm_hw + 1.58))
					+ fm_u * (RibbonTrack.ROAD_SURFACE + 0.52)),
					Vector3(0.72, 0.16, rail_step * 1.08), col_stone_cap)

			# Stone lantern pylon every ~3 bays (aligned near piers!) vs heavy cedar post
			var is_pylon: bool = (p_i % 3 == 0)
			if is_pylon:
				stone_batch.add_box(Transform3D(b_frame, base_p + u * 0.88),
					Vector3(0.90, 1.98, 0.90), col_stone_light)
				stone_batch.add_box(Transform3D(b_frame, base_p + u * 1.92),
					Vector3(1.10, 0.22, 1.10), col_stone_cap)
				# Warm glowing brass bridge lantern atop each stone pier pylon!
				timber_batch.add_box(Transform3D(b_frame, base_p + u * 2.12),
					Vector3(0.46, 0.18, 0.46), col_iron)
				glow_batch.add_cylinder(Transform3D(b_frame, base_p + u * 2.46),
					0.28, 0.52, 8, Color("ffcf52"))
				timber_batch.add_cone(Transform3D(b_frame, base_p + u * 2.86),
					0.42, 0.34, 6, col_iron)
			else:
				timber_batch.add_box(Transform3D(b_frame, base_p + u * 0.96),
					Vector3(0.30, 1.38, 0.30), col_cedar_mid)
				timber_batch.add_box(Transform3D(b_frame, base_p + u * 1.66),
					Vector3(0.38, 0.12, 0.38), col_cedar_dark)

			# Twin wet-cedar bridge rails + rustic diagonal truss cross-brace
			if has_rail_prev:
				var prev_t: Vector3 = prev_top_l if side < 0.0 else prev_top_r
				var prev_m: Vector3 = prev_mid_l if side < 0.0 else prev_mid_r
				_add_segment_beam(timber_batch, prev_t, top_p, 0.20, col_cedar_warm)
				_add_segment_beam(timber_batch, prev_m, mid_p, 0.16, col_cedar_mid)
				var prev_lo: Vector3 = prev_m - u * 0.44
				var cur_lo: Vector3 = mid_p - u * 0.44
				_add_segment_beam(timber_batch, prev_lo, top_p, 0.11, col_cedar_dark)
				_add_segment_beam(timber_batch, prev_t, cur_lo, 0.11, col_cedar_dark)
				stats["guardrails"] = int(stats["guardrails"]) + 1

		prev_top_l = cur_top_l
		prev_mid_l = cur_mid_l
		prev_top_r = cur_top_r
		prev_mid_r = cur_mid_r
		has_rail_prev = true

	# D. Twin Monumental Stone-and-Timber Waterfall Bridge Entry & Exit Portal Arches
	#    at s = total * 0.884 and s = total * 0.942:
	#      * Stone-and-cedar portal pillars strictly outside hw + 2.8 m (inner face >= hw + 2.95 m!)
	#      * Overhead timber truss bridge beams >= 8.8 m clear above highest road point!
	var portal_ss: Array[float] = [total * 0.884, total * 0.942]
	for sp_p: float in portal_ss:
		var fr: Dictionary = spline.sample(sp_p)
		var pos: Vector3 = fr["position"] as Vector3
		var fwd: Vector3 = fr["forward"] as Vector3
		var r: Vector3 = fr["right"] as Vector3
		var u: Vector3 = fr["up"] as Vector3
		var hw: float = float(fr["half_width"])
		var yaw: float = atan2(-fwd.x, -fwd.z)

		# Highest road surface elevation across the banked cross-section
		var road_y_l: float = (pos - r * hw + u * RibbonTrack.ROAD_SURFACE).y
		var road_y_r: float = (pos + r * hw + u * RibbonTrack.ROAD_SURFACE).y
		var max_road_y: float = maxf(road_y_l, road_y_r)
		var beam_bot_y: float = max_road_y + 8.85 # Strictly >= 8.2 m clearance!
		var p_xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(pos.x, 0.0, pos.z))

		var px: float = hw + 4.15 # Width 2.4 m -> inner face at hw + 2.95 m (> hw + 2.8 m!)
		for side: float in [-1.0, 1.0]:
			var sx: float = side * px
			# Deep grounded stone portal tower plinth (down to y = -8.0 m!)
			var plinth_top: float = max_road_y + 3.1
			var plinth_h: float = plinth_top - base_floor_y
			stone_batch.add_box(p_xf * Transform3D(Basis.IDENTITY, Vector3(sx, base_floor_y + plinth_h * 0.5, 0.0)),
				Vector3(2.4, plinth_h, 2.8), col_stone_mid)
			stone_batch.add_box(p_xf * Transform3D(Basis.IDENTITY, Vector3(sx, plinth_top + 0.22, 0.0)),
				Vector3(2.75, 0.44, 3.15), col_stone_cap)

			# Heavy chamfered wet-cedar portal timber column rising to truss peak
			var col_top: float = beam_bot_y + 2.85
			var col_h: float = col_top - plinth_top
			timber_batch.add_box(p_xf * Transform3D(Basis.IDENTITY, Vector3(sx, plinth_top + col_h * 0.5, 0.0)),
				Vector3(1.25, col_h, 1.35), col_cedar_mid)
			# Twin vertical stone-ribbed flanking timber pilaster collars
			timber_batch.add_box(p_xf * Transform3D(Basis.IDENTITY, Vector3(sx, beam_bot_y + 0.45, 0.0)),
				Vector3(1.55, 0.55, 1.65), col_cedar_dark)

			# Diagonal corner timber knee-brace strictly outside hw + 1.85 m & >= 6.8 m above road!
			var kb_bot: Vector3 = p_xf * Vector3(side * (px - 0.55), beam_bot_y - 2.0, 0.0)
			var kb_top: Vector3 = p_xf * Vector3(side * (px - 2.25), beam_bot_y + 0.15, 0.0)
			_add_segment_beam(timber_batch, kb_bot, kb_top, 0.48, col_cedar_dark)

			# Warm glowing brass portal finial lantern atop each tower
			timber_batch.add_box(p_xf * Transform3D(Basis.IDENTITY, Vector3(sx, col_top + 0.22, 0.0)),
				Vector3(0.85, 0.35, 0.85), col_iron)
			glow_batch.add_cylinder(p_xf * Transform3D(Basis.IDENTITY, Vector3(sx, col_top + 0.82, 0.0)),
				0.42, 0.84, 8, Color("ffd45e"))
			timber_batch.add_cone(p_xf * Transform3D(Basis.IDENTITY, Vector3(sx, col_top + 1.48, 0.0)),
				0.62, 0.52, 6, col_iron)

			# Hanging warm brass portal archway lantern tucked just outside driving corridor
			var hang_x: float = side * (hw + 2.05)
			timber_batch.add_box(p_xf * Transform3D(Basis.IDENTITY, Vector3(hang_x, beam_bot_y - 0.32, 0.0)),
				Vector3(0.10, 0.65, 0.10), col_iron)
			glow_batch.add_cylinder(p_xf * Transform3D(Basis.IDENTITY, Vector3(hang_x, beam_bot_y - 0.90, 0.0)),
				0.32, 0.58, 8, Color("ffc842"))
			timber_batch.add_cone(p_xf * Transform3D(Basis.IDENTITY, Vector3(hang_x, beam_bot_y - 0.52, 0.0)),
				0.44, 0.28, 6, col_iron)

		# Heavy Overhead Timber Truss Portal Arch spanning cleanly across the road
		var span_w: float = px * 2.0 + 2.6
		# Lower chord main tie-beam (bottom at beam_bot_y >= max_road_y + 8.85 m!)
		timber_batch.add_box(p_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, beam_bot_y + 0.55, 0.0)),
			Vector3(span_w, 1.10, 1.25), col_cedar_mid)
		# Upper chord crest beam & king-post truss diagonals
		timber_batch.add_box(p_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, beam_bot_y + 2.45, 0.0)),
			Vector3(span_w * 0.72, 0.85, 1.05), col_cedar_dark)
		for k_x: float in [-px * 0.55, 0.0, px * 0.55]:
			timber_batch.add_box(p_xf * Transform3D(Basis.IDENTITY, Vector3(k_x, beam_bot_y + 1.55, 0.0)),
				Vector3(0.55, 1.95, 0.78), col_cedar_warm)
		for side: float in [-1.0, 1.0]:
			_add_segment_beam(timber_batch,
				p_xf * Vector3(side * (px * 0.92), beam_bot_y + 0.85, 0.0),
				p_xf * Vector3(side * (px * 0.52), beam_bot_y + 2.45, 0.0), 0.42, col_cedar_warm)
			_add_segment_beam(timber_batch,
				p_xf * Vector3(side * (px * 0.52), beam_bot_y + 0.85, 0.0),
				p_xf * Vector3(0.0, beam_bot_y + 2.45, 0.0), 0.42, col_cedar_warm)
			# Pitched weathered dark-cedar shingle portal canopy roof
			timber_batch.add_box(p_xf * Transform3D(Basis(Vector3.RIGHT, side * 0.38),
				Vector3(0.0, beam_bot_y + 3.28, side * 1.15)),
				Vector3(span_w * 0.80, 0.34, 2.75), col_cedar_dark)
		stats["props"] = int(stats["props"]) + 18

	stone_batch.flush_to(parent, "WaterfallBridgeMasonry", true, stone_mat)
	timber_batch.flush_to(parent, "WaterfallBridgeTimber", true, timber_mat)
	var glow_mat := StandardMaterial3D.new()
	glow_mat.vertex_color_use_as_albedo = true
	glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.emission_enabled = true
	glow_mat.emission = Color("ffc94d")
	glow_mat.emission_energy_multiplier = 2.6
	glow_batch.flush_to(parent, "WaterfallBridgeLanterns", false, glow_mat)


# --------------------------------------------------------------------------
# 6. Hero Landmark 1: Broken Stone-and-Timber Gorge Bridge (16 m chasm)
# --------------------------------------------------------------------------


static func _build_broken_bridge_landmark(parent: Node3D, spline: RefCounted,
		lm: Dictionary, stone_mat: Material, timber_mat: Material,
		rng: RandomNumberGenerator, stats: Dictionary) -> void:
	var bb: Dictionary = lm["broken_bridge"] as Dictionary
	var take_fr: Dictionary = bb["takeoff_frame"] as Dictionary
	var land_fr: Dictionary = bb["landing_frame"] as Dictionary
	var take_pos: Vector3 = take_fr["position"] as Vector3
	var land_pos: Vector3 = land_fr["position"] as Vector3
	var fwd: Vector3 = (take_fr["forward"] as Vector3)
	fwd.y = 0.0
	fwd = fwd.normalized()
	var hw: float = float(take_fr["half_width"])
	var yaw: float = atan2(-fwd.x, -fwd.z)

	var stone_batch := PropBatch.new()
	var timber_batch := PropBatch.new()
	var glow_batch := PropBatch.new()

	var ends: Array[Dictionary] = [
		{"pos": take_pos, "is_takeoff": true, "dir_sign": -1.0},
		{"pos": land_pos, "is_takeoff": false, "dir_sign": 1.0},
	]
	for end_d: Dictionary in ends:
		var ep: Vector3 = end_d["pos"] as Vector3
		var is_takeoff: bool = bool(end_d["is_takeoff"])
		var dir_sign: float = float(end_d["dir_sign"]) # -Z in local frame is forward along jump!
		var xf := Transform3D(Basis(Vector3.UP, yaw), ep + Vector3.UP * RibbonTrack.ROAD_SURFACE)

		# Massive cobblestone masonry pier wall anchored deep into riverbank (down to y = -8 m)
		var pier_h: float = ep.y + 8.5
		stone_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, -pier_h * 0.5 - 0.35, -dir_sign * 2.2)),
			Vector3(hw * 2.28, pier_h, 4.6), Color("868378"))
		# Flanking cobblestone masonry abutment towers outside barrier clearance!
		for side: float in [-1.0, 1.0]:
			var px: float = side * (hw + 2.45)
			stone_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(px, -pier_h * 0.5 + 1.4, -dir_sign * 1.4)),
				Vector3(3.4, pier_h + 3.2, 4.4), Color("7d7b72"))
			stone_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(px, 3.1, -dir_sign * 1.4)),
				Vector3(3.8, 0.55, 4.8), Color("646e55"))
			# Heavy diagonal cedar under-braces jutting out from the stone pier!
			var strut_xf := xf * Transform3D(Basis(Vector3.RIGHT, dir_sign * 0.62),
				Vector3(side * (hw * 0.62), -3.2, dir_sign * 2.2))
			timber_batch.add_box(strut_xf, Vector3(0.95, 7.6, 0.95), Color("5e3b21"))
			# Warm hazard trail lantern atop each stone abutment tower
			timber_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(px, 4.2, -dir_sign * 1.4)),
				Vector3(0.42, 1.8, 0.42), Color("4f311b"))
			glow_batch.add_cylinder(xf * Transform3D(Basis.IDENTITY, Vector3(px, 5.25, -dir_sign * 1.4)),
				0.42, 0.78, 8, Color("ffbe3d") if is_takeoff else Color("ffe082"))
			stats["props"] = int(stats["props"]) + 4

		# 9 Splintered broken wooden bridge planks jutting jaggedly over the 16 m chasm!
		for b_i in 9:
			var bx: float = lerpf(-hw * 0.88, hw * 0.88, float(b_i) / 8.0)
			var jut: float = rng.randf_range(1.6, 3.4)
			var droop: float = rng.randf_range(-0.22, -0.05) * dir_sign
			var y_j: float = rng.randf_range(-0.08, 0.08)
			var plank_xf := xf * Transform3D(
				Basis(Vector3.UP, y_j) * Basis(Vector3.RIGHT, droop),
				Vector3(bx, -0.18, dir_sign * (jut * 0.48)))
			timber_batch.add_box(plank_xf, Vector3(0.76, 0.28, jut + 0.8),
				Color("734a2c") if b_i % 2 == 0 else Color("5c3a21"))
			stats["props"] = int(stats["props"]) + 1

	# Approach Golden Speed-Boost Chevron Strip 28 m before the Broken Bridge takeoff,
	# sampled directly from the spline so it sits 100% flush on the sloped timber deck!
	var pad_fr: Dictionary = spline.sample(float(bb["from_s"]) - 28.0)
	var pad_r: Vector3 = pad_fr["right"] as Vector3
	var pad_u: Vector3 = pad_fr["up"] as Vector3
	var pad_f: Vector3 = pad_fr["forward"] as Vector3
	var pad_pos: Vector3 = (pad_fr["position"] as Vector3) + pad_u * (RibbonTrack.ROAD_SURFACE + 0.05)
	var pad_xf := Transform3D(Basis(pad_r, pad_u, -pad_f), pad_pos)
	timber_batch.add_box(pad_xf, Vector3(7.6, 0.06, 9.2), Color("472d19"))
	for ch_i in 4:
		var cz: float = -3.2 + float(ch_i) * 2.1
		for side: float in [-1.0, 1.0]:
			var wing := pad_xf * Transform3D(Basis(Vector3.UP, -side * 0.55), Vector3(side * 1.5, 0.04, cz))
			glow_batch.add_box(wing, Vector3(3.2, 0.05, 0.58), Color("ffbe33"))

	stone_batch.flush_to(parent, "BrokenBridgeStonePiers", true, stone_mat)
	timber_batch.flush_to(parent, "BrokenBridgeSplinteredTimber", true, timber_mat)
	var glow_mat := StandardMaterial3D.new()
	glow_mat.vertex_color_use_as_albedo = true
	glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.emission_enabled = true
	glow_mat.emission = Color("ffc84a")
	glow_mat.emission_energy_multiplier = 2.4
	glow_batch.flush_to(parent, "BrokenBridgeHazardGlow", false, glow_mat)


# --------------------------------------------------------------------------
# 7. Monumental Drive-Through Hollowed Ancient Redwood Arch
# --------------------------------------------------------------------------


static func _build_hollow_redwood_arch(parent: Node3D, lm: Dictionary,
		bark_mat: Material, rng: RandomNumberGenerator, stats: Dictionary) -> void:
	var hr: Dictionary = lm["hollow_redwood"] as Dictionary
	var fr: Dictionary = hr["frame"] as Dictionary
	var pos: Vector3 = fr["position"] as Vector3
	var fwd: Vector3 = fr["forward"] as Vector3
	var hw: float = float(fr["half_width"])
	var yaw: float = atan2(-fwd.x, -fwd.z)

	var arch_batch := PropBatch.new()
	var moss_batch := PropBatch.new()
	var xf := Transform3D(Basis(Vector3.UP, yaw), pos)

	# Massive cathedral redwood trunk tunnel arching over the road:
	# Buttresses strictly outside hw + 3.6 m; overhead arch clearance >= 7.6 m!
	var tunnel_len: float = 20.0
	var span_half: float = hw + 4.4
	var arch_segs: int = 12
	for s_i in arch_segs:
		var a0: float = lerpf(-0.12, PI + 0.12, float(s_i) / float(arch_segs))
		var a1: float = lerpf(-0.12, PI + 0.12, float(s_i + 1) / float(arch_segs))
		var am: float = (a0 + a1) * 0.5
		var rx: float = cos(am) * span_half
		var ry: float = sin(am) * 11.2 + 1.2
		var seg_xf := xf * Transform3D(Basis(Vector3.FORWARD, am - PI * 0.5), Vector3(rx, ry, 0.0))
		arch_batch.add_box(seg_xf, Vector3(4.2, 4.6, tunnel_len), Color("7d4425"))
		if ry > 8.5:
			moss_batch.add_box(xf * Transform3D(Basis(Vector3.FORWARD, am - PI * 0.5), Vector3(rx, ry + 2.35, 0.0)),
				Vector3(4.4, 0.85, tunnel_len * 0.94), Color("4f7d2c"))

	# Massive flared root buttresses grounded deep into the summit ridge & valley slope on both sides
	for side: float in [-1.0, 1.0]:
		var bx: float = side * (hw + 5.8)
		arch_batch.add_cylinder(xf * Transform3D(Basis.IDENTITY, Vector3(bx, -9.5, -5.0)), 4.6, 30.0, 8, Color("723d21"))
		arch_batch.add_cylinder(xf * Transform3D(Basis.IDENTITY, Vector3(bx, -9.5, 5.0)), 4.6, 30.0, 8, Color("723d21"))
		# Towering redwood trunk rising 44 m up from the right side of the fallen arch!
		if side > 0.0:
			arch_batch.add_cylinder(xf * Transform3D(Basis.IDENTITY, Vector3(bx + 4.8, 22.0, 0.0)), 4.0, 48.0, 10, Color("844726"))

	# Lush cohesive autumn foliage clusters atop the arch roof (high above road!)
	var arch_leaf_xfs: Array = []
	var arch_leaf_cols: Array = []
	var arch_core_cols: Array = []
	var arch_palette: Array[Color] = [
		Color("d94518"), Color("f08c20"), Color("f7c438"), Color("b82c16"),
	]
	for b_i in 7:
		var bx: float = lerpf(-9.0, 9.0, float(b_i) / 6.0)
		var bz: float = rng.randf_range(-5.5, 5.5)
		var sc: float = rng.randf_range(3.8, 5.6)
		var ac: Color = arch_palette[b_i % arch_palette.size()]
		arch_leaf_xfs.append(xf * Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * 0.72, sc)), Vector3(bx, 13.6, bz)))
		arch_leaf_cols.append(ac)
		arch_core_cols.append(ac.darkened(0.06))
	var arch_core_mat: StandardMaterial3D = SceneryKit.instance_material(0.88)
	var arch_leaf_mat: ShaderMaterial = AaaMaterials.canopy_leaf_material("leaf_broad.png", 0.16, 0.28, 0.62, 0.38)
	parent.add_child(SceneryKit.multimesh(_maple_inner_core_mesh(), arch_core_mat, arch_leaf_xfs, "HollowedArchAutumnCore", false, arch_core_cols))
	parent.add_child(SceneryKit.multimesh(_broadleaf_maple_leaf_mesh(), arch_leaf_mat, arch_leaf_xfs, "HollowedArchAutumnLeaves", false, arch_leaf_cols))

	# Organized conical redwood crown high atop the 48 m living trunk on the arch's right flank!
	var arch_rw_xfs: Array = [
		xf * Transform3D(Basis(Vector3.UP, 0.5).scaled(Vector3(11.8, 22.0, 11.8)), Vector3(hw + 10.6, 26.5, 0.0)),
	]
	var arch_rw_cols: Array = [Color("2d5e32")]
	var arch_rw_core_cols: Array = [Color("2d5e32").darkened(0.16)]
	var arch_frond_mat: ShaderMaterial = AaaMaterials.canopy_leaf_material("leaf_frond.png", 0.14, 0.24, 0.54, 0.36)
	parent.add_child(SceneryKit.multimesh(_redwood_inner_core_mesh(), arch_core_mat, arch_rw_xfs, "HollowedArchRedwoodCore", false, arch_rw_core_cols))
	parent.add_child(SceneryKit.multimesh(_tiered_redwood_frond_mesh(), arch_frond_mat, arch_rw_xfs, "HollowedArchRedwoodCrown", false, arch_rw_cols))

	arch_batch.flush_to(parent, "HollowedRedwoodArch", true, bark_mat)
	moss_batch.flush_to(parent, "HollowedRedwoodMossAndCrown", false, SceneryKit.vertex_material())
	stats["props"] = int(stats["props"]) + 16


# --------------------------------------------------------------------------
# 8. Logging Camp Start/Finish Cedar Arch & Rustic Timber Lodge
# --------------------------------------------------------------------------


static func _build_start_arch_and_camp(parent: Node3D, spline: RefCounted,
		lm: Dictionary, river_pts: Array[Vector3], timber_mat: Material,
		stone_mat: Material, rng: RandomNumberGenerator, stats: Dictionary) -> void:
	var sa: Dictionary = lm["start_arch"] as Dictionary
	var fr: Dictionary = sa["frame"] as Dictionary
	var pos: Vector3 = fr["position"] as Vector3
	var fwd: Vector3 = fr["forward"] as Vector3
	var hw: float = float(fr["half_width"])
	var yaw: float = atan2(-fwd.x, -fwd.z)
	var xf := Transform3D(Basis(Vector3.UP, yaw), pos)

	var wood_batch := PropBatch.new()
	var stone_batch := PropBatch.new()
	var glow_batch := PropBatch.new()

	# Massive twin carved cedar gantry towers strictly outside hw + 3.6 m
	var post_x: float = hw + 3.8
	for side: float in [-1.0, 1.0]:
		stone_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(side * post_x, -0.5, 0.0)),
			Vector3(3.2, 6.0, 3.2), Color("7d7a70"))
		wood_batch.add_cylinder(xf * Transform3D(Basis.IDENTITY, Vector3(side * post_x, 5.8, 0.0)),
			1.05, 11.2, 10, Color("7c4928"))
		# Diagonal cedar bracing brackets up to the crossbeam
		wood_batch.add_box(xf * Transform3D(Basis(Vector3.FORWARD, side * 0.65), Vector3(side * (post_x - 2.2), 6.2, 0.0)),
			Vector3(0.65, 4.4, 0.65), Color("643a1f"))
		# Hanging warm camp lantern on each tower
		glow_batch.add_cylinder(xf * Transform3D(Basis.IDENTITY, Vector3(side * (post_x - 1.5), 6.1, 0.0)),
			0.38, 0.72, 8, Color("ffcf58"))

	# Carved overhead timber crossbeam & shingled gable crest (lowest_y >= 7.2 m!)
	var beam_span: float = post_x * 2.0 + 3.8
	wood_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 8.2, 0.0)),
		Vector3(beam_span, 1.55, 1.45), Color("6e4123"))
	wood_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 9.5, 0.0)),
		Vector3(beam_span * 0.68, 1.65, 1.25), Color("53311a"))
	# Cedar shingle peaked cap
	for side: float in [-1.0, 1.0]:
		wood_batch.add_box(xf * Transform3D(Basis(Vector3.RIGHT, side * 0.36), Vector3(0.0, 10.6, side * 1.15)),
			Vector3(beam_span * 0.74, 0.35, 2.8), Color("4a2c18"))

	# Bold 3D carved sign text on both front and back of the cedar Start Arch!
	for dir_s: float in [-1.0, 1.0]:
		var lbl := Label3D.new()
		lbl.name = "RedwoodStartLabel_%s" % ("F" if dir_s > 0.0 else "B")
		lbl.text = "REDWOOD VALLEY"
		lbl.font_size = 152
		lbl.pixel_size = 0.011
		lbl.modulate = Color("fff0c2")
		lbl.outline_modulate = Color("3b1e0c")
		lbl.outline_size = 18
		lbl.transform = xf * Transform3D(Basis(Vector3.UP, 0.0 if dir_s > 0.0 else PI),
			Vector3(0.0, 8.35, dir_s * 0.82))
		parent.add_child(lbl)

	# Rustic Timber Logging Lodge & stacked cedar log piles grounded flush on sculpted terrain
	var lodge_fr: Dictionary = spline.sample(115.0)
	var lodge_p: Vector3 = (lodge_fr["position"] as Vector3) + (lodge_fr["flat_right"] as Vector3) * 26.0
	lodge_p.y = sculpted_terrain_height_at(lodge_p.x, lodge_p.z, spline, river_pts) + 0.15
	var lodge_xf := Transform3D(Basis(Vector3.UP, yaw + PI), lodge_p)
	_add_rustic_cabin(wood_batch, stone_batch, glow_batch, lodge_xf, Vector3(18.0, 6.8, 11.5))

	# Second smaller ranger cabin & stacked cedar timber logs on the left margin
	var camp_fr: Dictionary = spline.sample(180.0)
	var camp_p: Vector3 = (camp_fr["position"] as Vector3) - (camp_fr["flat_right"] as Vector3) * 24.5
	camp_p.y = sculpted_terrain_height_at(camp_p.x, camp_p.z, spline, river_pts) + 0.15
	_add_rustic_cabin(wood_batch, stone_batch, glow_batch, Transform3D(Basis(Vector3.UP, yaw + 0.15), camp_p), Vector3(12.0, 5.2, 8.5))

	for stack_i in 4:
		var st_fr: Dictionary = spline.sample(48.0 + float(stack_i) * 58.0)
		var side_s: float = -1.0 if stack_i % 2 == 0 else 1.0
		var sp: Vector3 = (st_fr["position"] as Vector3) + (st_fr["flat_right"] as Vector3) * (side_s * 19.5)
		sp.y = sculpted_terrain_height_at(sp.x, sp.z, spline, river_pts) - 0.12
		var st_xf := Transform3D(Basis(Vector3.UP, yaw + rng.randf_range(-0.25, 0.25)), sp)
		for row in 3:
			var count_r: int = 4 - row
			for c_i in count_r:
				var lx: float = (float(c_i) - float(count_r - 1) * 0.5) * 0.92
				var ly: float = 0.45 + float(row) * 0.80
				wood_batch.add_cylinder(st_xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(lx, ly, 0.0)),
					0.44, 6.2, 8, Color("7d4928"))
		stats["props"] = int(stats["props"]) + 10

	wood_batch.flush_to(parent, "LoggingCampTimber", true, timber_mat)
	stone_batch.flush_to(parent, "LoggingCampStone", true, stone_mat)
	var glow_mat := StandardMaterial3D.new()
	glow_mat.vertex_color_use_as_albedo = true
	glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.emission_enabled = true
	glow_mat.emission = Color("ffcf5c")
	glow_mat.emission_energy_multiplier = 2.0
	glow_batch.flush_to(parent, "LoggingCampLanterns", false, glow_mat)


static func _add_rustic_cabin(wood: PropBatch, stone: PropBatch, glow: PropBatch,
		xf: Transform3D, sz: Vector3) -> void:
	# Deep grounded cobblestone foundation plinth absorbing gentle terrain slopes
	stone.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, -2.2, 0.0)),
		Vector3(sz.x * 1.08, 5.6, sz.z * 1.08), Color("858278"))
	# Main warm honey-cedar log cabin walls
	wood.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, sz.y * 0.5, 0.0)),
		sz, Color("8f5833"))

	# Heavy interlocking dark-cedar corner log posts at all 4 corners
	var hx: float = sz.x * 0.5
	var hz: float = sz.z * 0.5
	for sx: float in [-1.0, 1.0]:
		for sz_s: float in [-1.0, 1.0]:
			wood.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(sx * (hx + 0.10), sz.y * 0.52, sz_s * (hz + 0.10))),
				Vector3(0.62, sz.y + 0.35, 0.62), Color("5c351d"))

	# Sealed triangular gable end walls under BOTH ends of the pitched roof
	# (eliminates open holes under the roof ridge from every angle!)
	var roof_pitch: float = 0.52
	var ridge_y: float = sz.y + tan(roof_pitch) * hz + 0.15
	for end_x: float in [-hx, hx]:
		var a: Vector3 = xf * Vector3(end_x, sz.y - 0.05, -hz)
		var b: Vector3 = xf * Vector3(end_x, sz.y - 0.05, hz)
		var c: Vector3 = xf * Vector3(end_x, ridge_y, 0.0)
		wood.add_triangle(a, b, c, Color("7e4c2b"))
		# Slight inset double-thickness fascia trim under gable eaves
		wood.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(end_x, sz.y + 0.08, 0.0)),
			Vector3(0.32, 0.42, sz.z * 1.04), Color("54311a"))

	# Stone chimney rising cleanly past the roofline with stone cap
	stone.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(hx + 0.45, ridge_y * 0.62, -hz * 0.22)),
		Vector3(2.2, ridge_y * 1.38, 2.4), Color("7b786e"))
	stone.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(hx + 0.45, ridge_y * 1.32, -hz * 0.22)),
		Vector3(2.65, 0.48, 2.85), Color("67655c"))

	# Pitched dark-cedar shingle roof halves with deep eaves + solid ridge beam
	var slope_len: float = (hz + 1.15) / cos(roof_pitch)
	var mid_y: float = sz.y + tan(roof_pitch) * (hz * 0.5) + 0.18
	for side: float in [-1.0, 1.0]:
		wood.add_box(xf * Transform3D(Basis(Vector3.RIGHT, side * roof_pitch),
			Vector3(0.0, mid_y, side * (hz * 0.52))),
			Vector3(sz.x + 1.9, 0.50, slope_len), Color("4a2c19"))
	wood.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, ridge_y + 0.22, 0.0)),
		Vector3(sz.x + 2.1, 0.58, 0.62), Color("3c2314"))

	# Covered front timber porch deck with grounded stone porch plinth, overhang roof & posts (+Z side)
	var porch_z: float = hz + 1.45
	stone.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, -1.35, porch_z)),
		Vector3(sz.x * 0.80, 2.8, 2.6), Color("79766d"))
	wood.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.28, porch_z)),
		Vector3(sz.x * 0.82, 0.52, 2.8), Color("6b4225"))
	wood.add_box(xf * Transform3D(Basis(Vector3.RIGHT, 0.24), Vector3(0.0, sz.y * 0.66, porch_z + 0.15)),
		Vector3(sz.x * 0.86, 0.32, 3.1), Color("4a2c19"))
	for p_i in 4:
		var px: float = lerpf(-sz.x * 0.36, sz.x * 0.36, float(p_i) / 3.0)
		wood.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(px, sz.y * 0.33, hz + 2.55)),
			Vector3(0.34, sz.y * 0.62, 0.34), Color("59341c"))

	# Recessed timber front door with dark frame
	wood.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.55, hz + 0.08)),
		Vector3(1.85, 2.95, 0.24), Color("462916"))
	wood.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.55, hz + 0.16)),
		Vector3(1.45, 2.65, 0.18), Color("623a1f"))

	# Warm glowing framed cabin windows on FRONT, BACK, and BOTH GABLE SIDES!
	for face_z: float in [-1.0, 1.0]:
		for w_i in 2:
			var wx: float = (-1.0 if w_i == 0 else 1.0) * (sz.x * 0.30)
			wood.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(wx, sz.y * 0.54, face_z * (hz + 0.08))),
				Vector3(2.05, 1.80, 0.20), Color("4c2e19"))
			glow.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(wx, sz.y * 0.54, face_z * (hz + 0.16))),
				Vector3(1.62, 1.38, 0.14), Color("ffd46e"))
	for face_x: float in [-1.0, 1.0]:
		wood.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(face_x * (hx + 0.08), sz.y * 0.54, hz * 0.18)),
			Vector3(0.20, 1.75, 2.0), Color("4c2e19"))
		glow.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(face_x * (hx + 0.16), sz.y * 0.54, hz * 0.18)),
			Vector3(0.14, 1.32, 1.58), Color("ffd46e"))


# --------------------------------------------------------------------------
# 9. Rustic Wooden Sawmill Lodge, Elevated Flume & Timber Suspension Bridge
# --------------------------------------------------------------------------


static func _build_sawmill_and_suspension_bridge(parent: Node3D, spline: RefCounted,
		lm: Dictionary, timber_mat: Material, stone_mat: Material,
		stats: Dictionary) -> void:
	var wood_batch := PropBatch.new()
	var stone_batch := PropBatch.new()
	var glow_batch := PropBatch.new()

	# A. Rustic Wooden Sawmill Cabin & Elevated Timber Water Flume on riverbank
	var sm: Dictionary = lm["sawmill"] as Dictionary
	var sm_pos: Vector3 = sm["pos"] as Vector3
	var sm_yaw: float = float(sm["yaw"])
	var sm_xf := Transform3D(Basis(Vector3.UP, sm_yaw), sm_pos)
	_add_rustic_cabin(wood_batch, stone_batch, glow_batch, sm_xf, Vector3(13.5, 6.2, 9.2))

	# Elevated timber water flume trough feeding the spinning waterwheel!
	var flume_start: Vector3 = sm_pos + Vector3(-16.0, 3.8, -16.0)
	var flume_end: Vector3 = (sm["wheel_pos"] as Vector3) + Vector3(0.0, 3.4, 0.0)
	var flume_dir: Vector3 = (flume_end - flume_start)
	var flume_len: float = flume_dir.length()
	var flume_yaw: float = atan2(-flume_dir.x, -flume_dir.z)
	var flume_mid: Vector3 = (flume_start + flume_end) * 0.5
	var f_xf := Transform3D(Basis(Vector3.UP, flume_yaw), flume_mid)
	wood_batch.add_box(f_xf, Vector3(1.65, 0.95, flume_len), Color("6b4225"))
	for p_i in 4:
		var t: float = float(p_i) / 3.0
		var pp: Vector3 = flume_start.lerp(flume_end, t)
		wood_batch.add_box(Transform3D(Basis(Vector3.UP, flume_yaw), Vector3(pp.x, pp.y * 0.5 - 1.5, pp.z)),
			Vector3(0.45, pp.y + 3.5, 0.45), Color("53321b"))
	stats["props"] = int(stats["props"]) + 8

	# B. Timber Suspension Bridge Towers, Catenary Cables & Hanger Rods
	var sb: Dictionary = lm["suspension_bridge"] as Dictionary
	var s_from: float = float(sb["from_s"])
	var s_to: float = float(sb["to_s"])
	var fr_a: Dictionary = spline.sample(s_from)
	var fr_b: Dictionary = spline.sample(s_to)
	var hw_b: float = maxf(float(fr_a["half_width"]), float(fr_b["half_width"]))

	# Twin A-frame cedar towers at both ends of the suspension bridge
	var tower_tops_l: Array[Vector3] = []
	var tower_tops_r: Array[Vector3] = []
	for fr_end: Dictionary in [fr_a, fr_b]:
		var ep: Vector3 = fr_end["position"] as Vector3
		var ef: Vector3 = fr_end["forward"] as Vector3
		var er: Vector3 = fr_end["flat_right"] as Vector3
		var eyaw: float = atan2(-ef.x, -ef.z)
		var exf := Transform3D(Basis(Vector3.UP, eyaw), ep)
		var tx: float = hw_b + 2.95
		for side: float in [-1.0, 1.0]:
			stone_batch.add_box(exf * Transform3D(Basis.IDENTITY, Vector3(side * tx, -3.5, 0.0)),
				Vector3(3.0, 9.0, 3.2), Color("7d7b70"))
			wood_batch.add_box(exf * Transform3D(Basis.IDENTITY, Vector3(side * tx, 5.2, 0.0)),
				Vector3(1.15, 11.4, 1.15), Color("6f4224"))
			glow_batch.add_cylinder(exf * Transform3D(Basis.IDENTITY, Vector3(side * tx, 11.4, 0.0)),
				0.38, 0.72, 8, Color("ffcf55"))
		# Overhead timber truss crossbeam (lowest_y >= 8.4 m!)
		wood_batch.add_box(exf * Transform3D(Basis.IDENTITY, Vector3(0.0, 9.6, 0.0)),
			Vector3(tx * 2.0 + 1.6, 1.05, 1.05), Color("5e361c"))
		tower_tops_l.append(ep - er * tx + Vector3.UP * 10.2)
		tower_tops_r.append(ep + er * tx + Vector3.UP * 10.2)

	# Sweeping catenary main cables + vertical hanger rods between the two towers
	var rope_segs: int = 12
	for side_idx in 2:
		var p_start: Vector3 = tower_tops_l[0] if side_idx == 0 else tower_tops_r[0]
		var p_end: Vector3 = tower_tops_l[1] if side_idx == 0 else tower_tops_r[1]
		var prev_c: Vector3 = p_start
		for k in range(1, rope_segs + 1):
			var t: float = float(k) / float(rope_segs)
			var sag: float = sin(t * PI) * 5.8
			var cur_c: Vector3 = p_start.lerp(p_end, t) - Vector3.UP * sag
			_add_segment_beam(wood_batch, prev_c, cur_c, 0.24, Color("5a4430"))
			# Vertical hanger cable down to deck edge
			var deck_y: float = float(spline.height_at(lerpf(s_from, s_to, t))) + 0.3
			var h_len: float = maxf(cur_c.y - deck_y, 0.5)
			wood_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(cur_c.x, deck_y + h_len * 0.5, cur_c.z)),
				Vector3(0.14, h_len, 0.14), Color("6e563f"))
			prev_c = cur_c
			stats["guardrails"] = int(stats["guardrails"]) + 1

	wood_batch.flush_to(parent, "SawmillAndBridgeTimber", true, timber_mat)
	stone_batch.flush_to(parent, "SawmillAndBridgeStone", true, stone_mat)
	var glow_mat := StandardMaterial3D.new()
	glow_mat.vertex_color_use_as_albedo = true
	glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.emission_enabled = true
	glow_mat.emission = Color("ffd05c")
	glow_mat.emission_energy_multiplier = 2.0
	glow_batch.flush_to(parent, "SawmillAndBridgeGlow", false, glow_mat)


# --------------------------------------------------------------------------
# 10. Continuous Rustic Timber-and-Rope Trail Lantern Guardrails &
#     Exposed Gnarled 3D Redwood Roots gripping the right-hand cliff wall
# --------------------------------------------------------------------------


static func _build_guardrails_and_gnarled_roots(parent: Node3D, spline: RefCounted,
		lm: Dictionary, bark_mat: Material, timber_mat: Material,
		rng: RandomNumberGenerator, stats: Dictionary) -> void:
	var post_batch := PropBatch.new()
	var rope_batch := PropBatch.new()
	var lantern_batch := PropBatch.new()
	var root_batch := PropBatch.new()

	var total: float = float(lm["total_length"])
	var bb: Dictionary = lm["broken_bridge"] as Dictionary
	var gap_from: float = float(bb["from_s"])
	var gap_to: float = float(bb["to_s"])
	var ford: Dictionary = lm["river_ford"] as Dictionary
	var ford_exit_s: float = float(ford["exit_s"])
	var ford_rejoin_s: float = float(ford["rejoin_s"])
	var wf_d: Dictionary = lm["waterfall_cliff"] as Dictionary
	var wf_from_s: float = float(wf_d["from_s"])
	var wf_to_s: float = float(wf_d["to_s"])

	# Continuous rustic cedar-post-and-twin-rope guardrails along the scenic LEFT
	# cliff edge of the entire mountain ascent, descent, and bridge approaches
	# (skips Waterfall Overlook Bridge total * 0.880..0.946 so parapets never
	# double-up or z-fight; strictly visual meshes at hw + 1.35 m, zero colliders!).
	var rail_step: float = 9.0
	var s: float = 280.0
	var post_idx: int = 0
	var prev_post_top := Vector3.ZERO
	var prev_post_mid := Vector3.ZERO
	var has_prev: bool = false
	while s < total - 24.0:
		var fr: Dictionary = spline.sample(s)
		# Leave River-Ford split exit/rejoin (including RibbonTrack auto-open mouths!),
		# Broken Bridge chasm, and Waterfall Overlook Bridge parapets completely open!
		var wall_l_s: String = str(fr.get("wall_l", "auto"))
		var skip_left: bool = wall_l_s == "open" or wall_l_s == "none" \
			or (s >= ford_exit_s - 26.0 and s <= ford_exit_s + 26.0) \
			or (s >= ford_rejoin_s - 26.0 and s <= ford_rejoin_s + 26.0) \
			or (s >= gap_from - 2.0 and s <= gap_to + 2.0) \
			or (s >= wf_from_s - 2.0 and s <= wf_to_s + 2.0)
		if skip_left:
			has_prev = false
			s += rail_step
			continue

		var pos: Vector3 = fr["position"] as Vector3
		var r: Vector3 = fr["right"] as Vector3
		var u: Vector3 = fr["up"] as Vector3
		var hw: float = float(fr["half_width"])
		var base_p: Vector3 = pos - r * (hw + 1.35) + u * RibbonTrack.ROAD_SURFACE
		var post_h: float = 1.55
		var top_p: Vector3 = base_p + u * post_h
		var mid_p: Vector3 = base_p + u * (post_h * 0.56)

		# Heavy rustic round cedar post
		post_batch.add_cylinder(Transform3D(Basis.IDENTITY, base_p + u * (post_h * 0.45)),
			0.18, post_h + 0.35, 6, Color("6c4324"))

		# Twin sagging braided hemp rope spans linking adjacent posts!
		if has_prev and prev_post_top.distance_to(top_p) < rail_step * 1.6:
			var mid_sag_t: Vector3 = (prev_post_top + top_p) * 0.5 - Vector3.UP * 0.22
			var mid_sag_m: Vector3 = (prev_post_mid + mid_p) * 0.5 - Vector3.UP * 0.18
			_add_segment_beam(rope_batch, prev_post_top, mid_sag_t, 0.085, Color("c49f68"))
			_add_segment_beam(rope_batch, mid_sag_t, top_p, 0.085, Color("c49f68"))
			_add_segment_beam(rope_batch, prev_post_mid, mid_sag_m, 0.075, Color("b8925a"))
			_add_segment_beam(rope_batch, mid_sag_m, mid_p, 0.075, Color("b8925a"))
			stats["guardrails"] = int(stats["guardrails"]) + 1

		# Warm glowing brass trail lantern mounted on every 4th post!
		if post_idx % 4 == 0:
			post_batch.add_box(Transform3D(Basis.IDENTITY, top_p + u * 0.28),
				Vector3(0.32, 0.12, 0.32), Color("3c2818"))
			lantern_batch.add_cylinder(Transform3D(Basis.IDENTITY, top_p + u * 0.14),
				0.18, 0.36, 6, Color("ffd154"))

		prev_post_top = top_p
		prev_post_mid = mid_p
		has_prev = true
		post_idx += 1
		s += rail_step

	# Exposed Gnarled 3D Redwood Roots cascading down the RIGHT-hand granite cliffs
	# along the Mountain Ascent and Waterfall Pass-By (matching track-level concept art!)
	var root_spans: Array[Vector2] = [
		Vector2(total * 0.16, total * 0.56),
		Vector2(total * 0.87, total * 0.945),
	]
	for span_i in root_spans.size():
		var span: Vector2 = root_spans[span_i]
		var is_wf_cliff: bool = (span_i == 1)
		var rs: float = span.x
		while rs <= span.y:
			var fr: Dictionary = spline.sample(rs)
			var pos: Vector3 = fr["position"] as Vector3
			var fwd: Vector3 = fr["forward"] as Vector3
			var right: Vector3 = fr["flat_right"] as Vector3
			var hw: float = float(fr["half_width"])
			for r_arm in 3:
				var start_p: Vector3
				var mid_p: Vector3
				var end_p: Vector3
				if is_wf_cliff:
					# Anchor waterfall-cliff roots tightly along the towering right granite wall
					# well clear of the Waterfall Bridge portals & gorge catch-pool!
					start_p = pos + right * (hw + 13.5) + fwd * rng.randf_range(-5.0, 5.0) + Vector3.UP * rng.randf_range(12.0, 19.0)
					mid_p = pos + right * (hw + 11.4 + rng.randf_range(-0.6, 0.8)) + fwd * rng.randf_range(-4.5, 4.5) + Vector3.UP * rng.randf_range(6.5, 11.0)
					end_p = pos + right * (hw + 9.8 + rng.randf_range(0.0, 1.4)) + fwd * rng.randf_range(-5.0, 5.0) + Vector3.UP * rng.randf_range(1.8, 4.5)
				else:
					start_p = pos + right * (hw + 11.2) + fwd * rng.randf_range(-5.0, 5.0) + Vector3.UP * rng.randf_range(7.5, 13.0)
					mid_p = pos + right * (hw + 7.2 + rng.randf_range(-0.8, 1.2)) + fwd * rng.randf_range(-4.5, 4.5) + Vector3.UP * rng.randf_range(2.8, 5.5)
					end_p = pos + right * (hw + 3.4 + rng.randf_range(0.0, 1.8)) + fwd * rng.randf_range(-5.5, 5.5) + Vector3.UP * 0.15
				_add_segment_beam(root_batch, start_p, mid_p, rng.randf_range(0.45, 0.72), Color("7d4424"))
				_add_segment_beam(root_batch, mid_p, end_p, rng.randf_range(0.28, 0.48), Color("6b391d"))
				stats["props"] = int(stats["props"]) + 1
			rs += 26.0

	post_batch.flush_to(parent, "RusticGuardrailPosts", false, timber_mat)
	rope_batch.flush_to(parent, "RusticGuardrailRopes", false, SceneryKit.vertex_material())
	root_batch.flush_to(parent, "CliffGnarledRoots", false, bark_mat)
	var l_mat := StandardMaterial3D.new()
	l_mat.vertex_color_use_as_albedo = true
	l_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	l_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	l_mat.emission_enabled = true
	l_mat.emission = Color("ffcb47")
	l_mat.emission_energy_multiplier = 2.6
	lantern_batch.flush_to(parent, "GuardrailTrailLanterns", false, l_mat)


# --------------------------------------------------------------------------
# 11. Monumental 45-70 m Ancient Redwoods & Fiery Autumn Maple/Oak Canopy
# --------------------------------------------------------------------------


static func _build_redwood_and_autumn_forest(parent: Node3D, spline: RefCounted,
		lm: Dictionary, river_pts: Array[Vector3], bark_mat: Material,
		rng: RandomNumberGenerator, stats: Dictionary) -> void:
	var total: float = float(lm["total_length"])
	var pool_pos: Vector3 = (lm["plunge_pool"] as Dictionary)["pos"] as Vector3
	var sawmill_pos: Vector3 = (lm["sawmill"] as Dictionary)["pos"] as Vector3

	var rw_trunk_xfs: Array = []
	var rw_crown_xfs: Array = []
	var rw_crown_cols: Array = []
	var maple_trunk_xfs: Array = []
	var maple_crown_xfs: Array = []
	var maple_crown_cols: Array = []

	var autumn_palette: Array[Color] = [
		Color("c82c18"), # Vivid crimson
		Color("e05a1e"), # Burnt orange
		Color("f29a24"), # Bright amber
		Color("f7c83c"), # Golden yellow
		Color("b5341c"), # Deep scarlet
		Color("d9711e"), # Autumn rust-orange
	]
	var redwood_greens: Array[Color] = [
		Color("214728"),
		Color("2b5930"),
		Color("356634"),
		Color("4b6b2b"),
	]

	# A. Monumental 45-70 m Ancient Redwoods framing the circuit, perched atop
	#    mountain cliff rims, and rising majestically out of the deep valley!
	#    Strict horizontal & vertical clearances guarantee ZERO green boughs ever
	#    poke into the elevated mountain road or the River-Ford split route!
	var s: float = 18.0
	while s < total:
		var fr: Dictionary = spline.sample(s)
		var pos: Vector3 = fr["position"] as Vector3
		var right: Vector3 = fr["flat_right"] as Vector3
		var hw: float = float(fr["half_width"])
		var is_climb: bool = s >= total * 0.14 and s <= total * 0.64

		# Place giant redwoods along RIGHT side (high & back on cliff rim during climb!)
		var lat_r: float = hw + (rng.randf_range(24.0, 38.0) if is_climb else rng.randf_range(24.0, 36.0))
		var p_r: Vector3 = pos + right * lat_r
		var min_rd_rw: float = 34.0 if is_climb else 30.0
		if _tree_spot_clear(p_r, spline, river_pts, pool_pos, sawmill_pos, min_rd_rw, 28.0, 24.0, 38.0):
			var y_r: float = pos.y + rng.randf_range(16.0, 26.0) if is_climb else minf(pos.y - 1.5, terrain_height_at(p_r.x, p_r.z, river_pts) - 1.2)
			var h_rw: float = rng.randf_range(46.0, 68.0)
			var d_rw: float = rng.randf_range(3.6, 5.2)
			var yw: float = rng.randf() * TAU
			rw_trunk_xfs.append(Transform3D(Basis(Vector3.UP, yw).scaled(Vector3(d_rw, h_rw, d_rw)), Vector3(p_r.x, y_r, p_r.z)))
			rw_crown_xfs.append(Transform3D(Basis(Vector3.UP, yw).scaled(Vector3(d_rw * 2.55, h_rw * 0.60, d_rw * 2.55)), Vector3(p_r.x, y_r + h_rw * 0.42, p_r.z)))
			rw_crown_cols.append(redwood_greens[rng.randi() % redwood_greens.size()])
			stats["trees"] = int(stats["trees"]) + 1

		# Fiery Autumn Maples & Oaks framing curves & slopes well clear of road
		for side_m: float in [-1.0, 1.0]:
			if is_climb and side_m < 0.0 and rng.randf() < 0.45:
				continue # Left-Valley Cathedral Grove belt populates the full left slope densely!
			var lat_m: float = hw + rng.randf_range(18.0, 32.0)
			var min_rd_m: float = 24.5
			if is_climb and side_m < 0.0:
				lat_m = hw + rng.randf_range(28.0, 44.0) # Down on lower valley slope
				min_rd_m = 28.0
			var pm: Vector3 = pos + right * (side_m * lat_m)
			if not _tree_spot_clear(pm, spline, river_pts, pool_pos, sawmill_pos, min_rd_m, 22.0, 20.0, 36.0):
				continue
			var ym: float = terrain_height_at(pm.x, pm.z, river_pts) - 0.8
			if is_climb and side_m > 0.0:
				ym = pos.y + rng.randf_range(8.0, 18.0)
			var mh: float = rng.randf_range(14.0, 22.0) if (is_climb and side_m < 0.0) else rng.randf_range(11.5, 19.0)
			var mw: float = rng.randf_range(1.1, 1.65)
			var yw_m: float = rng.randf() * TAU
			maple_trunk_xfs.append(Transform3D(Basis(Vector3.UP, yw_m).scaled(Vector3(mw, mh * 0.52, mw)), Vector3(pm.x, ym, pm.z)))
			maple_crown_xfs.append(Transform3D(Basis(Vector3.UP, yw_m).scaled(Vector3(mh * 0.54, mh * 0.58, mh * 0.54)), Vector3(pm.x, ym + mh * 0.48, pm.z)))
			maple_crown_cols.append(autumn_palette[rng.randi() % autumn_palette.size()])
			stats["trees"] = int(stats["trees"]) + 1
		s += 26.0

	# B. Deep Interior Autumn Valley Ocean (x = -195..+310, z = -275..+285):
	#    Dense, taller towering cathedral redwoods (58..86 m!) and fuller fiery
	#    autumn maples (17..29 m!) filling the sweeping basin to the LEFT of the climb!
	for _i in 295:
		var vx: float = rng.randf_range(-195.0, 310.0)
		var vz: float = rng.randf_range(-275.0, 285.0)
		var vp := Vector3(vx, 0.0, vz)
		var is_rw: bool = rng.randf() < 0.34
		var min_rd: float = 38.0 if is_rw else 27.5
		var min_sp: float = 28.0 if is_rw else 22.5
		var min_rv: float = 24.0 if is_rw else 20.0
		var min_pl: float = 38.0 if is_rw else 36.0
		if not _tree_spot_clear(vp, spline, river_pts, pool_pos, sawmill_pos, min_rd, min_sp, min_rv, min_pl):
			continue
		var vy: float = terrain_height_at(vx, vz, river_pts) - 1.2
		var yw: float = rng.randf() * TAU
		if is_rw:
			# Towering 58..86 m cathedral giant redwood piercing the autumn sea!
			var h_rw: float = rng.randf_range(58.0, 86.0)
			var d_rw: float = rng.randf_range(3.9, 5.5)
			rw_trunk_xfs.append(Transform3D(Basis(Vector3.UP, yw).scaled(Vector3(d_rw, h_rw, d_rw)), Vector3(vx, vy, vz)))
			rw_crown_xfs.append(Transform3D(Basis(Vector3.UP, yw).scaled(Vector3(d_rw * 2.50, h_rw * 0.62, d_rw * 2.50)), Vector3(vx, vy + h_rw * 0.40, vz)))
			rw_crown_cols.append(redwood_greens[rng.randi() % redwood_greens.size()])
		else:
			# Taller, fuller 17..29 m fiery crimson / orange / amber / gold autumn maple
			var mh: float = rng.randf_range(17.0, 29.0)
			var mw: float = rng.randf_range(1.3, 2.05)
			maple_trunk_xfs.append(Transform3D(Basis(Vector3.UP, yw).scaled(Vector3(mw, mh * 0.52, mw)), Vector3(vx, vy, vz)))
			maple_crown_xfs.append(Transform3D(Basis(Vector3.UP, yw).scaled(Vector3(mh * 0.54, mh * 0.60, mh * 0.54)), Vector3(vx, vy + mh * 0.48, vz)))
			maple_crown_cols.append(autumn_palette[rng.randi() % autumn_palette.size()])
		stats["trees"] = int(stats["trees"]) + 1

	# B2. Dedicated Dense "Left-Valley Cathedral Grove" Belt (36..135 m LEFT of
	#     the entire Great Mountain Ascent s = total * 0.13..0.64):
	#     Multi-layered wall of 58..86 m cathedral redwoods & 17..29 m fiery maples
	#     rising dramatically beside the valley overlook with strict 0-poke clearance!
	var grove_s: float = total * 0.13
	var grove_end: float = total * 0.64
	while grove_s <= grove_end:
		var fr_g: Dictionary = spline.sample(grove_s)
		var g_pos: Vector3 = fr_g["position"] as Vector3
		var g_fwd: Vector3 = fr_g["forward"] as Vector3
		var g_r: Vector3 = fr_g["flat_right"] as Vector3
		# 3 tiered distance bands stretching 36..135 m to the LEFT (-g_r) of the climb
		var bands: Array[Vector3] = [
			Vector3(36.0, 62.0, 0.32),   # Near-left rim: tall autumn maples + cathedral redwoods (>= 38 m!)
			Vector3(62.0, 98.0, 0.50),   # Mid-left cathedral wall: towering 62..86 m redwood spires!
			Vector3(98.0, 135.0, 0.42),  # Deep-left valley floor: lush mixed giants stitching the basin!
		]
		for band: Vector3 in bands:
			var lat_left: float = rng.randf_range(band.x, band.y)
			var along_j: float = rng.randf_range(-8.0, 8.0)
			var gp: Vector3 = g_pos - g_r * lat_left + g_fwd * along_j
			var is_rw_g: bool = (rng.randf() < band.z) and (lat_left >= 40.0)
			var min_rd_g: float = 38.0 if is_rw_g else 27.5
			var min_sp_g: float = 28.0 if is_rw_g else 22.5
			var min_rv_g: float = 24.0 if is_rw_g else 20.0
			var min_pl_g: float = 38.0 if is_rw_g else 36.0
			if not _tree_spot_clear(gp, spline, river_pts, pool_pos, sawmill_pos, min_rd_g, min_sp_g, min_rv_g, min_pl_g):
				continue
			var gy: float = terrain_height_at(gp.x, gp.z, river_pts) - 1.2
			var gyw: float = rng.randf() * TAU
			if is_rw_g:
				var h_rw_g: float = rng.randf_range(60.0, 86.0)
				var d_rw_g: float = rng.randf_range(4.0, 5.6)
				rw_trunk_xfs.append(Transform3D(Basis(Vector3.UP, gyw).scaled(Vector3(d_rw_g, h_rw_g, d_rw_g)), Vector3(gp.x, gy, gp.z)))
				rw_crown_xfs.append(Transform3D(Basis(Vector3.UP, gyw).scaled(Vector3(d_rw_g * 2.50, h_rw_g * 0.62, d_rw_g * 2.50)), Vector3(gp.x, gy + h_rw_g * 0.40, gp.z)))
				rw_crown_cols.append(redwood_greens[rng.randi() % redwood_greens.size()])
			else:
				var mh_g: float = rng.randf_range(18.0, 29.0)
				var mw_g: float = rng.randf_range(1.35, 2.05)
				maple_trunk_xfs.append(Transform3D(Basis(Vector3.UP, gyw).scaled(Vector3(mw_g, mh_g * 0.52, mw_g)), Vector3(gp.x, gy, gp.z)))
				maple_crown_xfs.append(Transform3D(Basis(Vector3.UP, gyw).scaled(Vector3(mh_g * 0.54, mh_g * 0.60, mh_g * 0.54)), Vector3(gp.x, gy + mh_g * 0.48, gp.z)))
				maple_crown_cols.append(autumn_palette[rng.randi() % autumn_palette.size()])
			stats["trees"] = int(stats["trees"]) + 1
		grove_s += 13.5

	# C. Outer Mountain Slope Redwoods & Autumn Canopy behind the rims
	for _o in 190:
		var ang: float = rng.randf() * TAU
		var rad: float = rng.randf_range(370.0, 520.0)
		var ox: float = cos(ang) * rad
		var oz: float = sin(ang) * rad
		var op := Vector3(ox, 0.0, oz)
		var is_rw_o: bool = rng.randf() < 0.45
		var min_rd_o: float = 38.0 if is_rw_o else 28.0
		var min_sp_o: float = 28.0 if is_rw_o else 23.0
		if not _tree_spot_clear(op, spline, river_pts, pool_pos, sawmill_pos, min_rd_o, min_sp_o, 24.0 if is_rw_o else 20.0, 38.0 if is_rw_o else 36.0):
			continue
		var oy: float = terrain_height_at(ox, oz, river_pts) - 1.5
		var yw: float = rng.randf() * TAU
		if is_rw_o:
			var h_rw: float = rng.randf_range(50.0, 74.0)
			var d_rw: float = rng.randf_range(3.8, 5.4)
			rw_trunk_xfs.append(Transform3D(Basis(Vector3.UP, yw).scaled(Vector3(d_rw, h_rw, d_rw)), Vector3(ox, oy, oz)))
			rw_crown_xfs.append(Transform3D(Basis(Vector3.UP, yw).scaled(Vector3(d_rw * 2.55, h_rw * 0.60, d_rw * 2.55)), Vector3(ox, oy + h_rw * 0.42, oz)))
			rw_crown_cols.append(redwood_greens[rng.randi() % redwood_greens.size()])
		else:
			var mh: float = rng.randf_range(14.0, 23.0)
			var mw: float = rng.randf_range(1.2, 1.75)
			maple_trunk_xfs.append(Transform3D(Basis(Vector3.UP, yw).scaled(Vector3(mw, mh * 0.50, mw)), Vector3(ox, oy, oz)))
			maple_crown_xfs.append(Transform3D(Basis(Vector3.UP, yw).scaled(Vector3(mh * 0.60, mh * 0.60, mh * 0.60)), Vector3(ox, oy + mh * 0.46, oz)))
			maple_crown_cols.append(autumn_palette[rng.randi() % autumn_palette.size()])
		stats["trees"] = int(stats["trees"]) + 1

	var rw_trunk_mesh: ArrayMesh = _fluted_redwood_trunk_mesh()
	var rw_core_mesh: ArrayMesh = _redwood_inner_core_mesh()
	var rw_frond_mesh: ArrayMesh = _tiered_redwood_frond_mesh()
	var maple_trunk_mesh: ArrayMesh = _maple_trunk_mesh()
	var maple_core_mesh: ArrayMesh = _maple_inner_core_mesh()
	var maple_leaf_mesh: ArrayMesh = _broadleaf_maple_leaf_mesh()

	# Dedicated cinnamon-redwood & hardwood-maple bark materials (use_vertex_color = false
	# because procedural trunks don't bake vertex colors, letting Poly Haven bark pop!)
	var rw_bark_mat: StandardMaterial3D = AaaMaterials.textured_material(
		"pinebark_diff.jpg", "pinebark_nor.jpg",
		Color("a35b34"), Vector3(0.18, 0.12, 0.18), 0.86, 0.0, false)
	var maple_bark_mat: StandardMaterial3D = AaaMaterials.textured_material(
		"bark_diff.jpg", "bark_nor.jpg",
		Color("7c5b43"), Vector3(0.32, 0.24, 0.32), 0.86, 0.0, false)

	# Smooth sculpted canopy core material + cohesive gentle-sway foliage shaders!
	var core_mat: StandardMaterial3D = SceneryKit.instance_material(0.86)
	var rw_frond_mat: ShaderMaterial = AaaMaterials.canopy_leaf_material(
		"leaf_frond.png", 0.14, 0.24, 0.54, 0.36)
	var maple_leaf_mat: ShaderMaterial = AaaMaterials.canopy_leaf_material(
		"leaf_broad.png", 0.18, 0.28, 0.62, 0.38)

	var rw_core_cols: Array = []
	for col: Variant in rw_crown_cols:
		rw_core_cols.append((col as Color).darkened(0.16))
	var maple_core_cols: Array = []
	for col: Variant in maple_crown_cols:
		maple_core_cols.append((col as Color).darkened(0.06))

	if not rw_trunk_xfs.is_empty():
		parent.add_child(SceneryKit.multimesh(rw_trunk_mesh, rw_bark_mat, rw_trunk_xfs, "AncientRedwoodTrunks", true))
		parent.add_child(SceneryKit.multimesh(rw_core_mesh, core_mat, rw_crown_xfs, "AncientRedwoodInnerCore", false, rw_core_cols))
		parent.add_child(SceneryKit.multimesh(rw_frond_mesh, rw_frond_mat, rw_crown_xfs, "AncientRedwoodCrowns", false, rw_crown_cols))
	if not maple_trunk_xfs.is_empty():
		parent.add_child(SceneryKit.multimesh(maple_trunk_mesh, maple_bark_mat, maple_trunk_xfs, "AutumnMapleTrunks", false))
		parent.add_child(SceneryKit.multimesh(maple_core_mesh, core_mat, maple_crown_xfs, "AutumnMapleInnerCore", false, maple_core_cols))
		parent.add_child(SceneryKit.multimesh(maple_leaf_mesh, maple_leaf_mat, maple_crown_xfs, "AutumnMapleCrowns", false, maple_crown_cols))


static func _tree_spot_clear(pt: Vector3, spline: RefCounted, river_pts: Array[Vector3],
		pool_pos: Vector3, sawmill_pos: Vector3, min_road_dist: float,
		min_split_dist: float = 22.0, min_river_dist: float = 20.0,
		min_pool_dist: float = 36.0) -> bool:
	if float(spline.plan_distance(pt)) < min_road_dist:
		return false
	var sc: Dictionary = split_route_closest(pt.x, pt.z, spline)
	if float(sc["distance"]) < min_split_dist:
		return false
	if Vector2(pt.x - pool_pos.x, pt.z - pool_pos.z).length() < min_pool_dist:
		return false
	if Vector2(pt.x - sawmill_pos.x, pt.z - sawmill_pos.z).length() < 18.0:
		return false
	# Keep River-Ford shortcut creek bed clear
	if Vector2(pt.x + 236.0, pt.z - 34.0).length() < 20.0:
		return false
	for i in range(river_pts.size() - 1):
		var a: Vector3 = river_pts[i]
		var b: Vector3 = river_pts[i + 1]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var ap := Vector2(pt.x - a.x, pt.z - a.z)
		var t: float = clampf(ap.dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		var c := Vector2(a.x, a.z) + ab * t
		if Vector2(pt.x - c.x, pt.z - c.y).length() < min_river_dist:
			return false
	return true


## Procedural fluted, buttressed ancient redwood trunk WITH tidy symmetrical
## branch collars tucked cleanly inside the tiered conifer canopy.
static func _fluted_redwood_trunk_mesh() -> ArrayMesh:
	var segs: int = 12
	var rings: Array[Vector2] = [
		Vector2(-0.04, 0.76), # Deep grounded root flare
		Vector2(0.06, 0.58),  # Buttressed base
		Vector2(0.24, 0.44),
		Vector2(0.52, 0.32),
		Vector2(0.80, 0.19),
		Vector2(1.00, 0.06),  # Clean pointed conifer leader tip
	]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var stride: int = segs + 1
	for r_i in rings.size():
		var y: float = rings[r_i].x
		var rad: float = rings[r_i].y
		var flute_amp: float = 0.12 if r_i <= 2 else 0.03
		for s in range(segs + 1):
			var u: float = float(s) / float(segs)
			var ang: float = u * TAU
			var flute: float = 1.0 + flute_amp * cos(ang * 6.0)
			var vx: float = cos(ang) * rad * flute
			var vz: float = sin(ang) * rad * flute
			verts.append(Vector3(vx, y, vz))
			norms.append(Vector3(cos(ang), 0.08, sin(ang)).normalized())
			uvs.append(Vector2(u * 3.0, y * 10.0))
	for r_i in rings.size() - 1:
		for s in segs:
			var a: int = r_i * stride + s
			var b: int = a + 1
			var c: int = a + stride
			var d: int = c + 1
			indices.append_array([a, b, d, a, d, c])

	var base_mesh := ArrayMesh.new()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = indices
	base_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

	# 3 neat symmetrical whorls of short branch collars tucked inside the frond tiers
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(base_mesh, 0, Transform3D.IDENTITY)
	var limb_cyl := CylinderMesh.new()
	limb_cyl.top_radius = 0.045
	limb_cyl.bottom_radius = 0.12
	limb_cyl.height = 1.0
	limb_cyl.radial_segments = 6
	var branch_tiers: Array[Array] = [
		[0.48, 0.92, 0.0],
		[0.64, 0.74, 0.785],
		[0.80, 0.54, 0.0],
	]
	for bt: Array in branch_tiers:
		var ly: float = float(bt[0])
		var reach: float = float(bt[1])
		var a_off: float = float(bt[2])
		for k in 4:
			var ang: float = TAU * float(k) / 4.0 + a_off
			var dir := Vector3(cos(ang), -0.14, sin(ang)).normalized()
			var side: Vector3 = dir.cross(Vector3.UP).normalized()
			var up_v: Vector3 = side.cross(dir).normalized()
			var limb_b := Basis(side, dir, up_v).scaled(Vector3(1.0, reach, 1.0))
			var limb_pos := Vector3(cos(ang) * 0.16, ly, sin(ang) * 0.16) + dir * (reach * 0.45)
			st.append_from(limb_cyl, 0, Transform3D(limb_b, limb_pos))
	return st.commit()


## Clean, symmetrical 7-tier tapered conifer core nested seamlessly inside the
## radial redwood frond whorls so every giant redwood/spruce reads lush, classic,
## and organized from all angles with zero crooked gaps.
static func _redwood_inner_core_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()

	# [y_bot, y_top, r_bot, r_top] — symmetrical tiered spruce/redwood cones
	var tiers: Array[Array] = [
		[-0.04, 0.22, 0.78, 0.34],
		[0.10,  0.36, 0.70, 0.30],
		[0.24,  0.50, 0.62, 0.26],
		[0.38,  0.64, 0.52, 0.22],
		[0.52,  0.76, 0.42, 0.18],
		[0.66,  0.88, 0.32, 0.12],
		[0.78,  1.04, 0.22, 0.01],
	]
	var segs: int = 12
	var col_shade := Color(0.66, 0.70, 0.66)
	var col_sun := Color(1.04, 1.06, 0.96)

	for t_i in tiers.size():
		var td: Array = tiers[t_i]
		var yb: float = float(td[0])
		var yt: float = float(td[1])
		var rb: float = float(td[2])
		var rt: float = float(td[3])
		var tier_frac: float = float(t_i) / float(tiers.size() - 1)
		var cb: Color = col_shade.lerp(col_sun, tier_frac * 0.55)
		var ct: Color = col_shade.lerp(col_sun, 0.35 + tier_frac * 0.65)
		var c_under: Color = col_shade.darkened(0.22)
		var bot_center := Vector3(0.0, yb + 0.03, 0.0)

		for s in segs:
			var a0: float = TAU * float(s) / float(segs)
			var a1: float = TAU * float(s + 1) / float(segs)
			var c0: float = cos(a0)
			var s0: float = sin(a0)
			var c1: float = cos(a1)
			var s1: float = sin(a1)

			var b0 := Vector3(c0 * rb, yb, s0 * rb)
			var b1 := Vector3(c1 * rb, yb, s1 * rb)
			var t0 := Vector3(c0 * rt, yt, s0 * rt)
			var t1 := Vector3(c1 * rt, yt, s1 * rt)
			var n0 := Vector3(c0 * 0.82, 0.57, s0 * 0.82).normalized()
			var n1 := Vector3(c1 * 0.82, 0.57, s1 * 0.82).normalized()
			var out_mid: Vector3 = (n0 + n1).normalized()

			_push_cw_tri(verts, norms, cols, b0, b1, t1, n0, n1, n1, cb, cb, ct, out_mid)
			_push_cw_tri(verts, norms, cols, b0, t1, t0, n0, n1, n0, cb, ct, ct, out_mid)
			# Subtle shaded underside skirt sealing the bottom of each whorl
			_push_cw_tri(verts, norms, cols, bot_center, b0, b1, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, c_under, cb, cb, Vector3.DOWN)

	var mesh := ArrayMesh.new()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


## Clean, organized classic Sequoia / spruce canopy built from 7 neatly stacked,
## staggered radial whorls of gently drooping boughs + a crisp pointed apex spire!
static func _tiered_redwood_frond_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	# Use ONLY the 2 lush, symmetrical fronds in leaf_frond.png, cropped past
	# their bare twig stems so foliage attaches seamlessly right to the core!
	var frond_uvs: Array[Vector4] = [
		Vector4(0.28, 0.03, 0.99, 0.47), # Lush top-right sweeping bough
		Vector4(0.84, 0.59, 0.25, 0.99), # Lush bottom-right sweeping bough (stem->tip)
	]

	var rng := RandomNumberGenerator.new()
	rng.seed = 94112
	# 7 symmetrical radial whorls tapering smoothly into a classic conical conifer:
	# [tier_y, bough_count, reach, width, droop_y]
	var tier_specs: Array[Array] = [
		[0.04, 10, 1.06, 0.56, -0.15],
		[0.18, 10, 0.96, 0.52, -0.13],
		[0.32,  9, 0.85, 0.48, -0.11],
		[0.46,  9, 0.73, 0.44, -0.09],
		[0.60,  8, 0.60, 0.38, -0.06],
		[0.74,  7, 0.45, 0.32, -0.03],
		[0.86,  6, 0.30, 0.24,  0.02],
	]

	var idx_count: int = 0
	for t_i in tier_specs.size():
		var ts: Array = tier_specs[t_i]
		var ty: float = float(ts[0])
		var cnt: int = int(ts[1])
		var reach: float = float(ts[2])
		var width: float = float(ts[3])
		var droop: float = float(ts[4])
		var stagger: float = 0.5 if (t_i % 2 == 1) else 0.0
		for k in cnt:
			var ang: float = TAU * (float(k) + stagger) / float(cnt) + rng.randf_range(-0.035, 0.035)
			var fuv: Vector4 = frond_uvs[(t_i + k) % frond_uvs.size()]
			var len_k: float = reach * rng.randf_range(0.95, 1.05)
			var wid_k: float = width * rng.randf_range(0.95, 1.05)
			var droop_k: float = droop + rng.randf_range(-0.018, 0.018)
			# Keep roll nearly level (max ~4 deg) so every whorl forms a neat layered skirt!
			var roll_k: float = rng.randf_range(-0.07, 0.07)
			var y_j: float = ty + rng.randf_range(-0.012, 0.012)

			var rad_dir := Vector3(cos(ang), 0.0, sin(ang))
			var side_dir := Vector3(-rad_dir.z, 0.0, rad_dir.x)
			var start_p := rad_dir * 0.05 + Vector3.UP * y_j
			var mid_p := start_p + rad_dir * (len_k * 0.54) + Vector3.UP * (droop_k * 0.35 + 0.025)
			var tip_p := start_p + rad_dir * len_k + Vector3.UP * droop_k

			var tilted_side: Vector3 = (side_dir * cos(roll_k) + Vector3.UP * sin(roll_k)).normalized()
			var n_up: Vector3 = (Vector3.UP * 0.86 + rad_dir * 0.48).normalized()

			var u0: float = fuv.x
			var um: float = (fuv.x + fuv.z) * 0.5
			var u1: float = fuv.z
			var v0: float = fuv.y
			var v1: float = fuv.w

			# Clean 2-segment gently-arched conifer bough card (6 vertices, 4 triangles)
			var b_l: Vector3 = start_p - tilted_side * (wid_k * 0.38)
			var b_r: Vector3 = start_p + tilted_side * (wid_k * 0.38)
			var m_l: Vector3 = mid_p - tilted_side * (wid_k * 0.52)
			var m_r: Vector3 = mid_p + tilted_side * (wid_k * 0.52)
			var t_l: Vector3 = tip_p - tilted_side * (wid_k * 0.30)
			var t_r: Vector3 = tip_p + tilted_side * (wid_k * 0.30)

			var base: int = idx_count
			verts.append_array([b_l, b_r, m_l, m_r, t_l, t_r])
			for _n in 6:
				norms.append(n_up)
			uvs.append_array([
				Vector2(u0, v0), Vector2(u0, v1),
				Vector2(um, v0), Vector2(um, v1),
				Vector2(u1, v0), Vector2(u1, v1),
			])
			indices.append_array([
				base + 0, base + 1, base + 3,
				base + 0, base + 3, base + 2,
				base + 2, base + 3, base + 5,
				base + 2, base + 5, base + 4,
			])
			idx_count += 6

	# Crisp 4-frond symmetrical pointed conifer leader tip at the very crown apex
	for s_i in 4:
		var ang: float = TAU * float(s_i) / 4.0 + 0.39
		var rad_dir := Vector3(cos(ang), 0.0, sin(ang))
		var side_dir := Vector3(-rad_dir.z, 0.0, rad_dir.x)
		var fuv: Vector4 = frond_uvs[s_i % frond_uvs.size()]
		var p_base := rad_dir * 0.03 + Vector3.UP * 0.90
		var p_tip := rad_dir * 0.14 + Vector3.UP * 1.10
		var n_tip: Vector3 = (Vector3.UP * 0.82 + rad_dir * 0.55).normalized()
		var base_t: int = idx_count
		verts.append_array([
			p_base - side_dir * 0.12, p_base + side_dir * 0.12,
			p_tip + side_dir * 0.05, p_tip - side_dir * 0.05,
		])
		for _n in 4:
			norms.append(n_tip)
		uvs.append_array([
			Vector2(fuv.x, fuv.y), Vector2(fuv.x, fuv.w),
			Vector2(fuv.z, fuv.w), Vector2(fuv.z, fuv.y),
		])
		indices.append_array([base_t + 0, base_t + 1, base_t + 2, base_t + 0, base_t + 2, base_t + 3])
		idx_count += 4

	var mesh := ArrayMesh.new()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


## Sculpted hardwood autumn maple/oak trunk with 4 neat symmetrical primary limbs!
static func _maple_trunk_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.25
	trunk.bottom_radius = 0.48
	trunk.height = 1.02
	trunk.radial_segments = 8
	st.append_from(trunk, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.48, 0.0)))

	# 4 balanced primary limbs reaching cleanly into the rounded maple canopy
	var limb := CylinderMesh.new()
	limb.top_radius = 0.08
	limb.bottom_radius = 0.20
	limb.height = 0.86
	limb.radial_segments = 6
	for l_i in 4:
		var ang: float = TAU * float(l_i) / 4.0 + 0.38
		var lean_axis := Vector3(-sin(ang), 0.0, cos(ang))
		var tilt: float = 0.42
		var b := Basis(lean_axis, tilt)
		var origin := Vector3(cos(ang) * 0.24, 0.94, sin(ang) * 0.24)
		st.append_from(limb, 0, Transform3D(b, origin))
	return st.commit()


## Harmonious, cohesive 7-lobe stylized autumn maple/oak crown with unified
## spherical-outward vertex normals and warm shaded-underside to sunlit-top
## vertex colors so each tree reads as ONE lush, iconic, normal hardwood canopy!
static func _maple_inner_core_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()

	var crown_center := Vector3(0.0, 0.32, 0.0)
	var lobes: Array[Array] = [
		[Vector3(0.0, 0.36, 0.0), Vector3(0.64, 0.50, 0.64)],  # Full rounded central dome
		[Vector3(0.0, 0.56, 0.0), Vector3(0.46, 0.34, 0.46)],  # Soft sunlit crown crest
	]
	# 5 evenly spaced symmetrical surrounding bough puffs (72 deg apart)
	for i in 5:
		var a: float = TAU * float(i) / 5.0 + 0.25
		var y_off: float = 0.26 + (0.04 if i % 2 == 0 else 0.0)
		lobes.append([Vector3(cos(a) * 0.35, y_off, sin(a) * 0.35), Vector3(0.42, 0.35, 0.42)])

	var segs: int = 12
	var rings: int = 7
	var col_lo := Color(0.66, 0.58, 0.56)
	var col_hi := Color(1.08, 1.04, 0.94)

	for lb: Array in lobes:
		var c: Vector3 = lb[0] as Vector3
		var rad: Vector3 = lb[1] as Vector3
		for r_i in rings:
			var lat0: float = lerpf(-PI * 0.5, PI * 0.5, float(r_i) / float(rings))
			var lat1: float = lerpf(-PI * 0.5, PI * 0.5, float(r_i + 1) / float(rings))
			var cl0: float = cos(lat0)
			var sl0: float = sin(lat0)
			var cl1: float = cos(lat1)
			var sl1: float = sin(lat1)
			for s_i in segs:
				var lon0: float = TAU * float(s_i) / float(segs)
				var lon1: float = TAU * float(s_i + 1) / float(segs)
				var d00 := Vector3(cl0 * cos(lon0), sl0, cl0 * sin(lon0))
				var d10 := Vector3(cl0 * cos(lon1), sl0, cl0 * sin(lon1))
				var d01 := Vector3(cl1 * cos(lon0), sl1, cl1 * sin(lon0))
				var d11 := Vector3(cl1 * cos(lon1), sl1, cl1 * sin(lon1))

				var p00: Vector3 = c + Vector3(d00.x * rad.x, d00.y * rad.y, d00.z * rad.z)
				var p10: Vector3 = c + Vector3(d10.x * rad.x, d10.y * rad.y, d10.z * rad.z)
				var p01: Vector3 = c + Vector3(d01.x * rad.x, d01.y * rad.y, d01.z * rad.z)
				var p11: Vector3 = c + Vector3(d11.x * rad.x, d11.y * rad.y, d11.z * rad.z)

				# Blend local puff normal with unified crown-center radial normal so
				# sunlight flows smoothly across the entire tree without ball creases!
				var n00: Vector3 = (d00 * 0.28 + (p00 - crown_center).normalized() * 0.72 + Vector3.UP * 0.18).normalized()
				var n10: Vector3 = (d10 * 0.28 + (p10 - crown_center).normalized() * 0.72 + Vector3.UP * 0.18).normalized()
				var n01: Vector3 = (d01 * 0.28 + (p01 - crown_center).normalized() * 0.72 + Vector3.UP * 0.18).normalized()
				var n11: Vector3 = (d11 * 0.28 + (p11 - crown_center).normalized() * 0.72 + Vector3.UP * 0.18).normalized()

				var col00: Color = col_lo.lerp(col_hi, clampf((p00.y + 0.08) / 0.94, 0.0, 1.0))
				var col10: Color = col_lo.lerp(col_hi, clampf((p10.y + 0.08) / 0.94, 0.0, 1.0))
				var col01: Color = col_lo.lerp(col_hi, clampf((p01.y + 0.08) / 0.94, 0.0, 1.0))
				var col11: Color = col_lo.lerp(col_hi, clampf((p11.y + 0.08) / 0.94, 0.0, 1.0))

				var out_a: Vector3 = (d00 + d10 + d11).normalized()
				var out_b: Vector3 = (d00 + d11 + d01).normalized()
				if r_i > 0:
					_push_cw_tri(verts, norms, cols, p00, p10, p11, n00, n10, n11, col00, col10, col11, out_a)
				if r_i < rings - 1:
					_push_cw_tri(verts, norms, cols, p00, p11, p01, n00, n11, n01, col00, col11, col01, out_b)

	var mesh := ArrayMesh.new()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


## Clean, organized outer foliage fringe (42 tasteful tangential leaf cards
## hugging the 7 rounded crown lobes smoothly along the silhouette, giving
## organic leafy texture without messy random confetti angles!).
static func _broadleaf_maple_leaf_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	# Cleanest, fullest un-notched leaf sprites from leaf_broad.png
	var leaf_uvs: Array[Vector4] = [
		Vector4(0.16, 0.02, 0.34, 0.41),
		Vector4(0.51, 0.04, 0.66, 0.38),
		Vector4(0.69, 0.02, 0.83, 0.43),
		Vector4(0.21, 0.58, 0.36, 0.98),
	]

	var crown_center := Vector3(0.0, 0.32, 0.0)
	# Match the exact 7 harmonious crown lobes of _maple_inner_core_mesh()
	var clusters: Array[Array] = [
		[Vector3(0.0, 0.36, 0.0), Vector3(0.64, 0.50, 0.64), 6],
		[Vector3(0.0, 0.56, 0.0), Vector3(0.46, 0.34, 0.46), 6],
	]
	for i in 5:
		var a: float = TAU * float(i) / 5.0 + 0.25
		var y_off: float = 0.26 + (0.04 if i % 2 == 0 else 0.0)
		clusters.append([Vector3(cos(a) * 0.35, y_off, sin(a) * 0.35), Vector3(0.42, 0.35, 0.42), 6])

	var rng := RandomNumberGenerator.new()
	rng.seed = 67891
	var idx_count: int = 0

	for c_i in clusters.size():
		var cl: Array = clusters[c_i]
		var center: Vector3 = cl[0] as Vector3
		var rad: Vector3 = cl[1] as Vector3
		var leaves_n: int = int(cl[2])
		for k in leaves_n:
			# Evenly spaced around upper/outer hemisphere of each lobe
			var ang: float = TAU * (float(k) + float(c_i) * 0.35) / float(leaves_n) + rng.randf_range(-0.08, 0.08)
			var elev: float = lerpf(0.06, 0.72, float(k % 3) / 2.0) + rng.randf_range(-0.06, 0.06)
			var ce: float = cos(elev)
			var se: float = sin(elev)
			var surf_dir := Vector3(ce * cos(ang), se, ce * sin(ang)).normalized()
			var leaf_pos: Vector3 = center + Vector3(surf_dir.x * rad.x, surf_dir.y * rad.y, surf_dir.z * rad.z) * rng.randf_range(0.95, 1.03)
			var out_dir: Vector3 = (leaf_pos - crown_center).normalized()

			var luv: Vector4 = leaf_uvs[(c_i + k) % leaf_uvs.size()]
			var lw: float = rng.randf_range(0.22, 0.28)
			var lh: float = rng.randf_range(0.28, 0.36)

			# Hug the crown surface tangentially with calm, organized upward-radial alignment!
			var ref_up: Vector3 = Vector3.UP if absf(out_dir.y) < 0.88 else Vector3.RIGHT
			var tang_x: Vector3 = out_dir.cross(ref_up).normalized()
			var tang_y: Vector3 = tang_x.cross(out_dir).normalized()
			var spin: float = rng.randf_range(-0.26, 0.26)
			var tilt_out: float = rng.randf_range(0.04, 0.14)
			var lx: Vector3 = (tang_x * cos(spin) + tang_y * sin(spin)).normalized()
			var ly: Vector3 = (-tang_x * sin(spin) + tang_y * cos(spin) + out_dir * tilt_out).normalized()

			var p0: Vector3 = leaf_pos - lx * (lw * 0.5) - ly * (lh * 0.5)
			var p1: Vector3 = leaf_pos + lx * (lw * 0.5) - ly * (lh * 0.5)
			var p2: Vector3 = leaf_pos + lx * (lw * 0.5) + ly * (lh * 0.5)
			var p3: Vector3 = leaf_pos - lx * (lw * 0.5) + ly * (lh * 0.5)

			var n_blend: Vector3 = (out_dir * 0.78 + Vector3.UP * 0.28).normalized()
			var base: int = idx_count
			verts.append_array([p0, p1, p2, p3])
			for _n in 4:
				norms.append(n_blend)
			uvs.append_array([
				Vector2(luv.x, luv.w),
				Vector2(luv.z, luv.w),
				Vector2(luv.z, luv.y),
				Vector2(luv.x, luv.y),
			])
			indices.append_array([base + 0, base + 1, base + 2, base + 0, base + 2, base + 3])
			idx_count += 4

	var mesh := ArrayMesh.new()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


## Pushes a single smooth-shaded triangle guaranteed clockwise (front-facing
## in Godot 4) relative to `outward`.
static func _push_cw_tri(verts: PackedVector3Array, norms: PackedVector3Array,
		cols: PackedColorArray, p0: Vector3, p1: Vector3, p2: Vector3,
		n0: Vector3, n1: Vector3, n2: Vector3,
		c0: Color, c1: Color, c2: Color, outward: Vector3) -> void:
	if (p1 - p0).cross(p2 - p0).dot(outward) > 0.0:
		verts.append(p0); verts.append(p2); verts.append(p1)
		norms.append(n0); norms.append(n2); norms.append(n1)
		cols.append(c0); cols.append(c2); cols.append(c1)
	else:
		verts.append(p0); verts.append(p1); verts.append(p2)
		norms.append(n0); norms.append(n1); norms.append(n2)
		cols.append(c0); cols.append(c1); cols.append(c2)


# --------------------------------------------------------------------------
# Shared geometry helpers
# --------------------------------------------------------------------------


static func _catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2: float = t * t
	var t3: float = t2 * t
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)


static func _push_water_tri(verts: PackedVector3Array, norms: PackedVector3Array,
		uvs: PackedVector2Array, cols: PackedColorArray,
		a: Vector3, b: Vector3, c: Vector3,
		uva: Vector2, uvb: Vector2, uvc: Vector2,
		ca: Color, cb: Color, cc: Color) -> void:
	verts.append(a); verts.append(b); verts.append(c)
	norms.append(Vector3.UP); norms.append(Vector3.UP); norms.append(Vector3.UP)
	uvs.append(uva); uvs.append(uvb); uvs.append(uvc)
	cols.append(ca); cols.append(cb); cols.append(cc)


static func _add_segment_beam(batch: PropBatch, a: Vector3, b: Vector3,
		thickness: float, color: Color) -> void:
	var seg: Vector3 = b - a
	var seg_len: float = seg.length()
	if seg_len < 0.05:
		return
	var dir: Vector3 = seg / seg_len
	var ref_up: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
	var side: Vector3 = dir.cross(ref_up).normalized()
	var up: Vector3 = side.cross(dir).normalized()
	var basis := Basis(side, up, -dir)
	batch.add_box(Transform3D(basis, (a + b) * 0.5), Vector3(thickness, thickness, seg_len + 0.06), color)


static func _tri_out(batch: PropBatch, a: Vector3, b: Vector3, c: Vector3,
		color: Color, outward: Vector3) -> void:
	if (b - a).cross(c - a).dot(outward) < 0.0:
		batch.add_triangle(a, c, b, color)
	else:
		batch.add_triangle(a, b, c, color)


static func _quad_out(batch: PropBatch, a: Vector3, b: Vector3, c: Vector3,
		d: Vector3, color: Color, outward: Vector3) -> void:
	if (b - a).cross(c - a).dot(outward) < 0.0:
		batch.add_quad(a, d, c, b, color)
	else:
		batch.add_quad(a, b, c, d, color)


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
