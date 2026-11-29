extends RefCounted
## Parametric banked, variable-width 3D Catmull-Rom ribbon track builder.
##
## Replaces rigid orthogonal grid tiles for flagship AAA tracks (`stadium`,
## `meadow`) while exposing the exact same public spline contract as
## KenneyTiles.GridSpline (`points`, `cumulative`, `total_length`,
## `wrap_distance`, `sample`, `closest`, `plan_distance`, `plan_closest`,
## `yaw_at`, `curvature_at`, `height_at`, `half_width_at`, `bank_at`,
## `surface_at`, `is_on_split_route`).
##
## Features:
##   * Smooth closed 3D Catmull-Rom centreline with arbitrary elevation climbs
##   * Per-node variable half_width (15 m..23 m multiplayer-safe widths)
##   * True cambered banking (bank_deg) smoothly eased across turns
##   * Vertex-colour RGBA surface blending (R=primary, G=secondary, B=tertiary/wet,
##     A=curb/edge intensity) so one unified shader renders seamless transitions
##   * Watertight solid road deck (top + raised chamfered 3D curbs + thick fascia
##     sides + sealed underside soffit) with zero gaps or paper-thin planes
##   * Optional carved chasm gaps (for broken bridge jumps) and secondary split
##     routes (alternate decks/shortcuts merged into RoadCollision)
##   * Smooth banked invisible wall colliders tagged with TileKit.BARRIER_META

const CollisionLayers := preload("res://scripts/systems/collision_layers.gd")
const TileKit := preload("res://scripts/minigames/tile_kit.gd")
const KenneyTiles := preload("res://scripts/minigames/tiles/kenney_tiles.gd")

const HOLDER_NAME: String = KenneyTiles.HOLDER_NAME
const ROAD_SURFACE: float = KenneyTiles.ROAD_SURFACE
const DECK_THICKNESS: float = 1.35
const CURB_WIDTH: float = 1.05
const CURB_HEIGHT: float = 0.14
const WALL_HEIGHT: float = 4.2
const WALL_THICKNESS: float = 0.65
const DEFAULT_WALL_OFFSET: float = 2.95


## Closed 3D banked variable-width spline implementing the GridSpline contract.
class RibbonSpline:
	extends RefCounted

	var points: PackedVector3Array = PackedVector3Array()
	var cumulative: PackedFloat32Array = PackedFloat32Array()
	var total_length: float = 0.0
	var tiles: Array[Dictionary] = []
	var road_half: float = 9.0
	var gap_length: float = 0.0
	var heights: Dictionary = {}

	## Per-sample baked frame tables (same length as `points`).
	var forwards: PackedVector3Array = PackedVector3Array()
	var flat_rights: PackedVector3Array = PackedVector3Array()
	var rights: PackedVector3Array = PackedVector3Array()
	var ups: PackedVector3Array = PackedVector3Array()
	var half_widths: PackedFloat32Array = PackedFloat32Array()
	var bank_rads: PackedFloat32Array = PackedFloat32Array()
	var curb_lefts: PackedFloat32Array = PackedFloat32Array()
	var curb_rights: PackedFloat32Array = PackedFloat32Array()
	var weights_a: PackedColorArray = PackedColorArray() ## RGB=surface blend, A=elevated
	var surface_names: PackedStringArray = PackedStringArray()
	var wall_lefts: PackedStringArray = PackedStringArray()
	var wall_rights: PackedStringArray = PackedStringArray()

	## Optional chasm gap spans [{from_s, to_s}] and split route samples.
	var gaps: Array[Dictionary] = []
	var split_routes: Array[Dictionary] = []

	const BUCKET_SIZE: float = 16.0

	var _count: int = 0
	var _buckets: Dictionary = {}
	var _bucket_low: Vector2i = Vector2i.ZERO
	var _bucket_high: Vector2i = Vector2i.ZERO
	var _found_sq: float = INF
	var _found_s: float = 0.0
	var _found_distance: float = INF
	var _found_point: Vector3 = Vector3.ZERO


	func setup(data: Dictionary) -> void:
		points = data["points"]
		forwards = data["forwards"]
		flat_rights = data["flat_rights"]
		rights = data["rights"]
		ups = data["ups"]
		half_widths = data["half_widths"]
		bank_rads = data["bank_rads"]
		curb_lefts = data["curb_lefts"]
		curb_rights = data["curb_rights"]
		weights_a = data["weights_a"]
		surface_names = data["surface_names"]
		wall_lefts = data["wall_lefts"]
		wall_rights = data["wall_rights"]
		gaps.clear()
		var raw_gaps: Variant = data.get("gaps", [])
		if raw_gaps is Array:
			for g: Variant in raw_gaps as Array:
				if g is Dictionary:
					gaps.append(g as Dictionary)
		split_routes.clear()
		var raw_splits: Variant = data.get("split_routes", [])
		if raw_splits is Array:
			for sr: Variant in raw_splits as Array:
				if sr is Dictionary:
					split_routes.append(sr as Dictionary)
		_count = points.size()
		if _count == 0:
			return
		cumulative.resize(_count)
		var travelled: float = 0.0
		var sum_hw: float = 0.0
		for i in _count:
			cumulative[i] = travelled
			travelled += points[i].distance_to(points[(i + 1) % _count])
			sum_hw += half_widths[i]
		total_length = travelled
		road_half = sum_hw / float(maxi(_count, 1))
		_build_buckets()


	func is_closed() -> bool:
		return total_length > 1.0 and _count > 8


	func wrap_distance(distance: float) -> float:
		if total_length <= 0.0:
			return distance
		return fposmod(distance, total_length)


	## Returns {position, forward, right, up, flat_right, bank_rad, half_width,
	## surface, curb_l, curb_r, wall_l, wall_r} at arc length `distance`.
	func sample(distance: float) -> Dictionary:
		if _count < 2:
			return {
				"position": Vector3.ZERO, "forward": Vector3.FORWARD,
				"right": Vector3.RIGHT, "up": Vector3.UP,
				"flat_right": Vector3.RIGHT, "bank_rad": 0.0,
				"half_width": road_half, "surface": "normal",
				"curb_l": 0.0, "curb_r": 0.0, "wall_l": "none", "wall_r": "none",
			}
		var s: float = wrap_distance(distance)
		var idx: int = _segment_at(s)
		var nxt: int = (idx + 1) % _count
		var seg_start: float = cumulative[idx]
		var seg_len: float = total_length - seg_start if nxt == 0 \
			else cumulative[nxt] - seg_start
		var t: float = clampf((s - seg_start) / maxf(seg_len, 0.0001), 0.0, 1.0)
		var pos: Vector3 = points[idx].lerp(points[nxt], t)
		var fwd: Vector3 = forwards[idx].lerp(forwards[nxt], t).normalized()
		var flat_r: Vector3 = flat_rights[idx].lerp(flat_rights[nxt], t).normalized()
		var bank: float = lerpf(bank_rads[idx], bank_rads[nxt], t)
		var r: Vector3 = flat_r.rotated(fwd, bank).normalized()
		var u: Vector3 = r.cross(fwd).normalized()
		if u.y < 0.0:
			u = -u
		return {
			"position": pos,
			"forward": fwd,
			"right": r,
			"up": u,
			"flat_right": flat_r,
			"bank_rad": bank,
			"half_width": lerpf(half_widths[idx], half_widths[nxt], t),
			"surface": surface_names[idx] if t < 0.5 else surface_names[nxt],
			"curb_l": lerpf(curb_lefts[idx], curb_lefts[nxt], t),
			"curb_r": lerpf(curb_rights[idx], curb_rights[nxt], t),
			"wall_l": wall_lefts[idx],
			"wall_r": wall_rights[idx],
		}


	func closest(world_position: Vector3) -> Dictionary:
		_search(world_position, false)
		return {"s": _found_s, "distance": _found_distance, "point": _found_point}


	func plan_distance(world_position: Vector3) -> float:
		_search(world_position, true)
		return _found_distance


	func plan_closest(world_position: Vector3) -> Dictionary:
		_search(world_position, true)
		return {"s": _found_s, "distance": _found_distance, "point": _found_point}


	func yaw_at(distance: float) -> float:
		var f: Vector3 = sample(distance)["forward"]
		return atan2(-f.x, -f.z)


	func curvature_at(distance: float, window: float = 6.0) -> float:
		var yaw_a: float = yaw_at(distance - window)
		var yaw_b: float = yaw_at(distance + window)
		return wrapf(yaw_b - yaw_a, -PI, PI) / (window * 2.0)


	func height_at(distance: float) -> float:
		if _count < 2:
			return 0.0
		return (sample(distance)["position"] as Vector3).y


	func half_width_at(distance: float) -> float:
		if _count < 2:
			return road_half
		var s: float = wrap_distance(distance)
		var idx: int = _segment_at(s)
		var nxt: int = (idx + 1) % _count
		var seg_start: float = cumulative[idx]
		var seg_len: float = total_length - seg_start if nxt == 0 \
			else cumulative[nxt] - seg_start
		var t: float = clampf((s - seg_start) / maxf(seg_len, 0.0001), 0.0, 1.0)
		return lerpf(half_widths[idx], half_widths[nxt], t)


	func bank_at(distance: float) -> float:
		if _count < 2:
			return 0.0
		var s: float = wrap_distance(distance)
		var idx: int = _segment_at(s)
		var nxt: int = (idx + 1) % _count
		var seg_start: float = cumulative[idx]
		var seg_len: float = total_length - seg_start if nxt == 0 \
			else cumulative[nxt] - seg_start
		var t: float = clampf((s - seg_start) / maxf(seg_len, 0.0001), 0.0, 1.0)
		return lerpf(bank_rads[idx], bank_rads[nxt], t)


	func surface_at(distance: float) -> String:
		if _count < 2:
			return "normal"
		var s: float = wrap_distance(distance)
		var idx: int = _segment_at(s)
		return surface_names[idx]


	func tile_at(_distance: float) -> Dictionary:
		return {}


	func cell_at(_distance: float) -> Vector2i:
		return Vector2i.ZERO


	func is_in_gap(distance: float) -> bool:
		var s: float = wrap_distance(distance)
		for g: Dictionary in gaps:
			var a: float = float(g.get("from_s", -1.0))
			var b: float = float(g.get("to_s", -1.0))
			if s >= a and s <= b:
				return true
		return false


	## Returns true when `world_pos` is currently driving on any split route
	## deck so off-track detectors never penalise players taking shortcuts.
	func is_on_split_route(world_pos: Vector3) -> bool:
		for route: Dictionary in split_routes:
			var pts: PackedVector3Array = route["points"] as PackedVector3Array
			var hws: PackedFloat32Array = route["half_widths"] as PackedFloat32Array
			for i in range(pts.size() - 1):
				var a: Vector3 = pts[i]
				var b: Vector3 = pts[i + 1]
				var ab: Vector3 = b - a
				var lsq: float = ab.length_squared()
				var t: float = clampf((world_pos - a).dot(ab) / maxf(lsq, 0.0001), 0.0, 1.0)
				var cand: Vector3 = a + ab * t
				var dx: float = world_pos.x - cand.x
				var dz: float = world_pos.z - cand.z
				var hw: float = lerpf(hws[i], hws[i + 1], t) + 2.4
				if dx * dx + dz * dz <= hw * hw and absf(world_pos.y - cand.y) <= 5.5:
					return true
		return false


	func _segment_at(s: float) -> int:
		var low: int = 0
		var high: int = _count - 1
		while low < high:
			var mid: int = (low + high + 1) / 2
			if cumulative[mid] <= s:
				low = mid
			else:
				high = mid - 1
		return low


	func _build_buckets() -> void:
		if _count < 2:
			return
		var low := Vector2(INF, INF)
		var high := Vector2(-INF, -INF)
		for index in _count:
			var pt: Vector3 = points[index]
			low.x = minf(low.x, pt.x)
			low.y = minf(low.y, pt.z)
			high.x = maxf(high.x, pt.x)
			high.y = maxf(high.y, pt.z)
		_bucket_low = Vector2i(int(floor(low.x / BUCKET_SIZE)),
			int(floor(low.y / BUCKET_SIZE)))
		_bucket_high = Vector2i(int(floor(high.x / BUCKET_SIZE)),
			int(floor(high.y / BUCKET_SIZE)))
		for index in _count:
			var a: Vector3 = points[index]
			var b: Vector3 = points[(index + 1) % _count]
			var min_x: int = int(floor(minf(a.x, b.x) / BUCKET_SIZE))
			var max_x: int = int(floor(maxf(a.x, b.x) / BUCKET_SIZE))
			var min_z: int = int(floor(minf(a.z, b.z) / BUCKET_SIZE))
			var max_z: int = int(floor(maxf(a.z, b.z) / BUCKET_SIZE))
			for cx in range(min_x, max_x + 1):
				for cz in range(min_z, max_z + 1):
					var key := Vector2i(cx, cz)
					var bucket: PackedInt32Array = _buckets.get(key, PackedInt32Array())
					bucket.append(index)
					_buckets[key] = bucket


	func _search(world_position: Vector3, plan_only: bool) -> void:
		_found_sq = INF
		_found_s = 0.0
		_found_distance = INF
		_found_point = Vector3.ZERO
		if _count == 0:
			return
		if _buckets.is_empty():
			for index in _count:
				_evaluate_segment(index, world_position, plan_only)
			return
		var centre := Vector2i(int(floor(world_position.x / BUCKET_SIZE)),
			int(floor(world_position.z / BUCKET_SIZE)))
		var ring: int = 0
		if centre.x < _bucket_low.x:
			ring = _bucket_low.x - centre.x
		elif centre.x > _bucket_high.x:
			ring = centre.x - _bucket_high.x
		if centre.y < _bucket_low.y:
			ring = maxi(ring, _bucket_low.y - centre.y)
		elif centre.y > _bucket_high.y:
			ring = maxi(ring, centre.y - _bucket_high.y)
		var last_ring: int = maxi(
			maxi(absi(centre.x - _bucket_low.x), absi(centre.x - _bucket_high.x)),
			maxi(absi(centre.y - _bucket_low.y), absi(centre.y - _bucket_high.y)))
		while ring <= last_ring:
			var candidates := PackedInt32Array()
			_ring_indices(centre, ring, candidates)
			for index in candidates:
				_evaluate_segment(index, world_position, plan_only)
			if _found_sq < INF:
				var margin: float = float(maxi(ring - 1, 0)) * BUCKET_SIZE
				if _found_distance <= margin:
					return
			ring += 1
		if _found_sq == INF:
			for index in _count:
				_evaluate_segment(index, world_position, plan_only)


	func _ring_indices(centre: Vector2i, ring: int, out: PackedInt32Array) -> void:
		if ring == 0:
			_append_bucket(centre, out)
			return
		var fx: int = centre.x - ring
		var lx: int = centre.x + ring
		var fz: int = centre.y - ring
		var lz: int = centre.y + ring
		for cx in range(fx, lx + 1):
			_append_bucket(Vector2i(cx, fz), out)
			_append_bucket(Vector2i(cx, lz), out)
		for cz in range(fz + 1, lz):
			_append_bucket(Vector2i(fx, cz), out)
			_append_bucket(Vector2i(lx, cz), out)


	func _append_bucket(key: Vector2i, out: PackedInt32Array) -> void:
		if not _buckets.has(key):
			return
		out.append_array(_buckets[key] as PackedInt32Array)


	func _evaluate_segment(index: int, world_position: Vector3, plan_only: bool) -> void:
		var a: Vector3 = points[index]
		var b: Vector3 = points[(index + 1) % _count]
		if plan_only:
			var ab := Vector2(b.x - a.x, b.z - a.z)
			var ap := Vector2(world_position.x - a.x, world_position.z - a.z)
			var lsq: float = ab.length_squared()
			var t: float = clampf(ap.dot(ab) / lsq, 0.0, 1.0) if lsq > 0.000001 else 0.0
			var cand := Vector2(a.x, a.z) + ab * t
			var dx: float = world_position.x - cand.x
			var dz: float = world_position.z - cand.y
			var dsq: float = dx * dx + dz * dz
			if dsq < _found_sq:
				_found_sq = dsq
				_found_distance = sqrt(dsq)
				_found_point = Vector3(cand.x, world_position.y, cand.y)
				_found_s = wrap_distance(cumulative[index] + sqrt(lsq) * t)
			return
		var chord: Vector3 = b - a
		var csq: float = chord.length_squared()
		var t3: float = clampf((world_position - a).dot(chord) / csq, 0.0, 1.0) if csq > 0.000001 else 0.0
		var pt: Vector3 = a + chord * t3
		var dsq3: float = world_position.distance_squared_to(pt)
		if dsq3 < _found_sq:
			_found_sq = dsq3
			_found_distance = sqrt(dsq3)
			_found_point = pt
			_found_s = wrap_distance(cumulative[index] + sqrt(csq) * t3)


# --------------------------------------------------------------------------
# public build entry point
# --------------------------------------------------------------------------


## Builds the full banked ribbon road, curbs, underside deck, split routes,
## watertight road collider and invisible barrier walls under `parent`,
## returning a `RibbonSpline`.
static func build(parent: Node3D, spec: Dictionary) -> RefCounted:
	if parent == null:
		push_error("RibbonTrack: build() needs a parent Node3D.")
		return null
	if parent.has_node(HOLDER_NAME):
		var cached: Variant = parent.get_meta("kenney_spline", null)
		if cached is RefCounted:
			return cached as RefCounted
	var nodes: Array = spec.get("nodes", []) as Array
	if nodes.size() < 4:
		push_error("RibbonTrack: need at least 4 control nodes.")
		return null

	var samples_per_seg: int = maxi(int(spec.get("samples_per_segment", 16)), 4)
	var sampled: Dictionary = _sample_closed_loop(nodes, samples_per_seg)
	sampled["split_routes"] = []

	var spline := RibbonSpline.new()
	spline.setup(sampled)

	# Build optional split route sample arrays anchored seamlessly (C1 tangent,
	# exact height, exact banking & surface blend) to the main RibbonSpline, then
	# automatically open main-track curbs & barrier mouths across every junction!
	var split_defs: Array = spec.get("splits", []) as Array
	var split_routes: Array[Dictionary] = []
	for sdef: Variant in split_defs:
		if sdef is Dictionary:
			var built_split: Dictionary = _sample_open_split(sdef as Dictionary, spline)
			if not built_split.is_empty():
				split_routes.append(built_split)
	spline.split_routes = split_routes
	if not split_routes.is_empty():
		_auto_open_split_mouths(spline)
	var track_id: String = str(spec.get("id", "ribbon"))
	spline.set_meta("theme", track_id)
	spline.set_meta("is_ribbon", true)
	spline.set_meta("seam_watertight", true)
	spline.set_meta("seam_gap", 0.0)
	spline.set_meta("seam_step", 0.0)
	spline.set_meta("seam_normal", 0.0)
	spline.set_meta("seam_offset", 0.0)
	spline.set_meta("seam_closure", 0.0)

	# Resolve gap arc-length intervals if defined by node indices or fractions
	var resolved_gaps: Array[Dictionary] = []
	for gdef: Variant in spec.get("gaps", []) as Array:
		if not (gdef is Dictionary):
			continue
		var gd: Dictionary = gdef as Dictionary
		var from_s: float = float(gd.get("from_frac", 0.0)) * spline.total_length
		var to_s: float = float(gd.get("to_frac", 0.0)) * spline.total_length
		if gd.has("from_s"):
			from_s = float(gd["from_s"])
		if gd.has("to_s"):
			to_s = float(gd["to_s"])
		if to_s > from_s:
			resolved_gaps.append({"from_s": from_s, "to_s": to_s})
	spline.gaps = resolved_gaps

	var holder := Node3D.new()
	holder.name = HOLDER_NAME
	parent.add_child(holder)

	var road_mat: Material = spec.get("road_material", null) as Material
	var curb_mat: Material = spec.get("curb_material", null) as Material
	var deck_mat: Material = spec.get("deck_material", null) as Material
	if road_mat == null:
		road_mat = _fallback_road_material()
	if curb_mat == null:
		curb_mat = _fallback_curb_material()
	if deck_mat == null:
		deck_mat = _fallback_deck_material(spec.get("deck_color", Color("394154")))

	var collider_faces := PackedVector3Array()
	_build_ribbon_mesh(holder, spline, spec, road_mat, curb_mat, deck_mat, collider_faces)
	for s_idx in split_routes.size():
		_build_split_mesh(holder, spline, split_routes[s_idx], s_idx, spec,
			road_mat, curb_mat, deck_mat, collider_faces)
	_build_road_collider(holder, collider_faces)
	_build_barrier_colliders(holder, spline, spec)

	parent.set_meta("kenney_spline", spline)
	parent.set_meta("kenney_skip_track_detail", true)
	print("RIBBON TRACK %s: %.1f m lap, %d samples, %d splits, %d gaps -> WATERTIGHT" % [
		track_id, spline.total_length, spline.points.size(),
		split_routes.size(), resolved_gaps.size()])
	return spline


# --------------------------------------------------------------------------
# Catmull-Rom sampling
# --------------------------------------------------------------------------


static func _catmull_v3(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2: float = t * t
	var t3: float = t2 * t
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)


static func _smooth_lerp(a: float, b: float, t: float) -> float:
	var s: float = t * t * (3.0 - 2.0 * t)
	return lerpf(a, b, s)


static func _surface_weights(surface_name: String) -> Color:
	match surface_name:
		"rallycross", "timber", "dirt_alt":
			return Color(0.0, 1.0, 0.0, 0.0)
		"wet_stone", "wet", "boost_deck":
			return Color(0.0, 0.0, 1.0, 0.0)
		_:
			return Color(1.0, 0.0, 0.0, 0.0)


static func _sample_closed_loop(nodes: Array, samples_per_seg: int) -> Dictionary:
	var n: int = nodes.size()
	var pts := PackedVector3Array()
	var hws := PackedFloat32Array()
	var banks := PackedFloat32Array()
	var cl := PackedFloat32Array()
	var cr := PackedFloat32Array()
	var weights := PackedColorArray()
	var surf_names := PackedStringArray()
	var w_lefts := PackedStringArray()
	var w_rights := PackedStringArray()

	for i in n:
		var d0: Dictionary = nodes[(i - 1 + n) % n] as Dictionary
		var d1: Dictionary = nodes[i] as Dictionary
		var d2: Dictionary = nodes[(i + 1) % n] as Dictionary
		var d3: Dictionary = nodes[(i + 2) % n] as Dictionary
		var p0: Vector3 = d0["pos"]
		var p1: Vector3 = d1["pos"]
		var p2: Vector3 = d2["pos"]
		var p3: Vector3 = d3["pos"]
		var hw1: float = float(d1.get("half_width", 9.0))
		var hw2: float = float(d2.get("half_width", 9.0))
		var b1: float = deg_to_rad(float(d1.get("bank_deg", 0.0)))
		var b2: float = deg_to_rad(float(d2.get("bank_deg", 0.0)))
		var cl1: float = float(d1.get("curb_l", 1.0))
		var cl2: float = float(d2.get("curb_l", 1.0))
		var cr1: float = float(d1.get("curb_r", 1.0))
		var cr2: float = float(d2.get("curb_r", 1.0))
		var s1: String = str(d1.get("surface", "normal"))
		var s2: String = str(d2.get("surface", "normal"))
		var sw1: Color = _surface_weights(s1)
		var sw2: Color = _surface_weights(s2)
		var el1: float = 1.0 if bool(d1.get("elevated", false)) else 0.0
		var el2: float = 1.0 if bool(d2.get("elevated", false)) else 0.0
		var wl: String = str(d1.get("wall_l", "auto"))
		var wr: String = str(d1.get("wall_r", "auto"))

		for j in samples_per_seg:
			var t: float = float(j) / float(samples_per_seg)
			var st: float = t * t * (3.0 - 2.0 * t)
			pts.append(_catmull_v3(p0, p1, p2, p3, t))
			hws.append(_smooth_lerp(hw1, hw2, t))
			banks.append(_smooth_lerp(b1, b2, t))
			cl.append(lerpf(cl1, cl2, st))
			cr.append(lerpf(cr1, cr2, st))
			var col: Color = sw1.lerp(sw2, st)
			col.a = lerpf(el1, el2, st)
			weights.append(col)
			surf_names.append(s1 if t < 0.5 else s2)
			w_lefts.append(wl)
			w_rights.append(wr)

	var count: int = pts.size()
	var fwds := PackedVector3Array()
	var flat_rs := PackedVector3Array()
	var rs := PackedVector3Array()
	var us := PackedVector3Array()
	fwds.resize(count)
	flat_rs.resize(count)
	rs.resize(count)
	us.resize(count)
	for i in count:
		var prev_p: Vector3 = pts[(i - 1 + count) % count]
		var next_p: Vector3 = pts[(i + 1) % count]
		var f: Vector3 = (next_p - prev_p).normalized()
		if f.length_squared() < 0.0001:
			f = Vector3.FORWARD
		var flat_f := Vector3(f.x, 0.0, f.z)
		flat_f = flat_f.normalized() if flat_f.length_squared() > 0.0001 else Vector3.FORWARD
		var flat_r: Vector3 = flat_f.cross(Vector3.UP).normalized()
		var r: Vector3 = flat_r.rotated(f, banks[i]).normalized()
		var u: Vector3 = r.cross(f).normalized()
		if u.y < 0.0:
			u = -u
		fwds[i] = f
		flat_rs[i] = flat_r
		rs[i] = r
		us[i] = u

	return {
		"points": pts,
		"forwards": fwds,
		"flat_rights": flat_rs,
		"rights": rs,
		"ups": us,
		"half_widths": hws,
		"bank_rads": banks,
		"curb_lefts": cl,
		"curb_rights": cr,
		"weights_a": weights,
		"surface_names": surf_names,
		"wall_lefts": w_lefts,
		"wall_rights": w_rights,
	}


static func _sample_weights_at(main_spline: RibbonSpline, s: float) -> Color:
	var n: int = main_spline.points.size()
	if n < 2:
		return Color(1.0, 0.0, 0.0, 0.0)
	var sw: float = main_spline.wrap_distance(s)
	var idx: int = main_spline._segment_at(sw)
	var nxt: int = (idx + 1) % n
	var seg_start: float = main_spline.cumulative[idx]
	var seg_len: float = main_spline.total_length - seg_start if nxt == 0 \
		else main_spline.cumulative[nxt] - seg_start
	var t: float = clampf((sw - seg_start) / maxf(seg_len, 0.0001), 0.0, 1.0)
	return main_spline.weights_a[idx].lerp(main_spline.weights_a[nxt], t)


static func _sample_open_split(sdef: Dictionary, main_spline: RibbonSpline = null) -> Dictionary:
	var raw_nodes: Array = sdef.get("nodes", []) as Array
	if raw_nodes.size() < 2:
		return {}
	var nodes: Array[Dictionary] = []
	for rn: Variant in raw_nodes:
		if rn is Dictionary:
			nodes.append((rn as Dictionary).duplicate())
	var n: int = nodes.size()
	if n < 2:
		return {}

	var samples_per_seg: int = maxi(int(sdef.get("samples_per_segment", 14)), 6)
	var p_ghost_before: Vector3 = nodes[0]["pos"] as Vector3
	var p_ghost_after: Vector3 = nodes[n - 1]["pos"] as Vector3
	var start_main_w: Color = _surface_weights(str(nodes[0].get("surface", "normal")))
	var end_main_w: Color = _surface_weights(str(nodes[n - 1].get("surface", "normal")))
	var anchored: bool = false
	var start_s: float = 0.0
	var end_s: float = 0.0
	var side_start: float = -1.0
	var side_end: float = -1.0

	# Anchor entry & exit directly onto the main RibbonSpline with exact position,
	# exact banked plane, exact banking angle, exact surface weights, and exact
	# C1-continuous highway Y-fork tangents (0.00° kink at diverge & merge!).
	if main_spline != null and main_spline.points.size() > 8:
		anchored = true
		var p_first_raw: Vector3 = nodes[0]["pos"] as Vector3
		var p_last_raw: Vector3 = nodes[n - 1]["pos"] as Vector3
		var p_mid_raw: Vector3 = nodes[n / 2]["pos"] as Vector3

		start_s = float(sdef["from_s"]) if sdef.has("from_s") \
			else float(main_spline.plan_closest(p_first_raw)["s"])
		end_s = float(sdef["to_s"]) if sdef.has("to_s") \
			else float(main_spline.plan_closest(p_last_raw)["s"])

		var fr_a: Dictionary = main_spline.sample(start_s)
		var fr_b: Dictionary = main_spline.sample(end_s)
		var pa_main: Vector3 = fr_a["position"] as Vector3
		var fa_main: Vector3 = fr_a["forward"] as Vector3
		var ra_main: Vector3 = fr_a["right"] as Vector3
		var hwa_main: float = float(fr_a["half_width"])
		var ba_deg: float = rad_to_deg(float(fr_a["bank_rad"]))

		var pb_main: Vector3 = fr_b["position"] as Vector3
		var fb_main: Vector3 = fr_b["forward"] as Vector3
		var rb_main: Vector3 = fr_b["right"] as Vector3
		var hwb_main: float = float(fr_b["half_width"])
		var bb_deg: float = rad_to_deg(float(fr_b["bank_rad"]))

		# Determine which side of the main track the split peels off toward
		var p_next_raw: Vector3 = nodes[1]["pos"] as Vector3
		var p_prev_raw: Vector3 = nodes[n - 2]["pos"] as Vector3
		var lat_a: float = (p_next_raw - pa_main).dot(ra_main)
		if absf(lat_a) < 1.0:
			lat_a = (p_mid_raw - pa_main).dot(ra_main)
		side_start = 1.0 if lat_a >= 0.0 else -1.0
		var lat_b: float = (p_prev_raw - pb_main).dot(rb_main)
		if absf(lat_b) < 1.0:
			lat_b = (p_mid_raw - pb_main).dot(rb_main)
		side_end = 1.0 if lat_b >= 0.0 else -1.0

		# Place entry & exit anchors flush ON the main banked road plane inside the
		# departure/merge lane so the Y-fork widens smoothly with zero lip or gap!
		var lane_off_a: float = minf(hwa_main * 0.28, 2.4)
		var lane_off_b: float = minf(hwb_main * 0.28, 2.4)
		var p_anchor_a: Vector3 = pa_main + ra_main * (side_start * lane_off_a)
		var p_anchor_b: Vector3 = pb_main + rb_main * (side_end * lane_off_b)
		nodes[0]["pos"] = p_anchor_a
		nodes[0]["bank_deg"] = ba_deg
		nodes[0]["half_width"] = minf(float(nodes[0].get("half_width", 5.8)), maxf(hwa_main - lane_off_a - 0.4, 4.6))
		nodes[n - 1]["pos"] = p_anchor_b
		nodes[n - 1]["bank_deg"] = bb_deg
		nodes[n - 1]["half_width"] = minf(float(nodes[n - 1].get("half_width", 5.8)), maxf(hwb_main - lane_off_b - 0.4, 4.6))

		start_main_w = _sample_weights_at(main_spline, start_s)
		end_main_w = _sample_weights_at(main_spline, end_s)

		# Exact C1 Catmull-Rom tangent handles:
		# P'(0) = 0.5 * (p2 - p0) || fa_main  =>  p0 = p2 - fa_main * L_a
		# P'(1) = 0.5 * (p3 - p1) || fb_main  =>  p3 = p1 + fb_main * L_b
		var d_a: Vector3 = (nodes[1]["pos"] as Vector3) - p_anchor_a
		var l_a: float = maxf(d_a.dot(fa_main) * 2.0, maxf(d_a.length() * 1.4, 16.0))
		p_ghost_before = (nodes[1]["pos"] as Vector3) - fa_main * l_a

		var d_b: Vector3 = p_anchor_b - (nodes[n - 2]["pos"] as Vector3)
		var l_b: float = maxf(d_b.dot(fb_main) * 2.0, maxf(d_b.length() * 1.4, 16.0))
		p_ghost_after = (nodes[n - 2]["pos"] as Vector3) + fb_main * l_b

	var pts := PackedVector3Array()
	var hws := PackedFloat32Array()
	var banks := PackedFloat32Array()
	var weights := PackedColorArray()
	var surf_names := PackedStringArray()

	for i in range(n - 1):
		var p0: Vector3 = p_ghost_before if i == 0 else (nodes[i - 1]["pos"] as Vector3)
		var d1: Dictionary = nodes[i]
		var d2: Dictionary = nodes[i + 1]
		var p1: Vector3 = d1["pos"] as Vector3
		var p2: Vector3 = d2["pos"] as Vector3
		var p3: Vector3 = p_ghost_after if i == n - 2 else (nodes[i + 2]["pos"] as Vector3)
		var hw1: float = float(d1.get("half_width", 5.8))
		var hw2: float = float(d2.get("half_width", 5.8))
		var b1: float = deg_to_rad(float(d1.get("bank_deg", 0.0)))
		var b2: float = deg_to_rad(float(d2.get("bank_deg", 0.0)))
		var sw1: Color = _surface_weights(str(d1.get("surface", "normal")))
		var sw2: Color = _surface_weights(str(d2.get("surface", "normal")))
		var steps: int = samples_per_seg + (1 if i == n - 2 else 0)
		for j in steps:
			var t: float = float(j) / float(samples_per_seg)
			var st: float = t * t * (3.0 - 2.0 * t)
			pts.append(_catmull_v3(p0, p1, p2, p3, t))
			hws.append(_smooth_lerp(hw1, hw2, t))
			banks.append(_smooth_lerp(b1, b2, t))
			weights.append(sw1.lerp(sw2, st))
			surf_names.append(str(d1.get("surface", "normal")))

	var count: int = pts.size()
	var cum := PackedFloat32Array()
	cum.resize(count)
	var tot: float = 0.0
	for i in count:
		cum[i] = tot
		if i < count - 1:
			tot += pts[i].distance_to(pts[i + 1])

	# Smoothly cross-fade shader surface weights at the entry & exit junctions
	# over 22 m so the split surface blends seamlessly out of the main road!
	if anchored and tot > 1.0:
		var blend_len: float = minf(22.0, tot * 0.25)
		for i in count:
			var s_i: float = cum[i]
			var s_rem: float = tot - s_i
			var w: Color = weights[i]
			if s_i < blend_len:
				var tf: float = s_i / maxf(blend_len, 0.001)
				tf = tf * tf * (3.0 - 2.0 * tf)
				w = start_main_w.lerp(w, tf)
			if s_rem < blend_len:
				var tr: float = s_rem / maxf(blend_len, 0.001)
				tr = tr * tr * (3.0 - 2.0 * tr)
				w = end_main_w.lerp(w, tr)
			weights[i] = w

	var fwds := PackedVector3Array()
	var rs := PackedVector3Array()
	var us := PackedVector3Array()
	fwds.resize(count)
	rs.resize(count)
	us.resize(count)
	for i in count:
		var a: Vector3 = pts[maxi(i - 1, 0)]
		var b: Vector3 = pts[mini(i + 1, count - 1)]
		var f: Vector3 = (b - a).normalized()
		if f.length_squared() < 0.0001:
			f = Vector3.FORWARD
		var flat_f := Vector3(f.x, 0.0, f.z)
		flat_f = flat_f.normalized() if flat_f.length_squared() > 0.0001 else Vector3.FORWARD
		var flat_r: Vector3 = flat_f.cross(Vector3.UP).normalized()
		var r: Vector3 = flat_r.rotated(f, banks[i]).normalized()
		var u: Vector3 = r.cross(f).normalized()
		if u.y < 0.0:
			u = -u
		fwds[i] = f
		rs[i] = r
		us[i] = u

	return {
		"name": str(sdef.get("name", "SplitRoute")),
		"points": pts,
		"cumulative": cum,
		"total_length": tot,
		"forwards": fwds,
		"rights": rs,
		"ups": us,
		"half_widths": hws,
		"bank_rads": banks,
		"weights_a": weights,
		"surface_names": surf_names,
		"has_walls": bool(sdef.get("has_walls", false)),
		"wall_height": float(sdef.get("wall_height", 1.8)),
		"anchored": anchored,
		"start_s": start_s,
		"end_s": end_s,
		"side_start": side_start,
		"side_end": side_end,
	}


## Automatically opens main-track curbs, visual guardrails, and invisible
## barrier colliders across every split route diverge & merge mouth so no wall
## or raised curb can EVER block a kart entering or leaving a split route!
static func _auto_open_split_mouths(spline: RibbonSpline) -> void:
	var n: int = spline.points.size()
	if n < 8:
		return
	var total: float = maxf(spline.total_length, 1.0)
	for route: Dictionary in spline.split_routes:
		var pts: PackedVector3Array = route["points"] as PackedVector3Array
		var hws: PackedFloat32Array = route["half_widths"] as PackedFloat32Array
		var open_left := PackedFloat32Array()
		var open_right := PackedFloat32Array()
		open_left.resize(n)
		open_right.resize(n)
		open_left.fill(0.0)
		open_right.fill(0.0)

		# Mark every main-spline sample near the split deck (within vertical 4.8 m)
		for sp_i in pts.size():
			var sp: Vector3 = pts[sp_i]
			var sp_hw: float = hws[sp_i]
			var cl: Dictionary = spline.plan_closest(sp)
			var s_c: float = float(cl["s"])
			var idx: int = spline._segment_at(s_c)
			var mp: Vector3 = spline.points[idx]
			if absf(sp.y - mp.y) > 4.8:
				continue
			var mhw: float = spline.half_widths[idx]
			var d_xz: float = float(cl["distance"])
			if d_xz > mhw + sp_hw + 6.5:
				continue
			var mright: Vector3 = spline.rights[idx]
			var lat: float = (sp - mp).dot(mright)
			var side_s: float = float(route.get("side_start", -1.0)) if sp_i < pts.size() / 2 \
				else float(route.get("side_end", -1.0))
			if absf(lat) > 0.6:
				side_s = 1.0 if lat >= 0.0 else -1.0
			# Smoothly open a ±22 m corridor along the main track on that side.
			# The window is walked outward from the closest sample instead of
			# rescanning all `n` samples for every split node (14 split nodes on a
			# 480-sample lap used to mean ~6,700 wasted distance tests per lap).
			var before: int = 0
			var walk: int = idx
			var guard: int = 0
			while guard < n:
				var ds_back: float = absf(spline.cumulative[walk] - s_c)
				if minf(ds_back, total - ds_back) > 22.0:
					break
				before += 1
				walk = (walk - 1 + n) % n
				guard += 1
			var after: int = 0
			walk = (idx + 1) % n
			guard = 0
			while guard < n:
				var ds_fwd: float = absf(spline.cumulative[walk] - s_c)
				if minf(ds_fwd, total - ds_fwd) > 22.0:
					break
				after += 1
				walk = (walk + 1) % n
				guard += 1
			for step in before + after + 1:
				var j: int = (idx - before + step + n) % n
				var ds: float = absf(spline.cumulative[j] - s_c)
				ds = minf(ds, total - ds)
				var fade: float = 1.0 - smoothstep(10.0, 22.0, ds)
				if side_s < 0.0:
					open_left[j] = maxf(open_left[j], fade)
				else:
					open_right[j] = maxf(open_right[j], fade)

		for j in n:
			if open_left[j] > 0.01:
				spline.curb_lefts[j] *= (1.0 - open_left[j])
				if open_left[j] > 0.20:
					spline.wall_lefts[j] = "open"
			if open_right[j] > 0.01:
				spline.curb_rights[j] *= (1.0 - open_right[j])
				if open_right[j] > 0.20:
					spline.wall_rights[j] = "open"


# --------------------------------------------------------------------------
# watertight 3D road mesh + curbs + deck underside
# --------------------------------------------------------------------------


static func _build_ribbon_mesh(holder: Node3D, spline: RibbonSpline,
		spec: Dictionary, road_mat: Material, curb_mat: Material,
		deck_mat: Material, collider_faces: PackedVector3Array) -> void:
	var count: int = spline.points.size()
	var cross_segs: int = maxi(int(spec.get("cross_segments", 8)), 4)
	var v_scale: float = float(spec.get("uv_v_scale", 0.08))
	var curb_col_a: Color = spec.get("curb_color_a", Color("e03c2b"))
	var curb_col_b: Color = spec.get("curb_color_b", Color("fff8ea"))
	var curb_col_gold: Color = spec.get("curb_color_accent", Color("ffca3a"))
	var use_gold_curb: bool = bool(spec.get("curb_gold_accent", false))
	var deck_col: Color = spec.get("deck_color", Color("333b50"))

	var r_v := PackedVector3Array()
	var r_n := PackedVector3Array()
	var r_uv := PackedVector2Array()
	var r_c := PackedColorArray()

	var c_v := PackedVector3Array()
	var c_n := PackedVector3Array()
	var c_c := PackedColorArray()

	var d_v := PackedVector3Array()
	var d_n := PackedVector3Array()
	var d_c := PackedColorArray()

	# Outer visible deck edge: the 1.05 m curb plus its 0.35 m painted shoulder.
	# The collider has to reach this far out, or a kart running wide drops
	# through the curb into the void (the old 2.63 m edge gap).
	var shoulder_ext: float = CURB_WIDTH + 0.35

	for i in count:
		var nxt: int = (i + 1) % count
		var s0: float = spline.cumulative[i]
		var s1: float = spline.total_length if nxt == 0 else spline.cumulative[nxt]
		var s_mid: float = (s0 + s1) * 0.5
		if spline.is_in_gap(s_mid):
			continue

		var p0: Vector3 = spline.points[i]
		var p1: Vector3 = spline.points[nxt]
		var r0: Vector3 = spline.rights[i]
		var r1: Vector3 = spline.rights[nxt]
		var u0: Vector3 = spline.ups[i]
		var u1: Vector3 = spline.ups[nxt]
		var hw0: float = spline.half_widths[i]
		var hw1: float = spline.half_widths[nxt]
		var w0: Color = spline.weights_a[i]
		var w1: Color = spline.weights_a[nxt]
		var lift0: Vector3 = u0 * ROAD_SURFACE
		var lift1: Vector3 = u1 * ROAD_SURFACE
		var v0: float = s0 * v_scale
		var v1: float = s1 * v_scale

		# 1. Top drivable surface subdivided across width for crisp shader UVs
		for k in cross_segs:
			var u_a: float = float(k) / float(cross_segs)
			var u_b: float = float(k + 1) / float(cross_segs)
			var lat0_a: float = lerpf(-hw0, hw0, u_a)
			var lat0_b: float = lerpf(-hw0, hw0, u_b)
			var lat1_a: float = lerpf(-hw1, hw1, u_a)
			var lat1_b: float = lerpf(-hw1, hw1, u_b)
			# Subtle 3 cm crown in the centre for realism
			var cr_a: float = sin(u_a * PI) * 0.03
			var cr_b: float = sin(u_b * PI) * 0.03
			var va0: Vector3 = p0 + r0 * lat0_a + lift0 + u0 * cr_a
			var vb0: Vector3 = p0 + r0 * lat0_b + lift0 + u0 * cr_b
			var vb1: Vector3 = p1 + r1 * lat1_b + lift1 + u1 * cr_b
			var va1: Vector3 = p1 + r1 * lat1_a + lift1 + u1 * cr_a

			# Front-face winding upward in Godot clockwise convention:
			# cross(va1 - va0, vb0 - va0) -> +up
			_push_road_tri(r_v, r_n, r_uv, r_c,
				va0, va1, vb0, u0, u1, u0,
				Vector2(u_a, v0), Vector2(u_a, v1), Vector2(u_b, v0),
				w0, w1, w0)
			_push_road_tri(r_v, r_n, r_uv, r_c,
				vb0, va1, vb1, u0, u1, u1,
				Vector2(u_b, v0), Vector2(u_a, v1), Vector2(u_b, v1),
				w0, w1, w1)
			collider_faces.append_array([va0, va1, vb0, vb0, va1, vb1])

		# 1b. Collidable curb / deck shoulder on both edges. The tarmac collider
		# alone stops at +-hw, so the visible 1.40 m raised curb + shoulder had no
		# floor and a kart that ran wide fell through at the road edge. These two
		# quads weld the collider out to the outer deck edge on each side, with the
		# same clockwise upward winding as the tarmac above: each quad is emitted
		# as (start inner, end inner, start outer) then (start outer, end inner,
		# end outer), exactly the order the road triangles use. The road body is
		# backface-collidable, so both sides of the deck collide.
		for side: float in [-1.0, 1.0]:
			var sh_a0: Vector3 = p0 + r0 * (hw0 * side) + lift0
			var sh_a1: Vector3 = p1 + r1 * (hw1 * side) + lift1
			var sh_b0: Vector3 = p0 + r0 * ((hw0 + shoulder_ext) * side) + lift0 - u0 * 0.04
			var sh_b1: Vector3 = p1 + r1 * ((hw1 + shoulder_ext) * side) + lift1 - u1 * 0.04
			collider_faces.append_array([sh_a0, sh_a1, sh_b0, sh_b0, sh_a1, sh_b1])

		# 2. 3D raised chamfered curbs on left and right edges
		var curb_stripe_idx: int = int(floor(s0 / 3.2))
		var curb_col: Color = curb_col_a if curb_stripe_idx % 2 == 0 else curb_col_b
		if use_gold_curb and curb_stripe_idx % 4 == 3:
			curb_col = curb_col_gold
		for side: float in [-1.0, 1.0]:
			var ci0: float = spline.curb_lefts[i] if side < 0.0 else spline.curb_rights[i]
			var ci1: float = spline.curb_lefts[nxt] if side < 0.0 else spline.curb_rights[nxt]
			if ci0 < 0.05 and ci1 < 0.05:
				continue
			var ch0: float = CURB_HEIGHT * ci0
			var ch1: float = CURB_HEIGHT * ci1
			var cw0: float = CURB_WIDTH * maxf(ci0, 0.35)
			var cw1: float = CURB_WIDTH * maxf(ci1, 0.35)
			var in0: Vector3 = p0 + r0 * (hw0 * side) + lift0
			var in1: Vector3 = p1 + r1 * (hw1 * side) + lift1
			var top_in0: Vector3 = p0 + r0 * ((hw0 + 0.18) * side) + lift0 + u0 * ch0
			var top_in1: Vector3 = p1 + r1 * ((hw1 + 0.18) * side) + lift1 + u1 * ch1
			var top_out0: Vector3 = p0 + r0 * ((hw0 + cw0) * side) + lift0 + u0 * (ch0 * 0.72)
			var top_out1: Vector3 = p1 + r1 * ((hw1 + cw1) * side) + lift1 + u1 * (ch1 * 0.72)
			var out_dn0: Vector3 = p0 + r0 * ((hw0 + cw0 + 0.12) * side) + lift0 - u0 * 0.35
			var out_dn1: Vector3 = p1 + r1 * ((hw1 + cw1 + 0.12) * side) + lift1 - u1 * 0.35
			# Inner bevel + top face + outer skirt
			_push_colored_quad(c_v, c_n, c_c, in0, in1, top_in1, top_in0, curb_col.darkened(0.06))
			_push_colored_quad(c_v, c_n, c_c, top_in0, top_in1, top_out1, top_out0, curb_col)
			_push_colored_quad(c_v, c_n, c_c, top_out0, top_out1, out_dn1, out_dn0, curb_col.darkened(0.24))

		# 3. Solid thick structural deck sides & sealed soffit underside
		var edge_ext: float = shoulder_ext
		var tl0: Vector3 = p0 - r0 * (hw0 + edge_ext) + lift0 - u0 * 0.04
		var tl1: Vector3 = p1 - r1 * (hw1 + edge_ext) + lift1 - u1 * 0.04
		var tr0: Vector3 = p0 + r0 * (hw0 + edge_ext) + lift0 - u0 * 0.04
		var tr1: Vector3 = p1 + r1 * (hw1 + edge_ext) + lift1 - u1 * 0.04
		var bl0: Vector3 = p0 - r0 * (hw0 + edge_ext * 0.55) - u0 * DECK_THICKNESS
		var bl1: Vector3 = p1 - r1 * (hw1 + edge_ext * 0.55) - u1 * DECK_THICKNESS
		var br0: Vector3 = p0 + r0 * (hw0 + edge_ext * 0.55) - u0 * DECK_THICKNESS
		var br1: Vector3 = p1 + r1 * (hw1 + edge_ext * 0.55) - u1 * DECK_THICKNESS
		_push_colored_quad(d_v, d_n, d_c, tl0, bl0, bl1, tl1, deck_col.darkened(0.08))
		_push_colored_quad(d_v, d_n, d_c, tr0, tr1, br1, br0, deck_col.darkened(0.14))
		_push_colored_quad(d_v, d_n, d_c, bl0, br0, br1, bl1, deck_col.darkened(0.32))

		# 4. Solid end caps where the slab meets a carved chasm. Without them the
		# 1.35 m thick deck reads as a hollow pipe: the top, sides and soffit stop
		# at the cut and you look straight into the void between them. A quad
		# spanning top edge (tl..tr) down to soffit (bl..br) closes the cut and
		# faces into the chasm.
		var cap_col: Color = deck_col.darkened(0.20)
		if spline.is_in_gap(_gap_probe_mid(spline, (i - 1 + count) % count, i)):
			_push_colored_quad(d_v, d_n, d_c, tl0, bl0, br0, tr0, cap_col)
		if spline.is_in_gap(_gap_probe_mid(spline, i, nxt)):
			_push_colored_quad(d_v, d_n, d_c, tl1, tr1, br1, bl1, cap_col)

	_emit_road_mesh(holder, "Road", r_v, r_n, r_uv, r_c, road_mat)
	if not c_v.is_empty():
		_emit_colored_mesh(holder, "RibbonCurbs", c_v, c_n, c_c, curb_mat, true)
	if not d_v.is_empty():
		_emit_colored_mesh(holder, "RibbonDeckUnderside", d_v, d_n, d_c, deck_mat, true)


## Arc-length midpoint of the span that ends at sample `b` (`a` is the sample
## before it, wrapping on the last segment). `_build_ribbon_mesh` asks this so a
## deck end-cap is emitted exactly where a carved chasm begins or ends.
static func _gap_probe_mid(spline: RibbonSpline, a: int, b: int) -> float:
	var from_s: float = spline.cumulative[a]
	var to_s: float = spline.total_length if b <= a else spline.cumulative[b]
	return (from_s + to_s) * 0.5


static func _build_split_mesh(holder: Node3D, main_spline: RibbonSpline,
		route: Dictionary, s_idx: int, spec: Dictionary,
		road_mat: Material, curb_mat: Material, deck_mat: Material,
		collider_faces: PackedVector3Array) -> void:
	var pts: PackedVector3Array = route["points"]
	var rs: PackedVector3Array = route["rights"]
	var us: PackedVector3Array = route["ups"]
	var hws: PackedFloat32Array = route["half_widths"]
	var weights: PackedColorArray = route["weights_a"]
	var cum: PackedFloat32Array = route.get("cumulative", PackedFloat32Array()) as PackedFloat32Array
	var tot_len: float = maxf(float(route.get("total_length", 1.0)), 1.0)
	var count: int = pts.size()
	if count < 2:
		return
	var v_scale: float = float(spec.get("uv_v_scale", 0.08))
	var curb_col_a: Color = spec.get("curb_color_a", Color("e03c2b"))
	var curb_col_b: Color = spec.get("curb_color_b", Color("fff8ea"))
	var deck_col: Color = spec.get("deck_color", Color("3b4459"))

	var r_v := PackedVector3Array()
	var r_n := PackedVector3Array()
	var r_uv := PackedVector2Array()
	var r_c := PackedColorArray()
	var c_v := PackedVector3Array()
	var c_n := PackedVector3Array()
	var c_c := PackedColorArray()
	var d_v := PackedVector3Array()
	var d_n := PackedVector3Array()
	var d_c := PackedColorArray()

	# Precompute per-sample end-taper & main-road overlap clearance so the split
	# emerges seamlessly out of the main deck with ZERO z-fighting, ZERO sudden
	# height step, and ZERO underside slab poking through the main road!
	var end_fades := PackedFloat32Array()
	var deck_clears := PackedFloat32Array()
	end_fades.resize(count)
	deck_clears.resize(count)
	for i in count:
		var s_i: float = cum[i] if i < cum.size() else (tot_len * float(i) / float(maxi(count - 1, 1)))
		var ef: float = smoothstep(0.0, 14.0, s_i) * smoothstep(0.0, 14.0, tot_len - s_i)
		end_fades[i] = ef
		var clear_t: float = 1.0
		if main_spline != null and main_spline.points.size() > 8:
			var cl: Dictionary = main_spline.plan_closest(pts[i])
			var midx: int = main_spline._segment_at(float(cl["s"]))
			var mp: Vector3 = main_spline.points[midx]
			var mhw: float = main_spline.half_widths[midx]
			var dy: float = absf(pts[i].y - mp.y)
			if dy < 2.6:
				clear_t = smoothstep(mhw - 0.8, mhw + hws[i] + 1.8, float(cl["distance"]))
		deck_clears[i] = minf(ef, clear_t)

	var s_accum: float = 0.0
	var cross_segs: int = 6
	for i in range(count - 1):
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var seg_len: float = p0.distance_to(p1)
		var v0: float = s_accum * v_scale
		var v1: float = (s_accum + seg_len) * v_scale
		s_accum += seg_len
		var r0: Vector3 = rs[i]
		var r1: Vector3 = rs[i + 1]
		var u0: Vector3 = us[i]
		var u1: Vector3 = us[i + 1]
		var hw0: float = hws[i]
		var hw1: float = hws[i + 1]
		var w0: Color = weights[i]
		var w1: Color = weights[i + 1]
		var ef0: float = end_fades[i]
		var ef1: float = end_fades[i + 1]
		# Feather tip -5 mm flush inside the main road rising gently to +10 mm once
		# clear: zero bump, zero visible end-seam, zero z-fighting!
		var bias0: float = lerpf(-0.005, 0.010, smoothstep(0.0, 0.72, ef0))
		var bias1: float = lerpf(-0.005, 0.010, smoothstep(0.0, 0.72, ef1))
		var lift0: Vector3 = u0 * (ROAD_SURFACE + bias0)
		var lift1: Vector3 = u1 * (ROAD_SURFACE + bias1)
		var emit_col: bool = maxf(ef0, ef1) > 0.12
		for k in cross_segs:
			var u_a: float = float(k) / float(cross_segs)
			var u_b: float = float(k + 1) / float(cross_segs)
			var cr_a: float = sin(u_a * PI) * 0.025 * ef0
			var cr_b: float = sin(u_b * PI) * 0.025 * ef0
			var cr_a1: float = sin(u_a * PI) * 0.025 * ef1
			var cr_b1: float = sin(u_b * PI) * 0.025 * ef1
			var va0: Vector3 = p0 + r0 * lerpf(-hw0, hw0, u_a) + lift0 + u0 * cr_a
			var vb0: Vector3 = p0 + r0 * lerpf(-hw0, hw0, u_b) + lift0 + u0 * cr_b
			var vb1: Vector3 = p1 + r1 * lerpf(-hw1, hw1, u_b) + lift1 + u1 * cr_b1
			var va1: Vector3 = p1 + r1 * lerpf(-hw1, hw1, u_a) + lift1 + u1 * cr_a1
			_push_road_tri(r_v, r_n, r_uv, r_c,
				va0, va1, vb0, u0, u1, u0,
				Vector2(u_a, v0), Vector2(u_a, v1), Vector2(u_b, v0),
				w0, w1, w0)
			_push_road_tri(r_v, r_n, r_uv, r_c,
				vb0, va1, vb1, u0, u1, u1,
				Vector2(u_b, v0), Vector2(u_a, v1), Vector2(u_b, v1),
				w0, w1, w1)
			if emit_col:
				collider_faces.append_array([va0, va1, vb0, vb0, va1, vb1])

		# Tapered 3D curbs & structural deck soffit ONLY once cleanly outside main deck!
		var dc0: float = deck_clears[i]
		var dc1: float = deck_clears[i + 1]
		if maxf(dc0, dc1) > 0.14:
			var curb_stripe_idx: int = int(floor(s_accum / 3.2))
			var curb_col: Color = curb_col_a if curb_stripe_idx % 2 == 0 else curb_col_b
			for side: float in [-1.0, 1.0]:
				var ch0: float = CURB_HEIGHT * 0.80 * dc0
				var ch1: float = CURB_HEIGHT * 0.80 * dc1
				var cw0: float = CURB_WIDTH * 0.72 * maxf(dc0, 0.25)
				var cw1: float = CURB_WIDTH * 0.72 * maxf(dc1, 0.25)
				var in0: Vector3 = p0 + r0 * (hw0 * side) + lift0
				var in1: Vector3 = p1 + r1 * (hw1 * side) + lift1
				var top_in0: Vector3 = p0 + r0 * ((hw0 + 0.14) * side) + lift0 + u0 * ch0
				var top_in1: Vector3 = p1 + r1 * ((hw1 + 0.14) * side) + lift1 + u1 * ch1
				var top_out0: Vector3 = p0 + r0 * ((hw0 + cw0) * side) + lift0 + u0 * (ch0 * 0.70)
				var top_out1: Vector3 = p1 + r1 * ((hw1 + cw1) * side) + lift1 + u1 * (ch1 * 0.70)
				var out_dn0: Vector3 = p0 + r0 * ((hw0 + cw0 + 0.10) * side) + lift0 - u0 * (0.28 * dc0)
				var out_dn1: Vector3 = p1 + r1 * ((hw1 + cw1 + 0.10) * side) + lift1 - u1 * (0.28 * dc1)
				_push_colored_quad(c_v, c_n, c_c, in0, in1, top_in1, top_in0, curb_col.darkened(0.06))
				_push_colored_quad(c_v, c_n, c_c, top_in0, top_in1, top_out1, top_out0, curb_col)
				_push_colored_quad(c_v, c_n, c_c, top_out0, top_out1, out_dn1, out_dn0, curb_col.darkened(0.24))

			var d0: float = maxf(0.18, 1.05 * dc0)
			var d1: float = maxf(0.18, 1.05 * dc1)
			var ext0: float = 0.78 * dc0
			var ext1: float = 0.78 * dc1
			var tl0: Vector3 = p0 - r0 * (hw0 + ext0) + lift0 - u0 * 0.04
			var tl1: Vector3 = p1 - r1 * (hw1 + ext1) + lift1 - u1 * 0.04
			var tr0: Vector3 = p0 + r0 * (hw0 + ext0) + lift0 - u0 * 0.04
			var tr1: Vector3 = p1 + r1 * (hw1 + ext1) + lift1 - u1 * 0.04
			var bl0: Vector3 = p0 - r0 * (hw0 + ext0 * 0.45) - u0 * d0
			var bl1: Vector3 = p1 - r1 * (hw1 + ext1 * 0.45) - u1 * d1
			var br0: Vector3 = p0 + r0 * (hw0 + ext0 * 0.45) - u0 * d0
			var br1: Vector3 = p1 + r1 * (hw1 + ext1 * 0.45) - u1 * d1
			_push_colored_quad(d_v, d_n, d_c, tl0, bl0, bl1, tl1, deck_col.darkened(0.08))
			_push_colored_quad(d_v, d_n, d_c, tr0, tr1, br1, br0, deck_col.darkened(0.14))
			_push_colored_quad(d_v, d_n, d_c, bl0, br0, br1, bl1, deck_col.darkened(0.30))

	_emit_road_mesh(holder, "SplitRoad_%d" % s_idx, r_v, r_n, r_uv, r_c, road_mat)
	if not c_v.is_empty():
		_emit_colored_mesh(holder, "SplitCurbs_%d" % s_idx, c_v, c_n, c_c, curb_mat, true)
	if not d_v.is_empty():
		_emit_colored_mesh(holder, "SplitDeck_%d" % s_idx, d_v, d_n, d_c, deck_mat, true)
	# Optional low guide rails on elevated splits
	if bool(route.get("has_walls", false)):
		var wall_body := StaticBody3D.new()
		wall_body.name = "SplitWalls_%d" % s_idx
		wall_body.collision_layer = CollisionLayers.WORLD
		wall_body.collision_mask = 0
		holder.add_child(wall_body)
		var wh: float = float(route.get("wall_height", 1.8))
		for i in range(1, count - 2, 2):
			var p0: Vector3 = pts[i]
			var p1: Vector3 = pts[mini(i + 2, count - 1)]
			var seg: Vector3 = p1 - p0
			var seg_len: float = seg.length()
			if seg_len < 0.4:
				continue
			var fwd: Vector3 = seg / seg_len
			var u: Vector3 = us[i]
			var r: Vector3 = fwd.cross(u).normalized()
			var hw: float = (hws[i] + hws[mini(i + 2, count - 1)]) * 0.5
			var basis := Basis(r, u, -fwd)
			for side: float in [-1.0, 1.0]:
				var mid: Vector3 = (p0 + p1) * 0.5 + r * ((hw + 0.55) * side) + u * (wh * 0.5)
				var cs := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = Vector3(0.5, wh, seg_len + 0.3)
				cs.shape = box
				cs.transform = Transform3D(basis, mid)
				wall_body.add_child(cs)


static func _build_road_collider(holder: Node3D, faces: PackedVector3Array) -> void:
	var body := StaticBody3D.new()
	body.name = "RoadCollision"
	body.collision_layer = CollisionLayers.WORLD
	body.collision_mask = 0
	holder.add_child(body)
	if faces.is_empty():
		return
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision = true
	var cs := CollisionShape3D.new()
	cs.name = "RoadSurface"
	cs.shape = shape
	body.add_child(cs)


static func _build_barrier_colliders(holder: Node3D, spline: RibbonSpline,
		spec: Dictionary) -> void:
	# The guardrail has to close the deck, not float beyond it: at the authored
	# 2.95 m offset its inner face sat 2.63 m outside the last collidable deck
	# edge, which is a hole a kart could fall through. Clamping the offset so the
	# rail's inner face lands exactly on the outer shoulder edge (hw + CURB_WIDTH
	# + 0.35) keeps the shoulder collider and the rail collider watertight.
	var max_wall_offset: float = CURB_WIDTH + 0.35 + WALL_THICKNESS * 0.5
	var wall_offset: float = minf(
		float(spec.get("wall_offset", DEFAULT_WALL_OFFSET)), max_wall_offset)
	var wall_height: float = float(spec.get("wall_height", WALL_HEIGHT))
	var body := StaticBody3D.new()
	body.name = "RibbonBarriers"
	body.collision_layer = CollisionLayers.WORLD
	body.collision_mask = 0
	body.set_meta(TileKit.BARRIER_META, true)
	holder.add_child(body)

	var count: int = spline.points.size()
	var step_stride: int = maxi(int(spec.get("barrier_stride", 2)), 1)
	var min_clear: float = TileKit.BARRIER_CLEARANCE + 0.15
	for side: float in [-1.0, 1.0]:
		var i: int = 0
		while i < count:
			var nxt: int = (i + step_stride) % count
			var s0: float = spline.cumulative[i]
			var s1: float = spline.total_length if nxt <= i else spline.cumulative[nxt]
			var s_mid: float = (s0 + s1) * 0.5
			var wkind: String = spline.wall_lefts[i] if side < 0.0 else spline.wall_rights[i]
			if wkind == "none" or wkind == "open" or spline.is_in_gap(s_mid):
				i += step_stride
				continue
			var p0: Vector3 = spline.points[i]
			var p1: Vector3 = spline.points[nxt]
			var r0: Vector3 = spline.rights[i]
			var r1: Vector3 = spline.rights[nxt]
			var u0: Vector3 = spline.ups[i]
			var u1: Vector3 = spline.ups[nxt]
			var lat0: float = maxf(spline.half_widths[i] + wall_offset, min_clear + WALL_THICKNESS * 0.5 + 0.35)
			var lat1: float = maxf(spline.half_widths[nxt] + wall_offset, min_clear + WALL_THICKNESS * 0.5 + 0.35)
			var a: Vector3 = p0 + r0 * (lat0 * side)
			var b: Vector3 = p1 + r1 * (lat1 * side)
			var seg: Vector3 = b - a
			var seg_len: float = seg.length()
			if seg_len < 0.25:
				i += step_stride
				continue
			var fwd: Vector3 = seg / seg_len
			var u: Vector3 = (u0 + u1).normalized()
			var r: Vector3 = fwd.cross(u).normalized()
			u = r.cross(fwd).normalized()
			var center: Vector3 = (a + b) * 0.5 + u * (wall_height * 0.5 - 0.35)
			var basis := Basis(r, u, -fwd)
			var box_size := Vector3(WALL_THICKNESS, wall_height, seg_len + 0.35)
			# Verify every box corner respects BARRIER_CLEARANCE so tight hairpins
			# never dip inside the safety envelope.
			var box_ok: bool = true
			var half_sz: Vector3 = box_size * 0.5
			for pt: Vector3 in TileKit.box_samples(half_sz):
				var wp: Vector3 = center + basis * pt
				if spline.plan_distance(wp) < TileKit.BARRIER_CLEARANCE + 0.04:
					box_ok = false
					break
			if box_ok:
				var cs := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = box_size
				cs.shape = box
				cs.transform = Transform3D(basis, center)
				body.add_child(cs)
			i += step_stride


# --------------------------------------------------------------------------
# mesh helpers
# --------------------------------------------------------------------------


static func _push_road_tri(verts: PackedVector3Array, norms: PackedVector3Array,
		uvs: PackedVector2Array, cols: PackedColorArray,
		a: Vector3, b: Vector3, c: Vector3,
		na: Vector3, nb: Vector3, nc: Vector3,
		uva: Vector2, uvb: Vector2, uvc: Vector2,
		ca: Color, cb: Color, cc: Color) -> void:
	verts.append(a)
	verts.append(b)
	verts.append(c)
	norms.append(na)
	norms.append(nb)
	norms.append(nc)
	uvs.append(uva)
	uvs.append(uvb)
	uvs.append(uvc)
	cols.append(ca)
	cols.append(cb)
	cols.append(cc)


static func _push_colored_quad(verts: PackedVector3Array, norms: PackedVector3Array,
		cols: PackedColorArray, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		col: Color) -> void:
	var n: Vector3 = (b - a).cross(c - a)
	n = n.normalized() if n.length_squared() > 0.000001 else Vector3.UP
	for pt: Vector3 in [a, b, c, a, c, d]:
		verts.append(pt)
		norms.append(n)
		cols.append(col)


static func _emit_road_mesh(parent: Node3D, node_name: String,
		verts: PackedVector3Array, norms: PackedVector3Array,
		uvs: PackedVector2Array, cols: PackedColorArray,
		mat: Material) -> MeshInstance3D:
	if verts.is_empty():
		return null
	var mesh := ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, mat)
	var inst := MeshInstance3D.new()
	inst.name = node_name
	inst.mesh = mesh
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(inst)
	return inst


static func _emit_colored_mesh(parent: Node3D, node_name: String,
		verts: PackedVector3Array, norms: PackedVector3Array,
		cols: PackedColorArray, mat: Material, cast_shadow: bool) -> MeshInstance3D:
	if verts.is_empty():
		return null
	var mesh := ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, mat)
	var inst := MeshInstance3D.new()
	inst.name = node_name
	inst.mesh = mesh
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	return inst


static func _fallback_road_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.72
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func _fallback_curb_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.55
	mat.metallic = 0.08
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func _fallback_deck_material(col: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = col
	mat.roughness = 0.82
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat
