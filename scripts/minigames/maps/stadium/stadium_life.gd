extends Node3D
## Live dynamic & interactive atmosphere controller for STADIUM CIRCUIT.
##
## Implements all 8 bespoke animated features (paused only under --headless):
##   1. Dense wind-swaying instanced 3D infield grass with kart push-away
##   2. Startling white-and-blue stadium birds perched along sunlit track edges
##   3. Animated cheering bleacher crowds + rolling 360° Mexican stadium wave
##   4. 3D Confetti Cannons firing at Start/Finish Arch & Skywalk Jump landing
##   5. Synced trackside LED light-wave pace pods chasing kart progress
##   6. Sweeping volumetric stadium spotlights from the 4 corner floodlight towers
##   7. 4 Autonomous quad-rotor broadcast camera drones with spinning rotors
##   8. Shifting chicane energy gates, fluttering roof pennants & spark fountains

const AaaMaterials := preload("res://scripts/minigames/scenery/aaa_materials.gd")
const StadiumCourse := preload("res://scripts/minigames/maps/stadium/stadium_course.gd")
const SceneryKit := preload("res://scripts/minigames/scenery/scenery_kit.gd")
const PropBatch := preload("res://scripts/minigames/scenery/prop_batch.gd")

const CONFETTI_TEX_PATH: String = "res://assets/textures/fx/confetti.png"
const SPARK_TEX_PATH: String = "res://assets/textures/fx/spark_streak.png"

const LED_WAVE_GROUPS: int = 8

## GPU vertex-animated cheering crowd + rolling 360° Mexican stadium wave shader.
const CROWD_SHADER_CODE: String = """
shader_type spatial;
render_mode cull_disabled;

uniform float wave_speed = 0.85;
uniform float cheer_speed = 6.2;

varying vec3 v_col;
varying float v_wave;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float rnd = hash21(floor(origin.xz * 0.6));
	float ang = atan(origin.z, origin.x);
	float wave_ang = mod(TIME * wave_speed, 6.2831853) - 3.1415926;
	float diff = atan(sin(ang - wave_ang), cos(ang - wave_ang));
	float wave = exp(-diff * diff * 7.5);
	float cheer = abs(sin(TIME * (cheer_speed + rnd * 2.8) + rnd * 6.28318));
	float local_y = VERTEX.y;
	float jump = cheer * 0.24 + wave * 0.88;
	VERTEX.y += jump;
	if (local_y > 0.72) {
		VERTEX.x += sin(TIME * 11.0 + rnd * 12.0) * (0.04 + wave * 0.08);
	}
	v_col = local_y > 0.90 ? vec3(0.98, 0.83, 0.68) : COLOR.rgb;
	v_wave = wave;
}

void fragment() {
	ALBEDO = v_col * (0.94 + v_wave * 0.22);
	ROUGHNESS = 0.78;
	EMISSION = v_col * (v_wave * 0.14);
}
"""

## GPU vertex-fluttering championship pennant shader for stadium roof flags.
const PENNANT_SHADER_CODE: String = """
shader_type spatial;
render_mode cull_disabled;

uniform float wind_speed = 6.8;

varying vec3 v_col;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float phase = origin.x * 0.06 + origin.z * 0.06;
	float tip = clamp(VERTEX.z / 4.2, 0.0, 1.0);
	float flutter = sin(TIME * wind_speed + phase + tip * 4.5) * 0.55 * tip;
	VERTEX.x += flutter;
	VERTEX.y += cos(TIME * wind_speed * 0.75 + phase + tip * 3.0) * 0.22 * tip;
	v_col = COLOR.rgb;
}

void fragment() {
	ALBEDO = v_col;
	ROUGHNESS = 0.68;
	BACKLIGHT = v_col * 0.25;
}
"""

var _spline: RefCounted = null
var _time: float = 0.0
var _led_mats: Array[StandardMaterial3D] = []
var _spotlights: Array[Dictionary] = []
var _drones: Array[Dictionary] = []
var _confetti_emitters: Array[Dictionary] = []
var _spark_emitters: Array[Dictionary] = []
var _gate_mats: Array[StandardMaterial3D] = []


static func build(holder: Node3D, race: Node3D, spline: RefCounted,
		arena_ctx: Dictionary) -> Node3D:
	var life: Node3D = new()
	life.name = "StadiumLife"
	holder.add_child(life)
	life.call("_setup", race, spline, arena_ctx)
	return life


func _setup(race: Node3D, spline: RefCounted, arena_ctx: Dictionary) -> void:
	_spline = spline
	_build_infield_grass(race, spline)
	_build_startling_birds(spline)
	_build_cheering_crowd(arena_ctx)
	_build_confetti_cannons(arena_ctx)
	_build_led_light_wave(spline)
	_build_volumetric_spotlights(arena_ctx)
	_build_broadcast_drones()
	_build_chicane_gates_pennants_sparks(spline, arena_ctx)
	set_process(DisplayServer.get_name() != "headless")


# --------------------------------------------------------------------------
# 1. Dense Wind-Swaying Instanced 3D Infield Grass (with kart push-away)
# --------------------------------------------------------------------------


func _build_infield_grass(race: Node3D, spline: RefCounted) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40821
	var transforms: Array = []
	var target_count: int = 2850
	var attempts: int = 0
	var max_attempts: int = 9200

	while transforms.size() < target_count and attempts < max_attempts:
		attempts += 1
		var wx: float = rng.randf_range(-255.0, 255.0)
		var wz: float = rng.randf_range(-175.0, 175.0)
		# Stay cleanly inside the stadium inner concourse wall
		if StadiumCourse.bowl_norm(wx, wz, -6.0) >= 0.96:
			continue
		# Keep pit lane complex and concrete pit pad clear of grass
		if wx > -54.0 and wx < 78.0 and wz > 84.0 and wz < 126.0:
			continue
		# Strictly avoid road & rallycross footprints
		var info: Dictionary = spline.call("plan_closest", Vector3(wx, 0.0, wz))
		var dist: float = float(info.get("distance", 0.0))
		var s_near: float = float(info.get("s", 0.0))
		var hw: float = float(spline.call("half_width_at", s_near))
		if dist < hw + 2.6:
			continue
		# Avoid Skywalk Jump split route projection band
		if wx > -115.0 and wx < 80.0 and wz > -136.0 and wz < -114.0:
			continue

		var sc_xz: float = rng.randf_range(1.15, 2.05)
		var sc_y: float = rng.randf_range(0.85, 1.38)
		var rot_y: float = rng.randf() * TAU
		var xform := Transform3D(
			Basis(Vector3.UP, rot_y).scaled(Vector3(sc_xz, sc_y, sc_xz)),
			Vector3(wx, -0.17, wz))
		transforms.append(xform)

	var grass_mat: ShaderMaterial = AaaMaterials.grass_material(
		race, Color("20661a"), Color("58b82c"), Color("8de038"), 0.88, 0.62, 0.24)
	grass_mat.set_shader_parameter("stripe_width", 14.0)
	AaaMaterials.spawn_foliage_field(self, "StadiumInfieldGrass", transforms, grass_mat, false)


# --------------------------------------------------------------------------
# 2. Startling Stadium Birds Perched Along Sunlit Track Edges
# --------------------------------------------------------------------------


func _build_startling_birds(spline: RefCounted) -> void:
	var total: float = float(spline.get("total_length"))
	var fracs: Array[float] = [0.055, 0.165, 0.36, 0.66, 0.885]
	var sites: Array[Dictionary] = []
	for idx in fracs.size():
		var frame: Dictionary = spline.call("sample", total * fracs[idx])
		var pos: Vector3 = frame["position"] as Vector3
		var fwd: Vector3 = (frame["forward"] as Vector3).normalized()
		var right: Vector3 = (frame["right"] as Vector3).normalized()
		var up: Vector3 = (frame["up"] as Vector3).normalized()
		var hw: float = float(frame.get("half_width", 9.5))
		var side: float = -1.0 if idx % 2 == 0 else 1.0
		var perch_pos: Vector3 = pos + right * (side * (hw * 0.58)) + up * 0.10
		sites.append({
			"pos": perch_pos,
			"count": 6 if idx < 3 else 5,
			"spread": 3.2,
			"fly_dir": (fwd * 0.45 - right * side * 0.55 + Vector3.UP * 1.15).normalized(),
		})
	var flock := AaaMaterials.StartlingBirdFlock.new()
	flock.name = "StadiumStartlingBirds"
	add_child(flock)
	flock.setup(sites, Color("f6fbff"), Color("2a7ee6"), Color("ffb828"), 28.0)


# --------------------------------------------------------------------------
# 3. Animated Cheering Bleacher Crowds + Rolling 360° Mexican Stadium Wave
# --------------------------------------------------------------------------


func _build_cheering_crowd(arena_ctx: Dictionary) -> void:
	var xforms: Array = arena_ctx.get("crowd_transforms", []) as Array
	var cols: Array = arena_ctx.get("crowd_colors", []) as Array
	if xforms.is_empty():
		return
	var mesh: ArrayMesh = _spectator_mesh()
	var sh := Shader.new()
	sh.code = CROWD_SHADER_CODE
	var mat := ShaderMaterial.new()
	mat.shader = sh

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i] as Transform3D)
		mm.set_instance_color(i, cols[i] as Color)

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "StadiumCheeringCrowd"
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


static func _spectator_mesh() -> ArrayMesh:
	# Compact stylized cartoon fan: torso + round head + cheering raised arms
	var batch := PropBatch.new()
	batch.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.52, 0.0)), Vector3(0.68, 0.78, 0.44), Color.WHITE)
	batch.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.12, 0.0)), Vector3(0.46, 0.44, 0.44), Color("ffe4c4"))
	batch.add_box(Transform3D(Basis(Vector3.FORWARD, 0.45), Vector3(-0.46, 0.92, 0.08)),
		Vector3(0.20, 0.52, 0.20), Color.WHITE)
	batch.add_box(Transform3D(Basis(Vector3.FORWARD, -0.45), Vector3(0.46, 0.92, 0.08)),
		Vector3(0.20, 0.52, 0.20), Color.WHITE)
	return batch.build()


# --------------------------------------------------------------------------
# 4. 3D Confetti Cannons (Start/Finish Arch & Skywalk Jump Landing)
# --------------------------------------------------------------------------


func _build_confetti_cannons(arena_ctx: Dictionary) -> void:
	var arch_pos: Vector3 = arena_ctx.get("arch_pos", Vector3(-58.0, 0.0, 142.0)) as Vector3
	var arch_right: Vector3 = arena_ctx.get("arch_right", Vector3.BACK) as Vector3
	var sky_land: Vector3 = arena_ctx.get("skywalk_landing", Vector3(-106.0, 13.8, -138.0)) as Vector3

	var cannon_sites: Array[Dictionary] = [
		{"pos": arch_pos - arch_right * 13.4 + Vector3.UP * 4.4, "trigger": arch_pos, "dir": (arch_right * 0.55 + Vector3.UP).normalized()},
		{"pos": arch_pos + arch_right * 13.4 + Vector3.UP * 4.4, "trigger": arch_pos, "dir": (-arch_right * 0.55 + Vector3.UP).normalized()},
		{"pos": sky_land + Vector3(0.0, 1.5, -10.0), "trigger": sky_land, "dir": Vector3(0.0, 1.0, 0.45).normalized()},
		{"pos": sky_land + Vector3(0.0, 1.5, 10.0), "trigger": sky_land, "dir": Vector3(0.0, 1.0, -0.45).normalized()},
	]

	var conf_tex: Texture2D = load(CONFETTI_TEX_PATH) as Texture2D if ResourceLoader.exists(CONFETTI_TEX_PATH) else null
	var quad_mat := StandardMaterial3D.new()
	quad_mat.vertex_color_use_as_albedo = true
	quad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	quad_mat.particles_anim_h_frames = 1
	quad_mat.particles_anim_v_frames = 1
	quad_mat.particles_anim_loop = false
	quad_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if conf_tex != null:
		quad_mat.albedo_texture = conf_tex

	var quad := QuadMesh.new()
	quad.size = Vector2(0.55, 0.55)
	quad.material = quad_mat

	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color("ff4242"), Color("ffcf2e"), Color("24dcff"),
		Color("52e046"), Color("f254b8"), Color("ff8c2e"),
	])
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad

	for idx in cannon_sites.size():
		var cs: Dictionary = cannon_sites[idx]
		var gpu := GPUParticles3D.new()
		gpu.name = "ConfettiCannon_%d" % idx
		gpu.position = cs["pos"] as Vector3
		gpu.amount = 64
		gpu.lifetime = 3.2
		gpu.explosiveness = 0.25
		gpu.draw_pass_1 = quad

		var pm := ParticleProcessMaterial.new()
		pm.direction = cs["dir"] as Vector3
		pm.spread = 34.0
		pm.initial_velocity_min = 12.0
		pm.initial_velocity_max = 22.0
		pm.gravity = Vector3(0.0, -7.8, 0.0)
		pm.damping_min = 1.4
		pm.damping_max = 2.6
		pm.angular_velocity_min = -260.0
		pm.angular_velocity_max = 260.0
		pm.color_initial_ramp = grad_tex
		gpu.process_material = pm
		add_child(gpu)
		_confetti_emitters.append({
			"node": gpu,
			"trigger": cs["trigger"] as Vector3,
			"cooldown": 0.0,
		})


# --------------------------------------------------------------------------
# 5. Synced Trackside LED Light-Wave Pulses
# --------------------------------------------------------------------------


func _build_led_light_wave(spline: RefCounted) -> void:
	var total: float = float(spline.get("total_length"))
	var pod_count: int = 48
	var pod_groups: Array[PropBatch] = []
	for _g in LED_WAVE_GROUPS:
		pod_groups.append(PropBatch.new())
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("20dcff")
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.emission_enabled = true
		mat.emission = Color("20dcff")
		mat.emission_energy_multiplier = 1.6
		mat.roughness = 0.25
		_led_mats.append(mat)

	var post_batch := PropBatch.new()
	for i in pod_count:
		var s: float = total * float(i) / float(pod_count)
		var frame: Dictionary = spline.call("sample", s)
		var pos: Vector3 = frame["position"] as Vector3
		var fwd: Vector3 = (frame["forward"] as Vector3).normalized()
		var right: Vector3 = (frame["right"] as Vector3).normalized()
		var up: Vector3 = (frame["up"] as Vector3).normalized()
		var hw: float = float(frame.get("half_width", 9.5))
		var p_base: Vector3 = pos + right * (hw + 2.55) + up * 0.2
		var basis := Basis(right, up, -fwd)
		# Dark navy pod housing + glowing chevron light bar
		post_batch.add_box(Transform3D(basis, p_base + up * 1.55), Vector3(0.45, 3.1, 0.65), Color("1e2c48"))
		var grp: int = i % LED_WAVE_GROUPS
		pod_groups[grp].add_box(Transform3D(basis, p_base + up * 2.55 - right * 0.22),
			Vector3(0.32, 1.45, 0.95), Color.WHITE)

	post_batch.flush_to(self, "TrackLedPodPosts", false, SceneryKit.vertex_material())
	for g in LED_WAVE_GROUPS:
		pod_groups[g].flush_to(self, "TrackLedWaveGroup_%d" % g, false, _led_mats[g])


# --------------------------------------------------------------------------
# 6. Sweeping Volumetric Stadium Spotlights
# --------------------------------------------------------------------------


func _build_volumetric_spotlights(arena_ctx: Dictionary) -> void:
	var anchors: Array = arena_ctx.get("floodlight_anchors", []) as Array
	var cone := CylinderMesh.new()
	cone.top_radius = 1.6
	cone.bottom_radius = 22.0
	cone.height = 115.0
	cone.radial_segments = 16
	cone.cap_top = false
	cone.cap_bottom = false

	for a_idx in anchors.size():
		var anc: Dictionary = anchors[a_idx] as Dictionary
		var pos: Vector3 = anc["pos"] as Vector3
		var base_yaw: float = float(anc["yaw"])
		for b_i in 2:
			var pivot := Node3D.new()
			pivot.name = "VolumetricSpotlight_%d_%d" % [a_idx, b_i]
			pivot.position = pos + Vector3(float(b_i * 2 - 1) * 4.5, 0.0, 0.0)
			add_child(pivot)

			var beam := MeshInstance3D.new()
			beam.mesh = cone
			# Orient cone downward-forward from pivot origin
			beam.position = Vector3(0.0, -57.5, 0.0)
			var col: Color = Color("66e8ff") if (a_idx + b_i) % 2 == 0 else Color("ffe894")
			beam.material_override = AaaMaterials.beam_material(col, 0.12)
			beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pivot.add_child(beam)

			_spotlights.append({
				"pivot": pivot,
				"base_yaw": base_yaw,
				"phase": float(a_idx) * 1.55 + float(b_i) * 2.4,
				"speed": 0.42 + float(b_i) * 0.18,
			})


# --------------------------------------------------------------------------
# 7. Autonomous Broadcast Camera Drones (4 Quad-Rotors with Spinning Blades)
# --------------------------------------------------------------------------


func _build_broadcast_drones() -> void:
	var hull_mat := StandardMaterial3D.new()
	hull_mat.albedo_color = Color("1f2d4c")
	hull_mat.roughness = 0.35
	hull_mat.metallic = 0.45

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color("f4f8ff")
	trim_mat.roughness = 0.40

	var rotor_mat := StandardMaterial3D.new()
	rotor_mat.albedo_color = Color("24dcff")
	rotor_mat.emission_enabled = true
	rotor_mat.emission = Color("24dcff")
	rotor_mat.emission_energy_multiplier = 1.4

	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.albedo_color = Color("ff2838")
	beacon_mat.emission_enabled = true
	beacon_mat.emission = Color("ff2432")
	beacon_mat.emission_energy_multiplier = 2.6

	var body_box := BoxMesh.new()
	body_box.size = Vector3(2.2, 0.72, 2.8)
	var arm_box := BoxMesh.new()
	arm_box.size = Vector3(4.6, 0.22, 0.28)
	var blade_box := BoxMesh.new()
	blade_box.size = Vector3(1.65, 0.06, 0.24)
	var cam_cyl := CylinderMesh.new()
	cam_cyl.top_radius = 0.38
	cam_cyl.bottom_radius = 0.48
	cam_cyl.height = 0.85
	var beacon_sph := SphereMesh.new()
	beacon_sph.radius = 0.24
	beacon_sph.height = 0.48

	for d_i in 4:
		var root := Node3D.new()
		root.name = "BroadcastDrone_%d" % d_i
		add_child(root)

		var hull := MeshInstance3D.new()
		hull.mesh = body_box
		hull.material_override = hull_mat
		hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(hull)

		var cam := MeshInstance3D.new()
		cam.mesh = cam_cyl
		cam.position = Vector3(0.0, -0.58, -0.65)
		cam.rotation_degrees = Vector3(72.0, 0.0, 0.0)
		cam.material_override = trim_mat
		cam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(cam)

		var beacon := MeshInstance3D.new()
		beacon.mesh = beacon_sph
		beacon.position = Vector3(0.0, 0.56, 0.0)
		beacon.material_override = beacon_mat
		beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(beacon)

		for a_rot: float in [PI * 0.25, -PI * 0.25]:
			var arm := MeshInstance3D.new()
			arm.mesh = arm_box
			arm.rotation.y = a_rot
			arm.material_override = trim_mat
			arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(arm)

		var rotors: Array[Node3D] = []
		for rx: float in [-1.62, 1.62]:
			for rz: float in [-1.62, 1.62]:
				var rp := Node3D.new()
				rp.position = Vector3(rx, 0.26, rz)
				root.add_child(rp)
				var b1 := MeshInstance3D.new()
				b1.mesh = blade_box
				b1.material_override = rotor_mat
				b1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				rp.add_child(b1)
				var b2 := MeshInstance3D.new()
				b2.mesh = blade_box
				b2.rotation.y = PI * 0.5
				b2.material_override = rotor_mat
				b2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				rp.add_child(b2)
				rotors.append(rp)

		_drones.append({
			"node": root,
			"rotors": rotors,
			"phase": float(d_i) * PI * 0.5,
			"rx": 145.0 + float(d_i % 2) * 38.0,
			"rz": 88.0 + float((d_i + 1) % 2) * 26.0,
			"alt": 24.0 + float(d_i) * 3.8,
			"speed": 0.24 + float(d_i) * 0.045,
			"dir": 1.0 if d_i % 2 == 0 else -1.0,
		})


# --------------------------------------------------------------------------
# 8. Shifting Chicane Energy Gates, Fluttering Pennants & Spark Fountains
# --------------------------------------------------------------------------


func _build_chicane_gates_pennants_sparks(spline: RefCounted,
		arena_ctx: Dictionary) -> void:
	# 8a. 3 Shifting Chicane & Skywalk Energy Gates spanning cleanly over road
	var total: float = float(spline.get("total_length"))
	var gate_fracs: Array[float] = [0.305, 0.595, 0.785]
	var gate_frames := PropBatch.new()
	for idx in gate_fracs.size():
		var frame: Dictionary = spline.call("sample", total * gate_fracs[idx])
		var pos: Vector3 = frame["position"] as Vector3
		var fwd: Vector3 = (frame["forward"] as Vector3).normalized()
		var right: Vector3 = (frame["flat_right"] as Vector3).normalized()
		var hw: float = float(frame.get("half_width", 8.6))
		var span: float = hw + 3.2
		var xf := Transform3D(Basis(right, Vector3.UP, -fwd), pos)

		# Twin angled navy-steel portals outside barriers + high overhead beam (y = 8.4 m!)
		for side: float in [-1.0, 1.0]:
			gate_frames.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(side * span, 4.2, 0.0)),
				Vector3(1.4, 9.2, 1.8), Color("1f2c48"))
		gate_frames.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 8.6, 0.0)),
			Vector3(span * 2.0 + 1.8, 1.25, 1.9), Color("1f2c48"))

		var g_mat := StandardMaterial3D.new()
		g_mat.albedo_color = Color("22e0ff")
		g_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		g_mat.emission_enabled = true
		g_mat.emission = Color("22e0ff")
		g_mat.emission_energy_multiplier = 2.0
		g_mat.roughness = 0.2
		_gate_mats.append(g_mat)

		var chev_batch := PropBatch.new()
		for c_i in range(-2, 3):
			chev_batch.add_box(xf * Transform3D(Basis(Vector3.FORWARD, 0.35),
				Vector3(float(c_i) * 3.1, 7.75, 0.0)), Vector3(1.8, 0.36, 0.65), Color.WHITE)
		chev_batch.flush_to(self, "ChicaneEnergyGateGlow_%d" % idx, false, g_mat)

	gate_frames.flush_to(self, "ChicaneEnergyGateFrames", true, SceneryKit.vertex_material())

	# 8b. Fluttering Championship Roof Pennants (GPU vertex-animated MultiMesh!)
	var p_anchors: Array = arena_ctx.get("pennant_anchors", []) as Array
	if not p_anchors.is_empty():
		var pole_batch := PropBatch.new()
		var flag_xforms: Array = []
		var flag_cols: Array = []
		var palette: Array[Color] = [
			Color("f23c34"), Color("ffcb2c"), Color("20c8ff"),
			Color("42d448"), Color("a454f2"), Color("ff7a28"), Color("ffffff"),
		]
		for i in p_anchors.size():
			var pa: Dictionary = p_anchors[i] as Dictionary
			var p_pos: Vector3 = pa["pos"] as Vector3
			var p_yaw: float = float(pa["yaw"])
			pole_batch.add_cylinder(Transform3D(Basis.IDENTITY, p_pos + Vector3.UP * 3.6),
				0.18, 7.2, 6, Color("e8eff8"))
			flag_xforms.append(Transform3D(Basis(Vector3.UP, p_yaw), p_pos + Vector3.UP * 6.5))
			flag_cols.append(palette[i % palette.size()])
		pole_batch.flush_to(self, "StadiumRoofFlagpoles", false, SceneryKit.vertex_material())

		var flag_sh := Shader.new()
		flag_sh.code = PENNANT_SHADER_CODE
		var flag_mat := ShaderMaterial.new()
		flag_mat.shader = flag_sh
		var flag_mm := MultiMesh.new()
		flag_mm.transform_format = MultiMesh.TRANSFORM_3D
		flag_mm.use_colors = true
		flag_mm.mesh = _pennant_mesh()
		flag_mm.instance_count = flag_xforms.size()
		for i in flag_xforms.size():
			flag_mm.set_instance_transform(i, flag_xforms[i] as Transform3D)
			flag_mm.set_instance_color(i, flag_cols[i] as Color)
		var flag_mmi := MultiMeshInstance3D.new()
		flag_mmi.name = "StadiumRoofPennants"
		flag_mmi.multimesh = flag_mm
		flag_mmi.material_override = flag_mat
		flag_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(flag_mmi)

	# 8c. Celebratory Pyrotechnic Spark Fountains at Start/Finish Arch & Nitro Bowl Exit
	var arch_pos: Vector3 = arena_ctx.get("arch_pos", Vector3(-58.0, 0.0, 142.0)) as Vector3
	var arch_right: Vector3 = arena_ctx.get("arch_right", Vector3.BACK) as Vector3
	var nitro_exit: Vector3 = arena_ctx.get("nitro_exit", Vector3(-168.0, 1.8, 138.0)) as Vector3
	var spark_sites: Array[Dictionary] = [
		{"pos": arch_pos - arch_right * 13.8 + Vector3.UP * 0.6, "trigger": arch_pos},
		{"pos": arch_pos + arch_right * 13.8 + Vector3.UP * 0.6, "trigger": arch_pos},
		{"pos": nitro_exit + Vector3(0.0, 0.6, -14.2), "trigger": nitro_exit},
		{"pos": nitro_exit + Vector3(0.0, 0.6, 14.2), "trigger": nitro_exit},
	]
	var spark_tex: Texture2D = load(SPARK_TEX_PATH) as Texture2D if ResourceLoader.exists(SPARK_TEX_PATH) else null
	var sp_mat := StandardMaterial3D.new()
	sp_mat.vertex_color_use_as_albedo = true
	sp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sp_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sp_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sp_mat.particles_anim_h_frames = 1
	sp_mat.particles_anim_v_frames = 1
	sp_mat.particles_anim_loop = false
	sp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if spark_tex != null:
		sp_mat.albedo_texture = spark_tex
	var sp_quad := QuadMesh.new()
	sp_quad.size = Vector2(0.42, 0.85)
	sp_quad.material = sp_mat

	for idx in spark_sites.size():
		var ss: Dictionary = spark_sites[idx]
		var gpu := GPUParticles3D.new()
		gpu.name = "PyroSparkFountain_%d" % idx
		gpu.position = ss["pos"] as Vector3
		gpu.amount = 42
		gpu.lifetime = 1.35
		gpu.draw_pass_1 = sp_quad
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3.UP
		pm.spread = 16.0
		pm.initial_velocity_min = 10.5
		pm.initial_velocity_max = 17.5
		pm.gravity = Vector3(0.0, -14.0, 0.0)
		pm.color = Color("ffd95c") if idx % 2 == 0 else Color("5ceeff")
		gpu.process_material = pm
		add_child(gpu)
		_spark_emitters.append({
			"node": gpu,
			"trigger": ss["trigger"] as Vector3,
		})


static func _pennant_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var segs: int = 4
	var length: float = 4.2
	var half_h: float = 1.05
	for i in segs:
		var t0: float = float(i) / float(segs)
		var t1: float = float(i + 1) / float(segs)
		var z0: float = t0 * length
		var z1: float = t1 * length
		var h0: float = half_h * (1.0 - t0 * 0.85)
		var h1: float = half_h * (1.0 - t1 * 0.85)
		var a := Vector3(0.0, -h0, z0)
		var b := Vector3(0.0, h0, z0)
		var c := Vector3(0.0, h1, z1)
		var d := Vector3(0.0, -h1, z1)
		verts.append_array([a, b, c, a, c, d])
		for _k in 6:
			norms.append(Vector3.RIGHT)
			cols.append(Color.WHITE)
	var mesh := ArrayMesh.new()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


# --------------------------------------------------------------------------
# Per-frame lightweight animation stepper (skipped under --headless)
# --------------------------------------------------------------------------


func _process(delta: float) -> void:
	_time += delta

	# Collect active kart positions once per frame for reactive cannons & LED wave
	var karts: Array[Vector3] = []
	var tree: SceneTree = get_tree()
	if tree != null:
		for n: Node in tree.get_nodes_in_group("player"):
			if n is Node3D:
				karts.append((n as Node3D).global_position)
		for n: Node in tree.get_nodes_in_group("ai_player"):
			if n is Node3D:
				karts.append((n as Node3D).global_position)

	# 1. Synced Trackside LED Light-Wave Pulses (synced to lead player progress!)
	var wave_phase: float = _time * 4.5
	if not karts.is_empty() and _spline != null:
		var info: Dictionary = _spline.call("plan_closest", karts[0])
		var total: float = maxf(float(_spline.get("total_length")), 1.0)
		wave_phase = (float(info.get("s", 0.0)) / total) * 48.0 + _time * 2.2
	for g in _led_mats.size():
		var pulse: float = 0.5 + 0.5 * sin((wave_phase - float(g)) * (TAU / float(LED_WAVE_GROUPS)))
		var energy: float = 0.75 + pow(pulse, 2.2) * 2.6
		var col: Color = Color("20dcff").lerp(Color("ffd038"), pow(pulse, 3.0))
		_led_mats[g].emission = col
		_led_mats[g].albedo_color = col
		_led_mats[g].emission_energy_multiplier = energy

	# 2. Shifting Chicane Energy Gate Pulses
	for i in _gate_mats.size():
		var p: float = 0.5 + 0.5 * sin(_time * 3.8 + float(i) * 2.1)
		var c: Color = Color("22e0ff").lerp(Color("ffd038"), p)
		_gate_mats[i].emission = c
		_gate_mats[i].albedo_color = c
		_gate_mats[i].emission_energy_multiplier = 1.4 + p * 1.4

	# 3. Sweeping Volumetric Stadium Spotlights (tilted inward over the bowl)
	for sp: Dictionary in _spotlights:
		var pivot: Node3D = sp["pivot"] as Node3D
		var base_yaw: float = float(sp["base_yaw"])
		var ph: float = float(sp["phase"])
		var spd: float = float(sp["speed"])
		pivot.rotation.y = base_yaw + sin(_time * spd + ph) * 0.58
		pivot.rotation.x = -0.62 + cos(_time * spd * 0.75 + ph) * 0.22

	# 4. Autonomous Broadcast Camera Drones with Spinning Rotors
	for dr: Dictionary in _drones:
		var node: Node3D = dr["node"] as Node3D
		var ph: float = float(dr["phase"])
		var rx: float = float(dr["rx"])
		var rz: float = float(dr["rz"])
		var alt: float = float(dr["alt"])
		var spd: float = float(dr["speed"]) * float(dr["dir"])
		var a: float = _time * spd + ph
		var nx: float = cos(a) * rx
		var nz: float = sin(a * 2.0) * rz * 0.5 + sin(a) * rz * 0.5
		var ny: float = alt + sin(_time * 1.4 + ph) * 2.6
		var dx: float = -sin(a) * rx * spd
		var dz: float = (cos(a * 2.0) * 2.0 * 0.5 + cos(a) * 0.5) * rz * spd
		node.position = Vector3(nx, ny, nz)
		node.rotation.y = atan2(-dx, -dz)
		node.rotation.z = clampf(sin(a) * 0.24, -0.32, 0.32)
		node.rotation.x = -0.10
		for rp: Node3D in dr["rotors"] as Array:
			rp.rotation.y += delta * 26.0

	# 5. Reactive Confetti Cannons & Pyrotechnic Spark Fountains
	for ce: Dictionary in _confetti_emitters:
		var trig: Vector3 = ce["trigger"] as Vector3
		var near: bool = false
		for kp: Vector3 in karts:
			if kp.distance_squared_to(trig) < 28.0 * 28.0:
				near = true
				break
		var gpu: GPUParticles3D = ce["node"] as GPUParticles3D
		gpu.speed_scale = 1.65 if near else 0.75
	for se: Dictionary in _spark_emitters:
		var trig: Vector3 = se["trigger"] as Vector3
		var near: bool = false
		for kp: Vector3 in karts:
			if kp.distance_squared_to(trig) < 30.0 * 30.0:
				near = true
				break
		var gpu: GPUParticles3D = se["node"] as GPUParticles3D
		gpu.speed_scale = 1.75 if near else 0.72
