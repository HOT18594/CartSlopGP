extends Node3D
## Custom 3D Mystery Box pickup node for Cart Slop GP.
##
## Features a glowing road-level hover pedestal ring, a floating tilted
## holographic crystal cube wrapped in a chamfered championship-gold corner
## cage, 4 crisp floating `?` emblems readable from 80 m away, 3 orbiting
## energy starlets, elastic pop-in respawn animation, and a crystal shatter
## particle burst on pickup. All heavy meshes/materials are cached statically
## so 20+ boxes render effortlessly at 120+ FPS.

const PropBatch := preload("res://scripts/minigames/scenery/prop_batch.gd")
const HOLO_SHADER := preload("res://assets/materials/mystery_box_holo.gdshader")
const DISPLAY_FONT := preload("res://assets/ui/fonts/LuckiestGuy-Regular.ttf")

const RESPAWN_TIME: float = 4.5
const PICKUP_RADIUS: float = 2.6
## Beyond this distance a box is a few pixels wide: its per-frame bob, spin and
## material writes are not worth the 60 Hz cost, so they are skipped.
const ANIM_RANGE: float = 135.0

const _CUBE_BASE_Y: float = 1.38
const _BOB_AMPLITUDE: float = 0.22
const _POP_DURATION: float = 0.42

static var _cache: Dictionary = {}

var box_id: int = 0
var available: bool = true
var _respawn_timer: float = 0.0

var _phase: float = 0.0
var _time: float = 0.0
var _pop_timer: float = -1.0
var _built: bool = false

var _pedestal_pivot: Node3D
var _pedestal_mat: StandardMaterial3D
var _cube_pivot: Node3D
var _orbit_pivot: Node3D
var _holo_mat: ShaderMaterial
var _shatter_particles: GPUParticles3D


func _ready() -> void:
	if not _built:
		_build_visuals()


func setup(id: int, phase: float) -> void:
	box_id = id
	_phase = phase
	if not _built:
		_build_visuals()
	reset_box()


func trigger_pickup() -> void:
	if not available:
		return
	available = false
	_respawn_timer = RESPAWN_TIME
	_pop_timer = -1.0
	if _cube_pivot != null:
		_cube_pivot.visible = false
	if _orbit_pivot != null:
		_orbit_pivot.visible = false
	if _pedestal_pivot != null:
		_pedestal_pivot.scale = Vector3(0.72, 1.0, 0.72)
	if _pedestal_mat != null:
		_pedestal_mat.emission_energy_multiplier = 0.45
	if _shatter_particles != null and DisplayServer.get_name() != "headless":
		_shatter_particles.restart()
		_shatter_particles.emitting = true


func reset_box() -> void:
	available = true
	_respawn_timer = 0.0
	_pop_timer = -1.0
	if _cube_pivot != null:
		_cube_pivot.visible = true
		_cube_pivot.scale = Vector3.ONE
		_cube_pivot.position.y = _CUBE_BASE_Y
	if _orbit_pivot != null:
		_orbit_pivot.visible = true
		_orbit_pivot.scale = Vector3.ONE
		_orbit_pivot.position.y = _CUBE_BASE_Y
	if _pedestal_pivot != null:
		_pedestal_pivot.scale = Vector3.ONE
	if _pedestal_mat != null:
		_pedestal_mat.emission_energy_multiplier = 2.1
	if _holo_mat != null:
		_holo_mat.set_shader_parameter("flash_amount", 0.0)


func _process(delta: float) -> void:
	_time += delta
	if not available:
		_respawn_timer -= delta
		# The respawn clock always runs; only its charge-up visuals are
		# skipped while the box is off screen or far away.
		if _animate_now() and _pedestal_mat != null:
			var charge_t: float = 1.0 - clampf(_respawn_timer / RESPAWN_TIME, 0.0, 1.0)
			_pedestal_mat.emission_energy_multiplier = lerpf(0.35, 1.85, charge_t)
			if _pedestal_pivot != null:
				var ring_s: float = lerpf(0.72, 0.98, charge_t)
				_pedestal_pivot.scale = Vector3(ring_s, 1.0, ring_s)
		if _respawn_timer <= 0.0:
			available = true
			_respawn_timer = 0.0
			_pop_timer = 0.0
			if _cube_pivot != null:
				_cube_pivot.visible = true
				_cube_pivot.scale = Vector3.ONE * 0.01
			if _orbit_pivot != null:
				_orbit_pivot.visible = true
				_orbit_pivot.scale = Vector3.ONE * 0.01
			if _pedestal_pivot != null:
				_pedestal_pivot.scale = Vector3.ONE
		return

	if not _animate_now():
		return

	var bob_y: float = _CUBE_BASE_Y + sin(_time * 2.65 + _phase) * _BOB_AMPLITUDE
	if _cube_pivot != null:
		_cube_pivot.position.y = bob_y
		_cube_pivot.rotation.y = _time * 1.48 + _phase
		_cube_pivot.rotation.x = 0.24 + sin(_time * 1.75 + _phase) * 0.14
		_cube_pivot.rotation.z = cos(_time * 1.32 + _phase) * 0.14

	if _orbit_pivot != null:
		_orbit_pivot.position.y = bob_y
		_orbit_pivot.rotation.y = -_time * 2.45 + _phase
		_orbit_pivot.rotation.z = 0.34 + sin(_time * 1.4 + _phase) * 0.10

	if _pedestal_mat != null:
		var pulse: float = 1.85 + 0.55 * sin(_time * 3.8 + _phase)
		_pedestal_mat.emission_energy_multiplier = pulse

	if _pop_timer >= 0.0:
		_pop_timer += delta
		var u: float = clampf(_pop_timer / _POP_DURATION, 0.0, 1.0)
		var s: float
		if u < 0.58:
			var t_up: float = u / 0.58
			s = 1.18 * (1.0 - pow(1.0 - t_up, 3.0))
		else:
			var t_settle: float = (u - 0.58) / 0.42
			s = lerpf(1.18, 1.0, t_settle * t_settle * (3.0 - 2.0 * t_settle))
		var scale_vec := Vector3.ONE * maxf(s, 0.01)
		if _cube_pivot != null:
			_cube_pivot.scale = scale_vec
		if _orbit_pivot != null:
			_orbit_pivot.scale = scale_vec
		if _holo_mat != null:
			_holo_mat.set_shader_parameter("flash_amount", pow(1.0 - u, 2.2) * 0.85)
		if u >= 1.0:
			_pop_timer = -1.0
			if _cube_pivot != null:
				_cube_pivot.scale = Vector3.ONE
			if _orbit_pivot != null:
				_orbit_pivot.scale = Vector3.ONE
			if _holo_mat != null:
				_holo_mat.set_shader_parameter("flash_amount", 0.0)


func _animate_now() -> bool:
	## Cheap culling gate for the per-box animation: hidden boxes and boxes well
	## outside the camera's useful range skip their transform/material writes.
	if not is_visible_in_tree():
		return false
	var vp: Viewport = get_viewport()
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	if cam == null:
		return true
	var range_sq: float = ANIM_RANGE * ANIM_RANGE
	return cam.global_position.distance_squared_to(global_position) <= range_sq


func _build_visuals() -> void:
	_built = true
	_ensure_shared_assets()

	# 1. Hover Pedestal Ring sitting cleanly on the road surface (y = 0.05).
	_pedestal_pivot = Node3D.new()
	_pedestal_pivot.name = "Pedestal"
	_pedestal_pivot.position = Vector3(0.0, 0.05, 0.0)
	add_child(_pedestal_pivot)

	# The base definition is shared; each box duplicates it because the pedestal
	# emission is animated per box (respawn charge-up + independent bob phase).
	var pedestal_base: StandardMaterial3D = _cache["pedestal_base_mat"] as StandardMaterial3D
	_pedestal_mat = pedestal_base.duplicate() as StandardMaterial3D
	var ring_mi := MeshInstance3D.new()
	ring_mi.name = "PedestalRing"
	ring_mi.mesh = _cache["pedestal_ring"] as Mesh
	ring_mi.material_override = _pedestal_mat
	ring_mi.scale = Vector3(1.0, 0.20, 1.0)
	ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pedestal_pivot.add_child(ring_mi)

	var disc_mi := MeshInstance3D.new()
	disc_mi.name = "PedestalCore"
	disc_mi.mesh = _cache["pedestal_disc"] as Mesh
	disc_mi.material_override = _cache["pedestal_disc_mat"] as Material
	disc_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pedestal_pivot.add_child(disc_mi)

	# 2. Floating Tilted Faceted Crystal Cube + Gold Corner Cage + 4 `?` Emblems.
	_cube_pivot = Node3D.new()
	_cube_pivot.name = "CubePivot"
	_cube_pivot.position = Vector3(0.0, _CUBE_BASE_Y, 0.0)
	add_child(_cube_pivot)

	_holo_mat = ShaderMaterial.new()
	_holo_mat.shader = HOLO_SHADER
	_holo_mat.set_shader_parameter("flash_amount", 0.0)

	var holo_cube := MeshInstance3D.new()
	holo_cube.name = "HoloCrystalCube"
	holo_cube.mesh = _cache["holo_cube"] as Mesh
	holo_cube.material_override = _holo_mat
	holo_cube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cube_pivot.add_child(holo_cube)

	var gold_cage := MeshInstance3D.new()
	gold_cage.name = "GoldCornerCage"
	gold_cage.mesh = _cache["cage_mesh"] as Mesh
	gold_cage.material_override = _cache["gold_cage_mat"] as Material
	gold_cage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cube_pivot.add_child(gold_cage)

	# 4 bold floating 3D `?` emblems on all four horizontal faces (+Z, -Z, +X, -X).
	var face_offsets: Array = [
		[Vector3(0.0, 0.0, 0.77), 0.0],
		[Vector3(0.0, 0.0, -0.77), PI],
		[Vector3(0.77, 0.0, 0.0), PI * 0.5],
		[Vector3(-0.77, 0.0, 0.0), -PI * 0.5],
	]
	for idx in face_offsets.size():
		var spec: Array = face_offsets[idx] as Array
		var lbl := Label3D.new()
		lbl.name = "QuestionMark_%d" % idx
		lbl.text = "?"
		lbl.font = DISPLAY_FONT
		lbl.font_size = 196
		lbl.pixel_size = 0.0054
		lbl.modulate = Color("fff7cc")
		lbl.outline_modulate = Color("0c1330")
		lbl.outline_size = 36
		lbl.shaded = false
		lbl.double_sided = false
		lbl.position = spec[0] as Vector3
		lbl.rotation.y = float(spec[1])
		_cube_pivot.add_child(lbl)

	# 3. Three orbiting mini energy starlets circling the cube.
	_orbit_pivot = Node3D.new()
	_orbit_pivot.name = "OrbitStarlets"
	_orbit_pivot.position = Vector3(0.0, _CUBE_BASE_Y, 0.0)
	add_child(_orbit_pivot)

	var star_mesh: Mesh = _cache["starlet_mesh"] as Mesh
	var star_mats: Array = _cache["starlet_mats"] as Array
	for i in 3:
		var ang: float = TAU * float(i) / 3.0
		var star := MeshInstance3D.new()
		star.name = "Starlet_%d" % i
		star.mesh = star_mesh
		star.material_override = star_mats[i % star_mats.size()] as Material
		star.position = Vector3(cos(ang) * 1.28, sin(ang * 2.0) * 0.24, sin(ang) * 1.28)
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_orbit_pivot.add_child(star)

	# 4. One-shot crystal shatter burst particles (skipped cleanly when headless).
	if DisplayServer.get_name() != "headless":
		_shatter_particles = GPUParticles3D.new()
		_shatter_particles.name = "ShatterBurst"
		_shatter_particles.position = Vector3(0.0, _CUBE_BASE_Y, 0.0)
		_shatter_particles.one_shot = true
		_shatter_particles.explosiveness = 0.94
		_shatter_particles.amount = 28
		_shatter_particles.lifetime = 0.65
		_shatter_particles.emitting = false
		_shatter_particles.process_material = _cache["shatter_proc_mat"] as ParticleProcessMaterial
		_shatter_particles.draw_pass_1 = _cache["shatter_shard_mesh"] as Mesh
		_shatter_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_shatter_particles)


static func _ensure_shared_assets() -> void:
	if not _cache.is_empty():
		return

	# Inner holographic crystal cube mesh.
	var cube := BoxMesh.new()
	cube.size = Vector3(1.42, 1.42, 1.42)
	_cache["holo_cube"] = cube

	# Pedestal ring + subtle center hover disc.
	var ring := TorusMesh.new()
	ring.inner_radius = 0.84
	ring.outer_radius = 1.12
	ring.rings = 24
	ring.ring_segments = 8
	_cache["pedestal_ring"] = ring

	var disc := CylinderMesh.new()
	disc.top_radius = 0.86
	disc.bottom_radius = 0.86
	disc.height = 0.024
	disc.radial_segments = 20
	_cache["pedestal_disc"] = disc

	var disc_mat := StandardMaterial3D.new()
	disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	disc_mat.albedo_color = Color(0.06, 0.88, 1.0, 0.34)
	disc_mat.emission_enabled = true
	disc_mat.emission = Color("00e5ff")
	disc_mat.emission_energy_multiplier = 1.25
	disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache["pedestal_disc_mat"] = disc_mat

	# Shared base for the animated pedestal ring; each box duplicates it so its
	# own respawn charge-up pulse stays independent.
	var pedestal_base := StandardMaterial3D.new()
	pedestal_base.albedo_color = Color("4ceeff")
	pedestal_base.emission_enabled = true
	pedestal_base.emission = Color("ffd426").lerp(Color("00e5ff"), 0.45)
	pedestal_base.emission_energy_multiplier = 2.1
	pedestal_base.roughness = 0.25
	pedestal_base.metallic = 0.35
	pedestal_base.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache["pedestal_base_mat"] = pedestal_base

	# Outer chamfered championship-gold corner cage (12 struts + 8 bold corner caps).
	_cache["cage_mesh"] = _build_gold_cage_mesh()

	var gold_mat := StandardMaterial3D.new()
	gold_mat.vertex_color_use_as_albedo = true
	gold_mat.albedo_color = Color.WHITE
	gold_mat.metallic = 0.86
	gold_mat.roughness = 0.22
	gold_mat.emission_enabled = true
	gold_mat.emission = Color("ffb81c")
	gold_mat.emission_energy_multiplier = 0.42
	gold_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache["gold_cage_mat"] = gold_mat

	# Orbiting energy starlets (octahedron crystal built via PropBatch).
	_cache["starlet_mesh"] = _build_octahedron_mesh(0.14, 0.22, Color.WHITE)
	var s_colors: Array[Color] = [Color("ffd426"), Color("00e5ff"), Color("ff38b8")]
	var s_mats: Array = []
	for col: Color in s_colors:
		var sm := StandardMaterial3D.new()
		sm.vertex_color_use_as_albedo = true
		sm.albedo_color = col
		sm.emission_enabled = true
		sm.emission = col
		sm.emission_energy_multiplier = 2.6
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.cull_mode = BaseMaterial3D.CULL_DISABLED
		s_mats.append(sm)
	_cache["starlet_mats"] = s_mats

	# Pickup crystal shatter particle resources.
	var proc := ParticleProcessMaterial.new()
	proc.direction = Vector3(0.0, 1.0, 0.0)
	proc.spread = 180.0
	proc.initial_velocity_min = 4.2
	proc.initial_velocity_max = 9.4
	proc.gravity = Vector3(0.0, -14.0, 0.0)
	proc.angular_velocity_min = -420.0
	proc.angular_velocity_max = 420.0
	proc.scale_min = 0.65
	proc.scale_max = 1.45

	var grad := Gradient.new()
	grad.set_color(0, Color("ffd426"))
	grad.set_color(1, Color(1.0, 0.24, 0.78, 0.0))
	grad.add_point(0.45, Color("00e5ff"))
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	proc.color_ramp = grad_tex
	_cache["shatter_proc_mat"] = proc

	var shard_mat := StandardMaterial3D.new()
	shard_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shard_mat.vertex_color_use_as_albedo = true
	shard_mat.albedo_color = Color.WHITE
	shard_mat.emission_enabled = true
	shard_mat.emission = Color("ffe680")
	shard_mat.emission_energy_multiplier = 2.2
	shard_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shard_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var shard_mesh: ArrayMesh = _build_octahedron_mesh(0.11, 0.20, Color.WHITE)
	shard_mesh.surface_set_material(0, shard_mat)
	_cache["shatter_shard_mesh"] = shard_mesh


static func _build_gold_cage_mesh() -> ArrayMesh:
	var batch := PropBatch.new()
	var half: float = 0.74
	var strut_thick: float = 0.105
	var strut_len: float = half * 2.0 + 0.04
	var gold_main := Color("ffcf33")
	var gold_cap := Color("ffe566")
	var gold_trim := Color("d48d0e")

	# 4 struts along X, 4 along Y, 4 along Z.
	for sy: float in [-half, half]:
		for sz: float in [-half, half]:
			batch.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, sy, sz)),
				Vector3(strut_len, strut_thick, strut_thick), gold_main)
	for sx: float in [-half, half]:
		for sz: float in [-half, half]:
			batch.add_box(Transform3D(Basis.IDENTITY, Vector3(sx, 0.0, sz)),
				Vector3(strut_thick, strut_len, strut_thick), gold_main)
	for sx: float in [-half, half]:
		for sy: float in [-half, half]:
			batch.add_box(Transform3D(Basis.IDENTITY, Vector3(sx, sy, 0.0)),
				Vector3(strut_thick, strut_thick, strut_len), gold_main)

	# 8 bold chamfered corner caps (main cube + rotated diamond accent).
	var diag_basis := Basis.from_euler(Vector3(PI * 0.25, PI * 0.25, 0.0))
	for sx: float in [-half, half]:
		for sy: float in [-half, half]:
			for sz: float in [-half, half]:
				var pos := Vector3(sx, sy, sz)
				batch.add_box(Transform3D(Basis.IDENTITY, pos),
					Vector3(0.24, 0.24, 0.24), gold_cap)
				batch.add_box(Transform3D(diag_basis, pos),
					Vector3(0.22, 0.22, 0.22), gold_trim)

	return batch.build()


static func _build_octahedron_mesh(radius: float, half_h: float, color: Color) -> ArrayMesh:
	var batch := PropBatch.new()
	var top := Vector3(0.0, half_h, 0.0)
	var bot := Vector3(0.0, -half_h, 0.0)
	var ring: Array[Vector3] = [
		Vector3(radius, 0.0, 0.0),
		Vector3(0.0, 0.0, radius),
		Vector3(-radius, 0.0, 0.0),
		Vector3(0.0, 0.0, -radius),
	]
	for i in 4:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 4]
		batch.add_triangle(a, top, b, color)
		batch.add_triangle(b, bot, a, color)
	return batch.build()
