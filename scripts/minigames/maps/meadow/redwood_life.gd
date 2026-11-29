extends Node3D
## Dynamic wilderness life & interactive physics controller for REDWOOD VALLEY.
##
## Implements 8 bespoke systems anchored directly to RedwoodCourse.landmarks:
##   1. Broken Bridge weight-balanced chasm jump & fall-setback physics (60 Hz)
##   2. ~2,700 wind-swaying instanced 3D ferns & wild autumn grass tufts
##   3. Falling autumn leaf canopy + Smoky golden sunbeams + kart-triggered
##      swirling 3D ground leaf pile vortices
##   4. Splash-inducing River-Ford creek crossing & Waterfall Pass-By spray VFX
##   5. Rotating rustic Sawmill paddle waterwheel with continuous water splash
##   6. 5 startling woodland bird flocks (28 birds) taking flight over the gorge
##   7. Drifting weathered cedar river logs bobbing downstream & circling pool
##   8. Swaying hanging trail lanterns, fluttering autumn banners & flexing
##      Timber Suspension Bridge planks under crossing karts

const RedwoodCourse := preload("res://scripts/minigames/maps/meadow/redwood_course.gd")
const RedwoodWorld := preload("res://scripts/minigames/maps/meadow/redwood_world.gd")
const AaaMaterials := preload("res://scripts/minigames/scenery/aaa_materials.gd")
const PropBatch := preload("res://scripts/minigames/scenery/prop_batch.gd")
const SceneryKit := preload("res://scripts/minigames/scenery/scenery_kit.gd")
const RibbonTrack := preload("res://scripts/minigames/tiles/ribbon_track.gd")

const SETBACK_DISTANCE_M: float = 42.0
const SEED: int = 20261128

var _race: Node3D = null
var _spline: RefCounted = null
var _landmarks: Dictionary = {}
var _time: float = 0.0
var _is_headless: bool = false

# 1. Broken Bridge Chasm Physics state
var _bridge_site: Dictionary = {}
var _launch_cooldowns: Dictionary = {}
var _pad_cooldowns: Dictionary = {}
var _active_jumpers: Dictionary = {}

# 3. Kart-triggered swirling ground leaf piles
var _leaf_piles: Array[Dictionary] = []
var _vortex_leaves: Array[Dictionary] = []

# 4. Pooled water-splash emitters for Creek Ford & Waterfall Pass-By
var _splash_pool: Array[GPUParticles3D] = []
var _splash_idx: int = 0
var _splash_cooldowns: Dictionary = {}

# 5. Sawmill rotating waterwheel pivot
var _waterwheel_pivot: Node3D = null

# 7. Drifting cedar river logs
var _river_curve: PackedVector3Array = PackedVector3Array()
var _river_logs: Array[Dictionary] = []

# 8. Swaying hanging lanterns, fluttering banners & flexing suspension bridge planks
var _lantern_pivots: Array[Dictionary] = []
var _banner_pivots: Array[Dictionary] = []
var _bridge_planks: Array[Dictionary] = []


static func build(holder: Node3D, race: Node3D, spline: RefCounted) -> Dictionary:
	var empty: Dictionary = {"objects": 0, "draws": 0, "flora": 0, "props": 0}
	if holder == null or race == null or spline == null:
		return empty
	if holder.has_node("RedwoodLife"):
		return empty
	var node := new()
	node.name = "RedwoodLife"
	holder.add_child(node)
	return node._setup(race, spline)


func _setup(race: Node3D, spline: RefCounted) -> Dictionary:
	_race = race
	_spline = spline
	_is_headless = DisplayServer.get_name() == "headless"
	_landmarks = RedwoodCourse.landmarks(spline)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED

	var stats: Dictionary = {"objects": 0, "draws": 0, "flora": 0, "props": 0}

	_setup_broken_bridge_site()
	_build_swaying_ferns_and_grass(rng, stats)
	_build_sawmill_waterwheel(stats)
	_build_drifting_river_logs(rng, stats)
	_build_lanterns_banners_and_flex_planks(rng, stats)
	_build_leaf_piles_sunbeams_and_canopy(rng, stats)
	_build_water_splash_pool()
	_build_startling_bird_flocks(stats)

	set_physics_process(true)
	set_process(not _is_headless)

	stats["objects"] = int(stats["flora"]) + int(stats["props"]) + 48
	stats["draws"] = _count_draws(self)
	return stats


# --------------------------------------------------------------------------
# 1. Broken Bridge Weight-Balanced Chasm Launch & Fall-Setback Physics
# --------------------------------------------------------------------------


func _setup_broken_bridge_site() -> void:
	var bb: Dictionary = _landmarks["broken_bridge"] as Dictionary
	var take_fr: Dictionary = bb["takeoff_frame"] as Dictionary
	var take_pos: Vector3 = take_fr["position"] as Vector3
	var fw: Vector3 = take_fr["forward"] as Vector3
	fw.y = 0.0
	fw = fw.normalized() if fw.length_squared() > 0.001 else Vector3.BACK
	var right: Vector3 = fw.cross(Vector3.UP).normalized()
	var total: float = maxf(float(_spline.total_length), 1.0)
	var s_from: float = float(bb["from_s"])
	var s_to: float = float(bb["to_s"])
	_bridge_site = {
		"s_takeoff": s_from,
		"s_landing": s_to,
		"s_setback": fposmod(s_from - SETBACK_DISTANCE_M, total),
		"gap_len": maxf(s_to - s_from, 14.0),
		"deck_y": take_pos.y + RibbonTrack.ROAD_SURFACE,
		"lip_pos": Vector3(take_pos.x, take_pos.y + RibbonTrack.ROAD_SURFACE, take_pos.z),
		"forward": fw,
		"right": right,
		"half_width": float(take_fr["half_width"]),
	}


static func required_speed_for(cart: Node3D) -> float:
	if cart == null:
		return 15.0
	var mass: float = clampf(float(cart.call("get_mass")) if cart.has_method("get_mass") else 1200.0, 45.0, 3500.0)
	var weight_t: float = clampf((mass - 45.0) / (3200.0 - 45.0), 0.0, 1.0)
	var top_spd: float = maxf(float(cart.get("max_speed")), 16.0)
	return top_spd * lerpf(0.62, 0.54, weight_t)


func _physics_process(delta: float) -> void:
	if _race == null or not is_instance_valid(_race) or _bridge_site.is_empty():
		return

	# Tick cooldowns & sustained jump arcs
	for key: int in _launch_cooldowns.keys():
		var rem: float = float(_launch_cooldowns[key]) - delta
		if rem <= 0.0:
			_launch_cooldowns.erase(key)
		else:
			_launch_cooldowns[key] = rem
	for key: int in _pad_cooldowns.keys():
		var rem: float = float(_pad_cooldowns[key]) - delta
		if rem <= 0.0:
			_pad_cooldowns.erase(key)
		else:
			_pad_cooldowns[key] = rem
	for key: int in _active_jumpers.keys():
		var jinfo: Dictionary = _active_jumpers[key] as Dictionary
		var rem: float = float(jinfo.get("timer", 0.0)) - delta
		if rem <= 0.0:
			_active_jumpers.erase(key)
		else:
			jinfo["timer"] = rem

	var carts: Array[CharacterBody3D] = _collect_local_carts()
	var player_cart: CharacterBody3D = _race.get("_cart") as CharacterBody3D

	var lip: Vector3 = _bridge_site["lip_pos"] as Vector3
	var fw: Vector3 = _bridge_site["forward"] as Vector3
	var right: Vector3 = _bridge_site["right"] as Vector3
	var deck_y: float = float(_bridge_site["deck_y"])
	var gap_len: float = float(_bridge_site["gap_len"])
	var hw: float = float(_bridge_site["half_width"])

	for cart: CharacterBody3D in carts:
		var cid: int = cart.get_instance_id()
		var pos: Vector3 = cart.global_position

		# Maintain clean horizontal speed through the ballistic jump arc
		if _active_jumpers.has(cid):
			var jinfo: Dictionary = _active_jumpers[cid] as Dictionary
			var jfw: Vector3 = jinfo["fw"] as Vector3
			var jspd: float = float(jinfo["horiz_speed"])
			var cur_fwd: float = cart.velocity.dot(jfw)
			if cur_fwd < jspd:
				cart.velocity += jfw * (jspd - cur_fwd)

		var rel: Vector3 = pos - lip
		var along: float = rel.x * fw.x + rel.z * fw.z
		var lat: float = rel.x * right.x + rel.z * right.z
		if absf(lat) > hw + 4.5:
			continue

		# 1. AI Bot Approach Boost Intelligence
		if bool(cart.get("ai_mode")) and along >= -48.0 and along <= 1.2:
			cart.set("ai_boost", true)
			cart.set("ai_throttle", 1.0)
			cart.set("ai_brake", 0.0)

		# 2. Approach Golden Chevron Boost Strip (-32.5 .. -23.5 m before takeoff)
		if along >= -32.5 and along <= -23.5 and absf(lat) <= 4.4 \
				and absf(pos.y - deck_y) < 2.6 and not _pad_cooldowns.has(cid):
			_pad_cooldowns[cid] = 1.2
			var boost_target: float = maxf(float(cart.get("max_speed")) * 1.22, required_speed_for(cart) * 1.30)
			var cur_fwd: float = cart.velocity.dot(fw)
			if cur_fwd < boost_target:
				cart.velocity += fw * (boost_target - cur_fwd)
			cart.set("_pad_burst_timer", 0.65)

		# 3. Takeoff Lip Weight-Balanced Ballistic Launch (-2.6 .. +1.2 m from lip)
		if along >= -2.6 and along <= 1.2 and pos.y >= deck_y - 1.1 \
				and not _launch_cooldowns.has(cid):
			var raw_fwd: float = cart.velocity.dot(fw)
			var fwd_speed: float = maxf(raw_fwd, 0.0)
			var req_speed: float = required_speed_for(cart)
			_launch_cooldowns[cid] = 1.4
			if fwd_speed >= req_speed:
				var mass: float = clampf(float(cart.call("get_mass")) if cart.has_method("get_mass") else 1200.0, 45.0, 3500.0)
				var weight_t: float = clampf((mass - 45.0) / (3200.0 - 45.0), 0.0, 1.0)
				var target_horiz: float = maxf(fwd_speed * lerpf(1.30, 1.58, weight_t), 27.6)
				var lat_vel: Vector3 = cart.velocity - fw * raw_fwd
				lat_vel.y = 0.0
				var launch_vy: float = maxf(cart.velocity.y, lerpf(8.8, 9.8, weight_t))
				cart.set("_pad_burst_timer", 0.80)
				cart.velocity = fw * target_horiz + lat_vel * 0.25 + Vector3.UP * launch_vy
				_active_jumpers[cid] = {
					"fw": fw,
					"horiz_speed": target_horiz,
					"timer": 0.72,
				}
				if cart == player_cart and _race.has_method("_toast"):
					_race.call("_toast", "GORGE BRIDGE LEAP!  ·  %.0f KM/H" % (fwd_speed * 3.6), 1.4)
			elif fwd_speed > 0.4:
				# Crawled onto the broken bridge too slowly -> tip into the gorge!
				_active_jumpers.erase(cid)
				var drop_pos: Vector3 = lip + fw * 2.2 + right * clampf(lat, -hw * 0.68, hw * 0.68)
				drop_pos.y = deck_y + 0.35
				cart.global_position = drop_pos
				cart.velocity = fw * clampf(fwd_speed, 5.0, 8.5) + Vector3.UP * -5.8

		# 4. Gorge River Fall Detection & Smooth Setback Penalty
		if along >= -0.4 and along <= gap_len + 0.8 and pos.y < deck_y - 2.2:
			_setback_fallen_cart(cart, player_cart)


func _setback_fallen_cart(cart: CharacterBody3D, player_cart: CharacterBody3D) -> void:
	var s_setback: float = float(_bridge_site["s_setback"])
	var s_takeoff: float = float(_bridge_site["s_takeoff"])
	var cid: int = cart.get_instance_id()
	_launch_cooldowns[cid] = 1.0
	_pad_cooldowns.erase(cid)
	_active_jumpers.erase(cid)

	if cart == player_cart:
		if _race.has_method("_safe_respawn_transform"):
			cart.global_transform = _race.call("_safe_respawn_transform", s_setback) as Transform3D
		if cart.has_method("reset_for_respawn"):
			cart.call("reset_for_respawn")
		cart.velocity = Vector3.ZERO
		var rig: Node = cart.get_node_or_null("CameraArm")
		if rig != null and rig.has_method("reset_camera"):
			rig.call("reset_camera")
		var cur_unwrapped: float = float(_race.get("_unwrapped"))
		_race.set("_unwrapped", maxf(cur_unwrapped - (SETBACK_DISTANCE_M + 8.0), 0.0))
		_race.set("_prev_s", s_setback)
		_race.set("_skip_progress", true)
		_race.set("_off_timer", 0.0)
		_race.set("_air_time", 0.0)
		_race.set("_fall_speed", 0.0)
		if _race.has_method("_toast"):
			_race.call("_toast",
				"SPLASHED IN THE GORGE!  ·  NEED %.0f+ KM/H TO CLEAR!" % (required_speed_for(cart) * 3.6), 2.4)
		return

	var rivals: Variant = _race.get("_rivals")
	if rivals is Array:
		for entry: Variant in rivals as Array:
			if entry is Dictionary and (entry as Dictionary).get("node") == cart:
				var r_dict: Dictionary = entry as Dictionary
				var lateral: float = float(r_dict.get("offset", 0.0))
				if _race.has_method("_track_transform"):
					cart.global_transform = _race.call("_track_transform", s_setback, lateral, 0.25) as Transform3D
				if cart.has_method("reset_for_respawn"):
					cart.call("reset_for_respawn")
				cart.velocity = Vector3.ZERO
				var r_prog: float = float(r_dict.get("progress", s_takeoff))
				r_dict["progress"] = maxf(r_prog - (SETBACK_DISTANCE_M + 8.0), 0.0)
				break


# --------------------------------------------------------------------------
# 2. ~2,700 Wind-Swaying Instanced 3D Ferns & Wild Autumn Grass Tufts
# --------------------------------------------------------------------------


func _build_swaying_ferns_and_grass(rng: RandomNumberGenerator, stats: Dictionary) -> void:
	var total: float = float(_landmarks["total_length"])
	var river_pts: Array[Vector3] = []
	for pt: Variant in _landmarks.get("river_points", []) as Array:
		if pt is Vector3:
			river_pts.append(pt as Vector3)
	var bb: Dictionary = _landmarks["broken_bridge"] as Dictionary
	var gap_from: float = float(bb["from_s"])
	var gap_to: float = float(bb["to_s"])

	var fern_xfs: Array = []
	var grass_xfs: Array = []

	# Walk both track margins placing swaying ferns & wild autumn grass tufts
	# strictly outside the drivable road (hw + 3.8 m .. hw + 11.5 m) and grounded
	# cleanly onto the sculpted terrain so ZERO green foliage ever pokes onto or
	# floats beside banked mountain curves or the River-Ford split road!
	var s: float = 0.0
	while s < total:
		var in_bridge: bool = (s >= gap_from - 14.0 and s <= gap_to + 14.0) \
			or (s >= total * 0.878 and s <= total * 0.948) \
			or (s >= total * 0.955 and s <= total * 0.986)
		if not in_bridge:
			var fr: Dictionary = _spline.sample(s)
			var pos: Vector3 = fr["position"] as Vector3
			var fwd: Vector3 = fr["forward"] as Vector3
			var flat_r: Vector3 = fr["flat_right"] as Vector3
			var banked_r: Vector3 = fr["right"] as Vector3
			var hw: float = float(fr["half_width"])
			var is_elevated_climb: bool = pos.y > 6.5
			for side: float in [-1.0, 1.0]:
				# Never spawn floating ferns/grass off the steep elevated LEFT cliff edge!
				if is_elevated_climb and side < 0.0:
					continue
				var edge_y: float = (pos + banked_r * (side * (hw + 1.0))).y
				# Lush woodland ferns well clear of road corridor (max radius ~2.1 m vs 3.8+ m offset)
				for _f in 2:
					var lat: float = hw + rng.randf_range(3.8, 8.8)
					var along_j: float = rng.randf_range(-2.6, 2.6)
					var fp: Vector3 = pos + flat_r * (side * lat) + fwd * along_j
					if float(_spline.plan_distance(fp)) < hw + 3.6:
						continue
					var s_info_f: Dictionary = RedwoodWorld.split_route_closest(fp.x, fp.z, _spline)
					if float(s_info_f["distance"]) < float(s_info_f["half_width"]) + 3.6:
						continue
					var fy: float = RedwoodWorld.sculpted_terrain_height_at(fp.x, fp.z, _spline, river_pts) - 0.10
					if is_elevated_climb:
						fy = minf(fy, edge_y - 0.65)
					var sc: float = rng.randf_range(0.95, 1.55)
					fern_xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(fp.x, fy, fp.z)))
				# Wild autumn golden-green grass tufts further along the woodland verge
				for _g in 2:
					var lat_g: float = hw + rng.randf_range(4.0, 11.5)
					var along_g: float = rng.randf_range(-2.8, 2.8)
					var gp: Vector3 = pos + flat_r * (side * lat_g) + fwd * along_g
					if float(_spline.plan_distance(gp)) < hw + 3.6:
						continue
					var s_info_g: Dictionary = RedwoodWorld.split_route_closest(gp.x, gp.z, _spline)
					if float(s_info_g["distance"]) < float(s_info_g["half_width"]) + 3.6:
						continue
					var gy: float = RedwoodWorld.sculpted_terrain_height_at(gp.x, gp.z, _spline, river_pts) - 0.08
					if is_elevated_climb:
						gy = minf(gy, edge_y - 0.60)
					var sc_g: float = rng.randf_range(1.05, 1.85)
					grass_xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc_g, sc_g * rng.randf_range(0.9, 1.3), sc_g)), Vector3(gp.x, gy, gp.z)))
		s += 6.2

	# Additional ferns & tall grass framing the riverbanks & Waterfall Plunge Pool!
	for i in range(river_pts.size() - 1):
		var a: Vector3 = river_pts[i]
		var b: Vector3 = river_pts[i + 1]
		var dir: Vector3 = (b - a).normalized()
		var side_v: Vector3 = dir.cross(Vector3.UP).normalized()
		for step_k in 8:
			var pt: Vector3 = a.lerp(b, float(step_k) / 8.0)
			for s_sgn: float in [-1.0, 1.0]:
				var bank_p: Vector3 = pt + side_v * (s_sgn * rng.randf_range(16.0, 25.0))
				if float(_spline.plan_distance(bank_p)) < 14.5:
					continue
				var s_info_b: Dictionary = RedwoodWorld.split_route_closest(bank_p.x, bank_p.z, _spline)
				if float(s_info_b["distance"]) < float(s_info_b["half_width"]) + 4.2:
					continue
				bank_p.y = RedwoodWorld.sculpted_terrain_height_at(bank_p.x, bank_p.z, _spline, river_pts) - 0.12
				var sc_b: float = rng.randf_range(1.1, 1.8)
				if step_k % 2 == 0:
					fern_xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc_b), bank_p))
				else:
					grass_xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc_b), bank_p))

	var fern_mat: ShaderMaterial = AaaMaterials.grass_material(
		_race, Color("1f4d1a"), Color("6fa82f"), Color("8ec43b"), 0.0, 0.85, 0.24)
	var grass_mat: ShaderMaterial = AaaMaterials.grass_material(
		_race, Color("3c591e"), Color("c49b34"), Color("d9ad3c"), 0.0, 0.72, 0.30)

	AaaMaterials.spawn_foliage_field(self, "RedwoodSwayingFerns", fern_xfs, fern_mat, true)
	AaaMaterials.spawn_foliage_field(self, "RedwoodWildAutumnGrass", grass_xfs, grass_mat, false)
	stats["flora"] = fern_xfs.size() + grass_xfs.size()


# --------------------------------------------------------------------------
# 3. Falling Autumn Leaf Canopy, Smoky Sunbeams & Kart-Triggered Leaf Swirls
# --------------------------------------------------------------------------


func _build_leaf_piles_sunbeams_and_canopy(rng: RandomNumberGenerator, stats: Dictionary) -> void:
	var total: float = float(_landmarks["total_length"])

	# A. 10 Soft Golden Smoky Mountain Sunbeams slanting down through redwoods
	var beam_mat: ShaderMaterial = AaaMaterials.beam_material(Color("ffe6b0"), 0.17)
	var beam_cyl := CylinderMesh.new()
	beam_cyl.top_radius = 4.5
	beam_cyl.bottom_radius = 16.0
	beam_cyl.height = 82.0
	beam_cyl.radial_segments = 12
	beam_cyl.cap_top = false
	beam_cyl.cap_bottom = false
	var beam_fracs: Array[float] = [0.05, 0.16, 0.28, 0.41, 0.54, 0.62, 0.73, 0.84, 0.91, 0.96]
	for b_i in beam_fracs.size():
		var fr: Dictionary = _spline.sample(total * beam_fracs[b_i])
		var bp: Vector3 = (fr["position"] as Vector3) + (fr["flat_right"] as Vector3) * rng.randf_range(-16.0, 14.0)
		var mi := MeshInstance3D.new()
		mi.name = "SmokySunbeam_%d" % b_i
		mi.mesh = beam_cyl
		mi.material_override = beam_mat
		mi.position = bp + Vector3(-14.0, 34.0, -10.0)
		mi.rotation_degrees = Vector3(26.0, 32.0, -18.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		stats["props"] = int(stats["props"]) + 1

	# B. Falling Autumn Leaf Canopy GPU particles drifting across the valley
	if not _is_headless:
		var canopy_anchors: Array[Vector3] = [
			(_spline.sample(65.0)["position"] as Vector3) + Vector3.UP * 22.0,
			(_spline.sample(total * 0.28)["position"] as Vector3) + Vector3.UP * 24.0,
			(_spline.sample(total * 0.56)["position"] as Vector3) + Vector3.UP * 24.0,
			(_spline.sample(total * 0.97)["position"] as Vector3) + Vector3.UP * 20.0,
		]
		for c_i in canopy_anchors.size():
			_spawn_falling_leaf_canopy(canopy_anchors[c_i], c_i)

	# C. 14 Fallen Autumn Leaf Pile Zones along the dirt trail that erupt into
	#    live 3D swirling leaf vortices whenever any kart races through them!
	var pile_batch := PropBatch.new()
	var leaf_cols: Array[Color] = [Color("cf3119"), Color("e6631c"), Color("f5a623"), Color("f7cf3b")]
	var pile_fracs: Array[float] = [
		0.03, 0.09, 0.17, 0.24, 0.32, 0.40, 0.48,
		0.56, 0.64, 0.71, 0.76, 0.85, 0.95, 0.99,
	]
	for p_i in pile_fracs.size():
		var fr: Dictionary = _spline.sample(total * pile_fracs[p_i])
		var pos: Vector3 = fr["position"] as Vector3
		var r: Vector3 = fr["right"] as Vector3
		var u: Vector3 = fr["up"] as Vector3
		var hw: float = float(fr["half_width"])
		var side: float = -1.0 if p_i % 2 == 0 else 1.0
		var center: Vector3 = pos + r * (side * hw * 0.55) + u * (RibbonTrack.ROAD_SURFACE + 0.04)
		for _l in 12:
			var lp: Vector3 = center + r * rng.randf_range(-2.6, 2.6) + (fr["forward"] as Vector3) * rng.randf_range(-4.2, 4.2)
			var lxf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU), lp)
			pile_batch.add_box(lxf, Vector3(rng.randf_range(0.32, 0.58), 0.05, rng.randf_range(0.24, 0.46)),
				leaf_cols[rng.randi() % leaf_cols.size()])
		_leaf_piles.append({
			"pos": center,
			"cooldown": 0.0,
		})
	pile_batch.flush_to(self, "TrailFallenLeafPiles", false, SceneryKit.vertex_material())

	# Pooled 3D swirling vortex leaf meshes triggered by karts hitting leaf piles
	if not _is_headless:
		var leaf_tex: Texture2D = load("res://assets/textures/foliage/drifting_leaf.png") as Texture2D \
			if ResourceLoader.exists("res://assets/textures/foliage/drifting_leaf.png") else null
		var leaf_quad := QuadMesh.new()
		leaf_quad.size = Vector2(0.54, 0.44)
		for v_i in 56:
			var mi := MeshInstance3D.new()
			mi.mesh = leaf_quad
			var lm := StandardMaterial3D.new()
			lm.albedo_color = leaf_cols[v_i % leaf_cols.size()]
			if leaf_tex != null:
				lm.albedo_texture = leaf_tex
				lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			lm.cull_mode = BaseMaterial3D.CULL_DISABLED
			lm.roughness = 0.65
			mi.material_override = lm
			mi.visible = false
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_vortex_leaves.append({
				"node": mi,
				"active": false,
				"center": Vector3.ZERO,
				"vel": Vector3.ZERO,
				"angle": 0.0,
				"radius": 1.0,
				"life": 0.0,
				"max_life": 1.4,
				"spin": rng.randf_range(5.0, 10.5),
			})


func _spawn_falling_leaf_canopy(pos: Vector3, idx: int) -> void:
	var p := GPUParticles3D.new()
	p.name = "FallingAutumnLeaves_%d" % idx
	p.position = pos
	p.amount = 140
	p.lifetime = 6.5
	p.preprocess = 3.5
	p.visibility_aabb = AABB(Vector3(-85.0, -36.0, -85.0), Vector3(170.0, 54.0, 170.0))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(68.0, 6.0, 68.0)
	pm.direction = Vector3(0.35, -1.0, 0.20)
	pm.spread = 36.0
	pm.initial_velocity_min = 2.0
	pm.initial_velocity_max = 4.2
	pm.gravity = Vector3(0.4, -1.1, 0.25)
	pm.angular_velocity_min = -120.0
	pm.angular_velocity_max = 120.0
	pm.scale_min = 0.35
	pm.scale_max = 0.72
	var grad := Gradient.new()
	grad.set_color(0, Color("d43519"))
	grad.add_point(0.35, Color("eb6b1c"))
	grad.add_point(0.70, Color("f5a922"))
	grad.set_color(1, Color("f7d446"))
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	pm.color_initial_ramp = gtex
	p.process_material = pm

	var quad := QuadMesh.new()
	quad.size = Vector2(0.68, 0.56)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.roughness = 0.70
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if ResourceLoader.exists("res://assets/textures/foliage/drifting_leaf.png"):
		mat.albedo_texture = load("res://assets/textures/foliage/drifting_leaf.png") as Texture2D
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.35
	quad.material = mat
	p.draw_pass_1 = quad
	add_child(p)


# --------------------------------------------------------------------------
# 4. Splash-Inducing Creek Crossing & Waterfall Spray VFX Pool
# --------------------------------------------------------------------------


func _build_water_splash_pool() -> void:
	if _is_headless:
		return
	var quad := QuadMesh.new()
	quad.size = Vector2(0.62, 0.62)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	if ResourceLoader.exists("res://assets/textures/foliage/dust_puff.png"):
		mat.albedo_texture = load("res://assets/textures/foliage/dust_puff.png") as Texture2D
	quad.material = mat

	for i in 8:
		var p := GPUParticles3D.new()
		p.name = "WaterSplashBurst_%d" % i
		p.one_shot = true
		p.explosiveness = 0.82
		p.amount = 28
		p.lifetime = 0.65
		p.emitting = false
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = 1.2
		pm.direction = Vector3(0.0, 1.0, 0.0)
		pm.spread = 58.0
		pm.initial_velocity_min = 4.2
		pm.initial_velocity_max = 9.5
		pm.gravity = Vector3(0.0, -14.0, 0.0)
		pm.scale_min = 0.6
		pm.scale_max = 1.6
		var grad := Gradient.new()
		grad.set_color(0, Color(0.92, 0.98, 1.0, 0.88))
		grad.set_color(1, Color(0.86, 0.96, 1.0, 0.0))
		var gtex := GradientTexture1D.new()
		gtex.gradient = grad
		pm.color_ramp = gtex
		p.process_material = pm
		p.draw_pass_1 = quad
		add_child(p)
		_splash_pool.append(p)


# --------------------------------------------------------------------------
# 5. Rotating Rustic Sawmill Waterwheel + Continuous River Splash
# --------------------------------------------------------------------------


func _build_sawmill_waterwheel(stats: Dictionary) -> void:
	var sm: Dictionary = _landmarks["sawmill"] as Dictionary
	var wheel_pos: Vector3 = sm["wheel_pos"] as Vector3
	var sm_yaw: float = float(sm["yaw"])

	var holder := Node3D.new()
	holder.name = "SawmillWaterwheelMount"
	holder.position = wheel_pos
	holder.rotation.y = sm_yaw
	add_child(holder)

	_waterwheel_pivot = Node3D.new()
	_waterwheel_pivot.name = "SawmillWaterwheelSpinner"
	holder.add_child(_waterwheel_pivot)

	var wb := PropBatch.new()
	var timber_mat: StandardMaterial3D = AaaMaterials.textured_material(
		"bark_diff.jpg", "bark_nor.jpg", Color("f0e4d6"), Vector3(0.4, 0.4, 0.4), 0.82, 0.0, true)
	var radius: float = 3.55
	# Central heavy timber axle hub
	wb.add_cylinder(Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3.ZERO), 0.55, 2.8, 10, Color("4d2d18"))
	# 12 radial wooden spokes, dual rim rings & wide water-catching paddle boards
	for i in 12:
		var ang: float = TAU * float(i) / 12.0
		var c: float = cos(ang)
		var sn: float = sin(ang)
		var spoke_xf := Transform3D(Basis(Vector3.RIGHT, ang), Vector3(0.0, sn * radius * 0.5, c * radius * 0.5))
		wb.add_box(spoke_xf, Vector3(0.24, 0.24, radius), Color("683e22"))
		# Paddle blade at the rim
		var pad_xf := Transform3D(Basis(Vector3.RIGHT, ang), Vector3(0.0, sn * radius, c * radius))
		wb.add_box(pad_xf, Vector3(1.85, 0.22, 0.92), Color("7f4e2c"))
		# Twin outer wheel rim segments
		var ang_next: float = TAU * float(i + 1) / 12.0
		var mid_a: float = (ang + ang_next) * 0.5
		for side_x: float in [-0.78, 0.78]:
			var rim_xf := Transform3D(Basis(Vector3.RIGHT, mid_a), Vector3(side_x, sin(mid_a) * (radius - 0.15), cos(mid_a) * (radius - 0.15)))
			wb.add_box(rim_xf, Vector3(0.22, 1.95, 0.34), Color("5b351c"))
	wb.flush_to(_waterwheel_pivot, "WaterwheelMesh", true, timber_mat)
	stats["props"] = int(stats["props"]) + 14

	# Continuous whitewater splash droplets tumbling off the spinning wheel!
	if not _is_headless:
		var p := GPUParticles3D.new()
		p.name = "WaterwheelSplashSpray"
		p.position = Vector3(0.0, -2.6, 0.8)
		p.amount = 42
		p.lifetime = 1.15
		p.preprocess = 1.0
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(1.1, 0.5, 1.4)
		pm.direction = Vector3(0.0, 0.7, 0.7)
		pm.spread = 45.0
		pm.initial_velocity_min = 2.2
		pm.initial_velocity_max = 5.4
		pm.gravity = Vector3(0.0, -9.8, 0.0)
		pm.scale_min = 0.45
		pm.scale_max = 1.25
		var grad := Gradient.new()
		grad.set_color(0, Color(0.94, 0.99, 1.0, 0.85))
		grad.set_color(1, Color(0.88, 0.97, 1.0, 0.0))
		var gtex := GradientTexture1D.new()
		gtex.gradient = grad
		pm.color_ramp = gtex
		p.process_material = pm
		var quad := QuadMesh.new()
		quad.size = Vector2(0.68, 0.68)
		var smat := StandardMaterial3D.new()
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		smat.billboard_keep_scale = true
		smat.vertex_color_use_as_albedo = true
		if ResourceLoader.exists("res://assets/textures/foliage/dust_puff.png"):
			smat.albedo_texture = load("res://assets/textures/foliage/dust_puff.png") as Texture2D
		quad.material = smat
		p.draw_pass_1 = quad
		holder.add_child(p)


# --------------------------------------------------------------------------
# 6. Flocking Autumn Birds Taking Flight (5 flocks / 28 woodland birds)
# --------------------------------------------------------------------------


func _build_startling_bird_flocks(stats: Dictionary) -> void:
	var total: float = float(_landmarks["total_length"])
	var f_ascent1: Dictionary = _spline.sample(total * 0.24)
	var f_summit: Dictionary = _spline.sample(total * 0.51)
	var f_bridge: Dictionary = (_landmarks["broken_bridge"] as Dictionary)["takeoff_frame"] as Dictionary
	var f_wf: Dictionary = (_landmarks["waterfall_cliff"] as Dictionary)["frame"] as Dictionary
	var f_susp: Dictionary = (_landmarks["suspension_bridge"] as Dictionary)["frame"] as Dictionary

	var sites: Array[Dictionary] = [
		{
			"pos": (f_ascent1["position"] as Vector3) - (f_ascent1["flat_right"] as Vector3) * 7.8 + Vector3.UP * 1.4,
			"count": 6, "spread": 4.0, "fly_dir": -(f_ascent1["flat_right"] as Vector3) + Vector3.UP * 0.7,
		},
		{
			"pos": (f_summit["position"] as Vector3) - (f_summit["flat_right"] as Vector3) * 8.2 + Vector3.UP * 1.4,
			"count": 6, "spread": 4.2, "fly_dir": -(f_summit["flat_right"] as Vector3) + Vector3.UP * 0.65,
		},
		{
			"pos": (f_bridge["position"] as Vector3) - (f_bridge["forward"] as Vector3) * 14.0 + Vector3.UP * 0.4,
			"count": 5, "spread": 3.4, "fly_dir": (f_bridge["forward"] as Vector3) + Vector3.UP * 0.85,
		},
		{
			"pos": (f_wf["position"] as Vector3) - (f_wf["right"] as Vector3) * (float(f_wf["half_width"]) + 1.55) + (f_wf["up"] as Vector3) * (RibbonTrack.ROAD_SURFACE + 1.55),
			"count": 6, "spread": 3.4, "fly_dir": -(f_wf["flat_right"] as Vector3) + Vector3.UP * 0.8,
		},
		{
			"pos": (f_susp["position"] as Vector3) + Vector3.UP * 0.35,
			"count": 5, "spread": 3.6, "fly_dir": Vector3(0.4, 0.85, -0.4),
		},
	]

	var flock := AaaMaterials.StartlingBirdFlock.new()
	flock.name = "RedwoodAutumnBirdFlocks"
	add_child(flock)
	flock.setup(sites, Color("b84422"), Color("f0a332"), Color("ffd458"), 30.0)
	stats["props"] = int(stats["props"]) + 28


# --------------------------------------------------------------------------
# 7. Drifting Weathered Cedar River Logs
# --------------------------------------------------------------------------


func _build_drifting_river_logs(rng: RandomNumberGenerator, stats: Dictionary) -> void:
	var river_pts: Array[Vector3] = []
	for pt: Variant in _landmarks.get("river_points", []) as Array:
		if pt is Vector3:
			river_pts.append(pt as Vector3)
	for i in range(river_pts.size() - 1):
		var a: Vector3 = river_pts[i]
		var b: Vector3 = river_pts[i + 1]
		for k in 8:
			_river_curve.append(a.lerp(b, float(k) / 8.0))
	_river_curve.append(river_pts[river_pts.size() - 1])

	var bark_mat: StandardMaterial3D = AaaMaterials.textured_material(
		"pinebark_diff.jpg", "pinebark_nor.jpg", Color("965834"), Vector3(0.4, 0.4, 0.4), 0.86, 0.0, false)
	var log_cyl := CylinderMesh.new()
	log_cyl.top_radius = 0.46
	log_cyl.bottom_radius = 0.54
	log_cyl.height = 5.6
	log_cyl.radial_segments = 8

	for i in 9:
		var mi := MeshInstance3D.new()
		mi.name = "DriftingCedarLog_%d" % i
		mi.mesh = log_cyl
		mi.material_override = bark_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_river_logs.append({
			"node": mi,
			"t": float(i) / 9.0,
			"speed": rng.randf_range(0.014, 0.022),
			"lat": rng.randf_range(-5.5, 5.5),
			"phase": rng.randf() * TAU,
			"is_pool": i >= 6,
		})
		stats["props"] = int(stats["props"]) + 1


# --------------------------------------------------------------------------
# 8. Swaying Hanging Trail Lanterns, Fluttering Banners & Flexing Bridge Planks
# --------------------------------------------------------------------------


func _build_lanterns_banners_and_flex_planks(rng: RandomNumberGenerator, stats: Dictionary) -> void:
	var total: float = float(_landmarks["total_length"])
	var river_pts: Array[Vector3] = []
	for pt: Variant in _landmarks.get("river_points", []) as Array:
		if pt is Vector3:
			river_pts.append(pt as Vector3)
	var timber_mat: StandardMaterial3D = AaaMaterials.textured_material(
		"bark_diff.jpg", "bark_nor.jpg", Color("f0e4d6"), Vector3(0.35, 0.35, 0.35), 0.82, 0.0, true)
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color("ffd55e")
	glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.emission_enabled = true
	glow_mat.emission = Color("ffc83d")
	glow_mat.emission_energy_multiplier = 2.6

	# A. 12 Swaying Hanging Trail Lanterns on grounded cedar bracket posts
	#    (clear of Waterfall Bridge, Suspension Bridge, and elevated cliff drop-offs!)
	var lantern_fracs: Array[float] = [0.015, 0.05, 0.11, 0.21, 0.34, 0.46, 0.53, 0.61, 0.78, 0.84, 0.866, 0.992]
	var lantern_cyl := CylinderMesh.new()
	lantern_cyl.top_radius = 0.24
	lantern_cyl.bottom_radius = 0.18
	lantern_cyl.height = 0.52
	lantern_cyl.radial_segments = 6
	var hook_batch := PropBatch.new()
	for l_i in lantern_fracs.size():
		var fr: Dictionary = _spline.sample(total * lantern_fracs[l_i])
		var pos: Vector3 = fr["position"] as Vector3
		var flat_r: Vector3 = fr["flat_right"] as Vector3
		var br: Vector3 = fr["right"] as Vector3
		var hw: float = float(fr["half_width"])
		# On elevated mountain climb/descent keep posts on solid RIGHT shoulder!
		var side: float = 1.0 if pos.y > 6.5 else (-1.0 if l_i % 2 == 0 else 1.0)
		var edge_p: Vector3 = pos + br * (side * (hw + 2.35))
		var ground_y: float = RedwoodWorld.sculpted_terrain_height_at(edge_p.x, edge_p.z, _spline, river_pts)
		var base_y: float = minf(edge_p.y - 0.35, ground_y - 0.8)
		var top_y: float = edge_p.y + 4.85
		var post_h: float = maxf(top_y - base_y, 5.2)
		var post_p := Vector3(edge_p.x, edge_p.y, edge_p.z)
		hook_batch.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(post_p.x, base_y + post_h * 0.5, post_p.z)),
			0.16, post_h, 6, Color("5a361d"))
		hook_batch.add_box(Transform3D(Basis.IDENTITY, Vector3(post_p.x, top_y - 0.25, post_p.z) - flat_r * (side * 0.75)),
			Vector3(1.5, 0.16, 0.16), Color("5a361d"))

		var pivot := Node3D.new()
		pivot.name = "SwayingLantern_%d" % l_i
		pivot.position = Vector3(post_p.x, top_y - 0.35, post_p.z) - flat_r * (side * 1.35)
		add_child(pivot)
		var lmesh := MeshInstance3D.new()
		lmesh.mesh = lantern_cyl
		lmesh.position = Vector3(0.0, -0.58, 0.0)
		lmesh.material_override = glow_mat
		lmesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(lmesh)
		_lantern_pivots.append({"node": pivot, "phase": rng.randf() * TAU, "amp": rng.randf_range(0.10, 0.18)})
		stats["props"] = int(stats["props"]) + 1
	hook_batch.flush_to(self, "HangingLanternHooks", false, timber_mat)

	# B. 8 Fluttering Crimson & Gold Autumn Trail Banners (strictly grounded & clear
	#    of bridges and the River-Ford split exit!)
	var banner_fracs: Array[float] = [0.025, 0.075, 0.125, 0.515, 0.530, 0.745, 0.950, 0.990]
	var flag_mesh := BoxMesh.new()
	flag_mesh.size = Vector3(0.08, 1.85, 2.8)
	var pole_batch := PropBatch.new()
	for b_i in banner_fracs.size():
		var fr: Dictionary = _spline.sample(total * banner_fracs[b_i])
		var pos: Vector3 = fr["position"] as Vector3
		var br: Vector3 = fr["right"] as Vector3
		var hw: float = float(fr["half_width"])
		var side: float = 1.0 if pos.y > 6.5 else (1.0 if b_i % 2 == 0 else -1.0)
		var bp: Vector3 = pos + br * (side * (hw + 3.2))
		var ground_y: float = RedwoodWorld.sculpted_terrain_height_at(bp.x, bp.z, _spline, river_pts)
		var pole_bot: float = minf(bp.y - 0.6, ground_y - 1.2)
		var pole_top: float = bp.y + 6.4
		var pole_h: float = maxf(pole_top - pole_bot, 6.8)
		pole_batch.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(bp.x, pole_bot + pole_h * 0.5, bp.z)),
			0.12, pole_h, 6, Color("5a371e"))

		var piv := Node3D.new()
		piv.name = "AutumnBanner_%d" % b_i
		piv.position = Vector3(bp.x, bp.y + 5.2, bp.z)
		add_child(piv)
		var fm := MeshInstance3D.new()
		fm.mesh = flag_mesh
		fm.position = Vector3(0.0, 0.0, 1.4)
		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = Color("d1351b") if b_i % 2 == 0 else Color("f2a824")
		fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		fmat.roughness = 0.75
		fm.material_override = fmat
		fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piv.add_child(fm)
		_banner_pivots.append({"node": piv, "phase": rng.randf() * TAU, "base_yaw": rng.randf_range(-0.4, 0.4)})
		stats["props"] = int(stats["props"]) + 1
	pole_batch.flush_to(self, "AutumnBannerPoles", false, timber_mat)

	# C. Flexing Timber Suspension Bridge Deck Planks (visibly dip/bounce under karts!)
	var sb: Dictionary = _landmarks["suspension_bridge"] as Dictionary
	var s_from: float = float(sb["from_s"])
	var s_to: float = float(sb["to_s"])
	var plank_mesh := BoxMesh.new()
	plank_mesh.size = Vector3(16.0, 0.14, 3.2)
	var plank_mat: StandardMaterial3D = AaaMaterials.textured_material(
		"bark_diff.jpg", "bark_nor.jpg", Color("8a5934"), Vector3(0.5, 0.5, 0.5), 0.80)
	for pk_i in 10:
		var t: float = (float(pk_i) + 0.5) / 10.0
		var fr: Dictionary = _spline.sample(lerpf(s_from, s_to, t))
		var pos: Vector3 = fr["position"] as Vector3
		var fwd: Vector3 = fr["forward"] as Vector3
		var r_v: Vector3 = fr["right"] as Vector3
		var u_v: Vector3 = fr["up"] as Vector3
		var base_p: Vector3 = pos + u_v * (RibbonTrack.ROAD_SURFACE + 0.025)
		var mi := MeshInstance3D.new()
		mi.name = "FlexBridgePlank_%d" % pk_i
		mi.mesh = plank_mesh
		mi.material_override = plank_mat
		mi.transform = Transform3D(Basis(r_v, u_v, -fwd), base_p)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_bridge_planks.append({
			"node": mi,
			"base_y": base_p.y,
			"pos": base_p,
			"dip": 0.0,
			"vel": 0.0,
		})
		stats["props"] = int(stats["props"]) + 1


# --------------------------------------------------------------------------
# Per-Frame Visual Animation Loop (skipped cleanly in --headless)
# --------------------------------------------------------------------------


func _process(delta: float) -> void:
	_time += delta
	var carts: Array[CharacterBody3D] = _collect_local_carts()

	# 5. Rotate Rustic Sawmill Waterwheel smoothly in river current
	if _waterwheel_pivot != null:
		_waterwheel_pivot.rotation.x += delta * 0.95

	# 7. Drift weathered cedar river logs downstream & swirl around Plunge Pool
	if _river_curve.size() >= 2:
		var seg_max: float = float(_river_curve.size() - 1)
		var pool_pos: Vector3 = (_landmarks["plunge_pool"] as Dictionary)["pos"] as Vector3
		for entry: Dictionary in _river_logs:
			var mi: MeshInstance3D = entry["node"] as MeshInstance3D
			var phase: float = float(entry["phase"])
			if bool(entry["is_pool"]):
				var ang: float = _time * 0.28 + phase
				var rad: float = 11.0 + sin(_time * 0.4 + phase) * 3.2
				var lp := Vector3(pool_pos.x + cos(ang) * rad, pool_pos.y + sin(_time * 2.2 + phase) * 0.14, pool_pos.z + sin(ang) * rad)
				mi.position = lp
				mi.rotation = Vector3(PI * 0.5, -ang, sin(_time * 1.7 + phase) * 0.25)
			else:
				var lt: float = fposmod(float(entry["t"]) + delta * float(entry["speed"]), 1.0)
				entry["t"] = lt
				var fidx: float = lt * seg_max
				var i0: int = clampi(int(floor(fidx)), 0, _river_curve.size() - 2)
				var frac: float = fidx - float(i0)
				var a: Vector3 = _river_curve[i0]
				var b: Vector3 = _river_curve[i0 + 1]
				var dir: Vector3 = (b - a).normalized()
				var side_v: Vector3 = dir.cross(Vector3.UP).normalized()
				var pos_l: Vector3 = a.lerp(b, frac) + side_v * float(entry["lat"])
				pos_l.y += sin(_time * 2.6 + phase) * 0.15
				mi.position = pos_l
				mi.rotation = Vector3(PI * 0.5 + sin(_time * 1.9 + phase) * 0.08, atan2(-dir.x, -dir.z), sin(_time * 1.4 + phase) * 0.22)

	# 8a. Swaying hanging trail lanterns & fluttering autumn banners
	for lp: Dictionary in _lantern_pivots:
		var piv: Node3D = lp["node"] as Node3D
		var ph: float = float(lp["phase"])
		var amp: float = float(lp["amp"])
		piv.rotation.z = sin(_time * 1.85 + ph) * amp
		piv.rotation.x = cos(_time * 1.35 + ph) * (amp * 0.65)
	for bp: Dictionary in _banner_pivots:
		var piv: Node3D = bp["node"] as Node3D
		var ph: float = float(bp["phase"])
		piv.rotation.y = float(bp["base_yaw"]) + sin(_time * 3.8 + ph) * 0.24
		piv.rotation.z = cos(_time * 5.2 + ph) * 0.10

	# 8b. Flexing Timber Suspension Bridge planks under crossing karts
	for pk: Dictionary in _bridge_planks:
		var mi: MeshInstance3D = pk["node"] as MeshInstance3D
		var ppos: Vector3 = pk["pos"] as Vector3
		var target_dip: float = 0.0
		for cart: CharacterBody3D in carts:
			if cart.global_position.distance_squared_to(ppos) < 38.0:
				target_dip = -0.15
				break
		var dip: float = float(pk["dip"])
		var vel: float = float(pk["vel"])
		vel += ((target_dip - dip) * 85.0 - vel * 9.5) * delta
		dip = clampf(dip + vel * delta, -0.20, 0.06)
		pk["dip"] = dip
		pk["vel"] = vel
		mi.position.y = float(pk["base_y"]) + dip

	# 3. Kart-triggered ground leaf pile vortex eruptions
	for pile: Dictionary in _leaf_piles:
		var cd: float = maxf(float(pile["cooldown"]) - delta, 0.0)
		pile["cooldown"] = cd
		if cd <= 0.0:
			var pp: Vector3 = pile["pos"] as Vector3
			for cart: CharacterBody3D in carts:
				if cart.velocity.length_squared() > 25.0 and cart.global_position.distance_squared_to(pp) < 62.0:
					pile["cooldown"] = 1.6
					_trigger_leaf_vortex(pp, cart.velocity)
					break

	for vl: Dictionary in _vortex_leaves:
		if not bool(vl["active"]):
			continue
		var life: float = float(vl["life"]) + delta
		var max_l: float = float(vl["max_life"])
		var mi: MeshInstance3D = vl["node"] as MeshInstance3D
		if life >= max_l:
			vl["active"] = false
			mi.visible = false
			continue
		vl["life"] = life
		var frac: float = life / max_l
		var ang: float = float(vl["angle"]) + float(vl["spin"]) * delta
		vl["angle"] = ang
		var rad: float = float(vl["radius"]) + delta * 1.4
		vl["radius"] = rad
		var c_pos: Vector3 = (vl["center"] as Vector3) + (vl["vel"] as Vector3) * delta
		c_pos.y += (3.8 * (1.0 - frac) - 1.6 * frac) * delta
		vl["center"] = c_pos
		mi.position = c_pos + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		mi.rotation = Vector3(ang * 0.9, ang * 1.3, ang * 0.6)

	# 4. Splash-inducing River-Ford Creek & Waterfall Pass-By Spray VFX
	for key: int in _splash_cooldowns.keys():
		var rem: float = float(_splash_cooldowns[key]) - delta
		if rem <= 0.0:
			_splash_cooldowns.erase(key)
		else:
			_splash_cooldowns[key] = rem

	var ford_pos: Vector3 = (_landmarks["river_ford"] as Dictionary)["pos"] as Vector3
	var wf_d: Dictionary = _landmarks["waterfall_cliff"] as Dictionary
	var wf_from: float = float(wf_d["from_s"])
	var wf_to: float = float(wf_d["to_s"])
	for cart: CharacterBody3D in carts:
		var cid: int = cart.get_instance_id()
		if _splash_cooldowns.has(cid) or cart.velocity.length_squared() < 28.0:
			continue
		var cp: Vector3 = cart.global_position
		var in_creek: bool = Vector2(cp.x - ford_pos.x, cp.z - ford_pos.z).length() < 15.0 and absf(cp.y - ford_pos.y) < 3.5
		var in_wf: bool = false
		if not in_creek:
			var cl: Dictionary = _spline.plan_closest(cp)
			var cs: float = float(cl["s"])
			if cs >= wf_from and cs <= wf_to and float(cl["distance"]) < 10.5:
				in_wf = true
		if in_creek or in_wf:
			_splash_cooldowns[cid] = 0.24
			_emit_water_splash(cp + Vector3.UP * 0.25)


func _trigger_leaf_vortex(origin: Vector3, kart_vel: Vector3) -> void:
	var drift: Vector3 = kart_vel * 0.22
	drift.y = 0.0
	var spawned: int = 0
	for vl: Dictionary in _vortex_leaves:
		if bool(vl["active"]):
			continue
		var mi: MeshInstance3D = vl["node"] as MeshInstance3D
		vl["active"] = true
		vl["center"] = origin + Vector3.UP * 0.35
		vl["vel"] = drift
		vl["angle"] = float(spawned) * 0.65
		vl["radius"] = 0.45 + float(spawned % 4) * 0.32
		vl["life"] = 0.0
		vl["max_life"] = 1.15 + float(spawned % 5) * 0.16
		mi.visible = true
		spawned += 1
		if spawned >= 14:
			break


func _emit_water_splash(world_pos: Vector3) -> void:
	if _splash_pool.is_empty():
		return
	var p: GPUParticles3D = _splash_pool[_splash_idx % _splash_pool.size()]
	_splash_idx += 1
	p.global_position = world_pos
	p.restart()
	p.emitting = true


func _collect_local_carts() -> Array[CharacterBody3D]:
	var carts: Array[CharacterBody3D] = []
	if _race == null or not is_instance_valid(_race):
		return carts
	var player_cart: CharacterBody3D = _race.get("_cart") as CharacterBody3D
	if player_cart != null and is_instance_valid(player_cart) and not bool(player_cart.get("remote_mode")):
		carts.append(player_cart)
	var rivals: Variant = _race.get("_rivals")
	if rivals is Array:
		for entry: Variant in rivals as Array:
			if entry is Dictionary:
				var rc: CharacterBody3D = (entry as Dictionary).get("node") as CharacterBody3D
				if rc != null and is_instance_valid(rc) and not bool(rc.get("remote_mode")):
					carts.append(rc)
	return carts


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
