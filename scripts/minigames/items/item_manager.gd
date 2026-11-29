extends Node3D
## Unified Mystery Box & Racing Ability Manager for ALL Cart Slop GP circuits
## and racing modes (Solo, AI, Multiplayer, Server Race).
##
## Responsibilities:
##   * Places custom animated 3D Mystery Box rows across every circuit spline
##     (including bonus risk-reward boxes on Skywalk / River-Ford split routes).
##   * Runs placement-weighted comeback item rolls so last place ALWAYS has a
##     real fighting chance to win regardless of vehicle class (12 s ULTRA BOOST!).
##   * Drives the animated Item Roulette HUD, 12 s Hyper Overdrive timer bar,
##     comic speed-lines, audio chimes, and combat banners.
##   * Simulates all 5 abilities (Ultra Boost, Mega Shockwave, Slop Trap x2,
##     Slop Seeker homing rocket, Triple Turbo x3) for the player, AI bots,
##     and multiplayer peers — with ZERO invincibility/immunity!

const ItemDefs := preload("res://scripts/minigames/items/item_defs.gd")
const MysteryBoxPickup := preload("res://scripts/minigames/items/mystery_box_pickup.gd")
const ItemEntities := preload("res://scripts/minigames/items/item_entities.gd")
const ItemHud := preload("res://scripts/minigames/items/item_hud.gd")
const KenneyTiles := preload("res://scripts/minigames/tiles/kenney_tiles.gd")
const UiPalette := preload("res://scripts/ui/ui_palette.gd")

const SFX_TICK: AudioStream = preload("res://assets/audio/sfx/ui/ui_click.wav")
const SFX_LOCK: AudioStream = preload("res://assets/audio/sfx/fun/drift_chime.wav")
const SFX_BOOST_1: AudioStream = preload("res://assets/audio/sfx/boost/boost_ignite.wav")
const SFX_BOOST_2: AudioStream = preload("res://assets/audio/sfx/boost/boost_ignite_2.wav")
const SFX_WHOOSH: AudioStream = preload("res://assets/audio/sfx/boost/boost_whoosh.wav")
const SFX_BLAST: AudioStream = preload("res://assets/audio/sfx/impacts/impact_heavy.ogg")
const SFX_ROCKET_HIT: AudioStream = preload("res://assets/audio/sfx/impacts/impact_heavy_2.ogg")
const SFX_SLOP: AudioStream = preload("res://assets/audio/sfx/impacts/crash_flip.ogg")

const MAX_ACTIVE_TRAPS: int = 24
const TRAP_TRIGGER_RADIUS: float = 2.35
const TRAP_LIFETIME: float = 48.0
const ROCKET_SPEED: float = 64.0
const ROCKET_HIT_RADIUS: float = 2.85
const ROCKET_LIFETIME: float = 7.5
const ROULETTE_DURATION: float = 1.35
const ROULETTE_EARLY_LOCK: float = 0.62
## Cached ULTRA BOOST length; the HUD meter used to hit ItemDefs every tick.
const ULTRA_DURATION: float = 12.0

var _race: Node3D = null
var _spline: RefCounted = null
var _use_grid: bool = false
var _road_half: float = 5.5
var _is_headless: bool = false
var _rng := RandomNumberGenerator.new()

var _hud: Control = null
var _boxes: Array[Node3D] = []
var _traps: Array[Dictionary] = []
var _rockets: Array[Dictionary] = []

# Local player item inventory & roulette state
var _player_item: String = ""
var _player_charges: int = 0
var _roulette_active: bool = false
var _roulette_timer: float = 0.0
var _roulette_pending_id: String = ""
var _roulette_pending_charges: int = 0
var _player_use_cooldown: float = 0.0

# AI bot item slots keyed by cart instance_id
var _bot_items: Dictionary = {}

# Attached visual FX rigs (ultra boost flame aura + spinout stars) keyed by cart instance_id
var _cart_vfx: Dictionary = {}
# Remote peer visual timer overrides keyed by peer_id -> {"ultra": float, "spin": float}
var _remote_vfx_timers: Dictionary = {}
## One-shot teardown latch for the results screen (see `_physics_process`).
var _finished_flush: bool = false

# Reused per-frame kart snapshot: `_snapshot` is cleared and refilled, while
# each cart's dictionary is kept and updated in place. Allocating a fresh array
# plus one dictionary per kart at 60 Hz was pure churn on a full grid.
var _snapshot: Array[Dictionary] = []
var _snapshot_by_cart: Dictionary = {}
var _snapshot_seen: Dictionary = {}


func setup(race: Node3D, spline: RefCounted, overlay_canvas: CanvasLayer) -> void:
	_race = race
	_spline = spline
	_use_grid = bool(race.get("_use_grid"))
	_road_half = float(race.get("_road_half"))
	_is_headless = DisplayServer.get_name() == "headless"
	_rng.seed = int(Time.get_ticks_usec() ^ 0x5A3C91E7)

	_spawn_mystery_box_rows()

	if overlay_canvas != null:
		_hud = ItemHud.new()
		_hud.name = "MysteryItemHUD"
		overlay_canvas.add_child(_hud)
		if _hud.has_signal("roulette_tick"):
			_hud.connect("roulette_tick", _on_roulette_tick)
		if _hud.has_signal("roulette_locked"):
			_hud.connect("roulette_locked", _on_roulette_locked)


func reset_all() -> void:
	_player_item = ""
	_player_charges = 0
	_roulette_active = false
	_roulette_timer = 0.0
	_roulette_pending_id = ""
	_roulette_pending_charges = 0
	_player_use_cooldown = 0.0
	_bot_items.clear()
	_remote_vfx_timers.clear()
	_finished_flush = false

	for box: Node3D in _boxes:
		if is_instance_valid(box) and box.has_method("reset_box"):
			box.call("reset_box")

	for tr: Dictionary in _traps:
		var node: Node3D = tr.get("node") as Node3D
		if is_instance_valid(node):
			node.queue_free()
	_traps.clear()

	for rk: Dictionary in _rockets:
		var node: Node3D = rk.get("node") as Node3D
		if is_instance_valid(node):
			node.queue_free()
	_rockets.clear()

	# Rig nodes are freed with the cache entry so the next tick rebuilds a
	# single aura/stars pair per cart instead of stacking a second copy.
	for cid: Variant in _cart_vfx.keys():
		var rig: Dictionary = _cart_vfx[cid] as Dictionary
		var aura: Node3D = rig.get("aura") as Node3D
		var stars: Node3D = rig.get("stars") as Node3D
		if is_instance_valid(aura):
			aura.visible = false
			aura.queue_free()
		if is_instance_valid(stars):
			stars.visible = false
			stars.queue_free()
	_cart_vfx.clear()

	if _hud != null and _hud.has_method("reset_hud"):
		_hud.call("reset_hud")


# --------------------------------------------------------------------------
# 1. Strategic Mystery Box Row Placement (All 5 Circuits + Split Routes!)
# --------------------------------------------------------------------------


func _spawn_mystery_box_rows() -> void:
	if _spline == null:
		return
	var total: float = maxf(float(_spline.get("total_length")), 100.0)
	var holder := Node3D.new()
	holder.name = "MysteryBoxes"
	add_child(holder)

	# 6 evenly distributed strategic item-box rows around the entire circuit!
	var row_fracs: Array[float] = [0.11, 0.25, 0.40, 0.56, 0.72, 0.87]
	var next_id: int = 0
	for frac: float in row_fracs:
		var s: float = _find_clean_box_s(total * frac, total)
		if s < 0.0:
			continue
		var hw: float = _half_width_at(s)
		var cols: int = 4 if hw >= 7.5 else 3
		var span: float = hw * (0.68 if cols == 4 else 0.60)
		for ci in cols:
			var t: float = float(ci) / float(maxi(cols - 1, 1))
			var lat: float = lerpf(-span, span, t)
			var xf: Transform3D = _surface_xform(s, lat, 0.0)
			_add_box_at(holder, next_id, xf, float(next_id) * 0.65)
			next_id += 1

	# Bonus high-reward Mystery Boxes along Split Routes (Stadium Skywalk Jump & Redwood River-Ford!)
	var splits_var: Variant = _spline.get("split_routes")
	if splits_var is Array:
		for route_var: Variant in splits_var as Array:
			if not (route_var is Dictionary):
				continue
			var route: Dictionary = route_var as Dictionary
			var s_pts: PackedVector3Array = route.get("points", PackedVector3Array()) as PackedVector3Array
			var s_rs: PackedVector3Array = route.get("rights", PackedVector3Array()) as PackedVector3Array
			var s_us: PackedVector3Array = route.get("ups", PackedVector3Array()) as PackedVector3Array
			var s_hws: PackedFloat32Array = route.get("half_widths", PackedFloat32Array()) as PackedFloat32Array
			if s_pts.size() < 12:
				continue
			var mid_idx: int = s_pts.size() / 2
			var p: Vector3 = s_pts[mid_idx]
			var p_next: Vector3 = s_pts[mini(mid_idx + 1, s_pts.size() - 1)]
			var fwd: Vector3 = (p_next - p).normalized()
			var r: Vector3 = s_rs[mid_idx].normalized()
			var u: Vector3 = s_us[mid_idx].normalized()
			var shw: float = s_hws[mid_idx]
			var base_y: float = KenneyTiles.ROAD_SURFACE if _use_grid else 0.04
			var basis := Basis(r, u, -fwd)
			for side: float in [-0.36, 0.36]:
				var bpos: Vector3 = p + r * (shw * side) + u * base_y
				_add_box_at(holder, next_id, Transform3D(basis, bpos), float(next_id) * 0.85)
				next_id += 1


func _add_box_at(holder: Node3D, id: int, xf: Transform3D, phase: float) -> void:
	var box: Node3D = MysteryBoxPickup.new()
	box.name = "MysteryBox_%02d" % id
	box.transform = xf
	holder.add_child(box)
	box.call("setup", id, phase)
	_boxes.append(box)


func _find_clean_box_s(target_s: float, total: float) -> float:
	# Search slightly forward/back if target_s lands inside a chasm gap or start grid
	var offsets: Array[float] = [0.0, 18.0, -18.0, 36.0, -36.0, 54.0, -54.0]
	for off: float in offsets:
		var cand: float = fposmod(target_s + off, total)
		if cand < 52.0 or cand > total - 42.0:
			continue
		if _spline.has_method("is_in_gap"):
			if bool(_spline.call("is_in_gap", cand)) \
					or bool(_spline.call("is_in_gap", cand - 18.0)) \
					or bool(_spline.call("is_in_gap", cand + 18.0)):
				continue
		return cand
	return -1.0


func _half_width_at(s: float) -> float:
	if _spline != null and _spline.has_method("half_width_at"):
		return float(_spline.call("half_width_at", s))
	return _road_half


func _surface_xform(s: float, lateral: float, lift: float = 0.0) -> Transform3D:
	var frame: Dictionary = _spline.call("sample", s)
	var base_y: float = KenneyTiles.ROAD_SURFACE if _use_grid else 0.04
	var fwd: Vector3 = (frame["forward"] as Vector3).normalized()
	var right: Vector3 = (frame["right"] as Vector3).normalized()
	var up: Vector3
	if frame.has("up"):
		up = (frame["up"] as Vector3).normalized()
		right = fwd.cross(up).normalized()
	else:
		right.y = 0.0
		right = right.normalized()
		up = right.cross(fwd).normalized()
		if up.y < 0.0:
			up = -up
		right = fwd.cross(up).normalized()
	var pos: Vector3 = (frame["position"] as Vector3) + right * lateral + up * (base_y + lift)
	return Transform3D(Basis(right, up, -fwd), pos)


# --------------------------------------------------------------------------
# 2. Main Physics Tick: Pickups, Roulette, Input, AI Bots, Traps & Seekers
# --------------------------------------------------------------------------


func _physics_process(delta: float) -> void:
	if _race == null or not is_instance_valid(_race) or _spline == null:
		return
	var phase: int = int(_race.get("_phase"))
	if phase == 2: # Phase.FINISHED == 2
		# The result card owns the screen. Flush the boost meter and every
		# aura/star rig exactly once so nothing keeps animating behind it.
		if not _finished_flush:
			_finished_flush = true
			_flush_finished_fx()
		return
	if phase != 1: # Phase.RACING == 1
		return

	var player_cart: CartPlayer = _race.get("_cart") as CartPlayer
	var all_carts: Array[Dictionary] = _collect_all_karts(player_cart)

	_tick_pickups(all_carts)
	_tick_player_roulette_and_input(delta, player_cart, all_carts)
	_tick_ai_bots(delta, all_carts)
	_tick_traps(delta, all_carts)
	_tick_rockets(delta, all_carts)
	_tick_cart_vfx(delta, player_cart, all_carts)


func _flush_finished_fx() -> void:
	## Race over: park the HUD at zero and hide every attached aura/stars rig.
	if _hud != null:
		if _hud.has_method("reset_hud"):
			_hud.call("reset_hud")
		if _hud.has_method("set_ultra_boost"):
			_hud.call("set_ultra_boost", 0.0, ULTRA_DURATION)
	for cid: Variant in _cart_vfx.keys():
		var rig: Dictionary = _cart_vfx[cid] as Dictionary
		var aura: Node3D = rig.get("aura") as Node3D
		var stars: Node3D = rig.get("stars") as Node3D
		if is_instance_valid(aura):
			aura.visible = false
		if is_instance_valid(stars):
			stars.visible = false
	_remote_vfx_timers.clear()


func _collect_all_karts(player_cart: CartPlayer) -> Array[Dictionary]:
	## Builds a unified live snapshot of every kart on track (player, local AI
	## bots, and remote multiplayer ghosts) with live progress & race placement.
	##
	## The array and the per-cart dictionaries are reused: a full grid at 60 Hz
	## used to allocate a new array plus one dictionary per kart every tick.
	var list: Array[Dictionary] = _snapshot
	list.clear()
	var seen: Dictionary = _snapshot_seen
	seen.clear()
	var is_mp: bool = bool(_race.get("_multiplayer"))
	var local_peer: int = multiplayer.get_unique_id() if is_mp and multiplayer.multiplayer_peer != null else 0

	if player_cart != null and is_instance_valid(player_cart):
		_upsert_kart(list, seen, player_cart, "player", local_peer,
			float(_race.get("_unwrapped")),
			Network.color_of(local_peer) if is_mp else UiPalette.YELLOW,
			"YOU")

	var rivals_var: Variant = _race.get("_rivals")
	if rivals_var is Array:
		var r_arr: Array = rivals_var as Array
		for i in r_arr.size():
			var rd: Dictionary = r_arr[i] as Dictionary
			var c: CartPlayer = rd.get("node") as CartPlayer
			if c == null or not is_instance_valid(c):
				continue
			_upsert_kart(list, seen, c,
				"server_bot" if c.remote_mode else "ai", -100 - i,
				float(rd.get("progress", 0.0)),
				rd.get("color", UiPalette.CYAN) as Color,
				str(rd.get("name", "BOT")))

	var remotes_var: Variant = _race.get("_remote_carts")
	var remote_prog: Dictionary = _race.get("_remote_progress") as Dictionary \
		if _race.get("_remote_progress") is Dictionary else {}
	if remotes_var is Dictionary:
		for pid_var: Variant in (remotes_var as Dictionary).keys():
			var pid: int = int(pid_var)
			var c: CartPlayer = (remotes_var as Dictionary)[pid_var] as CartPlayer
			if c == null or not is_instance_valid(c):
				continue
			_upsert_kart(list, seen, c, "remote", pid,
				float(remote_prog.get(pid, 0.0)),
				Network.color_of(pid) if is_mp else UiPalette.PINK,
				Network.name_of(pid) if is_mp else "RIVAL")

	# Drop cached entries for carts that left the field.
	for cid: Variant in _snapshot_by_cart.keys():
		if not seen.has(cid):
			_snapshot_by_cart.erase(cid)

	# Compute live placement (1 = leader) and gap behind leader (m)
	var leader_prog: float = -1e9
	for entry: Dictionary in list:
		leader_prog = maxf(leader_prog, float(entry["progress"]))
	for entry: Dictionary in list:
		var prog: float = float(entry["progress"])
		var place: int = 1
		for other: Dictionary in list:
			if float(other["progress"]) > prog + 0.05:
				place += 1
		entry["place"] = place
		entry["field_size"] = maxi(list.size(), 1)
		entry["gap_m"] = maxf(leader_prog - prog, 0.0)
	return list


func _upsert_kart(list: Array[Dictionary], seen: Dictionary, cart: CartPlayer,
		kind: String, peer_id: int, progress: float, color: Color,
		display_name: String) -> void:
	## Update (or create, once) the cached snapshot entry for one kart.
	var cid: int = cart.get_instance_id()
	var entry: Dictionary
	if _snapshot_by_cart.has(cid):
		entry = _snapshot_by_cart[cid] as Dictionary
	else:
		entry = {
			"cart": cart,
			"kind": kind,
			"peer_id": peer_id,
			"progress": progress,
			"color": color,
			"name": display_name,
			"place": 1,
			"field_size": 1,
			"gap_m": 0.0,
		}
		_snapshot_by_cart[cid] = entry
	entry["cart"] = cart
	entry["kind"] = kind
	entry["peer_id"] = peer_id
	entry["progress"] = progress
	entry["color"] = color
	entry["name"] = display_name
	if not seen.has(cid):
		list.append(entry)
	seen[cid] = true


func _tick_pickups(all_carts: Array[Dictionary]) -> void:
	var rad_sq: float = MysteryBoxPickup.PICKUP_RADIUS * MysteryBoxPickup.PICKUP_RADIUS
	for box: Node3D in _boxes:
		if not is_instance_valid(box) or not bool(box.get("available")):
			continue
		var bpos: Vector3 = box.global_position + Vector3.UP * 1.15
		for entry: Dictionary in all_carts:
			var cart: CartPlayer = entry["cart"] as CartPlayer
			if cart.race_finished:
				continue
			var d_sq: float = cart.global_position.distance_squared_to(bpos)
			if d_sq > rad_sq * 1.35:
				continue
			var kind: String = str(entry["kind"])
			if kind == "player":
				# Only consume the box when the pickup can actually be used:
				# destroying it while the player already holds an item or is
				# mid-roulette silently wasted every box on the track.
				if _player_item == "" and not _roulette_active:
					box.call("trigger_pickup")
					_play_sfx(SFX_LOCK, -10.0, 1.25)
					_broadcast_event("box_pickup", {"box_id": int(box.get("box_id"))})
					var rolled: String = ItemDefs.roll_item_for(
						int(entry["place"]), int(entry["field_size"]),
						float(entry["gap_m"]), _rng)
					var def: Dictionary = ItemDefs.get_def(rolled)
					var charges: int = int(def.get("charges", 1))
					_roulette_active = true
					_roulette_timer = 0.0
					_roulette_pending_id = rolled
					_roulette_pending_charges = charges
					if _hud != null and _hud.has_method("start_roulette"):
						_hud.call("start_roulette", rolled, charges, ROULETTE_DURATION)
				break
			elif kind == "ai":
				var cid: int = cart.get_instance_id()
				if not _bot_items.has(cid):
					box.call("trigger_pickup")
					_broadcast_event("box_pickup", {"box_id": int(box.get("box_id"))})
					var rolled_ai: String = ItemDefs.roll_item_for(
						int(entry["place"]), int(entry["field_size"]),
						float(entry["gap_m"]), _rng)
					var def_ai: Dictionary = ItemDefs.get_def(rolled_ai)
					_bot_items[cid] = {
						"item": rolled_ai,
						"charges": int(def_ai.get("charges", 1)),
						"delay": _rng.randf_range(1.1, 3.0),
						"held": 0.0,
					}
				break


func _tick_player_roulette_and_input(delta: float, player_cart: CartPlayer,
		all_carts: Array[Dictionary]) -> void:
	_player_use_cooldown = maxf(_player_use_cooldown - delta, 0.0)

	# Drive 12-second ULTRA BOOST HUD meter & radial speed-lines
	if player_cart != null and _hud != null and _hud.has_method("set_ultra_boost"):
		var rem: float = player_cart.item_ultra_boost_timer
		_hud.call("set_ultra_boost", rem, ULTRA_DURATION)

	if _roulette_active:
		_roulette_timer += delta
		# Allow eager players to tap Use Item after 0.62 s to snap-lock the
		# roulette early - but never while the input is locked (countdown,
		# pause, disconnect) or a staged input could lock it by accident!
		if _roulette_timer >= ROULETTE_EARLY_LOCK and not Network.input_locked \
				and Input.is_action_just_pressed("use_item"):
			_finish_player_roulette()
		elif _roulette_timer >= ROULETTE_DURATION + 0.05:
			_finish_player_roulette()
		return

	if player_cart == null or _player_item == "" or _player_charges <= 0:
		return
	if _player_use_cooldown > 0.0:
		return
	if Network.input_locked or (get_tree() != null and get_tree().paused):
		return
	if Input.is_action_just_pressed("use_item"):
		var player_entry: Dictionary = _entry_for_cart(player_cart, all_carts)
		_fire_item(player_entry, _player_item, all_carts)
		_player_charges -= 1
		_player_use_cooldown = 0.28
		# Inventory bookkeeping must not depend on a HUD: headless builds and
		# the no-HUD overlay path would otherwise keep a spent item forever.
		if _player_charges <= 0:
			_player_item = ""
			_player_charges = 0
		if _hud != null:
			if _hud.has_method("flash_use"):
				_hud.call("flash_use")
			if _hud.has_method("set_item"):
				_hud.call("set_item", _player_item, _player_charges)


func _finish_player_roulette() -> void:
	if not _roulette_active:
		return
	_roulette_active = false
	_player_item = _roulette_pending_id
	_player_charges = _roulette_pending_charges
	_roulette_pending_id = ""
	_roulette_pending_charges = 0
	if _hud != null and _hud.has_method("set_item"):
		_hud.call("set_item", _player_item, _player_charges)


func _on_roulette_tick(pitch: float) -> void:
	_play_sfx(SFX_TICK, -14.0, pitch)


func _on_roulette_locked(item_id: String) -> void:
	_play_sfx(SFX_LOCK, -8.0, 1.15 if item_id == ItemDefs.ID_ULTRA_BOOST else 1.0)
	_finish_player_roulette()


func _tick_ai_bots(delta: float, all_carts: Array[Dictionary]) -> void:
	for entry: Dictionary in all_carts:
		if str(entry["kind"]) != "ai":
			continue
		var cart: CartPlayer = entry["cart"] as CartPlayer
		var cid: int = cart.get_instance_id()
		if not _bot_items.has(cid):
			continue
		var slot: Dictionary = _bot_items[cid] as Dictionary
		var item_id: String = str(slot["item"])
		slot["delay"] = float(slot["delay"]) - delta
		slot["held"] = float(slot.get("held", 0.0)) + delta
		var should_fire: bool = float(slot["delay"]) <= 0.0

		# Smart opportunistic triggers for bots!
		if item_id == ItemDefs.ID_SHOCKWAVE:
			# Use the real 26 m blast radius; a shorter probe wasted charges.
			var nearby: int = _count_karts_in_radius(cart, all_carts, 26.0)
			if nearby >= 1 and float(slot["delay"]) < 1.8:
				should_fire = true
		elif item_id == ItemDefs.ID_SLOP_TRAP:
			# Hold the trap until a rival is in range (3-18 m behind), then drop
			# it there; never sit on one for more than 5.5 s.
			should_fire = float(slot["held"]) > 5.5 \
				or _rival_is_behind(cart, all_carts, 3.0, 18.0)
		elif item_id == ItemDefs.ID_ULTRA_BOOST and int(entry["place"]) >= 3:
			if float(slot["delay"]) < 2.2:
				should_fire = true

		if should_fire:
			_fire_item(entry, item_id, all_carts)
			var rem: int = int(slot["charges"]) - 1
			if rem <= 0:
				_bot_items.erase(cid)
			else:
				slot["charges"] = rem
				slot["delay"] = _rng.randf_range(1.6, 3.2)
				slot["held"] = 0.0


func _rival_is_behind(caster: CartPlayer, all_carts: Array[Dictionary],
		min_gap: float, max_gap: float) -> bool:
	## True when a rival is `min_gap`..`max_gap` metres behind the caster along
	## the track and physically close, so a dropped trap can actually be hit.
	if caster == null or not is_instance_valid(caster):
		return false
	var caster_prog: float = float(_entry_for_cart(caster, all_carts).get("progress", 0.0))
	var max_sq: float = max_gap * max_gap
	for entry: Dictionary in all_carts:
		var c: CartPlayer = entry["cart"] as CartPlayer
		if c == null or c == caster or not is_instance_valid(c) or c.race_finished:
			continue
		var behind: float = caster_prog - float(entry["progress"])
		if behind < min_gap or behind > max_gap:
			continue
		if c.global_position.distance_squared_to(caster.global_position) <= max_sq:
			return true
	return false


# --------------------------------------------------------------------------
# 3. Execute the 5 Mystery Box Abilities
# --------------------------------------------------------------------------


func _fire_item(caster_entry: Dictionary, item_id: String,
		all_carts: Array[Dictionary]) -> void:
	var cart: CartPlayer = caster_entry.get("cart") as CartPlayer
	if cart == null or not is_instance_valid(cart):
		return
	var is_player: bool = str(caster_entry.get("kind", "")) == "player"
	var caster_col: Color = caster_entry.get("color", UiPalette.YELLOW) as Color
	var def: Dictionary = ItemDefs.get_def(item_id)

	match item_id:
		ItemDefs.ID_ULTRA_BOOST:
			var dur: float = float(def.get("duration", ULTRA_DURATION))
			var tgt_spd: float = ItemDefs.ultra_boost_target_speed(cart.max_speed)
			cart.activate_ultra_boost(dur, tgt_spd)
			if is_player:
				_play_sfx(SFX_BOOST_1, -4.0, 1.15)
				_play_sfx(SFX_WHOOSH, -6.0, 1.05)
				var is_comeback: bool = int(caster_entry.get("place", 1)) >= maxi(int(caster_entry.get("field_size", 1)) - 1, 2)
				var msg: String = "LAST-PLACE HYPER OVERDRIVE! 12s ULTRA SPEED!" if is_comeback \
					else "HYPER OVERDRIVE! 12s ULTRA SPEED!"
				_show_banner(msg, Color("00e5ff"), 2.4)
			_broadcast_event("ultra_boost", {"duration": dur})

		ItemDefs.ID_SHOCKWAVE:
			var rad: float = float(def.get("radius", 26.0))
			var origin: Vector3 = cart.global_position
			add_child(ItemEntities.build_shockwave_vfx(origin, rad))
			var blasted: int = _apply_shockwave_blast(origin, rad, cart, all_carts)
			if is_player:
				_play_sfx(SFX_BLAST, -3.5, 0.92)
				var msg_sw: String = "MEGA SHOCKWAVE! BLASTED %d RIVAL%s!" % [blasted, "S" if blasted != 1 else ""] \
					if blasted > 0 else "MEGA SHOCKWAVE!"
				_show_banner(msg_sw, Color("ff38b8"), 2.0)
			_broadcast_event("shockwave", {
				"pos": origin,
				"radius": rad,
			})

		ItemDefs.ID_SLOP_TRAP:
			var fwd: Vector3 = -cart.global_transform.basis.z
			fwd.y = 0.0
			fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
			var drop_pos: Vector3 = cart.global_position - fwd * 3.2
			var info: Dictionary = _spline.call("closest", drop_pos)
			var s_drop: float = float(info.get("s", 0.0))
			var fr: Dictionary = _spline.call("sample", s_drop)
			var up: Vector3 = (fr.get("up", Vector3.UP) as Vector3).normalized()
			var right: Vector3 = (fr.get("right", Vector3.RIGHT) as Vector3).normalized()
			var sfwd: Vector3 = (fr.get("forward", Vector3.FORWARD) as Vector3).normalized()
			var lat: float = (drop_pos - (fr["position"] as Vector3)).dot(right)
			var hw: float = _half_width_at(s_drop)
			lat = clampf(lat, -hw * 0.88, hw * 0.88)
			var trap_xf: Transform3D = _surface_xform(s_drop, lat, 0.03)
			_spawn_slop_trap(trap_xf, caster_col, cart.get_instance_id())
			if is_player:
				_play_sfx(SFX_SLOP, -9.0, 1.35)
				_show_banner("SLOP TRAP DROPPED!", Color("76ff26"), 1.3)
			_broadcast_event("slop_trap", {
				"pos": trap_xf.origin,
				"up": up,
				"fwd": sfwd,
				"color": caster_col,
			})

		ItemDefs.ID_HOMING_ROCKET:
			var fwd: Vector3 = -cart.global_transform.basis.z
			fwd.y = 0.0
			fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
			var start_pos: Vector3 = cart.global_position + fwd * 2.8 + Vector3.UP * 0.95
			var info: Dictionary = _spline.call("closest", start_pos)
			var s_start: float = float(info.get("s", 0.0))
			var fr: Dictionary = _spline.call("sample", s_start)
			var lat: float = (start_pos - (fr["position"] as Vector3)).dot(fr["right"] as Vector3)
			var target_cart: CartPlayer = _pick_rocket_target(caster_entry, all_carts)
			_spawn_homing_rocket(start_pos, s_start, lat, caster_col, cart.get_instance_id(), target_cart)
			if is_player:
				_play_sfx(SFX_BOOST_2, -5.0, 1.32)
				_show_banner("SLOP SEEKER LOCKED ON!" if target_cart != null else "SLOP SEEKER LAUNCHED!",
					Color("ff3b30"), 1.6)
			elif target_cart != null and target_cart == (_race.get("_cart") as CartPlayer):
				_show_banner("INCOMING SLOP SEEKER!", Color("ff3b30"), 1.8)
				_warn_incoming_seeker()
			# Carry the chosen target across the wire so a remote ghost locks
			# the same kart instead of re-picking by its own stale progress.
			var target_peer: int = _peer_for_cart(target_cart, all_carts) if target_cart != null else 0
			_broadcast_event("homing_rocket", {
				"pos": start_pos,
				"s": s_start,
				"lat": lat,
				"color": caster_col,
				"target_peer": target_peer,
			})

		ItemDefs.ID_TRIPLE_TURBO:
			cart.activate_turbo_burst(2.2, 8.8)
			if is_player:
				_play_sfx(SFX_BOOST_2, -5.0, 1.18)
				_show_banner("TRIPLE TURBO BURST!", Color("ff8c1a"), 1.2)
			_broadcast_event("turbo_burst", {"duration": 2.2})


func _apply_shockwave_blast(origin: Vector3, radius: float,
		caster: CartPlayer, all_carts: Array[Dictionary]) -> int:
	var hit_count: int = 0
	var rad_sq: float = radius * radius
	for entry: Dictionary in all_carts:
		var c: CartPlayer = entry["cart"] as CartPlayer
		if c == caster or c == null or not is_instance_valid(c):
			continue
		var diff: Vector3 = c.global_position - origin
		var d_sq: float = diff.length_squared()
		if d_sq > rad_sq:
			continue
		var dist: float = sqrt(maxf(d_sq, 0.01))
		var falloff: float = clampf(1.0 - (dist / radius) * 0.45, 0.55, 1.0)
		var out_dir: Vector3 = Vector3(diff.x, 0.0, diff.z)
		out_dir = out_dir.normalized() if out_dir.length_squared() > 0.01 else Vector3.RIGHT
		var impulse: Vector3 = out_dir * (17.5 * falloff) + Vector3.UP * (8.2 * falloff)
		var spin_s: float = 1.0 if _rng.randf() < 0.5 else -1.0
		if not c.remote_mode:
			c.apply_item_spinout(1.40, impulse, spin_s)
			# Tell the rest of the field which kart is spinning, so its
			# overhead stars show up on every peer, not just this one.
			_broadcast_event("spinout", {
				"peer": _peer_for_cart(c, all_carts),
				"duration": 1.45,
			})
		add_child(ItemEntities.build_hit_explosion_vfx(c.global_position + Vector3.UP * 0.9, Color("ff38b8")))
		if str(entry["kind"]) == "player":
			_play_sfx(SFX_BLAST, -4.0, 0.85)
			_show_banner("BLASTED BY MEGA SHOCKWAVE!", Color("ff38b8"), 1.9)
		hit_count += 1
	return hit_count


# --------------------------------------------------------------------------
# 4. Active World Slop Traps & Homing Slop Seekers
# --------------------------------------------------------------------------


func _spawn_slop_trap(xf: Transform3D, owner_color: Color, owner_cid: int) -> void:
	while _traps.size() >= MAX_ACTIVE_TRAPS:
		var old: Dictionary = _traps.pop_front() as Dictionary
		var old_n: Node3D = old.get("node") as Node3D
		if is_instance_valid(old_n):
			old_n.queue_free()
	var node: Node3D = ItemEntities.build_slop_trap(owner_color)
	node.transform = xf
	add_child(node)
	_traps.append({
		"node": node,
		"pos": xf.origin,
		"owner_cid": owner_cid,
		"age": 0.0,
	})


func _tick_traps(delta: float, all_carts: Array[Dictionary]) -> void:
	var rad_sq: float = TRAP_TRIGGER_RADIUS * TRAP_TRIGGER_RADIUS
	for i in range(_traps.size() - 1, -1, -1):
		var tr: Dictionary = _traps[i]
		tr["age"] = float(tr["age"]) + delta
		var node: Node3D = tr.get("node") as Node3D
		if float(tr["age"]) >= TRAP_LIFETIME or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_traps.remove_at(i)
			continue
		var tpos: Vector3 = tr["pos"] as Vector3
		var owner_cid: int = int(tr["owner_cid"])
		var triggered: bool = false
		for entry: Dictionary in all_carts:
			var c: CartPlayer = entry["cart"] as CartPlayer
			if c.race_finished:
				continue
			if c.get_instance_id() == owner_cid and float(tr["age"]) < 0.55:
				continue
			if c.global_position.distance_squared_to(tpos) <= rad_sq:
				var fwd: Vector3 = -c.global_transform.basis.z
				fwd.y = 0.0
				fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
				if not c.remote_mode:
					c.apply_item_spinout(1.25, -fwd * 5.0 + Vector3.UP * 5.8, 1.0 if _rng.randf() < 0.5 else -1.0)
					_broadcast_event("spinout", {
						"peer": _peer_for_cart(c, all_carts),
						"duration": 1.45,
					})
				add_child(ItemEntities.build_hit_explosion_vfx(tpos + Vector3.UP * 0.6, Color("76ff26")))
				if str(entry["kind"]) == "player":
					_play_sfx(SFX_SLOP, -4.5, 0.95)
					_show_banner("SLOPPED! SPINNING OUT!", Color("76ff26"), 1.7)
				triggered = true
				break
		if triggered:
			# The trap is gone on this peer; every other peer must drop its
			# copy of the same trap or it stays armed for the rest of the race.
			_broadcast_event("trap_used", {
				"x": tpos.x,
				"y": tpos.y,
				"z": tpos.z,
			})
			node.queue_free()
			_traps.remove_at(i)


func _pick_rocket_target(caster_entry: Dictionary,
		all_carts: Array[Dictionary]) -> CartPlayer:
	var caster_cart: CartPlayer = caster_entry.get("cart") as CartPlayer
	var caster_prog: float = float(caster_entry.get("progress", 0.0))
	var best_cart: CartPlayer = null
	var best_delta: float = 280.0
	for entry: Dictionary in all_carts:
		var c: CartPlayer = entry["cart"] as CartPlayer
		if c == caster_cart or c == null or not is_instance_valid(c) or c.race_finished:
			continue
		var ahead: float = float(entry["progress"]) - caster_prog
		if ahead > 3.0 and ahead < best_delta:
			best_delta = ahead
			best_cart = c
	return best_cart


func _spawn_homing_rocket(start_pos: Vector3, s_start: float, lat: float,
		owner_color: Color, owner_cid: int, target_cart: CartPlayer) -> void:
	var node: Node3D = ItemEntities.build_homing_rocket(owner_color)
	node.position = start_pos
	add_child(node)
	_rockets.append({
		"node": node,
		"s": s_start,
		"lat": lat,
		"owner_cid": owner_cid,
		"target": target_cart,
		"age": 0.0,
		"color": owner_color,
	})


func _tick_rockets(delta: float, all_carts: Array[Dictionary]) -> void:
	var total: float = maxf(float(_spline.get("total_length")), 1.0)
	var hit_sq: float = ROCKET_HIT_RADIUS * ROCKET_HIT_RADIUS
	for i in range(_rockets.size() - 1, -1, -1):
		var rk: Dictionary = _rockets[i]
		rk["age"] = float(rk["age"]) + delta
		var node: Node3D = rk.get("node") as Node3D
		if float(rk["age"]) >= ROCKET_LIFETIME or not is_instance_valid(node):
			if is_instance_valid(node):
				add_child(ItemEntities.build_hit_explosion_vfx(node.global_position, Color("ff3b30")))
				node.queue_free()
			_rockets.remove_at(i)
			continue

		var s_now: float = fposmod(float(rk["s"]) + ROCKET_SPEED * delta, total)
		rk["s"] = s_now
		var fr: Dictionary = _spline.call("sample", s_now)
		var r_vec: Vector3 = (fr["right"] as Vector3).normalized()
		var fwd_vec: Vector3 = (fr["forward"] as Vector3).normalized()
		var up_vec: Vector3 = (fr.get("up", Vector3.UP) as Vector3).normalized()
		var hw: float = _half_width_at(s_now)

		# Smoothly home laterally toward the locked rival if valid & ahead!
		var target_lat: float = 0.0
		var tgt: CartPlayer = rk.get("target") as CartPlayer
		if tgt != null and is_instance_valid(tgt) and not tgt.race_finished:
			var t_lat: float = (tgt.global_position - (fr["position"] as Vector3)).dot(r_vec)
			target_lat = clampf(t_lat, -hw * 0.90, hw * 0.90)
		var lat_now: float = move_toward(float(rk["lat"]), target_lat, 18.0 * delta)
		rk["lat"] = lat_now

		var base_y: float = KenneyTiles.ROAD_SURFACE if _use_grid else 0.04
		var next_pos: Vector3 = (fr["position"] as Vector3) + r_vec * lat_now + up_vec * (base_y + 1.05)
		if tgt != null and is_instance_valid(tgt) and node.global_position.distance_to(tgt.global_position) < 22.0:
			var to_t: Vector3 = (tgt.global_position + Vector3.UP * 0.95 - node.global_position)
			if to_t.length_squared() > 0.01:
				next_pos = node.global_position + to_t.normalized() * (ROCKET_SPEED * delta)

		var move_dir: Vector3 = (next_pos - node.global_position)
		if move_dir.length_squared() > 0.0001:
			var m_n: Vector3 = move_dir.normalized()
			var m_r: Vector3 = m_n.cross(Vector3.UP)
			m_r = m_r.normalized() if m_r.length_squared() > 0.001 else r_vec
			var m_u: Vector3 = m_r.cross(m_n).normalized()
			node.global_transform = Transform3D(Basis(m_r, m_u, -m_n), next_pos)
		else:
			node.global_transform = Transform3D(Basis(r_vec, up_vec, -fwd_vec), next_pos)

		# Collision check against any rival (not caster during first 0.35 s)
		var owner_cid: int = int(rk["owner_cid"])
		var hit_done: bool = false
		for entry: Dictionary in all_carts:
			var c: CartPlayer = entry["cart"] as CartPlayer
			if c.race_finished:
				continue
			if c.get_instance_id() == owner_cid and float(rk["age"]) < 0.35:
				continue
			if c.global_position.distance_squared_to(next_pos) <= hit_sq:
				var imp: Vector3 = fwd_vec * 8.5 + Vector3.UP * 7.6
				if not c.remote_mode:
					c.apply_item_spinout(1.45, imp, 1.0 if _rng.randf() < 0.5 else -1.0)
					_broadcast_event("spinout", {
						"peer": _peer_for_cart(c, all_carts),
						"duration": 1.45,
					})
				add_child(ItemEntities.build_hit_explosion_vfx(next_pos, Color("ff3b30")))
				if str(entry["kind"]) == "player":
					_play_sfx(SFX_ROCKET_HIT, -3.5, 0.95)
					_show_banner("HIT BY SLOP SEEKER!", Color("ff3b30"), 1.9)
				hit_done = true
				break
		if hit_done:
			node.queue_free()
			_rockets.remove_at(i)


# --------------------------------------------------------------------------
# 5. Attached 3D Ultra-Boost Flame Auras & Spinout Overhead Stars
# --------------------------------------------------------------------------


func _tick_cart_vfx(delta: float, _player_cart: CartPlayer,
		all_carts: Array[Dictionary]) -> void:
	for pid_var: Variant in _remote_vfx_timers.keys():
		var td: Dictionary = _remote_vfx_timers[pid_var] as Dictionary
		td["ultra"] = maxf(float(td.get("ultra", 0.0)) - delta, 0.0)
		td["spin"] = maxf(float(td.get("spin", 0.0)) - delta, 0.0)

	# Prune rigs whose cart (and therefore its child nodes) has been freed.
	for cid: Variant in _cart_vfx.keys():
		var old: Dictionary = _cart_vfx[cid] as Dictionary
		var old_aura: Node3D = old.get("aura") as Node3D
		var old_stars: Node3D = old.get("stars") as Node3D
		if not is_instance_valid(old_aura) and not is_instance_valid(old_stars):
			_cart_vfx.erase(cid)

	for entry: Dictionary in all_carts:
		var c: CartPlayer = entry["cart"] as CartPlayer
		if c == null or not is_instance_valid(c):
			continue
		var cid: int = c.get_instance_id()
		var rig: Dictionary
		if _cart_vfx.has(cid):
			rig = _cart_vfx[cid] as Dictionary
		else:
			var aura: Node3D = ItemEntities.build_ultra_boost_aura()
			aura.name = "UltraBoostAura"
			aura.visible = false
			c.add_child(aura)
			var stars: Node3D = ItemEntities.build_spinout_stars()
			stars.name = "SpinoutStars"
			stars.visible = false
			c.add_child(stars)
			rig = {"aura": aura, "stars": stars}
			_cart_vfx[cid] = rig

		var show_ultra: bool = c.is_ultra_boosting()
		var show_spin: bool = c.is_item_spinning_out()
		if c.remote_mode:
			var pid: int = int(entry.get("peer_id", 0))
			if _remote_vfx_timers.has(pid):
				var td: Dictionary = _remote_vfx_timers[pid] as Dictionary
				show_ultra = float(td.get("ultra", 0.0)) > 0.0
				show_spin = float(td.get("spin", 0.0)) > 0.0
		var aura_n: Node3D = rig["aura"] as Node3D
		var stars_n: Node3D = rig["stars"] as Node3D
		if is_instance_valid(aura_n):
			aura_n.visible = show_ultra
		if is_instance_valid(stars_n):
			stars_n.visible = show_spin


# --------------------------------------------------------------------------
# 6. Multiplayer Event Sync (Called via grass_race.gd RPC bridge)
# --------------------------------------------------------------------------


func _broadcast_event(kind: String, payload: Dictionary) -> void:
	if _race != null and _race.has_method("broadcast_item_event"):
		_race.call("broadcast_item_event", kind, payload)


func on_remote_item_event(sender_id: int, kind: String, payload: Dictionary) -> void:
	if _race == null or _spline == null:
		return
	match kind:
		"box_pickup":
			var bid: int = int(payload.get("box_id", -1))
			if bid >= 0 and bid < _boxes.size() and is_instance_valid(_boxes[bid]):
				if bool(_boxes[bid].get("available")):
					_boxes[bid].call("trigger_pickup")
		"ultra_boost":
			var dur: float = clampf(float(payload.get("duration", 12.0)), 1.0, 14.0)
			if not _remote_vfx_timers.has(sender_id):
				_remote_vfx_timers[sender_id] = {"ultra": 0.0, "spin": 0.0}
			(_remote_vfx_timers[sender_id] as Dictionary)["ultra"] = dur
		"shockwave":
			var origin: Vector3 = payload.get("pos", Vector3.ZERO) as Vector3
			var rad: float = clampf(float(payload.get("radius", 26.0)), 6.0, 32.0)
			add_child(ItemEntities.build_shockwave_vfx(origin, rad))
			var player_cart: CartPlayer = _race.get("_cart") as CartPlayer
			if player_cart != null and is_instance_valid(player_cart):
				var diff: Vector3 = player_cart.global_position - origin
				if diff.length_squared() <= rad * rad:
					var dist: float = maxf(diff.length(), 0.1)
					var falloff: float = clampf(1.0 - (dist / rad) * 0.45, 0.55, 1.0)
					var out_dir := Vector3(diff.x, 0.0, diff.z)
					out_dir = out_dir.normalized() if out_dir.length_squared() > 0.01 else Vector3.RIGHT
					player_cart.apply_item_spinout(1.40, out_dir * (17.5 * falloff) + Vector3.UP * (8.2 * falloff), 1.0)
					add_child(ItemEntities.build_hit_explosion_vfx(player_cart.global_position + Vector3.UP * 0.9, Color("ff38b8")))
					_play_sfx(SFX_BLAST, -4.0, 0.88)
					_show_banner("BLASTED BY MEGA SHOCKWAVE!", Color("ff38b8"), 1.9)
		"slop_trap":
			var pos: Vector3 = payload.get("pos", Vector3.ZERO) as Vector3
			var up: Vector3 = (payload.get("up", Vector3.UP) as Vector3).normalized()
			var fwd: Vector3 = (payload.get("fwd", Vector3.FORWARD) as Vector3).normalized()
			var right: Vector3 = fwd.cross(up)
			right = right.normalized() if right.length_squared() > 0.001 else Vector3.RIGHT
			var col: Color = payload.get("color", Color("76ff26")) as Color
			_spawn_slop_trap(Transform3D(Basis(right, up, -fwd), pos), col, -999999 - sender_id)
		"homing_rocket":
			var pos: Vector3 = payload.get("pos", Vector3.ZERO) as Vector3
			var s_start: float = float(payload.get("s", 0.0))
			var lat: float = float(payload.get("lat", 0.0))
			var col: Color = payload.get("color", Color("ff3b30")) as Color
			var player_cart: CartPlayer = _race.get("_cart") as CartPlayer
			var all_carts: Array[Dictionary] = _collect_all_karts(player_cart)
			# Honour the launcher's locked target first: if it is us, this
			# rocket must come for us rather than re-pick by stale progress.
			var tgt: CartPlayer = _cart_for_peer(int(payload.get("target_peer", 0)), all_carts)
			if tgt == null or not is_instance_valid(tgt):
				var remote_prog: Dictionary = _race.get("_remote_progress") as Dictionary \
					if _race.get("_remote_progress") is Dictionary else {}
				var fake_caster: Dictionary = {
					"cart": null,
					"progress": float(remote_prog.get(sender_id, 0.0)),
				}
				tgt = _pick_rocket_target(fake_caster, all_carts)
			_spawn_homing_rocket(pos, s_start, lat, col, -999999 - sender_id, tgt)
			if tgt != null and tgt == player_cart:
				_show_banner("INCOMING SLOP SEEKER!", Color("ff3b30"), 1.8)
				_warn_incoming_seeker()
		"spinout":
			# Another peer's kart was hit: show its stars here too.
			var peer_id: int = int(payload.get("peer", 0))
			if peer_id <= 0:
				return
			var spin_dur: float = clampf(float(payload.get("duration", 1.45)), 0.2, 3.0)
			if not _remote_vfx_timers.has(peer_id):
				_remote_vfx_timers[peer_id] = {"ultra": 0.0, "spin": 0.0}
			var spin_td: Dictionary = _remote_vfx_timers[peer_id] as Dictionary
			spin_td["spin"] = maxf(float(spin_td.get("spin", 0.0)), spin_dur)
		"trap_used":
			# The trap was consumed elsewhere: drop this peer's copy too.
			var trap_pos := Vector3(float(payload.get("x", 0.0)),
				float(payload.get("y", 0.0)), float(payload.get("z", 0.0)))
			_free_trap_near(trap_pos, 2.0)
		"turbo_burst":
			var burst_dur: float = clampf(float(payload.get("duration", 2.2)), 0.2, 6.0)
			if not _remote_vfx_timers.has(sender_id):
				_remote_vfx_timers[sender_id] = {"ultra": 0.0, "spin": 0.0}
			var burst_td: Dictionary = _remote_vfx_timers[sender_id] as Dictionary
			burst_td["ultra"] = maxf(float(burst_td.get("ultra", 0.0)), burst_dur)


func _peer_for_cart(cart: CartPlayer, all_carts: Array[Dictionary]) -> int:
	## Wire peer that owns `cart`: the local peer id for the player cart, the
	## remote peer for a ghost, and 0 for a local AI bot (nobody to notify).
	if cart == null or not is_instance_valid(cart) or _race == null:
		return 0
	if not bool(_race.get("_multiplayer")):
		return 0
	for entry: Dictionary in all_carts:
		if entry.get("cart") == cart:
			return maxi(int(entry.get("peer_id", 0)), 0)
	if multiplayer.multiplayer_peer != null and cart == (_race.get("_cart") as CartPlayer):
		return multiplayer.get_unique_id()
	return 0


func _cart_for_peer(peer_id: int, all_carts: Array[Dictionary]) -> CartPlayer:
	## Resolve a wire peer id back to a live cart, including our own.
	if peer_id <= 0:
		return null
	if multiplayer.multiplayer_peer != null and peer_id == multiplayer.get_unique_id():
		return _race.get("_cart") as CartPlayer
	for entry: Dictionary in all_carts:
		if int(entry.get("peer_id", 0)) == peer_id:
			return entry.get("cart") as CartPlayer
	return null


func _free_trap_near(pos: Vector3, radius: float) -> void:
	## Remove the closest active trap within `radius` of `pos`.
	var best: int = -1
	var best_sq: float = radius * radius
	for i in _traps.size():
		var tr: Dictionary = _traps[i]
		var p: Vector3 = tr.get("pos", Vector3.ZERO) as Vector3
		var d_sq: float = p.distance_squared_to(pos)
		if d_sq <= best_sq:
			best_sq = d_sq
			best = i
	if best < 0:
		return
	var node: Node3D = _traps[best].get("node") as Node3D
	if is_instance_valid(node):
		node.queue_free()
	_traps.remove_at(best)


func _warn_incoming_seeker() -> void:
	## Distinct low-pitch warning so a locked-on player can react.
	_play_sfx(SFX_LOCK, -6.0, 0.75)
	if _hud != null and _hud.has_method("show_incoming_warning"):
		_hud.call("show_incoming_warning", 2.5)


# --------------------------------------------------------------------------
# Helpers
# --------------------------------------------------------------------------


func _entry_for_cart(cart: CartPlayer, all_carts: Array[Dictionary]) -> Dictionary:
	for entry: Dictionary in all_carts:
		if entry.get("cart") == cart:
			return entry
	return {"cart": cart, "kind": "player", "place": 1, "field_size": 1, "color": UiPalette.YELLOW}


func _count_karts_in_radius(caster: CartPlayer, all_carts: Array[Dictionary],
		radius: float) -> int:
	var r_sq: float = radius * radius
	var cnt: int = 0
	for entry: Dictionary in all_carts:
		var c: CartPlayer = entry["cart"] as CartPlayer
		if c != caster and is_instance_valid(c) and not c.race_finished:
			if c.global_position.distance_squared_to(caster.global_position) <= r_sq:
				cnt += 1
	return cnt


func _show_banner(text: String, color: Color, duration: float = 1.8) -> void:
	if _hud != null and _hud.has_method("show_banner"):
		_hud.call("show_banner", text, color, duration)


func _play_sfx(stream: AudioStream, volume_db: float = -8.0, pitch: float = 1.0) -> void:
	if _is_headless or stream == null:
		return
	if _race != null and _race.has_method("_play_one_shot"):
		_race.call("_play_one_shot", stream, volume_db, pitch)
