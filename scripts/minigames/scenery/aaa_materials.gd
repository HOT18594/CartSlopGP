extends RefCounted
## Shared AAA material, swaying multi-blade grass, realistic water, waterfall,
## volumetric sunbeam/spotlight, and startling bird-flock factory for
## Stadium Circuit and Redwood Valley.
##
## Every shader and procedural geometry mesh is cached so repeated builds and
## preview renders allocate once and run at high frame rates on Windows & Mac.

const WATER_SHADER := preload("res://assets/materials/realistic_water.gdshader")
const WATERFALL_SHADER := preload("res://assets/materials/waterfall_cascade.gdshader")
const GRASS_SHADER := preload("res://assets/materials/wind_grass_instanced.gdshader")
const STADIUM_ROAD_SHADER := preload("res://assets/materials/stadium_tarmac_led.gdshader")
const REDWOOD_ROAD_SHADER := preload("res://assets/materials/redwood_trail_blend.gdshader")
const SHIPYARD_ROAD_SHADER := preload("res://assets/materials/shipyard_deck_blend.gdshader")
const JUMBOTRON_SHADER := preload("res://assets/materials/jumbotron_scroll.gdshader")
const BEAM_SHADER := preload("res://assets/materials/volumetric_beam.gdshader")
const CANOPY_SHADER := preload("res://assets/materials/tree_canopy_sway.gdshader")
const FxQuality := preload("res://scripts/effects/fx_quality.gd")

const TEX_ROOT: String = "res://assets/textures/polyhaven/"
const FOLIAGE_ROOT: String = "res://assets/textures/foliage/"

static var _grass_tuft_mesh: ArrayMesh = null
static var _fern_tuft_mesh: ArrayMesh = null


## Stadium Circuit bespoke road material (indigo-slate coated tarmac + LED strips
## + terracotta clay rallycross + glowing cyan skywalk boost deck).
static func stadium_road_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = STADIUM_ROAD_SHADER
	mat.set_shader_parameter("tarmac_nor", load(TEX_ROOT + "asphalt_01_nor.jpg"))
	mat.set_shader_parameter("tarmac_rough", load(TEX_ROOT + "asphalt_01_rough.jpg"))
	mat.set_shader_parameter("clay_diff", load(TEX_ROOT + "dirt_diff.jpg"))
	mat.set_shader_parameter("clay_nor", load(TEX_ROOT + "dirt_nor.jpg"))
	return mat


## Redwood Valley bespoke road material (compacted autumn dirt + fallen leaves
## + weathered cedar timber bridges + glistening wet mossy waterfall stone).
static func redwood_road_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = REDWOOD_ROAD_SHADER
	mat.set_shader_parameter("dirt_diff", load(TEX_ROOT + "dirt_diff.jpg"))
	mat.set_shader_parameter("dirt_nor", load(TEX_ROOT + "dirt_nor.jpg"))
	mat.set_shader_parameter("dirt_rough", load(TEX_ROOT + "dirt_rough.jpg"))
	mat.set_shader_parameter("bark_diff", load(TEX_ROOT + "bark_diff.jpg"))
	mat.set_shader_parameter("bark_nor", load(TEX_ROOT + "bark_nor.jpg"))
	return mat


## Shipyard / Dockyard Quay bespoke road material (harbor pier concrete with
## yellow/black maritime hazard stripes + ribbed rust-red cargo ship steel deck
## with cyan chevrons + wet weathered timber wharf & drawbridge planks).
static func shipyard_road_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHIPYARD_ROAD_SHADER
	mat.set_shader_parameter("pier_diff", load(TEX_ROOT + "concrete_floor_worn_001_diff.jpg"))
	mat.set_shader_parameter("pier_nor", load(TEX_ROOT + "concrete_floor_worn_001_nor.jpg"))
	mat.set_shader_parameter("pier_rough", load(TEX_ROOT + "concrete_floor_worn_001_rough.jpg"))
	mat.set_shader_parameter("wood_diff", load(TEX_ROOT + "bark_diff.jpg"))
	mat.set_shader_parameter("wood_nor", load(TEX_ROOT + "bark_nor.jpg"))
	return mat


## Realistic stylized river & plunge-pool water material.
static func water_material(shallow: Color = Color("c28f3d"),
		mid: Color = Color("24a8a3"), deep: Color = Color("0d4057"),
		sky_ref: Color = Color("dce8f2")) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = WATER_SHADER
	mat.set_shader_parameter("shallow_color", Vector3(shallow.r, shallow.g, shallow.b))
	mat.set_shader_parameter("mid_color", Vector3(mid.r, mid.g, mid.b))
	mat.set_shader_parameter("deep_color", Vector3(deep.r, deep.g, deep.b))
	mat.set_shader_parameter("sky_reflect_color", Vector3(sky_ref.r, sky_ref.g, sky_ref.b))
	return mat


## Translucent cascading multi-layered waterfall material.
static func waterfall_material(speed: float = 1.65) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = WATERFALL_SHADER
	mat.set_shader_parameter("cascade_speed", speed)
	return mat


## Instanced wind-swaying grass material (registers with `race._bend_materials`
## automatically when `race` is supplied so blades bend away from the kart!).
static func grass_material(race: Node, root_col: Color, tip_col: Color,
		stripe_col: Color = Color("8fe03d"), stripe_strength: float = 0.0,
		blade_height: float = 0.65, wind_strength: float = 0.26) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = GRASS_SHADER
	mat.set_shader_parameter("root_color", Vector3(root_col.r, root_col.g, root_col.b))
	mat.set_shader_parameter("tip_color", Vector3(tip_col.r, tip_col.g, tip_col.b))
	mat.set_shader_parameter("stripe_tint", Vector3(stripe_col.r, stripe_col.g, stripe_col.b))
	mat.set_shader_parameter("stripe_strength", stripe_strength)
	mat.set_shader_parameter("blade_height", blade_height)
	mat.set_shader_parameter("wind_strength", wind_strength)
	if race != null:
		var bend_arr: Variant = race.get("_bend_materials")
		if bend_arr is Array:
			(bend_arr as Array).append(mat)
	return mat


## Live-scrolling Jumbotron or LED ribbon material.
static func jumbotron_material(is_ribbon: bool = false,
		primary: Color = Color("24dcff"), accent: Color = Color("ffc828")) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = JUMBOTRON_SHADER
	mat.set_shader_parameter("mode_ribbon", 1.0 if is_ribbon else 0.0)
	mat.set_shader_parameter("primary_color", Vector3(primary.r, primary.g, primary.b))
	mat.set_shader_parameter("accent_color", Vector3(accent.r, accent.g, accent.b))
	return mat


## Soft volumetric beam material for stadium spotlights & forest sunbeams.
static func beam_material(col: Color, intensity: float = 0.20) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = BEAM_SHADER
	mat.set_shader_parameter("beam_color", Vector3(col.r, col.g, col.b))
	mat.set_shader_parameter("intensity", intensity)
	return mat


## Textured bark, timber, stone, or cliff rock StandardMaterial3D using
## existing CC0 Poly Haven normal/albedo maps with world-space triplanar
## projection, double-sided rendering (so PropBatch meshes never cull front
## faces!), and vertex-colour albedo blending for rich architectural detail.
static func textured_material(diff_name: String, nor_name: String, tint: Color,
		uv_scale: Vector3 = Vector3(0.25, 0.25, 0.25), roughness: float = 0.84,
		metallic: float = 0.0, use_vertex_color: bool = true) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.vertex_color_use_as_albedo = use_vertex_color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if diff_name != "" and ResourceLoader.exists(TEX_ROOT + diff_name):
		mat.albedo_texture = load(TEX_ROOT + diff_name) as Texture2D
	if nor_name != "" and ResourceLoader.exists(TEX_ROOT + nor_name):
		mat.normal_enabled = true
		mat.normal_texture = load(TEX_ROOT + nor_name) as Texture2D
		mat.normal_scale = 0.85
	mat.uv1_scale = uv_scale
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_triplanar_sharpness = 2.0
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


## Stylized AAA alpha-scissored wind-swaying tree canopy material driven by
## real leaf / feathery conifer frond alpha textures and per-instance colors.
static func canopy_leaf_material(tex_name: String, wind_strength: float = 0.22,
		sun_tip_boost: float = 0.30, interior_ao: float = 0.56,
		backlight: float = 0.44) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = CANOPY_SHADER
	if ResourceLoader.exists(FOLIAGE_ROOT + tex_name):
		mat.set_shader_parameter("leaf_tex", load(FOLIAGE_ROOT + tex_name) as Texture2D)
	mat.set_shader_parameter("wind_strength", wind_strength)
	mat.set_shader_parameter("sun_tip_boost", sun_tip_boost)
	mat.set_shader_parameter("interior_ao", interior_ao)
	mat.set_shader_parameter("backlight_strength", backlight)
	return mat


## Dense multi-blade curved 3D grass clump mesh (14 tapered blades fanning out
## organically in 3D, 2 height segments per blade for smooth wind bending).
static func grass_tuft_mesh() -> ArrayMesh:
	if _grass_tuft_mesh != null:
		return _grass_tuft_mesh
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 40499
	var blade_count: int = 14
	for i in blade_count:
		var ang: float = TAU * float(i) / float(blade_count) + rng.randf_range(-0.22, 0.22)
		var rad: float = rng.randf_range(0.05, 0.42)
		var base := Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		var h: float = rng.randf_range(0.46, 0.78)
		var w: float = rng.randf_range(0.075, 0.125)
		var lean: float = rng.randf_range(0.14, 0.34)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var side := Vector3(-dir.z, 0.0, dir.x)
		var p0l: Vector3 = base - side * w
		var p0r: Vector3 = base + side * w
		var p1l: Vector3 = base + dir * (lean * 0.45) - side * (w * 0.62) + Vector3.UP * (h * 0.52)
		var p1r: Vector3 = base + dir * (lean * 0.45) + side * (w * 0.62) + Vector3.UP * (h * 0.52)
		var tip: Vector3 = base + dir * lean + Vector3.UP * h
		var n := Vector3(dir.x * 0.28, 0.96, dir.z * 0.28).normalized()
		for pt: Vector3 in [p0l, p0r, p1r, p0l, p1r, p1l, p1l, p1r, tip]:
			verts.append(pt)
			norms.append(n)
	var mesh := ArrayMesh.new()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_grass_tuft_mesh = mesh
	return mesh


## Lush arching woodland fern clump mesh (9 broad segmented fronds radiating
## outward for Redwood Valley's forest floor and rocky ledges).
static func fern_tuft_mesh() -> ArrayMesh:
	if _fern_tuft_mesh != null:
		return _fern_tuft_mesh
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 80877
	var fronds: int = 9
	for i in fronds:
		var ang: float = TAU * float(i) / float(fronds) + rng.randf_range(-0.18, 0.18)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var side := Vector3(-dir.z, 0.0, dir.x)
		var len_f: float = rng.randf_range(0.85, 1.35)
		var lift: float = rng.randf_range(0.45, 0.78)
		var w_mid: float = rng.randf_range(0.24, 0.36)
		var p0l: Vector3 = -side * 0.06
		var p0r: Vector3 = side * 0.06
		var p1l: Vector3 = dir * (len_f * 0.42) + Vector3.UP * (lift * 0.78) - side * w_mid
		var p1r: Vector3 = dir * (len_f * 0.42) + Vector3.UP * (lift * 0.78) + side * w_mid
		var p2l: Vector3 = dir * (len_f * 0.78) + Vector3.UP * (lift * 0.92) - side * (w_mid * 0.55)
		var p2r: Vector3 = dir * (len_f * 0.78) + Vector3.UP * (lift * 0.92) + side * (w_mid * 0.55)
		var tip: Vector3 = dir * len_f + Vector3.UP * (lift * 0.52)
		var n := Vector3(dir.x * 0.2, 0.98, dir.z * 0.2).normalized()
		for pt: Vector3 in [
			p0l, p0r, p1r, p0l, p1r, p1l,
			p1l, p1r, p2r, p1l, p2r, p2l,
			p2l, p2r, tip,
		]:
			verts.append(pt)
			norms.append(n)
	var mesh := ArrayMesh.new()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_fern_tuft_mesh = mesh
	return mesh


## Builds a MultiMeshInstance3D of swaying 3D grass tufts or ferns.
static func spawn_foliage_field(parent: Node3D, node_name: String,
		transforms: Array, mat: Material, is_fern: bool = false) -> MultiMeshInstance3D:
	if parent == null or transforms.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = fern_tuft_mesh() if is_fern else grass_tuft_mesh()
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i] as Transform3D)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi


# --------------------------------------------------------------------------
# Interactive Startling Bird Flocks (perched on/near road -> scatter & fly!)
# --------------------------------------------------------------------------


## Reusable live controller for interactive bird flocks. Birds perch on the
## sunlit road or canyon ledges, hop/peck gently, and dramatically flap and
## scatter upward into the sky whenever a kart approaches within trigger radius,
## then gracefully circle back to perch once the karts pass!
##
## Drawing model: one flock is three MultiMeshes (bodies, left wings, right
## wings), so a six-bird flock costs 3 draw nodes instead of the 24 a
## MeshInstance3D-per-body-part tree cost. The merged body+beak mesh, the wing
## mesh and the vertex-coloured material are statically cached and shared by
## every flock in the run; the plumage palette lives in the vertex colours.
class StartlingBirdFlock:
	extends Node3D

	## Seconds between updates while every bird is perched. Nothing moves then
	## except the gentle idle hop, so 10 Hz is indistinguishable and skips ~5 of
	## every 6 proximity checks and MultiMesh writes.
	const IDLE_TICK: float = 0.10
	## Wing pivot offsets, copied from the per-bird node tree this replaces.
	const WING_PIVOT_X: float = 0.14
	const WING_PIVOT_Y: float = 0.06
	const WING_OFFSET: float = 0.32

	static var _body_variants: Dictionary = {}
	static var _wing_variants: Dictionary = {}
	static var _bird_material: StandardMaterial3D = null

	var _birds: Array[Dictionary] = []
	var _trigger_radius: float = 24.0
	var _time: float = 0.0
	var _idle_accum: float = 0.0
	var _reduce_motion: bool = false
	var _bodies: MultiMesh = null
	var _left_wings: MultiMesh = null
	var _right_wings: MultiMesh = null

	func setup(sites: Array[Dictionary], body_col: Color, wing_col: Color,
			accent_col: Color, trigger_radius: float = 24.0) -> void:
		_trigger_radius = trigger_radius
		_reduce_motion = FxQuality.reduce_motion()
		var rng := RandomNumberGenerator.new()
		rng.seed = 61709 + sites.size()

		for s_idx in sites.size():
			var site: Dictionary = sites[s_idx]
			var origin: Vector3 = site["pos"] as Vector3
			var count: int = int(site.get("count", 5))
			var spread: float = float(site.get("spread", 3.6))
			var fly_dir: Vector3 = (site.get("fly_dir", Vector3(0.0, 0.6, 1.0)) as Vector3).normalized()
			for b_i in count:
				var offset := Vector3(rng.randf_range(-spread, spread), 0.0, rng.randf_range(-spread, spread))
				var perch: Vector3 = origin + offset + Vector3.UP * 0.22
				var start_yaw: float = rng.randf() * TAU
				var scatter_dir: Vector3 = (fly_dir + Vector3(
					rng.randf_range(-0.65, 0.65),
					rng.randf_range(0.35, 0.85),
					rng.randf_range(-0.65, 0.65)
				)).normalized()
				_birds.append({
					"perch": perch,
					"pos": perch,
					"yaw": start_yaw,
					"home_yaw": start_yaw,
					"pitch": 0.0,
					"scale": rng.randf_range(0.88, 1.22),
					"phase": rng.randf() * TAU,
					"state": 0, # 0=perched, 1=fleeing, 2=returning
					"timer": 0.0,
					"vel": Vector3.ZERO,
					"scatter": scatter_dir,
					"speed": rng.randf_range(13.5, 19.0),
					"wing": 0.25,
					# Last transforms written, in order: body, left wing, right wing.
					"xforms": [Transform3D(), Transform3D(), Transform3D()],
				})
		if _birds.is_empty():
			return

		var material: StandardMaterial3D = _shared_material()
		var wing_mesh: ArrayMesh = _wing_mesh(wing_col)
		_bodies = _add_multimesh(_body_mesh(body_col, accent_col), material, "Bodies")
		_left_wings = _add_multimesh(wing_mesh, material, "LeftWings")
		_right_wings = _add_multimesh(wing_mesh, material, "RightWings")
		for index in _birds.size():
			_write_bird(index, _birds[index], true)
		set_process(DisplayServer.get_name() != "headless")

	## One MultiMeshInstance3D over every bird in the flock.
	func _add_multimesh(mesh: Mesh, material: Material,
			node_name: String) -> MultiMesh:
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = _birds.size()
		var instance := MultiMeshInstance3D.new()
		instance.name = node_name
		instance.multimesh = multi
		instance.material_override = material
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)
		return multi

	## True while every bird sits on its perch (state 0), which is when the whole
	## flock may drop to the 10 Hz idle tick.
	func _all_perched() -> bool:
		for bird: Dictionary in _birds:
			if int(bird["state"]) != 0:
				return false
		return true

	## Writes this bird's three instance transforms, skipping any that did not
	## move since the last write (so an idle flock costs no MultiMesh traffic).
	func _write_bird(index: int, bird: Dictionary, force: bool = false) -> void:
		if _bodies == null or index < 0 or index >= _bodies.instance_count:
			return
		var basis := Basis.from_euler(Vector3(float(bird["pitch"]),
			float(bird["yaw"]), 0.0)).scaled(Vector3.ONE * float(bird["scale"]))
		var root := Transform3D(basis, bird["pos"] as Vector3)
		var wing: float = float(bird["wing"])
		var left: Transform3D = root \
			* Transform3D(Basis(Vector3.BACK, wing),
				Vector3(-WING_PIVOT_X, WING_PIVOT_Y, 0.0)) \
			* Transform3D(Basis.IDENTITY, Vector3(-WING_OFFSET, 0.0, 0.0))
		var right: Transform3D = root \
			* Transform3D(Basis(Vector3.BACK, -wing),
				Vector3(WING_PIVOT_X, WING_PIVOT_Y, 0.0)) \
			* Transform3D(Basis.IDENTITY.scaled(Vector3(-1.0, 1.0, 1.0)),
				Vector3(WING_OFFSET, 0.0, 0.0))
		var cache: Array = bird["xforms"] as Array
		if force or (cache[0] as Transform3D) != root:
			_bodies.set_instance_transform(index, root)
			cache[0] = root
		if force or (cache[1] as Transform3D) != left:
			_left_wings.set_instance_transform(index, left)
			cache[1] = left
		if force or (cache[2] as Transform3D) != right:
			_right_wings.set_instance_transform(index, right)
			cache[2] = right

	func _process(delta: float) -> void:
		if _birds.is_empty() or _bodies == null:
			return
		var step: float = delta
		if _all_perched():
			# Every bird is on its perch, so only the idle hop changes: tick the
			# flock at 10 Hz and let _write_bird() skip unchanged instances.
			_idle_accum += delta
			if _idle_accum < IDLE_TICK:
				return
			step = _idle_accum
			_idle_accum = 0.0
		else:
			_idle_accum = 0.0
		_time += step
		var carts: Array[Vector3] = []
		var tree: SceneTree = get_tree()
		if tree != null:
			for n: Node in tree.get_nodes_in_group("player"):
				if n is Node3D:
					carts.append((n as Node3D).global_position)
			for n: Node in tree.get_nodes_in_group("ai_player"):
				if n is Node3D:
					carts.append((n as Node3D).global_position)

		var trig_sq: float = _trigger_radius * _trigger_radius
		for index in _birds.size():
			var bird: Dictionary = _birds[index]
			var perch: Vector3 = bird["perch"] as Vector3
			var phase: float = float(bird["phase"])
			var st: int = int(bird["state"])

			if st == 0:
				# Gentle idle hop & peck on the sunlit road / ledge
				var hop: float = maxf(sin(_time * 4.2 + phase), 0.0)
				bird["pos"] = perch + Vector3.UP * (hop * hop * 0.14)
				bird["pitch"] = sin(_time * 2.5 + phase) * 0.18
				bird["wing"] = 0.25
				# Check if any kart approaches -> STARTLE!
				for cp: Vector3 in carts:
					if cp.distance_squared_to(perch) < trig_sq:
						bird["state"] = 1
						bird["timer"] = 0.0
						var away: Vector3 = perch - cp
						away.y = 0.0
						away = away.normalized() if away.length_squared() > 0.01 else Vector3.RIGHT
						var v_dir: Vector3 = (away * 0.55 + (bird["scatter"] as Vector3) * 0.85 + Vector3.UP * 0.95).normalized()
						bird["vel"] = v_dir * float(bird["speed"])
						break
			elif st == 1:
				var timer: float = float(bird["timer"]) + step
				bird["timer"] = timer
				var vel: Vector3 = bird["vel"] as Vector3
				# Graceful banking climb into the sky
				vel = vel.rotated(Vector3.UP, step * 0.55)
				vel.y = lerpf(vel.y, 4.2, step * 0.8)
				bird["vel"] = vel
				bird["pos"] = (bird["pos"] as Vector3) + vel * step
				bird["yaw"] = atan2(-vel.x, -vel.z)
				bird["pitch"] = clampf(vel.y * 0.05, -0.35, 0.45)
				# Reduced-motion players keep the flight but lose the fast flap.
				bird["wing"] = 0.0 if _reduce_motion \
					else sin(_time * 22.0 + phase) * 0.92
				if timer > 4.2:
					bird["state"] = 2
					bird["timer"] = 0.0
			else:
				# Glide back down to perch once road is clear
				var blocked: bool = false
				for cp: Vector3 in carts:
					if cp.distance_squared_to(perch) < trig_sq * 1.4:
						blocked = true
						break
				var pos: Vector3 = bird["pos"] as Vector3
				if blocked:
					# Circle overhead waiting for karts to pass
					var vel: Vector3 = (bird["vel"] as Vector3).rotated(Vector3.UP, step * 0.85)
					vel.y = sin(_time * 1.5 + phase) * 1.2
					bird["vel"] = vel
					pos += vel * step
					bird["pos"] = pos
					bird["yaw"] = atan2(-vel.x, -vel.z)
				else:
					var to_p: Vector3 = perch - pos
					var dist: float = to_p.length()
					if dist < 0.65:
						bird["pos"] = perch
						bird["pitch"] = 0.0
						bird["yaw"] = float(bird["home_yaw"])
						bird["state"] = 0
					else:
						var step_v: Vector3 = to_p.normalized() * minf(dist * 3.5, 14.0)
						pos += step_v * step
						bird["pos"] = pos
						bird["yaw"] = atan2(-step_v.x, -step_v.z)
						bird["pitch"] = clampf(step_v.y * 0.04, -0.35, 0.25)
				bird["wing"] = 0.0 if _reduce_motion \
					else sin(_time * 14.0 + phase) * 0.65
			_write_bird(index, bird)


	# ----------------------------------------------------------------------
	# statically cached bird meshes
	# ----------------------------------------------------------------------


	## One vertex-coloured material shared by every flock in the run: the plumage
	## palette is baked into the meshes' vertex colours, so nothing has to be
	## allocated per bird or per flock.
	static func _shared_material() -> StandardMaterial3D:
		if _bird_material == null:
			var mat := StandardMaterial3D.new()
			mat.vertex_color_use_as_albedo = true
			mat.roughness = 0.62
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			_bird_material = mat
		return _bird_material


	## Merged body + tail + beak mesh, cached per plumage palette. The beak keeps
	## its own vertex colour because the beak is a facet of the same surface.
	static func _body_mesh(body_col: Color, accent_col: Color) -> ArrayMesh:
		var key: String = "%s|%s" % [body_col.to_html(), accent_col.to_html()]
		var cached: Variant = _body_variants.get(key, null)
		if cached is ArrayMesh:
			return cached as ArrayMesh
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var cols := PackedColorArray()
		var sphere := SphereMesh.new()
		sphere.radius = 0.22
		sphere.height = 0.34
		sphere.radial_segments = 8
		sphere.rings = 5
		_merge_primitive(sphere, Transform3D(
			Basis.IDENTITY.scaled(Vector3(0.85, 0.85, 1.45)), Vector3.ZERO),
			body_col, verts, norms, cols)
		var tail := BoxMesh.new()
		tail.size = Vector3(0.24, 0.04, 0.32)
		_merge_primitive(tail, Transform3D(Basis(Vector3.RIGHT, 0.22),
			Vector3(0.0, 0.04, 0.36)), body_col.darkened(0.14), verts, norms, cols)
		var beak := PrismMesh.new()
		beak.size = Vector3(0.10, 0.18, 0.10)
		_merge_primitive(beak, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5),
			Vector3(0.0, 0.05, -0.34)), accent_col, verts, norms, cols)
		var mesh: ArrayMesh = _mesh_from(verts, norms, cols)
		_body_variants[key] = mesh
		return mesh


	## Wing plane, cached per wing colour. The right wing is the same mesh drawn
	## with a mirrored transform, exactly as the old node tree did.
	static func _wing_mesh(wing_col: Color) -> ArrayMesh:
		var key: String = wing_col.to_html()
		var cached: Variant = _wing_variants.get(key, null)
		if cached is ArrayMesh:
			return cached as ArrayMesh
		var verts := PackedVector3Array([
			Vector3(0.28, 0.0, -0.14), Vector3(-0.34, 0.04, -0.04), Vector3(0.28, 0.0, 0.18),
			Vector3(-0.34, 0.04, -0.04), Vector3(-0.24, 0.02, 0.16), Vector3(0.28, 0.0, 0.18),
		])
		var norms := PackedVector3Array()
		var cols := PackedColorArray()
		for _i in verts.size():
			norms.append(Vector3.UP)
			cols.append(wing_col)
		var mesh: ArrayMesh = _mesh_from(verts, norms, cols)
		_wing_variants[key] = mesh
		return mesh


	## Appends one primitive mesh's triangles, transformed and tinted, to the
	## non-indexed vertex/normal/colour arrays a MultiMesh surface is built from.
	static func _merge_primitive(mesh: Mesh, xform: Transform3D, col: Color,
			verts: PackedVector3Array, norms: PackedVector3Array,
			cols: PackedColorArray) -> void:
		var arrays: Array = mesh.surface_get_arrays(0)
		if arrays.is_empty():
			return
		var src_verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var src_norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
		var indices := PackedInt32Array()
		var raw_index: Variant = arrays[Mesh.ARRAY_INDEX]
		if raw_index is PackedInt32Array:
			indices = raw_index as PackedInt32Array
		var indexed: bool = not indices.is_empty()
		var count: int = indices.size() if indexed else src_verts.size()
		var normal_basis: Basis = xform.basis.inverse().transposed()
		for k in count:
			var src: int = indices[k] if indexed else k
			verts.append(xform * src_verts[src])
			var normal: Vector3 = src_norms[src] if src < src_norms.size() \
				else Vector3.UP
			normal = normal_basis * normal
			norms.append(normal.normalized() \
				if normal.length_squared() > 0.000001 else Vector3.UP)
			cols.append(col)


	static func _mesh_from(verts: PackedVector3Array, norms: PackedVector3Array,
			cols: PackedColorArray) -> ArrayMesh:
		var mesh := ArrayMesh.new()
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_COLOR] = cols
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh

