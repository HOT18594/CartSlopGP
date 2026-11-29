extends RefCounted
## Monumental 360-degree enclosed mega-stadium architecture for STADIUM CIRCUIT.
##
## Builds every static structural landmark matching the locked concept art:
##   * Sculpted striped mowed-turf infield + concrete outer stadium apron
##   * Continuous 360° two-tier stepped concrete grandstands + sealed outer facade
##   * Continuous 360° glowing tier-divider LED fascia ribbon board
##   * Exposed navy & white structural steel roof trusses + cantilevered canopies
##   * 16 arched illuminated lower-concourse entry vomitory tunnels
##   * Cantilevered glass VIP press boxes & luxury broadcast suites
##   * 4 towering corner floodlight banks + 2 cantilevered Mega-Jumbotrons
##   * 2-story Pit Lane Garage Complex, Timing Tower & Team Paddock
##   * Monumental "STADIUM CIRCUIT" curved Start/Finish Arch + checkered strip
##   * Translucent glowing cyan curved outer energy-barrier walls + viaduct piers
##   * Fluffy stylized sunlit cumulus clouds floating high in the azure sky
##
## Clearance policy: purely decorative geometry carries no StaticBody3D because
## RibbonBarriers already owns the continuous smooth track wall; structural
## colliders (pit complex) sit >= 24 m from every spline centerline.

const PropBatch := preload("res://scripts/minigames/scenery/prop_batch.gd")
const SceneryKit := preload("res://scripts/minigames/scenery/scenery_kit.gd")
const AaaMaterials := preload("res://scripts/minigames/scenery/aaa_materials.gd")
const StadiumCourse := preload("res://scripts/minigames/maps/stadium/stadium_course.gd")
const CollisionLayers := preload("res://scripts/systems/collision_layers.gd")
const KenneyTiles := preload("res://scripts/minigames/tiles/kenney_tiles.gd")
const RibbonTrack := preload("res://scripts/minigames/tiles/ribbon_track.gd")

const TITLE_FONT_PATH: String = "res://assets/ui/fonts/LuckiestGuy-Regular.ttf"

## Stadium architectural colour palette (vibrant bright sunny championship feel)
const COL_CONCRETE_LIGHT: Color = Color("dce4ef")
const COL_CONCRETE_MID: Color = Color("bcc7d6")
const COL_CONCRETE_DARK: Color = Color("7b879c")
const COL_NAVY_STEEL: Color = Color("1f2c48")
const COL_NAVY_MID: Color = Color("2d3e63")
const COL_WHITE_STEEL: Color = Color("f2f6fc")
const COL_CANOPY_TOP: Color = Color("e8eef8")
const COL_CANOPY_UNDER: Color = Color("cdd8ea")
const COL_GOLD_TRIM: Color = Color("ffcb36")
const COL_CYAN_GLOW: Color = Color("22e0ff")
const COL_VIP_GLASS: Color = Color("5ec8f0")
const COL_VOMITORY_GLOW: Color = Color("ffbc48")

const BOWL_SEGMENTS: int = 96


## Builds the full mega-stadium arena under `holder` and returns an arena context
## dictionary for `StadiumLife` (anchors, crowd seats, pennants, stats).
static func build(holder: Node3D, spline: RefCounted) -> Dictionary:
	var stats: Dictionary = {
		"objects": 0,
		"draws": 0,
		"barriers": 0,
		"stands": BOWL_SEGMENTS * 2,
		"pit": 8,
		"paddock": 6,
		"trees": 0,
		"lights": 4,
		"signage": 3,
		"flags": 64,
		"tyres": 0,
		"fences": 0,
		"marshals": 0,
		"cameras": 4,
		"lap": float(spline.get("total_length")),
		"elevation": 18.6,
	}

	var context: Dictionary = {
		"stats": stats,
		"floodlight_anchors": [],
		"pennant_anchors": [],
		"crowd_transforms": [],
		"crowd_colors": [],
		"arch_pos": Vector3.ZERO,
		"arch_fwd": Vector3.RIGHT,
		"arch_right": Vector3.BACK,
		"skywalk_landing": Vector3(-106.0, 13.8, -138.0),
		"nitro_exit": Vector3(-168.0, 1.8, 138.0),
	}

	_build_ground(holder, spline)
	_build_stadium_bowl(holder, context)
	_build_vip_suites(holder)
	_build_towers_and_jumbotrons(holder, context)
	_build_pit_complex(holder, stats)
	_build_start_arch(holder, spline, context)
	_build_energy_barriers_and_piers(holder, spline, stats)
	_build_trackside_sponsor_and_tires(holder, spline, stats)
	_build_clouds(holder)

	stats["objects"] = BOWL_SEGMENTS * 6 + 180
	# Counted, not guessed: the arena emits its bowl, trusses, LED ribbon, VIP
	# frames, floodlights, jumbotron screens, pit complex, arch, energy barriers
	# and clouds, so a literal here went stale the moment a layer was added.
	stats["draws"] = _count_draws(holder)
	return context


# --------------------------------------------------------------------------
# 1. Sculpted striped stadium infield + outer concrete apron
# --------------------------------------------------------------------------


static func _build_ground(holder: Node3D, spline: RefCounted) -> void:
	var min_xz := Vector2(-460.0, -370.0)
	var max_xz := Vector2(460.0, 370.0)
	var color_fn := func(wx: float, wz: float) -> Color:
		var bn: float = StadiumCourse.bowl_norm(wx, wz, 0.0)
		if bn < 1.02:
			# Crisp mowed stadium lawn stripes matching concept art
			var stripe: float = fposmod((wx + wz * 0.28) / 14.0, 1.0)
			var light_band: bool = stripe < 0.5
			var base: Color = Color("6bc630") if light_band else Color("4ca126")
			# Warm compacted clay apron tint directly under the infield rallycross
			var d_track: float = float(spline.call("plan_distance", Vector3(wx, 0.0, wz)))
			if d_track < 15.0:
				var info: Dictionary = spline.call("plan_closest", Vector3(wx, 0.0, wz))
				var s_near: float = float(info.get("s", 0.0))
				var surf: String = str(spline.call("surface_at", s_near))
				if surf == "rallycross":
					var t_clay: float = clampf(1.0 - (d_track - 7.0) / 8.0, 0.0, 1.0)
					base = base.lerp(Color("b66c3a"), t_clay * 0.72)
				else:
					var t_verge: float = clampf(1.0 - (d_track - 9.0) / 6.0, 0.0, 1.0)
					base = base.lerp(Color("3f8c24"), t_verge * 0.32)
			# Clean concrete perimeter apron right at the inner concourse wall
			if bn > 0.90:
				var t_apron: float = clampf((bn - 0.90) / 0.10, 0.0, 1.0)
				base = base.lerp(Color("8f9bb0"), t_apron)
			return base
		elif bn < 1.52:
			# Stadium structural base concrete concourse plaza
			return Color("8e99ad")
		else:
			# Sunlit exterior stadium park lawn surrounding the mega-bowl
			var outer_blend: float = clampf((bn - 1.52) / 0.35, 0.0, 1.0)
			return Color("8e99ad").lerp(Color("5aa540"), outer_blend)

	var ground_mesh: ArrayMesh = SceneryKit.build_blended_ground(min_xz, max_xz, 76, -0.18, color_fn)
	var mi := MeshInstance3D.new()
	mi.name = "StadiumInfieldGround"
	mi.mesh = ground_mesh
	mi.material_override = SceneryKit.fluid_ground_material(
		Color(0.98, 1.01, 0.95), Color(1.03, 0.99, 0.94), 0.032, 0.08, 0.86)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)


# --------------------------------------------------------------------------
# 2. Continuous 360-degree multi-tier superellipse mega-stadium bowl
# --------------------------------------------------------------------------


static func _build_stadium_bowl(holder: Node3D, context: Dictionary) -> void:
	var concrete := PropBatch.new()
	var steel := PropBatch.new()
	var glow_warm := PropBatch.new()
	var glow_cyan := PropBatch.new()

	var led_verts := PackedVector3Array()
	var led_norms := PackedVector3Array()
	var led_uvs := PackedVector2Array()

	var crowd_xforms: Array = context["crowd_transforms"] as Array
	var crowd_cols: Array = context["crowd_colors"] as Array
	var pennant_anchors: Array = context["pennant_anchors"] as Array

	var jersey_palette: Array[Color] = [
		Color("f24236"), Color("ffcb2e"), Color("22c8ff"), Color("ffffff"),
		Color("ff7f2a"), Color("4cd946"), Color("e84ca8"), Color("3868f0"),
		Color("a85eff"), Color("ffe8a6"),
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261127

	var lower_rows: int = 9
	var upper_rows: int = 10

	for i in BOWL_SEGMENTS:
		var a0: float = TAU * float(i) / float(BOWL_SEGMENTS)
		var a1: float = TAU * float(i + 1) / float(BOWL_SEGMENTS)
		var amid: float = (a0 + a1) * 0.5
		var out_mid: Vector2 = StadiumCourse.bowl_outward(amid)
		var out3 := Vector3(out_mid.x, 0.0, out_mid.y)
		var in3: Vector3 = -out3
		var tan3 := Vector3(-out_mid.y, 0.0, out_mid.x).normalized()

		# Inner concourse retaining wall (y = -2.0 -> 3.6, r_off = 0.0 -> 2.4)
		var w0_in: Vector2 = StadiumCourse.bowl_point(a0, 0.0)
		var w1_in: Vector2 = StadiumCourse.bowl_point(a1, 0.0)
		var w0_top: Vector2 = StadiumCourse.bowl_point(a0, 2.4)
		var w1_top: Vector2 = StadiumCourse.bowl_point(a1, 2.4)
		var wall_col: Color = COL_NAVY_MID if i % 2 == 0 else COL_NAVY_STEEL
		_quad_pts(concrete,
			Vector3(w0_in.x, -2.0, w0_in.y), Vector3(w1_in.x, -2.0, w1_in.y),
			Vector3(w1_in.x, 3.6, w1_in.y), Vector3(w0_in.x, 3.6, w0_in.y), wall_col)
		_quad_pts(concrete,
			Vector3(w0_in.x, 3.6, w0_in.y), Vector3(w1_in.x, 3.6, w1_in.y),
			Vector3(w1_top.x, 3.6, w1_top.y), Vector3(w0_top.x, 3.6, w0_top.y), COL_CONCRETE_LIGHT)
		# Crisp cyan coping rail along top of inner concourse wall
		_quad_pts(glow_cyan,
			Vector3(w0_in.x, 3.35, w0_in.y) - out3 * 0.14,
			Vector3(w1_in.x, 3.35, w1_in.y) - out3 * 0.14,
			Vector3(w1_in.x, 3.72, w1_in.y) - out3 * 0.14,
			Vector3(w0_in.x, 3.72, w0_in.y) - out3 * 0.14, COL_CYAN_GLOW)

		# 16 Arched illuminated entry vomitory tunnels every 6 segments
		if i % 6 == 2:
			var vp2: Vector2 = StadiumCourse.bowl_point(amid, 0.2)
			var v_yaw: float = atan2(in3.x, in3.z)
			var v_basis := Basis(Vector3.UP, v_yaw)
			var v_origin := Vector3(vp2.x, 0.0, vp2.y)
			# Concrete tunnel surround arch
			concrete.add_box(Transform3D(v_basis, v_origin + Vector3(0.0, 3.0, 0.0) - in3 * 0.6),
				Vector3(9.0, 6.2, 3.6), COL_CONCRETE_LIGHT)
			concrete.add_box(Transform3D(v_basis, v_origin + Vector3(0.0, 6.25, 0.0) - in3 * 0.4),
				Vector3(9.6, 0.85, 4.0), COL_GOLD_TRIM)
			# Warm golden illuminated tunnel arch frame + recessed dark tunnel mouth
			glow_warm.add_box(Transform3D(v_basis, v_origin + Vector3(0.0, 2.45, 0.0) + in3 * 0.80),
				Vector3(6.2, 4.8, 1.0), COL_VOMITORY_GLOW)
			concrete.add_box(Transform3D(v_basis, v_origin + Vector3(0.0, 2.25, 0.0) + in3 * 1.25),
				Vector3(4.8, 4.0, 0.3), Color("1f1b2e"))

		# Lower Tier Stepped Concrete Grandstands (r_off = 2.4 -> 20.4, y = 3.6 -> 15.0)
		var is_aisle: bool = (i % 6 == 0)
		for row in lower_rows:
			var t0: float = float(row) / float(lower_rows)
			var t1: float = float(row + 1) / float(lower_rows)
			var r_a: float = lerpf(2.4, 20.4, t0)
			var r_b: float = lerpf(2.4, 20.4, t1)
			var y_a: float = lerpf(3.6, 15.0, t0)
			var y_b: float = lerpf(3.6, 15.0, t1)
			var p0a: Vector2 = StadiumCourse.bowl_point(a0, r_a)
			var p1a: Vector2 = StadiumCourse.bowl_point(a1, r_a)
			var p0b: Vector2 = StadiumCourse.bowl_point(a0, r_b)
			var p1b: Vector2 = StadiumCourse.bowl_point(a1, r_b)
			var riser_col: Color = COL_CONCRETE_DARK if is_aisle else COL_CONCRETE_MID
			var tread_col: Color = COL_GOLD_TRIM.darkened(0.25) if is_aisle else (COL_NAVY_MID if row % 2 == 0 else Color("344a75"))
			_quad_pts(concrete,
				Vector3(p0a.x, y_a, p0a.y), Vector3(p1a.x, y_a, p1a.y),
				Vector3(p1a.x, y_b, p1a.y), Vector3(p0a.x, y_b, p0a.y), riser_col)
			_quad_pts(concrete,
				Vector3(p0a.x, y_b, p0a.y), Vector3(p1a.x, y_b, p1a.y),
				Vector3(p1b.x, y_b, p1b.y), Vector3(p0b.x, y_b, p0b.y), tread_col)
			# Populate crowd seats on non-aisle rows (lower tier ~1,000 spectators)
			if not is_aisle and (row % 2 == 0 or i % 2 == 0):
				var seats_in_seg: int = 2 if row % 2 == 0 else 1
				for si in seats_in_seg:
					var f_ang: float = lerpf(a0, a1, (float(si) + rng.randf_range(0.25, 0.75)) / float(seats_in_seg))
					var sp2: Vector2 = StadiumCourse.bowl_point(f_ang, (r_a + r_b) * 0.5)
					var s_out: Vector2 = StadiumCourse.bowl_outward(f_ang)
					var yaw_in: float = atan2(-s_out.x, -s_out.y)
					var sc: float = rng.randf_range(0.92, 1.18)
					crowd_xforms.append(Transform3D(
						Basis(Vector3.UP, yaw_in).scaled(Vector3.ONE * sc),
						Vector3(sp2.x, y_b + 0.05, sp2.y)))
					crowd_cols.append(jersey_palette[rng.randi() % jersey_palette.size()])

		# Mid-Concourse Divider Fascia + Glowing 360° LED Ribbon Board (y = 15.0 -> 18.4)
		var m0_in: Vector2 = StadiumCourse.bowl_point(a0, 19.6)
		var m1_in: Vector2 = StadiumCourse.bowl_point(a1, 19.6)
		var m0_out: Vector2 = StadiumCourse.bowl_point(a0, 22.8)
		var m1_out: Vector2 = StadiumCourse.bowl_point(a1, 22.8)
		# Dark navy fascia backing & overhang deck
		_quad_pts(concrete,
			Vector3(m0_in.x, 14.8, m0_in.y), Vector3(m1_in.x, 14.8, m1_in.y),
			Vector3(m1_in.x, 18.6, m1_in.y), Vector3(m0_in.x, 18.6, m0_in.y), COL_NAVY_STEEL)
		_quad_pts(concrete,
			Vector3(m0_in.x, 18.6, m0_in.y), Vector3(m1_in.x, 18.6, m1_in.y),
			Vector3(m1_out.x, 18.6, m1_out.y), Vector3(m0_out.x, 18.6, m0_out.y), COL_CONCRETE_LIGHT)
		# Glowing LED Ribbon quad slightly inset toward infield (-out3 * 0.25)
		var l_a := Vector3(m0_in.x, 15.35, m0_in.y) - out3 * 0.25
		var l_b := Vector3(m1_in.x, 15.35, m1_in.y) - out3 * 0.25
		var l_c := Vector3(m1_in.x, 18.05, m1_in.y) - out3 * 0.25
		var l_d := Vector3(m0_in.x, 18.05, m0_in.y) - out3 * 0.25
		var u0: float = float(i) / float(BOWL_SEGMENTS) * 6.0
		var u1: float = float(i + 1) / float(BOWL_SEGMENTS) * 6.0
		_push_uv_quad(led_verts, led_norms, led_uvs, l_a, l_b, l_c, l_d, in3, u0, u1)

		# Upper Tier Stepped Concrete Grandstands (r_off = 22.8 -> 43.0, y = 18.6 -> 34.0)
		for row in upper_rows:
			var t0: float = float(row) / float(upper_rows)
			var t1: float = float(row + 1) / float(upper_rows)
			var r_a: float = lerpf(22.8, 43.0, t0)
			var r_b: float = lerpf(22.8, 43.0, t1)
			var y_a: float = lerpf(18.6, 34.0, t0)
			var y_b: float = lerpf(18.6, 34.0, t1)
			var p0a: Vector2 = StadiumCourse.bowl_point(a0, r_a)
			var p1a: Vector2 = StadiumCourse.bowl_point(a1, r_a)
			var p0b: Vector2 = StadiumCourse.bowl_point(a0, r_b)
			var p1b: Vector2 = StadiumCourse.bowl_point(a1, r_b)
			var riser_col: Color = COL_CONCRETE_DARK if is_aisle else COL_CONCRETE_MID
			var tread_col: Color = COL_GOLD_TRIM.darkened(0.25) if is_aisle else (Color("2d426c") if row % 2 == 0 else Color("3a5282"))
			_quad_pts(concrete,
				Vector3(p0a.x, y_a, p0a.y), Vector3(p1a.x, y_a, p1a.y),
				Vector3(p1a.x, y_b, p1a.y), Vector3(p0a.x, y_b, p0a.y), riser_col)
			_quad_pts(concrete,
				Vector3(p0a.x, y_b, p0a.y), Vector3(p1a.x, y_b, p1a.y),
				Vector3(p1b.x, y_b, p1b.y), Vector3(p0b.x, y_b, p0b.y), tread_col)
			# Populate crowd seats on upper tier (~1,050 spectators -> ~2,050 total!)
			if not is_aisle and (row % 2 == 1 or i % 2 == 1):
				var seats_u: int = 2 if row % 3 == 0 else 1
				for si in seats_u:
					var f_ang: float = lerpf(a0, a1, (float(si) + rng.randf_range(0.2, 0.8)) / float(seats_u))
					var sp2: Vector2 = StadiumCourse.bowl_point(f_ang, (r_a + r_b) * 0.5)
					var s_out: Vector2 = StadiumCourse.bowl_outward(f_ang)
					var yaw_in: float = atan2(-s_out.x, -s_out.y)
					var sc: float = rng.randf_range(0.95, 1.24)
					crowd_xforms.append(Transform3D(
						Basis(Vector3.UP, yaw_in).scaled(Vector3.ONE * sc),
						Vector3(sp2.x, y_b + 0.05, sp2.y)))
					crowd_cols.append(jersey_palette[rng.randi() % jersey_palette.size()])

		# Sealed Outer Stadium Facade Wall & Back Wall (grounded to y = -2.0 m!)
		var f0_in: Vector2 = StadiumCourse.bowl_point(a0, 43.0)
		var f1_in: Vector2 = StadiumCourse.bowl_point(a1, 43.0)
		var f0_out: Vector2 = StadiumCourse.bowl_point(a0, 47.5)
		var f1_out: Vector2 = StadiumCourse.bowl_point(a1, 47.5)
		# Upper concourse back wall (y = 34.0 -> 43.0)
		_quad_pts(concrete,
			Vector3(f0_in.x, 34.0, f0_in.y), Vector3(f1_in.x, 34.0, f1_in.y),
			Vector3(f1_in.x, 42.5, f1_in.y), Vector3(f0_in.x, 42.5, f0_in.y), COL_CONCRETE_LIGHT)
		# Exterior stadium shell (y = -2.0 -> 45.0)
		var ext_col: Color = COL_CONCRETE_LIGHT if i % 2 == 0 else COL_CONCRETE_MID
		_quad_pts(concrete,
			Vector3(f0_out.x, -2.0, f0_out.y), Vector3(f0_out.x, 45.0, f0_out.y),
			Vector3(f1_out.x, 45.0, f1_out.y), Vector3(f1_out.x, -2.0, f1_out.y), ext_col)
		# Exterior navy belt accent band
		_quad_pts(steel,
			Vector3(f0_out.x, 18.0, f0_out.y) + out3 * 0.25,
			Vector3(f0_out.x, 22.5, f0_out.y) + out3 * 0.25,
			Vector3(f1_out.x, 22.5, f1_out.y) + out3 * 0.25,
			Vector3(f1_out.x, 18.0, f1_out.y) + out3 * 0.25, COL_NAVY_STEEL)

		# Cantilevered Curved Stadium Roof Canopy (r_off = 12.0 -> 47.5, y = 44.0 -> 45.5)
		var c0_tip: Vector2 = StadiumCourse.bowl_point(a0, 11.5)
		var c1_tip: Vector2 = StadiumCourse.bowl_point(a1, 11.5)
		var c0_mid: Vector2 = StadiumCourse.bowl_point(a0, 29.5)
		var c1_mid: Vector2 = StadiumCourse.bowl_point(a1, 29.5)
		# Top sunlit roof skin
		_quad_pts(concrete,
			Vector3(c0_tip.x, 43.2, c0_tip.y), Vector3(c1_tip.x, 43.2, c1_tip.y),
			Vector3(c1_mid.x, 46.2, c1_mid.y), Vector3(c0_mid.x, 46.2, c0_mid.y), COL_CANOPY_TOP)
		_quad_pts(concrete,
			Vector3(c0_mid.x, 46.2, c0_mid.y), Vector3(c1_mid.x, 46.2, c1_mid.y),
			Vector3(f1_out.x, 45.0, f1_out.y), Vector3(f0_out.x, 45.0, f0_out.y), COL_CANOPY_TOP)
		# Underside roof soffit (visible from track level!)
		_quad_pts(concrete,
			Vector3(c0_tip.x, 41.8, c0_tip.y), Vector3(c0_mid.x, 44.5, c0_mid.y),
			Vector3(c1_mid.x, 44.5, c1_mid.y), Vector3(c1_tip.x, 41.8, c1_tip.y), COL_CANOPY_UNDER)
		_quad_pts(concrete,
			Vector3(c0_mid.x, 44.5, c0_mid.y), Vector3(f0_in.x, 42.5, f0_in.y),
			Vector3(f1_in.x, 42.5, f1_in.y), Vector3(c1_mid.x, 44.5, c1_mid.y), COL_CANOPY_UNDER)
		# Inner fascia edge of canopy with white lattice truss ring!
		_quad_pts(steel,
			Vector3(c0_tip.x, 41.4, c0_tip.y), Vector3(c1_tip.x, 41.4, c1_tip.y),
			Vector3(c1_tip.x, 43.5, c1_tip.y), Vector3(c0_tip.x, 43.5, c0_tip.y), COL_NAVY_STEEL)
		# White diagonal steel lattice struts along the canopy inner ring (matching concept art!)
		var t_bot0 := Vector3(c0_tip.x, 40.4, c0_tip.y) - out3 * 0.35
		var t_bot1 := Vector3(c1_tip.x, 40.4, c1_tip.y) - out3 * 0.35
		var t_top0 := Vector3(c0_tip.x, 42.6, c0_tip.y) - out3 * 0.35
		var t_top1 := Vector3(c1_tip.x, 42.6, c1_tip.y) - out3 * 0.35
		_add_beam(steel, t_bot0, t_bot1, 0.38, COL_WHITE_STEEL)
		_add_beam(steel, t_top0, t_top1, 0.38, COL_WHITE_STEEL)
		_add_beam(steel, t_bot0, t_top1, 0.28, COL_WHITE_STEEL)
		_add_beam(steel, t_top0, t_bot1, 0.28, COL_WHITE_STEEL)
		# Subtle under-canopy warm stadium rim lights every 3 segments
		if i % 3 == 0:
			var lp: Vector3 = (t_bot0 + t_bot1) * 0.5 - Vector3.UP * 0.45
			glow_warm.add_box(Transform3D(Basis.IDENTITY, lp), Vector3(2.2, 0.45, 2.2), Color("fff4d4"))

		# Exposed Structural Steel Cantilever Truss Ribs + Buttress Columns (every 2 segments = 48 ribs!)
		if i % 2 == 0:
			var base_col2: Vector2 = StadiumCourse.bowl_point(a0, 44.5)
			var mid_col2: Vector2 = StadiumCourse.bowl_point(a0, 31.0)
			var tip_col2: Vector2 = StadiumCourse.bowl_point(a0, 11.5)
			var p_foot := Vector3(base_col2.x, -2.0, base_col2.y)
			var p_knee := Vector3(base_col2.x, 34.0, base_col2.y)
			var p_heel := Vector3(base_col2.x, 45.2, base_col2.y)
			var p_crown := Vector3(mid_col2.x, 45.8, mid_col2.y)
			var p_tip_top := Vector3(tip_col2.x, 42.8, tip_col2.y)
			var p_tip_bot := Vector3(tip_col2.x, 40.4, tip_col2.y)
			var p_brace_mid := Vector3(mid_col2.x, 41.2, mid_col2.y)
			# Vertical heavy exterior column + upper truss arch
			_add_beam(steel, p_foot, p_heel, 1.85, COL_NAVY_STEEL)
			_add_beam(steel, p_heel, p_crown, 1.25, COL_NAVY_STEEL)
			_add_beam(steel, p_crown, p_tip_top, 1.15, COL_NAVY_STEEL)
			_add_beam(steel, p_knee, p_brace_mid, 0.95, COL_NAVY_MID)
			_add_beam(steel, p_brace_mid, p_tip_bot, 0.85, COL_NAVY_MID)
			# Internal diagonal truss web struts (navy & white contrast)
			_add_beam(steel, p_knee, p_crown, 0.55, COL_WHITE_STEEL)
			_add_beam(steel, p_brace_mid, p_crown, 0.55, COL_WHITE_STEEL)
			_add_beam(steel, p_brace_mid, p_tip_top, 0.50, COL_WHITE_STEEL)

		# Roof-rim championship flagpole anchors (64 flags around the stadium crown!)
		if i % 3 != 2:
			var fp2: Vector2 = StadiumCourse.bowl_point(amid, 14.0)
			pennant_anchors.append({
				"pos": Vector3(fp2.x, 43.8, fp2.y),
				"yaw": atan2(tan3.x, tan3.z),
			})

	concrete.flush_to(holder, "StadiumBowlConcrete", true, SceneryKit.vertex_material())
	steel.flush_to(holder, "StadiumRoofTrusses", true, SceneryKit.vertex_material())

	var cyan_mat := StandardMaterial3D.new()
	cyan_mat.vertex_color_use_as_albedo = true
	cyan_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cyan_mat.emission_enabled = true
	cyan_mat.emission = COL_CYAN_GLOW
	cyan_mat.emission_energy_multiplier = 1.65
	cyan_mat.roughness = 0.25
	glow_cyan.flush_to(holder, "StadiumCyanTrim", false, cyan_mat)

	var warm_mat := StandardMaterial3D.new()
	warm_mat.vertex_color_use_as_albedo = true
	warm_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	warm_mat.emission_enabled = true
	warm_mat.emission = Color("ffd580")
	warm_mat.emission_energy_multiplier = 1.55
	warm_mat.roughness = 0.30
	glow_warm.flush_to(holder, "StadiumVomitoryGlow", false, warm_mat)

	# Continuous 360° animated LED tier-divider ribbon board
	if not led_verts.is_empty():
		var led_mesh := ArrayMesh.new()
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = led_verts
		arr[Mesh.ARRAY_NORMAL] = led_norms
		arr[Mesh.ARRAY_TEX_UV] = led_uvs
		led_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var led_mi := MeshInstance3D.new()
		led_mi.name = "StadiumLedRibbon360"
		led_mi.mesh = led_mesh
		led_mi.material_override = AaaMaterials.jumbotron_material(true, Color("20dcff"), Color("ffca2c"))
		led_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(led_mi)


# --------------------------------------------------------------------------
# 3. Cantilevered Glass VIP Press Boxes & Luxury Suites
# --------------------------------------------------------------------------


static func _build_vip_suites(holder: Node3D) -> void:
	var frame := PropBatch.new()
	var glass := PropBatch.new()
	# Place 4 panoramic glass VIP press-box complexes along South, North, NE & SW
	var suite_angles: Array[float] = [
		PI * 0.44, PI * 0.56, -PI * 0.46, -PI * 0.54,
		PI * 0.14, PI * 0.86, -PI * 0.14, -PI * 0.86,
	]
	for ang: float in suite_angles:
		var p2: Vector2 = StadiumCourse.bowl_point(ang, 22.0)
		var out2: Vector2 = StadiumCourse.bowl_outward(ang)
		var yaw_in: float = atan2(-out2.x, -out2.y)
		var xform := Transform3D(Basis(Vector3.UP, yaw_in), Vector3(p2.x, 18.8, p2.y))
		# Main 2-story luxury box frame cantilevered over lower tier
		frame.add_box(xform * Transform3D(Basis.IDENTITY, Vector3(0.0, 4.4, -2.5)),
			Vector3(24.0, 8.8, 12.0), COL_NAVY_STEEL)
		# Crisp white overhanging roofline & base slab
		frame.add_box(xform * Transform3D(Basis.IDENTITY, Vector3(0.0, 9.0, -1.8)),
			Vector3(25.8, 1.1, 14.0), COL_WHITE_STEEL)
		frame.add_box(xform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, -1.8)),
			Vector3(25.2, 0.9, 13.6), COL_CONCRETE_LIGHT)
		frame.add_box(xform * Transform3D(Basis.IDENTITY, Vector3(0.0, 4.4, -1.6)),
			Vector3(25.0, 0.7, 13.4), COL_GOLD_TRIM)
		# Panoramic angled glass bays facing track
		glass.add_box(xform * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.3, 3.5)),
			Vector3(22.4, 3.2, 0.6), COL_VIP_GLASS)
		glass.add_box(xform * Transform3D(Basis.IDENTITY, Vector3(0.0, 6.7, 3.5)),
			Vector3(22.4, 3.4, 0.6), COL_VIP_GLASS.lightened(0.08))
		# Vertical window mullions
		for m in range(-3, 4):
			frame.add_box(xform * Transform3D(Basis.IDENTITY, Vector3(float(m) * 3.4, 4.5, 3.8)),
				Vector3(0.45, 8.2, 0.55), COL_NAVY_STEEL)

	frame.flush_to(holder, "StadiumVipFrames", true, SceneryKit.vertex_material())
	var glass_mat := StandardMaterial3D.new()
	glass_mat.vertex_color_use_as_albedo = true
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass_mat.roughness = 0.14
	glass_mat.metallic = 0.35
	glass_mat.emission_enabled = true
	glass_mat.emission = Color("44b8ee")
	glass_mat.emission_energy_multiplier = 0.45
	glass.flush_to(holder, "StadiumVipGlass", false, glass_mat)


# --------------------------------------------------------------------------
# 4. 4 Towering Corner Floodlight Banks + 2 Giant Mega-Jumbotrons
# --------------------------------------------------------------------------


static func _build_towers_and_jumbotrons(holder: Node3D, context: Dictionary) -> void:
	var towers := PropBatch.new()
	var bulbs := PropBatch.new()
	var anchors: Array = context["floodlight_anchors"] as Array

	# 4 monumental quadrant floodlight towers rising high above the roof ring
	var tower_angles: Array[float] = [PI * 0.22, PI * 0.78, -PI * 0.22, -PI * 0.78]
	for idx in tower_angles.size():
		var ang: float = tower_angles[idx]
		var p2: Vector2 = StadiumCourse.bowl_point(ang, 34.0)
		var out2: Vector2 = StadiumCourse.bowl_outward(ang)
		var yaw_in: float = atan2(-out2.x, -out2.y)
		var base_pos := Vector3(p2.x, 44.0, p2.y)
		var xform := Transform3D(Basis(Vector3.UP, yaw_in), base_pos)

		# Twin tapered steel lattice masts rising 24 m above the canopy (to y = 68 m!)
		for sx: float in [-3.4, 3.4]:
			_add_beam(towers, xform * Vector3(sx, -2.0, 0.0), xform * Vector3(sx * 0.78, 22.0, 2.2), 1.35, COL_WHITE_STEEL)
		# Cross-bracing ladder struts
		for step in 5:
			var h0: float = float(step) * 4.4
			var h1: float = h0 + 4.4
			var w0: float = lerpf(3.4, 2.65, float(step) / 5.0)
			var w1: float = lerpf(3.4, 2.65, float(step + 1) / 5.0)
			var z0: float = lerpf(0.0, 2.2, float(step) / 5.0)
			var z1: float = lerpf(0.0, 2.2, float(step + 1) / 5.0)
			_add_beam(towers, xform * Vector3(-w0, h0, z0), xform * Vector3(w0, h0, z0), 0.5, COL_NAVY_STEEL)
			_add_beam(towers, xform * Vector3(-w0, h0, z0), xform * Vector3(w1, h1, z1), 0.4, COL_NAVY_MID)
			_add_beam(towers, xform * Vector3(w0, h0, z0), xform * Vector3(-w1, h1, z1), 0.4, COL_NAVY_MID)

		# Angled stadium floodlight bank head (tilted slightly down toward track)
		var head_xf: Transform3D = xform * Transform3D(Basis(Vector3.RIGHT, 0.34), Vector3(0.0, 23.5, 3.2))
		towers.add_box(head_xf, Vector3(17.5, 9.2, 2.2), COL_NAVY_STEEL)
		towers.add_box(head_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.6)),
			Vector3(18.2, 9.8, 0.8), COL_WHITE_STEEL)
		# 4 x 7 glowing LED floodlight lamp array
		for row in 4:
			for col in 7:
				var lx: float = lerpf(-6.8, 6.8, float(col) / 6.0)
				var ly: float = lerpf(-3.0, 3.0, float(row) / 3.0)
				bulbs.add_box(head_xf * Transform3D(Basis.IDENTITY, Vector3(lx, ly, 1.25)),
					Vector3(1.55, 1.25, 0.55), Color("fffbe6"))

		anchors.append({
			"pos": head_xf * Vector3(0.0, -1.0, 1.5),
			"yaw": yaw_in,
			"index": idx,
		})

	towers.flush_to(holder, "StadiumFloodlightTowers", true, SceneryKit.vertex_material())
	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.vertex_color_use_as_albedo = true
	bulb_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color("fff8dc")
	bulb_mat.emission_energy_multiplier = 2.6
	bulbs.flush_to(holder, "StadiumFloodlightBulbs", false, bulb_mat)

	# 2 Giant Cantilevered Mega-Jumbotrons (West Nitro Bowl & East Colosseum Bowl)
	var jumbo_specs: Array[Dictionary] = [
		{"ang": PI, "r_off": 15.0, "y": 31.5, "name": "MegaJumbotronWest"},
		{"ang": 0.0, "r_off": 15.0, "y": 31.5, "name": "MegaJumbotronEast"},
	]
	var jumbo_frames := PropBatch.new()
	var jumbo_mat: ShaderMaterial = AaaMaterials.jumbotron_material(false, Color("20dcff"), Color("ffca2c"))
	for js: Dictionary in jumbo_specs:
		var ang: float = float(js["ang"])
		var p2: Vector2 = StadiumCourse.bowl_point(ang, float(js["r_off"]))
		var out2: Vector2 = StadiumCourse.bowl_outward(ang)
		var yaw_in: float = atan2(-out2.x, -out2.y)
		var j_pos := Vector3(p2.x, float(js["y"]), p2.y)
		var j_xf := Transform3D(Basis(Vector3.UP, yaw_in), j_pos)

		# Massive chamfered navy-and-gold screen housing (44 m wide x 22 m tall!)
		jumbo_frames.add_box(j_xf, Vector3(44.0, 22.0, 3.6), COL_NAVY_STEEL)
		jumbo_frames.add_box(j_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 1.2)),
			Vector3(45.2, 23.2, 1.2), COL_GOLD_TRIM)
		# Heavy suspension truss struts anchored into upper roof ring & back wall
		for sx: float in [-14.0, 0.0, 14.0]:
			_add_beam(jumbo_frames, j_xf * Vector3(sx, 10.5, -1.0), j_xf * Vector3(sx, 14.5, -18.0), 1.35, COL_NAVY_STEEL)
			_add_beam(jumbo_frames, j_xf * Vector3(sx, -8.0, -1.0), j_xf * Vector3(sx, -2.0, -18.0), 1.2, COL_WHITE_STEEL)

		# Live animated Jumbotron screen mesh facing the track (+Z in local j_xf)
		var screen_mi := MeshInstance3D.new()
		screen_mi.name = str(js["name"])
		var quad := QuadMesh.new()
		quad.size = Vector2(40.8, 18.8)
		screen_mi.mesh = quad
		screen_mi.transform = j_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 2.0))
		screen_mi.material_override = jumbo_mat
		screen_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(screen_mi)

	jumbo_frames.flush_to(holder, "StadiumJumbotronFrames", true, SceneryKit.vertex_material())


# --------------------------------------------------------------------------
# 5. 2-Story Pit Lane Garage Complex, Timing Tower & Team Paddock
# --------------------------------------------------------------------------


static func _build_pit_complex(holder: Node3D, stats: Dictionary) -> void:
	# Positioned cleanly inside Start/Finish straight at z = +108.0, x = -44..+68
	# Verified >= 24.0 m clearance from every spline centerline!
	var pit_center := Vector3(12.0, 0.0, 108.0)
	var batch := PropBatch.new()
	var glass := PropBatch.new()
	var lights := PropBatch.new()

	# Ground concrete pit apron pad (rooted cleanly below y = -0.18 ground, clear of roads)
	batch.add_box(Transform3D(Basis.IDENTITY, Vector3(12.0, -0.06, 111.0)),
		Vector3(114.0, 0.36, 22.0), Color("8a96ab"))

	# Main 2-story Pit Garage Building (102 m long x 12 m deep x 10.2 m tall)
	batch.add_box(Transform3D(Basis.IDENTITY, pit_center + Vector3(0.0, 5.1, 0.0)),
		Vector3(102.0, 10.2, 12.0), COL_CONCRETE_LIGHT)
	# Navy structural floor divider & overhanging roof canopy
	batch.add_box(Transform3D(Basis.IDENTITY, pit_center + Vector3(0.0, 5.3, 1.2)),
		Vector3(104.5, 0.9, 14.5), COL_NAVY_STEEL)
	batch.add_box(Transform3D(Basis.IDENTITY, pit_center + Vector3(0.0, 10.5, 1.5)),
		Vector3(105.5, 1.1, 15.5), COL_NAVY_STEEL)
	batch.add_box(Transform3D(Basis.IDENTITY, pit_center + Vector3(0.0, 11.2, 1.5)),
		Vector3(105.8, 0.35, 15.8), COL_GOLD_TRIM)

	# 8 Team Garage Bays with colorful awnings & glowing interiors facing +Z (track!)
	var team_cols: Array[Color] = [
		Color("e63c2e"), Color("22b8f0"), Color("ffca28"), Color("3cc84a"),
		Color("ff7e28"), Color("9e56f0"), Color("2a58d8"), Color("f04c8a"),
	]
	for bay in 8:
		var bx: float = pit_center.x - 42.0 + float(bay) * 12.0
		# Recessed dark garage bay interior
		batch.add_box(Transform3D(Basis.IDENTITY, Vector3(bx, 2.2, pit_center.z + 5.7)),
			Vector3(9.0, 4.2, 1.0), Color("182032"))
		# Glowing overhead garage bay strip light
		lights.add_box(Transform3D(Basis.IDENTITY, Vector3(bx, 4.15, pit_center.z + 6.1)),
			Vector3(7.6, 0.38, 0.45), Color("e8fbff"))
		# Colorful team awning over each bay
		batch.add_box(Transform3D(Basis(Vector3.RIGHT, 0.24), Vector3(bx, 4.85, pit_center.z + 7.5)),
			Vector3(10.4, 0.35, 3.2), team_cols[bay])
		# 2nd-story panoramic glass hospitality windows
		glass.add_box(Transform3D(Basis.IDENTITY, Vector3(bx, 7.9, pit_center.z + 6.05)),
			Vector3(9.4, 3.2, 0.35), COL_VIP_GLASS)
		# Rooftop HVAC mechanical units
		if bay % 2 == 0:
			batch.add_box(Transform3D(Basis.IDENTITY, Vector3(bx, 11.9, pit_center.z - 1.5)),
				Vector3(3.2, 1.4, 2.4), COL_CONCRETE_MID)

	# Race Control Timing Tower at east end of Pit Complex (x = +68, z = +108)
	var tower_pos := Vector3(68.0, 0.0, 108.0)
	batch.add_box(Transform3D(Basis.IDENTITY, tower_pos + Vector3(0.0, 10.5, 0.0)),
		Vector3(11.0, 21.0, 11.0), COL_NAVY_STEEL)
	batch.add_box(Transform3D(Basis.IDENTITY, tower_pos + Vector3(0.0, 18.0, 0.0)),
		Vector3(14.5, 5.2, 13.5), COL_WHITE_STEEL)
	glass.add_box(Transform3D(Basis.IDENTITY, tower_pos + Vector3(0.0, 18.0, 0.0)),
		Vector3(14.9, 3.4, 13.9), COL_VIP_GLASS.lightened(0.1))
	batch.add_box(Transform3D(Basis.IDENTITY, tower_pos + Vector3(0.0, 21.2, 0.0)),
		Vector3(15.2, 1.0, 14.2), COL_GOLD_TRIM)
	# Timing tower antenna mast + glowing cyan beacon
	batch.add_cylinder(Transform3D(Basis.IDENTITY, tower_pos + Vector3(0.0, 25.0, 0.0)),
		0.35, 7.0, 8, COL_WHITE_STEEL)
	lights.add_box(Transform3D(Basis.IDENTITY, tower_pos + Vector3(0.0, 28.8, 0.0)),
		Vector3(1.1, 1.1, 1.1), COL_CYAN_GLOW)

	# 4 Colorful Team Paddock Hospitality Tents behind the Pit Complex (z = +92)
	for ti in 4:
		var tx: float = -28.0 + float(ti) * 26.0
		var tz: float = 92.0
		var tc: Color = team_cols[ti * 2]
		batch.add_box(Transform3D(Basis.IDENTITY, Vector3(tx, 2.6, tz)),
			Vector3(11.0, 5.2, 8.0), COL_WHITE_STEEL)
		batch.add_cone(Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(tx, 6.8, tz)),
			8.4, 3.8, 4, tc)

	batch.flush_to(holder, "StadiumPitComplex", true, SceneryKit.vertex_material())

	var glass_mat := StandardMaterial3D.new()
	glass_mat.vertex_color_use_as_albedo = true
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass_mat.roughness = 0.14
	glass_mat.metallic = 0.35
	glass.flush_to(holder, "StadiumPitGlass", false, glass_mat)

	var light_mat := StandardMaterial3D.new()
	light_mat.vertex_color_use_as_albedo = true
	light_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	light_mat.emission_enabled = true
	light_mat.emission = Color("86ecff")
	light_mat.emission_energy_multiplier = 2.0
	lights.flush_to(holder, "StadiumPitLights", false, light_mat)

	# Single clean StaticBody3D collider for the main pit building (26 m off track!)
	var body := StaticBody3D.new()
	body.name = "PitBuildingCollider"
	body.collision_layer = CollisionLayers.WORLD
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(114.0, 12.0, 12.0)
	cs.shape = box
	cs.position = pit_center + Vector3(4.0, 6.0, 0.0)
	body.add_child(cs)
	holder.add_child(body)
	stats["pit"] = 8


# --------------------------------------------------------------------------
# 6. Monumental "STADIUM CIRCUIT" Curved Start/Finish Arch + Checkered Strip
# --------------------------------------------------------------------------


static func _build_start_arch(holder: Node3D, spline: RefCounted,
		context: Dictionary) -> void:
	var frame: Dictionary = spline.call("sample", 0.0)
	var pos: Vector3 = frame["position"] as Vector3
	var fwd: Vector3 = (frame["forward"] as Vector3).normalized()
	var right: Vector3 = (frame["flat_right"] as Vector3).normalized()
	var hw: float = float(frame.get("half_width", 11.2))

	context["arch_pos"] = pos
	context["arch_fwd"] = fwd
	context["arch_right"] = right

	var basis := Basis(right, Vector3.UP, -fwd)
	var xform := Transform3D(basis, pos)

	var arch := PropBatch.new()
	var glow := PropBatch.new()

	# Curved championship arch spanning cleanly over the 22.4 m wide start straight!
	# Legs sit at +-14.6 m (well outside road edge 11.2 m & barrier 13.8 m!)
	var span_half: float = hw + 3.4
	var arch_peak: float = 12.8
	var segs: int = 18
	for i in segs:
		var a0: float = lerpf(0.0, PI, float(i) / float(segs))
		var a1: float = lerpf(0.0, PI, float(i + 1) / float(segs))
		var p0 := Vector3(cos(a0) * span_half, sin(a0) * arch_peak, 0.0)
		var p1 := Vector3(cos(a1) * span_half, sin(a1) * arch_peak, 0.0)
		# Keep arch legs rooted firmly below y = 0
		if i == 0:
			p0.y = -0.6
		elif i == segs - 1:
			p1.y = -0.6
		var mid: Vector3 = (p0 + p1) * 0.5
		var seg_v: Vector3 = p1 - p0
		var seg_len: float = seg_v.length()
		var t_dir: Vector3 = seg_v.normalized()
		var rad_out: Vector3 = Vector3(t_dir.y, -t_dir.x, 0.0).normalized()
		if rad_out.dot(Vector3(mid.x, mid.y, 0.0)) < 0.0:
			rad_out = -rad_out
		var seg_b := Basis(t_dir, rad_out, Vector3.BACK)
		var seg_xf: Transform3D = xform * Transform3D(seg_b, mid)
		# Main navy arch structural rib
		arch.add_box(seg_xf, Vector3(seg_len + 0.45, 2.35, 3.4), COL_NAVY_STEEL)
		# Bold gold outer championship trim rim
		arch.add_box(seg_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.32, 0.0)),
			Vector3(seg_len + 0.5, 0.42, 3.7), COL_GOLD_TRIM)
		# Glowing cyan underside LED strip
		glow.add_box(seg_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, -1.24, 0.0)),
			Vector3(seg_len + 0.3, 0.28, 2.2), COL_CYAN_GLOW)

	# Heavy chamfered concrete & navy gantry footings outside both barriers
	for side: float in [-1.0, 1.0]:
		arch.add_box(xform * Transform3D(Basis.IDENTITY, Vector3(side * span_half, 1.8, 0.0)),
			Vector3(3.6, 4.4, 5.2), COL_NAVY_MID)
		arch.add_box(xform * Transform3D(Basis.IDENTITY, Vector3(side * span_half, 4.1, 0.0)),
			Vector3(4.0, 0.5, 5.6), COL_GOLD_TRIM)

	# Central curved header sign backing box at crown of the arch (y = 10.6..15.2)
	arch.add_box(xform * Transform3D(Basis.IDENTITY, Vector3(0.0, 12.6, 0.0)),
		Vector3(19.5, 4.4, 3.9), COL_NAVY_STEEL)
	arch.add_box(xform * Transform3D(Basis.IDENTITY, Vector3(0.0, 14.95, 0.0)),
		Vector3(20.2, 0.55, 4.2), COL_GOLD_TRIM)

	# Crisp checkered finish line strip on the tarmac (at ROAD_SURFACE + 0.020 m)
	var cols_x: int = 16
	var rows_z: int = 2
	var cell_w: float = (hw * 1.92) / float(cols_x)
	var cell_l: float = 1.65
	var check_y: float = KenneyTiles.ROAD_SURFACE + 0.022
	for ix in cols_x:
		for iz in rows_z:
			var cx: float = -hw * 0.96 + (float(ix) + 0.5) * cell_w
			var cz: float = (float(iz) - 0.5) * cell_l
			var c_col: Color = Color("ffffff") if (ix + iz) % 2 == 0 else Color("141928")
			arch.add_box(xform * Transform3D(Basis.IDENTITY, Vector3(cx, check_y, cz)),
				Vector3(cell_w * 0.98, 0.02, cell_l * 0.98), c_col)

	arch.flush_to(holder, "StadiumStartArch", true, SceneryKit.vertex_material())

	var glow_mat := StandardMaterial3D.new()
	glow_mat.vertex_color_use_as_albedo = true
	glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow_mat.emission_enabled = true
	glow_mat.emission = COL_CYAN_GLOW
	glow_mat.emission_energy_multiplier = 2.1
	glow.flush_to(holder, "StadiumStartArchGlow", false, glow_mat)

	# Bold 3D "STADIUM CIRCUIT" championship signage on BOTH faces of the arch!
	var font_res: Font = load(TITLE_FONT_PATH) as Font if ResourceLoader.exists(TITLE_FONT_PATH) else null
	for face_dir: float in [-1.0, 1.0]:
		var lbl := Label3D.new()
		lbl.name = "StartArchSign_%s" % ("Front" if face_dir > 0.0 else "Back")
		lbl.text = "STADIUM\nCIRCUIT"
		lbl.font_size = 240
		lbl.pixel_size = 0.0082
		lbl.line_spacing = -28.0
		lbl.modulate = Color("fff3c4")
		lbl.outline_modulate = Color("131d38")
		lbl.outline_size = 34
		lbl.shaded = false
		lbl.double_sided = false
		if font_res != null:
			lbl.font = font_res
		var rot_y: float = 0.0 if face_dir > 0.0 else PI
		lbl.transform = xform * Transform3D(Basis(Vector3.UP, rot_y),
			Vector3(0.0, 12.65, face_dir * 2.08))
		holder.add_child(lbl)


# --------------------------------------------------------------------------
# 7. Translucent Glowing Cyan Curved Energy-Barrier Walls + Viaduct Piers
# --------------------------------------------------------------------------


static func _build_energy_barriers_and_piers(holder: Node3D,
		spline: RefCounted, stats: Dictionary) -> void:
	var pts: PackedVector3Array = spline.get("points") as PackedVector3Array
	var rs: PackedVector3Array = spline.get("rights") as PackedVector3Array
	var us: PackedVector3Array = spline.get("ups") as PackedVector3Array
	var hws: PackedFloat32Array = spline.get("half_widths") as PackedFloat32Array
	var cum: PackedFloat32Array = spline.get("cumulative") as PackedFloat32Array
	var wall_ls: PackedStringArray = spline.get("wall_lefts") as PackedStringArray
	var wall_rs: PackedStringArray = spline.get("wall_rights") as PackedStringArray
	var count: int = pts.size()
	if count < 4:
		return

	var glass_verts := PackedVector3Array()
	var glass_norms := PackedVector3Array()
	var glass_uvs := PackedVector2Array()
	var frame_batch := PropBatch.new()
	var rail_glow := PropBatch.new()
	var piers := PropBatch.new()

	var wall_lat_extra: float = 1.48
	var wall_h: float = 2.35
	var barrier_segs: int = 0

	# Build seamless translucent glowing cyan outer energy-barrier along RIGHT (+1)
	# (which is the outer stadium rim around the entire bowl!) and on elevated LEFT (-1)
	# stretches where wall_l != "open".
	for side: float in [-1.0, 1.0]:
		var last_post_s: float = -100.0
		for i in count:
			var nxt: int = (i + 1) % count
			var wkind: String = wall_ls[i] if side < 0.0 else wall_rs[i]
			if wkind == "none" or wkind == "open":
				continue
			# On ground-level infield rallycross, keep the inner side open & scenic
			# while outer stadium edges keep full glowing cyan energy walls!
			var p0: Vector3 = pts[i]
			var p1: Vector3 = pts[nxt]
			var surf: String = str(spline.call("surface_at", cum[i]))
			if side < 0.0 and surf == "rallycross" and p0.y < 2.2:
				continue
			if side < 0.0 and p0.y < 1.2 and absf(p0.z - 142.0) < 12.0:
				# Leave Start/Finish pit-lane inner edge open toward the pit garages
				continue

			var r0: Vector3 = rs[i]
			var r1: Vector3 = rs[nxt]
			var u0: Vector3 = us[i]
			var u1: Vector3 = us[nxt]
			var lat0: float = hws[i] + wall_lat_extra
			var lat1: float = hws[nxt] + wall_lat_extra

			var b0: Vector3 = p0 + r0 * (lat0 * side) + u0 * 0.25
			var b1: Vector3 = p1 + r1 * (lat1 * side) + u1 * 0.25
			var t0: Vector3 = b0 + u0 * wall_h
			var t1: Vector3 = b1 + u1 * wall_h

			# Base dark-navy structural curb sill
			var sill_out0: Vector3 = b0 + r0 * (0.42 * side) - u0 * 0.55
			var sill_out1: Vector3 = b1 + r1 * (0.42 * side) - u1 * 0.55
			_quad_pts(frame_batch, b0, b1, sill_out1, sill_out0, COL_NAVY_STEEL)

			# Glowing cyan translucent acrylic barrier panel
			var n_in: Vector3 = (-r0 * side).normalized()
			_push_uv_quad(glass_verts, glass_norms, glass_uvs,
				b0, b1, t1, t0, n_in, float(i) * 0.25, float(i + 1) * 0.25)

			# Crisp glowing cyan top light-rail
			_add_beam(rail_glow, t0, t1, 0.20, COL_CYAN_GLOW)

			# Vertical steel stanchion posts every ~11 m
			var s_now: float = cum[i]
			if s_now - last_post_s >= 11.0:
				last_post_s = s_now
				_add_beam(frame_batch, b0 - u0 * 0.35 + r0 * (0.14 * side),
					t0 + u0 * 0.12 + r0 * (0.14 * side), 0.24, COL_NAVY_STEEL)
				barrier_segs += 1

	# Architectural sculpted viaduct support piers under elevated track segments.
	# Every column top and banked transverse cap beam is computed directly from the
	# exact banked deck underside (`-u * (DECK_THICKNESS + margin)`) so ZERO pillars
	# or footings can EVER poke through banked roads, flat decks, or the infield!
	var last_pier_s: float = -100.0
	for i in count:
		var p: Vector3 = pts[i]
		var s_now: float = cum[i]
		if p.y < 3.6 or s_now - last_pier_s < 28.0:
			continue
		var nxt_i: int = (i + 1) % count
		var r: Vector3 = rs[i]
		var u: Vector3 = us[i]
		var fwd: Vector3 = (pts[nxt_i] - p).normalized()
		var hw: float = hws[i]

		# Cap beam sits strictly underneath the banked soffit (`-u * (0.55 + 0.65)`).
		# With height 0.84 m, its top face is at `-u * 0.78`, leaving 0.23 m solid
		# clearance below the 0.55 m thick banked road deck at EVERY bank angle!
		var cap_center: Vector3 = p - u * (RibbonTrack.DECK_THICKNESS + 0.65)
		var att_l: Vector3 = cap_center - r * (hw * 0.48)
		var att_r: Vector3 = cap_center + r * (hw * 0.48)
		var min_att_y: float = minf(att_l.y, att_r.y)
		if min_att_y < 1.85:
			continue
		if not _pier_xz_clear(pts, hws, i, Vector2(att_l.x, att_l.z)) \
				or not _pier_xz_clear(pts, hws, i, Vector2(att_r.x, att_r.z)):
			continue

		last_pier_s = s_now
		var cap_basis := Basis(r, u, -fwd)
		# Sculpted banked transverse concrete & navy cap girder
		piers.add_box(Transform3D(cap_basis, cap_center),
			Vector3(hw * 1.24, 0.84, 1.48), COL_NAVY_MID)
		piers.add_box(Transform3D(cap_basis, cap_center - u * 0.52),
			Vector3(hw * 1.12, 0.28, 1.18), COL_GOLD_TRIM)

		# Twin vertical concrete columns grounded cleanly into the turf (y = -1.2 m)
		# and terminating INSIDE the cap girder (`col_top_y = att.y - 0.14`)!
		for att: Vector3 in [att_l, att_r]:
			var col_top_y: float = att.y - 0.14
			var col_bot_y: float = -1.25
			var col_h: float = col_top_y - col_bot_y
			if col_h > 1.2:
				var col_mid_y: float = (col_top_y + col_bot_y) * 0.5
				piers.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(att.x, col_mid_y, att.z)),
					1.18, col_h, 10, COL_CONCRETE_MID)
				# Ground-flush octagonal navy plinth collar (y = -0.35..+0.24)
				piers.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(att.x, -0.055, att.z)),
					1.62, 0.59, 8, COL_NAVY_STEEL)

	# Support pylons + glowing side rails under the elevated Skywalk Jump Split Route
	var splits: Array = spline.get("split_routes") as Array
	for route: Dictionary in splits:
		var s_pts: PackedVector3Array = route["points"] as PackedVector3Array
		var s_rs: PackedVector3Array = route["rights"] as PackedVector3Array
		var s_us: PackedVector3Array = route["ups"] as PackedVector3Array
		var s_hws: PackedFloat32Array = route["half_widths"] as PackedFloat32Array
		var last_sky_p := Vector3(1e9, 0.0, 1e9)
		for i in range(s_pts.size() - 1):
			var p0: Vector3 = s_pts[i]
			var p1: Vector3 = s_pts[i + 1]
			for side: float in [-1.0, 1.0]:
				var g0: Vector3 = p0 + s_rs[i] * ((s_hws[i] + 0.35) * side) + s_us[i] * 0.55
				var g1: Vector3 = p1 + s_rs[i + 1] * ((s_hws[i + 1] + 0.35) * side) + s_us[i + 1] * 0.55
				_add_beam(rail_glow, g0, g1, 0.24, COL_CYAN_GLOW)
			# Sculpted central pylon strictly under high elevated Skywalk arch
			# and strictly clear of the main road & rallycross tracks underneath!
			if p0.y >= 5.4 and p0.distance_to(last_sky_p) >= 24.0:
				var d_main: float = float(spline.call("plan_distance", Vector3(p0.x, 0.0, p0.z)))
				if d_main >= 15.5:
					last_sky_p = p0
					var sr: Vector3 = s_rs[i]
					var su: Vector3 = s_us[i]
					var sfwd: Vector3 = (p1 - p0).normalized()
					var s_cap: Vector3 = p0 - su * (RibbonTrack.DECK_THICKNESS + 0.58)
					var s_basis := Basis(sr, su, -sfwd)
					piers.add_box(Transform3D(s_basis, s_cap),
						Vector3(s_hws[i] * 1.45, 0.78, 1.85), COL_NAVY_STEEL)
					var pylon_top_y: float = s_cap.y - 0.14
					var pylon_bot_y: float = -1.25
					var ph: float = pylon_top_y - pylon_bot_y
					if ph > 1.5:
						piers.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(s_cap.x, (pylon_top_y + pylon_bot_y) * 0.5, s_cap.z)),
							1.35, ph, 10, COL_NAVY_MID)
						piers.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(s_cap.x, -0.04, s_cap.z)),
							1.88, 0.62, 10, COL_CONCRETE_LIGHT)

	# Emit translucent glowing cyan energy-barrier glass mesh
	if not glass_verts.is_empty():
		var g_mesh := ArrayMesh.new()
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = glass_verts
		arr[Mesh.ARRAY_NORMAL] = glass_norms
		arr[Mesh.ARRAY_TEX_UV] = glass_uvs
		g_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var g_mat := StandardMaterial3D.new()
		g_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		g_mat.albedo_color = Color(0.14, 0.88, 1.0, 0.34)
		g_mat.emission_enabled = true
		g_mat.emission = Color(0.10, 0.86, 1.0)
		g_mat.emission_energy_multiplier = 1.35
		g_mat.roughness = 0.12
		g_mat.metallic = 0.15
		g_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		g_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
		var g_mi := MeshInstance3D.new()
		g_mi.name = "StadiumEnergyBarriers"
		g_mi.mesh = g_mesh
		g_mi.material_override = g_mat
		g_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(g_mi)

	frame_batch.flush_to(holder, "StadiumBarrierFrames", false, SceneryKit.vertex_material())
	var rail_mat := StandardMaterial3D.new()
	rail_mat.vertex_color_use_as_albedo = true
	rail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rail_mat.emission_enabled = true
	rail_mat.emission = COL_CYAN_GLOW
	rail_mat.emission_energy_multiplier = 2.1
	rail_glow.flush_to(holder, "StadiumBarrierTopRails", false, rail_mat)
	piers.flush_to(holder, "StadiumViaductPiers", true, SceneryKit.vertex_material())
	stats["barriers"] = barrier_segs


## Returns true if a viaduct pier column at `xz` stays strictly clear of every
## non-adjacent track section (prevents pillars landing on crossing/nearby lanes).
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


# --------------------------------------------------------------------------
# 7b. Championship Trackside Tire Stacks, Sponsor Boards & Infield Details
# --------------------------------------------------------------------------


static func _build_trackside_sponsor_and_tires(holder: Node3D,
		spline: RefCounted, stats: Dictionary) -> void:
	var props := PropBatch.new()
	var total: float = float(spline.get("total_length"))
	var sponsor_cols: Array[Color] = [
		Color("e8382c"), Color("22c4f5"), Color("ffca28"),
		Color("38c84a"), Color("ff7828"), Color("8f4ef2"),
	]
	var tyre_count: int = 0

	# Colorful racing tire-wall clusters & angled sponsor boards along ground-level
	# sectors (strictly outside hw + 3.4 m, grounded cleanly at y = -0.18 m!)
	var step_m: float = 42.0
	var s: float = 24.0
	var idx: int = 0
	while s < total - 24.0:
		var fr: Dictionary = spline.call("sample", s)
		var pos: Vector3 = fr["position"] as Vector3
		if pos.y < 1.35:
			var fwd: Vector3 = (fr["forward"] as Vector3).normalized()
			var right: Vector3 = (fr["flat_right"] as Vector3).normalized()
			var hw: float = float(fr.get("half_width", 9.5))
			var side: float = -1.0 if idx % 2 == 0 else 1.0
			var bp: Vector3 = pos + right * (side * (hw + 4.4))
			# Stay clear of pit complex, other road lanes, and stadium concourse wall
			var clear_pit: bool = not (bp.x > -54.0 and bp.x < 80.0 and bp.z > 84.0 and bp.z < 126.0)
			if clear_pit and StadiumCourse.bowl_norm(bp.x, bp.z, -8.0) < 0.94 \
					and float(spline.call("plan_distance", Vector3(bp.x, 0.0, bp.z))) >= hw + 2.8:
				var yaw: float = atan2(-fwd.x, -fwd.z) + (0.0 if side > 0.0 else PI)
				var b_xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(bp.x, -0.18, bp.z))
				if idx % 2 == 0:
					# Championship sponsor A-frame board (navy frame + vibrant panel + gold strip)
					props.add_box(b_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.05, 0.0)),
						Vector3(0.45, 2.1, 7.2), COL_NAVY_STEEL)
					props.add_box(b_xf * Transform3D(Basis.IDENTITY, Vector3(-0.24, 1.10, 0.0)),
						Vector3(0.14, 1.65, 6.6), sponsor_cols[idx % sponsor_cols.size()])
					props.add_box(b_xf * Transform3D(Basis.IDENTITY, Vector3(-0.26, 1.98, 0.0)),
						Vector3(0.16, 0.24, 6.8), COL_GOLD_TRIM)
				else:
					# Stacked red-and-white racing safety tire wall (3 stacks x 3 tires)
					for k in range(-1, 2):
						for tier in 3:
							var tc: Color = Color("e6392e") if (k + tier) % 2 == 0 else Color("f2f5fa")
							props.add_cylinder(b_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.34 + float(tier) * 0.58, float(k) * 1.45)),
								0.66, 0.52, 10, tc)
							tyre_count += 1
		s += step_m
		idx += 1

	props.flush_to(holder, "StadiumTracksideProps", true, SceneryKit.vertex_material())
	stats["tyres"] = tyre_count


# --------------------------------------------------------------------------
# 8. Fluffy Stylized Sunlit Cumulus Clouds (ZERO blimps!)
# --------------------------------------------------------------------------


static func _build_clouds(holder: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77341
	var puff := SphereMesh.new()
	puff.radius = 1.0
	puff.height = 1.65
	puff.radial_segments = 10
	puff.rings = 6

	var cloud_xforms: Array = []
	var cloud_count: int = 28
	for i in cloud_count:
		var ang: float = TAU * float(i) / float(cloud_count) + rng.randf_range(-0.08, 0.08)
		var r_off: float = rng.randf_range(55.0, 210.0)
		var p2: Vector2 = StadiumCourse.bowl_point(ang, r_off)
		var cy: float = rng.randf_range(76.0, 138.0)
		var base_sc: float = rng.randf_range(12.0, 24.0)
		# Each cumulus cloud is a cluster of 5 overlapping sunlit puffs
		var puffs: Array[Vector4] = [
			Vector4(0.0, 0.15, 0.0, 1.0),
			Vector4(-0.95, -0.05, 0.25, 0.76),
			Vector4(0.92, -0.08, -0.20, 0.78),
			Vector4(0.28, 0.52, -0.15, 0.72),
			Vector4(-0.36, 0.42, 0.30, 0.65),
		]
		var rot_y: float = rng.randf() * TAU
		var c_basis := Basis(Vector3.UP, rot_y)
		for pf: Vector4 in puffs:
			var offset: Vector3 = c_basis * Vector3(pf.x * base_sc, pf.y * base_sc * 0.55, pf.z * base_sc * 0.75)
			var sc_v := Vector3(pf.w * base_sc * 1.15, pf.w * base_sc * 0.68, pf.w * base_sc * 0.92)
			cloud_xforms.append(Transform3D(c_basis.scaled(sc_v), Vector3(p2.x, cy, p2.y) + offset))

	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.albedo_color = Color("fafdff")
	cloud_mat.roughness = 0.94
	cloud_mat.metallic = 0.0
	cloud_mat.emission_enabled = true
	cloud_mat.emission = Color("dcefff")
	cloud_mat.emission_energy_multiplier = 0.24
	var mmi: MultiMeshInstance3D = SceneryKit.multimesh(puff, cloud_mat, cloud_xforms, "StadiumCumulusClouds", false)
	holder.add_child(mmi)


# --------------------------------------------------------------------------
# geometry helpers
# --------------------------------------------------------------------------


## Draw nodes under `root`: one per MeshInstance3D / MultiMeshInstance3D, the
## same accounting dockyard_world.gd and redwood_world.gd use.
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


static func _quad_pts(batch: PropBatch, a: Vector3, b: Vector3, c: Vector3,
		d: Vector3, col: Color) -> void:
	batch.add_quad(a, b, c, d, col)


static func _push_uv_quad(verts: PackedVector3Array, norms: PackedVector3Array,
		uvs: PackedVector2Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		n: Vector3, u0: float, u1: float) -> void:
	verts.append_array([a, b, c, a, c, d])
	for _k in 6:
		norms.append(n)
	uvs.append_array([
		Vector2(u0, 1.0), Vector2(u1, 1.0), Vector2(u1, 0.0),
		Vector2(u0, 1.0), Vector2(u1, 0.0), Vector2(u0, 0.0),
	])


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
