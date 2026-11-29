extends Node3D
## Dynamic harbor life & interactive drawbridge jump controller for
## SHIPYARD / DOCKYARD QUAY (`dockyard`).
##
## Implements 7 bespoke Shipyard systems anchored to DockyardCourse & DockyardWorld:
##   1. Bascule Drawbridge weight-balanced ballistic chasm jump & canal splash
##      setback physics (active at 60 Hz even in headless verification!)
##   2. 4 Animated Moving Gantry Crane Trolleys & Swinging Suspended Containers
##   3. 4 Animated Harbor Tugboats & Cargo Barges cruising turquoise harbor loops
##      (including a red tugboat gliding right under the Bascule Drawbridge!)
##   4. Spinning Mega Cargo Ship Radar Dish + Rising Smokestack Steam Plumes
##   5. Sweeping 360° Volumetric Lighthouse Beacon Beam over the bay
##   6. Fluttering Colorful Maritime Nautical Signal Flag Lines (GPU wind shader!)
##   7. 5 Startling Coastal Seagull Flocks perched on sunlit piers & seawalls

const DockyardCourse := preload("res://scripts/minigames/maps/dockyard/dockyard_course.gd")
const AaaMaterials := preload("res://scripts/minigames/scenery/aaa_materials.gd")
const PropBatch := preload("res://scripts/minigames/scenery/prop_batch.gd")
const SceneryKit := preload("res://scripts/minigames/scenery/scenery_kit.gd")
const RibbonTrack := preload("res://scripts/minigames/tiles/ribbon_track.gd")

const SETBACK_DISTANCE_M: float = 42.0
const SEED: int = 20261130

var _race: Node3D = null
var _spline: RefCounted = null
var _landmarks: Dictionary = {}
var _time: float = 0.0
var _is_headless: bool = false

# 1. Bascule Drawbridge Jump Physics state
var _bridge_site: Dictionary = {}
var _launch_cooldowns: Dictionary = {}
var _pad_cooldowns: Dictionary = {}
var _active_jumpers: Dictionary = {}

# 2. Moving Gantry Crane Trolleys & Swinging Suspended Containers
var _crane_trolleys: Array[Dictionary] = []

# 3. Cruising Harbor Tugboats & Cargo Barges
var _boats: Array[Dictionary] = []

# 4. Spinning Cargo Ship Radar Dish
var _radar_pivot: Node3D = null

# 5. Sweeping Volumetric Lighthouse Beacon Beam
var _lighthouse_pivot: Node3D = null


static func build(holder: Node3D, race: Node3D, spline: RefCounted,
		world_ctx: Dictionary) -> Dictionary:
	var empty: Dictionary = {"objects": 0, "draws": 0, "props": 0}
	if holder == null or race == null or spline == null:
		return empty
	if holder.has_node("DockyardLife"):
		return empty
	var node := new()
	node.name = "DockyardLife"
	holder.add_child(node)
	return node._setup(race, spline, world_ctx)


func _setup(race: Node3D, spline: RefCounted, world_ctx: Dictionary) -> Dictionary:
	_race = race
	_spline = spline
	_is_headless = DisplayServer.get_name() == "headless"
	_landmarks = DockyardCourse.landmarks(spline)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED

	var stats: Dictionary = {"objects": 0, "draws": 0, "props": 0}

	_setup_drawbridge_site()
	_build_moving_gantry_trolleys(world_ctx, stats)
	_build_harbor_tugboats_and_barges(rng, stats)
	_build_ship_radar_and_steam_plumes(world_ctx, stats)
	_build_lighthouse_beacon_beam(world_ctx, stats)
	_build_nautical_signal_flags(world_ctx, stats)
	_build_startling_seagull_flocks(world_ctx, stats)

	set_physics_process(true)
	set_process(not _is_headless)

	stats["objects"] = int(stats["props"]) + 36
	stats["draws"] = _count_draws(self)
	return stats


# --------------------------------------------------------------------------
# 1. Bascule Drawbridge Weight-Balanced Ballistic Launch & Canal Setback
# --------------------------------------------------------------------------


func _setup_drawbridge_site() -> void:
	var db: Dictionary = _landmarks["drawbridge"] as Dictionary
	var take_fr: Dictionary = db["takeoff_frame"] as Dictionary
	var take_pos: Vector3 = take_fr["position"] as Vector3
	var fw: Vector3 = take_fr["forward"] as Vector3
	fw.y = 0.0
	fw = fw.normalized() if fw.length_squared() > 0.001 else Vector3.BACK
	var right: Vector3 = fw.cross(Vector3.UP).normalized()
	var total: float = maxf(float(_spline.total_length), 1.0)
	var s_from: float = float(db["from_s"])
	var s_to: float = float(db["to_s"])
	_bridge_site = {
		"s_takeoff": s_from,
		"s_landing": s_to,
		"s_setback": fposmod(s_from - SETBACK_DISTANCE_M, total),
		"gap_len": maxf(s_to - s_from, 13.5),
		"deck_y": take_pos.y + RibbonTrack.ROAD_SURFACE,
		"lip_pos": Vector3(take_pos.x, take_pos.y + RibbonTrack.ROAD_SURFACE, take_pos.z),
		"forward": fw,
		"right": right,
		"half_width": float(take_fr["half_width"]),
	}


static func required_speed_for(cart: Node3D) -> float:
	if cart == null:
		return 14.5
	var mass: float = clampf(float(cart.call("get_mass")) if cart.has_method("get_mass") else 1200.0, 45.0, 3500.0)
	var weight_t: float = clampf((mass - 45.0) / (3200.0 - 45.0), 0.0, 1.0)
	var top_spd: float = maxf(float(cart.get("max_speed")), 16.0)
	return top_spd * lerpf(0.60, 0.52, weight_t)


func _physics_process(delta: float) -> void:
	if _race == null or not is_instance_valid(_race) or _bridge_site.is_empty():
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

	var lip: Vector3 = _bridge_site["lip_pos"] as Vector3
	var fw: Vector3 = _bridge_site["forward"] as Vector3
	var right: Vector3 = _bridge_site["right"] as Vector3
	var deck_y: float = float(_bridge_site["deck_y"])
	var gap_len: float = float(_bridge_site["gap_len"])
	var hw: float = float(_bridge_site["half_width"])

	for cart: CharacterBody3D in carts:
		var cid: int = cart.get_instance_id()
		var pos: Vector3 = cart.global_position

		# Sustain smooth horizontal launch speed across the 14.5 m shipping canal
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

		# 2. Approach Golden Speed-Boost Chevron Strip (-31.0 .. -21.0 m before lip)
		if along >= -31.0 and along <= -21.0 and absf(lat) <= 4.6 \
				and absf(pos.y - deck_y) < 3.4 and not _pad_cooldowns.has(cid):
			_pad_cooldowns[cid] = 1.2
			var boost_target: float = maxf(float(cart.get("max_speed")) * 1.24, required_speed_for(cart) * 1.32)
			var cur_fwd: float = cart.velocity.dot(fw)
			if cur_fwd < boost_target:
				cart.velocity += fw * (boost_target - cur_fwd)
			cart.set("_pad_burst_timer", 0.65)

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
				var target_horiz: float = maxf(fwd_speed * lerpf(1.26, 1.54, weight_t), 26.8)
				var lat_vel: Vector3 = cart.velocity - fw * raw_fwd
				lat_vel.y = 0.0
				var launch_vy: float = maxf(cart.velocity.y, lerpf(8.4, 9.4, weight_t))
				cart.set("_pad_burst_timer", 0.78)
				cart.velocity = fw * target_horiz + lat_vel * 0.25 + Vector3.UP * launch_vy
				_active_jumpers[cid] = {
					"fw": fw,
					"horiz_speed": target_horiz,
					"timer": 0.68,
				}
				if cart == player_cart and _race.has_method("_toast"):
					_race.call("_toast", "DRAWBRIDGE CANAL LEAP!  ·  %.0f KM/H" % (fwd_speed * 3.6), 1.4)
			elif fwd_speed > 0.4:
				# Crawled onto the raised drawbridge too slowly -> splash into the canal!
				_active_jumpers.erase(cid)
				var drop_pos: Vector3 = lip + fw * 2.2 + right * clampf(lat, -hw * 0.68, hw * 0.68)
				drop_pos.y = deck_y + 0.35
				cart.global_position = drop_pos
				cart.velocity = fw * clampf(fwd_speed, 4.8, 8.2) + Vector3.UP * -5.8

		# 4. Shipping Canal Splash Fall Detection & Smooth Setback Penalty
		if along >= -0.4 and along <= gap_len + 0.8 and pos.y < deck_y - 2.3:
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
				"SPLASHED IN THE CANAL!  ·  NEED %.0f+ KM/H TO CLEAR!" % (required_speed_for(cart) * 3.6), 2.4)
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
# 2. 4 Animated Moving Gantry Crane Trolleys & Swinging Suspended Containers
# --------------------------------------------------------------------------


func _build_moving_gantry_trolleys(world_ctx: Dictionary, stats: Dictionary) -> void:
	var anchors: Variant = world_ctx.get("crane_anchors", [])
	if not (anchors is Array):
		return
	var mat: Material = SceneryKit.vertex_material()
	var idx: int = 0
	for a_v: Variant in anchors as Array:
		if not (a_v is Dictionary):
			continue
		var a: Dictionary = a_v as Dictionary
		var cz: float = float(a["z"])
		var x_min: float = float(a["x_min"])
		var x_max: float = float(a["x_max"])
		var boom_y: float = float(a["boom_y"])
		var c_col: Color = a.get("container_col", Color("f5be22")) as Color

		var trolley := Node3D.new()
		trolley.name = "GantryTrolley_%d" % idx
		trolley.position = Vector3((x_min + x_max) * 0.5, boom_y, cz)
		add_child(trolley)

		# Yellow rolling trolley carriage & bright azure operator glass cab
		var tb := PropBatch.new()
		tb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), Vector3(6.4, 1.5, 6.8), Color("ffd024"))
		tb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, -1.6, 2.2)), Vector3(3.2, 2.4, 2.6), Color("36b0f5"))
		tb.flush_to(trolley, "TrolleyCarriage", false, mat)

		# Swinging pendulum pivot holding hoist cables, yellow spreader bar & container
		# Suspended at y = boom_y - 7.8 = +23.5 m -> >= +12.1 m strictly above ship road!
		var swing := Node3D.new()
		swing.name = "SwingingContainerPivot"
		swing.position = Vector3(0.0, -0.75, 0.0)
		trolley.add_child(swing)

		var cb := PropBatch.new()
		for sx: float in [-2.2, 2.2]:
			for sz: float in [-5.4, 5.4]:
				cb.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(sx, -2.8, sz)), 0.10, 5.6, 6, Color("4c5e73"))
		# Yellow spreader beam gripping container top
		cb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, -5.6, 0.0)), Vector3(4.8, 0.65, 13.8), Color("ffd024"))
		# Colorful suspended shipping container
		cb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, -7.8, 0.0)), Vector3(4.6, 3.6, 13.4), c_col)
		cb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, -7.6, 0.0)), Vector3(4.78, 0.52, 8.2), Color("ffffff"))
		cb.flush_to(swing, "SuspendedContainer", false, mat)

		_crane_trolleys.append({
			"trolley": trolley,
			"swing": swing,
			"x_min": x_min,
			"x_max": x_max,
			"phase": float(a.get("phase", 0.0)),
			"speed": 0.24 + float(idx % 2) * 0.07,
		})
		stats["props"] = int(stats["props"]) + 4
		idx += 1


# --------------------------------------------------------------------------
# 3. 4 Animated Harbor Tugboats & Cargo Barges + Trailing White Foam Wakes
# --------------------------------------------------------------------------


func _build_harbor_tugboats_and_barges(rng: RandomNumberGenerator, stats: Dictionary) -> void:
	var mat: Material = SceneryKit.vertex_material()
	var wake_mat := StandardMaterial3D.new()
	wake_mat.albedo_color = Color(0.92, 0.98, 1.0, 0.56)
	wake_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wake_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wake_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var routes: Variant = _landmarks.get("tugboat_routes", [])
	if not (routes is Array):
		return

	var b_idx: int = 0
	for r_v: Variant in routes as Array:
		if not (r_v is Dictionary):
			continue
		var r_dict: Dictionary = r_v as Dictionary
		var raw_pts: Variant = r_dict.get("points", [])
		if not (raw_pts is Array) or (raw_pts as Array).size() < 3:
			continue
		var ctrl: Array[Vector3] = []
		for p_v: Variant in raw_pts as Array:
			if p_v is Vector3:
				ctrl.append(p_v as Vector3)

		# Smooth closed Catmull-Rom harbor cruise loop
		var loop_pts := PackedVector3Array()
		var n: int = ctrl.size()
		for i in n:
			var p0: Vector3 = ctrl[(i - 1 + n) % n]
			var p1: Vector3 = ctrl[i]
			var p2: Vector3 = ctrl[(i + 1) % n]
			var p3: Vector3 = ctrl[(i + 2) % n]
			for j in 12:
				loop_pts.append(_catmull(p0, p1, p2, p3, float(j) / 12.0))
		var cum := PackedFloat32Array()
		cum.resize(loop_pts.size())
		var tot_len: float = 0.0
		for i in loop_pts.size():
			cum[i] = tot_len
			tot_len += loop_pts[i].distance_to(loop_pts[(i + 1) % loop_pts.size()])

		var is_barge: bool = bool(r_dict.get("is_barge", false))
		var hull_col: Color = r_dict.get("hull_col", Color("d93829")) as Color
		var trim_col: Color = r_dict.get("trim_col", Color("f5be22")) as Color

		var root := Node3D.new()
		root.name = str(r_dict.get("name", "HarborBoat_%d" % b_idx))
		add_child(root)

		var bb := PropBatch.new()
		if is_barge:
			# Wide cargo barge carrying 4 bright stacked containers + aft wheelhouse
			bb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.7, 0.0)), Vector3(11.5, 3.2, 30.0), hull_col.lightened(0.14))
			bb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.45, 0.0)), Vector3(11.8, 0.35, 30.4), Color("ffffff"))
			var b_cols: Array[Color] = [Color("ff4838"), Color("ffd024"), Color("2682f2"), Color("1ec9c0")]
			for side_x: float in [-2.6, 2.6]:
				for kz: float in [-7.0, 4.5]:
					var cc: Color = b_cols[(int(absf(kz)) + (0 if side_x < 0.0 else 1)) % b_cols.size()]
					bb.add_box(Transform3D(Basis.IDENTITY, Vector3(side_x, 4.3, kz)), Vector3(4.2, 3.2, 10.2), cc)
			bb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 5.2, 12.2)), Vector3(6.8, 4.6, 4.4), Color("ffffff"))
			bb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 6.2, 9.95)), Vector3(5.6, 1.4, 0.25), Color("36b0f5"))
		else:
			# Cute chunky stylized Harbor Tugboat (bow points -Z!)
			var tug_hull: Color = hull_col.lightened(0.12)
			bb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.9, 0.0)), Vector3(6.8, 3.2, 15.2), tug_hull)
			bb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.3, -8.2)), Vector3(4.4, 2.6, 3.4), tug_hull)
			# Crisp white deck rubbing rail & slate-rubber bumper tyres along hull sides
			bb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.45, -0.4)), Vector3(7.1, 0.42, 15.8), Color("ffffff"))
			for side_x: float in [-3.55, 3.55]:
				for tz: float in [-4.5, 0.0, 4.5]:
					bb.add_cylinder(Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(side_x, 1.4, tz)),
						0.62, 0.45, 8, Color("3c4756"))
			# Crisp white wheelhouse bridge cabin with wrap-around azure windows
			bb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 4.5, -1.0)), Vector3(4.6, 3.8, 6.2), Color("ffffff"))
			bb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 5.1, -1.0)), Vector3(4.8, 1.35, 6.4), Color("36b0f5"))
			bb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 6.6, -1.0)), Vector3(5.0, 0.45, 6.6), trim_col)
			# Iconic yellow-and-red tugboat smokestack funnel!
			bb.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(0.0, 7.6, 1.4)), 0.85, 3.2, 8, trim_col)
			bb.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(0.0, 8.8, 1.4)), 0.92, 0.72, 8, Color("3c4c60"))

		bb.flush_to(root, "BoatHullMesh", false, mat)

		# Trailing V-shaped white foam wake behind stern (+Z)
		var wake_mesh := PlaneMesh.new()
		wake_mesh.size = Vector2(9.5 if is_barge else 6.4, 18.0 if is_barge else 14.0)
		var wake := MeshInstance3D.new()
		wake.name = "BoatWakeFoam"
		wake.mesh = wake_mesh
		wake.position = Vector3(0.0, 0.14, 22.0 if is_barge else 14.5)
		wake.material_override = wake_mat
		wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(wake)

		_boats.append({
			"node": root,
			"wake": wake,
			"pts": loop_pts,
			"cum": cum,
			"total": maxf(tot_len, 1.0),
			"s": rng.randf() * tot_len,
			"speed": float(r_dict.get("speed", 8.0)),
			"phase": rng.randf() * TAU,
		})
		stats["props"] = int(stats["props"]) + 5
		b_idx += 1


# --------------------------------------------------------------------------
# 4. Spinning Mega Cargo Ship Radar Dish + Rising Smokestack Steam Plumes
# --------------------------------------------------------------------------


func _build_ship_radar_and_steam_plumes(world_ctx: Dictionary, stats: Dictionary) -> void:
	var radar_pos: Vector3 = world_ctx.get("radar_anchor", Vector3(340.5, 33.6, -168.0)) as Vector3
	_radar_pivot = Node3D.new()
	_radar_pivot.name = "CargoShipRadarSpinner"
	_radar_pivot.position = radar_pos
	add_child(_radar_pivot)

	var rb := PropBatch.new()
	rb.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.4, 0.0)), 0.65, 1.0, 8, Color("dfe5ed"))
	rb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.05, 0.0)), Vector3(6.8, 0.55, 0.85), Color("ffffff"))
	rb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.05, 0.0)), Vector3(7.1, 0.22, 0.92), Color("e03628"))
	rb.flush_to(_radar_pivot, "MarineRadarBar", false, SceneryKit.vertex_material())
	stats["props"] = int(stats["props"]) + 2

	# Lazy rising white steam plumes drifting skyward from SS SLOPFREIGHT's twin funnels!
	if not _is_headless:
		var funnels: Variant = world_ctx.get("funnel_anchors", [])
		if funnels is Array:
			var quad := QuadMesh.new()
			quad.size = Vector2(3.6, 3.6)
			var smat := StandardMaterial3D.new()
			smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			smat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			smat.billboard_keep_scale = true
			smat.vertex_color_use_as_albedo = true
			if ResourceLoader.exists("res://assets/textures/foliage/dust_puff.png"):
				smat.albedo_texture = load("res://assets/textures/foliage/dust_puff.png") as Texture2D
			quad.material = smat

			var f_i: int = 0
			for fp_v: Variant in funnels as Array:
				if not (fp_v is Vector3):
					continue
				var p := GPUParticles3D.new()
				p.name = "ShipFunnelSteam_%d" % f_i
				p.position = fp_v as Vector3
				p.amount = 36
				p.lifetime = 4.6
				p.preprocess = 2.5
				p.visibility_aabb = AABB(Vector3(-25.0, -4.0, -25.0), Vector3(50.0, 48.0, 50.0))
				var pm := ParticleProcessMaterial.new()
				pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
				pm.emission_sphere_radius = 1.1
				pm.direction = Vector3(-0.35, 1.0, 0.25)
				pm.spread = 22.0
				pm.initial_velocity_min = 4.2
				pm.initial_velocity_max = 6.8
				pm.gravity = Vector3(-0.5, 0.8, 0.35)
				pm.scale_min = 0.85
				pm.scale_max = 2.6
				var grad := Gradient.new()
				grad.set_color(0, Color(0.96, 0.98, 1.0, 0.65))
				grad.set_color(1, Color(0.92, 0.96, 1.0, 0.0))
				var gtex := GradientTexture1D.new()
				gtex.gradient = grad
				pm.color_ramp = gtex
				p.process_material = pm
				p.draw_pass_1 = quad
				add_child(p)
				f_i += 1


# --------------------------------------------------------------------------
# 5. Sweeping 360° Volumetric Lighthouse Beacon Beam
# --------------------------------------------------------------------------


func _build_lighthouse_beacon_beam(world_ctx: Dictionary, stats: Dictionary) -> void:
	var lantern_pos: Vector3 = world_ctx.get("lighthouse_lantern", Vector3(-368.0, 32.8, 218.0)) as Vector3
	_lighthouse_pivot = Node3D.new()
	_lighthouse_pivot.name = "LighthouseBeaconRotator"
	_lighthouse_pivot.position = lantern_pos
	add_child(_lighthouse_pivot)

	var beam_mat: ShaderMaterial = AaaMaterials.beam_material(Color("fff2b5"), 0.24)
	var cone := CylinderMesh.new()
	cone.top_radius = 1.6
	cone.bottom_radius = 19.0
	cone.height = 175.0
	cone.radial_segments = 14
	cone.cap_top = false
	cone.cap_bottom = false

	# Twin opposing golden volumetric lighthouse beams sweeping 360° over the bay!
	for side: float in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		mi.name = "LighthouseBeam_%s" % ("A" if side > 0.0 else "B")
		mi.mesh = cone
		mi.material_override = beam_mat
		mi.position = Vector3(0.0, -4.5, side * 88.0)
		mi.rotation_degrees = Vector3(side * 87.0, 0.0, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_lighthouse_pivot.add_child(mi)
	stats["props"] = int(stats["props"]) + 2


# --------------------------------------------------------------------------
# 6. Fluttering Colorful Maritime Nautical Signal Flag Lines (GPU Wind Shader)
# --------------------------------------------------------------------------


func _build_nautical_signal_flags(world_ctx: Dictionary, stats: Dictionary) -> void:
	var lines: Variant = world_ctx.get("flag_lines", [])
	if not (lines is Array) or (lines as Array).is_empty():
		return

	var rope_batch := PropBatch.new()
	var flag_verts := PackedVector3Array()
	var flag_norms := PackedVector3Array()
	var flag_uvs := PackedVector2Array()
	var flag_cols := PackedColorArray()

	var pennant_cols: Array[Color] = [
		Color("e8382c"), Color("ffd028"), Color("1e78e8"),
		Color("f7f9fc"), Color("1bc2b8"), Color("ff7824"),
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
			# Thin dark taut halyard cable segment
			var seg_v: Vector3 = p1 - p0
			if seg_v.length() > 0.05:
				var dir: Vector3 = seg_v.normalized()
				var side_v: Vector3 = dir.cross(Vector3.UP).normalized()
				var up_v: Vector3 = side_v.cross(dir).normalized()
				rope_batch.add_box(Transform3D(Basis(side_v, up_v, -dir), (p0 + p1) * 0.5),
					Vector3(0.08, 0.08, seg_v.length()), Color("242b35"))
			# Crisp triangular maritime signal pennant hanging from each span!
			if i >= 1 and i <= segs - 2:
				var col: Color = pennant_cols[(line_idx * 5 + i) % pennant_cols.size()]
				var tip: Vector3 = (p0 + p1) * 0.5 - Vector3.UP * 2.15
				var nrm: Vector3 = (p1 - p0).cross(tip - p0).normalized()
				flag_verts.append_array([p0, p1, tip])
				flag_norms.append_array([nrm, nrm, nrm])
				flag_uvs.append_array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.5, 1.0)])
				flag_cols.append_array([col, col, col.lightened(0.08)])
				stats["props"] = int(stats["props"]) + 1
		line_idx += 1

	rope_batch.flush_to(self, "NauticalFlagHalyards", false, SceneryKit.vertex_material())
	if not flag_verts.is_empty():
		var fmesh := ArrayMesh.new()
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = flag_verts
		arr[Mesh.ARRAY_NORMAL] = flag_norms
		arr[Mesh.ARRAY_TEX_UV] = flag_uvs
		arr[Mesh.ARRAY_COLOR] = flag_cols
		fmesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

		# GPU wind-flutter shader (double-sided, zero CPU cost!)
		var fsh := Shader.new()
		fsh.code = """
shader_type spatial;
render_mode cull_disabled;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = UV.y * UV.y;
	float wave = sin(TIME * 6.5 + wp.x * 0.35 + wp.z * 0.28) * 0.42
		+ cos(TIME * 10.2 + wp.x * 0.72) * 0.16;
	VERTEX.z += wave * w;
	VERTEX.x += wave * 0.35 * w;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.68;
	SPECULAR = 0.15;
}
"""
		var fmat := ShaderMaterial.new()
		fmat.shader = fsh
		var fmi := MeshInstance3D.new()
		fmi.name = "NauticalSignalFlags"
		fmi.mesh = fmesh
		fmi.material_override = fmat
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(fmi)


# --------------------------------------------------------------------------
# 7. Startling Coastal Seagull Flocks (5 flocks / 30 harbor seagulls)
# --------------------------------------------------------------------------


func _build_startling_seagull_flocks(world_ctx: Dictionary, stats: Dictionary) -> void:
	var raw_sites: Variant = world_ctx.get("seagull_sites", [])
	var sites: Array[Dictionary] = []
	if raw_sites is Array:
		for sv: Variant in raw_sites as Array:
			if sv is Dictionary:
				sites.append(sv as Dictionary)
	if sites.is_empty():
		return
	var flock := AaaMaterials.StartlingBirdFlock.new()
	flock.name = "ShipyardHarborSeagulls"
	add_child(flock)
	# Crisp white body, coastal slate-grey wings, bright golden-orange seagull beak!
	flock.setup(sites, Color("f7f9fc"), Color("8f9eb0"), Color("f59e24"), 28.0)
	stats["props"] = int(stats["props"]) + sites.size() * 6


# --------------------------------------------------------------------------
# Per-Frame Visual Animation Loop (skipped cleanly under --headless)
# --------------------------------------------------------------------------


func _process(delta: float) -> void:
	_time += delta

	# 2. Glide Gantry Crane Trolleys & gently swing suspended shipping containers
	for ct: Dictionary in _crane_trolleys:
		var trolley: Node3D = ct["trolley"] as Node3D
		var swing: Node3D = ct["swing"] as Node3D
		var phase: float = float(ct["phase"])
		var spd: float = float(ct["speed"])
		var u: float = 0.5 + 0.5 * sin(_time * spd + phase)
		var prev_x: float = trolley.position.x
		var new_x: float = lerpf(float(ct["x_min"]), float(ct["x_max"]), u)
		trolley.position.x = new_x
		var vx: float = (new_x - prev_x) / maxf(delta, 0.001)
		swing.rotation.z = clampf(-vx * 0.006 + sin(_time * 1.65 + phase) * 0.055, -0.18, 0.18)

	# 3. Cruise Harbor Tugboats & Cargo Barges smoothly with ocean bobbing
	for bt: Dictionary in _boats:
		var node: Node3D = bt["node"] as Node3D
		var wake: MeshInstance3D = bt["wake"] as MeshInstance3D
		var pts: PackedVector3Array = bt["pts"] as PackedVector3Array
		var cum: PackedFloat32Array = bt["cum"] as PackedFloat32Array
		var total: float = float(bt["total"])
		var s: float = fposmod(float(bt["s"]) + delta * float(bt["speed"]), total)
		bt["s"] = s
		var sample_b: Dictionary = _sample_loop(pts, cum, total, s)
		var bpos: Vector3 = sample_b["pos"] as Vector3
		var bdir: Vector3 = sample_b["dir"] as Vector3
		var ph: float = float(bt["phase"])
		bpos.y = -1.2 + sin(_time * 2.1 + ph) * 0.22
		node.position = bpos
		var byaw: float = atan2(-bdir.x, -bdir.z)
		var pitch: float = sin(_time * 1.8 + ph) * 0.038
		var roll: float = cos(_time * 2.3 + ph) * 0.048
		node.rotation = Vector3(pitch, byaw, roll)
		if wake != null:
			wake.scale.x = 1.0 + sin(_time * 3.4 + ph) * 0.12

	# 4. Spin Mega Cargo Ship Marine Radar Bar
	if _radar_pivot != null:
		_radar_pivot.rotation.y += delta * 2.4

	# 5. Sweep Volumetric Lighthouse Beacon 360° across the bay
	if _lighthouse_pivot != null:
		_lighthouse_pivot.rotation.y += delta * 0.52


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
	var dir: Vector3 = (pts[nxt] - pts[low])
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
