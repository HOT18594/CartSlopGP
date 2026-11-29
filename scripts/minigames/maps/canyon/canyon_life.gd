extends Node3D
## Dynamic desert-canyon life & interactive Mine Trestle chasm jump controller
## for SUNSET CANYON (`canyon`).
##
## Implements 6 bespoke Sunset Canyon animated systems anchored to CanyonCourse
## and CanyonWorld:
##   1. Old-West Mine Trestle weight-balanced ballistic chasm jump & turquoise
##      canyon river splash setback physics (active at 60 Hz even headless!)
##   2. Animated Steaming Desert Mine Steam Train (red-and-brass locomotive +
##      coal tender + 4 ore-laden mine cars) chugging across the high cliffside
##      wooden railroad viaduct with rising white steam puffs (GPUParticles3D!)
##   3. 8 Soaring Red-Tailed Canyon Eagles / Hawks wheeling on warm canyon
##      thermals + 5 Startling Desert Canyon Bird Flocks perched along overlooks
##   4. 3 Swirling Golden Canyon Dust Devils spinning & drifting across flats
##   5. 5 Spinning Old-West Wooden Windmills & 4 Nodding Mining Pumpjacks
##   6. Warm Flickering Canyon Mine Lanterns & Gently Swaying Oasis Palm Fronds

const CanyonCourse := preload("res://scripts/minigames/maps/canyon/canyon_course.gd")
const AaaMaterials := preload("res://scripts/minigames/scenery/aaa_materials.gd")
const PropBatch := preload("res://scripts/minigames/scenery/prop_batch.gd")
const SceneryKit := preload("res://scripts/minigames/scenery/scenery_kit.gd")
const RibbonTrack := preload("res://scripts/minigames/tiles/ribbon_track.gd")

const SETBACK_DISTANCE_M: float = 42.0
const SEED: int = 20261202

var _race: Node3D = null
var _spline: RefCounted = null
var _landmarks: Dictionary = {}
var _time: float = 0.0
var _is_headless: bool = false

# 1. Old-West Mine Trestle Chasm Jump Physics state
var _trestle_site: Dictionary = {}
var _launch_cooldowns: Dictionary = {}
var _pad_cooldowns: Dictionary = {}
var _active_jumpers: Dictionary = {}

# 2. Animated Steaming Desert Mine Steam Train state
var _train_pts: PackedVector3Array = PackedVector3Array()
var _train_cum: PackedFloat32Array = PackedFloat32Array()
var _train_total: float = 1.0
var _train_s: float = 0.0
var _train_cars: Array[Dictionary] = []

# 3. Soaring Red-Tailed Canyon Eagles / Hawks
var _eagles: Array[Dictionary] = []

# 4. Swirling Golden Canyon Dust Devils
var _dust_devils: Array[Dictionary] = []

# 5. Spinning Old-West Windmills & Nodding Mining Pumpjacks
var _windmills: Array[Dictionary] = []
var _pumpjacks: Array[Dictionary] = []

# 6. Flickering Warm Mine Lanterns & Swaying Oasis Palm Crowns
var _lanterns: Array[Dictionary] = []
var _palm_crowns: Array[Dictionary] = []


static func build(holder: Node3D, race: Node3D, spline: RefCounted,
		world_ctx: Dictionary) -> Dictionary:
	var empty: Dictionary = {"objects": 0, "draws": 0, "props": 0}
	if holder == null or race == null or spline == null:
		return empty
	if holder.has_node("CanyonLife"):
		return empty
	var node := new()
	node.name = "CanyonLife"
	holder.add_child(node)
	return node._setup(race, spline, world_ctx)


func _setup(race: Node3D, spline: RefCounted, world_ctx: Dictionary) -> Dictionary:
	_race = race
	_spline = spline
	_is_headless = DisplayServer.get_name() == "headless"
	_landmarks = CanyonCourse.landmarks(spline)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED

	var stats: Dictionary = {"objects": 0, "draws": 0, "props": 0}

	_setup_trestle_jump_site()
	_build_desert_mine_steam_train(world_ctx, stats)
	_build_soaring_canyon_eagles_and_bird_flocks(world_ctx, rng, stats)
	_build_swirling_dust_devils(world_ctx, stats)
	_build_spinning_windmills_and_pumpjacks(world_ctx, stats)
	_build_flickering_lanterns_and_swaying_palms(world_ctx, stats)

	set_physics_process(true)
	set_process(not _is_headless)

	stats["objects"] = int(stats["props"]) + 38
	stats["draws"] = _count_draws(self)
	return stats


# --------------------------------------------------------------------------
# 1. Old-West Mine Trestle Weight-Balanced Chasm Jump & Gorge Splash Setback
# --------------------------------------------------------------------------


func _setup_trestle_jump_site() -> void:
	var tj: Dictionary = _landmarks["trestle_jump"] as Dictionary
	var take_fr: Dictionary = tj["takeoff_frame"] as Dictionary
	var take_pos: Vector3 = take_fr["position"] as Vector3
	var fw: Vector3 = take_fr["forward"] as Vector3
	fw.y = 0.0
	fw = fw.normalized() if fw.length_squared() > 0.001 else Vector3.BACK
	var right: Vector3 = fw.cross(Vector3.UP).normalized()
	var total: float = maxf(float(_spline.total_length), 1.0)
	var s_from: float = float(tj["from_s"])
	var s_to: float = float(tj["to_s"])
	_trestle_site = {
		"s_takeoff": s_from,
		"s_landing": s_to,
		"s_setback": fposmod(s_from - SETBACK_DISTANCE_M, total),
		"gap_len": maxf(s_to - s_from, 14.5),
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
	return top_spd * lerpf(0.60, 0.52, weight_t)


func _physics_process(delta: float) -> void:
	if _race == null or not is_instance_valid(_race) or _trestle_site.is_empty():
		return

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

	var lip: Vector3 = _trestle_site["lip_pos"] as Vector3
	var fw: Vector3 = _trestle_site["forward"] as Vector3
	var right: Vector3 = _trestle_site["right"] as Vector3
	var deck_y: float = float(_trestle_site["deck_y"])
	var gap_len: float = float(_trestle_site["gap_len"])
	var hw: float = float(_trestle_site["half_width"])

	for cart: CharacterBody3D in carts:
		var cid: int = cart.get_instance_id()
		var pos: Vector3 = cart.global_position

		# Sustain smooth horizontal launch speed across the 15.5 m Canyon River chasm!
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

		# 2. Approach Golden Speed-Boost Chevron Pad (-31.0 .. -21.0 m before lip)
		if along >= -31.0 and along <= -21.0 and absf(lat) <= 4.6 \
				and absf(pos.y - deck_y) < 3.4 and not _pad_cooldowns.has(cid):
			_pad_cooldowns[cid] = 1.2
			var boost_target: float = maxf(float(cart.get("max_speed")) * 1.26, required_speed_for(cart) * 1.34)
			var cur_fwd: float = cart.velocity.dot(fw)
			if cur_fwd < boost_target:
				cart.velocity += fw * (boost_target - cur_fwd)
			cart.set("_pad_burst_timer", 0.68)

		# 3. Takeoff Lip Weight-Balanced Ballistic Launch (-2.6 .. +1.2 m from lip)
		if along >= -2.6 and along <= 1.2 and pos.y >= deck_y - 1.2 \
				and not _launch_cooldowns.has(cid):
			var raw_fwd: float = cart.velocity.dot(fw)
			var fwd_speed: float = maxf(raw_fwd, 0.0)
			var req_speed: float = required_speed_for(cart)
			_launch_cooldowns[cid] = 1.4
			if fwd_speed >= req_speed:
				var mass: float = clampf(float(cart.call("get_mass")) if cart.has_method("get_mass") else 1200.0, 45.0, 3500.0)
				var weight_t: float = clampf((mass - 45.0) / (3200.0 - 45.0), 0.0, 1.0)
				var target_horiz: float = maxf(fwd_speed * lerpf(1.28, 1.56, weight_t), 28.0)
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
					_race.call("_toast", "CANYON TRESTLE LEAP!  ·  %.0f KM/H" % (fwd_speed * 3.6), 1.4)
			elif fwd_speed > 0.4:
				# Crawled onto the mine trestle too slowly -> tumble into Canyon River Gorge!
				_active_jumpers.erase(cid)
				var drop_pos: Vector3 = lip + fw * 2.2 + right * clampf(lat, -hw * 0.68, hw * 0.68)
				drop_pos.y = deck_y + 0.35
				cart.global_position = drop_pos
				cart.velocity = fw * clampf(fwd_speed, 4.8, 8.2) + Vector3.UP * -5.8

		# 4. Canyon River Gorge Fall Detection & Smooth Setback Penalty
		if along >= -0.4 and along <= gap_len + 0.8 and pos.y < deck_y - 2.6:
			_setback_fallen_cart(cart, player_cart)


func _setback_fallen_cart(cart: CharacterBody3D, player_cart: CharacterBody3D) -> void:
	var s_setback: float = float(_trestle_site["s_setback"])
	var s_takeoff: float = float(_trestle_site["s_takeoff"])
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
				"SPLASHED IN CANYON GORGE!  ·  NEED %.0f+ KM/H TO CLEAR!" % (required_speed_for(cart) * 3.6), 2.4)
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
# 2. Animated Steaming Desert Mine Steam Train (Locomotive + Tender + 4 Ore Cars)
# --------------------------------------------------------------------------


func _build_desert_mine_steam_train(world_ctx: Dictionary, stats: Dictionary) -> void:
	var raw_pts: Variant = world_ctx.get("train_route", _landmarks.get("train_route", []))
	if not (raw_pts is Array) or (raw_pts as Array).size() < 4:
		return
	var ctrl: Array[Vector3] = []
	for pv: Variant in raw_pts as Array:
		if pv is Vector3:
			ctrl.append(pv as Vector3)

	var n: int = ctrl.size()
	for i in n:
		var p0: Vector3 = ctrl[(i - 1 + n) % n]
		var p1: Vector3 = ctrl[i]
		var p2: Vector3 = ctrl[(i + 1) % n]
		var p3: Vector3 = ctrl[(i + 2) % n]
		for j in 14:
			_train_pts.append(_catmull(p0, p1, p2, p3, float(j) / 14.0))
	_train_cum.resize(_train_pts.size())
	var tot: float = 0.0
	for i in _train_pts.size():
		_train_cum[i] = tot
		tot += _train_pts[i].distance_to(_train_pts[(i + 1) % _train_pts.size()])
	_train_total = maxf(tot, 1.0)

	var mat: Material = SceneryKit.vertex_material()
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color("ffde70")
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.emission_enabled = true
	glow_mat.emission = Color("ffce48")
	glow_mat.emission_energy_multiplier = 3.0
	glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Build 6 linked train cars: 0 = Locomotive, 1 = Coal Tender, 2..5 = Gold Ore Cars
	var car_offsets: Array[float] = [0.0, -14.5, -26.5, -38.0, -49.5, -61.0]
	for ci in car_offsets.size():
		var car := Node3D.new()
		car.name = "DesertMineTrainCar_%d" % ci
		add_child(car)
		var cb := PropBatch.new()

		if ci == 0:
			# Chunky Stylized Old-West Crimson & Brass Steam Locomotive (front = -Z!)
			cb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.1, 0.0)), Vector3(4.2, 1.2, 13.5), Color("3c3330"))
			# Crimson cylindrical boiler + brass bands
			cb.add_cylinder(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 3.2, -1.8)), 1.85, 8.8, 10, Color("d43828"))
			for bz: float in [-4.5, -1.8, 0.8]:
				cb.add_cylinder(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 3.2, bz)), 1.96, 0.35, 10, Color("f0ba30"))
			# Tall flared brass-rimmed smokestack & steam dome
			cb.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(0.0, 6.0, -4.6)), 0.72, 2.8, 8, Color("3c3330"))
			cb.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(0.0, 7.2, -4.6)), 1.05, 0.65, 8, Color("f0ba30"))
			cb.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(0.0, 5.2, -1.2)), 0.85, 1.4, 8, Color("f0ba30"))
			# Warm timber & red engineer cab with open windows
			cb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 4.1, 4.2)), Vector3(4.4, 4.6, 4.4), Color("b83224"))
			cb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 6.6, 4.2)), Vector3(5.0, 0.55, 5.4), Color("f0ba30"))
			cb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 4.6, 4.2)), Vector3(4.55, 1.5, 2.6), Color("ffd878"))
			# Iconic Old-West triangular cowcatcher on the bow (-Z)
			cb.add_cone(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 1.2, -7.8)), 2.2, 2.6, 4, Color("c43826"))
			# 6 oversized red-spoked iron driving wheels
			for side_x: float in [-2.25, 2.25]:
				for wz: float in [-4.2, -0.8, 2.8]:
					cb.add_cylinder(Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(side_x, 1.15, wz)),
						1.05, 0.42, 8, Color("f0ba30"))
			# Warm glowing brass headlamp
			var lamp := MeshInstance3D.new()
			var lm_mesh := CylinderMesh.new()
			lm_mesh.top_radius = 0.58; lm_mesh.bottom_radius = 0.58; lm_mesh.height = 0.45
			lamp.mesh = lm_mesh
			lamp.position = Vector3(0.0, 3.6, -6.5)
			lamp.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			lamp.material_override = glow_mat
			lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			car.add_child(lamp)

			# Rising white steam puffs trailing from the locomotive smokestack!
			if not _is_headless:
				_attach_train_steam_particles(car, Vector3(0.0, 7.6, -4.6))
		elif ci == 1:
			# Coal & Wood Tender Car
			cb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.1, 0.0)), Vector3(3.8, 1.0, 9.6), Color("3c3330"))
			cb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.8, 0.0)), Vector3(3.8, 2.6, 8.8), Color("b83224"))
			cb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 4.3, 0.0)), Vector3(3.2, 1.1, 7.4), Color("3a302c"))
			for side_x: float in [-2.05, 2.05]:
				for wz: float in [-2.8, 2.8]:
					cb.add_cylinder(Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(side_x, 0.95, wz)),
						0.82, 0.36, 8, Color("584c48"))
		else:
			# Old-West Wooden Mining Ore Cars piled high with glittering gold & copper ore!
			var car_col: Color = Color("9c5c30") if ci % 2 == 0 else Color("248c88")
			cb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.05, 0.0)), Vector3(3.8, 0.95, 9.2), Color("3c3330"))
			cb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.6, 0.0)), Vector3(3.9, 2.3, 8.6), car_col)
			# Mound of sunlit golden canyon ore chunks!
			var ore_col: Color = Color("ffca38") if ci % 2 == 0 else Color("e87838")
			cb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 4.0, 0.0)), Vector3(3.1, 1.25, 7.2), ore_col)
			for side_x: float in [-2.05, 2.05]:
				for wz: float in [-2.8, 2.8]:
					cb.add_cylinder(Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(side_x, 0.95, wz)),
						0.82, 0.36, 8, Color("584c48"))

		cb.flush_to(car, "TrainCarMesh", false, mat)
		_train_cars.append({"node": car, "offset": car_offsets[ci]})
		stats["props"] = int(stats["props"]) + 4


func _attach_train_steam_particles(parent: Node3D, local_pos: Vector3) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(3.2, 3.2)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smat.billboard_keep_scale = true
	smat.vertex_color_use_as_albedo = true
	if ResourceLoader.exists("res://assets/textures/foliage/dust_puff.png"):
		smat.albedo_texture = load("res://assets/textures/foliage/dust_puff.png") as Texture2D
	quad.material = smat

	var p := GPUParticles3D.new()
	p.name = "TrainLocomotiveSteam"
	p.position = local_pos
	p.amount = 42
	p.lifetime = 3.6
	p.preprocess = 2.0
	p.visibility_aabb = AABB(Vector3(-35.0, -5.0, -35.0), Vector3(70.0, 50.0, 70.0))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.75
	pm.direction = Vector3(0.0, 1.0, 0.35)
	pm.spread = 20.0
	pm.initial_velocity_min = 4.5
	pm.initial_velocity_max = 7.2
	pm.gravity = Vector3(0.0, 1.4, 0.0)
	pm.scale_min = 0.75
	pm.scale_max = 2.8
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.96, 0.90, 0.72))
	grad.set_color(1, Color(1.0, 0.92, 0.84, 0.0))
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	pm.color_ramp = gtex
	p.process_material = pm
	p.draw_pass_1 = quad
	parent.add_child(p)


# --------------------------------------------------------------------------
# 3. 8 Soaring Red-Tailed Canyon Eagles & 5 Startling Desert Bird Flocks
# --------------------------------------------------------------------------


func _build_soaring_canyon_eagles_and_bird_flocks(world_ctx: Dictionary,
		rng: RandomNumberGenerator, stats: Dictionary) -> void:
	var zones: Variant = world_ctx.get("eagle_zones", [])
	var mat: Material = SceneryKit.vertex_material()
	if zones is Array and not (zones as Array).is_empty():
		for ei in 8:
			var zd: Dictionary = (zones as Array)[ei % (zones as Array).size()] as Dictionary
			var root := Node3D.new()
			root.name = "CanyonRedTailedEagle_%d" % ei
			add_child(root)

			# Chunky stylized eagle body + rusty-red tail fan
			var bb := PropBatch.new()
			bb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), Vector3(1.1, 0.75, 3.4), Color("5c3620"))
			bb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.15, -1.9)), Vector3(0.85, 0.72, 0.95), Color("f7f2e6"))
			bb.add_cone(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 0.10, -2.7)), 0.30, 0.85, 4, Color("f5b828"))
			bb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 2.2)), Vector3(1.85, 0.18, 1.55), Color("b84226"))
			bb.flush_to(root, "EagleBody", false, mat)

			var wl := Node3D.new()
			wl.position = Vector3(-0.55, 0.12, -0.2)
			root.add_child(wl)
			var wlb := PropBatch.new()
			wlb.add_box(Transform3D(Basis.IDENTITY, Vector3(-2.3, 0.0, 0.0)), Vector3(4.6, 0.16, 1.75), Color("6e4026"))
			wlb.add_box(Transform3D(Basis.IDENTITY, Vector3(-4.6, 0.0, 0.2)), Vector3(1.2, 0.14, 1.35), Color("3c2418"))
			wlb.flush_to(wl, "LeftWing", false, mat)

			var wr := Node3D.new()
			wr.position = Vector3(0.55, 0.12, -0.2)
			root.add_child(wr)
			var wrb := PropBatch.new()
			wrb.add_box(Transform3D(Basis.IDENTITY, Vector3(2.3, 0.0, 0.0)), Vector3(4.6, 0.16, 1.75), Color("6e4026"))
			wrb.add_box(Transform3D(Basis.IDENTITY, Vector3(4.6, 0.0, 0.2)), Vector3(1.2, 0.14, 1.35), Color("3c2418"))
			wrb.flush_to(wr, "RightWing", false, mat)

			_eagles.append({
				"node": root,
				"wl": wl,
				"wr": wr,
				"center": (zd["center"] as Vector3) + Vector3(0.0, rng.randf_range(-10.0, 16.0), 0.0),
				"rx": float(zd["rx"]) * rng.randf_range(0.72, 1.15),
				"rz": float(zd["rz"]) * rng.randf_range(0.72, 1.15),
				"speed": rng.randf_range(0.16, 0.26) * (1.0 if ei % 2 == 0 else -1.0),
				"phase": rng.randf() * TAU,
			})
			stats["props"] = int(stats["props"]) + 2

	# 5 Startling Desert Canyon Bird Flocks perched along scenic overlooks!
	var raw_sites: Variant = world_ctx.get("bird_sites", [])
	var sites: Array[Dictionary] = []
	if raw_sites is Array:
		for sv: Variant in raw_sites as Array:
			if sv is Dictionary:
				sites.append(sv as Dictionary)
	if not sites.is_empty():
		var flock := AaaMaterials.StartlingBirdFlock.new()
		flock.name = "SunsetCanyonDesertBirds"
		add_child(flock)
		# Warm desert-tan body, terracotta-russet wings, golden-ochre beak!
		flock.setup(sites, Color("e8c494"), Color("b8502c"), Color("ffb828"), 28.0)
		stats["props"] = int(stats["props"]) + sites.size() * 6


# --------------------------------------------------------------------------
# 4. 3 Swirling Golden Canyon Dust Devils drifting across plateau flats
# --------------------------------------------------------------------------


func _build_swirling_dust_devils(world_ctx: Dictionary, stats: Dictionary) -> void:
	var zones: Variant = world_ctx.get("dust_devil_zones", [])
	if not (zones is Array):
		return
	var dd_mat := StandardMaterial3D.new()
	dd_mat.vertex_color_use_as_albedo = true
	dd_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dd_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dd_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	dd_mat.albedo_color = Color(1.0, 0.88, 0.68, 0.44)

	var idx: int = 0
	for zv: Variant in zones as Array:
		if not (zv is Dictionary):
			continue
		var zd: Dictionary = zv as Dictionary
		var h: float = float(zd.get("height", 24.0))
		var root := Node3D.new()
		root.name = "GoldenDustDevil_%d" % idx
		add_child(root)

		var db := PropBatch.new()
		# Stacked spiraling skewed golden-ochre dust rings widening toward the sky!
		for ri in 7:
			var t: float = float(ri) / 6.0
			var r_ring: float = lerpf(2.4, 7.8, pow(t, 0.85))
			var ry: float = t * h
			var off_x: float = sin(t * 5.2) * 1.4
			var off_z: float = cos(t * 5.2) * 1.4
			var col: Color = Color("e8a65a").lerp(Color("ffd696"), t)
			db.add_cylinder(Transform3D(Basis(Vector3.UP, t * 2.4), Vector3(off_x, ry + 1.8, off_z)),
				r_ring, h / 6.2, 10, col)
		db.flush_to(root, "DustVortexFunnel", false, dd_mat)

		_dust_devils.append({
			"node": root,
			"center": zd["center"] as Vector3,
			"radius": float(zd.get("radius", 32.0)),
			"speed": float(zd.get("speed", 0.40)),
			"phase": float(zd.get("phase", 0.0)),
		})
		stats["props"] = int(stats["props"]) + 2
		idx += 1


# --------------------------------------------------------------------------
# 5. Spinning Old-West Wooden Windmills & Nodding Mining Pumpjacks
# --------------------------------------------------------------------------


func _build_spinning_windmills_and_pumpjacks(world_ctx: Dictionary, stats: Dictionary) -> void:
	var mat: Material = SceneryKit.vertex_material()

	# Spinning 10-blade Old-West Desert Windmill Turbines!
	var wm_list: Variant = world_ctx.get("windmill_anchors", [])
	if wm_list is Array:
		var wi: int = 0
		for wv: Variant in wm_list as Array:
			if not (wv is Dictionary):
				continue
			var wd: Dictionary = wv as Dictionary
			var pivot := Node3D.new()
			pivot.name = "OldWestWindmillHead_%d" % wi
			pivot.position = wd["pos"] as Vector3
			pivot.rotation.y = float(wd.get("yaw", 0.0))
			add_child(pivot)

			# Stationary weathervane tail fin
			var tail_b := PropBatch.new()
			tail_b.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 2.8)), Vector3(0.28, 1.9, 4.2), Color("d4462a"))
			tail_b.flush_to(pivot, "WindmillTailFin", false, mat)

			# Rotating multi-blade fan hub
			var wheel := Node3D.new()
			wheel.name = "WindmillBlades"
			wheel.position = Vector3(0.0, 0.0, -1.2)
			pivot.add_child(wheel)
			var wb := PropBatch.new()
			wb.add_cylinder(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 0.72, 0.85, 8, Color("c43c26"))
			for bi in 10:
				var ba: float = TAU * float(bi) / 10.0
				var bxf := Transform3D(Basis(Vector3.FORWARD, ba) * Basis(Vector3.UP, 0.28),
					Vector3(cos(ba) * 2.9, sin(ba) * 2.9, 0.0))
				wb.add_box(bxf, Vector3(4.2, 0.85, 0.14), Color("e6c896") if bi % 2 == 0 else Color("c8763e"))
			wb.flush_to(wheel, "BladesMesh", false, mat)

			_windmills.append({
				"wheel": wheel,
				"speed": 1.35 + float(wi % 3) * 0.25,
				"phase": float(wd.get("phase", 0.0)),
			})
			stats["props"] = int(stats["props"]) + 2
			wi += 1

	# Nodding Old-West Mining Pumpjack Walking Beams!
	var pj_list: Variant = world_ctx.get("pumpjack_anchors", [])
	if pj_list is Array:
		var pi: int = 0
		for pv: Variant in pj_list as Array:
			if not (pv is Dictionary):
				continue
			var pd: Dictionary = pv as Dictionary
			var base_n := Node3D.new()
			base_n.name = "CanyonPumpjack_%d" % pi
			base_n.position = pd["pos"] as Vector3
			base_n.rotation.y = float(pd.get("yaw", 0.0))
			add_child(base_n)

			var beam := Node3D.new()
			beam.name = "WalkingBeamPivot"
			base_n.add_child(beam)
			var pb := PropBatch.new()
			pb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), Vector3(0.95, 1.15, 9.6), Color("d94426"))
			# Iconic curved horsehead on front (-Z) & counterweight on rear (+Z)
			pb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.6, -5.0)), Vector3(1.4, 3.8, 1.6), Color("f5be28"))
			pb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.4, 4.6)), Vector3(1.8, 2.0, 2.0), Color("4a3a32"))
			pb.flush_to(beam, "PumpjackBeamMesh", false, mat)

			_pumpjacks.append({
				"beam": beam,
				"phase": float(pd.get("phase", 0.0)),
				"speed": 1.45 + float(pi % 2) * 0.25,
			})
			stats["props"] = int(stats["props"]) + 2
			pi += 1


# --------------------------------------------------------------------------
# 6. Warm Flickering Mine Lanterns & Gently Swaying Oasis Palm Frond Crowns
# --------------------------------------------------------------------------


func _build_flickering_lanterns_and_swaying_palms(world_ctx: Dictionary, stats: Dictionary) -> void:
	var l_list: Variant = world_ctx.get("lantern_positions", [])
	if l_list is Array and not (l_list as Array).is_empty():
		var halo_mesh := SphereMesh.new()
		halo_mesh.radius = 1.25
		halo_mesh.height = 2.5
		halo_mesh.radial_segments = 8
		halo_mesh.rings = 6
		var halo_mat := StandardMaterial3D.new()
		halo_mat.albedo_color = Color(1.0, 0.78, 0.30, 0.36)
		halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		halo_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

		var li: int = 0
		for lp_v: Variant in l_list as Array:
			if not (lp_v is Vector3):
				continue
			var mi := MeshInstance3D.new()
			mi.name = "WarmMineLanternHalo_%d" % li
			mi.mesh = halo_mesh
			mi.position = lp_v as Vector3
			mi.material_override = halo_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_lanterns.append({"node": mi, "phase": float(li) * 1.37})
			stats["props"] = int(stats["props"]) + 1
			li += 1

	# Extra animated swaying palm frond topper accents on key Oasis Date Palms!
	var p_list: Variant = world_ctx.get("palm_crown_anchors", [])
	if p_list is Array:
		var mat: Material = SceneryKit.vertex_material()
		var pi: int = 0
		for pv: Variant in p_list as Array:
			if not (pv is Dictionary) or pi >= 12:
				break
			var pd: Dictionary = pv as Dictionary
			var crown := Node3D.new()
			crown.name = "SwayingPalmCrown_%d" % pi
			crown.position = pd["pos"] as Vector3
			add_child(crown)
			var fb := PropBatch.new()
			for fi in 4:
				var fa: float = TAU * float(fi) / 4.0 + 0.4
				var dir := Vector3(cos(fa), 0.0, sin(fa))
				var side := Vector3(-dir.z, 0.0, dir.x)
				var p1: Vector3 = dir * 2.4 + Vector3.UP * 1.5
				var p2: Vector3 = dir * 4.6 + Vector3.UP * 0.2
				fb.add_triangle(-side * 0.2, p1 - side * 0.7, p1 + side * 0.7, Color("56be4a"))
				fb.add_triangle(p1 - side * 0.7, p2, p1 + side * 0.7, Color("72cf54"))
			fb.flush_to(crown, "SwayFronds", false, mat)
			_palm_crowns.append({"node": crown, "phase": float(pd.get("phase", 0.0))})
			pi += 1


# --------------------------------------------------------------------------
# Per-Frame Visual Animation Loop (skipped cleanly under --headless)
# --------------------------------------------------------------------------


func _process(delta: float) -> void:
	_time += delta

	# 2. Chug the Steaming Desert Mine Steam Train smoothly around the high viaduct!
	if not _train_cars.is_empty() and _train_pts.size() > 2:
		_train_s = fposmod(_train_s + delta * 18.5, _train_total)
		for cd: Dictionary in _train_cars:
			var car: Node3D = cd["node"] as Node3D
			var off: float = float(cd["offset"])
			var cs: float = fposmod(_train_s + off, _train_total)
			var smp: Dictionary = _sample_loop(_train_pts, _train_cum, _train_total, cs)
			var cpos: Vector3 = smp["pos"] as Vector3
			var cdir: Vector3 = smp["dir"] as Vector3
			car.position = cpos + Vector3.UP * 0.15
			car.rotation.y = atan2(-cdir.x, -cdir.z)

	# 3. Soar Red-Tailed Canyon Eagles with graceful thermal banking & wing beats!
	for ed: Dictionary in _eagles:
		var node: Node3D = ed["node"] as Node3D
		var wl: Node3D = ed["wl"] as Node3D
		var wr: Node3D = ed["wr"] as Node3D
		var ctr: Vector3 = ed["center"] as Vector3
		var rx: float = float(ed["rx"])
		var rz: float = float(ed["rz"])
		var spd: float = float(ed["speed"])
		var ph: float = float(ed["phase"])
		var ang: float = _time * spd + ph
		var ex: float = ctr.x + cos(ang) * rx
		var ez: float = ctr.z + sin(ang) * rz
		var ey: float = ctr.y + sin(ang * 2.0 + ph) * 5.5
		var vx: float = -sin(ang) * rx * spd
		var vz: float = cos(ang) * rz * spd
		node.position = Vector3(ex, ey, ez)
		node.rotation = Vector3(0.0, atan2(-vx, -vz), 0.24 if spd > 0.0 else -0.24)
		var flap: float = sin(_time * 4.2 + ph) * 0.28 * maxf(0.0, sin(_time * 0.7 + ph))
		wl.rotation.z = flap
		wr.rotation.z = -flap

	# 4. Spin & Drift Golden Canyon Dust Devils across open desert flats!
	for dd: Dictionary in _dust_devils:
		var node: Node3D = dd["node"] as Node3D
		var ctr: Vector3 = dd["center"] as Vector3
		var rad: float = float(dd["radius"])
		var spd: float = float(dd["speed"])
		var ph: float = float(dd["phase"])
		var a: float = _time * spd + ph
		node.position = Vector3(ctr.x + cos(a) * rad, ctr.y, ctr.z + sin(a * 0.85) * rad * 0.8)
		node.rotation.y += delta * 5.2

	# 5. Spin Old-West Windmills & Nod Mining Pumpjacks!
	for wm: Dictionary in _windmills:
		var wheel: Node3D = wm["wheel"] as Node3D
		wheel.rotation.z += delta * float(wm["speed"])
	for pj: Dictionary in _pumpjacks:
		var beam: Node3D = pj["beam"] as Node3D
		beam.rotation.x = sin(_time * float(pj["speed"]) + float(pj["phase"])) * 0.34

	# 6. Warm Lantern Pulse & Gentle Oasis Date Palm Frond Breeze!
	for ln: Dictionary in _lanterns:
		var node: MeshInstance3D = ln["node"] as MeshInstance3D
		var s: float = 0.90 + 0.16 * sin(_time * 6.4 + float(ln["phase"]))
		node.scale = Vector3.ONE * s
	for pc: Dictionary in _palm_crowns:
		var node: Node3D = pc["node"] as Node3D
		var ph: float = float(pc["phase"])
		node.rotation = Vector3(sin(_time * 1.9 + ph) * 0.07, 0.0, cos(_time * 1.5 + ph) * 0.06)


static func _sample_loop(pts: PackedVector3Array, cum: PackedFloat32Array,
		total: float, s: float) -> Dictionary:
	var n: int = pts.size()
	if n < 2:
		return {"pos": Vector3.ZERO, "dir": Vector3.FORWARD}
	var low: int = 0
	var high: int = n - 1
	while low < high:
		var mid: int = (low + high + 1) / 2
		if cum[mid] <= s:
			low = mid
		else:
			high = mid - 1
	var nxt: int = (low + 1) % n
	var seg_len: float = (total - cum[low]) if nxt == 0 else (cum[nxt] - cum[low])
	var t: float = clampf((s - cum[low]) / maxf(seg_len, 0.0001), 0.0, 1.0)
	var pos: Vector3 = pts[low].lerp(pts[nxt], t)
	var dir: Vector3 = pts[nxt] - pts[low]
	dir.y = 0.0
	dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.FORWARD
	return {"pos": pos, "dir": dir}


static func _catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2: float = t * t
	var t3: float = t2 * t
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)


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
