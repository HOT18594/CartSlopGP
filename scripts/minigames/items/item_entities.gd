extends RefCounted
## Factory building all 3D combat/ability visual entities for Cart Slop GP:
## - Slop Trap hazard puddles
## - Slop Seeker homing rockets
## - Mega Shockwave expanding plasma blast VFX
## - Ultra Boost 12-second hyper overdrive kart aura
## - Spinout cartoon orbiting stars
## - Punchy hit explosion impact VFX
##
## All meshes are cached statically and every particle emitter is headless-safe.

const PropBatch := preload("res://scripts/minigames/scenery/prop_batch.gd")
const SHOCKWAVE_SHADER := preload("res://assets/materials/shockwave_ring.gdshader")

## The trap ring mesh has a 1.46 m outer radius; the real trigger radius in
## item_manager.gd is 2.35 m. Scaling the mesh to the true radius lets players
## judge the hitbox visually instead of being caught outside the ring.
const TRAP_RING_RADIUS: float = 1.46
const TRAP_TRIGGER_RADIUS: float = 2.35
const TRAP_RING_SCALE: float = TRAP_TRIGGER_RADIUS / TRAP_RING_RADIUS

static var _cache: Dictionary = {}
## Shared base materials keyed by albedo colour hex. Traps and rockets used to
## allocate a fresh StandardMaterial3D (with its own shader uniforms) on every
## spawn; these are immutable once built, so one per colour is enough.
static var _mat_cache: Dictionary = {}


class _SlopTrapRig extends Node3D:
	var bubbles: Array[Node3D] = []
	var bubble_phases: PackedFloat32Array = PackedFloat32Array()
	var warning_pivot: Node3D
	var ring_mat: StandardMaterial3D
	var _t: float = 0.0

	func _ready() -> void:
		if DisplayServer.get_name() == "headless":
			set_process(false)

	func _process(delta: float) -> void:
		_t += delta
		if warning_pivot != null:
			warning_pivot.rotation.y = _t * 2.8
			warning_pivot.position.y = 0.86 + sin(_t * 4.2) * 0.14
		if ring_mat != null:
			ring_mat.emission_energy_multiplier = 1.65 + 0.75 * sin(_t * 6.4)
		for i in bubbles.size():
			var b: Node3D = bubbles[i]
			if b == null:
				continue
			var phase: float = bubble_phases[i]
			var cyc: float = fmod(_t * 1.15 + phase, 1.0)
			b.position.y = 0.08 + cyc * 0.56
			var s: float = sin(cyc * PI) * 1.15
			b.scale = Vector3.ONE * maxf(s, 0.02)


class _HomingRocketRig extends Node3D:
	var body_pivot: Node3D
	var flame_outer: Node3D
	var flame_inner: Node3D
	var _t: float = 0.0

	func _ready() -> void:
		if DisplayServer.get_name() == "headless":
			set_process(false)

	func _process(delta: float) -> void:
		_t += delta
		if body_pivot != null:
			body_pivot.rotation.z = _t * 9.5
		var flicker: float = 0.88 + 0.28 * sin(_t * 48.0) + 0.14 * cos(_t * 73.0)
		if flame_outer != null:
			flame_outer.scale = Vector3(1.0, flicker, 1.0)
		if flame_inner != null:
			flame_inner.scale = Vector3(1.0, flicker * 1.12, 1.0)


class _ShockwaveVfxRig extends Node3D:
	const DURATION: float = 0.62

	var target_radius: float = 26.0
	var ring_node: MeshInstance3D
	var ring_mat: ShaderMaterial
	var dome_node: MeshInstance3D
	var dome_mat: StandardMaterial3D
	var flash_node: MeshInstance3D
	var flash_mat: StandardMaterial3D
	var _elapsed: float = 0.0

	func _process(delta: float) -> void:
		_elapsed += delta
		var t: float = clampf(_elapsed / DURATION, 0.0, 1.0)
		var ease_out: float = 1.0 - pow(1.0 - t, 2.6)
		var cur_r: float = lerpf(1.0, target_radius, ease_out)

		if ring_node != null:
			# PlaneMesh is 2x2 units, so scale = cur_r produces radius = cur_r.
			ring_node.scale = Vector3(cur_r, 1.0, cur_r)
		if ring_mat != null:
			ring_mat.set_shader_parameter("progress", t)

		if dome_node != null:
			var dome_r: float = lerpf(1.0, target_radius * 0.72, ease_out)
			dome_node.scale = Vector3(dome_r, dome_r * 0.48, dome_r)
		if dome_mat != null:
			var dome_alpha: float = pow(1.0 - t, 1.9) * 0.44
			dome_mat.albedo_color.a = dome_alpha
			dome_mat.emission_energy_multiplier = lerpf(3.2, 0.0, t)

		if flash_node != null and flash_mat != null:
			var ft: float = clampf(_elapsed / 0.18, 0.0, 1.0)
			if ft >= 1.0:
				flash_node.visible = false
			else:
				var fs: float = lerpf(1.2, 5.4, ft)
				flash_node.scale = Vector3.ONE * fs
				flash_mat.albedo_color.a = (1.0 - ft) * 0.85

		if _elapsed >= DURATION:
			queue_free()


class _UltraBoostAuraRig extends Node3D:
	var flames: Array[Node3D] = []
	var rim_node: Node3D
	var rim_mat: StandardMaterial3D
	var sparks: GPUParticles3D
	var _t: float = 0.0

	func _ready() -> void:
		if sparks != null:
			sparks.emitting = visible

	func _process(delta: float) -> void:
		if sparks != null and sparks.emitting != visible:
			sparks.emitting = visible
		if not visible or DisplayServer.get_name() == "headless":
			return
		_t += delta
		var pulse: float = 0.90 + 0.30 * sin(_t * 42.0) + 0.14 * cos(_t * 67.0)
		for i in flames.size():
			var f: Node3D = flames[i]
			if f != null:
				var p: float = pulse if (i % 2 == 0) else (0.90 + 0.30 * cos(_t * 46.0))
				f.scale = Vector3(1.0 + (p - 1.0) * 0.35, p, 1.0 + (p - 1.0) * 0.35)
		if rim_node != null:
			rim_node.rotation.y = _t * 5.2
			var rs: float = 1.0 + 0.06 * sin(_t * 16.0)
			rim_node.scale = Vector3(rs, 0.18, rs)
		if rim_mat != null:
			rim_mat.emission_energy_multiplier = 2.4 + 1.1 * sin(_t * 18.0)


class _SpinoutStarsRig extends Node3D:
	var orbit_pivot: Node3D
	var _t: float = 0.0

	func _ready() -> void:
		if DisplayServer.get_name() == "headless":
			set_process(false)

	func _process(delta: float) -> void:
		if not visible or orbit_pivot == null:
			return
		_t += delta
		orbit_pivot.rotation.y = _t * 5.6
		orbit_pivot.position.y = 2.08 + sin(_t * 6.5) * 0.12
		for child: Node in orbit_pivot.get_children():
			var star := child as Node3D
			if star != null:
				star.rotation.y = -_t * 4.2


class _HitExplosionVfxRig extends Node3D:
	const DURATION: float = 0.55

	var flash_sphere: MeshInstance3D
	var flash_mat: StandardMaterial3D
	var burst_ring: MeshInstance3D
	var ring_mat: StandardMaterial3D
	var _elapsed: float = 0.0

	func _process(delta: float) -> void:
		_elapsed += delta
		var t: float = clampf(_elapsed / DURATION, 0.0, 1.0)
		var ease_out: float = 1.0 - pow(1.0 - t, 3.0)

		if flash_sphere != null and flash_mat != null:
			var s: float = lerpf(0.45, 2.65, ease_out)
			flash_sphere.scale = Vector3.ONE * s
			flash_mat.albedo_color.a = pow(1.0 - t, 1.8) * 0.92
			flash_mat.emission_energy_multiplier = lerpf(4.5, 0.0, t)

		if burst_ring != null and ring_mat != null:
			var rs: float = lerpf(0.55, 3.8, ease_out)
			burst_ring.scale = Vector3(rs, 0.16, rs)
			ring_mat.albedo_color.a = pow(1.0 - t, 1.4) * 0.85

		if _elapsed >= DURATION:
			queue_free()


## Builds a glowing bubbling radioactive-lime & amber 3D Slop Trap puddle with
## rising bubbles, a floating spinning warning crystal, and a pulsing danger ring.
static func build_slop_trap(owner_color: Color) -> Node3D:
	_ensure_shared_assets()
	var root := _SlopTrapRig.new()
	root.name = "SlopTrap"

	var lime := Color("76ff26")
	var amber := Color("ff9e1b")
	var rim_tint: Color = lime.lerp(owner_color, 0.22)

	# Irregular multi-lobe radioactive slop puddle.
	# One cached base per colour; the emission tint below is written with the
	# same value on every spawn, so sharing the material is visually identical.
	var puddle_mat: StandardMaterial3D = _base_mat(lime, 1.35, 0.14, 0.08)
	puddle_mat.emission = lime.lerp(amber, 0.18)

	var lobe_specs: Array = [
		[Vector3(0.0, 0.05, 0.0), Vector3(1.18, 1.0, 1.08)],
		[Vector3(0.62, 0.045, 0.34), Vector3(0.68, 0.9, 0.62)],
		[Vector3(-0.58, 0.045, 0.38), Vector3(0.62, 0.9, 0.70)],
		[Vector3(0.18, 0.045, -0.64), Vector3(0.72, 0.9, 0.56)],
		[Vector3(-0.46, 0.045, -0.44), Vector3(0.52, 0.85, 0.54)],
	]
	var puddle_mesh: Mesh = _cache["puddle_cyl"] as Mesh
	for idx in lobe_specs.size():
		var spec: Array = lobe_specs[idx] as Array
		var mi := MeshInstance3D.new()
		mi.name = "PuddleLobe_%d" % idx
		mi.mesh = puddle_mesh
		mi.material_override = puddle_mat
		mi.position = spec[0] as Vector3
		mi.scale = spec[1] as Vector3
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)

	# Pulsing outer amber-lime danger ring on the ground. This one stays
	# per-instance: the rig animates its emission every frame, and a shared
	# material would make every trap on the track flicker in one phase.
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = amber
	ring_mat.emission_enabled = true
	ring_mat.emission = rim_tint.lerp(amber, 0.55)
	ring_mat.emission_energy_multiplier = 2.0
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	root.ring_mat = ring_mat

	var danger_ring := MeshInstance3D.new()
	danger_ring.name = "DangerRing"
	danger_ring.mesh = _cache["trap_ring"] as Mesh
	danger_ring.material_override = ring_mat
	danger_ring.position = Vector3(0.0, 0.06, 0.0)
	# The torus mesh outer radius is 1.46 m but the real trigger is 2.35 m, so
	# scale the ring out to the true hitbox: players can judge the danger zone
	# instead of being hit "outside" the visible circle.
	danger_ring.scale = Vector3(TRAP_RING_SCALE, 0.16, TRAP_RING_SCALE)
	danger_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(danger_ring)

	# Rising animated radioactive bubbles.
	var bubble_mesh: Mesh = _cache["bubble_sphere"] as Mesh
	var bubble_mat: Material = _cache["bubble_mat"] as Material
	var bubble_offsets: Array[Vector2] = [
		Vector2(0.0, 0.0),
		Vector2(0.46, 0.24),
		Vector2(-0.44, 0.28),
		Vector2(0.24, -0.46),
		Vector2(-0.32, -0.34),
	]
	for i in bubble_offsets.size():
		var off: Vector2 = bubble_offsets[i]
		var bub := MeshInstance3D.new()
		bub.name = "Bubble_%d" % i
		bub.mesh = bubble_mesh
		bub.material_override = bubble_mat
		bub.position = Vector3(off.x, 0.14, off.y)
		bub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bub)
		root.bubbles.append(bub)
		root.bubble_phases.append(float(i) * 0.21)

	# Floating spinning warning hazard crystal/cone above the puddle.
	var warn_pivot := Node3D.new()
	warn_pivot.name = "WarningHazard"
	warn_pivot.position = Vector3(0.0, 0.86, 0.0)
	root.add_child(warn_pivot)
	root.warning_pivot = warn_pivot

	var hazard_mi := MeshInstance3D.new()
	hazard_mi.name = "HazardCrystal"
	hazard_mi.mesh = _cache["hazard_mesh"] as Mesh
	hazard_mi.material_override = _cache["hazard_mat"] as Material
	hazard_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	warn_pivot.add_child(hazard_mi)

	return root


## Builds a sleek cartoon 3D red-and-chrome homing rocket oriented with nose
## along -Z (matching Cart Slop GP forward direction) and exhaust along +Z.
static func build_homing_rocket(owner_color: Color) -> Node3D:
	_ensure_shared_assets()
	var root := _HomingRocketRig.new()
	root.name = "HomingRocket"

	var body_pivot := Node3D.new()
	body_pivot.name = "RocketBodyPivot"
	root.add_child(body_pivot)
	root.body_pivot = body_pivot

	var red_mat: StandardMaterial3D = _base_mat(
		Color("ff2e26").lerp(owner_color, 0.18), 0.35, 0.24, 0.28)
	red_mat.emission = Color("ff3b30")
	red_mat.clearcoat_enabled = true
	red_mat.clearcoat = 0.85

	var chrome_mat: Material = _cache["rocket_chrome_mat"] as Material
	var gold_mat: Material = _cache["rocket_gold_mat"] as Material

	# Main fuselage cylinder aligned along Z (nose at -Z).
	var fuselage := MeshInstance3D.new()
	fuselage.name = "Fuselage"
	fuselage.mesh = _cache["rocket_body"] as Mesh
	fuselage.material_override = red_mat
	fuselage.rotation.x = PI * 0.5
	fuselage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body_pivot.add_child(fuselage)

	# Chrome center collar band.
	var band := MeshInstance3D.new()
	band.name = "ChromeBand"
	band.mesh = _cache["rocket_band"] as Mesh
	band.material_override = chrome_mat
	band.rotation.x = PI * 0.5
	band.position = Vector3(0.0, 0.0, -0.08)
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body_pivot.add_child(band)

	# Tapered warhead nose cone pointing along -Z.
	var nose := MeshInstance3D.new()
	nose.name = "WarheadCone"
	nose.mesh = _cache["rocket_nose"] as Mesh
	nose.material_override = gold_mat
	nose.rotation.x = -PI * 0.5
	nose.position = Vector3(0.0, 0.0, -0.78)
	nose.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body_pivot.add_child(nose)

	# 4 angled tail fins merged via PropBatch.
	var fins := MeshInstance3D.new()
	fins.name = "TailFins"
	fins.mesh = _cache["rocket_fins_mesh"] as Mesh
	fins.material_override = _cache["rocket_fins_mat"] as Material
	fins.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body_pivot.add_child(fins)

	# Blazing glowing orange/cyan exhaust jet cones pointing along +Z.
	var flame_outer := MeshInstance3D.new()
	flame_outer.name = "ExhaustOuter"
	flame_outer.mesh = _cache["rocket_flame_outer"] as Mesh
	flame_outer.material_override = _cache["flame_orange_mat"] as Material
	flame_outer.rotation.x = PI * 0.5
	flame_outer.position = Vector3(0.0, 0.0, 0.96)
	flame_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(flame_outer)
	root.flame_outer = flame_outer

	var flame_inner := MeshInstance3D.new()
	flame_inner.name = "ExhaustInner"
	flame_inner.mesh = _cache["rocket_flame_inner"] as Mesh
	flame_inner.material_override = _cache["flame_cyan_mat"] as Material
	flame_inner.rotation.x = PI * 0.5
	flame_inner.position = Vector3(0.0, 0.0, 0.84)
	flame_inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(flame_inner)
	root.flame_inner = flame_inner

	# Trailing smoke & spark GPUParticles3D (headless-safe).
	if DisplayServer.get_name() != "headless":
		var trail := GPUParticles3D.new()
		trail.name = "RocketTrail"
		trail.position = Vector3(0.0, 0.0, 0.88)
		trail.amount = 28
		trail.lifetime = 0.42
		trail.emitting = true
		trail.process_material = _cache["rocket_trail_proc"] as ParticleProcessMaterial
		trail.draw_pass_1 = _cache["rocket_trail_mesh"] as Mesh
		trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(trail)

	return root


## Builds a self-animating expanding shockwave blast VFX at `pos` that grows
## from 1.0 m out to `radius` over 0.62 s and auto-frees itself when finished.
static func build_shockwave_vfx(pos: Vector3, radius: float) -> Node3D:
	_ensure_shared_assets()
	var root := _ShockwaveVfxRig.new()
	root.name = "ShockwaveVfx"
	root.position = pos
	root.target_radius = maxf(radius, 4.0)

	# Flat fast ground shockwave plasma ring using shockwave_ring.gdshader.
	var ring_mat := ShaderMaterial.new()
	ring_mat.shader = SHOCKWAVE_SHADER
	ring_mat.set_shader_parameter("ring_color", Color("ff38b8"))
	ring_mat.set_shader_parameter("progress", 0.0)
	ring_mat.set_shader_parameter("intensity", 2.6)
	root.ring_mat = ring_mat

	var ring_mi := MeshInstance3D.new()
	ring_mi.name = "GroundShockwaveRing"
	ring_mi.mesh = _cache["shockwave_plane"] as Mesh
	ring_mi.material_override = ring_mat
	ring_mi.position = Vector3(0.0, 0.16, 0.0)
	ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring_mi)
	root.ring_node = ring_mi

	# Electric translucent expanding hemisphere dome.
	var dome_mat := StandardMaterial3D.new()
	dome_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dome_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	dome_mat.albedo_color = Color(1.0, 0.28, 0.78, 0.44)
	dome_mat.emission_enabled = true
	dome_mat.emission = Color("ff5ce6")
	dome_mat.emission_energy_multiplier = 3.2
	dome_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dome_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	dome_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	root.dome_mat = dome_mat

	var dome_mi := MeshInstance3D.new()
	dome_mi.name = "ElectricDome"
	dome_mi.mesh = _cache["shockwave_dome"] as Mesh
	dome_mi.material_override = dome_mat
	dome_mi.position = Vector3(0.0, 0.05, 0.0)
	dome_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(dome_mi)
	root.dome_node = dome_mi

	# Initial bright white-gold core flash sphere.
	var flash_mat := StandardMaterial3D.new()
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flash_mat.albedo_color = Color(1.0, 0.96, 0.80, 0.85)
	flash_mat.emission_enabled = true
	flash_mat.emission = Color("ffe042")
	flash_mat.emission_energy_multiplier = 4.2
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	flash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	root.flash_mat = flash_mat

	var flash_mi := MeshInstance3D.new()
	flash_mi.name = "BlastCoreFlash"
	flash_mi.mesh = _cache["unit_sphere"] as Mesh
	flash_mi.material_override = flash_mat
	flash_mi.position = Vector3(0.0, 0.8, 0.0)
	flash_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(flash_mi)
	root.flash_node = flash_mi

	return root


## Builds an attachable blazing turbo aura (twin rear cyan-gold jet flames,
## pulsing electric rim ring, and spark stream) toggled via `visible`.
static func build_ultra_boost_aura() -> Node3D:
	_ensure_shared_assets()
	var root := _UltraBoostAuraRig.new()
	root.name = "UltraBoostAura"

	# Twin rear cyan-gold jet-flame cones (vehicles face -Z, rear is +Z).
	var jet_xs: Array[float] = [-0.46, 0.46]
	for idx in jet_xs.size():
		var x_pos: float = jet_xs[idx]
		var jet_holder := Node3D.new()
		jet_holder.name = "JetFlame_%d" % idx
		jet_holder.position = Vector3(x_pos, 0.46, 1.38)
		jet_holder.rotation.x = PI * 0.5
		root.add_child(jet_holder)
		root.flames.append(jet_holder)

		var outer := MeshInstance3D.new()
		outer.name = "OuterCyanCone"
		outer.mesh = _cache["boost_flame_outer"] as Mesh
		outer.material_override = _cache["boost_cyan_mat"] as Material
		outer.position = Vector3(0.0, 0.72, 0.0)
		outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		jet_holder.add_child(outer)

		var inner := MeshInstance3D.new()
		inner.name = "InnerGoldCore"
		inner.mesh = _cache["boost_flame_inner"] as Mesh
		inner.material_override = _cache["boost_gold_mat"] as Material
		inner.position = Vector3(0.0, 0.52, 0.0)
		inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		jet_holder.add_child(inner)

	# Pulsing electric cyan-gold rim ring around the kart.
	var rim_mat := StandardMaterial3D.new()
	rim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rim_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rim_mat.albedo_color = Color(0.08, 0.92, 1.0, 0.78)
	rim_mat.emission_enabled = true
	rim_mat.emission = Color("00e5ff")
	rim_mat.emission_energy_multiplier = 2.8
	rim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rim_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	rim_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	root.rim_mat = rim_mat

	var rim := MeshInstance3D.new()
	rim.name = "ElectricRimRing"
	rim.mesh = _cache["aura_rim_ring"] as Mesh
	rim.material_override = rim_mat
	rim.position = Vector3(0.0, 0.36, 0.0)
	rim.scale = Vector3(1.0, 0.18, 1.0)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(rim)
	root.rim_node = rim

	# Spark GPUParticles3D stream (headless-safe).
	if DisplayServer.get_name() != "headless":
		var sparks := GPUParticles3D.new()
		sparks.name = "UltraBoostSparks"
		sparks.position = Vector3(0.0, 0.48, 1.22)
		sparks.amount = 36
		sparks.lifetime = 0.45
		sparks.emitting = true
		sparks.process_material = _cache["boost_spark_proc"] as ParticleProcessMaterial
		sparks.draw_pass_1 = _cache["boost_spark_mesh"] as Mesh
		sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(sparks)
		root.sparks = sparks

	return root


## Builds an attachable cartoon overhead ring of 4 orbiting golden 3D stars
## shown above any kart spun out by a trap, rocket, or shockwave.
static func build_spinout_stars() -> Node3D:
	_ensure_shared_assets()
	var root := _SpinoutStarsRig.new()
	root.name = "SpinoutStars"

	var pivot := Node3D.new()
	pivot.name = "StarOrbitPivot"
	pivot.position = Vector3(0.0, 2.08, 0.0)
	root.add_child(pivot)
	root.orbit_pivot = pivot

	var star_mesh: Mesh = _cache["spinout_star_mesh"] as Mesh
	var star_mat: Material = _cache["spinout_star_mat"] as Material
	for i in 4:
		var ang: float = TAU * float(i) / 4.0
		var star := MeshInstance3D.new()
		star.name = "Star_%d" % i
		star.mesh = star_mesh
		star.material_override = star_mat
		star.position = Vector3(cos(ang) * 0.78, sin(ang * 2.0) * 0.08, sin(ang) * 0.78)
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(star)

	return root


## Builds a quick punchy self-freeing cartoon impact flash sphere, burst ring,
## and spark burst at `pos` lasting 0.55 s.
static func build_hit_explosion_vfx(pos: Vector3, color: Color) -> Node3D:
	_ensure_shared_assets()
	var root := _HitExplosionVfxRig.new()
	root.name = "HitExplosionVfx"
	root.position = pos

	var flash_mat := StandardMaterial3D.new()
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flash_mat.albedo_color = Color(color.r, color.g, color.b, 0.92)
	flash_mat.emission_enabled = true
	flash_mat.emission = color.lerp(Color.WHITE, 0.45)
	flash_mat.emission_energy_multiplier = 4.5
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	flash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	root.flash_mat = flash_mat

	var sphere := MeshInstance3D.new()
	sphere.name = "ImpactFlashSphere"
	sphere.mesh = _cache["unit_sphere"] as Mesh
	sphere.material_override = flash_mat
	sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sphere)
	root.flash_sphere = sphere

	var ring_mat := StandardMaterial3D.new()
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ring_mat.albedo_color = Color(1.0, 0.90, 0.35, 0.85)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color("ffd426").lerp(color, 0.45)
	ring_mat.emission_energy_multiplier = 3.2
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	root.ring_mat = ring_mat

	var ring := MeshInstance3D.new()
	ring.name = "ImpactBurstRing"
	ring.mesh = _cache["trap_ring"] as Mesh
	ring.material_override = ring_mat
	ring.scale = Vector3(0.55, 0.16, 0.55)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
	root.burst_ring = ring

	if DisplayServer.get_name() != "headless":
		var burst := GPUParticles3D.new()
		burst.name = "ImpactSparks"
		burst.one_shot = true
		burst.explosiveness = 0.96
		burst.amount = 24
		burst.lifetime = 0.48
		burst.emitting = true
		burst.process_material = _cache["hit_spark_proc"] as ParticleProcessMaterial
		burst.draw_pass_1 = _cache["hit_spark_mesh"] as Mesh
		burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(burst)

	return root


static func _ensure_shared_assets() -> void:
	if not _cache.is_empty():
		return

	# --- Slop Trap shared meshes/materials ---
	var puddle_cyl := CylinderMesh.new()
	puddle_cyl.top_radius = 1.0
	puddle_cyl.bottom_radius = 1.12
	puddle_cyl.height = 0.10
	puddle_cyl.radial_segments = 16
	_cache["puddle_cyl"] = puddle_cyl

	var trap_ring := TorusMesh.new()
	trap_ring.inner_radius = 1.24
	trap_ring.outer_radius = 1.46
	trap_ring.rings = 24
	trap_ring.ring_segments = 8
	_cache["trap_ring"] = trap_ring

	var bubble_sphere := SphereMesh.new()
	bubble_sphere.radius = 0.18
	bubble_sphere.height = 0.36
	bubble_sphere.radial_segments = 10
	bubble_sphere.rings = 6
	_cache["bubble_sphere"] = bubble_sphere

	var bubble_mat := StandardMaterial3D.new()
	bubble_mat.albedo_color = Color("b4ff4d")
	bubble_mat.emission_enabled = true
	bubble_mat.emission = Color("8cff26")
	bubble_mat.emission_energy_multiplier = 1.9
	bubble_mat.roughness = 0.12
	bubble_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache["bubble_mat"] = bubble_mat

	_cache["hazard_mesh"] = _build_hazard_crystal_mesh()
	var hazard_mat := StandardMaterial3D.new()
	hazard_mat.vertex_color_use_as_albedo = true
	hazard_mat.albedo_color = Color.WHITE
	hazard_mat.emission_enabled = true
	hazard_mat.emission = Color("ffae19")
	hazard_mat.emission_energy_multiplier = 1.35
	hazard_mat.roughness = 0.25
	hazard_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache["hazard_mat"] = hazard_mat

	# --- Homing Rocket shared meshes/materials ---
	var rocket_body := CylinderMesh.new()
	rocket_body.top_radius = 0.26
	rocket_body.bottom_radius = 0.22
	rocket_body.height = 1.16
	rocket_body.radial_segments = 14
	_cache["rocket_body"] = rocket_body

	var rocket_band := CylinderMesh.new()
	rocket_band.top_radius = 0.275
	rocket_band.bottom_radius = 0.275
	rocket_band.height = 0.22
	rocket_band.radial_segments = 14
	_cache["rocket_band"] = rocket_band

	var rocket_nose := CylinderMesh.new()
	rocket_nose.top_radius = 0.02
	rocket_nose.bottom_radius = 0.26
	rocket_nose.height = 0.56
	rocket_nose.radial_segments = 14
	_cache["rocket_nose"] = rocket_nose

	var chrome_mat := StandardMaterial3D.new()
	chrome_mat.albedo_color = Color("eef4ff")
	chrome_mat.metallic = 0.92
	chrome_mat.roughness = 0.14
	chrome_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache["rocket_chrome_mat"] = chrome_mat

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color("ffd426")
	gold_mat.metallic = 0.72
	gold_mat.roughness = 0.22
	gold_mat.emission_enabled = true
	gold_mat.emission = Color("ffaa00")
	gold_mat.emission_energy_multiplier = 0.55
	gold_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache["rocket_gold_mat"] = gold_mat

	_cache["rocket_fins_mesh"] = _build_rocket_fins_mesh()
	var fins_mat := StandardMaterial3D.new()
	fins_mat.vertex_color_use_as_albedo = true
	fins_mat.albedo_color = Color.WHITE
	fins_mat.metallic = 0.65
	fins_mat.roughness = 0.24
	fins_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache["rocket_fins_mat"] = fins_mat

	var r_flame_o := CylinderMesh.new()
	r_flame_o.top_radius = 0.01
	r_flame_o.bottom_radius = 0.22
	r_flame_o.height = 0.88
	r_flame_o.radial_segments = 10
	_cache["rocket_flame_outer"] = r_flame_o

	var r_flame_i := CylinderMesh.new()
	r_flame_i.top_radius = 0.01
	r_flame_i.bottom_radius = 0.13
	r_flame_i.height = 0.62
	r_flame_i.radial_segments = 10
	_cache["rocket_flame_inner"] = r_flame_i

	_cache["flame_orange_mat"] = _make_additive_mat(Color("ff7a14"), 3.2, 0.85)
	_cache["flame_cyan_mat"] = _make_additive_mat(Color("33f2ff"), 3.8, 0.92)

	var r_trail_proc := ParticleProcessMaterial.new()
	r_trail_proc.direction = Vector3(0.0, 0.12, 1.0)
	r_trail_proc.spread = 22.0
	r_trail_proc.initial_velocity_min = 3.5
	r_trail_proc.initial_velocity_max = 7.0
	r_trail_proc.gravity = Vector3(0.0, 1.8, 0.0)
	r_trail_proc.scale_min = 0.55
	r_trail_proc.scale_max = 1.35
	var r_grad := Gradient.new()
	r_grad.set_color(0, Color("ffd426"))
	r_grad.set_color(1, Color(0.85, 0.85, 0.90, 0.0))
	r_grad.add_point(0.35, Color("ff5c1a"))
	var r_grad_tex := GradientTexture1D.new()
	r_grad_tex.gradient = r_grad
	r_trail_proc.color_ramp = r_grad_tex
	_cache["rocket_trail_proc"] = r_trail_proc

	var r_trail_mesh := SphereMesh.new()
	r_trail_mesh.radius = 0.14
	r_trail_mesh.height = 0.28
	r_trail_mesh.radial_segments = 6
	r_trail_mesh.rings = 4
	r_trail_mesh.material = _make_particle_unshaded_mat(Color("ffae33"), 2.0)
	_cache["rocket_trail_mesh"] = r_trail_mesh

	# --- Shockwave & Impact shared meshes ---
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.0, 2.0)
	_cache["shockwave_plane"] = plane

	var dome := SphereMesh.new()
	dome.radius = 1.0
	dome.height = 1.0
	dome.is_hemisphere = true
	dome.radial_segments = 24
	dome.rings = 10
	_cache["shockwave_dome"] = dome

	var unit_sphere := SphereMesh.new()
	unit_sphere.radius = 1.0
	unit_sphere.height = 2.0
	unit_sphere.radial_segments = 14
	unit_sphere.rings = 8
	_cache["unit_sphere"] = unit_sphere

	# --- Ultra Boost Aura shared meshes/materials ---
	var b_flame_o := CylinderMesh.new()
	b_flame_o.top_radius = 0.02
	b_flame_o.bottom_radius = 0.28
	b_flame_o.height = 1.55
	b_flame_o.radial_segments = 10
	_cache["boost_flame_outer"] = b_flame_o

	var b_flame_i := CylinderMesh.new()
	b_flame_i.top_radius = 0.01
	b_flame_i.bottom_radius = 0.16
	b_flame_i.height = 1.08
	b_flame_i.radial_segments = 10
	_cache["boost_flame_inner"] = b_flame_i

	_cache["boost_cyan_mat"] = _make_additive_mat(Color("00e5ff"), 3.4, 0.82)
	_cache["boost_gold_mat"] = _make_additive_mat(Color("ffe64d"), 4.2, 0.94)

	var aura_rim := TorusMesh.new()
	aura_rim.inner_radius = 1.38
	aura_rim.outer_radius = 1.66
	aura_rim.rings = 24
	aura_rim.ring_segments = 8
	_cache["aura_rim_ring"] = aura_rim

	var b_spark_proc := ParticleProcessMaterial.new()
	b_spark_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	b_spark_proc.emission_box_extents = Vector3(0.72, 0.26, 0.22)
	b_spark_proc.direction = Vector3(0.0, 0.15, 1.0)
	b_spark_proc.spread = 28.0
	b_spark_proc.initial_velocity_min = 6.5
	b_spark_proc.initial_velocity_max = 13.5
	b_spark_proc.gravity = Vector3(0.0, -3.5, 0.0)
	b_spark_proc.scale_min = 0.55
	b_spark_proc.scale_max = 1.35
	var b_grad := Gradient.new()
	b_grad.set_color(0, Color("ffffff"))
	b_grad.set_color(1, Color(1.0, 0.84, 0.15, 0.0))
	b_grad.add_point(0.30, Color("00e5ff"))
	b_grad.add_point(0.70, Color("ffd426"))
	var b_grad_tex := GradientTexture1D.new()
	b_grad_tex.gradient = b_grad
	b_spark_proc.color_ramp = b_grad_tex
	_cache["boost_spark_proc"] = b_spark_proc

	var b_spark_mesh: ArrayMesh = _build_star_mesh(0.11, 0.05, Color.WHITE)
	b_spark_mesh.surface_set_material(0, _make_particle_unshaded_mat(Color("7df8ff"), 2.8))
	_cache["boost_spark_mesh"] = b_spark_mesh

	# --- Spinout Stars shared mesh/material ---
	_cache["spinout_star_mesh"] = _build_star_mesh(0.24, 0.11, Color("ffd426"))
	var spin_mat := StandardMaterial3D.new()
	spin_mat.vertex_color_use_as_albedo = true
	spin_mat.albedo_color = Color.WHITE
	spin_mat.emission_enabled = true
	spin_mat.emission = Color("ffd426")
	spin_mat.emission_energy_multiplier = 2.4
	spin_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spin_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache["spinout_star_mat"] = spin_mat

	# --- Hit Explosion spark burst ---
	var h_spark_proc := ParticleProcessMaterial.new()
	h_spark_proc.direction = Vector3(0.0, 1.0, 0.0)
	h_spark_proc.spread = 180.0
	h_spark_proc.initial_velocity_min = 5.0
	h_spark_proc.initial_velocity_max = 11.5
	h_spark_proc.gravity = Vector3(0.0, -14.0, 0.0)
	h_spark_proc.scale_min = 0.65
	h_spark_proc.scale_max = 1.5
	var h_grad := Gradient.new()
	h_grad.set_color(0, Color("fff8cc"))
	h_grad.set_color(1, Color(1.0, 0.22, 0.22, 0.0))
	h_grad.add_point(0.45, Color("ff8c1a"))
	var h_grad_tex := GradientTexture1D.new()
	h_grad_tex.gradient = h_grad
	h_spark_proc.color_ramp = h_grad_tex
	_cache["hit_spark_proc"] = h_spark_proc

	var h_spark_mesh: ArrayMesh = _build_star_mesh(0.13, 0.06, Color.WHITE)
	h_spark_mesh.surface_set_material(0, _make_particle_unshaded_mat(Color("ffe066"), 2.8))
	_cache["hit_spark_mesh"] = h_spark_mesh


static func _base_mat(color: Color, energy: float, roughness: float,
		metallic: float) -> StandardMaterial3D:
	## Reusable glossy-emissive base material, one per albedo colour hex.
	## Callers may re-apply an identical emission tint on each spawn; nothing
	## here is per-instance, so sharing the resource is safe.
	var key: String = color.to_html(false)
	var cached: Variant = _mat_cache.get(key)
	if cached is StandardMaterial3D:
		return cached as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	mat.roughness = roughness
	mat.metallic = metallic
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_cache[key] = mat
	return mat


static func _make_additive_mat(color: Color, energy: float, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _make_particle_unshaded_mat(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color.WHITE
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _build_hazard_crystal_mesh() -> ArrayMesh:
	var batch := PropBatch.new()
	var amber := Color("ffae19")
	var dark := Color("1a2216")
	# Inverted warning exclamation cone + bottom dot crystal.
	batch.add_cone(
		Transform3D(Basis.from_euler(Vector3(PI, 0.0, 0.0)), Vector3(0.0, 0.20, 0.0)),
		0.22, 0.56, 6, amber)
	batch.add_box(
		Transform3D(Basis.from_euler(Vector3(0.0, PI * 0.25, 0.0)), Vector3(0.0, -0.22, 0.0)),
		Vector3(0.18, 0.18, 0.18), amber)
	batch.add_cylinder(
		Transform3D(Basis.IDENTITY, Vector3(0.0, 0.24, 0.0)),
		0.23, 0.08, 6, dark)
	return batch.build()


static func _build_rocket_fins_mesh() -> ArrayMesh:
	var batch := PropBatch.new()
	var fin_col := Color("dde6f2")
	var tip_col := Color("ff3b30")
	for i in 4:
		var ang: float = TAU * float(i) / 4.0 + PI * 0.25
		var rot := Basis.from_euler(Vector3(0.0, 0.0, ang))
		var fin_pos: Vector3 = rot * Vector3(0.32, 0.0, 0.42)
		var fin_tilt: Basis = rot * Basis.from_euler(Vector3(0.0, -0.28, 0.0))
		batch.add_box(Transform3D(fin_tilt, fin_pos), Vector3(0.36, 0.05, 0.40), fin_col)
		var tip_pos: Vector3 = rot * Vector3(0.46, 0.0, 0.48)
		batch.add_box(Transform3D(fin_tilt, tip_pos), Vector3(0.10, 0.055, 0.28), tip_col)
	return batch.build()


static func _build_star_mesh(outer_r: float, inner_r: float, color: Color) -> ArrayMesh:
	var batch := PropBatch.new()
	var points: int = 5
	var thickness: float = outer_r * 0.36
	var front := Vector3(0.0, 0.0, thickness)
	var back := Vector3(0.0, 0.0, -thickness)
	var ring: Array[Vector3] = []
	for i in points * 2:
		var ang: float = TAU * float(i) / float(points * 2) - PI * 0.5
		var rad: float = outer_r if (i % 2 == 0) else inner_r
		ring.append(Vector3(cos(ang) * rad, sin(ang) * rad, 0.0))
	var count: int = ring.size()
	for i in count:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % count]
		batch.add_triangle(a, b, front, color)
		batch.add_triangle(b, a, back, color)
	return batch.build()
