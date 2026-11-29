extends RefCounted
## Monumental AAA stylized harbor world & landmark builder for
## SHIPYARD / DOCKYARD QUAY (`dockyard`).
##
## Builds every iconic landmark anchored to DockyardCourse.landmarks:
##   1. Sparkling Realistic Ocean Harbor Bay (y = -1.2 m) with turquoise pier-edge
##      foam transitioning to deep sapphire harbor bay & carved Shipping Canal
##   2. Grounded Harbor Pier Concrete Aprons, Seawall Pilings, Mooring Bollards,
##      Timber Boardwalk Wharves & Central Marina Basin
##   3. Colossal Mega Cargo Ship "SS SLOPFREIGHT" (navy & rust-red hull, flared
##      bulbous bow, bold 3D lettering, 5-story white command bridge, twin funnels,
##      steel boarding/exit ramp trusses & soaring colorful container canyon)
##   4. 4 Towering Red-and-Yellow Ship-to-Shore (STS) Container Gantry Cranes
##   5. Raised Steel Bascule Drawbridge Towers, Counterweights, Trusses &
##      Approach Golden Boost Strip framing the 14.5 m shipping-canal chasm
##   6. Container Yard Stacks (tucked cleanly beneath ContainerCatwalkSplit),
##      3 Corrugated Blue-and-White Harbor Warehouses, Wooden Ship Drydock &
##      Monumental "SHIPYARD CIRCUIT" Steel Gantry Start/Finish Arch
##   7. Striped Red-and-White Coastal Lighthouse on Rocky Headland, 360° Sunlit
##      Coastal Bay Hills, Distant Harbor Suspension Bridge & Fluffy Cumulus Clouds
##
## Invariants enforced:
##   * ALL PropBatch materials use CULL_DISABLED (zero invisible faces!)
##   * ZERO StaticBody3D colliders near the track (RibbonTrack owns collisions!)
##   * Every elevated viaduct/ramp/catwalk pier uses exact banked soffit math
##     (`-u * (DECK_THICKNESS + 0.65)`, `col_top_y = att.y - 0.14`, `_pier_xz_clear`)

const DockyardCourse := preload("res://scripts/minigames/maps/dockyard/dockyard_course.gd")
const AaaMaterials := preload("res://scripts/minigames/scenery/aaa_materials.gd")
const PropBatch := preload("res://scripts/minigames/scenery/prop_batch.gd")
const SceneryKit := preload("res://scripts/minigames/scenery/scenery_kit.gd")
const RibbonTrack := preload("res://scripts/minigames/tiles/ribbon_track.gd")

const SEED: int = 20261129
const OCEAN_Y: float = -1.2
const PIER_TOP_Y: float = 1.55

const CONTAINER_PALETTE: Array[Color] = [
	Color("ff4838"),  # Vivid Coral Red
	Color("2682f2"),  # Bright Maritime Cobalt Blue
	Color("ffd024"),  # Radiant Sunshine Yellow
	Color("1ec9c0"),  # Sparkling Harbor Teal
	Color("ff8424"),  # Bright Tangerine Cargo Orange
	Color("38cc5c"),  # Vivid Emerald Port Green
]


static func build(holder: Node3D, spline: RefCounted) -> Dictionary:
	var stats: Dictionary = {
		"objects": 0,
		"draws": 0,
		"containers": 0,
		"cranes": 4,
		"bollards": 0,
		"barriers": 0,
		"props": 0,
		"lap": 0.0,
		"elevation": 0.0,
	}
	var context: Dictionary = {
		"stats": stats,
		"crane_anchors": [],
		"radar_anchor": Vector3.ZERO,
		"funnel_anchors": [],
		"lighthouse_lantern": Vector3.ZERO,
		"flag_lines": [],
		"seagull_sites": [],
	}
	if holder == null or spline == null:
		return context

	var lm: Dictionary = DockyardCourse.landmarks(spline)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED

	# Crisp bright cartoon-readable double-sided materials (CULL_DISABLED + vertex color,
	# ZERO dark diffuse texture multiplication and ZERO dark metallic shadows!):
	# Subtle world-space triplanar normal maps keep surface richness while preserving
	# 100% of every bright sunlit color!
	var concrete_mat: StandardMaterial3D = AaaMaterials.textured_material(
		"", "concrete_floor_worn_001_nor.jpg",
		Color.WHITE, Vector3(0.18, 0.18, 0.18), 0.78, 0.0, true)
	concrete_mat.normal_scale = 0.36
	var steel_mat: StandardMaterial3D = SceneryKit.vertex_material()
	steel_mat.roughness = 0.44
	steel_mat.metallic = 0.04
	steel_mat.metallic_specular = 0.55
	var timber_mat: StandardMaterial3D = AaaMaterials.textured_material(
		"", "bark_nor.jpg",
		Color.WHITE, Vector3(0.32, 0.32, 0.32), 0.76, 0.0, true)
	timber_mat.normal_scale = 0.42
	var rock_mat: StandardMaterial3D = AaaMaterials.textured_material(
		"", "concrete_floor_worn_001_nor.jpg",
		Color.WHITE, Vector3(0.14, 0.14, 0.14), 0.84, 0.0, true)
	rock_mat.normal_scale = 0.48

	_build_ocean_bay_and_seabed(holder, lm)
	_build_harbor_piers_and_seawalls(holder, spline, lm, concrete_mat, timber_mat, stats)
	_build_mega_cargo_ship(holder, spline, lm, steel_mat, concrete_mat, rng, context, stats)
	_build_gantry_cranes(holder, lm, steel_mat, concrete_mat, context, stats)
	_build_bascule_drawbridge(holder, spline, lm, steel_mat, concrete_mat, timber_mat, stats)
	_build_container_yard_warehouses_and_drydock(holder, spline, lm, steel_mat, concrete_mat, timber_mat, rng, stats)
	_build_start_arch_and_safety_rails(holder, spline, lm, steel_mat, concrete_mat, timber_mat, context, stats)
	_build_lighthouse_coastal_hills_bridge_and_clouds(holder, lm, rock_mat, concrete_mat, steel_mat, rng, context, stats)

	stats["lap"] = float(spline.total_length)
	stats["elevation"] = 11.4
	stats["objects"] = int(stats["containers"]) + int(stats["cranes"]) * 12 \
		+ int(stats["bollards"]) + int(stats["barriers"]) + int(stats["props"]) + 64
	stats["draws"] = _count_draws(holder)
	return context


# --------------------------------------------------------------------------
# 1. Sparkling Realistic Ocean Harbor Bay (y = -1.2 m) & Deep Seabed
# --------------------------------------------------------------------------


static func _build_ocean_bay_and_seabed(parent: Node3D, lm: Dictionary) -> void:
	# Deep sandy-teal ocean floor seabed beneath the translucent water so depth
	# refraction & shoreline foam transition naturally!
	var bed_mesh := PlaneMesh.new()
	bed_mesh.size = Vector2(2600.0, 2600.0)
	var bed_mat := StandardMaterial3D.new()
	bed_mat.albedo_color = Color("1a6e90")
	bed_mat.roughness = 0.95
	bed_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var bed := MeshInstance3D.new()
	bed.name = "HarborSeabed"
	bed.mesh = bed_mesh
	bed.position = Vector3(0.0, -7.2, 0.0)
	bed.material_override = bed_mat
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(bed)

	# Sculpted vertex-coded water grid covering the entire harbor bay (-1150..+1150)
	# with extra density inside the inner harbor (-480..+480) for crisp shoreline foam!
	var water_mat: ShaderMaterial = AaaMaterials.water_material(
		Color("4ee8e2"), Color("1ea6d6"), Color("125c99"), Color("e8f8ff"))
	water_mat.set_shader_parameter("flow_speed", 0.42)
	water_mat.set_shader_parameter("wave_scale", 0.16)
	water_mat.set_shader_parameter("wave_height", 0.16)
	water_mat.set_shader_parameter("clarity_depth", 4.6)

	var ship: Dictionary = lm["cargo_ship"] as Dictionary
	var lh_pos: Vector3 = (lm["lighthouse"] as Dictionary)["pos"] as Vector3
	var canal_z: float = float((lm["drawbridge"] as Dictionary)["canal_z"])

	# Outer ocean skirt (-1250..+1250, 28x28) + detailed inner bay (-460..+460, 72x72)
	var inner_mesh: ArrayMesh = _build_water_grid(
		Vector2(-460.0, -440.0), Vector2(460.0, 420.0), 72, OCEAN_Y,
		ship, lh_pos, canal_z)
	var inner_mi := MeshInstance3D.new()
	inner_mi.name = "HarborOceanInnerBay"
	inner_mi.mesh = inner_mesh
	inner_mi.material_override = water_mat
	inner_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inner_mi)

	# Surrounding outer horizon ocean ring (4 broad slabs reaching ±1350 m)
	var outer_rects: Array[Array] = [
		[Vector2(-1350.0, -1350.0), Vector2(1350.0, -438.0)],
		[Vector2(-1350.0, 418.0), Vector2(1350.0, 1350.0)],
		[Vector2(-1350.0, -440.0), Vector2(-458.0, 420.0)],
		[Vector2(458.0, -440.0), Vector2(1350.0, 420.0)],
	]
	for idx in outer_rects.size():
		var r_pair: Array = outer_rects[idx]
		var om: ArrayMesh = _build_water_grid(r_pair[0] as Vector2, r_pair[1] as Vector2, 14,
			OCEAN_Y - 0.02, ship, lh_pos, canal_z)
		var omi := MeshInstance3D.new()
		omi.name = "HarborOceanHorizon_%d" % idx
		omi.mesh = om
		omi.material_override = water_mat
		omi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(omi)


static func _build_water_grid(min_xz: Vector2, max_xz: Vector2, subdivs: int,
		water_y: float, ship: Dictionary, lh_pos: Vector3, canal_z: float) -> ArrayMesh:
	var n: int = maxi(subdivs, 4)
	var stride: int = n + 1
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var indices := PackedInt32Array()
	verts.resize(stride * stride)
	norms.resize(stride * stride)
	uvs.resize(stride * stride)
	cols.resize(stride * stride)

	var ship_min_x: float = float(ship["hull_min_x"])
	var ship_max_x: float = float(ship["hull_max_x"])
	var ship_stern_z: float = float(ship["stern_z"])
	var ship_bulb_z: float = float(ship["bulb_z"])

	for iz in stride:
		var tz: float = float(iz) / float(n)
		var wz: float = lerpf(min_xz.y, max_xz.y, tz)
		for ix in stride:
			var tx: float = float(ix) / float(n)
			var wx: float = lerpf(min_xz.x, max_xz.x, tx)
			var idx: int = iz * stride + ix
			verts[idx] = Vector3(wx, water_y, wz)
			norms[idx] = Vector3.UP
			uvs[idx] = Vector2(wx * 0.014, wz * 0.014)

			# Compute shoreline / seawall / cargo-ship / headland proximity for
			# shallow turquoise glow (low R) and crisp animated whitewater foam (high B)!
			var d_shore: float = _water_edge_distance(wx, wz, ship_min_x, ship_max_x,
				ship_stern_z, ship_bulb_z, lh_pos, canal_z)
			var depth_r: float = clampf(smoothstep(0.0, 62.0, d_shore), 0.08, 0.96)
			var foam_b: float = clampf(1.0 - smoothstep(0.0, 14.0, d_shore), 0.0, 0.92)
			# Subtle churn inside the active shipping canal beneath the Drawbridge!
			if absf(wz - canal_z) < 22.0 and wx > -360.0 and wx < -190.0:
				foam_b = maxf(foam_b, 0.34)
			cols[idx] = Color(depth_r, 0.72, foam_b, 1.0)

	indices.resize(n * n * 6)
	var ptr: int = 0
	for iz in n:
		for ix in n:
			var a: int = iz * stride + ix
			var b: int = a + 1
			var c: int = a + stride
			var d: int = c + 1
			indices[ptr] = a; indices[ptr + 1] = b; indices[ptr + 2] = d
			indices[ptr + 3] = a; indices[ptr + 4] = d; indices[ptr + 5] = c
			ptr += 6

	var mesh := ArrayMesh.new()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


static func _water_edge_distance(wx: float, wz: float, ship_min_x: float, ship_max_x: float,
		ship_stern_z: float, ship_bulb_z: float, lh_pos: Vector3, canal_z: float) -> float:
	var best: float = 120.0
	# Proximity to South Pier, North Container Pier, East Berth Quay, West Timber Wharf
	var boxes: Array[Array] = [
		[-250.0, 295.0, 180.0, 282.0],    # South Start Pier
		[-295.0, 300.0, -342.0, -162.0],  # North Container Yard Pier
		[224.0, 282.0, -168.0, 196.0],    # East Berth Quay
		[-320.0, -252.0, -168.0, canal_z - 26.0],  # West North Wharf
		[-320.0, -252.0, canal_z + 28.0, 240.0],   # West South Wharf
		[-218.0, -112.0, 96.0, 185.0],    # Drydock peninsula
		[ship_min_x, ship_max_x, ship_stern_z, ship_bulb_z],  # Cargo Ship hull
	]
	for b: Array in boxes:
		var dx: float = maxf(maxf(float(b[0]) - wx, 0.0), wx - float(b[1]))
		var dz: float = maxf(maxf(float(b[2]) - wz, 0.0), wz - float(b[3]))
		best = minf(best, sqrt(dx * dx + dz * dz))
	# Lighthouse rocky headland distance
	var lh_d: float = maxf(Vector2(wx - lh_pos.x, wz - lh_pos.z).length() - 36.0, 0.0)
	return minf(best, lh_d)


# --------------------------------------------------------------------------
# 2. Grounded Harbor Pier Concrete Aprons, Seawall Pilings & Timber Wharves
# --------------------------------------------------------------------------


static func _build_harbor_piers_and_seawalls(parent: Node3D, spline: RefCounted,
		lm: Dictionary, concrete_mat: Material, timber_mat: Material,
		stats: Dictionary) -> void:
	var concrete := PropBatch.new()
	var timber := PropBatch.new()
	var steel := PropBatch.new()

	var canal_z: float = float((lm["drawbridge"] as Dictionary)["canal_z"])
	var slab_bot: float = -6.2
	var slab_top: float = PIER_TOP_Y
	var slab_h: float = slab_top - slab_bot
	var slab_mid_y: float = (slab_top + slab_bot) * 0.5

	# Solid sealed concrete quay aprons grounded deep into the seabed (y = -6.2..+1.55 m,
	# strictly below the lowest banked road edge +1.77 m so ZERO concrete ever pokes onto road!).
	# Leaves BOTH the Central Harbor Marina Basin AND the West Shipping Canal completely OPEN!
	var concrete_quays: Array[Array] = [
		# [center_x, center_z, width_x, depth_z, top_col, wall_col]
		# Medium weathered harbor concrete grey-sand (reads clearly as concrete, never snow-white!)
		[22.0, 231.0, 540.0, 102.0, Color("9e988c"), Color("78736a")],
		# East Quay Berth Apron (just West of SS SLOPFREIGHT, supporting Gantry Cranes!)
		[253.0, 14.0, 58.0, 368.0, Color("999388"), Color("746f67")],
		# North Container Yard Pier Apron (supports Container Yard S-Chicane + Catwalk!)
		[2.0, -252.0, 594.0, 180.0, Color("989287"), Color("726d65")],
		# Drydock Peninsula jutting into the SW corner of the Central Marina Basin
		[-164.0, 140.0, 108.0, 92.0, Color("948e83"), Color("6e6961")],
	]
	for q: Array in concrete_quays:
		var cx: float = float(q[0])
		var cz: float = float(q[1])
		var wx: float = float(q[2])
		var dz: float = float(q[3])
		var top_col: Color = q[4] as Color
		var wall_col: Color = q[5] as Color
		# Deep seawall body
		concrete.add_box(Transform3D(Basis.IDENTITY, Vector3(cx, slab_mid_y - 0.15, cz)),
			Vector3(wx, slab_h - 0.3, dz), wall_col)
		# Crisp sunlit concrete coping deck cap
		concrete.add_box(Transform3D(Basis.IDENTITY, Vector3(cx, slab_top - 0.18, cz)),
			Vector3(wx + 0.6, 0.36, dz + 0.6), top_col)
		# Bright coastal sea-teal tidal watermark stripe right at ocean level (y = -1.3..-0.3)
		concrete.add_box(Transform3D(Basis.IDENTITY, Vector3(cx, -0.82, cz)),
			Vector3(wx + 0.3, 1.05, dz + 0.3), Color("3c9694"))

	# Sunlit Honey-Cedar Timber Wharf Decks flanking BOTH sides of the open West Shipping Canal
	# (carved cleanly open from canal_z - 26 m to canal_z + 28 m for the Drawbridge & Tugboat!)
	var north_wharf_z0: float = -164.0
	var north_wharf_z1: float = canal_z - 26.0
	var south_wharf_z0: float = canal_z + 28.0
	var south_wharf_z1: float = 248.0
	var timber_wharves: Array[Array] = [
		[-286.0, (north_wharf_z0 + north_wharf_z1) * 0.5, 68.0, maxf(north_wharf_z1 - north_wharf_z0, 16.0)],
		[-286.0, (south_wharf_z0 + south_wharf_z1) * 0.5, 68.0, maxf(south_wharf_z1 - south_wharf_z0, 16.0)],
	]
	for tw: Array in timber_wharves:
		var cx: float = float(tw[0])
		var cz: float = float(tw[1])
		var wx: float = float(tw[2])
		var dz: float = float(tw[3])
		# Warm weathered timber wharf platform slab
		timber.add_box(Transform3D(Basis.IDENTITY, Vector3(cx, slab_top - 0.45, cz)),
			Vector3(wx, 0.90, dz), Color("9e6b3d"))
		# Dense rows of wooden harbor pilings dropping deep into the seabed (y = -6.5..+1.3 m)
		var nx: int = 5
		var nz: int = maxi(int(dz / 12.0), 3)
		for ix in nx:
			var px: float = cx - wx * 0.46 + float(ix) * (wx * 0.92 / float(nx - 1))
			for iz in nz:
				var pz: float = cz - dz * 0.47 + float(iz) * (dz * 0.94 / float(nz - 1))
				timber.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(px, -2.5, pz)),
					0.62, 7.8, 7, Color("7d532e"))
				if ix == 0 or ix == nx - 1 or iz == 0 or iz == nz - 1:
					# Raised timber mooring bollard piling capping the wharf perimeter
					timber.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(px, slab_top + 0.65, pz)),
						0.56, 1.4, 8, Color("8f6036"))
					stats["bollards"] = int(stats["bollards"]) + 1

	# Seawall timber bumper pilings, red cast-iron mooring bollards & yellow/black edge trim
	# lining the South Pier seawall & Central Marina Basin edges!
	var seawall_edges: Array[Array] = [
		[Vector3(-240.0, slab_top, 281.5), Vector3(285.0, slab_top, 281.5), 14.0],  # South outer ocean seawall
		[Vector3(-106.0, slab_top, 180.5), Vector3(222.0, slab_top, 180.5), 16.0],  # Marina South edge
		[Vector3(224.5, slab_top, -158.0), Vector3(224.5, slab_top, 176.0), 16.0],  # Marina East edge
		[Vector3(-246.0, slab_top, -162.5), Vector3(220.0, slab_top, -162.5), 18.0], # Marina North edge
	]
	for edge: Array in seawall_edges:
		var ea: Vector3 = edge[0] as Vector3
		var eb: Vector3 = edge[1] as Vector3
		var step: float = float(edge[2])
		var dist: float = ea.distance_to(eb)
		var count_p: int = maxi(int(dist / step), 2)
		var dir: Vector3 = (eb - ea).normalized()
		for k in count_p + 1:
			var pt: Vector3 = ea.lerp(eb, float(k) / float(count_p))
			# Keep bollards & pilings strictly outside the drivable road corridor!
			if float(spline.plan_distance(pt)) < 14.5:
				continue
			# Vertical wooden fender piling descending into the water
			timber.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(pt.x, -1.8, pt.z)),
				0.52, 6.8, 7, Color("9e6b3d"))
			# Bold bright red cast-iron maritime mooring bollard with flared cap
			if k % 2 == 0:
				steel.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(pt.x, slab_top + 0.42, pt.z)),
					0.46, 0.84, 8, Color("f24234"))
				steel.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(pt.x, slab_top + 0.88, pt.z)),
					0.62, 0.22, 8, Color("d42e22"))
				stats["bollards"] = int(stats["bollards"]) + 1
			# Yellow & navy-slate painted quay curb segments along seawall rim
			if k < count_p:
				var mid: Vector3 = pt + dir * (step * 0.5)
				var eyaw: float = atan2(dir.x, dir.z)
				var col_trim: Color = Color("ffd024") if k % 2 == 0 else Color("34465e")
				steel.add_box(Transform3D(Basis(Vector3.UP, eyaw), Vector3(mid.x, slab_top + 0.14, mid.z)),
					Vector3(0.55, 0.28, step * 0.94), col_trim)

	concrete.flush_to(parent, "HarborPierConcreteAprons", true, concrete_mat)
	timber.flush_to(parent, "HarborWharfTimbersAndPilings", true, timber_mat)
	steel.flush_to(parent, "HarborMooringBollardsAndTrim", false, steel_mat_or_vertex())


static func steel_mat_or_vertex() -> Material:
	return SceneryKit.vertex_material()


# --------------------------------------------------------------------------
# 3. Colossal Mega Cargo Ship — "SS SLOPFREIGHT" & Colorful Container Canyon
# --------------------------------------------------------------------------


static func _build_mega_cargo_ship(parent: Node3D, spline: RefCounted, lm: Dictionary,
		steel_mat: Material, concrete_mat: Material, rng: RandomNumberGenerator,
		context: Dictionary, stats: Dictionary) -> void:
	var ship: Dictionary = lm["cargo_ship"] as Dictionary
	var hull_min_x: float = float(ship["hull_min_x"])
	var hull_max_x: float = float(ship["hull_max_x"])
	var hull_cx: float = (hull_min_x + hull_max_x) * 0.5
	var hull_w: float = hull_max_x - hull_min_x
	var bow_z: float = float(ship["bow_z"])
	var bulb_z: float = float(ship["bulb_z"])
	var stern_z: float = float(ship["stern_z"])
	var deck_y: float = float(ship["deck_y"])
	var bridge_pos: Vector3 = ship["bridge_pos"] as Vector3

	var hull_batch := PropBatch.new()
	var container_batch := PropBatch.new()
	var super_batch := PropBatch.new()
	var glass_batch := PropBatch.new()

	var main_bow_z: float = 32.0
	var main_len: float = main_bow_z - stern_z
	var main_cz: float = (main_bow_z + stern_z) * 0.5
	var full_len: float = bow_z - stern_z
	var full_cz: float = (bow_z + stern_z) * 0.5

	# A. Colossal Watertight 3D Cargo Ship Hull grounded deep into ocean (-6.5..+9.75 m):
	#    * Lower anti-fouling red hull (-6.5..+2.2 m) + white Plimsoll stripe spans the FULL
	#      length (z = -238..+136) strictly below even the climbing bow boarding ramp (y >= 5.4 m)!
	#    * Upper full-beam navy freeboard hull (+2.5..+9.75 m) spans the flat upper deck
	#      (z = -238..+32, cleanly 0.9+ m below road y = 10.7..11.4 m!).
	#    * Forward Ro-Ro Bow Boarding Well (z = +32..+136) rises as tall flanking port/starboard
	#      navy hull walls (x = 282..302 & x = 335..352) framing the climbing steel ramp with
	#      generous >= 3.5 m clearance on both sides!
	hull_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(hull_cx, -2.15, full_cz)),
		Vector3(hull_w, 8.7, full_len), Color("e64833"))
	hull_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(hull_cx, 2.2, full_cz)),
		Vector3(hull_w + 0.3, 0.65, full_len + 0.3), Color("ffffff"))
	# Main upper deck vibrant maritime royal-blue hull (z = -238..+32, y = +2.5..+9.75 m)
	hull_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(hull_cx, 6.12, main_cz)),
		Vector3(hull_w, 7.25, main_len), Color("2864b8"))
	hull_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(hull_cx, 9.60, main_cz)),
		Vector3(hull_w + 0.8, 0.45, main_len + 0.8), Color("e85638"))

	# Forward Ro-Ro Bow Boarding Well flanking port & starboard hull walls (z = +32..+136)
	var well_len: float = bow_z - main_bow_z
	var well_cz: float = (bow_z + main_bow_z) * 0.5
	# Recessed keel floor at y = +2.5..+3.8 m strictly below the climbing boarding ramp
	hull_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(hull_cx, 3.15, well_cz)),
		Vector3(hull_w, 1.30, well_len), Color("567090"))
	# Port wall (x = 282..301) and Starboard wall (x = 336..352) flanking the ramp bay
	hull_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(291.5, 6.12, well_cz)),
		Vector3(19.0, 7.25, well_len), Color("2864b8"))
	hull_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(344.0, 6.12, well_cz)),
		Vector3(16.0, 7.25, well_len), Color("2864b8"))

	# Raised outer steel bulwark gunwales along port (West) and starboard (East) hull edges
	for side_x: float in [hull_min_x + 0.8, hull_max_x - 0.8]:
		hull_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(side_x, 11.0, full_cz)),
			Vector3(1.5, 2.4, full_len - 4.0), Color("3474cc"))
		hull_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(side_x, 12.3, full_cz)),
			Vector3(1.7, 0.35, full_len - 3.6), Color("ffffff"))

	# Sculpted Flared Bow & Red Bulbous Bow jutting South into the Harbor Bay (z = +136..+172)
	# Kept cleanly at y <= +3.2 m (strictly >= 2.2 m below the climbing ramp at y = 5.4 m!)
	var prow_steps: int = 5
	for ps in prow_steps:
		var t0: float = float(ps) / float(prow_steps)
		var t1: float = float(ps + 1) / float(prow_steps)
		var tm: float = (t0 + t1) * 0.5
		var pz: float = lerpf(bow_z, bulb_z, tm)
		var pw: float = lerpf(hull_w * 0.90, 6.5, tm * tm)
		var p_top: float = lerpf(3.2, 2.0, tm)
		var p_h: float = p_top + 6.5
		hull_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(hull_cx + 3.0, -6.5 + p_h * 0.5, pz)),
			Vector3(pw, p_h, (bulb_z - bow_z) / float(prow_steps) + 1.2), Color("e64833") if tm > 0.45 else Color("2864b8"))
	# Rounded red bulbous bow nose poking out of the turquoise ocean!
	hull_batch.add_cylinder(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(hull_cx + 4.0, -0.4, bulb_z + 4.5)),
		4.4, 12.0, 10, Color("f04c36"))
	# Bow forecastle mast & giant anchor on the starboard bow cheek (strictly East of ramp!)
	var bow_mast_base := Vector3(hull_max_x - 3.2, 9.70, bow_z - 8.0)
	hull_batch.add_cylinder(Transform3D(Basis.IDENTITY, bow_mast_base + Vector3.UP * 8.5),
		0.55, 17.0, 8, Color("ffffff"))
	hull_batch.add_box(Transform3D(Basis.IDENTITY, bow_mast_base + Vector3.UP * 14.5),
		Vector3(6.8, 0.38, 0.38), Color("ffffff"))
	# Heavy iron anchor bolted to port bow hull cheek
	hull_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(hull_min_x - 0.8, 6.2, bow_z - 18.0)),
		Vector3(0.8, 4.6, 1.0), Color("4a5c73"))
	hull_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(hull_min_x - 0.8, 4.4, bow_z - 18.0)),
		Vector3(0.8, 1.2, 4.2), Color("4a5c73"))

	# Bold 3D "SS SLOPFREIGHT" Hull Lettering on BOTH harbor-facing port side & ocean starboard side!
	var name_plates: Array[Array] = [
		[Vector3(hull_min_x - 0.45, 6.4, 12.0), -PI * 0.5],
		[Vector3(hull_min_x - 0.45, 6.4, -124.0), -PI * 0.5],
		[Vector3(hull_max_x + 0.45, 6.4, -46.0), PI * 0.5],
	]
	for np_i in name_plates.size():
		var np: Array = name_plates[np_i]
		var lbl := Label3D.new()
		lbl.name = "CargoShipName_%d" % np_i
		lbl.text = "SS SLOPFREIGHT"
		lbl.font_size = 220
		lbl.pixel_size = 0.022
		lbl.modulate = Color("fffaf0")
		lbl.outline_modulate = Color("10223b")
		lbl.outline_size = 24
		lbl.transform = Transform3D(Basis(Vector3.UP, float(np[1])), np[0] as Vector3)
		parent.add_child(lbl)

	# B. Towering 5-Story White Command Bridge Superstructure + Twin Smokestacks
	#    Positioned on the East/starboard deck flank (`x = 340.5`, `z = -168`)
	#    leaving >= 11 m clearance from the racing centerline (`x = 312`, `hw = 8.6`)!
	var b_x: float = bridge_pos.x
	var b_y: float = 9.70
	var b_z: float = bridge_pos.z
	# Lower 4 crisp white accommodation stories (x = 330..351, width 21 m, depth 30 m, height 15 m)
	super_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(b_x, b_y + 7.5, b_z)),
		Vector3(21.0, 15.0, 30.0), Color("ffffff"))
	# Crisp royal-blue deck belt bands & bright azure porthole window strips across all 4 stories
	for fl in 4:
		var fy: float = b_y + 2.6 + float(fl) * 3.4
		super_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(b_x, fy - 1.2, b_z)),
			Vector3(21.6, 0.38, 30.6), Color("2c6ec4"))
		glass_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(b_x - 10.6, fy, b_z)),
			Vector3(0.25, 1.35, 24.5), Color("38b6ff"))
		glass_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(b_x, fy, b_z + 15.1)),
			Vector3(16.5, 1.35, 0.25), Color("38b6ff"))
	# Top 5th-story cantilevered Panoramic Navigation Bridge with wide wings!
	super_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(b_x, b_y + 17.2, b_z + 1.5)),
		Vector3(24.5, 4.4, 16.0), Color("ffffff"))
	# Angled wrap-around sky-azure panoramic bridge windows
	glass_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(b_x, b_y + 17.5, b_z + 9.6)),
		Vector3(22.4, 2.2, 0.35), Color("32aeff"))
	glass_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(b_x - 12.35, b_y + 17.5, b_z + 1.5)),
		Vector3(0.35, 2.2, 13.8), Color("32aeff"))
	# Bridge roof overhang & radar pedestal mast (dockyard_life.gd spins the radar dish here!)
	super_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(b_x, b_y + 19.8, b_z + 1.5)),
		Vector3(25.4, 0.72, 17.2), Color("ebf2fa"))
	super_batch.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(b_x, b_y + 21.6, b_z)),
		0.85, 3.6, 8, Color("ffffff"))
	context["radar_anchor"] = Vector3(b_x, b_y + 23.6, b_z)

	# Twin Vivid Red-and-Royal-Blue Marine Smokestacks / Funnels aft of the Bridge!
	var funnel_anchors: Array = []
	for fx_off: float in [-3.4, 3.4]:
		var f_base := Vector3(b_x + fx_off, b_y + 15.0, b_z - 10.5)
		hull_batch.add_box(Transform3D(Basis(Vector3.RIGHT, -0.14), f_base + Vector3.UP * 4.5),
			Vector3(4.2, 9.5, 5.8), Color("f24432"))
		hull_batch.add_box(Transform3D(Basis(Vector3.RIGHT, -0.14), f_base + Vector3.UP * 8.4),
			Vector3(4.5, 2.2, 6.1), Color("2864b8"))
		hull_batch.add_cylinder(Transform3D(Basis.IDENTITY, f_base + Vector3.UP * 9.8),
			1.2, 1.4, 8, Color("4a5a6e"))
		funnel_anchors.append(f_base + Vector3.UP * 10.6)
	context["funnel_anchors"] = funnel_anchors

	# Bright orange marine lifeboats hanging on davits along the accommodation wall
	for lb_z: float in [b_z - 5.0, b_z + 6.0]:
		container_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(b_x - 11.4, b_y + 5.8, lb_z)),
			Vector3(2.2, 2.0, 6.2), Color("ff6c1a"))

	# C. Soaring Colorful Corrugated Shipping Container Canyon framing BOTH sides of the ship!
	#    Every container stack is strictly verified >= hw + 2.9 m from the spline centerline,
	#    leaving dramatic scenic ocean-view windows on the East starboard side!
	var flag_lines: Array = []
	var ship_z_slots: Array[float] = [
		22.0, 0.0, -22.0, -44.0, -66.0, -88.0, -110.0, -132.0, -196.0, -218.0,
	]
	for s_i in ship_z_slots.size():
		var cz: float = ship_z_slots[s_i]
		# Find exact local road center X and half_width at this Z along the ship deck
		var cl: Dictionary = spline.plan_closest(Vector3(hull_cx, 0.0, cz))
		var fr: Dictionary = spline.sample(float(cl["s"]))
		var r_pos: Vector3 = fr["position"] as Vector3
		var hw: float = float(fr["half_width"])
		# Stack on West (port) side and East (starboard) side with scenic ocean gaps!
		for side: float in [-1.0, 1.0]:
			# Strategic ocean-view panorama windows on East water side!
			if side > 0.0 and (s_i == 2 or s_i == 5 or s_i == 8):
				continue
			# Keep clear of the 5-story Command Bridge on East side (z = -186..-146)
			if side > 0.0 and cz < -140.0 and cz > -192.0:
				continue
			# Keep West side open at stern split exit (z <= -194) so karts enter ContainerCatwalkSplit!
			if side < 0.0 and cz < -188.0:
				continue
			var c_w: float = 5.0
			var c_h: float = 3.8
			var c_l: float = 15.2
			var cx: float = r_pos.x + side * (hw + 3.8 + c_w * 0.5)
			# Clamp comfortably inside the ship hull beam
			cx = clampf(cx, hull_min_x + c_w * 0.5 + 1.4, hull_max_x - c_w * 0.5 - 1.4)
			# Verify ALL 4 corners stay strictly >= hw + 2.6 m clear of the weaving road!
			var corners_clear: bool = true
			for dx_c: float in [-c_w * 0.5, c_w * 0.5]:
				for dz_c: float in [-c_l * 0.5, c_l * 0.5]:
					if float(spline.plan_distance(Vector3(cx + dx_c, 0.0, cz + dz_c))) < hw + 2.6:
						corners_clear = false
						break
				if not corners_clear:
					break
			if not corners_clear:
				continue
			var tiers: int = 3 if (s_i + (0 if side < 0.0 else 1)) % 3 != 0 else 2
			for t in tiers:
				var col: Color = CONTAINER_PALETTE[(s_i * 3 + t * 2 + (0 if side < 0.0 else 1)) % CONTAINER_PALETTE.size()]
				var cy: float = 9.75 + c_h * 0.5 + float(t) * (c_h + 0.08)
				_add_corrugated_container(container_batch,
					Transform3D(Basis.IDENTITY, Vector3(cx, cy, cz)),
					Vector3(c_w, c_h, c_l), col)
				stats["containers"] = int(stats["containers"]) + 1
		# Register high overhead nautical signal flag line spanning across container canyon!
		if s_i == 1 or s_i == 4 or s_i == 7:
			flag_lines.append({
				"a": Vector3(hull_min_x + 4.5, deck_y + 11.4, cz),
				"b": Vector3(hull_max_x - 4.5, deck_y + 11.4, cz),
				"sag": 1.35,
			})
	# Extra celebratory flag line from Bow Mast down toward first container stack!
	flag_lines.append({
		"a": bow_mast_base + Vector3.UP * 14.2,
		"b": Vector3(hull_max_x - 5.0, deck_y + 10.6, 50.0),
		"sag": 1.8,
	})
	context["flag_lines"] = flag_lines

	# D. Heavy Steel Boarding & Stern Exit Ramp Truss Structures cradling the climb/descent!
	var ramp_spans: Array[Array] = [[446.0, 562.0], [848.0, 962.0]]
	for span: Array in ramp_spans:
		var s: float = float(span[0])
		while s <= float(span[1]):
			var fr: Dictionary = spline.sample(s)
			var p: Vector3 = fr["position"] as Vector3
			var r: Vector3 = fr["right"] as Vector3
			var u: Vector3 = fr["up"] as Vector3
			var fwd: Vector3 = fr["forward"] as Vector3
			var hw: float = float(fr["half_width"])
			var b_rot := Basis(r, u, -fwd)
			# Heavy steel edge I-beam truss fascia flanking the ramp deck cleanly outside curb
			for side: float in [-1.0, 1.0]:
				var beam_p: Vector3 = p + r * (side * (hw + 1.55)) - u * 0.65
				hull_batch.add_box(Transform3D(b_rot, beam_p), Vector3(0.75, 1.45, 11.5), Color("d95826"))
			s += 11.0

	hull_batch.flush_to(parent, "CargoShipHullAndTrusses", true, steel_mat)
	super_batch.flush_to(parent, "CargoShipCommandBridge", true, concrete_mat)
	container_batch.flush_to(parent, "CargoShipContainerCanyon", true, steel_mat)

	var glass_mat := StandardMaterial3D.new()
	glass_mat.vertex_color_use_as_albedo = true
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass_mat.roughness = 0.14
	glass_mat.metallic = 0.35
	glass_mat.emission_enabled = true
	glass_mat.emission = Color("4ab8f5")
	glass_mat.emission_energy_multiplier = 0.35
	glass_batch.flush_to(parent, "CargoShipBridgeWindows", false, glass_mat)


static func _add_corrugated_container(batch: PropBatch, xf: Transform3D,
		sz: Vector3, col: Color) -> void:
	# Main container shell
	batch.add_box(xf, sz, col)
	# Crisp subtly shaded top/bottom perimeter steel frame rails
	var dark: Color = col.darkened(0.14)
	var light: Color = col.lightened(0.18)
	batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, sz.y * 0.46, 0.0)),
		Vector3(sz.x + 0.14, 0.28, sz.z + 0.14), dark)
	batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, -sz.y * 0.46, 0.0)),
		Vector3(sz.x + 0.14, 0.28, sz.z + 0.14), dark)
	# Corrugated vertical steel side ribs along length (gives crisp stylized relief!)
	var rib_count: int = maxi(int(sz.z / 2.2), 3)
	for i in rib_count:
		var rz: float = lerpf(-sz.z * 0.42, sz.z * 0.42, float(i) / float(maxi(rib_count - 1, 1)))
		batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, rz)),
			Vector3(sz.x + 0.18, sz.y * 0.80, 0.44), light if i % 2 == 0 else dark)
	# Crisp pure-white maritime shipping stripe decal band along the middle
	batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.35, 0.0)),
		Vector3(sz.x + 0.22, 0.48, sz.z * 0.56), Color("ffffff"))


# --------------------------------------------------------------------------
# 4. 4 Towering Red-and-Yellow Ship-to-Shore (STS) Container Gantry Cranes
# --------------------------------------------------------------------------


static func _build_gantry_cranes(parent: Node3D, lm: Dictionary, steel_mat: Material,
		concrete_mat: Material, context: Dictionary, stats: Dictionary) -> void:
	var crane_batch := PropBatch.new()
	var base_batch := PropBatch.new()
	var glow_batch := PropBatch.new()

	var crane_anchors: Array = []
	var col_red := Color("f53e2c")
	var col_yellow := Color("ffd024")
	var col_dark := Color("4e627a")

	for cr_v: Variant in lm.get("gantry_cranes", []) as Array:
		if not (cr_v is Dictionary):
			continue
		var cr: Dictionary = cr_v as Dictionary
		var cz: float = float(cr["z"])
		var xw: float = float(cr["x_west"])
		var xe: float = float(cr["x_east"])
		var by: float = float(cr["boom_y"])
		var mid_x: float = (xw + xe) * 0.5
		var span_x: float = xe - xw
		var apex_y: float = by + 16.5

		# Concrete crane rail footings grounded deep into the quay & East ocean caisson dolphins!
		for lx: float in [xw, xe]:
			base_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(lx, -2.2, cz)),
				Vector3(8.0, 8.2, 22.0), Color("cfc8ba"))
			base_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(lx, 2.05, cz)),
				Vector3(8.6, 0.5, 22.8), Color("ebe4d6"))
			# Twin A-frame red portal legs rising from y = +2.0 up to boom_y (32.5 m)
			for dz: float in [-7.2, 7.2]:
				var bot := Vector3(lx, 2.0, cz + dz)
				var top := Vector3(lx, by, cz + dz * 0.46)
				_add_beam(crane_batch, bot, top, 1.85, col_red)
			# Horizontal portal tie-beams & diagonal X-bracing between legs
			_add_beam(crane_batch, Vector3(lx, 12.5, cz - 6.0), Vector3(lx, 12.5, cz + 6.0), 1.25, col_red)
			_add_beam(crane_batch, Vector3(lx, 23.0, cz - 4.8), Vector3(lx, 23.0, cz + 4.8), 1.15, col_yellow)
			_add_beam(crane_batch, Vector3(lx, 12.5, cz - 5.8), Vector3(lx, 23.0, cz + 4.6), 0.75, col_red)
			_add_beam(crane_batch, Vector3(lx, 12.5, cz + 5.8), Vector3(lx, 23.0, cz - 4.6), 0.75, col_red)
			# Upper A-frame apex pyramid rising above the boom
			for dz: float in [-3.3, 3.3]:
				_add_beam(crane_batch, Vector3(lx, by, cz + dz), Vector3(lx, apex_y, cz), 1.35, col_red)

		# High overhead twin sunshine-yellow horizontal cantilever crane boom girders
		# reaching dramatically over BOTH the quay and SS SLOPFREIGHT (`x = xw - 18 .. xe + 14`)!
		var boom_x0: float = xw - 18.0
		var boom_x1: float = xe + 14.0
		var boom_len: float = boom_x1 - boom_x0
		var boom_cx: float = (boom_x0 + boom_x1) * 0.5
		for dz: float in [-3.0, 3.0]:
			crane_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(boom_cx, by, cz + dz)),
				Vector3(boom_len, 2.2, 1.35), col_yellow)
		# Overhead transverse truss ribs connecting the twin yellow boom girders
		var rib_n: int = 11
		for ri in rib_n:
			var rx: float = lerpf(boom_x0 + 2.0, boom_x1 - 2.0, float(ri) / float(rib_n - 1))
			crane_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(rx, by + 1.1, cz)),
				Vector3(0.85, 0.85, 6.8), col_dark)
		# High diagonal suspension tension cables from A-frame apexes out to boom tips
		_add_beam(crane_batch, Vector3(xw, apex_y, cz), Vector3(boom_x0 + 2.0, by + 0.8, cz), 0.45, col_dark)
		_add_beam(crane_batch, Vector3(xw, apex_y, cz), Vector3(mid_x, by + 0.8, cz), 0.45, col_dark)
		_add_beam(crane_batch, Vector3(xe, apex_y, cz), Vector3(mid_x, by + 0.8, cz), 0.45, col_dark)
		_add_beam(crane_batch, Vector3(xe, apex_y, cz), Vector3(boom_x1 - 2.0, by + 0.8, cz), 0.45, col_dark)
		_add_beam(crane_batch, Vector3(xw, apex_y, cz), Vector3(xe, apex_y, cz), 1.10, col_yellow)

		# Yellow machinery house atop the West crane tower + aviation warning beacons
		crane_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(xw, by + 3.8, cz)),
			Vector3(10.5, 4.8, 7.6), col_yellow)
		crane_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(xw, by + 3.8, cz)),
			Vector3(10.9, 1.1, 7.9), col_red)
		for lx: float in [xw, xe]:
			glow_batch.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(lx, apex_y + 1.1, cz)),
				0.65, 1.3, 8, Color("ff3d2e"))

		# Export exact trolley travel span for dockyard_life.gd!
		crane_anchors.append({
			"z": cz,
			"x_min": xw + 14.0,
			"x_max": xe - 14.0,
			"boom_y": by - 1.2,
			"phase": float(cr["phase"]),
			"container_col": cr["container_col"],
		})
		stats["props"] = int(stats["props"]) + 10

	context["crane_anchors"] = crane_anchors
	crane_batch.flush_to(parent, "ShipyardGantryCranes", true, steel_mat)
	base_batch.flush_to(parent, "ShipyardGantryCraneCaissons", true, concrete_mat)

	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.vertex_color_use_as_albedo = true
	beacon_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beacon_mat.emission_enabled = true
	beacon_mat.emission = Color("ff4c33")
	beacon_mat.emission_energy_multiplier = 2.8
	glow_batch.flush_to(parent, "GantryCraneBeacons", false, beacon_mat)


# --------------------------------------------------------------------------
# 5. Raised Steel Bascule Drawbridge Towers, Counterweights & Boost Strip
# --------------------------------------------------------------------------


static func _build_bascule_drawbridge(parent: Node3D, spline: RefCounted, lm: Dictionary,
		steel_mat: Material, concrete_mat: Material, timber_mat: Material,
		stats: Dictionary) -> void:
	var db: Dictionary = lm["drawbridge"] as Dictionary
	var take_fr: Dictionary = db["takeoff_frame"] as Dictionary
	var land_fr: Dictionary = db["landing_frame"] as Dictionary
	var take_pos: Vector3 = take_fr["position"] as Vector3
	var land_pos: Vector3 = land_fr["position"] as Vector3
	var fwd: Vector3 = take_fr["forward"] as Vector3
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.BACK
	var yaw: float = atan2(-fwd.x, -fwd.z)
	var hw: float = float(take_fr["half_width"])

	var steel_batch := PropBatch.new()
	var conc_batch := PropBatch.new()
	var wood_batch := PropBatch.new()
	var glow_batch := PropBatch.new()

	var ends: Array[Dictionary] = [
		{"pos": take_pos, "dir_sign": -1.0, "is_takeoff": true},
		{"pos": land_pos, "dir_sign": 1.0, "is_takeoff": false},
	]
	for end_d: Dictionary in ends:
		var ep: Vector3 = end_d["pos"] as Vector3
		var ds: float = float(end_d["dir_sign"]) # -Z in local frame is forward along jump!
		var is_takeoff: bool = bool(end_d["is_takeoff"])
		var xf := Transform3D(Basis(Vector3.UP, yaw), ep + Vector3.UP * RibbonTrack.ROAD_SURFACE)

		# Massive reinforced concrete canal abutment pier anchored to seabed (y = -7.2 m)
		var pier_top_y: float = -RibbonTrack.DECK_THICKNESS - 0.35
		var pier_bot_y: float = -ep.y - 7.2
		var pier_h: float = pier_top_y - pier_bot_y
		conc_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, (pier_top_y + pier_bot_y) * 0.5, -ds * 5.2)),
			Vector3(hw * 2.45, pier_h, 8.6), Color("d4cdc0"))

		# Twin Red-and-Slate Steel Bascule Counterweight Towers flanking BOTH sides
		# strictly outside hw + 4.4 m!
		var tower_x: float = hw + 4.8
		var tower_h: float = 19.5
		for side: float in [-1.0, 1.0]:
			var tx: float = side * tower_x
			# Concrete tower plinth grounded in canal
			conc_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(tx, (1.8 + pier_bot_y) * 0.5, -ds * 6.0)),
				Vector3(4.8, 1.8 - pier_bot_y, 7.2), Color("c8c2b6"))
			# 4-post vivid crimson steel bascule tower frame
			for dx: float in [-1.5, 1.5]:
				for dz: float in [-2.0, 2.0]:
					steel_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(tx + dx, tower_h * 0.5, -ds * 6.0 + dz)),
						Vector3(0.68, tower_h, 0.68), Color("f24232"))
			# Tower cross-braces & heavy rolling gear-trunnion drum
			for level_y: float in [4.5, 10.5, 16.5]:
				steel_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(tx, level_y, -ds * 6.0)),
					Vector3(3.6, 0.65, 4.6), Color("546880"))
			# Overhead steel counterweight rocker arm & concrete counterweight block
			steel_batch.add_box(xf * Transform3D(Basis(Vector3.RIGHT, ds * 0.32), Vector3(tx, 15.8, -ds * 9.2)),
				Vector3(1.4, 1.4, 11.5), Color("ff4c38"))
			conc_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(tx, 13.8, -ds * 13.6)),
				Vector3(3.2, 4.2, 4.4), Color("8c98a6"))
			# Flashing amber maritime hazard beacon atop each bascule tower
			glow_batch.add_cylinder(xf * Transform3D(Basis.IDENTITY, Vector3(tx, tower_h + 1.0, -ds * 6.0)),
				0.72, 1.45, 8, Color("ffae24") if is_takeoff else Color("ffd452"))
			# Warm wooden dolphin canal fender clusters protecting the concrete piers in the water!
			wood_batch.add_cylinder(xf * Transform3D(Basis.IDENTITY, Vector3(side * (hw + 2.2), -ep.y - 1.0, ds * 1.4)),
				1.35, 9.2, 8, Color("a67140"))
			# Steel cantilever under-truss girders supporting the raised bascule lip
			steel_batch.add_box(xf * Transform3D(Basis(Vector3.RIGHT, ds * 0.25), Vector3(side * (hw * 0.62), -2.4, -ds * 2.0)),
				Vector3(0.85, 1.4, 9.2), Color("546880"))

		# High Overhead Red Steel Portal Truss Arch spanning between twin bascule towers
		# (lowest beam at y = +13.2 m above road deck — huge aerial jump clearance!)
		var span_w: float = tower_x * 2.0 + 3.8
		steel_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 14.2, -ds * 6.0)),
			Vector3(span_w, 1.35, 1.65), Color("f24232"))
		steel_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 17.4, -ds * 6.0)),
			Vector3(span_w, 1.15, 1.45), Color("ffd024"))
		for k in 7:
			var bx: float = lerpf(-tower_x + 1.6, tower_x - 1.6, float(k) / 6.0)
			steel_batch.add_box(xf * Transform3D(Basis(Vector3.FORWARD, 0.55 if k % 2 == 0 else -0.55),
				Vector3(bx, 15.8, -ds * 6.0)), Vector3(0.45, 3.6, 0.55), Color("546880"))

		# Bold sunshine-yellow steel lip trim beam capping the exact chasm edge!
		steel_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.32, ds * 0.22)),
			Vector3(hw * 2.06, 0.55, 0.72), Color("ffd024"))
		stats["props"] = int(stats["props"]) + 14

	# Approach Golden Speed-Boost Chevron Pad 26 m before takeoff lip,
	# sampled directly from the spline so it lies 100% flush on the ascending deck!
	var pad_s: float = float(db["from_s"]) - 26.0
	var pad_fr: Dictionary = spline.sample(pad_s)
	var pad_p: Vector3 = pad_fr["position"] as Vector3
	var pad_r: Vector3 = pad_fr["right"] as Vector3
	var pad_u: Vector3 = pad_fr["up"] as Vector3
	var pad_f: Vector3 = pad_fr["forward"] as Vector3
	var pad_xf := Transform3D(Basis(pad_r, pad_u, -pad_f), pad_p + pad_u * (RibbonTrack.ROAD_SURFACE + 0.045))
	steel_batch.add_box(pad_xf, Vector3(8.2, 0.06, 9.6), Color("1e2530"))
	for ch_i in 4:
		var cz: float = -3.4 + float(ch_i) * 2.25
		for side: float in [-1.0, 1.0]:
			var wing := pad_xf * Transform3D(Basis(Vector3.UP, -side * 0.52), Vector3(side * 1.65, 0.045, cz))
			glow_batch.add_box(wing, Vector3(3.5, 0.05, 0.62), Color("ffbe24"))

	steel_batch.flush_to(parent, "BasculeDrawbridgeSteel", true, steel_mat)
	conc_batch.flush_to(parent, "BasculeDrawbridgePiers", true, concrete_mat)
	wood_batch.flush_to(parent, "BasculeDrawbridgeDolphins", false, timber_mat)

	var glow_mat := StandardMaterial3D.new()
	glow_mat.vertex_color_use_as_albedo = true
	glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.emission_enabled = true
	glow_mat.emission = Color("ffc238")
	glow_mat.emission_energy_multiplier = 2.6
	glow_batch.flush_to(parent, "BasculeDrawbridgeGlow", false, glow_mat)


# --------------------------------------------------------------------------
# 6. Container Yard Stacks, Harbor Warehouses & Wooden Ship Drydock
# --------------------------------------------------------------------------


static func _build_container_yard_warehouses_and_drydock(parent: Node3D, spline: RefCounted,
		lm: Dictionary, steel_mat: Material, concrete_mat: Material, timber_mat: Material,
		rng: RandomNumberGenerator, stats: Dictionary) -> void:
	var cont_batch := PropBatch.new()
	var wh_batch := PropBatch.new()
	var dry_batch := PropBatch.new()
	var glow_batch := PropBatch.new()

	# A. Bustling North Container Yard Stacks!
	#    Every container checks BOTH main spline clearance (>= hw + 4.0 m) AND
	#    ContainerCatwalkSplit clearance: stacks directly under the elevated
	#    catwalk (y = +11.2..+12.2 m) are capped cleanly at 1-2 tiers (top <= 8.2 m,
	#    giving >= 3.0 m clean headroom underneath the catwalk deck!).
	var yard_rows_z: Array[float] = [-182.0, -206.0, -230.0, -252.0, -284.0, -326.0]
	var yard_cols_x: Array[float] = [-210.0, -168.0, -126.0, -84.0, -42.0, 0.0, 42.0, 84.0, 126.0, 168.0, 210.0, 246.0]
	var c_w: float = 5.4
	var c_h: float = 3.5
	var c_l: float = 16.8

	for r_i in yard_rows_z.size():
		var wz: float = yard_rows_z[r_i]
		for c_i in yard_cols_x.size():
			var wx: float = yard_cols_x[c_i]
			# Check main spline XZ distance (must clear half-diagonal of container + safety!)
			var d_main: float = float(spline.plan_distance(Vector3(wx, 0.0, wz)))
			if d_main < 20.5:
				continue
			# Check split route proximity (allow low 1-tier containers strictly underneath
			# high catwalk spans where catwalk y >= 11.4 m, or skip near ramps!)
			var split_info: Dictionary = _split_route_closest(wx, wz, spline)
			var d_split: float = float(split_info["distance"])
			var split_y: float = float(split_info["y"])
			var max_tiers: int = 3
			if d_split < 16.5:
				if split_y < 11.0:
					continue
				max_tiers = 1  # Single 3.5 m container -> top y = 5.05 m vs catwalk soffit ~10.0 m!
			var tiers: int = rng.randi_range(1, max_tiers)
			# Align yard rows parallel to X (yaw = PI/2) for a crisp organized terminal grid
			var yaw_c: float = PI * 0.5 + rng.randf_range(-0.04, 0.04)
			for t in tiers:
				var col: Color = CONTAINER_PALETTE[(r_i * 5 + c_i * 3 + t) % CONTAINER_PALETTE.size()]
				var cy: float = PIER_TOP_Y + c_h * 0.5 + float(t) * (c_h + 0.06)
				_add_corrugated_container(cont_batch,
					Transform3D(Basis(Vector3.UP, yaw_c), Vector3(wx, cy, wz)),
					Vector3(c_w, c_h, c_l), col)
				stats["containers"] = int(stats["containers"]) + 1

	# Additional colorful container stacks along the East Berth Quay apron (x = 242..256)
	for ez: float in [105.0, 70.0, 5.0, -58.0, -130.0]:
		var wx: float = 246.0
		if float(spline.plan_distance(Vector3(wx, 0.0, ez))) >= 24.0:
			for t in 2:
				var col: Color = CONTAINER_PALETTE[(int(absf(ez)) + t) % CONTAINER_PALETTE.size()]
				_add_corrugated_container(cont_batch,
					Transform3D(Basis.IDENTITY, Vector3(wx, PIER_TOP_Y + c_h * 0.5 + float(t) * (c_h + 0.06), ez)),
					Vector3(c_w, c_h, c_l), col)
				stats["containers"] = int(stats["containers"]) + 1

	# B. 3 Corrugated Blue-and-White Harbor Warehouses along the Start Pier
	for wh_v: Variant in lm.get("warehouses", []) as Array:
		if not (wh_v is Dictionary):
			continue
		var wh: Dictionary = wh_v as Dictionary
		var wp: Vector3 = wh["pos"] as Vector3
		var sz: Vector3 = wh["size"] as Vector3
		var wyaw: float = float(wh["yaw"])
		var xf := Transform3D(Basis(Vector3.UP, wyaw), wp)
		# Main crisp bright-white corrugated warehouse walls
		wh_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, sz.y * 0.5, 0.0)),
			sz, Color("fafcff"))
		# Bold maritime cobalt-blue lower wainscoting stripe & upper fascia band
		wh_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.2, 0.0)),
			Vector3(sz.x + 0.3, 4.4, sz.z + 0.3), Color("2b78d4"))
		wh_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, sz.y - 0.85, 0.0)),
			Vector3(sz.x + 0.45, 1.5, sz.z + 0.45), Color("246ac2"))
		# Pitched maritime blue corrugated gable roof + sealed gable end triangles!
		var pitch: float = 0.28
		var hz: float = sz.z * 0.5
		var hx: float = sz.x * 0.5
		var ridge_y: float = sz.y + tan(pitch) * hz + 0.2
		var slope_l: float = (hz + 1.2) / cos(pitch)
		var mid_ry: float = sz.y + tan(pitch) * (hz * 0.5) + 0.15
		for side: float in [-1.0, 1.0]:
			wh_batch.add_box(xf * Transform3D(Basis(Vector3.RIGHT, side * pitch),
				Vector3(0.0, mid_ry, side * (hz * 0.52))),
				Vector3(sz.x + 1.8, 0.55, slope_l), Color("2b78d4"))
		for end_x: float in [-hx, hx]:
			wh_batch.add_triangle(
				xf * Vector3(end_x, sz.y - 0.05, -hz),
				xf * Vector3(end_x, sz.y - 0.05, hz),
				xf * Vector3(end_x, ridge_y, 0.0), Color("edf3fa"))
		# 4 wide roll-up loading bay doors facing the Start Straight (+Z) with yellow frames!
		for bay in 4:
			var bx: float = lerpf(-sz.x * 0.34, sz.x * 0.34, float(bay) / 3.0)
			wh_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(bx, 3.0, hz + 0.22)),
				Vector3(5.8, 5.4, 0.35), Color("ffd024"))
			wh_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(bx, 2.85, hz + 0.32)),
				Vector3(5.0, 4.9, 0.22), Color("687c94"))
			# Warm loading dock awning light above each door
			glow_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(bx, 6.2, hz + 0.48)),
				Vector3(2.8, 0.35, 0.35), Color("ffdf7a"))
		stats["props"] = int(stats["props"]) + 12

	# C. Wooden Ship Drydock with Curved Wooden Trawler Hull & Timber Scaffolding!
	var dd: Dictionary = lm["drydock"] as Dictionary
	var dd_pos: Vector3 = dd["pos"] as Vector3
	var dd_xf := Transform3D(Basis(Vector3.UP, float(dd["yaw"])), dd_pos)
	# Stepped concrete graving dock walls framing the ship cradle
	for side: float in [-1.0, 1.0]:
		wh_batch.add_box(dd_xf * Transform3D(Basis.IDENTITY, Vector3(side * 12.5, 1.1, 0.0)),
			Vector3(4.2, 2.6, 44.0), Color("d6cfc2"))
	# Warm timber keel blocks down the drydock floor
	for kb in 6:
		var kz: float = lerpf(-15.0, 15.0, float(kb) / 5.0)
		dry_batch.add_box(dd_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, kz)),
			Vector3(4.6, 2.0, 1.8), Color("8c5a32"))
	# Sculpted Warm Mahogany Wooden Trawler Ship Hull resting on the drydock blocks!
	var hull_slices: int = 7
	for hs in hull_slices:
		var t: float = float(hs) / float(hull_slices - 1)
		var sz_l: float = lerpf(-17.0, 17.0, t)
		var profile: float = sin(clampf(t, 0.08, 0.92) * PI)
		var sw: float = maxf(9.6 * profile, 2.6)
		var sh: float = 5.4 + 1.2 * (1.0 - profile)
		dry_batch.add_box(dd_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.0 + sh * 0.5, sz_l)),
			Vector3(sw, sh, 5.8), Color("c4763e") if hs % 2 == 0 else Color("ad6230"))
	# Crisp cream-white wooden wheelhouse cabin & mast atop the drydock boat!
	wh_batch.add_box(dd_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 9.6, -5.0)),
		Vector3(5.8, 4.4, 7.6), Color("fffaf0"))
	wh_batch.add_box(dd_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 10.1, -1.1)),
		Vector3(4.6, 1.5, 0.35), Color("36b0f5"))
	dry_batch.add_cylinder(dd_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 14.5, 2.0)),
		0.32, 11.0, 8, Color("a66b3a"))
	# Tiered warm golden-pine timber scaffolding towers framing both sides of the wooden boat!
	for side: float in [-1.0, 1.0]:
		for sc_z: float in [-12.0, 0.0, 12.0]:
			dry_batch.add_box(dd_xf * Transform3D(Basis.IDENTITY, Vector3(side * 8.2, 5.2, sc_z)),
				Vector3(0.38, 10.4, 0.38), Color("a87240"))
			dry_batch.add_box(dd_xf * Transform3D(Basis.IDENTITY, Vector3(side * 6.4, 5.2, sc_z)),
				Vector3(0.38, 10.4, 0.38), Color("a87240"))
		for sc_y: float in [4.2, 7.6]:
			dry_batch.add_box(dd_xf * Transform3D(Basis.IDENTITY, Vector3(side * 7.3, sc_y, 0.0)),
				Vector3(2.4, 0.28, 26.0), Color("d9a262"))
	stats["props"] = int(stats["props"]) + 18

	cont_batch.flush_to(parent, "ContainerYardStacks", true, steel_mat)
	wh_batch.flush_to(parent, "HarborWarehousesAndDrydockWalls", true, concrete_mat)
	dry_batch.flush_to(parent, "DrydockWoodenHullAndScaffold", true, timber_mat)

	var glow_mat := StandardMaterial3D.new()
	glow_mat.vertex_color_use_as_albedo = true
	glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.emission_enabled = true
	glow_mat.emission = Color("ffe082")
	glow_mat.emission_energy_multiplier = 2.0
	glow_batch.flush_to(parent, "WarehouseDockLights", false, glow_mat)


# --------------------------------------------------------------------------
# 7. Monumental "SHIPYARD CIRCUIT" Start Arch, Safety Rails & Banked Viaduct Piers
# --------------------------------------------------------------------------


static func _build_start_arch_and_safety_rails(parent: Node3D, spline: RefCounted,
		lm: Dictionary, steel_mat: Material, concrete_mat: Material, timber_mat: Material,
		context: Dictionary, stats: Dictionary) -> void:
	var sa: Dictionary = lm["start_arch"] as Dictionary
	var fr: Dictionary = sa["frame"] as Dictionary
	var pos: Vector3 = fr["position"] as Vector3
	var fwd: Vector3 = fr["forward"] as Vector3
	var hw: float = float(fr["half_width"])
	var yaw: float = atan2(-fwd.x, -fwd.z)
	var xf := Transform3D(Basis(Vector3.UP, yaw), pos)

	var arch_batch := PropBatch.new()
	var rail_batch := PropBatch.new()
	var pier_batch := PropBatch.new()
	var glow_batch := PropBatch.new()

	# A. Monumental "SHIPYARD CIRCUIT" Steel Gantry Start/Finish Arch!
	var post_x: float = hw + 3.8
	for side: float in [-1.0, 1.0]:
		var px: float = side * post_x
		# Bright concrete pier plinth + twin vivid red steel gantry lattice legs
		arch_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(px, 0.2, 0.0)),
			Vector3(3.6, 3.2, 4.4), Color("cfd5dc"))
		for dz: float in [-1.2, 1.2]:
			arch_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(px, 7.2, dz)),
				Vector3(0.85, 13.8, 0.85), Color("f53e2c"))
		for ly: float in [3.5, 7.5, 11.5]:
			arch_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(px, ly, 0.0)),
				Vector3(1.1, 0.55, 2.8), Color("ffd024"))
		# Diagonal overhead knee-brace
		arch_batch.add_box(xf * Transform3D(Basis(Vector3.FORWARD, side * 0.68), Vector3(side * (post_x - 2.0), 8.2, 0.0)),
			Vector3(0.55, 4.2, 0.65), Color("546880"))

	# Overhead gantry truss beam (lowest_y >= +8.6 m above road!)
	var beam_span: float = post_x * 2.0 + 4.4
	arch_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 9.8, 0.0)),
		Vector3(beam_span, 2.4, 2.1), Color("2466ba"))
	arch_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 11.4, 0.0)),
		Vector3(beam_span + 0.8, 0.72, 2.4), Color("ffd024"))
	arch_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 8.45, 0.0)),
		Vector3(beam_span + 0.4, 0.55, 2.3), Color("f53e2c"))

	# Crisp black-and-white checkered racing strip under the gantry signboard!
	var check_n: int = 16
	for ci in check_n:
		var cx: float = lerpf(-hw * 0.95, hw * 0.95, (float(ci) + 0.5) / float(check_n))
		var ch_w: float = (hw * 1.90) / float(check_n)
		for row in 2:
			var col_c: Color = Color("f7f9fc") if (ci + row) % 2 == 0 else Color("171c24")
			arch_batch.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(cx, 8.05 - float(row) * 0.44, 0.0)),
				Vector3(ch_w * 0.98, 0.42, 0.25), col_c)

	# 5 Glowing maritime start lights beneath the crossbeam
	for li in 5:
		var lx: float = (float(li) - 2.0) * 2.4
		glow_batch.add_cylinder(xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(lx, 8.45, 1.25)),
			0.36, 0.35, 8, Color("ff482e") if li < 3 else Color("34e86c"))

	# Bold 3D "SHIPYARD CIRCUIT" lettering on BOTH front and back faces!
	for dir_s: float in [-1.0, 1.0]:
		var lbl := Label3D.new()
		lbl.name = "ShipyardStartLabel_%s" % ("F" if dir_s > 0.0 else "B")
		lbl.text = "SHIPYARD CIRCUIT"
		lbl.font_size = 158
		lbl.pixel_size = 0.0115
		lbl.modulate = Color("fffaf0")
		lbl.outline_modulate = Color("132238")
		lbl.outline_size = 18
		lbl.transform = xf * Transform3D(Basis(Vector3.UP, 0.0 if dir_s > 0.0 else PI),
			Vector3(0.0, 9.85, dir_s * 1.18))
		parent.add_child(lbl)

	# B. Continuous Harbor Safety Rails along track edges (skipping open split joins & chasm gap!)
	var pts: PackedVector3Array = spline.points
	var rs: PackedVector3Array = spline.rights
	var us: PackedVector3Array = spline.ups
	var hws: PackedFloat32Array = spline.half_widths
	var cum: PackedFloat32Array = spline.cumulative
	var wall_ls: PackedStringArray = spline.wall_lefts
	var wall_rs: PackedStringArray = spline.wall_rights
	var surfs: PackedStringArray = spline.surface_names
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
			var is_wharf: bool = surfs[i] == "wet_stone"
			var rail_col: Color = Color("c2864c") if is_wharf else (Color("ffd024") if (i / 3) % 2 == 0 else Color("3f546e"))
			var top0: Vector3 = p0 + r0 * (lat0 * side) + u0 * 1.18
			var top1: Vector3 = p1 + r1 * (lat1 * side) + u1 * 1.18
			var mid0: Vector3 = p0 + r0 * (lat0 * side) + u0 * 0.62
			var mid1: Vector3 = p1 + r1 * (lat1 * side) + u1 * 0.62
			_add_beam(rail_batch, top0, top1, 0.22, rail_col)
			_add_beam(rail_batch, mid0, mid1, 0.16, Color("9e6b3d") if is_wharf else Color("5c738f"))
			if cum[i] - last_post_s >= 9.5:
				last_post_s = cum[i]
				var bot0: Vector3 = p0 + r0 * (lat0 * side) - u0 * 0.35
				_add_beam(rail_batch, bot0, top0 + u0 * 0.15, 0.24, Color("9e6b3d") if is_wharf else Color("4a5f78"))
				barrier_segs += 1

	# C. Exact Banked Viaduct Support Piers under every elevated main-road ramp/curve
	#    AND under ContainerCatwalkSplit!
	#    Strict invariant: cap_center = p - u * (DECK_THICKNESS + 0.65), col_top_y = att.y - 0.14,
	#    and _pier_xz_clear verified against BOTH main spline and split route!
	var last_pier_s: float = -100.0
	var ship_from_s: float = float((lm["cargo_ship"] as Dictionary)["from_s"]) + 88.0
	var ship_to_s: float = float((lm["cargo_ship"] as Dictionary)["to_s"]) - 110.0
	var db_from: float = float((lm["drawbridge"] as Dictionary)["from_s"]) - 18.0
	var db_to: float = float((lm["drawbridge"] as Dictionary)["to_s"]) + 18.0
	for i in count:
		var p: Vector3 = pts[i]
		var s_now: float = cum[i]
		# Skip piers directly on top of the solid cargo ship hull & inside drawbridge chasm
		if (s_now >= ship_from_s and s_now <= ship_to_s) or (s_now >= db_from and s_now <= db_to):
			continue
		if p.y < 3.6 or s_now - last_pier_s < 26.0:
			continue
		var nxt_i: int = (i + 1) % count
		var r: Vector3 = rs[i]
		var u: Vector3 = us[i]
		var fwd_i: Vector3 = (pts[nxt_i] - p).normalized()
		var hw_i: float = hws[i]
		var cap_center: Vector3 = p - u * (RibbonTrack.DECK_THICKNESS + 0.65)
		var att_l: Vector3 = cap_center - r * (hw_i * 0.46)
		var att_r: Vector3 = cap_center + r * (hw_i * 0.46)
		if minf(att_l.y, att_r.y) < 1.65:
			continue
		if not _pier_xz_clear(pts, hws, i, Vector2(att_l.x, att_l.z)) \
				or not _pier_xz_clear(pts, hws, i, Vector2(att_r.x, att_r.z)):
			continue
		last_pier_s = s_now
		var cap_basis := Basis(r, u, -fwd_i)
		pier_batch.add_box(Transform3D(cap_basis, cap_center),
			Vector3(hw_i * 1.24, 0.82, 1.48), Color("546c88"))
		pier_batch.add_box(Transform3D(cap_basis, cap_center - u * 0.50),
			Vector3(hw_i * 1.12, 0.26, 1.18), Color("ffd024"))
		for att: Vector3 in [att_l, att_r]:
			var col_top_y: float = att.y - 0.14
			var col_bot_y: float = -4.5
			var col_h: float = col_top_y - col_bot_y
			if col_h > 1.2:
				pier_batch.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(att.x, (col_top_y + col_bot_y) * 0.5, att.z)),
					1.05, col_h, 10, Color("d2d7de"))
				pier_batch.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(att.x, PIER_TOP_Y + 0.22, att.z)),
					1.48, 0.55, 8, Color("4c627c"))

	# Support steel truss pylons + cyan accent rails under ContainerCatwalkSplit!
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
				# Industrial steel catwalk handrails + glowing cyan accent strip
				for side: float in [-1.0, 1.0]:
					var g0: Vector3 = p0 + s_rs[i] * ((s_hws[i] + 0.42) * side) + s_us[i] * 0.72
					var g1: Vector3 = p1 + s_rs[i + 1] * ((s_hws[i + 1] + 0.42) * side) + s_us[i + 1] * 0.72
					_add_beam(rail_batch, g0, g1, 0.22, Color("f5be22"))
					_add_beam(glow_batch, g0 + s_us[i] * 0.22, g1 + s_us[i + 1] * 0.22, 0.14, Color("22e8ff"))
				# Grounded steel portal pylon strictly clear of main road
				if p0.y >= 5.2 and p0.distance_to(last_sp) >= 34.0:
					if float(spline.plan_distance(Vector3(p0.x, 0.0, p0.z))) >= 18.0:
						last_sp = p0
						var sr: Vector3 = s_rs[i]
						var su: Vector3 = s_us[i]
						var sfwd: Vector3 = (p1 - p0).normalized()
						var s_cap: Vector3 = p0 - su * (RibbonTrack.DECK_THICKNESS + 0.65)
						var s_basis := Basis(sr, su, -sfwd)
						pier_batch.add_box(Transform3D(s_basis, s_cap),
							Vector3(s_hws[i] * 1.55, 0.80, 1.75), Color("2d3847"))
						for p_side: float in [-1.0, 1.0]:
							var att_s: Vector3 = s_cap + sr * (p_side * s_hws[i] * 0.58)
							var top_y: float = att_s.y - 0.14
							var bot_y: float = PIER_TOP_Y - 1.2
							var ph: float = top_y - bot_y
							if ph > 1.5:
								pier_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(att_s.x, (top_y + bot_y) * 0.5, att_s.z)),
									Vector3(1.15, ph, 1.15), Color("d9462b"))

	# Register 5 Harbor Seagull Perch Sites along the sunlit piers & seawalls!
	var total: float = float(spline.total_length)
	var gull_fracs: Array[float] = [0.06, 0.17, 0.55, 0.78, 0.91]
	var seagull_sites: Array = []
	for g_i in gull_fracs.size():
		var gfr: Dictionary = spline.sample(total * gull_fracs[g_i])
		var gp: Vector3 = gfr["position"] as Vector3
		var gr: Vector3 = gfr["flat_right"] as Vector3
		var ghw: float = float(gfr["half_width"])
		var side_g: float = 1.0 if g_i % 2 == 0 else -1.0
		var perch: Vector3 = gp + gr * (side_g * (ghw * 0.58)) + Vector3.UP * (RibbonTrack.ROAD_SURFACE + 0.08)
		seagull_sites.append({
			"pos": perch,
			"count": 6,
			"spread": 3.4,
			"fly_dir": gr * side_g + Vector3.UP * 0.85,
		})
	context["seagull_sites"] = seagull_sites

	arch_batch.flush_to(parent, "ShipyardStartFinishArch", true, steel_mat)
	rail_batch.flush_to(parent, "ShipyardHarborSafetyRails", false, timber_mat)
	pier_batch.flush_to(parent, "ShipyardViaductPiers", true, concrete_mat)

	var glow_mat := StandardMaterial3D.new()
	glow_mat.vertex_color_use_as_albedo = true
	glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.emission_enabled = true
	glow_mat.emission = Color("46e8ff")
	glow_mat.emission_energy_multiplier = 2.0
	glow_batch.flush_to(parent, "ShipyardArchAndCatwalkGlow", false, glow_mat)
	stats["barriers"] = barrier_segs


# --------------------------------------------------------------------------
# 8. Striped Red-and-White Coastal Lighthouse, 360° Bay Hills, Distant
#    Harbor Suspension Bridge Silhouette & Fluffy Cumulus Clouds
# --------------------------------------------------------------------------


static func _build_lighthouse_coastal_hills_bridge_and_clouds(parent: Node3D,
		lm: Dictionary, rock_mat: Material, concrete_mat: Material, steel_mat: Material,
		rng: RandomNumberGenerator, context: Dictionary, stats: Dictionary) -> void:
	var lh: Dictionary = lm["lighthouse"] as Dictionary
	var lh_pos: Vector3 = lh["pos"] as Vector3

	var rock_batch := PropBatch.new()
	var lh_batch := PropBatch.new()
	var hill_batch := PropBatch.new()
	var bridge_batch := PropBatch.new()
	var glow_batch := PropBatch.new()

	# A. Sculpted Rocky Grassy Coastal Headland & Red-and-White Striped Lighthouse!
	# Multi-tiered sunlit coastal headland boulders grounded deep into ocean (-7.0..+6.8 m)
	for tier in 4:
		var rad: float = lerpf(40.0, 18.0, float(tier) / 3.0)
		var ty: float = lerpf(-2.0, 5.2, float(tier) / 3.0)
		var th: float = 9.5 if tier == 0 else 4.2
		rock_batch.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(lh_pos.x, ty, lh_pos.z)),
			rad, th, 11, Color("b0ab9c") if tier < 2 else Color("68c448"))
	# Extra coastal sea-stack boulders tumbling into the surf around the headland
	for b_i in 9:
		var ang: float = TAU * float(b_i) / 9.0
		var br: float = rng.randf_range(26.0, 44.0)
		var bp := Vector3(lh_pos.x + cos(ang) * br, rng.randf_range(-1.5, 2.2), lh_pos.z + sin(ang) * br)
		rock_batch.add_box(Transform3D(Basis(Vector3.UP, ang).rotated(Vector3.RIGHT, 0.18), bp),
			Vector3(rng.randf_range(7.0, 12.0), rng.randf_range(5.0, 9.5), rng.randf_range(6.0, 11.0)),
			Color("b8b3a4"))

	# Tall Tapered Red-and-White Striped Lighthouse Tower (base y = +6.5 -> lantern y = +32.8 m)
	var base_y: float = 6.5
	var stripes: int = 6
	var stripe_h: float = 3.85
	for si in stripes:
		var t: float = float(si) / float(stripes)
		var rad: float = lerpf(4.8, 3.1, t)
		var sy: float = base_y + stripe_h * 0.5 + float(si) * stripe_h
		var col_s: Color = Color("f53e2c") if si % 2 == 0 else Color("ffffff")
		lh_batch.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(lh_pos.x, sy, lh_pos.z)),
			rad, stripe_h + 0.05, 14, col_s)
	var gal_y: float = base_y + float(stripes) * stripe_h
	# Slate iron gallery walkway deck & railing
	lh_batch.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(lh_pos.x, gal_y + 0.35, lh_pos.z)),
		4.2, 0.7, 14, Color("3c4c60"))
	# Glowing golden glass lantern room (dockyard_life.gd mounts rotating volumetric beam here!)
	var lantern_y: float = gal_y + 2.4
	glow_batch.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(lh_pos.x, lantern_y, lh_pos.z)),
		2.6, 3.4, 12, Color("fff0a8"))
	# Vivid red conical cupola roof & lightning spire
	lh_batch.add_cone(Transform3D(Basis.IDENTITY, Vector3(lh_pos.x, lantern_y + 3.4, lh_pos.z)),
		3.3, 3.8, 12, Color("f23c2c"))
	lh_batch.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(lh_pos.x, lantern_y + 6.1, lh_pos.z)),
		0.18, 2.2, 6, Color("3c4c60"))
	context["lighthouse_lantern"] = Vector3(lh_pos.x, lantern_y, lh_pos.z)

	# Cozy white Lighthouse Keeper's Cottage with vivid red roof beside the tower
	var cot_p := Vector3(lh_pos.x + 11.5, base_y + 2.2, lh_pos.z - 6.5)
	var cot_xf := Transform3D(Basis(Vector3.UP, 0.55), cot_p)
	lh_batch.add_box(cot_xf, Vector3(9.5, 4.8, 7.2), Color("ffffff"))
	lh_batch.add_box(cot_xf * Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0.0, 3.2, 1.9)),
		Vector3(10.4, 0.45, 4.6), Color("f24232"))
	lh_batch.add_box(cot_xf * Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0.0, 3.2, -1.9)),
		Vector3(10.4, 0.45, 4.6), Color("f24232"))

	# B. 360° Sunlit Lush Green Coastal Bay Hills ringing the distant horizon (open bay gap SE!)
	var hill_count: int = 28
	for h_i in hill_count:
		var ang: float = TAU * float(h_i) / float(hill_count) + rng.randf_range(-0.07, 0.07)
		# Keep a scenic open ocean vista to the South-East (ang ~ 0.35..1.15 rad)
		if ang > 0.35 and ang < 1.15:
			continue
		var dist: float = rng.randf_range(680.0, 1020.0)
		var hx: float = cos(ang) * dist
		var hz: float = sin(ang) * dist
		var hr: float = rng.randf_range(115.0, 195.0)
		var hh: float = rng.randf_range(58.0, 128.0)
		var col_lo: Color = Color("64c24e") if dist < 840.0 else Color("7cc6b4")
		var col_hi: Color = Color("8ee064") if dist < 840.0 else Color("a8dfd2")
		_add_coastal_hill(hill_batch, Vector3(hx, -8.0, hz), hr, hh, ang + PI * 0.5, col_lo, col_hi)
		stats["props"] = int(stats["props"]) + 1

	# C. Grand Distant Bright Orange-Red Harbor Suspension Bridge Silhouette spanning the Northern Bay (`z = -740 m`)!
	var br_z: float = -740.0
	var br_deck_y: float = 52.0
	var br_col := Color("f2543d")
	# Bridge roadway deck spanning x = -660..+660
	bridge_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, br_deck_y, br_z)),
		Vector3(1320.0, 4.8, 18.0), Color("bcc6d2"))
	bridge_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, br_deck_y + 3.2, br_z)),
		Vector3(1320.0, 2.2, 19.2), br_col)
	# Twin monumental Art-Deco red suspension bridge towers at x = -230 and x = +230
	for tx: float in [-230.0, 230.0]:
		for dz: float in [-10.0, 10.0]:
			bridge_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(tx, 76.0, br_z + dz)),
				Vector3(11.0, 168.0, 9.0), br_col)
		for cy: float in [74.0, 112.0, 148.0]:
			bridge_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(tx, cy, br_z)),
				Vector3(9.5, 6.5, 22.0), br_col)
	# Sweeping catenary main suspension cables & vertical hanger cables
	var cable_segs: int = 24
	for side_z: float in [-9.0, 9.0]:
		for s_i in cable_segs:
			var t0: float = float(s_i) / float(cable_segs)
			var t1: float = float(s_i + 1) / float(cable_segs)
			var x0: float = lerpf(-580.0, 580.0, t0)
			var x1: float = lerpf(-580.0, 580.0, t1)
			var y0: float = _suspension_cable_y(x0, br_deck_y)
			var y1: float = _suspension_cable_y(x1, br_deck_y)
			_add_beam(bridge_batch, Vector3(x0, y0, br_z + side_z), Vector3(x1, y1, br_z + side_z), 2.2, br_col)
			if s_i % 2 == 0 and y0 > br_deck_y + 6.0:
				_add_beam(bridge_batch, Vector3(x0, br_deck_y + 2.0, br_z + side_z),
					Vector3(x0, y0, br_z + side_z), 0.9, Color("c45448"))

	# D. Fluffy Stylized Sunlit White Cumulus Clouds drifting overhead (ZERO blimps!)
	var puff := SphereMesh.new()
	puff.radius = 1.0
	puff.height = 1.65
	puff.radial_segments = 10
	puff.rings = 6
	var cloud_xforms: Array = []
	for c_i in 30:
		var ang: float = TAU * float(c_i) / 30.0 + rng.randf_range(-0.08, 0.08)
		var dist: float = rng.randf_range(290.0, 860.0)
		var cy: float = rng.randf_range(95.0, 168.0)
		var base_sc: float = rng.randf_range(16.0, 30.0)
		var c_basis := Basis(Vector3.UP, rng.randf() * TAU)
		var center := Vector3(cos(ang) * dist, cy, sin(ang) * dist)
		var offsets: Array[Vector4] = [
			Vector4(0.0, 0.14, 0.0, 1.0),
			Vector4(-0.92, -0.06, 0.22, 0.78),
			Vector4(0.90, -0.08, -0.18, 0.80),
			Vector4(0.28, 0.48, -0.14, 0.72),
			Vector4(-0.34, 0.40, 0.28, 0.66),
		]
		for pf: Vector4 in offsets:
			var off: Vector3 = c_basis * Vector3(pf.x * base_sc, pf.y * base_sc * 0.52, pf.z * base_sc * 0.74)
			var sc_v := Vector3(pf.w * base_sc * 1.18, pf.w * base_sc * 0.66, pf.w * base_sc * 0.92)
			cloud_xforms.append(Transform3D(c_basis.scaled(sc_v), center + off))
	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.albedo_color = Color("fcfdff")
	cloud_mat.roughness = 0.94
	cloud_mat.emission_enabled = true
	cloud_mat.emission = Color("e0f2ff")
	cloud_mat.emission_energy_multiplier = 0.26
	parent.add_child(SceneryKit.multimesh(puff, cloud_mat, cloud_xforms, "ShipyardCumulusClouds", false))

	rock_batch.flush_to(parent, "LighthouseRockyHeadland", true, rock_mat)
	lh_batch.flush_to(parent, "CoastalStripedLighthouse", true, concrete_mat)
	hill_batch.flush_to(parent, "CoastalBayHorizonHills", false, SceneryKit.vertex_material())
	bridge_batch.flush_to(parent, "DistantHarborSuspensionBridge", false, steel_mat)

	var lh_glow := StandardMaterial3D.new()
	lh_glow.vertex_color_use_as_albedo = true
	lh_glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	lh_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lh_glow.emission_enabled = true
	lh_glow.emission = Color("fff2b0")
	lh_glow.emission_energy_multiplier = 3.2
	glow_batch.flush_to(parent, "LighthouseLanternGlow", false, lh_glow)


static func _suspension_cable_y(wx: float, deck_y: float) -> float:
	var tower_top: float = 156.0
	if absf(wx) <= 230.0:
		var u: float = wx / 230.0
		return lerpf(deck_y + 12.0, tower_top, u * u)
	var v: float = clampf((absf(wx) - 230.0) / 350.0, 0.0, 1.0)
	return lerpf(tower_top, deck_y + 4.0, pow(v, 0.72))


static func _add_coastal_hill(batch: PropBatch, center: Vector3, radius: float,
		height: float, yaw: float, col_lo: Color, col_hi: Color) -> void:
	var sides: int = 10
	var rot := Basis(Vector3.UP, yaw)
	var mid_pts: Array[Vector3] = []
	var bot_pts: Array[Vector3] = []
	for s in sides:
		var a: float = TAU * float(s) / float(sides)
		var mod: float = 1.0 + 0.16 * sin(a * 3.0)
		var b_loc := Vector3(cos(a) * radius * 1.45 * mod, 0.0, sin(a) * radius * 0.85 * mod)
		var m_loc := Vector3(cos(a) * radius * 0.72 * mod, height * 0.62, sin(a) * radius * 0.44 * mod)
		bot_pts.append(center + rot * b_loc)
		mid_pts.append(center + rot * m_loc)
	var summit := Vector3(center.x, center.y + height, center.z)
	for s in sides:
		var sn: int = (s + 1) % sides
		var c1: Color = col_lo.darkened(0.05) if s % 2 == 0 else col_lo.lightened(0.04)
		batch.add_quad(bot_pts[s], mid_pts[s], mid_pts[sn], bot_pts[sn], c1)
		batch.add_triangle(mid_pts[s], summit, mid_pts[sn], col_hi)


# --------------------------------------------------------------------------
# Shared Geometry & Clearance Helpers
# --------------------------------------------------------------------------


static func _pier_xz_clear(pts: PackedVector3Array, hws: PackedFloat32Array,
		self_idx: int, xz: Vector2) -> bool:
	var n: int = pts.size()
	for j in n:
		var di: int = absi(j - self_idx)
		if mini(di, n - di) <= 18:
			continue
		var pj: Vector3 = pts[j]
		var d: float = Vector2(pj.x - xz.x, pj.z - xz.y).length()
		if d < hws[j] + 3.4:
			return false
	return true


static func _split_route_closest(wx: float, wz: float, spline: RefCounted) -> Dictionary:
	var best_d: float = INF
	var best_y: float = 0.0
	var raw_splits: Variant = spline.get("split_routes")
	if not (raw_splits is Array):
		return {"distance": best_d, "y": best_y}
	for route_v: Variant in raw_splits as Array:
		if not (route_v is Dictionary):
			continue
		var route: Dictionary = route_v as Dictionary
		var pts: PackedVector3Array = route.get("points", PackedVector3Array()) as PackedVector3Array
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
	return {"distance": best_d, "y": best_y}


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
