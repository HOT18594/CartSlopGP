extends RefCounted
## Builds a normalised, ground-aligned copy of a vehicle model.
## Scale is chosen so the longest horizontal side matches the catalog length,
## which keeps every model inside the same kart-sized collision box.
##
## Every vehicle shares one stylized comic-arcade material pipeline: a
## scale-compensated inverted-hull ink outline (thin navy `#14122a`), vibrant
## glossy clearcoat on painted bodies, and deep indigo-tinted comic glass on
## window surfaces. The signature Shopping Cart stays a bespoke Hero Turbo
## Racing Cart (chrome tubular chassis, wire lattice basket, gold-rimmed slicks,
## twin cyan/gold thrusters, carbon splitter, GT wing and pennant), and the
## seven GLB chassis each receive ONE to THREE sleek signature pieces in
## forward=-Z space (chin splitters, a ducktail, a roof spoiler, exhaust tips,
## cab stacks, roof strobe pods, F1 rain lights) plus a live rig that idles the
## police strobe, pulses thrusters and flares every emissive hook when the
## garage plays its select animation.
##
## The models already paint their own headlights, taillights, taxi roof sign,
## sports spoiler, police lightbar and push-bumper, so this file never pastes a
## second copy of that hardware on top. Every bolt-on is anchored to a measured
## GLB surface (bumper face, trunk deck, roof crown, cab rear wall, tail) and is
## embedded 2-4 cm INTO it: no floating boxes, no scrapyard clutter. Primitives
## are shared through two static mesh caches so a full eight-kart grid stops
## allocating ~200 identical BoxMesh/CylinderMesh vertex buffers, and
## `repaint()` lets the garage re-tint the PRO RACER without rebuilding the
## model or dropping its ink outline.

const OUTLINE_SHADER := preload("res://assets/materials/toon_outline.gdshader")
const OUTLINE_COLOR := Color("14122a")
const OUTLINE_WORLD_THICKNESS := 0.010
## Shared per-thickness ShaderMaterials so a whole vehicle reuses one outline
## material instead of allocating a fresh one per surface.
static var _outline_cache: Dictionary = {}
## Shared primitive meshes: BoxMesh keyed by size, CylinderMesh keyed by
## Vector4(top_r, bot_r, height, radial_segments).
static var _box_cache: Dictionary = {}
static var _cyl_cache: Dictionary = {}


class _VehicleLiveRig extends Node3D:
	## Lightweight visual animation driver: police lightbar strobe, thruster core
	## pulse, flag sway, select-burst ignition flash and idling spinner parts.
	## Stays completely dormant in headless test runs, and parks its own
	## `_process` on karts that have nothing to animate (no flag, no strobe, no
	## thruster, no spinner) so a full grid does not pay for an empty callback.
	var flag_pivot: Node3D
	var thruster_mats: Array[StandardMaterial3D] = []
	var headlight_mats: Array[StandardMaterial3D] = []
	var taillight_mats: Array[StandardMaterial3D] = []
	var accent_mats: Array[StandardMaterial3D] = []
	var spinning_parts: Array[Node3D] = []
	var police_red_mat: StandardMaterial3D
	var police_blue_mat: StandardMaterial3D
	var _select_burst: float = 0.0
	var _t: float = 0.0

	func _ready() -> void:
		## The kit is fully populated before the holder enters the tree, so the
		## idle-work test here sees the final part list.
		if DisplayServer.get_name() == "headless":
			set_process(false)
			return
		_sync_process()

	func _has_idle_work() -> bool:
		return is_instance_valid(flag_pivot) or police_red_mat != null \
			or not thruster_mats.is_empty() or not spinning_parts.is_empty()

	func _sync_process() -> void:
		## Sleeping rigs cost nothing; trigger_select_fx() wakes them back up.
		set_process(_has_idle_work() or _select_burst > 0.0)

	func trigger_select_fx() -> void:
		## Ignition flash fired by the garage when this vehicle is selected.
		_select_burst = 1.0
		set_process(true)

	func track_light(array: Array[StandardMaterial3D], mat: StandardMaterial3D) -> void:
		## Register an emissive material and remember its resting energy so the
		## select burst can flare it without compounding frame over frame.
		if mat == null or array.has(mat):
			return
		mat.set_meta("base_energy", mat.emission_energy_multiplier)
		array.append(mat)

	func _process(delta: float) -> void:
		_t += delta
		_select_burst = maxf(_select_burst - delta * 2.1, 0.0)
		var burst: float = _select_burst
		if is_instance_valid(flag_pivot):
			flag_pivot.rotation.y = sin(_t * 7.2) * 0.24
			flag_pivot.rotation.z = -0.10 + cos(_t * 5.1) * 0.08
		if not thruster_mats.is_empty():
			# Additive pulse on top of the authored core energy (track_light
			# stashes it) so a 2.6-energy plume never dims to a fixed 2.1.
			var pulse: float = 0.65 * sin(_t * 14.0) + burst * 3.0
			for m: StandardMaterial3D in thruster_mats:
				if m != null:
					m.emission_energy_multiplier = float(m.get_meta("base_energy", 2.1)) + pulse
		_flare(headlight_mats, 2.5)
		_flare(taillight_mats, 2.2)
		_flare(accent_mats, 2.4)
		var strobe_hz: float = 14.0 if burst > 0.0 else 5.2
		if police_red_mat != null and police_blue_mat != null:
			var phase: bool = fmod(_t * strobe_hz, 1.0) < 0.5
			police_red_mat.emission_energy_multiplier = 4.2 if phase else 0.25
			police_blue_mat.emission_energy_multiplier = 0.25 if phase else 4.2
		if not spinning_parts.is_empty():
			var spin_mult: float = 1.0 + burst * 2.5
			for part: Node3D in spinning_parts:
				if part != null and is_instance_valid(part):
					var axis: Vector3 = part.get_meta("spin_axis", Vector3.UP) as Vector3
					var speed: float = float(part.get_meta("spin_speed", 2.0))
					part.rotate(axis, speed * spin_mult * delta)
		if not _has_idle_work() and _select_burst <= 0.0:
			set_process(false)

	func _flare(mats: Array[StandardMaterial3D], boost: float) -> void:
		for m: StandardMaterial3D in mats:
			if m != null:
				var base: float = float(m.get_meta("base_energy", 0.0))
				m.emission_energy_multiplier = base + _select_burst * boost


static func build(entry: Dictionary) -> Node3D:
	var id: String = str(entry.get("id", ""))
	var holder := Node3D.new()
	holder.name = "VehicleVisual"
	holder.set_meta("engine_audio_profile", engine_audio_profile(entry))

	if id == "shopping_cart":
		_build_hero_shopping_cart(holder, entry)
		holder.rotation.y = deg_to_rad(float(entry.get("yaw", 0.0)))
		return holder

	var scene_path: String = str(entry.get("scene", ""))
	var packed: PackedScene = load(scene_path) as PackedScene
	if packed == null:
		push_warning("Vehicle model missing: " + scene_path)
		_add_fallback_body(holder, entry)
		return holder

	var inner := Node3D.new()
	holder.add_child(inner)
	var instance: Node3D = packed.instantiate() as Node3D
	if instance == null:
		_add_fallback_body(holder, entry)
		return holder
	inner.add_child(instance)

	var acc: Array = []
	_measure(instance, Transform3D.IDENTITY, acc)
	if acc.is_empty():
		_add_fallback_body(holder, entry)
		return holder
	var bounds: AABB = acc[0]
	var footprint: float = maxf(bounds.size.x, bounds.size.z)
	var target: float = float(entry.get("length", 2.4))
	var scale_factor: float = target / maxf(footprint, 0.01)
	inner.scale = Vector3.ONE * scale_factor

	var center: Vector3 = bounds.get_center() * scale_factor
	inner.position = Vector3(-center.x, -bounds.position.y * scale_factor, -center.z)

	var yaw_deg: float = float(entry.get("yaw", 180.0))
	holder.rotation.y = deg_to_rad(yaw_deg)
	_force_visible_materials(instance, true)
	_apply_custom_paint(instance, entry)
	_add_outline(instance, scale_factor)

	var scaled_size: Vector3 = bounds.size * scale_factor
	_add_vehicle_upgrades(holder, id, scaled_size, yaw_deg)
	return holder


# --------------------------------------------------------------------------
# Bespoke Hero Turbo Racing Shopping Cart (front = -Z, rear = +Z, ground y = 0)


static func _mat(color: Color, roughness: float = 0.42, metallic: float = 0.0,
		clearcoat: float = 0.0, emission: Color = Color(0, 0, 0, 0),
		emission_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if clearcoat > 0.01:
		m.clearcoat_enabled = true
		m.clearcoat = clearcoat
		m.clearcoat_roughness = 0.14
	if emission_energy > 0.01:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	return m


static func _box_mesh(size: Vector3) -> BoxMesh:
	## One BoxMesh per distinct size, shared by every kart. 0.5 mm quantisation
	## keeps the cache small without any visible change to the silhouette.
	var key := Vector3(snappedf(size.x, 0.0005), snappedf(size.y, 0.0005),
		snappedf(size.z, 0.0005))
	var cached: Variant = _box_cache.get(key)
	if cached != null:
		return cached as BoxMesh
	var bm := BoxMesh.new()
	bm.size = key
	_box_cache[key] = bm
	return bm


static func _cyl_mesh(top_r: float, bot_r: float, height: float,
		segs: int) -> CylinderMesh:
	## Same sharing strategy for cylinders: exhausts, collars, housings and
	## wheels all collapse onto a handful of buffers across the whole grid.
	var key := Vector4(snappedf(top_r, 0.0005), snappedf(bot_r, 0.0005),
		snappedf(height, 0.001), float(segs))
	var cached: Variant = _cyl_cache.get(key)
	if cached != null:
		return cached as CylinderMesh
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = height
	cm.radial_segments = segs
	cm.rings = 1
	_cyl_cache[key] = cm
	return cm


static func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material,
		rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _box_mesh(size)
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	if minf(size.x, minf(size.y, size.z)) < 0.026:
		# Flat decals, checkers, pennants and thin trim are thinner than the
		# 10 mm ink hull, so they opt out instead of turning into ink blobs.
		mi.set_meta("outline_skip", true)
	parent.add_child(mi)
	return mi


static func _add_cyl(parent: Node3D, top_r: float, bot_r: float, height: float,
		pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO,
		segs: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _cyl_mesh(top_r, bot_r, height, segs)
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func _add_ring(parent: Node3D, inner_r: float, outer_r: float,
		pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO,
		ring_segments: int = 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 18
	tm.ring_segments = ring_segments
	mi.mesh = tm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func _add_led(parent: Node3D, size: Vector3, pos: Vector3, mat: Material,
		rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	## Tiny emissive light, kept out of the shadow pass.
	var mi := _add_box(parent, size, pos, mat, rot_deg)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _add_strut(parent: Node3D, a: Vector3, b: Vector3, radius: float,
		mat: Material, segs: int = 10) -> MeshInstance3D:
	var diff: Vector3 = b - a
	var length: float = diff.length()
	if length < 0.002:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = _cyl_mesh(radius, radius, length, segs)
	mi.material_override = mat
	mi.position = (a + b) * 0.5
	var up: Vector3 = diff.normalized()
	var ref: Vector3 = Vector3.RIGHT if absf(up.y) > 0.96 else Vector3.UP
	var x_axis: Vector3 = ref.cross(up).normalized()
	var z_axis: Vector3 = x_axis.cross(up).normalized()
	mi.basis = Basis(x_axis, up, z_axis)
	if radius < 0.015:
		# Wire-lattice / antenna struts stay crisp: skip the ink outline.
		mi.set_meta("outline_skip", true)
	parent.add_child(mi)
	return mi


static func _build_hero_shopping_cart(holder: Node3D, entry: Dictionary) -> void:
	var target_len: float = float(entry.get("length", 1.8))
	var scale_k: float = target_len / 1.80
	var root := Node3D.new()
	root.name = "HeroShoppingCart"
	root.scale = Vector3.ONE * scale_k
	holder.add_child(root)

	var rig := _VehicleLiveRig.new()
	rig.name = "LiveRig"
	root.add_child(rig)
	holder.set_meta("live_rig", rig)

	# Palette matching our new app icon & paddock key art.
	var mat_chrome := _mat(Color("eef3fb"), 0.16, 0.88, 0.40)
	var mat_steel := _mat(Color("b6c2d6"), 0.28, 0.78)
	var mat_carbon := _mat(Color("1c2030"), 0.34, 0.25, 0.35)
	var mat_red := _mat(Color("e6323c"), 0.24, 0.12, 0.70)
	var mat_gold := _mat(Color("ffbe26"), 0.22, 0.82, 0.45)
	var mat_cyan := _mat(Color("22d6ff"), 0.20, 0.35, 0.65)
	var mat_tire := _mat(Color("1a1b26"), 0.86, 0.04)
	var mat_caliper := _mat(Color("ff2e44"), 0.30, 0.20)
	var mat_headlight := _mat(Color("fff9df"), 0.12, 0.0, 0.0, Color("fff2b8"), 3.2)
	var mat_taillight := _mat(Color("ff2a3c"), 0.18, 0.0, 0.0, Color("ff1f38"), 2.6)
	var mat_jet_glow := _mat(Color("7ff2ff"), 0.10, 0.0, 0.0, Color("2be4ff"), 2.6)
	var mat_plasma := _mat(Color("9ff8ff"), 0.10, 0.0, 0.0, Color("22dcff"), 2.2)
	rig.track_light(rig.thruster_mats, mat_jet_glow)
	rig.track_light(rig.headlight_mats, mat_headlight)
	rig.track_light(rig.taillight_mats, mat_taillight)
	rig.track_light(rig.accent_mats, mat_plasma)

	# ---- 1. Four Oversized Racing Slick Wheels (touching y = 0) ----
	var wheel_specs: Array[Array] = [
		[-0.44, 0.21, -0.58, 0.21, 0.18], # Front-left
		[ 0.44, 0.21, -0.58, 0.21, 0.18], # Front-right
		[-0.48, 0.25,  0.54, 0.25, 0.23], # Rear-left (chunkier slicks!)
		[ 0.48, 0.25,  0.54, 0.25, 0.23], # Rear-right
	]
	for w: Array in wheel_specs:
		var wx: float = float(w[0])
		var wy: float = float(w[1])
		var wz: float = float(w[2])
		var wr: float = float(w[3])
		var ww: float = float(w[4])
		var side_sign: float = signf(wx)
		# Rubber slick tire. Named so the ink hull skips it: the tread already
		# touches y = 0 and a 10 mm outward hull would clip the ground.
		var tire := _add_cyl(root, wr, wr, ww, Vector3(wx, wy, wz), mat_tire, Vector3(0, 0, 90), 20)
		tire.name = "WheelTire"
		# Deep-dish gold rim barrel
		_add_cyl(root, wr * 0.64, wr * 0.64, ww + 0.015, Vector3(wx, wy, wz), mat_gold, Vector3(0, 0, 90), 16)
		# Dark inner dish + chrome center lug
		_add_cyl(root, wr * 0.42, wr * 0.42, ww + 0.025, Vector3(wx, wy, wz), mat_carbon, Vector3(0, 0, 90), 12)
		_add_cyl(root, wr * 0.18, wr * 0.18, ww + 0.042, Vector3(wx, wy, wz), mat_chrome, Vector3(0, 0, 90), 10)
		# Red racing brake caliper peeking on inside upper hub
		_add_box(root, Vector3(0.05, wr * 0.46, wr * 0.42),
			Vector3(wx - side_sign * (ww * 0.36), wy + wr * 0.26, wz - 0.03), mat_caliper)
		# Heavy chrome caster/suspension fork joining wheel to chassis
		_add_strut(root, Vector3(wx - side_sign * 0.04, wy + 0.02, wz),
			Vector3(wx * 0.80, 0.42, wz * 0.94), 0.030, mat_steel, 10)

	# ---- 2. Tubular Chrome Lower Chassis & Front Aero Splitter ----
	# Twin lower side rails sweeping back and rising into rear frame
	for sx: float in [-1.0, 1.0]:
		_add_strut(root, Vector3(sx * 0.36, 0.36, -0.78), Vector3(sx * 0.40, 0.40, 0.68), 0.032, mat_chrome, 12)
		# Rear A-frame uprights from lower rail up to basket & push handle
		_add_strut(root, Vector3(sx * 0.40, 0.40, 0.66), Vector3(sx * 0.44, 1.24, 0.72), 0.030, mat_chrome, 12)
		# Diagonal racing cross-brace
		_add_strut(root, Vector3(sx * 0.38, 0.38, -0.20), Vector3(sx * 0.42, 0.98, 0.66), 0.024, mat_chrome, 10)
		# Front basket support strut
		_add_strut(root, Vector3(sx * 0.36, 0.38, -0.64), Vector3(sx * 0.34, 0.74, -0.76), 0.024, mat_chrome, 10)
	# Cross-axles & lower cargo tray
	_add_strut(root, Vector3(-0.46, 0.21, -0.58), Vector3(0.46, 0.21, -0.58), 0.026, mat_steel, 10)
	_add_strut(root, Vector3(-0.50, 0.25,  0.54), Vector3(0.50, 0.25,  0.54), 0.032, mat_steel, 10)
	_add_box(root, Vector3(0.68, 0.035, 1.26), Vector3(0.0, 0.36, -0.02), mat_carbon)
	# Front carbon aero splitter with yellow-gold lip + glowing LED headlights
	_add_box(root, Vector3(0.96, 0.055, 0.24), Vector3(0.0, 0.26, -0.82), mat_carbon)
	_add_box(root, Vector3(1.00, 0.028, 0.08), Vector3(0.0, 0.24, -0.92), mat_gold)
	for sx: float in [-1.0, 1.0]:
		# Splitter endplate winglets
		_add_box(root, Vector3(0.04, 0.14, 0.26), Vector3(sx * 0.49, 0.31, -0.82), mat_red)
		# Headlight pod + glowing LED lens
		_add_cyl(root, 0.075, 0.082, 0.12, Vector3(sx * 0.30, 0.43, -0.80), mat_carbon, Vector3(90, 0, 0), 12)
		_add_cyl(root, 0.062, 0.062, 0.03, Vector3(sx * 0.30, 0.43, -0.86), mat_headlight, Vector3(90, 0, 0), 12)

	# ---- 3. Tapered Chrome Wire Basket (sloped racing wedge profile) ----
	# Basket corner coordinates: wider/higher at rear (+Z), sleeker/lower at front (-Z)
	var b_fl := Vector3(-0.34, 0.66, -0.78)
	var b_fr := Vector3( 0.34, 0.66, -0.78)
	var b_rl := Vector3(-0.42, 0.72,  0.60)
	var b_rr := Vector3( 0.42, 0.72,  0.60)

	var t_fl := Vector3(-0.39, 1.06, -0.84)
	var t_fr := Vector3( 0.39, 1.06, -0.84)
	var t_rl := Vector3(-0.45, 1.24,  0.64)
	var t_rr := Vector3( 0.45, 1.24,  0.64)

	# Perimeter heavy chrome rails (top + bottom + 4 corner ribs)
	for seg: Array in [
		[t_fl, t_fr], [t_rl, t_rr], [t_fl, t_rl], [t_fr, t_rr],
		[b_fl, b_fr], [b_rl, b_rr], [b_fl, b_rl], [b_fr, b_rr],
		[b_fl, t_fl], [b_fr, t_fr], [b_rl, t_rl], [b_rr, t_rr],
	]:
		_add_strut(root, seg[0] as Vector3, seg[1] as Vector3, 0.022, mat_chrome, 10)

	# Side horizontal wire rails (3 rows) + vertical wire ribs (6 columns per side)
	for row in range(1, 4):
		var ty: float = float(row) / 4.0
		_add_strut(root, b_fl.lerp(t_fl, ty), b_rl.lerp(t_rl, ty), 0.011, mat_steel, 6)
		_add_strut(root, b_fr.lerp(t_fr, ty), b_rr.lerp(t_rr, ty), 0.011, mat_steel, 6)
		_add_strut(root, b_fl.lerp(t_fl, ty), b_fr.lerp(t_fr, ty), 0.011, mat_steel, 6)
		_add_strut(root, b_rl.lerp(t_rl, ty), b_rr.lerp(t_rr, ty), 0.011, mat_steel, 6)
	for col in range(1, 6):
		var tz: float = float(col) / 6.0
		_add_strut(root, b_fl.lerp(b_rl, tz), t_fl.lerp(t_rl, tz), 0.010, mat_steel, 6)
		_add_strut(root, b_fr.lerp(b_rr, tz), t_fr.lerp(t_rr, tz), 0.010, mat_steel, 6)
		# Floor lattice bars
		_add_strut(root, b_fl.lerp(b_rl, tz), b_fr.lerp(b_rr, tz), 0.011, mat_steel, 6)
	for fcol in range(1, 4):
		var tx: float = float(fcol) / 4.0
		_add_strut(root, b_fl.lerp(b_fr, tx), t_fl.lerp(t_fr, tx), 0.010, mat_steel, 6)
		_add_strut(root, b_fl.lerp(b_fr, tx), b_rl.lerp(b_rr, tx), 0.010, mat_steel, 6)

	# Red racing nose bumper guards & sporty side number plates
	for sx: float in [-1.0, 1.0]:
		_add_box(root, Vector3(0.08, 0.14, 0.11), Vector3(sx * 0.39, 1.05, -0.84), mat_red)
		_add_box(root, Vector3(0.03, 0.16, 0.44), Vector3(sx * 0.435, 0.96, -0.14), mat_red, Vector3(6.0, 0.0, 0.0))
		_add_box(root, Vector3(0.036, 0.07, 0.36), Vector3(sx * 0.438, 0.96, -0.14), mat_gold, Vector3(6.0, 0.0, 0.0))

	# Red foldable racing bucket / child seat flap inside rear of basket
	_add_box(root, Vector3(0.76, 0.045, 0.28), Vector3(0.0, 0.95, 0.40), mat_red, Vector3(14.0, 0.0, 0.0))
	_add_box(root, Vector3(0.76, 0.24, 0.045), Vector3(0.0, 1.08, 0.26), mat_red, Vector3(-16.0, 0.0, 0.0))

	# ---- 4. Chunky Red Padded Racing Push Handle ----
	var h_left := Vector3(-0.46, 1.32, 0.78)
	var h_right := Vector3(0.46, 1.32, 0.78)
	_add_strut(root, t_rl, h_left, 0.026, mat_chrome, 10)
	_add_strut(root, t_rr, h_right, 0.026, mat_chrome, 10)
	_add_cyl(root, 0.042, 0.042, 0.94, Vector3(0.0, 1.32, 0.78), mat_red, Vector3(0, 0, 90), 14)
	for sx: float in [-1.0, 1.0]:
		_add_cyl(root, 0.048, 0.048, 0.07, Vector3(sx * 0.47, 1.32, 0.78), mat_gold, Vector3(0, 0, 90), 12)

	# ---- 5. Twin Cyan & Gold Rear Nitro Turbo Thrusters (100% coaxial!) ----
	var nozzle_tips: Array[Vector3] = []
	for sx: float in [-1.0, 1.0]:
		var tx: float = sx * 0.24
		var ty: float = 0.57
		var tz: float = 0.62
		var thruster := Node3D.new()
		thruster.name = "TurboThrusterL" if sx < 0.0 else "TurboThrusterR"
		thruster.position = Vector3(tx, ty, tz)
		# Local +Y points straight aft (+Z) with a slight 6 deg upward racing kick.
		thruster.rotation_degrees = Vector3(84.0, 0.0, 0.0)
		root.add_child(thruster)
		# Main electric-cyan turbo cylinder
		_add_cyl(thruster, 0.122, 0.116, 0.46, Vector3(0.0, 0.0, 0.0), mat_cyan, Vector3.ZERO, 16)
		# Front intake cap
		_add_cyl(thruster, 0.110, 0.070, 0.07, Vector3(0.0, -0.25, 0.0), mat_carbon, Vector3.ZERO, 14)
		# Brushed gold mounting collars
		_add_cyl(thruster, 0.136, 0.136, 0.055, Vector3(0.0, -0.12, 0.0), mat_gold, Vector3.ZERO, 16)
		_add_cyl(thruster, 0.136, 0.136, 0.055, Vector3(0.0,  0.12, 0.0), mat_gold, Vector3.ZERO, 16)
		# Dark cone exhaust bell + glowing cyan plasma core coaxially aligned along +Y
		_add_cyl(thruster, 0.138, 0.108, 0.15, Vector3(0.0,  0.29, 0.0), mat_carbon, Vector3.ZERO, 16)
		_add_cyl(thruster, 0.072, 0.095, 0.08, Vector3(0.0,  0.34, 0.0), mat_jet_glow, Vector3.ZERO, 14)
		# Glowing cyan plasma intake ring + spinning turbine core node
		_add_ring(thruster, 0.052, 0.096, Vector3(0.0, -0.30, 0.0), mat_plasma, Vector3.ZERO, 12)
		var fan := Node3D.new()
		fan.name = "TurbineCoreL" if sx < 0.0 else "TurbineCoreR"
		fan.position = Vector3(0.0, -0.18, 0.0)
		thruster.add_child(fan)
		for blade: int in range(3):
			var ang: float = TAU * float(blade) / 3.0
			var blade_mi := _add_box(fan, Vector3(0.11, 0.018, 0.04),
				Vector3(cos(ang) * 0.055, 0.0, sin(ang) * 0.055), mat_steel)
			blade_mi.rotation.y = -ang
		fan.set_meta("spin_axis", Vector3.UP)
		fan.set_meta("spin_speed", 10.0)
		rig.spinning_parts.append(fan)
		# Mounting bracket strut locking thruster cleanly to rear chassis frame
		_add_strut(root, Vector3(tx, ty + 0.02, tz - 0.10),
			Vector3(sx * 0.40, 0.50, 0.66), 0.024, mat_steel, 8)
		# Record exact exhaust mouth world-offset in holder space for boost flames
		var tip_local: Vector3 = (thruster.transform * Vector3(0.0, 0.37, 0.0)) * scale_k
		nozzle_tips.append(tip_local)
	holder.set_meta("exhaust_nozzles", nozzle_tips)
	# Rear crimson LED brake light strip between the thrusters
	_add_box(root, Vector3(0.56, 0.055, 0.05), Vector3(0.0, 0.78, 0.65), mat_taillight)

	# ---- 6. Rear Carbon GT Wing Spoiler ----
	for sx: float in [-1.0, 1.0]:
		_add_box(root, Vector3(0.032, 0.24, 0.10), Vector3(sx * 0.26, 1.38, 0.68), mat_gold, Vector3(-16.0, 0.0, 0.0))
	_add_box(root, Vector3(1.00, 0.042, 0.24), Vector3(0.0, 1.49, 0.72), mat_carbon, Vector3(10.0, 0.0, 0.0))
	_add_box(root, Vector3(0.98, 0.018, 0.07), Vector3(0.0, 1.515, 0.80), mat_gold, Vector3(10.0, 0.0, 0.0))
	for sx: float in [-1.0, 1.0]:
		_add_box(root, Vector3(0.034, 0.19, 0.30), Vector3(sx * 0.51, 1.48, 0.72), mat_red)

	# ---- 7. Swaying SlopMart Racing Pennant Flag ----
	_add_strut(root, Vector3(0.45, 1.24, 0.64), Vector3(0.48, 1.72, 0.70), 0.013, mat_chrome, 8)
	var flag_pivot := Node3D.new()
	flag_pivot.position = Vector3(0.48, 1.66, 0.70)
	root.add_child(flag_pivot)
	_add_box(flag_pivot, Vector3(0.016, 0.14, 0.24), Vector3(0.0, 0.0, 0.12), mat_gold)
	_add_box(flag_pivot, Vector3(0.020, 0.06, 0.12), Vector3(0.0, 0.03, 0.07), mat_red)
	_add_box(flag_pivot, Vector3(0.020, 0.06, 0.12), Vector3(0.0, -0.03, 0.18), mat_carbon)
	rig.flag_pivot = flag_pivot

	# Comic-arcade ink outline across the big silhouette pieces (wires skipped).
	_add_outline(root, scale_k)


# --------------------------------------------------------------------------
# Bolt-on upgrades & glossy automotive finish for Kenney road & race vehicles


static func _add_exhaust_pipe(parent: Node3D, pos: Vector3, length: float,
		radius: float, mat: Material) -> MeshInstance3D:
	## Chrome tip pointing aft along +Z. The barrel is pushed into the rear
	## bumper/valance so only the mouth shows and boost flames leave real metal.
	return _add_cyl(parent, radius, radius, length, pos, mat, Vector3(90.0, 0.0, 0.0), 12)


static func _add_vehicle_upgrades(holder: Node3D, id: String,
		scaled_size: Vector3, yaw_deg: float) -> void:
	## Bolt ONE to THREE signature pieces onto a GLB chassis, in normalised
	## front=-Z space (undone holder yaw so coordinates never flip).
	##
	## Every anchor is a measured surface and every piece is embedded 2-4 cm
	## into real bodywork. The Kenney kits already paint their own headlights,
	## taillights and role hardware, so this function adds NO lens boxes and
	## never stacks a second spoiler / roof sign / lightbar / push-bumper on top.
	var kit := Node3D.new()
	kit.name = "UpgradeKit"
	kit.rotation.y = deg_to_rad(-yaw_deg)
	holder.add_child(kit)

	var rig := _VehicleLiveRig.new()
	rig.name = "LiveRig"
	kit.add_child(rig)
	holder.set_meta("live_rig", rig)

	# One clean kit palette; each chassis picks the two or three it needs.
	var mat_chrome := _mat(Color("e8eef8"), 0.16, 0.90, 0.40)
	var mat_carbon := _mat(Color("171a26"), 0.30, 0.30, 0.40)
	var mat_gold := _mat(Color("ffbe26"), 0.20, 0.84, 0.45)
	var mat_cyan_glow := _mat(Color("9ff8ff"), 0.10, 0.0, 0.0, Color("22dcff"), 2.4)
	var mat_red_glow := _mat(Color("ff3b4a"), 0.14, 0.0, 0.0, Color("f2384c"), 2.2)
	var mat_taxi_glow := _mat(Color("ffe08a"), 0.12, 0.0, 0.0, Color("ffcc33"), 2.5)

	var half_w: float = maxf(scaled_size.x * 0.5, 0.45)
	var half_l: float = maxf(scaled_size.z * 0.5, 0.90)
	var exhaust_tips: Array[Vector3] = []

	var key: String = "race_car" if id.begins_with("race_car") else id
	match key:
		"sedan":
			# 1. Carbon chin splitter slid under the front bumper (face z=-1.35,
			#    hw=0.42, bottom y=0.16): the 0.84 m plate sits inside the
			#    painted bumper width with its lip buried in the valance.
			_add_box(kit, Vector3(0.84, 0.045, 0.26), Vector3(0.0, 0.175, -1.24), mat_carbon)
			# 2. Ducktail lip embedded 3 cm into the real trunk deck (y=0.74).
			_add_box(kit, Vector3(0.82, 0.06, 0.16), Vector3(0.0, 0.73, 1.22),
				mat_carbon, Vector3(16.0, 0.0, 0.0))
			# 3. Twin chrome tips flush through the rear valance.
			for sx: float in [-1.0, 1.0]:
				_add_exhaust_pipe(kit, Vector3(sx * 0.26, 0.20, 1.29), 0.16, 0.050, mat_chrome)
				exhaust_tips.append(Vector3(sx * 0.26, 0.20, 1.38))
		"sports":
			# 1. Carbon aero splitter with a thin gold leading lip, tucked flush
			#    under the front bumper. The GLB already models its own rear
			#    `spoiler` node, so the tail is left completely clean.
			_add_box(kit, Vector3(0.88, 0.045, 0.28), Vector3(0.0, 0.17, -1.24), mat_carbon)
			_add_box(kit, Vector3(0.88, 0.022, 0.06), Vector3(0.0, 0.155, -1.36), mat_gold)
			# 2. Quad chrome tips sunk into the lower rear bumper.
			for sx: float in [-1.0, 1.0]:
				for dx: float in [0.16, 0.28]:
					_add_exhaust_pipe(kit, Vector3(sx * dx, 0.20, 1.28), 0.18, 0.040, mat_chrome)
				exhaust_tips.append(Vector3(sx * 0.22, 0.20, 1.38))
		"taxi":
			# 1. Warm-amber glow insert seated flush inside the modeled roof
			#    sign (z=-0.07..+0.42, y=1.28..1.47). No second sign, no antenna.
			_add_led(kit, Vector3(0.16, 0.10, 0.34), Vector3(0.0, 1.37, 0.17), mat_taxi_glow)
			rig.track_light(rig.accent_mats, mat_taxi_glow)
			# 2. Twin chrome tips flush through the rear bumper (face z=1.35).
			for sx: float in [-1.0, 1.0]:
				_add_exhaust_pipe(kit, Vector3(sx * 0.25, 0.19, 1.28), 0.16, 0.048, mat_chrome)
				exhaust_tips.append(Vector3(sx * 0.25, 0.19, 1.38))
		"van":
			# 1. Low carbon roof spoiler embedded 3 cm into the flat rear roof
			#    (roof y=1.47, z=-0.74..+1.23): it lies ON the roof, no legs.
			_add_box(kit, Vector3(0.92, 0.07, 0.20), Vector3(0.0, 1.47, 1.14),
				mat_carbon, Vector3(10.0, 0.0, 0.0))
			# 2. Twin chrome tips flush through the rear face (z=1.50).
			for sx: float in [-1.0, 1.0]:
				_add_exhaust_pipe(kit, Vector3(sx * 0.28, 0.20, 1.43), 0.18, 0.050, mat_chrome)
				exhaust_tips.append(Vector3(sx * 0.28, 0.20, 1.53))
		"truck":
			# 1. Twin vertical chrome stacks hugging the cab rear wall (cab back
			#    z=+0.03, hw=0.52): each 5.5 cm barrel laps 2.5 cm into the wall
			#    and rides 14 cm above the 1.50 m cab roof, with two tie-bars
			#    per stack running inboard into the cab skin.
			for sx: float in [-1.0, 1.0]:
				_add_cyl(kit, 0.055, 0.055, 1.14, Vector3(sx * 0.50, 1.07, 0.06),
					mat_chrome, Vector3.ZERO, 14)
				for bar_y: float in [0.70, 1.25]:
					_add_strut(kit, Vector3(sx * 0.42, bar_y, 0.05),
						Vector3(sx * 0.50, bar_y, 0.05), 0.022, mat_chrome, 8)
			# 2. Twin lower rear pipes flush under the cargo bed (face z=1.70).
			for sx: float in [-1.0, 1.0]:
				_add_exhaust_pipe(kit, Vector3(sx * 0.30, 0.22, 1.63), 0.18, 0.048, mat_chrome)
				exhaust_tips.append(Vector3(sx * 0.30, 0.22, 1.73))
		"police":
			# 1. Red/blue strobe pods dropped straight onto the modeled roof
			#    lightbar (z=-0.17..0.00, y=1.05..1.13, hw=0.26). The GLB also
			#    owns the push-bumper, so nothing is double-stacked.
			var mat_p_red := _mat(Color("ff2233"), 0.14, 0.0, 0.0, Color("ff1428"), 3.6)
			var mat_p_blue := _mat(Color("2288ff"), 0.14, 0.0, 0.0, Color("1a7cff"), 0.4)
			_add_led(kit, Vector3(0.22, 0.08, 0.14), Vector3(-0.13, 1.095, -0.085), mat_p_red)
			_add_led(kit, Vector3(0.22, 0.08, 0.14), Vector3(0.13, 1.095, -0.085), mat_p_blue)
			rig.police_red_mat = mat_p_red
			rig.police_blue_mat = mat_p_blue
			# 2. Twin chrome pursuit tips flush through the rear bumper.
			for sx: float in [-1.0, 1.0]:
				_add_exhaust_pipe(kit, Vector3(sx * 0.24, 0.23, 1.28), 0.16, 0.048, mat_chrome)
				exhaust_tips.append(Vector3(sx * 0.24, 0.23, 1.38))
		"race_car":
			# 1. Glowing F1 rain light plus a cyan diffuser bar, embedded in the
			#    lower rear centre (tail z=+1.14) and riding the thruster pulse.
			_add_led(kit, Vector3(0.10, 0.09, 0.06), Vector3(0.0, 0.30, 1.13), mat_red_glow)
			_add_led(kit, Vector3(0.46, 0.04, 0.06), Vector3(0.0, 0.20, 1.13), mat_cyan_glow)
			rig.track_light(rig.thruster_mats, mat_red_glow)
			rig.track_light(rig.thruster_mats, mat_cyan_glow)
			# 2. Twin chrome tips flush into the diffuser (hw=0.43).
			for sx: float in [-1.0, 1.0]:
				_add_exhaust_pipe(kit, Vector3(sx * 0.16, 0.26, 1.09), 0.14, 0.042, mat_chrome)
				exhaust_tips.append(Vector3(sx * 0.16, 0.26, 1.18))
		_:
			# Unknown/future chassis: one flush twin-tip exhaust derived from the
			# measured rear face, so it can never hang in mid-air.
			for sx: float in [-1.0, 1.0]:
				var tip_x: float = sx * minf(0.26, half_w * 0.36)
				_add_exhaust_pipe(kit, Vector3(tip_x, 0.20, half_l - 0.06), 0.16, 0.050, mat_chrome)
				exhaust_tips.append(Vector3(tip_x, 0.20, half_l + 0.03))

	if not exhaust_tips.is_empty():
		holder.set_meta("exhaust_nozzles", exhaust_tips)

	# Comic-arcade ink outline across every bolt-on (emissive lights skipped).
	_add_outline(kit, 1.0)


static func _force_visible_materials(node: Node, apply_clearcoat: bool = false) -> void:
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh != null:
			for surface in mesh_instance.mesh.get_surface_count():
				var material: Material = mesh_instance.get_active_material(surface)
				if material is BaseMaterial3D:
					var opaque := (material as BaseMaterial3D).duplicate() as BaseMaterial3D
					opaque.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
					opaque.albedo_color.a = 1.0
					opaque.cull_mode = BaseMaterial3D.CULL_DISABLED
					opaque.no_depth_test = false
					opaque.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
					var albedo: Color = opaque.albedo_color
					# Drag-and-drop GLBs often bind cockpit glass to a mid-value
					# base colour, so the material name is the second detector:
					# the PRO RACER's raceCarWhite canopy only clears the
					# luminance gate by a hair. Rubber is excluded so tires stay
					# matte instead of turning into glossy indigo glass.
					var source_name: String = material.resource_name.to_lower()
					var named_glass: bool = source_name.contains("glass")
					var is_rubber: bool = source_name.contains("tire") \
						or source_name.contains("tyre") or source_name.contains("rubber") \
						or source_name.contains("wheel")
					if apply_clearcoat and not is_rubber:
						if albedo.get_luminance() < 0.26 or named_glass:
							# Sleek deep-indigo comic glass: crisp, dark and glossy.
							opaque.albedo_color = Color("141d33")
							opaque.roughness = 0.08
							opaque.metallic = 0.0
							opaque.clearcoat_enabled = true
							opaque.clearcoat = 0.90
							opaque.clearcoat_roughness = 0.06
						else:
							# Vibrant toy-like automotive clearcoat. Dull (but
							# coloured) albedos get a small saturation lift so a
							# washed-out GLB paint still reads as fresh livery;
							# neutral greys keep their hue instead of gaining one.
							if albedo.s > 0.06 and albedo.s < 0.55:
								albedo.s = minf(albedo.s + (0.55 - albedo.s) * 0.45, 1.0)
								albedo.v = minf(albedo.v * 1.06, 1.0)
								opaque.albedo_color = albedo
							opaque.clearcoat_enabled = true
							opaque.clearcoat = 0.56
							opaque.clearcoat_roughness = 0.14
							opaque.roughness = clampf(opaque.roughness * 0.80, 0.14, 0.62)
					mesh_instance.set_surface_override_material(surface, opaque)
	for child: Node in node.get_children():
		_force_visible_materials(child, apply_clearcoat)


static func _apply_custom_paint(root: Node, entry: Dictionary) -> void:
	## Applies custom glossy automotive paint to the PRO RACER body surface.
	if not bool(entry.get("custom_paint", false)) and not entry.has("paint_color"):
		return
	var paint_col: Color = Color("e63946")
	var raw_paint: Variant = entry.get("paint_color", null)
	if raw_paint is Color:
		paint_col = raw_paint as Color
	elif raw_paint is String and not (raw_paint as String).is_empty():
		paint_col = Color.from_string(str(raw_paint), paint_col)
	else:
		var gs: Node = Engine.get_main_loop().root.get_node_or_null("GameSettings") if Engine.get_main_loop() is SceneTree else null
		if gs != null and gs.has_method("racer_color_value"):
			paint_col = gs.call("racer_color_value") as Color
		elif entry.get("base_paint", null) is Color:
			paint_col = entry["base_paint"] as Color

	var target_node: String = str(entry.get("paint_node", "body")).to_lower()
	var target_surf: int = int(entry.get("paint_surface", 1))
	var paint_mat := StandardMaterial3D.new()
	paint_mat.albedo_color = paint_col
	paint_mat.roughness = 0.20
	paint_mat.metallic = 0.14
	paint_mat.clearcoat_enabled = true
	paint_mat.clearcoat = 0.56
	paint_mat.clearcoat_roughness = 0.14
	paint_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var queue: Array[Node] = [root]
	while not queue.is_empty():
		var n: Node = queue.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null and (target_node == "" or mi.name.to_lower().contains(target_node)):
				if target_surf >= 0 and target_surf < mi.mesh.get_surface_count():
					# Carry the ink outline across the repaint: the paint material
					# is rebuilt from scratch, so without this the hull would be
					# dropped and the body would flatten into the background
					# until the whole kit is rebuilt.
					var prev: Material = mi.get_active_material(target_surf)
					if prev != null:
						paint_mat.next_pass = prev.next_pass
					mi.set_surface_override_material(target_surf, paint_mat)
		for child: Node in n.get_children():
			queue.append(child)


static func repaint(holder: Node3D, entry: Dictionary) -> void:
	## Re-tints an already built vehicle (PRO RACER swatches) in place: no GLB
	## rebuild, no re-import, no outline regeneration.
	if holder == null or not is_instance_valid(holder):
		return
	_apply_custom_paint(holder, entry)


static func _add_fallback_body(holder: Node3D, entry: Dictionary) -> void:
	## A missing/unreadable model must never become an invisible kart. The
	## collider still works, so this fallback gives the player something solid
	## to see and aim at, plus the usual live rig so the garage select
	## animation never trips over a missing rig.
	var body := MeshInstance3D.new()
	body.name = "FallbackBody"
	var box := _box_mesh(Vector3(float(entry.get("width", 1.5)),
		float(entry.get("height", 1.2)), float(entry.get("length", 2.4))))
	body.mesh = box
	var material := StandardMaterial3D.new()
	var stock_paint: Variant = entry.get("base_paint", null)
	material.albedo_color = stock_paint as Color if stock_paint is Color \
		else Color(0.82, 0.28, 0.22)
	material.roughness = 0.72
	body.material_override = material
	body.position.y = box.size.y * 0.5
	holder.add_child(body)

	var rig := _VehicleLiveRig.new()
	rig.name = "LiveRig"
	holder.add_child(rig)
	holder.set_meta("live_rig", rig)


# --------------------------------------------------------------------------
# Comic-arcade ink outline


static func _is_low_spec_web() -> bool:
	## The Web Low-Spec tier skips the inverted-hull ink outline: the extra pass
	## doubles the primitive count on a target that can barely fill its pixels.
	var loop: MainLoop = Engine.get_main_loop()
	if loop == null or not (loop is SceneTree):
		return false
	var root: Window = (loop as SceneTree).root
	if root == null:
		return false
	var wq: Node = root.get_node_or_null("WebQuality")
	if wq == null:
		return false
	if wq.has_method("is_low_spec"):
		return bool(wq.call("is_low_spec"))
	return bool(wq.get("_low_tier"))


static func _outline_material(thickness: float) -> ShaderMaterial:
	## Cache one outline material per quantized thickness so a whole vehicle
	## reuses the same ShaderMaterial instead of allocating one per surface.
	var key: float = snappedf(thickness, 0.0005)
	if _outline_cache.has(key):
		return _outline_cache[key] as ShaderMaterial
	var outline := ShaderMaterial.new()
	outline.shader = OUTLINE_SHADER
	outline.set_shader_parameter("thickness", thickness)
	outline.set_shader_parameter("outline_color", OUTLINE_COLOR)
	_outline_cache[key] = outline
	return outline


static func _add_outline(node: Node, scale_factor: float) -> void:
	## Inverted-hull ink line around a vehicle body. This is the 3D version of
	## the crisp navy outline the menus and AI art already use, and it is what
	## stops the photo-textured models from looking pasted onto the flat UI.
	## The shader displaces along NORMAL in local mesh space BEFORE the parent
	## scale applies, so the thickness is divided by that scale (with a floor)
	## to keep the world-space ink line identical on every import scale.
	## The WebQuality probe is a node lookup, so it runs ONCE per vehicle here
	## instead of once per mesh. The outline ShaderMaterial and the per-vehicle
	## original -> outlined copy cache are hoisted out of the recursion for the
	## same reason: a whole kart reuses one or two ink materials.
	if _is_low_spec_web():
		return
	var outline_mat: ShaderMaterial = _outline_material(
		OUTLINE_WORLD_THICKNESS / maxf(scale_factor, 0.25))
	var outlined_override_cache: Dictionary = {}
	_add_outline_recursive(node, outline_mat, outlined_override_cache)


static func _add_outline_recursive(node: Node, outline_mat: ShaderMaterial,
		override_cache: Dictionary) -> void:
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		var lname: String = mesh_instance.name.to_lower()
		var skip_ink: bool = mesh_instance.has_meta("outline_skip") or mesh_instance.mesh == null
		if lname.contains("wheel") or lname.contains("tire"):
			# The tread already touches y = 0, so a 10 mm outward hull would dig
			# into curbs and ramps instead of drawing an ink line.
			skip_ink = true
		if not skip_ink:
			if mesh_instance.material_override != null:
				# Primitive bolt-ons (box / cylinder / torus) draw through
				# `material_override`, and setting a surface override on top of
				# it makes the Forward Mobile renderer log `Parameter material
				# is null.` while the override wins the draw and hides the ink
				# hull. Replace the override with an outlined copy instead of
				# stacking a second override on it.
				var mo: Material = mesh_instance.material_override
				if mo is BaseMaterial3D and (mo as BaseMaterial3D).emission_enabled:
					# Emissive lights stay clean and un-inked.
					pass
				else:
					var outlined: Material = override_cache.get(mo) as Material
					if outlined == null:
						outlined = mo.duplicate() as Material
						if outlined != null:
							outlined.next_pass = outline_mat
							override_cache[mo] = outlined
					if outlined != null:
						mesh_instance.material_override = outlined
			else:
				# GLB meshes share their materials, so only the surfaces that
				# still point at the shared resource need a private copy.
				for surface in mesh_instance.mesh.get_surface_count():
					var material: Material = mesh_instance.get_active_material(surface)
					if material == null:
						continue
					if material is BaseMaterial3D and (material as BaseMaterial3D).emission_enabled:
						continue
					var copy: Material = material
					if mesh_instance.get_surface_override_material(surface) == null:
						copy = material.duplicate() as Material
					if copy == null:
						continue
					copy.next_pass = outline_mat
					mesh_instance.set_surface_override_material(surface, copy)
	for child: Node in node.get_children():
		_add_outline_recursive(child, outline_mat, override_cache)


static func _measure(node: Node, xform: Transform3D, acc: Array) -> void:
	var local: Transform3D = xform
	if node is Node3D:
		local = xform * (node as Node3D).transform
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh != null:
			var box: AABB = local * mesh_instance.mesh.get_aabb()
			if acc.is_empty():
				acc.append(box)
			else:
				acc[0] = (acc[0] as AABB).merge(box)
	for child in node.get_children():
		_measure(child, local, acc)


static func engine_audio_profile(entry: Dictionary) -> Dictionary:
	## Per-livery identity for the shared racing loop (no new assets). Pitch
	## and span come from the catalog; cutoff is the low-pass brightness that
	## keeps each kit distinct on the same sports_loop.wav: green rumbles low,
	## red sits in the middle, orange bites brighter, white screams on top.
	var cutoff: float = float(entry.get("loop_filter_cutoff", 0.0))
	if cutoff <= 0.0:
		match str(entry.get("id", "")):
			"race_car":
				cutoff = 5800.0
			"race_car_red":
				cutoff = 5200.0
			"race_car_green":
				cutoff = 3800.0
			"race_car_orange":
				cutoff = 6500.0
			"race_car_white":
				cutoff = 7800.0
			_:
				cutoff = 5200.0
	return {
		"pitch": float(entry.get("loop_pitch", 1.0)),
		"span": float(entry.get("loop_pitch_span", 0.9)),
		"cutoff": cutoff,
	}
