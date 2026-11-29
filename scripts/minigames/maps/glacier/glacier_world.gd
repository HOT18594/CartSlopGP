extends RefCounted
## Monumental AAA stylized alpine world & landmark builder for
## GLACIER PASS (`glacier`).
##
## Builds every iconic landmark anchored to GlacierCourse.landmarks:
##   1. Sculpted 3D Alpine Valley Floor & Mountain Slope Terrain Grid (carved
##      strictly >= 1.5 m below every banked main-road edge & IceBridgeSplit edge
##      so ZERO terrain ever pokes onto the track!)
##   2. Colossal 140-220 m Jagged Snow-Capped Alpine Cathedral Peaks & Stratified
##      Slate-Blue Matterhorn Massifs enclosing 360° around the pass
##   3. Colossal Drive-Through Translucent Crystal Ice Cavern Cathedral with
##      faceted turquoise ice ribs & glowing crystalline clusters (>= 14 m headroom!)
##   4. Cozy Bavarian Alpine Chalet Village (5 sealed 360° timber chalets with
##      pitched snow-laden roofs & glowing amber windows) + "GLACIER PASS" Arch
##   5. Broken Glacier Crevasse Chasm Bridge Towers, 42 m Roaring Frozen Glacial
##      Waterfall & Realistic Icy Turquoise Fjord River with floating ice floes
##   6. Clean Organized Snow-Laden Alpine Pine Forests (strictly outside track)
##   7. Tall Steel Alpine Gondola Ski-Lift Towers & Overhead Steel Cableways
##   8. Lantern-Lined Alpine Guardrails, Ski-Slalom Gate Flags & Exact Banked
##      Viaduct Piers (verified against BOTH main spline AND IceBridgeSplit!)
##
## Strict invariants enforced:
##   * ALL materials use CULL_DISABLED, normal_scale = 0.40, metallic = 0.0,
##     ZERO dark diffuse texture multiplication!
##   * ZERO redundant static colliders near the track (RibbonTrack owns collisions!)

const GlacierCourse := preload("res://scripts/minigames/maps/glacier/glacier_course.gd")
const AaaMaterials := preload("res://scripts/minigames/scenery/aaa_materials.gd")
const PropBatch := preload("res://scripts/minigames/scenery/prop_batch.gd")
const SceneryKit := preload("res://scripts/minigames/scenery/scenery_kit.gd")
const RibbonTrack := preload("res://scripts/minigames/tiles/ribbon_track.gd")

const SEED: int = 20261205
const TERRAIN_EXTENT: float = 700.0
const TERRAIN_SUBDIVS: int = 96


static func build(holder: Node3D, spline: RefCounted) -> Dictionary:
	var stats: Dictionary = {
		"objects": 0,
		"draws": 0,
		"peaks": 0,
		"chalets": 0,
		"pines": 0,
		"crystals": 0,
		"barriers": 0,
		"props": 0,
		"lap": 0.0,
		"elevation": 56.0,
	}
	var context: Dictionary = {
		"stats": stats,
		"gondola_cableways": [],
		"flag_lines": [],
		"crystal_anchors": [],
		"ptarmigan_sites": [],
	}
	if holder == null or spline == null:
		return context

	var lm: Dictionary = GlacierCourse.landmarks(spline)
	var river_pts: Array[Vector3] = []
	for pt: Variant in lm.get("fjord_river_points", []) as Array:
		if pt is Vector3:
			river_pts.append(pt as Vector3)

	var rng := RandomNumberGenerator.new()
	rng.seed = SEED

	# Crisp balanced alpine materials (CULL_DISABLED + vertex color, ZERO dark diffuse
	# texture multiplication, normal_scale = 0.40, metallic = 0.0!):
	var snow_rock_mat: StandardMaterial3D = AaaMaterials.textured_material(
		"", "concrete_floor_worn_001_nor.jpg",
		Color.WHITE, Vector3(0.14, 0.14, 0.14), 0.80, 0.0, true)
	snow_rock_mat.normal_scale = 0.40

	var stone_mat: StandardMaterial3D = AaaMaterials.textured_material(
		"", "concrete_floor_worn_001_nor.jpg",
		Color.WHITE, Vector3(0.20, 0.20, 0.20), 0.78, 0.0, true)
	stone_mat.normal_scale = 0.40

	var timber_mat: StandardMaterial3D = AaaMaterials.textured_material(
		"", "bark_nor.jpg",
		Color.WHITE, Vector3(0.30, 0.30, 0.30), 0.76, 0.0, true)
	timber_mat.normal_scale = 0.40

	var steel_mat: StandardMaterial3D = SceneryKit.vertex_material()
	steel_mat.roughness = 0.46
	steel_mat.metallic = 0.0
	steel_mat.metallic_specular = 0.55

	_build_sculpted_alpine_terrain(holder, spline, river_pts, snow_rock_mat, stats)
	_build_alpine_cathedral_peaks_and_cliffs(holder, spline, lm, snow_rock_mat, rng, stats)
	_build_crystal_ice_cavern(holder, spline, lm, rng, context, stats)
	_build_chalet_village_and_start_arch(holder, spline, lm, timber_mat, stone_mat, steel_mat, context, stats)
	_build_crevasse_chasm_waterfall_and_fjord(holder, spline, lm, river_pts, stone_mat, timber_mat, snow_rock_mat, rng, stats)
	_build_alpine_pine_forests(holder, spline, lm, river_pts, timber_mat, rng, stats)
	_build_gondola_ski_lift_towers(holder, spline, lm, steel_mat, stone_mat, context, stats)
	_build_guardrails_slalom_and_viaduct_piers(holder, spline, lm, river_pts, timber_mat, stone_mat, context, stats)

	stats["lap"] = float(spline.total_length)
	stats["elevation"] = 56.0
	stats["objects"] = int(stats["peaks"]) + int(stats["chalets"]) * 8 \
		+ int(stats["pines"]) + int(stats["crystals"]) + int(stats["barriers"]) \
		+ int(stats["props"]) + 48
	stats["draws"] = _count_draws(holder)
	return context


# --------------------------------------------------------------------------
# 1. Sculpted 3D Alpine Valley Floor & Mountain Slope Terrain Grid
# --------------------------------------------------------------------------


static func base_terrain_height(wx: float, wz: float, river_pts: Array[Vector3]) -> float:
	# Undulating alpine glacial basin across the central valley
	var roll: float = sin(wx * 0.012 + 0.3) * cos(wz * 0.011 - 0.5) * 3.2 \
		+ sin(wx * 0.024 - wz * 0.019) * 1.4
	var base_y: float = 1.6 + roll

	# Sweeping mountain foothills rising steeply outside the East, North & West track rims
	var east_rise: float = smoothstep(375.0, 620.0, wx) * 76.0
	var north_rise: float = smoothstep(-320.0, -600.0, wz) * 86.0
	var west_rise: float = smoothstep(-355.0, -610.0, wx) * 58.0
	var south_rise: float = smoothstep(365.0, 630.0, wz) * 42.0
	# Elevated northern mountain apron rising smoothly behind the central fjord basin
	var north_shelf: float = smoothstep(-150.0, -360.0, wz) * 28.0
	base_y += east_rise + north_rise + west_rise + south_rise + north_shelf

	# Carve a deep icy turquoise glacial fjord valley channel along river_pts
	var min_rd: float = INF
	for i in range(river_pts.size() - 1):
		var a: Vector3 = river_pts[i]
		var b: Vector3 = river_pts[i + 1]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var ap := Vector2(wx - a.x, wz - a.z)
		var t: float = clampf(ap.dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		var c := Vector2(a.x, a.z) + ab * t
		min_rd = minf(min_rd, Vector2(wx - c.x, wz - c.y).length())

	var river_carve: float = 1.0 - smoothstep(22.0, 62.0, min_rd)
	# Deep central glacial fjord lagoon bowl
	var lagoon_d: float = Vector2(wx - 45.0, wz - 20.0).length()
	var lagoon_carve: float = 1.0 - smoothstep(55.0, 145.0, lagoon_d)
	var fjord_carve: float = maxf(river_carve, lagoon_carve * 0.85)
	return lerpf(base_y, -6.2, fjord_carve)


static func sculpted_terrain_height(wx: float, wz: float, spline: RefCounted,
		river_pts: Array[Vector3]) -> float:
	var ty: float = base_terrain_height(wx, wz, river_pts)
	if spline == null:
		return ty

	# Strictly carve terrain BELOW every banked main-road edge (>= 1.6 m clearance!)
	# and carve a deep chasm trough under the Broken Glacier Crevasse Chasm Jump!
	var cl: Dictionary = spline.plan_closest(Vector3(wx, 0.0, wz))
	var rd: float = float(cl["distance"])
	var rs: float = float(cl["s"])
	var over_chasm: bool = rs >= GlacierCourse.CREVASSE_GAP_FROM_S - 38.0 \
		and rs <= GlacierCourse.CREVASSE_GAP_TO_S + 38.0
	if over_chasm and rd < 34.0:
		var chasm_blend: float = 1.0 - smoothstep(16.0, 34.0, rd)
		ty = minf(ty, lerpf(ty, -5.8, chasm_blend))
	elif rd < 44.0:
		var road_y: float = float(spline.height_at(rs))
		var bank_rad: float = float(spline.bank_at(rs)) if spline.has_method("bank_at") else 0.0
		var hw: float = float(spline.half_width_at(rs)) if spline.has_method("half_width_at") else 9.5
		var bank_drop: float = absf(sin(bank_rad)) * (hw + 3.2) + 2.4
		var safe_ceiling: float = road_y - bank_drop
		var blend: float = 1.0 - smoothstep(18.0, 44.0, rd)
		# Gently raise terrain beneath low-lying ground sections, always strictly below soffit!
		if road_y < 14.0:
			ty = lerpf(ty, safe_ceiling - 0.6, blend * 0.72)
		if rd < hw + 18.0:
			ty = minf(ty, safe_ceiling)

	# Strictly carve terrain BELOW every IceBridgeSplit edge as well!
	var sc: Dictionary = _split_route_closest(wx, wz, spline)
	var sd: float = float(sc["distance"])
	if sd < 32.0:
		var sy: float = float(sc["y"])
		var shw: float = float(sc["half_width"])
		var sbank: float = float(sc["bank_rad"])
		var sdrop: float = absf(sin(sbank)) * (shw + 2.8) + 2.6
		var safe_split: float = sy - sdrop
		if sd < shw + 16.0:
			ty = minf(ty, safe_split)
		else:
			var sblend: float = 1.0 - smoothstep(shw + 16.0, 32.0, sd)
			ty = minf(ty, lerpf(ty, safe_split, sblend))
	return ty


static func _build_sculpted_alpine_terrain(parent: Node3D, spline: RefCounted,
		river_pts: Array[Vector3], rock_mat: Material, stats: Dictionary) -> void:
	var n: int = TERRAIN_SUBDIVS
	var stride: int = n + 1
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var indices := PackedInt32Array()
	verts.resize(stride * stride)
	cols.resize(stride * stride)

	for iz in stride:
		var tz: float = float(iz) / float(n)
		var wz: float = lerpf(-TERRAIN_EXTENT, TERRAIN_EXTENT, tz)
		for ix in stride:
			var tx: float = float(ix) / float(n)
			var wx: float = lerpf(-TERRAIN_EXTENT, TERRAIN_EXTENT, tx)
			var wy: float = sculpted_terrain_height(wx, wz, spline, river_pts)
			var idx: int = iz * stride + ix
			verts[idx] = Vector3(wx, wy, wz)

			# Rich stylized cool-blue alpine snow & slate rock vertex palette (NEVER blowout white!)
			var noise_v: float = 0.5 + 0.5 * sin(wx * 0.028 + wz * 0.022) * cos(wx * 0.017 - wz * 0.031)
			var col: Color
			if wy < -1.8:
				# Deep glacial fjord basin bed (deep slate-teal underwater rock)
				col = Color("1b4b6e").lerp(Color("2b6488"), noise_v)
			elif wy < 5.5:
				# Crisp alpine valley snowfields (powder sky-blue tinted snow)
				col = Color("8fb4d6").lerp(Color("b6d2e8"), noise_v)
			elif wy < 28.0:
				# Steep glacial mountainside (cool alpine blue-slate rock & frost bands)
				var t_m: float = clampf((wy - 5.5) / 22.5, 0.0, 1.0)
				col = Color("7ea4c8").lerp(Color("526d8c"), t_m * 0.65 + noise_v * 0.25)
			else:
				# High-altitude frost-dusted alpine granite ridges
				var t_hi: float = clampf((wy - 28.0) / 55.0, 0.0, 1.0)
				col = Color("5a7696").lerp(Color("bdd6ec"), t_hi * 0.72 + noise_v * 0.18)
			cols[idx] = col

	indices.resize(n * n * 6)
	var ptr: int = 0
	for iz in n:
		for ix in n:
			var a: int = iz * stride + ix
			var b: int = a + 1
			var c: int = a + stride
			var d: int = c + 1
			indices[ptr] = a; indices[ptr + 1] = c; indices[ptr + 2] = d
			indices[ptr + 3] = a; indices[ptr + 4] = d; indices[ptr + 5] = b
			ptr += 6

	var mesh: ArrayMesh = SceneryKit.mesh_from(verts, cols, indices, false)
	var mi := MeshInstance3D.new()
	mi.name = "GlacierAlpineValleyTerrain"
	mi.mesh = mesh
	mi.material_override = rock_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	stats["props"] = int(stats["props"]) + 1


# --------------------------------------------------------------------------
# 2. Colossal 140-220 m Jagged Snow-Capped Alpine Cathedral Peaks & Cliffs
# --------------------------------------------------------------------------


static func _build_alpine_cathedral_peaks_and_cliffs(parent: Node3D, spline: RefCounted,
		_lm: Dictionary, rock_mat: Material, rng: RandomNumberGenerator,
		stats: Dictionary) -> void:
	var peak_batch := PropBatch.new()
	var cliff_batch := PropBatch.new()

	# A. Hero Colossal Matterhorn Cathedral Massifs framing the Pass (150-225 m tall!)
	var hero_peaks: Array[Dictionary] = [
		{"pos": Vector3(545.0, -14.0, -40.0), "rad": 175.0, "h": 222.0, "yaw": 0.4},
		{"pos": Vector3(485.0, -14.0, -310.0), "rad": 165.0, "h": 208.0, "yaw": 1.1},
		{"pos": Vector3(135.0, -12.0, -525.0), "rad": 195.0, "h": 218.0, "yaw": 0.2},
		{"pos": Vector3(-165.0, -12.0, -515.0), "rad": 185.0, "h": 204.0, "yaw": 2.3},
		{"pos": Vector3(-495.0, -14.0, -280.0), "rad": 170.0, "h": 192.0, "yaw": 0.8},
		{"pos": Vector3(-520.0, -14.0, 68.0), "rad": 160.0, "h": 178.0, "yaw": 1.7},
		{"pos": Vector3(-470.0, -14.0, 355.0), "rad": 165.0, "h": 168.0, "yaw": 2.8},
		{"pos": Vector3(495.0, -14.0, 275.0), "rad": 165.0, "h": 182.0, "yaw": 0.6},
		{"pos": Vector3(25.0, -16.0, 565.0), "rad": 210.0, "h": 162.0, "yaw": 1.3},
	]
	for hp: Dictionary in hero_peaks:
		_add_alpine_cathedral_peak(
			peak_batch, hp["pos"] as Vector3,
			float(hp["rad"]), float(hp["h"]), float(hp["yaw"]),
			Color("4b6482"), Color("8cb0d4"), Color("c8dff2"), rng)
		stats["peaks"] = int(stats["peaks"]) + 1

	# B. 360° Encircling Alpine Horizon Mountain Range (Inner 680 m & Outer 1050 m rings)
	var rings: Array[Dictionary] = [
		{"radius": 710.0, "count": 22, "rad_min": 125.0, "rad_max": 185.0, "h_min": 140.0, "h_max": 205.0,
			"lo": Color("47607e"), "mid": Color("82a7cc"), "hi": Color("c2daf0")},
		{"radius": 1060.0, "count": 28, "rad_min": 185.0, "rad_max": 265.0, "h_min": 175.0, "h_max": 258.0,
			"lo": Color("3f5a7c"), "mid": Color("7399c2"), "hi": Color("b4d0ea")},
	]
	for rd_info: Dictionary in rings:
		var cnt: int = int(rd_info["count"])
		var ring_r: float = float(rd_info["radius"])
		for k in cnt:
			var ang: float = TAU * float(k) / float(cnt) + rng.randf_range(-0.08, 0.08)
			var dist: float = ring_r + rng.randf_range(-55.0, 55.0)
			var px: float = cos(ang) * dist
			var pz: float = sin(ang) * dist
			var rad: float = rng.randf_range(float(rd_info["rad_min"]), float(rd_info["rad_max"]))
			var h: float = rng.randf_range(float(rd_info["h_min"]), float(rd_info["h_max"]))
			_add_alpine_cathedral_peak(
				peak_batch, Vector3(px, -22.0, pz), rad, h, ang + 0.5,
				rd_info["lo"] as Color, rd_info["mid"] as Color, rd_info["hi"] as Color, rng)
			stats["peaks"] = int(stats["peaks"]) + 1

	# C. Sheer Stratified Slate-Blue Mountain Cliff Buttresses hugging the OUTSIDE (RIGHT +r)
	#    of the Matterhorn Spine Switchback Ascent (s = 340..1180 m)!
	var total: float = float(spline.total_length)
	var s_cur: float = 340.0
	while s_cur < 1175.0:
		var fr: Dictionary = spline.sample(s_cur)
		var p: Vector3 = fr["position"] as Vector3
		var r_v: Vector3 = fr["flat_right"] as Vector3
		var hw: float = float(fr["half_width"])
		# Place colossal jagged rock buttress strictly outside road (+hw + 26..42 m)
		var off: float = hw + rng.randf_range(26.0, 38.0)
		var cpos: Vector3 = p + r_v * off
		if float(spline.plan_distance(Vector3(cpos.x, 0.0, cpos.z))) >= hw + 20.0:
			var ch: float = p.y + rng.randf_range(44.0, 78.0)
			var crad: float = rng.randf_range(16.0, 24.0)
			_add_alpine_cathedral_peak(
				cliff_batch, Vector3(cpos.x, -10.0, cpos.z), crad, ch,
				rng.randf() * TAU, Color("48617d"), Color("7fa5c9"), Color("c4dcf0"), rng)
			stats["peaks"] = int(stats["peaks"]) + 1
		s_cur += 44.0

	# Dramatic alpine rock outcrop flanking the outside of the West Waterfall Gorge!
	var west_cliffs: Array[Array] = [
		[Vector3(-396.0, -10.0, 52.0), 42.0, 88.0],
		[Vector3(-402.0, -10.0, 12.0), 34.0, 74.0],
		[Vector3(-404.0, -10.0, 96.0), 36.0, 72.0],
		[Vector3(-392.0, -10.0, 168.0), 34.0, 62.0],
	]
	for wc: Array in west_cliffs:
		_add_alpine_cathedral_peak(
			cliff_batch, wc[0] as Vector3, float(wc[1]), float(wc[2]), rng.randf() * TAU,
			Color("4b6482"), Color("88add2"), Color("c6dff2"), rng)
		stats["peaks"] = int(stats["peaks"]) + 1

	# Avoid unused warning if total is small
	if total > 0.0:
		peak_batch.flush_to(parent, "GlacierAlpineCathedralPeaks", false, rock_mat)
		cliff_batch.flush_to(parent, "GlacierMatterhornCliffs", true, rock_mat)


static func _add_alpine_cathedral_peak(batch: PropBatch, base_center: Vector3,
		radius: float, height: float, yaw: float,
		col_rock: Color, col_mid: Color, col_snow: Color,
		rng: RandomNumberGenerator) -> void:
	var sides: int = 7
	var rot := Basis(Vector3.UP, yaw)
	var bot_pts: Array[Vector3] = []
	var mid_pts: Array[Vector3] = []
	var hi_pts: Array[Vector3] = []
	var ridge_shift := Vector3(rng.randf_range(-radius * 0.12, radius * 0.12), 0.0,
		rng.randf_range(-radius * 0.12, radius * 0.12))
	for s in sides:
		var a: float = TAU * float(s) / float(sides)
		var rib: float = 1.0 + 0.24 * sin(a * 3.0 + yaw) + 0.12 * cos(a * 2.0)
		var b_loc := Vector3(cos(a) * radius * rib, 0.0, sin(a) * radius * 0.88 * rib)
		var m_loc := Vector3(cos(a) * radius * 0.56 * rib, height * 0.48, sin(a) * radius * 0.50 * rib) + ridge_shift * 0.45
		var h_loc := Vector3(cos(a) * radius * 0.24 * rib, height * 0.78, sin(a) * radius * 0.22 * rib) + ridge_shift * 0.80
		bot_pts.append(base_center + rot * b_loc)
		mid_pts.append(base_center + rot * m_loc)
		hi_pts.append(base_center + rot * h_loc)
	var summit: Vector3 = base_center + Vector3(0.0, height, 0.0) + rot * ridge_shift
	for s in sides:
		var sn: int = (s + 1) % sides
		var shade_lo: Color = col_rock.darkened(0.06) if s % 2 == 0 else col_rock.lightened(0.05)
		var shade_mid: Color = col_mid.darkened(0.05) if s % 2 == 0 else col_mid.lightened(0.04)
		var shade_hi: Color = col_snow.darkened(0.04) if s % 2 == 0 else col_snow
		batch.add_quad(bot_pts[s], mid_pts[s], mid_pts[sn], bot_pts[sn], shade_lo)
		batch.add_quad(mid_pts[s], hi_pts[s], hi_pts[sn], mid_pts[sn], shade_mid)
		batch.add_triangle(hi_pts[s], summit, hi_pts[sn], shade_hi)


# --------------------------------------------------------------------------
# 3. Colossal Drive-Through Translucent Crystal Ice Cavern Cathedral
# --------------------------------------------------------------------------


static func _build_crystal_ice_cavern(parent: Node3D, spline: RefCounted,
		lm: Dictionary, rng: RandomNumberGenerator, context: Dictionary,
		stats: Dictionary) -> void:
	var cav: Dictionary = lm["ice_cavern"] as Dictionary
	var from_s: float = float(cav["from_s"])
	var to_s: float = float(cav["to_s"])

	var rib_batch := PropBatch.new()
	var shell_batch := PropBatch.new()
	var crystal_batch := PropBatch.new()
	var crystal_anchors: Array = context["crystal_anchors"] as Array

	# Build 11 monumental vaulted translucent turquoise crystal ice cathedral ribs
	# along s = 1205..1438 m with >= 14.5 m vertical clearance and >= 5.2 m lateral
	# clearance outside the road edges!
	var arch_count: int = 11
	var arch_rings: Array = []
	var segs: int = 10

	for ai in arch_count:
		var t_a: float = float(ai) / float(arch_count - 1)
		var s_here: float = lerpf(from_s, to_s, t_a)
		var fr: Dictionary = spline.sample(s_here)
		var p: Vector3 = fr["position"] as Vector3
		var f: Vector3 = fr["forward"] as Vector3
		var r: Vector3 = fr["flat_right"] as Vector3
		var hw: float = float(fr["half_width"])
		var span_x: float = hw + 6.4       # >= 5.2 m lateral clearance beyond road edge!
		var arch_h: float = 16.5 + sin(t_a * PI) * 4.5  # 16.5..21.0 m vertical clearance!

		var ring_pts: Array[Vector3] = []
		for k in segs + 1:
			var ang: float = PI * float(k) / float(segs)
			# Pointed Gothic-crystal ice vault profile!
			var lx: float = -cos(ang) * span_x
			var ly: float = sin(ang) * arch_h + pow(sin(ang), 3.0) * 2.2 - 2.2
			var pt: Vector3 = p + r * lx + Vector3.UP * ly
			ring_pts.append(pt)
		arch_rings.append({"pts": ring_pts, "pos": p, "r": r, "f": f, "hw": hw, "span_x": span_x})

		# Sculpted faceted luminous turquoise crystal arch rib beams
		for k in segs:
			var pa: Vector3 = ring_pts[k]
			var pb: Vector3 = ring_pts[k + 1]
			var col_rib: Color = Color("52dcf8") if (k + ai) % 2 == 0 else Color("82eeff")
			_add_beam(rib_batch, pa, pb, 2.2, col_rib)
			# Outer jagged frozen rock-and-ice cathedral buttress fin!
			var mid_p: Vector3 = (pa + pb) * 0.5
			var out_dir: Vector3 = (mid_p - p).normalized()
			var fin_tip: Vector3 = mid_p + out_dir * (4.2 + (2.0 if k == 5 else 0.0))
			_add_beam(rib_batch, mid_p, fin_tip, 2.6, Color("96e6ff"))

		# Giant glowing crystalline ice pillar clusters flanking both sides (strictly >= hw + 5.5 m!)
		for side: float in [-1.0, 1.0]:
			var base_p: Vector3 = p + r * (side * (hw + 6.8)) - Vector3.UP * 1.6
			crystal_anchors.append(base_p + Vector3.UP * 4.5)
			for ci in 3:
				var c_h: float = rng.randf_range(5.5, 10.5)
				var c_r: float = rng.randf_range(0.95, 1.65)
				var tilt := Basis(Vector3.UP, rng.randf() * TAU) \
					* Basis(Vector3.FORWARD, side * rng.randf_range(0.14, 0.34))
				var c_off: Vector3 = f * rng.randf_range(-2.6, 2.6) + r * (side * float(ci) * 1.1)
				var c_xf := Transform3D(tilt, base_p + c_off + Vector3.UP * (c_h * 0.42))
				crystal_batch.add_cone(c_xf, c_r, c_h, 6, Color("48ecff") if ci == 0 else Color("28b8e8"))
				stats["crystals"] = int(stats["crystals"]) + 1

		# Dramatic hanging glowing crystal icicle chandeliers strictly >= 13.8 m above road!
		if ai > 0 and ai < arch_count - 1:
			var apex: Vector3 = ring_pts[segs / 2]
			for ic in 3:
				var ix: float = (float(ic) - 1.0) * 3.8
				var ic_len: float = 3.2 if ic == 1 else 2.2
				var ic_pos: Vector3 = apex + r * ix - Vector3.UP * (ic_len * 0.5 + 0.4)
				crystal_batch.add_cone(
					Transform3D(Basis(Vector3.RIGHT, PI), ic_pos),
					0.65, ic_len, 6, Color("7ef4ff"))
				stats["crystals"] = int(stats["crystals"]) + 1

	# Translucent turquoise faceted ice-cavern vault roof panels connecting adjacent ribs!
	for ai in range(arch_rings.size() - 1):
		var r0: Array = (arch_rings[ai] as Dictionary)["pts"] as Array
		var r1: Array = (arch_rings[ai + 1] as Dictionary)["pts"] as Array
		for k in segs:
			var col_sh: Color = Color("2fbce0") if (ai + k) % 2 == 0 else Color("4cd4f2")
			shell_batch.add_quad(r0[k] as Vector3, r0[k + 1] as Vector3,
				r1[k + 1] as Vector3, r1[k] as Vector3, col_sh)

	# Crystal Ice Cavern materials (faceted luminous ice ribs + translucent vault shell + glowing crystals!)
	# SPECULAR_DISABLED + cast_shadow=false avoids self-shadow blackening on double-sided PropBatch ribs!
	var ice_rib_mat := StandardMaterial3D.new()
	ice_rib_mat.vertex_color_use_as_albedo = true
	ice_rib_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ice_rib_mat.roughness = 0.45
	ice_rib_mat.metallic = 0.0
	ice_rib_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	ice_rib_mat.emission_enabled = true
	ice_rib_mat.emission = Color("42daf8")
	ice_rib_mat.emission_energy_multiplier = 0.68
	rib_batch.flush_to(parent, "CrystalIceCavernRibs", false, ice_rib_mat)

	var ice_shell_mat := StandardMaterial3D.new()
	ice_shell_mat.vertex_color_use_as_albedo = true
	ice_shell_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.58)
	ice_shell_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ice_shell_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ice_shell_mat.roughness = 0.16
	ice_shell_mat.metallic = 0.0
	ice_shell_mat.emission_enabled = true
	ice_shell_mat.emission = Color("28c4e8")
	ice_shell_mat.emission_energy_multiplier = 0.42
	shell_batch.flush_to(parent, "CrystalIceCavernVaultShell", false, ice_shell_mat)

	var crystal_glow_mat := StandardMaterial3D.new()
	crystal_glow_mat.vertex_color_use_as_albedo = true
	crystal_glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	crystal_glow_mat.roughness = 0.18
	crystal_glow_mat.emission_enabled = true
	crystal_glow_mat.emission = Color("3cecff")
	crystal_glow_mat.emission_energy_multiplier = 1.45
	crystal_batch.flush_to(parent, "CrystalIceCavernPillars", false, crystal_glow_mat)


# --------------------------------------------------------------------------
# 4. Cozy Bavarian Alpine Chalet Village & "GLACIER PASS" Timber Start Arch
# --------------------------------------------------------------------------


static func _build_chalet_village_and_start_arch(parent: Node3D, _spline: RefCounted,
		lm: Dictionary, timber_mat: Material, stone_mat: Material, steel_mat: Material,
		context: Dictionary, stats: Dictionary) -> void:
	var timber_batch := PropBatch.new()
	var stone_batch := PropBatch.new()
	var roof_batch := PropBatch.new()
	var glow_batch := PropBatch.new()

	# A. 5 Sealed 360° Bavarian Alpine Timber Chalets with Snow-Laden Roofs & Lit Golden Windows!
	for ch_v: Variant in lm.get("chalets", []) as Array:
		if not (ch_v is Dictionary):
			continue
		var ch: Dictionary = ch_v as Dictionary
		var pos: Vector3 = ch["pos"] as Vector3
		var sz: Vector3 = ch["size"] as Vector3
		var yaw: float = float(ch["yaw"])
		var roof_col: Color = ch["roof"] as Color
		var xf := Transform3D(Basis(Vector3.UP, yaw), pos)

		# Grounded alpine stone foundation plinth descending into the snowfield
		stone_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.6, 0.0)),
			Vector3(sz.x + 1.6, 4.6, sz.z + 1.6), Color("748599"))
		# Warm lower stucco alpine plaster story + rich upper Bavarian cedar timber story
		stone_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 3.4, 0.0)),
			Vector3(sz.x, 3.6, sz.z), Color("e8e2d5"))
		timber_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, sz.y * 0.5 + 2.4, 0.0)),
			Vector3(sz.x + 0.5, sz.y - 2.6, sz.z + 0.5), Color("9e6438"))
		# Wrap-around wooden ski-lodge balcony & deck railing
		timber_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 5.2, sz.z * 0.5 + 1.2)),
			Vector3(sz.x + 1.2, 0.45, 2.6), Color("82502c"))
		timber_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 6.2, sz.z * 0.5 + 2.3)),
			Vector3(sz.x + 1.0, 0.32, 0.28), Color("b87b48"))
		# Corner dark cedar log trim posts
		for sx: float in [-sz.x * 0.5, sz.x * 0.5]:
			for sz_c: float in [-sz.z * 0.5, sz.z * 0.5]:
				timber_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(sx, sz.y * 0.5 + 0.8, sz_c)),
					Vector3(0.85, sz.y + 1.6, 0.85), Color("6e4224"))

		# Steep pitched Bavarian gable roof with crisp snow blanket & sealed gable end triangles!
		var pitch: float = 0.54
		var hz: float = sz.z * 0.5
		var hx: float = sz.x * 0.5
		var eave_y: float = sz.y + 1.1
		var ridge_y: float = eave_y + tan(pitch) * hz + 0.25
		var slope_len: float = (hz + 2.4) / cos(pitch)
		var mid_y: float = eave_y + tan(pitch) * (hz * 0.5) + 0.12
		for side: float in [-1.0, 1.0]:
			# Colored Bavarian roof underside/eave trim
			roof_batch.add_box(xf * Transform3D(Basis(Vector3.RIGHT, side * pitch),
				Vector3(0.0, mid_y, side * (hz * 0.52))),
				Vector3(sz.x + 3.2, 0.55, slope_len), roof_col)
			# Crisp blue-tinted alpine snow blanket atop the roof!
			roof_batch.add_box(xf * Transform3D(Basis(Vector3.RIGHT, side * pitch),
				Vector3(0.0, mid_y + 0.42, side * (hz * 0.52))),
				Vector3(sz.x + 3.4, 0.48, slope_len * 0.96), Color("c4ddf2"))
		# Completely sealed triangular gable walls on BOTH ends (+X and -X)
		for end_x: float in [-hx - 0.18, hx + 0.18]:
			timber_batch.add_triangle(
				xf * Vector3(end_x, eave_y - 0.1, -hz),
				xf * Vector3(end_x, eave_y - 0.1, hz),
				xf * Vector3(end_x, ridge_y, 0.0), Color("965e34"))

		# Tall stone chalet chimney poking cleanly through the snow roof!
		stone_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(hx * 0.48, ridge_y + 1.2, -hz * 0.24)),
			Vector3(2.4, 6.2, 2.4), Color("708094"))
		roof_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(hx * 0.48, ridge_y + 4.45, -hz * 0.24)),
			Vector3(2.9, 0.45, 2.9), Color("c6dff2"))

		# Warm glowing amber alpine windows on front & back facades!
		for f_side: float in [-1.0, 1.0]:
			for row_y: float in [3.5, 7.6]:
				for wi in 4:
					var wx_l: float = lerpf(-hx * 0.68, hx * 0.68, float(wi) / 3.0)
					var wz_l: float = f_side * (hz + 0.34)
					timber_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(wx_l, row_y, wz_l)),
						Vector3(2.5, 2.3, 0.28), Color("663c20"))
					glow_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(wx_l, row_y, wz_l + f_side * 0.08)),
						Vector3(1.95, 1.85, 0.22), Color("ffcf62"))
		stats["chalets"] = int(stats["chalets"]) + 1

	# B. Monumental "GLACIER PASS" Alpine Timber & Ice Start/Finish Arch!
	var sa: Dictionary = lm["start_arch"] as Dictionary
	var fr: Dictionary = sa["frame"] as Dictionary
	var apos: Vector3 = fr["position"] as Vector3
	var afwd: Vector3 = fr["forward"] as Vector3
	var ahw: float = float(fr["half_width"])
	var ayaw: float = atan2(-afwd.x, -afwd.z)
	var axf := Transform3D(Basis(Vector3.UP, ayaw), apos)

	var post_x: float = ahw + 3.8
	for side: float in [-1.0, 1.0]:
		var px: float = side * post_x
		# Stone mountain masonry plinth + twin massive Bavarian log columns
		stone_batch.add_box(axf * Transform3D(Basis.IDENTITY, Vector3(px, 0.6, 0.0)),
			Vector3(4.2, 4.2, 4.8), Color("708398"))
		for dz: float in [-1.25, 1.25]:
			timber_batch.add_cylinder(axf * Transform3D(Basis.IDENTITY, Vector3(px, 7.8, dz)),
				0.72, 14.4, 8, Color("8c552e"))
		# Diagonal chalet timber knee brace & warm hanging alpine lantern
		timber_batch.add_box(axf * Transform3D(Basis(Vector3.FORWARD, side * 0.66), Vector3(side * (post_x - 2.2), 8.2, 0.0)),
			Vector3(0.68, 4.6, 0.72), Color("764624"))
		glow_batch.add_box(axf * Transform3D(Basis.IDENTITY, Vector3(side * (post_x - 2.6), 6.2, 0.0)),
			Vector3(0.95, 1.25, 0.95), Color("ffcf58"))

	# Massive overhead alpine timber crossbeam + pitched snow-capped gable crown (clearance >= 8.6 m!)
	var span_w: float = post_x * 2.0 + 5.2
	timber_batch.add_box(axf * Transform3D(Basis.IDENTITY, Vector3(0.0, 10.2, 0.0)),
		Vector3(span_w, 2.7, 2.4), Color("7c4a26"))
	roof_batch.add_box(axf * Transform3D(Basis.IDENTITY, Vector3(0.0, 11.85, 0.0)),
		Vector3(span_w + 1.4, 0.72, 3.0), Color("c4dff4"))
	roof_batch.add_box(axf * Transform3D(Basis.IDENTITY, Vector3(0.0, 8.70, 0.0)),
		Vector3(span_w + 0.6, 0.52, 2.6), Color("2882d8"))

	# Crisp red/white/blue alpine ski-race checkered strip & 5 start lights
	var check_n: int = 16
	for ci in check_n:
		var cx: float = lerpf(-ahw * 0.95, ahw * 0.95, (float(ci) + 0.5) / float(check_n))
		var ch_w: float = (ahw * 1.90) / float(check_n)
		for row in 2:
			var cc: Color = Color("e6f2fc") if (ci + row) % 2 == 0 else Color("1d4f8a")
			roof_batch.add_box(axf * Transform3D(Basis.IDENTITY, Vector3(cx, 8.22 - float(row) * 0.42, 0.0)),
				Vector3(ch_w * 0.98, 0.40, 0.28), cc)
	for li in 5:
		var lx: float = (float(li) - 2.0) * 2.5
		glow_batch.add_cylinder(axf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(lx, 8.68, 1.38)),
			0.38, 0.36, 8, Color("ff5638") if li < 3 else Color("3ce88a"))

	# Bold 3D "GLACIER PASS" signboard lettering on BOTH front & back faces!
	for dir_s: float in [-1.0, 1.0]:
		var lbl := Label3D.new()
		lbl.name = "GlacierStartLabel_%s" % ("F" if dir_s > 0.0 else "B")
		lbl.text = "GLACIER PASS"
		lbl.font_size = 166
		lbl.pixel_size = 0.012
		lbl.modulate = Color("f2f8ff")
		lbl.outline_modulate = Color("163052")
		lbl.outline_size = 20
		lbl.transform = axf * Transform3D(Basis(Vector3.UP, 0.0 if dir_s > 0.0 else PI),
			Vector3(0.0, 10.25, dir_s * 1.32))
		parent.add_child(lbl)

	# Register festive alpine ski-race pennant lines crossing overhead near the Start Village!
	var flag_lines: Array = context["flag_lines"] as Array
	for f_off: float in [-44.0, 48.0, 122.0]:
		var p_a: Vector3 = axf * Vector3(-post_x - 2.0, 11.4, -f_off)
		var p_b: Vector3 = axf * Vector3(post_x + 2.0, 11.4, -f_off)
		flag_lines.append({"a": p_a, "b": p_b, "sag": 1.45})

	timber_batch.flush_to(parent, "AlpineChaletVillageTimber", true, timber_mat)
	stone_batch.flush_to(parent, "AlpineChaletVillageStone", true, stone_mat)
	roof_batch.flush_to(parent, "AlpineChaletRoofsAndStartCrown", true, steel_mat)

	var warm_glow := StandardMaterial3D.new()
	warm_glow.vertex_color_use_as_albedo = true
	warm_glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	warm_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	warm_glow.emission_enabled = true
	warm_glow.emission = Color("ffd466")
	warm_glow.emission_energy_multiplier = 2.1
	glow_batch.flush_to(parent, "AlpineChaletWarmLights", false, warm_glow)


# --------------------------------------------------------------------------
# 5. Broken Glacier Crevasse Chasm Jump Towers, 42 m Glacial Waterfall & Fjord
# --------------------------------------------------------------------------


static func _build_crevasse_chasm_waterfall_and_fjord(parent: Node3D, spline: RefCounted,
		lm: Dictionary, river_pts: Array[Vector3], stone_mat: Material,
		timber_mat: Material, rock_mat: Material, rng: RandomNumberGenerator,
		stats: Dictionary) -> void:
	var cj: Dictionary = lm["crevasse_jump"] as Dictionary
	var take_fr: Dictionary = cj["takeoff_frame"] as Dictionary
	var land_fr: Dictionary = cj["landing_frame"] as Dictionary

	var stone_batch := PropBatch.new()
	var timber_batch := PropBatch.new()
	var ice_batch := PropBatch.new()
	var glow_batch := PropBatch.new()

	# A. Twin Alpine Stone-and-Timber Crevasse Bridge Towers framing takeoff & landing lips!
	var lips: Array[Dictionary] = [
		{"frame": take_fr, "sign": -1.0},
		{"frame": land_fr, "sign": 1.0},
	]
	for lp: Dictionary in lips:
		var fr: Dictionary = lp["frame"] as Dictionary
		var p: Vector3 = fr["position"] as Vector3
		var f: Vector3 = fr["forward"] as Vector3
		var r: Vector3 = fr["flat_right"] as Vector3
		var hw: float = float(fr["half_width"])
		var yaw: float = atan2(-f.x, -f.z)
		var xf := Transform3D(Basis(Vector3.UP, yaw), p)
		var lsign: float = float(lp["sign"])

		# Massive tapered granite bridge abutment pier dropping deep into the fjord gorge!
		stone_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, -p.y * 0.5 - 3.6, lsign * 2.2)),
			Vector3(hw * 2.15, p.y + 4.4, 5.4), Color("677c94"))
		# Twin towering timber-and-stone alpine bridge pylons on both sides (strictly >= hw + 2.8 m!)
		for side: float in [-1.0, 1.0]:
			var tx: float = side * (hw + 3.2)
			stone_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(tx, -p.y * 0.5 + 1.5, lsign * 1.4)),
				Vector3(3.6, p.y + 11.5, 4.2), Color("70869e"))
			timber_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(tx, 10.2, lsign * 1.4)),
				Vector3(2.8, 9.6, 3.2), Color("8f5830"))
			# Snow-capped steep alpine turret roof + glowing amber beacon lantern!
			ice_batch.add_cone(xf * Transform3D(Basis.IDENTITY, Vector3(tx, 16.8, lsign * 1.4)),
				2.8, 4.2, 4, Color("c4ddf2"))
			glow_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(tx, 12.6, lsign * 1.4 - lsign * 1.7)),
				Vector3(1.1, 1.4, 0.55), Color("ffcf52"))
		# Overhead festive alpine crossbar beam (high clearance >= 12.6 m above road!)
		timber_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 13.6, lsign * 1.4)),
			Vector3((hw + 3.8) * 2.0, 1.4, 1.5), Color("85502c"))
		# Jagged hanging glacier icicles beneath the broken bridge lip!
		for ic in 7:
			var ix: float = lerpf(-hw * 0.85, hw * 0.85, float(ic) / 6.0)
			var ic_h: float = rng.randf_range(2.2, 4.4)
			ice_batch.add_cone(
				xf * Transform3D(Basis(Vector3.RIGHT, PI), Vector3(ix, -1.6 - ic_h * 0.5, -lsign * 0.3)),
				0.55, ic_h, 6, Color("72dcfa"))
		stats["props"] = int(stats["props"]) + 10

	# B. Golden Glowing Approach Speed-Boost Chevron Strip (-31 .. -21 m before takeoff lip!)
	var pad_s: float = float(cj["from_s"]) - 26.0
	var pad_fr: Dictionary = spline.sample(pad_s)
	var pad_p: Vector3 = pad_fr["position"] as Vector3
	var pad_r: Vector3 = pad_fr["right"] as Vector3
	var pad_u: Vector3 = pad_fr["up"] as Vector3
	var pad_f: Vector3 = pad_fr["forward"] as Vector3
	var pad_xf := Transform3D(Basis(pad_r, pad_u, -pad_f), pad_p + pad_u * (RibbonTrack.ROAD_SURFACE + 0.045))
	stone_batch.add_box(pad_xf, Vector3(8.4, 0.06, 9.8), Color("243850"))
	for ch_i in 4:
		var cz: float = -3.4 + float(ch_i) * 2.25
		for side: float in [-1.0, 1.0]:
			var wing := pad_xf * Transform3D(Basis(Vector3.UP, -side * 0.52), Vector3(side * 1.65, 0.045, cz))
			glow_batch.add_box(wing, Vector3(3.6, 0.05, 0.65), Color("ffc832"))

	stone_batch.flush_to(parent, "CrevasseBridgeStoneTowers", true, stone_mat)
	timber_batch.flush_to(parent, "CrevasseBridgeTimber", true, timber_mat)
	ice_batch.flush_to(parent, "CrevasseIciclesAndRoofs", false, SceneryKit.vertex_material())

	var pad_glow := StandardMaterial3D.new()
	pad_glow.vertex_color_use_as_albedo = true
	pad_glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	pad_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pad_glow.emission_enabled = true
	pad_glow.emission = Color("ffc838")
	pad_glow.emission_energy_multiplier = 2.6
	glow_batch.flush_to(parent, "CrevasseApproachBoostGlow", false, pad_glow)

	# C. 42 m Roaring Frozen Glacial Waterfall cascading right beside the Crevasse Gorge!
	var wf: Dictionary = lm["waterfall"] as Dictionary
	var wf_base: Vector3 = wf["base_pos"] as Vector3
	var wf_dir: Vector3 = wf["dir"] as Vector3
	var wf_side: Vector3 = wf["side"] as Vector3
	var wf_root := Node3D.new()
	wf_root.name = "GlacierWaterfall42m"
	parent.add_child(wf_root)

	var sheets: Array[Dictionary] = [
		{"name": "GlacierFallUpper", "y_top": 46.0, "y_bot": 24.0, "off_top": -14.0, "off_bot": -6.0, "w": 24.0, "z_off": 0.0, "spd": 1.55},
		{"name": "GlacierFallLower", "y_top": 27.0, "y_bot": -1.4, "off_top": -6.5, "off_bot": 5.0, "w": 32.0, "z_off": 0.0, "spd": 2.05},
		{"name": "GlacierFallSideVeil", "y_top": 38.0, "y_bot": -1.2, "off_top": -10.0, "off_bot": 2.0, "w": 16.0, "z_off": -22.0, "spd": 1.72},
	]
	for sd: Dictionary in sheets:
		var mesh: ArrayMesh = _curved_waterfall_sheet(
			float(sd["y_top"]), float(sd["y_bot"]),
			float(sd["off_top"]), float(sd["off_bot"]),
			float(sd["w"]), float(sd["z_off"]),
			wf_base, wf_dir, wf_side)
		var mi := MeshInstance3D.new()
		mi.name = str(sd["name"])
		mi.mesh = mesh
		mi.material_override = AaaMaterials.waterfall_material(float(sd["spd"]))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wf_root.add_child(mi)
		stats["props"] = int(stats["props"]) + 1

	# D. Realistic Icy Turquoise Glacial Fjord River & Central Fjord Lagoon + Floating Ice Floes!
	var water_mat: ShaderMaterial = AaaMaterials.water_material(
		Color("5ee2f0"), Color("1e8ec4"), Color("0e3e72"), Color("c6e8ff"))
	water_mat.set_shader_parameter("flow_speed", 0.55)
	water_mat.set_shader_parameter("wave_scale", 0.18)
	water_mat.set_shader_parameter("wave_height", 0.14)
	water_mat.set_shader_parameter("clarity_depth", 4.8)

	# Continuous fjord water surface plane tucked cleanly inside the carved valley floor (y = -1.0 m)
	# so every fjord lagoon & river bend gleams with realistic turquoise reflections!
	var fw_min := Vector2(-415.0, -210.0)
	var fw_max := Vector2(275.0, 190.0)
	var fw_sub: int = 44
	var fw_verts := PackedVector3Array()
	var fw_norms := PackedVector3Array()
	var fw_uvs := PackedVector2Array()
	var fw_cols := PackedColorArray()
	var fw_idx := PackedInt32Array()
	var fstride: int = fw_sub + 1
	fw_verts.resize(fstride * fstride)
	fw_norms.resize(fstride * fstride)
	fw_uvs.resize(fstride * fstride)
	fw_cols.resize(fstride * fstride)
	for iz in fstride:
		var vz: float = float(iz) / float(fw_sub)
		var wz: float = lerpf(fw_min.y, fw_max.y, vz)
		for ix in fstride:
			var vx: float = float(ix) / float(fw_sub)
			var wx: float = lerpf(fw_min.x, fw_max.x, vx)
			var idx: int = iz * fstride + ix
			var bed_y: float = sculpted_terrain_height(wx, wz, spline, river_pts)
			var depth: float = clampf((-1.0 - bed_y) / 5.2, 0.04, 0.98)
			var foam: float = clampf((1.0 - depth) * 0.85, 0.0, 0.92)
			# Extra lively waterfall plunge foam under the Crevasse Chasm!
			var wf_d: float = Vector2(wx + 340.0, wz - 52.0).length()
			foam = maxf(foam, (1.0 - smoothstep(10.0, 38.0, wf_d)) * 0.95)
			fw_verts[idx] = Vector3(wx, -1.0, wz)
			fw_norms[idx] = Vector3.UP
			fw_uvs[idx] = Vector2(vx * 8.0, vz * 8.0)
			fw_cols[idx] = Color(depth, 0.72, foam, 1.0)
	fw_idx.resize(fw_sub * fw_sub * 6)
	var fptr: int = 0
	for iz in fw_sub:
		for ix in fw_sub:
			var a: int = iz * fstride + ix
			var b: int = a + 1
			var c: int = a + fstride
			var d: int = c + 1
			fw_idx[fptr] = a; fw_idx[fptr + 1] = c; fw_idx[fptr + 2] = d
			fw_idx[fptr + 3] = a; fw_idx[fptr + 4] = d; fw_idx[fptr + 5] = b
			fptr += 6
	var fmesh := ArrayMesh.new()
	var farr: Array = []
	farr.resize(Mesh.ARRAY_MAX)
	farr[Mesh.ARRAY_VERTEX] = fw_verts
	farr[Mesh.ARRAY_NORMAL] = fw_norms
	farr[Mesh.ARRAY_TEX_UV] = fw_uvs
	farr[Mesh.ARRAY_COLOR] = fw_cols
	farr[Mesh.ARRAY_INDEX] = fw_idx
	fmesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, farr)
	var fjord_mi := MeshInstance3D.new()
	fjord_mi.name = "GlacierTurquoiseFjordWater"
	fjord_mi.mesh = fmesh
	fjord_mi.material_override = water_mat
	fjord_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(fjord_mi)

	# Stylized floating glacier ice floes & snow-dusted fjord boulders resting in the lagoon!
	var floe_batch := PropBatch.new()
	for i in river_pts.size():
		var rp: Vector3 = river_pts[i]
		for k in 2:
			var fx: float = rp.x + rng.randf_range(-26.0, 26.0)
			var fz: float = rp.z + rng.randf_range(-26.0, 26.0)
			if float(spline.plan_distance(Vector3(fx, 0.0, fz))) < 22.0:
				continue
			var fy_bed: float = sculpted_terrain_height(fx, fz, spline, river_pts)
			if fy_bed > -1.35:
				continue
			var floe_r: float = rng.randf_range(3.8, 8.6)
			floe_batch.add_cylinder(
				Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(fx, -0.82, fz)),
				floe_r, 0.72, 6, Color("b8def5") if k == 0 else Color("8ccce8"))
			stats["props"] = int(stats["props"]) + 1
	floe_batch.flush_to(parent, "GlacierFjordIceFloes", false, rock_mat)


static func _curved_waterfall_sheet(y_top: float, y_bot: float,
		off_top: float, off_bot: float, width: float, z_off: float,
		origin: Vector3, dir_out: Vector3, side_v: Vector3) -> ArrayMesh:
	var segs_v: int = 12
	var segs_u: int = 8
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var stride: int = segs_u + 1
	for iv in segs_v + 1:
		var tv: float = float(iv) / float(segs_v)
		var wy: float = lerpf(y_top, y_bot, tv)
		var out_d: float = lerpf(off_top, off_bot, tv * tv)
		for iu in segs_u + 1:
			var tu: float = float(iu) / float(segs_u)
			var lx: float = (tu - 0.5) * width + z_off
			var bow: float = sin(tu * PI) * 2.2
			var pt: Vector3 = origin + dir_out * (out_d + bow) + side_v * lx
			pt.y = wy
			verts.append(pt)
			norms.append(dir_out)
			uvs.append(Vector2(tu, tv * 2.2))
	for iv in segs_v:
		for iu in segs_u:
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


# --------------------------------------------------------------------------
# 6. Clean Organized Snow-Laden Alpine Pine Forests (Tiered Conifer Cones!)
# --------------------------------------------------------------------------


static func _build_alpine_pine_forests(parent: Node3D, spline: RefCounted,
		lm: Dictionary, river_pts: Array[Vector3], timber_mat: Material,
		rng: RandomNumberGenerator, stats: Dictionary) -> void:
	var chalets: Array = lm.get("chalets", []) as Array
	var pine_transforms: Array[Transform3D] = []
	var pine_colors: Array[Color] = []

	# Clean organized snow-laden alpine conifer placements across valley rims,
	# village outskirts, and snowy slopes — strictly outside road, split, fjord & chalets!
	var grid_step: float = 26.0
	var gx: float = -460.0
	while gx <= 460.0:
		var gz: float = -440.0
		while gz <= 440.0:
			var wx: float = gx + rng.randf_range(-8.0, 8.0)
			var wz: float = gz + rng.randf_range(-8.0, 8.0)
			var cl: Dictionary = spline.plan_closest(Vector3(wx, 0.0, wz))
			var rd: float = float(cl["distance"])
			var rs: float = float(cl["s"])
			var hw: float = float(spline.half_width_at(rs)) if spline.has_method("half_width_at") else 10.0
			# Keep track corridor, cavern entrance & panoramic vistas cleanly unobstructed!
			if rd < hw + 11.5:
				gz += grid_step
				continue
			# Also clear IceBridgeSplit!
			var sc: Dictionary = _split_route_closest(wx, wz, spline)
			if float(sc["distance"]) < float(sc["half_width"]) + 10.5:
				gz += grid_step
				continue
			# Keep clear of Chalet Village buildings!
			var near_chalet: bool = false
			for ch_v: Variant in chalets:
				if ch_v is Dictionary:
					var cp: Vector3 = (ch_v as Dictionary)["pos"] as Vector3
					if Vector2(wx - cp.x, wz - cp.z).length() < 26.0:
						near_chalet = true
						break
			if near_chalet:
				gz += grid_step
				continue
			# Sample sculpted ground elevation — skip underwater fjord & extreme cliffs!
			var wy: float = sculpted_terrain_height(wx, wz, spline, river_pts)
			if wy < 0.35 or wy > 46.0:
				gz += grid_step
				continue
			# Keep natural alpine glade density (~42% fill so silhouettes read crisp & clean!)
			if rng.randf() > 0.42:
				gz += grid_step
				continue

			var sc_tree: float = rng.randf_range(0.85, 1.48)
			var yaw_t: float = rng.randf() * TAU
			pine_transforms.append(Transform3D(Basis(Vector3.UP, yaw_t).scaled(Vector3.ONE * sc_tree),
				Vector3(wx, wy - 0.4, wz)))
			var tint_pick: int = rng.randi_range(0, 2)
			pine_colors.append(
				Color("f2f7fc") if tint_pick == 0 else (Color("e6f0f8") if tint_pick == 1 else Color("dce8f5")))
			gz += grid_step
		gx += grid_step

	if pine_transforms.is_empty():
		return

	# Build a crisp stylized tiered snow-laden alpine conifer mesh (trunk + 3 evergreen cones
	# + 3 crisp snow-capped upper frost skirts = 1 draw call via MultiMeshInstance3D!)
	var pb := PropBatch.new()
	pb.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.2, 0.0)), 0.58, 4.4, 7, Color("6e4426"))
	var tiers: Array[Array] = [
		[4.6, 3.6, 5.2, Color("245947"), Color("b8d4ea")],
		[7.6, 2.8, 4.6, Color("2b6652"), Color("c2dcf0")],
		[10.2, 1.9, 3.8, Color("32745e"), Color("cadff2")],
	]
	for td: Array in tiers:
		var ty_c: float = float(td[0])
		var tr_c: float = float(td[1])
		var th_c: float = float(td[2])
		pb.add_cone(Transform3D(Basis.IDENTITY, Vector3(0.0, ty_c, 0.0)), tr_c, th_c, 7, td[3] as Color)
		# Crisp snow cap resting cleanly on the upper half of each conifer tier
		pb.add_cone(Transform3D(Basis.IDENTITY, Vector3(0.0, ty_c + th_c * 0.22, 0.0)),
			tr_c * 0.68, th_c * 0.58, 7, td[4] as Color)

	var pine_mesh: ArrayMesh = pb.build()
	var pine_mat: StandardMaterial3D = SceneryKit.vertex_material()
	pine_mat.roughness = 0.82
	var mmi: MultiMeshInstance3D = SceneryKit.multimesh(
		pine_mesh, pine_mat, pine_transforms, "GlacierSnowLadenPines", true, pine_colors)
	parent.add_child(mmi)
	stats["pines"] = pine_transforms.size()
	# Silence unused warning if timber_mat only used elsewhere
	if timber_mat != null:
		stats["props"] = int(stats["props"]) + 1


# --------------------------------------------------------------------------
# 7. Tall Steel Alpine Gondola Ski-Lift Towers & Overhead Steel Cableways
# --------------------------------------------------------------------------


static func _build_gondola_ski_lift_towers(parent: Node3D, spline: RefCounted,
		lm: Dictionary, steel_mat: Material, stone_mat: Material,
		context: Dictionary, stats: Dictionary) -> void:
	var steel_batch := PropBatch.new()
	var conc_batch := PropBatch.new()
	var cableways_out: Array = context["gondola_cableways"] as Array

	for cw_v: Variant in lm.get("gondola_cableways", []) as Array:
		if not (cw_v is Dictionary):
			continue
		var cw: Dictionary = cw_v as Dictionary
		var p_start: Vector3 = cw["start"] as Vector3
		var p_end: Vector3 = cw["end"] as Vector3
		var sag: float = float(cw.get("sag", 6.0))
		var dir: Vector3 = (p_end - p_start)
		dir.y = 0.0
		dir = dir.normalized() if dir.length_squared() > 0.001 else Vector3.RIGHT
		var side_v: Vector3 = dir.cross(Vector3.UP).normalized()
		var yaw: float = atan2(dir.x, dir.z)

		# Grounded steel ski-lift terminal towers at BOTH ends (strictly clear of road!)
		for end_p: Vector3 in [p_start, p_end]:
			if float(spline.plan_distance(Vector3(end_p.x, 0.0, end_p.z))) < 18.0:
				continue
			var bot_y: float = -8.0
			var h: float = end_p.y - bot_y
			var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(end_p.x, bot_y, end_p.z))
			# Concrete footing block + tapered red-and-slate alpine ski-lift pylon!
			conc_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 5.0, 0.0)),
				Vector3(5.4, 10.0, 5.4), Color("6c7e94"))
			steel_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, h * 0.5, 0.0)),
				Vector3(1.8, h, 1.8), Color("465a72"))
			# Bold red alpine T-bar crossarm + twin bullwheel sheaves at cable height!
			steel_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, h - 0.6, 0.0)),
				Vector3(11.6, 1.35, 1.6), Color("e03c2e"))
			for sx: float in [-4.8, 4.8]:
				steel_batch.add_cylinder(xf * Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(sx, h + 0.2, 0.0)),
					1.35, 0.45, 10, Color("ffd028"))
			stats["props"] = int(stats["props"]) + 4

		# Twin taut high overhead catenary steel haul cables spanning between terminals!
		var cable_segs: int = 24
		for rail_s: float in [-4.8, 4.8]:
			for k in cable_segs:
				var t0: float = float(k) / float(cable_segs)
				var t1: float = float(k + 1) / float(cable_segs)
				var c0: Vector3 = p_start.lerp(p_end, t0) + side_v * rail_s - Vector3.UP * (sin(t0 * PI) * sag)
				var c1: Vector3 = p_start.lerp(p_end, t1) + side_v * rail_s - Vector3.UP * (sin(t1 * PI) * sag)
				_add_beam(steel_batch, c0, c1, 0.16, Color("2a3646"))

		cableways_out.append({
			"name": str(cw["name"]),
			"start": p_start,
			"end": p_end,
			"side": side_v,
			"sag": sag,
			"cabins": int(cw.get("cabins", 4)),
			"speed": float(cw.get("speed", 0.045)),
			"colors": cw.get("colors", [Color("e83a2e"), Color("ffd028")]),
		})

	steel_batch.flush_to(parent, "GlacierGondolaTowersAndCables", true, steel_mat)
	conc_batch.flush_to(parent, "GlacierGondolaFootings", false, stone_mat)


# --------------------------------------------------------------------------
# 8. Lantern-Lined Alpine Guardrails, Slalom Gates & Exact Banked Viaduct Piers
# --------------------------------------------------------------------------


static func _build_guardrails_slalom_and_viaduct_piers(parent: Node3D, spline: RefCounted,
		lm: Dictionary, river_pts: Array[Vector3], timber_mat: Material,
		stone_mat: Material, context: Dictionary, stats: Dictionary) -> void:
	var rail_batch := PropBatch.new()
	var pier_batch := PropBatch.new()
	var glow_batch := PropBatch.new()
	var slalom_batch := PropBatch.new()

	var pts: PackedVector3Array = spline.points
	var rs: PackedVector3Array = spline.rights
	var us: PackedVector3Array = spline.ups
	var hws: PackedFloat32Array = spline.half_widths
	var cum: PackedFloat32Array = spline.cumulative
	var wall_ls: PackedStringArray = spline.wall_lefts
	var wall_rs: PackedStringArray = spline.wall_rights
	var count: int = pts.size()
	var barrier_segs: int = 0

	# A. Continuous Alpine Timber Guardrails with Warm Glowing Trail Lanterns & Ski-Slalom Flags!
	for side: float in [-1.0, 1.0]:
		var last_post_s: float = -100.0
		var post_counter: int = 0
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
			var mid0: Vector3 = p0 + r0 * (lat0 * side) + u0 * 0.62
			var mid1: Vector3 = p1 + r1 * (lat1 * side) + u1 * 0.62
			_add_beam(rail_batch, top0, top1, 0.22, Color("a66b3c"))
			_add_beam(rail_batch, mid0, mid1, 0.16, Color("84522c"))
			if cum[i] - last_post_s >= 10.0:
				last_post_s = cum[i]
				post_counter += 1
				var bot0: Vector3 = p0 + r0 * (lat0 * side) - u0 * 0.40
				_add_beam(rail_batch, bot0, top0 + u0 * 0.22, 0.26, Color("764826"))
				# Warm alpine lantern every 4th post!
				if post_counter % 4 == 0:
					var l_top: Vector3 = top0 + u0 * 1.85
					_add_beam(rail_batch, top0, l_top, 0.16, Color("48586c"))
					glow_batch.add_box(Transform3D(Basis.IDENTITY, l_top + u0 * 0.28),
						Vector3(0.46, 0.58, 0.46), Color("ffd464"))
				# Crisp red/blue alpine ski-slalom gate pole every 5th post!
				elif post_counter % 5 == 0:
					var g_col: Color = Color("e8382c") if post_counter % 2 == 0 else Color("247ce8")
					var pole_top: Vector3 = top0 + u0 * 2.5
					_add_beam(slalom_batch, top0, pole_top, 0.12, g_col)
					slalom_batch.add_box(Transform3D(Basis.IDENTITY, pole_top - u0 * 0.45 + r0 * (side * 0.45)),
						Vector3(0.85, 0.68, 0.08), g_col)
				barrier_segs += 1

	# B. Exact Banked Viaduct Support Piers under every elevated main-road climb
	#    AND under IceBridgeSplit!
	#    Exact soffit invariant:
	#      cap_center = p - u * (RibbonTrack.DECK_THICKNESS + 0.65)
	#      col_top_y  = att.y - 0.14
	#      _pier_xz_clear verified against BOTH main spline AND IceBridgeSplit!
	var cj: Dictionary = lm["crevasse_jump"] as Dictionary
	var gap_from: float = float(cj["from_s"]) - 18.0
	var gap_to: float = float(cj["to_s"]) + 18.0
	var last_pier_s: float = -100.0
	for i in count:
		var p: Vector3 = pts[i]
		var s_now: float = cum[i]
		if s_now >= gap_from and s_now <= gap_to:
			continue
		if p.y < 5.5 or s_now - last_pier_s < 32.0:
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
			Vector3(hw_i * 1.28, 0.90, 1.65), Color("5e7692"))
		for att: Vector3 in [att_l, att_r]:
			var col_top_y: float = att.y - 0.14
			var ground_y: float = sculpted_terrain_height(att.x, att.z, spline, river_pts) - 3.5
			var col_h: float = col_top_y - ground_y
			if col_h > 1.5:
				pier_batch.add_cylinder(
					Transform3D(Basis.IDENTITY, Vector3(att.x, (col_top_y + ground_y) * 0.5, att.z)),
					1.18, col_h, 8, Color("7d95b0"))

	# C. Glowing Ice-Bridge Split Side Rails & Grounded Glacial Stone Piers!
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
				# Crisp low crystal-cyan ice bridge guide curbs (skip first/last 5 samples for clean merge!)
				if i >= 5 and i <= s_pts.size() - 7:
					for side: float in [-1.0, 1.0]:
						var g0: Vector3 = p0 + s_rs[i] * ((s_hws[i] + 0.45) * side) + s_us[i] * 0.65
						var g1: Vector3 = p1 + s_rs[i + 1] * ((s_hws[i + 1] + 0.45) * side) + s_us[i + 1] * 0.65
						_add_beam(slalom_batch, g0, g1, 0.22, Color("56d8f5"))
				if i >= 6 and i <= s_pts.size() - 8 and p0.distance_to(last_sp) >= 36.0:
					if float(spline.plan_distance(Vector3(p0.x, 0.0, p0.z))) >= 20.0:
						last_sp = p0
						var sr: Vector3 = s_rs[i]
						var su: Vector3 = s_us[i]
						var sfwd: Vector3 = (p1 - p0).normalized()
						var s_cap: Vector3 = p0 - su * (RibbonTrack.DECK_THICKNESS + 0.65)
						var s_basis := Basis(sr, su, -sfwd)
						pier_batch.add_box(Transform3D(s_basis, s_cap),
							Vector3(s_hws[i] * 1.45, 0.85, 1.75), Color("558cb2"))
						for p_side: float in [-1.0, 1.0]:
							var att_s: Vector3 = s_cap + sr * (p_side * s_hws[i] * 0.52)
							var top_y: float = att_s.y - 0.14
							var bot_y: float = sculpted_terrain_height(att_s.x, att_s.z, spline, river_pts) - 3.5
							var ph: float = top_y - bot_y
							if ph > 1.5:
								pier_batch.add_cylinder(
									Transform3D(Basis.IDENTITY, Vector3(att_s.x, (top_y + bot_y) * 0.5, att_s.z)),
									1.05, ph, 8, Color("6ca8cc"))

	# D. Register 5 Snowy Ptarmigan / Alpine Bird Perch Sites along sunny village & pass ledges!
	var total: float = float(spline.total_length)
	var bird_fracs: Array[float] = [0.05, 0.22, 0.44, 0.72, 0.92]
	var bird_sites: Array = context["ptarmigan_sites"] as Array
	for bi in bird_fracs.size():
		var bfr: Dictionary = spline.sample(total * bird_fracs[bi])
		var bp: Vector3 = bfr["position"] as Vector3
		var br: Vector3 = bfr["flat_right"] as Vector3
		var bhw: float = float(bfr["half_width"])
		var bside: float = 1.0 if bi % 2 == 0 else -1.0
		var perch: Vector3 = bp + br * (bside * (bhw * 0.58)) + Vector3.UP * (RibbonTrack.ROAD_SURFACE + 0.08)
		bird_sites.append({
			"pos": perch,
			"count": 6,
			"spread": 3.4,
			"fly_dir": br * bside + Vector3.UP * 0.90,
		})

	rail_batch.flush_to(parent, "GlacierAlpineGuardrails", false, timber_mat)
	pier_batch.flush_to(parent, "GlacierViaductPiers", true, stone_mat)
	slalom_batch.flush_to(parent, "GlacierSlalomGatesAndIceRails", false, SceneryKit.vertex_material())

	var lantern_mat := StandardMaterial3D.new()
	lantern_mat.vertex_color_use_as_albedo = true
	lantern_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	lantern_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lantern_mat.emission_enabled = true
	lantern_mat.emission = Color("ffd464")
	lantern_mat.emission_energy_multiplier = 2.2
	glow_batch.flush_to(parent, "GlacierTrailLanterns", false, lantern_mat)
	stats["barriers"] = barrier_segs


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
		var d: float = Vector2(pj.x - xz.x, pj.z - xz.y).length()
		if d < hws[j] + 3.6:
			return false
	# Also verify strictly clear of IceBridgeSplit so no main pier ever pokes into the split!
	var sc: Dictionary = _split_route_closest(xz.x, xz.y, spline)
	if float(sc["distance"]) < float(sc["half_width"]) + 3.6:
		return false
	return true


static func _split_route_closest(wx: float, wz: float, spline: RefCounted) -> Dictionary:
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
	var basis := Basis(side, up, -dir)
	batch.add_box(Transform3D(basis, (a + b) * 0.5),
		Vector3(thickness, thickness, seg_len), col)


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
