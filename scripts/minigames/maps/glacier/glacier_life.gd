extends Node3D
## Dynamic alpine life & interactive crevasse chasm jump controller for
## GLACIER PASS (`glacier`).
##
## Implements 6 bespoke Glacier Pass systems anchored to GlacierCourse & GlacierWorld:
##   1. Broken Glacier Crevasse Chasm Jump weight-balanced ballistic launch,
##      golden approach boost strip, AI boost intelligence & crevasse fall
##      setback physics (active at 60 Hz even in headless verification!)
##   2. 8 Animated Moving Alpine Gondola Cable Cars gliding smoothly back-and-forth
##      along the 2 high overhead steel ski-lift cableways with gentle wind sway!
##   3. Shimmering Animated Northern Lights (Aurora Borealis) Ribbons undulating
##      smoothly across the upper alpine sky (emerald-teal -> cyan -> violet GPU shader!)
##   4. Drifting Alpine Snowfall & Blowing Ridge Spindrift (GPUParticles3D, skipped headless)
##   5. Fluttering Colorful Alpine Ski-Race Pennant Lines (GPU wind shader) +
##      Pulsing Glowing Crystal Ice Cavern Pillars
##   6. 5 Startling Snowy Ptarmigan / Alpine Bird Flocks perched along sunny ledges!

const GlacierCourse := preload("res://scripts/minigames/maps/glacier/glacier_course.gd")
const AaaMaterials := preload("res://scripts/minigames/scenery/aaa_materials.gd")
const PropBatch := preload("res://scripts/minigames/scenery/prop_batch.gd")
const SceneryKit := preload("res://scripts/minigames/scenery/scenery_kit.gd")
const RibbonTrack := preload("res://scripts/minigames/tiles/ribbon_track.gd")

const SETBACK_DISTANCE_M: float = 42.0
const SEED: int = 20261206

var _race: Node3D = null
var _spline: RefCounted = null
var _landmarks: Dictionary = {}
var _time: float = 0.0
var _is_headless: bool = false

# 1. Broken Glacier Crevasse Chasm Jump Physics state
var _crevasse_site: Dictionary = {}
var _launch_cooldowns: Dictionary = {}
var _pad_cooldowns: Dictionary = {}
var _active_jumpers: Dictionary = {}

# 2. Moving Alpine Gondola Cable Cars
var _gondolas: Array[Dictionary] = []

# 5. Pulsing Glowing Crystal Orbs
var _crystal_mat: StandardMaterial3D = null


static func build(holder: Node3D, race: Node3D, spline: RefCounted,
		world_ctx: Dictionary) -> Dictionary:
	var empty: Dictionary = {"objects": 0, "draws": 0, "props": 0}
	if holder == null or race == null or spline == null:
		return empty
	if holder.has_node("GlacierLife"):
		return empty
	var node := new()
	node.name = "GlacierLife"
	holder.add_child(node)
	return node._setup(race, spline, world_ctx)


func _setup(race: Node3D, spline: RefCounted, world_ctx: Dictionary) -> Dictionary:
	_race = race
	_spline = spline
	_is_headless = DisplayServer.get_name() == "headless"
	_landmarks = GlacierCourse.landmarks(spline)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED

	var stats: Dictionary = {"objects": 0, "draws": 0, "props": 0}

	_setup_crevasse_jump_site()
	_build_moving_alpine_gondolas(world_ctx, stats)
	_build_northern_lights_aurora(stats)
	_build_drifting_alpine_snowfall(stats)
	_build_ski_race_pennants_and_crystal_pulse(world_ctx, stats)
	_build_startling_ptarmigan_flocks(world_ctx, stats)

	set_physics_process(true)
	set_process(not _is_headless)

	stats["objects"] = int(stats["props"]) + 36
	stats["draws"] = _count_draws(self)
	return stats


# --------------------------------------------------------------------------
# 1. Broken Glacier Crevasse Chasm Jump Physics (60 Hz)
# --------------------------------------------------------------------------


func _setup_crevasse_jump_site() -> void:
	var cj: Dictionary = _landmarks["crevasse_jump"] as Dictionary
	var take_fr: Dictionary = cj["takeoff_frame"] as Dictionary
	var take_pos: Vector3 = take_fr["position"] as Vector3
	var fw: Vector3 = take_fr["forward"] as Vector3
	fw.y = 0.0
	fw = fw.normalized() if fw.length_squared() > 0.001 else Vector3.BACK
	var right: Vector3 = fw.cross(Vector3.UP).normalized()
	var total: float = maxf(float(_spline.total_length), 1.0)
	var s_from: float = float(cj["from_s"])
	var s_to: float = float(cj["to_s"])
	_crevasse_site = {
		"s_takeoff": s_from,
		"s_landing": s_to,
		"s_setback": fposmod(s_from - SETBACK_DISTANCE_M, total),
		"gap_len": maxf(s_to - s_from, 15.0),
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
	if _race == null or not is_instance_valid(_race) or _crevasse_site.is_empty():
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

	var lip: Vector3 = _crevasse_site["lip_pos"] as Vector3
	var fw: Vector3 = _crevasse_site["forward"] as Vector3
	var right: Vector3 = _crevasse_site["right"] as Vector3
	var deck_y: float = float(_crevasse_site["deck_y"])
	var gap_len: float = float(_crevasse_site["gap_len"])
	var hw: float = float(_crevasse_site["half_width"])

	for cart: CharacterBody3D in carts:
		var cid: int = cart.get_instance_id()
		var pos: Vector3 = cart.global_position

		# Sustain smooth horizontal launch speed across the 16.0 m icy crevasse chasm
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
		if bool(cart.get("ai_mode")) and along >= -50.0 and along <= 1.2:
			cart.set("ai_boost", true)
			cart.set("ai_throttle", 1.0)
			cart.set("ai_brake", 0.0)

		# 2. Golden Approach Speed-Boost Chevron Strip (-31.0 .. -21.0 m before lip)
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
				var target_horiz: float = maxf(fwd_speed * lerpf(1.28, 1.56, weight_t), 28.2)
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
					_race.call("_toast", "GLACIER CREVASSE LEAP!  ·  %.0f KM/H" % (fwd_speed * 3.6), 1.4)
			elif fwd_speed > 0.4:
				_active_jumpers.erase(cid)
				var drop_pos: Vector3 = lip + fw * 2.2 + right * clampf(lat, -hw * 0.68, hw * 0.68)
				drop_pos.y = deck_y + 0.35
				cart.global_position = drop_pos
				cart.velocity = fw * clampf(fwd_speed, 4.8, 8.2) + Vector3.UP * -5.8

		# 4. Crevasse Chasm Fall Detection & Smooth Setback Penalty
		if along >= -0.4 and along <= gap_len + 0.8 and pos.y < deck_y - 2.6:
			_setback_fallen_cart(cart, player_cart)


func _setback_fallen_cart(cart: CharacterBody3D, player_cart: CharacterBody3D) -> void:
	var s_setback: float = float(_crevasse_site["s_setback"])
	var s_takeoff: float = float(_crevasse_site["s_takeoff"])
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
				"FELL IN THE CREVASSE!  ·  NEED %.0f+ KM/H TO CLEAR!" % (required_speed_for(cart) * 3.6), 2.4)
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
# 2. 8 Animated Moving Alpine Gondola Cable Cars with Gentle Wind Sway
# --------------------------------------------------------------------------


func _build_moving_alpine_gondolas(world_ctx: Dictionary, stats: Dictionary) -> void:
	var cws: Variant = world_ctx.get("gondola_cableways", [])
	if not (cws is Array):
		return

	var mat: Material = SceneryKit.vertex_material()
	var win_mat := StandardMaterial3D.new()
	win_mat.vertex_color_use_as_albedo = true
	win_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	win_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	win_mat.emission_enabled = true
	win_mat.emission = Color("ffe082")
	win_mat.emission_energy_multiplier = 1.9

	var g_idx: int = 0
	for cw_v: Variant in cws as Array:
		if not (cw_v is Dictionary):
			continue
		var cw: Dictionary = cw_v as Dictionary
		var p_start: Vector3 = cw["start"] as Vector3
		var p_end: Vector3 = cw["end"] as Vector3
		var side_v: Vector3 = cw["side"] as Vector3
		var sag: float = float(cw["sag"])
		var count_c: int = int(cw.get("cabins", 4))
		var spd: float = float(cw.get("speed", 0.045))
		var cols: Array = cw.get("colors", [Color("e83a2e"), Color("ffd028")]) as Array

		var dir: Vector3 = (p_end - p_start)
		dir.y = 0.0
		dir = dir.normalized() if dir.length_squared() > 0.001 else Vector3.RIGHT
		var yaw: float = atan2(dir.x, dir.z)

		for ci in count_c:
			var rail_sign: float = -4.8 if ci % 2 == 0 else 4.8
			var dir_sign: float = 1.0 if ci % 2 == 0 else -1.0
			var t_init: float = (float(ci) + 0.35) / float(count_c)
			var col_c: Color = cols[ci % cols.size()] as Color

			var pivot := Node3D.new()
			pivot.name = "AlpineGondola_%d" % g_idx
			pivot.rotation.y = yaw
			add_child(pivot)

			var swing := Node3D.new()
			swing.name = "GondolaCabinSwing"
			pivot.add_child(swing)

			# Steel grip clamp, curved hanger arm & colorful panoramic alpine cabin!
			var cb := PropBatch.new()
			cb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.25, 0.0)), Vector3(0.65, 0.55, 1.35), Color("3c4c60"))
			cb.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(0.0, -2.0, 0.0)), 0.16, 3.4, 6, Color("4c5e74"))
			cb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, -5.0, 0.0)), Vector3(3.4, 3.2, 4.2), col_c)
			cb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, -3.3, 0.0)), Vector3(3.7, 0.42, 4.5), Color("e6f2fc"))
			cb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, -6.5, 0.0)), Vector3(3.55, 0.38, 4.35), Color("34465c"))
			cb.flush_to(swing, "GondolaBody", false, mat)

			# Warm glowing panoramic ski-lift windows on all 4 sides!
			var wb := PropBatch.new()
			wb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, -4.6, 0.0)), Vector3(3.52, 1.35, 3.2), Color("ffdf7a"))
			wb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, -4.6, 0.0)), Vector3(2.5, 1.35, 4.32), Color("ffdf7a"))
			wb.flush_to(swing, "GondolaWindows", false, win_mat)

			_gondolas.append({
				"pivot": pivot,
				"swing": swing,
				"start": p_start + side_v * rail_sign,
				"end": p_end + side_v * rail_sign,
				"sag": sag,
				"t": t_init,
				"dir": dir_sign,
				"speed": spd,
				"phase": float(g_idx) * 1.15,
			})
			stats["props"] = int(stats["props"]) + 4
			g_idx += 1


# --------------------------------------------------------------------------
# 3. Shimmering Animated Northern Lights (Aurora Borealis) Sky Ribbons
# --------------------------------------------------------------------------


func _build_northern_lights_aurora(stats: Dictionary) -> void:
	var aurora_sh := Shader.new()
	aurora_sh.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec3 col_emerald : source_color = vec3(0.10, 0.96, 0.62);
uniform vec3 col_cyan : source_color = vec3(0.14, 0.84, 1.00);
uniform vec3 col_violet : source_color = vec3(0.58, 0.30, 0.98);

void vertex() {
	float sway = sin(TIME * 0.52 + UV.x * 9.5) * 14.0
		+ cos(TIME * 0.31 + UV.x * 16.0) * 6.5;
	VERTEX.z += sway * (0.35 + 0.65 * UV.y);
	VERTEX.y += sin(TIME * 0.44 + UV.x * 7.2) * 8.0 * UV.y;
}

void fragment() {
	float v_fade = smoothstep(0.0, 0.22, UV.y) * smoothstep(1.0, 0.12, UV.y);
	float u_fade = smoothstep(0.0, 0.14, UV.x) * smoothstep(1.0, 0.86, UV.x);
	float rays = 0.55 + 0.45 * sin(UV.x * 58.0 + TIME * 1.15 + sin(UV.x * 13.0 - TIME * 0.6) * 2.4);
	float shimmer = 0.68 + 0.32 * sin(UV.x * 24.0 - TIME * 0.85 + UV.y * 4.5);
	vec3 grad1 = mix(col_emerald, col_cyan, smoothstep(0.10, 0.56, UV.y));
	vec3 col = mix(grad1, col_violet, smoothstep(0.52, 0.95, UV.y));
	ALBEDO = col * (1.28 * rays * shimmer);
	ALPHA = clamp(v_fade * u_fade * rays * 0.58, 0.0, 0.72);
}
"""
	var aurora_mat := ShaderMaterial.new()
	aurora_mat.shader = aurora_sh

	# 3 sweeping sinusoidal Aurora Borealis sky ribbons arching high across the alpine sky!
	var ribbons: Array[Dictionary] = [
		{"y_base": 215.0, "height": 96.0, "z_center": -560.0, "x_span": 1080.0, "curve": 135.0, "yaw": 0.06},
		{"y_base": 245.0, "height": 112.0, "z_center": -490.0, "x_span": 980.0, "curve": -110.0, "yaw": -0.32},
		{"y_base": 230.0, "height": 90.0, "z_center": -620.0, "x_span": 1160.0, "curve": 160.0, "yaw": 0.42},
	]
	for ri in ribbons.size():
		var rd: Dictionary = ribbons[ri]
		var segs: int = 44
		var verts := PackedVector3Array()
		var uvs := PackedVector2Array()
		var indices := PackedInt32Array()
		var y0: float = float(rd["y_base"])
		var h: float = float(rd["height"])
		var x_span: float = float(rd["x_span"])
		var curve: float = float(rd["curve"])
		var zc: float = float(rd["z_center"])
		var rot := Basis(Vector3.UP, float(rd["yaw"]))
		for k in segs + 1:
			var tu: float = float(k) / float(segs)
			var lx: float = (tu - 0.5) * x_span
			var lz: float = zc + sin(tu * TAU * 1.15 + float(ri)) * curve
			var p_bot: Vector3 = rot * Vector3(lx, y0, lz)
			var p_top: Vector3 = rot * Vector3(lx + 14.0, y0 + h, lz - 18.0)
			verts.append(p_bot)
			verts.append(p_top)
			uvs.append(Vector2(tu, 0.0))
			uvs.append(Vector2(tu, 1.0))
		for k in segs:
			var a: int = k * 2
			var b: int = a + 1
			var c: int = a + 2
			var d: int = a + 3
			indices.append_array([a, b, d, a, d, c])
		var mesh := ArrayMesh.new()
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_TEX_UV] = uvs
		arr[Mesh.ARRAY_INDEX] = indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.name = "NorthernLightsRibbon_%d" % ri
		mi.mesh = mesh
		mi.material_override = aurora_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		stats["props"] = int(stats["props"]) + 1


# --------------------------------------------------------------------------
# 4. Drifting Alpine Snowfall & Blowing Ridge Spindrift (skipped headless)
# --------------------------------------------------------------------------


func _build_drifting_alpine_snowfall(stats: Dictionary) -> void:
	if _is_headless:
		return

	var flake := QuadMesh.new()
	flake.size = Vector2(0.55, 0.55)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smat.billboard_keep_scale = true
	smat.vertex_color_use_as_albedo = true
	if ResourceLoader.exists("res://assets/textures/foliage/dust_puff.png"):
		smat.albedo_texture = load("res://assets/textures/foliage/dust_puff.png") as Texture2D
	flake.material = smat

	var snow_zones: Array[Dictionary] = [
		{"name": "VillageSnowfall", "pos": Vector3(0.0, 44.0, 310.0), "box": Vector3(175.0, 12.0, 75.0), "wind": Vector3(-3.2, -5.4, 1.4)},
		{"name": "AscentSpindrift", "pos": Vector3(365.0, 68.0, 20.0), "box": Vector3(85.0, 18.0, 220.0), "wind": Vector3(-5.8, -4.6, 2.2)},
		{"name": "SummitSpindrift", "pos": Vector3(-165.0, 74.0, -245.0), "box": Vector3(185.0, 14.0, 110.0), "wind": Vector3(3.8, -5.2, 2.5)},
		{"name": "FjordSnowfall", "pos": Vector3(-285.0, 48.0, 110.0), "box": Vector3(95.0, 14.0, 170.0), "wind": Vector3(2.8, -5.8, -1.6)},
	]
	for sz: Dictionary in snow_zones:
		var p := GPUParticles3D.new()
		p.name = str(sz["name"])
		p.position = sz["pos"] as Vector3
		p.amount = 140
		p.lifetime = 8.5
		p.preprocess = 4.0
		var box_ext: Vector3 = sz["box"] as Vector3
		p.visibility_aabb = AABB(-box_ext - Vector3(20.0, 70.0, 20.0), box_ext * 2.0 + Vector3(40.0, 90.0, 40.0))
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = box_ext
		var wv: Vector3 = sz["wind"] as Vector3
		pm.direction = wv.normalized()
		pm.spread = 24.0
		pm.initial_velocity_min = wv.length() * 0.75
		pm.initial_velocity_max = wv.length() * 1.25
		pm.gravity = Vector3(wv.x * 0.12, -0.8, wv.z * 0.12)
		pm.scale_min = 0.65
		pm.scale_max = 1.45
		var grad := Gradient.new()
		grad.set_color(0, Color(0.86, 0.94, 1.0, 0.75))
		grad.set_color(1, Color(0.82, 0.92, 1.0, 0.0))
		var gtex := GradientTexture1D.new()
		gtex.gradient = grad
		pm.color_ramp = gtex
		p.process_material = pm
		p.draw_pass_1 = flake
		add_child(p)
		stats["props"] = int(stats["props"]) + 1


# --------------------------------------------------------------------------
# 5. Fluttering Alpine Ski-Race Pennant Lines + Pulsing Crystal Ice Orbs
# --------------------------------------------------------------------------


func _build_ski_race_pennants_and_crystal_pulse(world_ctx: Dictionary,
		stats: Dictionary) -> void:
	# A. Fluttering Alpine Ski-Race Pennant Lines (GPU wind shader!)
	var lines: Variant = world_ctx.get("flag_lines", [])
	if lines is Array and not (lines as Array).is_empty():
		var rope_batch := PropBatch.new()
		var flag_verts := PackedVector3Array()
		var flag_norms := PackedVector3Array()
		var flag_uvs := PackedVector2Array()
		var flag_cols := PackedColorArray()
		var pennant_cols: Array[Color] = [
			Color("e8382c"), Color("f0f6fc"), Color("2278e8"),
			Color("ffd028"), Color("24c4b8"),
		]
		var line_idx: int = 0
		for ln_v: Variant in lines as Array:
			if not (ln_v is Dictionary):
				continue
			var ln: Dictionary = ln_v as Dictionary
			var a: Vector3 = ln["a"] as Vector3
			var b: Vector3 = ln["b"] as Vector3
			var sag: float = float(ln.get("sag", 1.4))
			var segs: int = 18
			for i in segs:
				var t0: float = float(i) / float(segs)
				var t1: float = float(i + 1) / float(segs)
				var p0: Vector3 = a.lerp(b, t0) - Vector3.UP * (sin(t0 * PI) * sag)
				var p1: Vector3 = a.lerp(b, t1) - Vector3.UP * (sin(t1 * PI) * sag)
				var seg_v: Vector3 = p1 - p0
				if seg_v.length() > 0.05:
					var dir: Vector3 = seg_v.normalized()
					var side_v: Vector3 = dir.cross(Vector3.UP).normalized()
					var up_v: Vector3 = side_v.cross(dir).normalized()
					rope_batch.add_box(Transform3D(Basis(side_v, up_v, -dir), (p0 + p1) * 0.5),
						Vector3(0.08, 0.08, seg_v.length()), Color("243042"))
				if i >= 1 and i <= segs - 2:
					var col: Color = pennant_cols[(line_idx * 3 + i) % pennant_cols.size()]
					var tip: Vector3 = (p0 + p1) * 0.5 - Vector3.UP * 2.1
					var nrm: Vector3 = (p1 - p0).cross(tip - p0).normalized()
					flag_verts.append_array([p0, p1, tip])
					flag_norms.append_array([nrm, nrm, nrm])
					flag_uvs.append_array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.5, 1.0)])
					flag_cols.append_array([col, col, col.lightened(0.08)])
					stats["props"] = int(stats["props"]) + 1
			line_idx += 1

		rope_batch.flush_to(self, "AlpinePennantLines", false, SceneryKit.vertex_material())
		if not flag_verts.is_empty():
			var fmesh := ArrayMesh.new()
			var arr: Array = []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = flag_verts
			arr[Mesh.ARRAY_NORMAL] = flag_norms
			arr[Mesh.ARRAY_TEX_UV] = flag_uvs
			arr[Mesh.ARRAY_COLOR] = flag_cols
			fmesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var fsh := Shader.new()
			fsh.code = """
shader_type spatial;
render_mode cull_disabled;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = UV.y * UV.y;
	float wave = sin(TIME * 7.2 + wp.x * 0.38 + wp.z * 0.28) * 0.44
		+ cos(TIME * 11.4 + wp.x * 0.72) * 0.16;
	VERTEX.z += wave * w;
	VERTEX.x += wave * 0.35 * w;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.65;
	SPECULAR = 0.18;
}
"""
			var fmat := ShaderMaterial.new()
			fmat.shader = fsh
			var fmi := MeshInstance3D.new()
			fmi.name = "AlpineSkiRacePennants"
			fmi.mesh = fmesh
			fmi.material_override = fmat
			fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(fmi)

	# B. Pulsing Glowing Crystal Core Beacons lining the Crystal Ice Cavern Cathedral!
	var anchors: Variant = world_ctx.get("crystal_anchors", [])
	if anchors is Array and not (anchors as Array).is_empty():
		var cb := PropBatch.new()
		for a_v: Variant in anchors as Array:
			if a_v is Vector3:
				var ap: Vector3 = a_v as Vector3
				cb.add_cone(Transform3D(Basis.IDENTITY, ap + Vector3.UP * 1.4), 0.75, 2.8, 6, Color("6cf4ff"))
				cb.add_cone(Transform3D(Basis(Vector3.RIGHT, PI), ap - Vector3.UP * 1.4), 0.75, 2.8, 6, Color("48dcff"))
				stats["props"] = int(stats["props"]) + 1
		_crystal_mat = StandardMaterial3D.new()
		_crystal_mat.vertex_color_use_as_albedo = true
		_crystal_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_crystal_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_crystal_mat.emission_enabled = true
		_crystal_mat.emission = Color("42eeff")
		_crystal_mat.emission_energy_multiplier = 2.0
		cb.flush_to(self, "PulsingCavernCrystalCores", false, _crystal_mat)


# --------------------------------------------------------------------------
# 6. 5 Startling Snowy Ptarmigan / Alpine Bird Flocks (30 alpine birds!)
# --------------------------------------------------------------------------


func _build_startling_ptarmigan_flocks(world_ctx: Dictionary, stats: Dictionary) -> void:
	var raw_sites: Variant = world_ctx.get("ptarmigan_sites", [])
	var sites: Array[Dictionary] = []
	if raw_sites is Array:
		for sv: Variant in raw_sites as Array:
			if sv is Dictionary:
				sites.append(sv as Dictionary)
	if sites.is_empty():
		return
	var flock := AaaMaterials.StartlingBirdFlock.new()
	flock.name = "GlacierSnowyPtarmigans"
	add_child(flock)
	# Crisp winter-white plumage, icy dove-grey wings, bright golden alpine beak!
	flock.setup(sites, Color("eef6fc"), Color("8ca8c4"), Color("f5a624"), 28.0)
	stats["props"] = int(stats["props"]) + sites.size() * 6


# --------------------------------------------------------------------------
# Per-Frame Visual Animation Loop (skipped cleanly under --headless)
# --------------------------------------------------------------------------


func _process(delta: float) -> void:
	_time += delta

	# 2. Glide all 8 Alpine Gondola Cable Cars smoothly along their catenary cables!
	for gd: Dictionary in _gondolas:
		var pivot: Node3D = gd["pivot"] as Node3D
		var swing: Node3D = gd["swing"] as Node3D
		var t_val: float = float(gd["t"]) + delta * float(gd["speed"]) * float(gd["dir"])
		if t_val > 0.94:
			t_val = 0.94
			gd["dir"] = -1.0
		elif t_val < 0.06:
			t_val = 0.06
			gd["dir"] = 1.0
		gd["t"] = t_val
		var p_a: Vector3 = gd["start"] as Vector3
		var p_b: Vector3 = gd["end"] as Vector3
		var sag: float = float(gd["sag"])
		var pos: Vector3 = p_a.lerp(p_b, t_val) - Vector3.UP * (sin(t_val * PI) * sag)
		pivot.position = pos
		var ph: float = float(gd["phase"])
		swing.rotation.z = sin(_time * 1.45 + ph) * 0.075
		swing.rotation.x = cos(_time * 1.12 + ph) * 0.045

	# 5. Breathe luminous cyan pulse through the Crystal Ice Cavern pillars!
	if _crystal_mat != null:
		_crystal_mat.emission_energy_multiplier = 1.65 + 0.65 * sin(_time * 2.2)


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
