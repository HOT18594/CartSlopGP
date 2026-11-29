extends Control
## Zenless Zone Zero–style horizontal-scroll Garage (Cart Slop GP).
##
## Layout contract (authored at 1280x720, every anchor scales cleanly to 1080p):
##   - Full-bleed live 3D showroom stage (glowing pit-bay floor shader, brushed
##     turntable, vehicle-accented inner neon ring, counter-rotating outer
##     tech-ring, curved paddock wall, softboxes, motes).
##   - Unobstructed 3D hero framed inside the LEFT open bay (0 .. vw - 576).
##   - Ultra-minimal floating header (GARAGE + index capsule + BACK).
##   - Floating bottom-left typographic identity strip drawn straight over the
##     studio floor (no boxy panel, no left colour stripe).
##   - RIGHT dock (556 px): capsule tab bar (RIDES / SPECS & TUNE), a
##     horizontally scrolling 2-row slanted parallelogram portrait wall built
##     from real rendered 3D thumbnails, then the primary launch row.
##
## PERMANENT DESIGN RULES (do not regress):
##   1. ZERO coloured left-edge borders / vertical accent stripes anywhere. Not
##      on cards, plates, panels, tabs or headers. Ever.
##   2. The portrait wall scrolls horizontally and every card in both rows is
##      parallel and horizontally even (no cascade / staircase offsets).
##   3. Active card = bold full-perimeter 5 px electric lime slanted frame that
##      wraps all four edges, 1.045x lift and z_index 10.

const UiAnim := preload("res://scripts/ui/ui_anim.gd")
const StatBar := preload("res://scripts/ui/stat_bar.gd")
const Catalog := preload("res://scripts/vehicles/vehicle_catalog.gd")
const VehicleVisual := preload("res://scripts/vehicles/vehicle_visual.gd")
const UiPalette := preload("res://scripts/ui/ui_palette.gd")
const CandyButton := preload("res://scripts/ui/candy_button.gd")
const GARAGE_FLOOR_SHADER: Shader = preload("res://assets/materials/garage_floor.gdshader")

const TITLE_FONT: Font = preload("res://assets/ui/fonts/LuckiestGuy-Regular.ttf")
const BODY_FONT: Font = preload("res://assets/ui/fonts/Fredoka-Bold.ttf")

const SFX_CLICK: AudioStream = preload("res://assets/audio/sfx/ui/ui_click.wav")
const SFX_IGNITE: AudioStream = preload("res://assets/audio/sfx/boost/boost_ignite.wav")
const SFX_CHIME: AudioStream = preload("res://assets/audio/sfx/fun/drift_chime.wav")
const SFX_HEAVY: AudioStream = preload("res://assets/audio/sfx/impacts/impact_heavy.ogg")

const DRIVE_SCENE: String = "res://scenes/sandbox/sandbox.tscn"
const BACK_SCENE: String = "res://scenes/ui/main_menu.tscn"

# --------------------------------------------------------------------------
# ZZZ garage design tokens (graphite studio + electric lime highlight).
# --------------------------------------------------------------------------
const LIME: Color = Color("dcff26") ## Signature active/selected frame colour.
const LEMON: Color = Color("ffd22e")
const INK_DEEP: Color = Color("111322") ## Thick display-type ink outline.
const ICE: Color = Color("b4bfd8") ## Muted cool-white body copy.
const SLATE: Color = Color("6f7a99") ## Muted uppercase micro-labels.
const CARD_FILL: Color = Color(0.080, 0.090, 0.150, 0.96)
const CARD_BORDER: Color = Color("22273a")
const PANEL_FILL: Color = Color(0.065, 0.075, 0.135, 0.92)
const PANEL_RIM: Color = Color(0.62, 0.70, 0.86, 0.30)

# --------------------------------------------------------------------------
# Geometry (design pixels at 1280x720).
# --------------------------------------------------------------------------
const DOCK_W: float = 556.0 ## Right portrait-wall column width.
const DOCK_LEFT: float = 576.0 ## vw - DOCK_LEFT == dock's left edge.
const CARD_W: float = 174.0
const CARD_H: float = 212.0
const CARD_GAP: float = 10.0
const ROW_GAP: float = 12.0
const MAIN_H: float = 460.0

const THUMB_W: int = 220
const THUMB_H: int = 260
const THUMB_FOV: float = 32.0
const THUMB_AZIMUTH: float = 34.0
const THUMB_FILL: float = 0.86
## Illustrated card art (primary portrait art for the ZZZ wall).
const ILLUSTRATED_CARD_DIR: String = "res://assets/ui/art/vehicles/"

const STATS: Array[Dictionary] = [
	{"key": "top_speed", "label": "SPEED", "color": UiPalette.YELLOW},
	{"key": "accel", "label": "ACCEL", "color": UiPalette.RED},
	{"key": "steering", "label": "HANDLING", "color": UiPalette.CYAN},
	{"key": "grip", "label": "DRIFT", "color": UiPalette.GRASS},
	{"key": "weight", "label": "WEIGHT", "color": UiPalette.BLUE},
]

const RACING_STATS: Array[Dictionary] = [
	{"key": "top_speed", "label": "SPEED", "color": UiPalette.YELLOW},
	{"key": "accel", "label": "ACCEL", "color": UiPalette.RED},
	{"key": "grip", "label": "HANDLING", "color": UiPalette.CYAN},
	{"key": "weight", "label": "WEIGHT", "color": UiPalette.BLUE},
]

const TAB_RIDES: int = 0
const TAB_SPECS: int = 1

static var _racing_intent: int = -1

## Rendered card portraits survive scene reloads, so re-entering the garage is
## instant. Key = "<vehicle id>" or "<vehicle id>:<paint hex>".
static var _thumb_cache: Dictionary = {}


static func set_racing_intent(enabled: bool) -> void:
	_racing_intent = 1 if enabled else 0


# ==========================================================================
# Self-contained slanted-geometry helpers (no shared outer methods, so every
# drawing class below stays parseable on its own).
# ==========================================================================


class _ZzzTab extends Button:
	## Sleek ZZZ capsule tab: slanted parallelogram, crisp uniform 1.5 px full
	## perimeter, ZERO left colour bar. Active = electric lime plate + ink text.

	const SKEW: float = 10.0
	const ACTIVE_FILL: Color = Color("dcff26")
	const IDLE_FILL: Color = Color(0.080, 0.090, 0.150, 0.90)

	var selected_now: bool = false
	var _hovered: bool = false
	var _hover_t: float = 0.0

	func _ready() -> void:
		focus_mode = Control.FOCUS_ALL
		flat = true
		clip_contents = false
		set_meta("skip_kit", true)
		set_meta("custom_focus", true)
		var empty := StyleBoxEmpty.new()
		for st: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(st, empty)
		var clear := Color(0.0, 0.0, 0.0, 0.0)
		for ck: String in ["font_color", "font_hover_color", "font_focus_color",
				"font_pressed_color", "font_disabled_color"]:
			add_theme_color_override(ck, clear)
		mouse_entered.connect(func() -> void:
			_hovered = true
			queue_redraw())
		mouse_exited.connect(func() -> void:
			_hovered = false
			queue_redraw())
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		resized.connect(queue_redraw)

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		var target: float = 1.0 if (_hovered or has_focus()) and not selected_now else 0.0
		_hover_t = UiAnim.damp(_hover_t, target, delta, 20.0)
		if absf(_hover_t - target) > 0.004:
			queue_redraw()

	func _para(x: float, y: float, w: float, h: float, sk: float) -> PackedVector2Array:
		return PackedVector2Array([
			Vector2(x + sk, y), Vector2(x + sk + w, y),
			Vector2(x + w, y + h), Vector2(x, y + h)])

	func _closed(pts: PackedVector2Array) -> PackedVector2Array:
		var out := pts.duplicate()
		if not out.is_empty():
			out.append(out[0])
		return out

	func _draw() -> void:
		if size.x < 24.0 or size.y < 16.0:
			return
		var sk: float = minf(SKEW, size.x * 0.16)
		var x0: float = 4.0
		var y0: float = 3.0
		var bw: float = size.x - sk - 8.0
		var bh: float = size.y - 6.0
		var pts := _para(x0, y0, bw, bh, sk)
		var focused: bool = has_focus() and not disabled

		if focused:
			var halo := _para(x0 - 3.0, y0 - 3.0, bw + 6.0, bh + 6.0, sk)
			UiAnim.draw_soft_outline(self, _closed(halo), Color.WHITE, 2.6,
				Color.WHITE, 3, 2.0, 0.14)

		var fill: Color = ACTIVE_FILL if selected_now else IDLE_FILL
		if not selected_now and _hover_t > 0.01:
			fill = IDLE_FILL.lerp(Color(0.16, 0.18, 0.27, 0.95), _hover_t)
		draw_colored_polygon(pts, fill)

		var rim: Color = Color(1.0, 1.0, 1.0, 0.25)
		if selected_now:
			rim = Color(1.0, 1.0, 1.0, 0.55)
		elif _hover_t > 0.01 or focused:
			rim = Color(1.0, 1.0, 1.0, lerpf(0.25, 0.56, maxf(_hover_t, 0.6 if focused else 0.0)))
		draw_polyline(_closed(pts), rim, 1.5, true)

		var font: Font = BODY_FONT
		var fsz: int = 14
		var txt: String = text
		var pad_l: float = sk * 0.5 + 8.0
		var max_w: float = maxf(bw - 12.0, 12.0)
		while fsz > 10 and font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x > max_w:
			fsz -= 1
		var ascent: float = font.get_ascent(fsz)
		var descent: float = font.get_descent(fsz)
		var baseline: float = y0 + (bh + ascent - descent) * 0.5
		var col: Color = UiPalette.INK if selected_now else Color(0.86, 0.90, 0.98, 0.92)
		draw_string(font, Vector2(x0 + pad_l, baseline), txt,
			HORIZONTAL_ALIGNMENT_LEFT, max_w, fsz, col)


class _ZzzPortraitCard extends Button:
	## Tall slanted parallelogram portrait card. Real 3D thumbnail inside the
	## slanted polygon, dark bottom nameplate ribbon, full-perimeter frame only
	## (never a left-edge stripe).

	const SKEW: float = 16.0
	const RIB_H: float = 50.0

	var vehicle_name: String = ""
	var class_text: String = ""
	var index_text: String = "01"
	var grade_text: String = "B"
	var grade_color: Color = Color("ffd22e")
	var thumb_tex: Texture2D = null
	var selected_now: bool = false
	var _hovered: bool = false
	var _hover_t: float = 0.0
	var _select_t: float = 0.0
	var _shine_t: float = 2.0

	func _ready() -> void:
		focus_mode = Control.FOCUS_ALL
		flat = true
		clip_contents = false
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		set_meta("skip_kit", true)
		set_meta("custom_focus", true)
		var empty := StyleBoxEmpty.new()
		for st: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(st, empty)
		var clear := Color(0.0, 0.0, 0.0, 0.0)
		for ck: String in ["font_color", "font_hover_color", "font_focus_color",
				"font_pressed_color", "font_disabled_color"]:
			add_theme_color_override(ck, clear)
		pivot_offset = size * 0.5
		mouse_entered.connect(func() -> void:
			_hovered = true
			_shine_t = -0.30
			queue_redraw())
		mouse_exited.connect(func() -> void:
			_hovered = false
			queue_redraw())
		focus_entered.connect(func() -> void:
			_shine_t = -0.30
			queue_redraw())
		focus_exited.connect(queue_redraw)
		resized.connect(func() -> void:
			pivot_offset = size * 0.5
			queue_redraw())

	func set_selected(on: bool) -> void:
		if selected_now == on:
			return
		selected_now = on
		if on:
			_shine_t = -0.30
		queue_redraw()

	func set_thumb(tex: Texture2D) -> void:
		thumb_tex = tex
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		var hover_target: float = 1.0 if (_hovered or has_focus()) and not selected_now else 0.0
		_hover_t = UiAnim.damp(_hover_t, hover_target, delta, 18.0)
		var sel_target: float = 1.0 if selected_now else 0.0
		_select_t = UiAnim.damp(_select_t, sel_target, delta, 16.0)
		scale = Vector2.ONE * lerpf(1.0, 1.045, _select_t)
		z_index = 10 if selected_now else (5 if hover_target > 0.5 else 0)
		if _shine_t < 1.5:
			_shine_t += delta * 2.8
			queue_redraw()
		elif absf(_hover_t - hover_target) > 0.004 \
				or absf(_select_t - sel_target) > 0.004:
			queue_redraw()

	func _para(x: float, y: float, w: float, h: float, sk: float) -> PackedVector2Array:
		return PackedVector2Array([
			Vector2(x + sk, y), Vector2(x + sk + w, y),
			Vector2(x + w, y + h), Vector2(x, y + h)])

	func _closed(pts: PackedVector2Array) -> PackedVector2Array:
		var out := pts.duplicate()
		if not out.is_empty():
			out.append(out[0])
		return out

	func _offset(pts: PackedVector2Array, dist: float) -> PackedVector2Array:
		var n: int = pts.size()
		if n < 3 or absf(dist) < 0.0001:
			return pts
		var centre := Vector2.ZERO
		for p: Vector2 in pts:
			centre += p
		centre /= float(n)
		var line_p: Array[Vector2] = []
		var line_d: Array[Vector2] = []
		for i in n:
			var p0: Vector2 = pts[i]
			var p1: Vector2 = pts[(i + 1) % n]
			var d: Vector2 = (p1 - p0).normalized()
			var nrm := Vector2(-d.y, d.x)
			if nrm.dot((p0 + p1) * 0.5 - centre) < 0.0:
				nrm = -nrm
			line_p.append(p0 + nrm * dist)
			line_d.append(d)
		var out := PackedVector2Array()
		out.resize(n)
		for i in n:
			var j: int = (i - 1 + n) % n
			out[i] = _isect(line_p[j], line_d[j], line_p[i], line_d[i])
		return out

	func _isect(p: Vector2, d: Vector2, q: Vector2, e: Vector2) -> Vector2:
		var den: float = d.x * e.y - d.y * e.x
		if absf(den) < 0.00001:
			return q
		var t: float = ((q.x - p.x) * e.y - (q.y - p.y) * e.x) / den
		return p + d * t

	func _ellipsize(font: Font, src: String, max_w: float, fs: int) -> String:
		if font.get_string_size(src, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= max_w:
			return src
		var out: String = src
		while out.length() > 1 \
				and font.get_string_size(out + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > max_w:
			out = out.substr(0, out.length() - 1)
		return out + "…"

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 60.0 or h < 60.0:
			return
		var sk: float = SKEW
		var x0: float = 9.0
		var y0: float = 7.0
		var bw: float = w - sk - x0 - 5.0
		var bh: float = h - 14.0
		if bw < 40.0 or bh < 60.0:
			return
		var base := _para(x0, y0, bw, bh, sk)
		var focused: bool = has_focus() and not disabled

		# 1. Hard comic shadow under the slanted plate.
		var shadow := _offset(base, 5.0)
		var moved := PackedVector2Array()
		for p: Vector2 in shadow:
			moved.append(p + Vector2(3.0, 4.0))
		draw_colored_polygon(moved, Color(0.010, 0.012, 0.030, 0.52))

		# 2. Full-perimeter frame: outer plate filled, body drawn on top of it.
		var frame_w: float = 2.5
		var frame_col: Color = CARD_BORDER
		if selected_now:
			frame_w = 5.0
			frame_col = Color("dcff26")
		elif _hover_t > 0.02 or focused:
			frame_w = 3.0
			frame_col = Color(1.0, 1.0, 1.0,
				lerpf(0.0, 0.88, maxf(_hover_t, 0.55 if focused else 0.0)))
		var outer := _offset(base, frame_w)
		draw_colored_polygon(outer, frame_col)

		# 3. Body plate.
		draw_colored_polygon(base, CARD_FILL)

		# 4. Subtle diagonal graphic stripes (placeholder dressing).
		if thumb_tex == null:
			var stripe_w: float = 9.0
			var u: float = 12.0
			while u < bw - stripe_w - 4.0:
				var top := PackedVector2Array([
					Vector2(x0 + sk + u, y0),
					Vector2(x0 + sk + u + stripe_w, y0),
					Vector2(x0 + u + stripe_w, y0 + bh),
					Vector2(x0 + u, y0 + bh)])
				draw_colored_polygon(top, Color(1.0, 1.0, 1.0, 0.028))
				u += 26.0

		# 5. Illustrated / rendered portrait UV-mapped INSIDE the slanted
		#    parallelogram, in the window ABOVE the nameplate ribbon so wheels
		#    are never cut off by it. Aspect-preserving COVER crop: the 3:4 art
		#    fills the window and only its long axis is trimmed, so cars are
		#    never squished horizontally.
		var rib_y: float = y0 + bh - RIB_H
		var rib_t: float = clampf((rib_y - y0) / bh, 0.0, 1.0)
		if thumb_tex != null:
			var tex_sz: Vector2 = thumb_tex.get_size()
			var art_h: float = maxf(rib_y - y0, 1.0)
			if tex_sz.x > 0.0 and tex_sz.y > 0.0:
				var art_quad := PackedVector2Array([
					Vector2(x0 + sk, y0),
					Vector2(x0 + sk + bw, y0),
					Vector2(x0 + sk * (1.0 - rib_t) + bw, rib_y),
					Vector2(x0 + sk * (1.0 - rib_t), rib_y)])
				var quad_aspect: float = bw / art_h
				var tex_aspect: float = tex_sz.x / tex_sz.y
				var zoom: float = 1.0 + _hover_t * 0.035
				var uv_w: float = minf(1.0, quad_aspect / tex_aspect) / zoom
				var uv_h: float = minf(1.0, tex_aspect / quad_aspect) / zoom
				var u0: float = clampf((1.0 - uv_w) * 0.5, 0.0, 1.0)
				var v0: float = clampf((1.0 - uv_h) * 0.5, 0.0, 1.0)
				var u1: float = clampf(u0 + uv_w, 0.0, 1.0)
				var v1: float = clampf(v0 + uv_h, 0.0, 1.0)
				var shear: float = sk * rib_t
				var skew_u: float = uv_w * (shear / maxf(bw + shear, 1.0)) * 0.5
				var uvs := PackedVector2Array([
					Vector2(clampf(u0 + skew_u, 0.0, 1.0), v0),
					Vector2(clampf(u1, 0.0, 1.0), v0),
					Vector2(clampf(u1 - skew_u, 0.0, 1.0), v1),
					Vector2(clampf(u0, 0.0, 1.0), v1)])
				var tint := Color(1.0, 1.0, 1.0, lerpf(0.94, 1.0, _select_t))
				draw_polygon(art_quad, PackedColorArray([tint, tint, tint, tint]), uvs, thumb_tex)
		else:
			# Crisp graphic silhouette + watermark number until a thumb lands.
			var cx: float = x0 + bw * 0.5
			var cy: float = y0 + bh * 0.44
			var half: float = bw * 0.36
			var hull := PackedVector2Array([
				Vector2(cx - half, cy + 16.0),
				Vector2(cx + half, cy + 16.0),
				Vector2(cx + half * 0.84, cy - 6.0),
				Vector2(cx - half * 0.84, cy - 6.0)])
			draw_colored_polygon(hull, Color(1.0, 1.0, 1.0, 0.075))
			var cab := PackedVector2Array([
				Vector2(cx - half * 0.54, cy - 5.0),
				Vector2(cx + half * 0.54, cy - 5.0),
				Vector2(cx + half * 0.33, cy - 27.0),
				Vector2(cx - half * 0.33, cy - 27.0)])
			draw_colored_polygon(cab, Color(1.0, 1.0, 1.0, 0.055))
			var nfs: int = 60
			var nw: float = TITLE_FONT.get_string_size(index_text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x
			draw_string(TITLE_FONT, Vector2(cx - nw * 0.5, cy + 46.0), index_text,
				HORIZONTAL_ALIGNMENT_LEFT, nw + 6.0, nfs, Color(0.70, 0.84, 1.0, 0.18))

		# 6. Diagonal gloss sweep (selected / hover / focus).
		if _shine_t >= -0.30 and _shine_t <= 1.35:
			var sx: float = lerpf(x0 - 22.0, x0 + bw + 22.0, _shine_t)
			var sw: float = 22.0
			var x_tl: float = clampf(sx + sk, x0 + sk, x0 + sk + bw)
			var x_tr: float = clampf(sx + sk + sw, x0 + sk, x0 + sk + bw)
			var x_br: float = clampf(sx + sw, x0, x0 + bw)
			var x_bl: float = clampf(sx, x0, x0 + bw)
			if x_tr > x_tl + 2.0 and x_br > x_bl + 2.0:
				UiAnim.draw_soft_band(self, PackedVector2Array([
					Vector2(x_tl, y0 + 2.0), Vector2(x_tr, y0 + 2.0),
					Vector2(x_br, y0 + bh - 2.0), Vector2(x_bl, y0 + bh - 2.0),
				]), Color.WHITE, 0.22)

		# 7. Slanted dark nameplate ribbon across the bottom.
		var rib_left: float = x0 + sk * (1.0 - rib_t)
		var rib := PackedVector2Array([
			Vector2(rib_left, rib_y),
			Vector2(rib_left + bw, rib_y),
			Vector2(x0 + bw, y0 + bh),
			Vector2(x0, y0 + bh)])
		draw_colored_polygon(rib, Color(0.042, 0.050, 0.100, 0.94))
		draw_line(Vector2(rib_left, rib_y), Vector2(rib_left + bw, rib_y),
			Color(1.0, 1.0, 1.0, 0.11), 1.4, true)

		# 8. Index tag (top-left of the card, never a left stripe).
		var tag_y: float = y0 + 9.0
		var tag_left: float = x0 + sk * (1.0 - clampf((tag_y - y0) / bh, 0.0, 1.0))
		var tag := _para(tag_left + 9.0, tag_y, 26.0, 17.0, 4.0)
		draw_colored_polygon(tag, Color(0.030, 0.036, 0.080, 0.86))
		draw_string(BODY_FONT, Vector2(tag_left + 14.0, tag_y + 13.0), index_text,
			HORIZONTAL_ALIGNMENT_LEFT, 24.0, 11, Color(0.78, 0.86, 1.0, 0.90))

		# 9. Name + grade on the ribbon.
		var name_fs: int = 14
		var name_w: float = maxf(bw - 24.0, 24.0)
		draw_string(BODY_FONT, Vector2(rib_left + 12.0, rib_y + 21.0),
			_ellipsize(BODY_FONT, vehicle_name, name_w, name_fs),
			HORIZONTAL_ALIGNMENT_LEFT, name_w, name_fs, Color(0.97, 0.98, 1.0))

		var gy: float = y0 + bh - 25.0
		var gx: float = x0 + 12.0
		var grade := _para(gx, gy, 24.0, 17.0, 4.0)
		draw_colored_polygon(grade, grade_color)
		draw_string(BODY_FONT, Vector2(gx + 4.0, gy + 13.0), grade_text,
			HORIZONTAL_ALIGNMENT_CENTER, 20.0, 11, INK_DEEP)
		draw_string(BODY_FONT, Vector2(gx + 34.0, gy + 13.0), class_text,
			HORIZONTAL_ALIGNMENT_LEFT, maxf(bw - 50.0, 20.0), 10,
			Color(0.60, 0.66, 0.82, 0.92))

		# 10. Selected inner white hairline (crisp ZZZ double-edge).
		if selected_now:
			var inner := _offset(base, -2.0)
			draw_polyline(_closed(inner), Color(1.0, 1.0, 1.0, 0.42), 1.2, true)


class _PanelPlate extends Control:
	## Slanted dark-obsidian glass plate with ONE crisp uniform full-perimeter
	## outline. Deliberately has no accent-wedge/left-stripe parameter at all.

	var fill_color: Color = Color(0.065, 0.075, 0.135, 0.92)
	var border_color: Color = Color(0.62, 0.70, 0.86, 0.30)
	var border_width: float = 2.0
	var skew_px: float = 20.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		resized.connect(queue_redraw)

	func _para(x: float, y: float, w: float, h: float, sk: float) -> PackedVector2Array:
		return PackedVector2Array([
			Vector2(x + sk, y), Vector2(x + sk + w, y),
			Vector2(x + w, y + h), Vector2(x, y + h)])

	func _closed(pts: PackedVector2Array) -> PackedVector2Array:
		var out := pts.duplicate()
		if not out.is_empty():
			out.append(out[0])
		return out

	func _offset(pts: PackedVector2Array, dist: float) -> PackedVector2Array:
		var n: int = pts.size()
		if n < 3 or absf(dist) < 0.0001:
			return pts
		var centre := Vector2.ZERO
		for p: Vector2 in pts:
			centre += p
		centre /= float(n)
		var line_p: Array[Vector2] = []
		var line_d: Array[Vector2] = []
		for i in n:
			var p0: Vector2 = pts[i]
			var p1: Vector2 = pts[(i + 1) % n]
			var d: Vector2 = (p1 - p0).normalized()
			var nrm := Vector2(-d.y, d.x)
			if nrm.dot((p0 + p1) * 0.5 - centre) < 0.0:
				nrm = -nrm
			line_p.append(p0 + nrm * dist)
			line_d.append(d)
		var out := PackedVector2Array()
		out.resize(n)
		for i in n:
			var j: int = (i - 1 + n) % n
			out[i] = _isect(line_p[j], line_d[j], line_p[i], line_d[i])
		return out

	func _isect(p: Vector2, d: Vector2, q: Vector2, e: Vector2) -> Vector2:
		var den: float = d.x * e.y - d.y * e.x
		if absf(den) < 0.00001:
			return q
		var t: float = ((q.x - p.x) * e.y - (q.y - p.y) * e.x) / den
		return p + d * t

	func _draw() -> void:
		if size.x < 60.0 or size.y < 60.0:
			return
		var sk: float = minf(skew_px, size.x * 0.10)
		var pad: float = 5.0
		var base := _para(pad, pad, size.x - sk - pad * 2.0, size.y - pad * 2.0, sk)
		var shadow := _offset(base, 5.0)
		var moved := PackedVector2Array()
		for p: Vector2 in shadow:
			moved.append(p + Vector2(3.0, 5.0))
		draw_colored_polygon(moved, Color(0.010, 0.012, 0.030, 0.55))
		draw_colored_polygon(_offset(base, border_width), border_color)
		draw_colored_polygon(base, fill_color)
		# Soft top-glass sheen that melts into the plate (no hard cut line).
		var gloss_h: float = minf(90.0, size.y * 0.30)
		var gloss := _para(pad + sk * 0.72 + 2.0, pad + 2.0,
			size.x - sk - pad * 2.0 - 4.0, gloss_h, sk * 0.30)
		UiAnim.draw_vertical_fade(self, gloss, Color.WHITE, 0.045)


class _SlashStepper extends Button:
	## Compact slanted parallelogram -/+ tuning button.

	var glyph_text: String = "+"
	var _hovered: bool = false
	var _held: bool = false

	func _ready() -> void:
		focus_mode = Control.FOCUS_ALL
		flat = true
		clip_contents = false
		set_meta("skip_kit", true)
		set_meta("custom_focus", true)
		var empty := StyleBoxEmpty.new()
		for st: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(st, empty)
		var clear := Color(0.0, 0.0, 0.0, 0.0)
		for ck: String in ["font_color", "font_hover_color", "font_focus_color",
				"font_pressed_color", "font_disabled_color"]:
			add_theme_color_override(ck, clear)
		mouse_entered.connect(func() -> void:
			_hovered = true
			queue_redraw())
		mouse_exited.connect(func() -> void:
			_hovered = false
			queue_redraw())
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		button_down.connect(func() -> void:
			_held = true
			queue_redraw())
		button_up.connect(func() -> void:
			_held = false
			queue_redraw())

	func _draw() -> void:
		var sk: float = 6.0
		var bw: float = maxf(size.x - sk - 4.0, 10.0)
		var bh: float = maxf(size.y - 4.0, 10.0)
		var x0: float = 2.0
		var y0: float = 2.0 + (1.0 if _held else 0.0)
		var pts := PackedVector2Array([
			Vector2(x0 + sk, y0), Vector2(x0 + sk + bw, y0),
			Vector2(x0 + bw, y0 + bh), Vector2(x0, y0 + bh)])
		var fill: Color = Color("363a52") if disabled \
			else (LEMON.lightened(0.14) if _hovered or has_focus() else LEMON)
		if has_focus() and not disabled:
			var halo := PackedVector2Array([
				Vector2(x0 + sk - 2.5, y0 - 2.5),
				Vector2(x0 + sk + bw + 2.5, y0 - 2.5),
				Vector2(x0 + bw + 2.5, y0 + bh + 2.5),
				Vector2(x0 - 2.5, y0 + bh + 2.5)])
			var hcl := halo.duplicate()
			hcl.append(halo[0])
			draw_polyline(hcl, Color.WHITE, 2.5, true)
		draw_colored_polygon(pts, fill)
		var cl := pts.duplicate()
		cl.append(pts[0])
		draw_polyline(cl, UiPalette.INK, 2.6, true)
		var fsz: int = 19
		var ascent: float = BODY_FONT.get_ascent(fsz)
		var ty: float = y0 + (bh + ascent * 0.72) * 0.5
		draw_string(BODY_FONT, Vector2(x0 + sk * 0.5, ty), glyph_text,
			HORIZONTAL_ALIGNMENT_CENTER, bw, fsz,
			Color(0.65, 0.68, 0.80, 0.55) if disabled else UiPalette.INK)


class _ZzzWatermark extends Control:
	## Purely atmospheric ZZZ architectural watermark behind the left hero:
	## sheared display type + a couple of low-opacity slanted planes.

	var index_text: String = "01"

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		resized.connect(queue_redraw)

	func _shear(x: float, y: float) -> Transform2D:
		return Transform2D(Vector2(1.0, 0.0), Vector2(-0.17, 1.0), Vector2(x, y))

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 320.0 or h < 240.0:
			return
		var hero_w: float = maxf(w - DOCK_W, 320.0)

		# Low-opacity slanted architectural planes.
		for i in 3:
			var top_x: float = hero_w * (0.10 + 0.22 * float(i))
			var band := PackedVector2Array([
				Vector2(top_x, h * 0.10), Vector2(top_x + 46.0, h * 0.10),
				Vector2(top_x + 46.0 - 30.0, h * 0.98), Vector2(top_x - 30.0, h * 0.98)])
			draw_colored_polygon(band, Color(1.0, 1.0, 1.0, 0.016))

		# Huge vehicle index behind the hero.
		var nfs: int = int(clampf(h * 0.36, 150.0, 340.0))
		draw_set_transform_matrix(_shear(hero_w * 0.20, h * 0.72))
		draw_string(TITLE_FONT, Vector2.ZERO, index_text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, Color(1.0, 1.0, 1.0, 0.055))
		draw_set_transform_matrix(Transform2D.IDENTITY)

		# Wide brand watermark across the studio wall.
		var bfs: int = int(clampf(h * 0.085, 40.0, 92.0))
		draw_set_transform_matrix(_shear(34.0, h * 0.30))
		draw_string(TITLE_FONT, Vector2.ZERO, "CART SLOP GP",
			HORIZONTAL_ALIGNMENT_LEFT, -1, bfs, Color(1.0, 1.0, 1.0, 0.048))
		draw_set_transform_matrix(Transform2D.IDENTITY)


class _BottomFade extends Control:
	## Smooth bottom vignette so the floating typography always keeps contrast
	## against the bright studio floor.

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 8.0 or h < 8.0:
			return
		var bands: int = 7
		for i in bands:
			var t0: float = float(i) / float(bands)
			var t1: float = float(i + 1) / float(bands)
			var a: float = pow(t0, 1.75) * 0.82
			draw_rect(Rect2(0.0, t0 * h, w, (t1 - t0) * h + 0.65),
				Color(0.020, 0.025, 0.050, a))


# ==========================================================================
# Node references + runtime state.
# ==========================================================================

@onready var _viewport_container: SubViewportContainer = %ViewportContainer
@onready var _model_root: Node3D = %ModelRoot
@onready var _camera: Camera3D = %PreviewCamera

var _top_bar: Control
var _watermark: _ZzzWatermark
var _identity: Control
var _right_dock: VBoxContainer
var _tab_bar: HBoxContainer
var _tab_buttons: Array[_ZzzTab] = []
var _main_area: Control
var _roster_scroll: ScrollContainer
var _roster_rows: VBoxContainer
var _roster_cards: Array[_ZzzPortraitCard] = []
var _specs_panel: _PanelPlate
var _specs_stack: VBoxContainer
var _quick_paint: HBoxContainer

var _name_label: Label
var _class_label: Label
var _grade_label: Label
var _grade_pill: PanelContainer
var _tagline_label: Label
var _spec_line: Label
var _index_label: Label
var _launch_hint: Label
var _specs_title: Label
var _specs_class_lbl: Label
var _specs_grade_lbl: Label
var _specs_grade_pill: PanelContainer
var _specs_footer: PanelContainer
var _specs_notes_lbl: Label
var _quick_paint_wrap: PanelContainer

var _spec_speed: Label
var _spec_weight: Label
var _spec_drive: Label
var _stats_box: VBoxContainer
var _points_row: HBoxContainer
var _points_badge: Label
var _reset_button: Button
var _paint_box: VBoxContainer
var _paint_name_label: Label
var _paint_buttons: Array[Button] = []

var _drive_button: Button
var _back_button: Button

var _entries: Array[Dictionary] = []
var _current: int = 0
var _holder: Node3D = null
var _stat_bars: Dictionary = {}
var _stat_ratings: Dictionary = {}
var _ranges: Dictionary = {}
var _time: float = 0.0
var _racing: bool = false
var _tab: int = TAB_RIDES
var _allocation: Dictionary = {}
var _alloc_points: Dictionary = {}
var _alloc_minus: Dictionary = {}
var _alloc_plus: Dictionary = {}

# Dynamic showroom turntable & camera juice
var _ring_mat: StandardMaterial3D = null
var _tech_seg_mat: StandardMaterial3D = null
var _floor_mat: ShaderMaterial = null
var _tech_ring_root: Node3D = null
var _accent_rim: DirectionalLight3D = null
var _motes: CPUParticles3D = null
var _accent_now: Color = Color("ffd22e")
var _accent_target: Color = Color("ffd22e")
var _ring_flash: float = 0.0
var _floor_pulse: float = 0.0
var _cam_thump: float = 0.0
var _spin_velocity: float = 0.42
var _dragging: bool = false
var _cam_fov_target: float = 35.0
var _cam_pos_target: Vector3 = Vector3(0.0, 1.9, -5.4)
var _cam_look_target: Vector3 = Vector3(0.0, 0.62, 0.0)
var _holder_yaw_deg: float = 0.0
var _select_tween: Tween = null
var _anim_pos_offset: Vector3 = Vector3.ZERO
var _anim_rot_offset: Vector3 = Vector3.ZERO
# One reusable SFX voice: rapid Q/E cycling used to spawn (and clip) a fresh
# AudioStreamPlayer per vehicle. Restarting a single player keeps the mix clean.
var _select_player: AudioStreamPlayer = null
# Material upload cache: only push shader/material params when they move.
var _last_applied_accent: Color = Color(-1.0, -1.0, -1.0, -1.0)
var _last_applied_pulse: float = -1.0
var _roster_tween: Tween = null
var _thumbs_capturing: bool = false
var _thumb_dirty: bool = false


func _ready() -> void:
	CursorController.set_menu_mode(true)
	var intent: int = _racing_intent
	_racing_intent = -1
	if OS.get_environment("CART_VEHICLE_RACING") == "1":
		intent = 1
	_racing = GameSettings.racing_mode_active() if intent < 0 else intent == 1
	_entries = Catalog.racing_all()
	if _racing:
		_ranges = Catalog.racing_stat_ranges()
		_allocation = GameSettings.racing_allocation()
	else:
		# The showroom grades every ride against the stock road-car spread
		# (`stat_ranges()` walks VEHICLES only). The PRO RACER's 29 m/s top
		# speed sits above that band, so it clamps cleanly to a well-deserved
		# 10/10 instead of compressing the stock cars into the low end.
		_ranges = Catalog.stat_ranges()
	if DisplayServer.get_name() != "headless":
		_ensure_select_player()
	_ensure_input_setup_signal()
	if not resized.is_connected(_on_resized):
		resized.connect(_on_resized)

	_build_showroom_stage()
	_build_garage_hud()
	_set_hint_text(_gamepad_active())

	if _entries.is_empty():
		_name_label.text = "NO RIDES"
		_class_label.text = "GARAGE EMPTY"
		_grade_label.text = "—"
		_tagline_label.text = "No vehicles available in this build"
		_spec_line.text = ""
		_drive_button.disabled = true
		MenuNav.refresh()
		MenuNav.focus(_back_button)
		return

	if _racing:
		_build_racing_stats()
	else:
		_build_stats()
	_build_roster_cards()

	var current_id: String = ""
	if _racing:
		current_id = GameSettings.racing_vehicle_id()
	elif GameSettings.vehicle_edit_minigame:
		current_id = GameSettings.minigame_vehicle
	else:
		current_id = GameSettings.selected_vehicle
	_current = _entry_index(current_id)
	_show_current(false)
	call_deferred("_enter")
	_start_thumb_capture.call_deferred()
	if OS.get_environment("CART_UI_MEASURE") == "1":
		_report_layout.call_deferred()


# ==========================================================================
# 3D showroom stage
# ==========================================================================


func _build_showroom_stage() -> void:
	## Full-screen dark-graphite pit garage studio around the spinning vehicle.
	var preview: Node = _camera.get_parent()
	if preview == null:
		return

	var world := WorldEnvironment.new()
	world.name = "ShowroomEnv"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("05070f")
	sky_mat.sky_horizon_color = Color("111a2e")
	sky_mat.ground_horizon_color = Color("0a1020")
	sky_mat.ground_bottom_color = Color("04060c")
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.56, 0.63, 0.86)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_bloom = 0.14
	world.environment = env
	preview.add_child(world)

	# 3-point dramatic lighting + dynamic vehicle-coloured accent rim.
	var sun := preview.get_node_or_null("Sun") as DirectionalLight3D
	if sun != null:
		sun.light_energy = 1.35
		sun.light_color = Color("fff6e0")
		sun.shadow_enabled = true
		sun.directional_shadow_max_distance = 18.0
	var fill := DirectionalLight3D.new()
	fill.name = "CyanFill"
	fill.rotation_degrees = Vector3(-25.0, -140.0, 0.0)
	fill.light_energy = 1.15
	fill.light_color = Color("38d6ff")
	preview.add_child(fill)
	_accent_rim = DirectionalLight3D.new()
	_accent_rim.name = "AccentRim"
	_accent_rim.rotation_degrees = Vector3(-16.0, 40.0, 0.0)
	_accent_rim.light_energy = 1.0
	_accent_rim.light_color = UiPalette.YELLOW
	preview.add_child(_accent_rim)

	var stage := Node3D.new()
	stage.name = "GarageStudioStage"
	preview.add_child(stage)

	# Stylized glowing pit-bay floor (custom shader, 44 x 44 m).
	var floor_mi := MeshInstance3D.new()
	var floor_plane := PlaneMesh.new()
	floor_plane.size = Vector2(44.0, 44.0)
	floor_mi.mesh = floor_plane
	_floor_mat = ShaderMaterial.new()
	_floor_mat.shader = GARAGE_FLOOR_SHADER
	_floor_mat.set_shader_parameter("base_color", Color("080c16"))
	_floor_mat.set_shader_parameter("grid_color", Color("18223a"))
	_floor_mat.set_shader_parameter("accent_color", UiPalette.YELLOW)
	_floor_mat.set_shader_parameter("accent_pulse", 0.0)
	floor_mi.material_override = _floor_mat
	floor_mi.position.y = -0.14
	stage.add_child(floor_mi)

	# Brushed dark-gunmetal beveled turntable disc + cross-bolt accents.
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 2.15
	cyl.bottom_radius = 2.42
	cyl.height = 0.14
	cyl.radial_segments = 48
	disc.mesh = cyl
	var disc_mat := StandardMaterial3D.new()
	disc_mat.albedo_color = Color("14182b")
	disc_mat.roughness = 0.22
	disc_mat.metallic = 0.6
	disc.material_override = disc_mat
	disc.position.y = -0.08
	stage.add_child(disc)
	var bolt_mat := StandardMaterial3D.new()
	bolt_mat.albedo_color = Color("3a4366")
	bolt_mat.roughness = 0.3
	bolt_mat.metallic = 0.7
	for i in 4:
		var a: float = TAU * float(i) / 4.0
		var bolt := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.05
		bm.bottom_radius = 0.05
		bm.height = 0.02
		bm.radial_segments = 10
		bolt.mesh = bm
		bolt.material_override = bolt_mat
		bolt.position = Vector3(sin(a) * 1.9, -0.005, cos(a) * 1.9)
		stage.add_child(bolt)

	# Glowing inner neon ring (colour shifts to the selected vehicle).
	var inner_ring := MeshInstance3D.new()
	var t1 := TorusMesh.new()
	t1.inner_radius = 2.08
	t1.outer_radius = 2.22
	t1.rings = 48
	t1.ring_segments = 14
	inner_ring.mesh = t1
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = UiPalette.YELLOW
	_ring_mat.emission_enabled = true
	_ring_mat.emission = UiPalette.YELLOW
	_ring_mat.emission_energy_multiplier = 2.2
	inner_ring.material_override = _ring_mat
	inner_ring.position.y = -0.01
	stage.add_child(inner_ring)

	# Counter-rotating segmented outer tech-ring (8 slanted bars at r = 2.85 m).
	_tech_ring_root = Node3D.new()
	_tech_ring_root.name = "TechRing"
	stage.add_child(_tech_ring_root)
	_tech_seg_mat = StandardMaterial3D.new()
	_tech_seg_mat.albedo_color = UiPalette.CYAN
	_tech_seg_mat.emission_enabled = true
	_tech_seg_mat.emission = UiPalette.CYAN
	_tech_seg_mat.emission_energy_multiplier = 1.6
	for i in 8:
		var a: float = TAU * float(i) / 8.0
		var seg := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.16, 0.05, 1.1)
		seg.mesh = sb
		seg.material_override = _tech_seg_mat
		seg.position = Vector3(sin(a) * 2.85, -0.03, cos(a) * 2.85)
		seg.rotation.y = a + PI * 0.5
		seg.rotation.z = deg_to_rad(14.0)
		_tech_ring_root.add_child(seg)

	# Curved paddock back wall + slanted neon ribs + vertical pit trusses.
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color("10131f")
	wall_mat.roughness = 0.5
	wall_mat.metallic = 0.35
	wall_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var neon_c := StandardMaterial3D.new()
	neon_c.albedo_color = Color("38d6f0")
	neon_c.emission_enabled = true
	neon_c.emission = Color("38d6f0")
	neon_c.emission_energy_multiplier = 2.4
	var neon_y := StandardMaterial3D.new()
	neon_y.albedo_color = Color("ffd22e")
	neon_y.emission_enabled = true
	neon_y.emission = Color("ffd22e")
	neon_y.emission_energy_multiplier = 2.0
	var truss_mat := StandardMaterial3D.new()
	truss_mat.albedo_color = Color("1a2038")
	truss_mat.roughness = 0.45
	truss_mat.metallic = 0.5

	for i in 12:
		var t: float = lerpf(-1.2, 1.2, float(i) / 11.0)
		var px: float = sin(t) * 9.2
		var pz: float = cos(t) * 9.2
		var panel := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(1.5, 4.6, 0.28)
		panel.mesh = pb
		panel.material_override = wall_mat
		panel.position = Vector3(px, 2.5, pz)
		panel.rotation.y = -t
		stage.add_child(panel)

	for i in 8:
		var t: float = lerpf(-1.0, 1.0, float(i) / 7.0)
		var px: float = sin(t) * 9.0
		var pz: float = cos(t) * 9.0
		var rib := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(0.14, 3.4, 0.14)
		rib.mesh = rb
		rib.material_override = neon_c if i % 2 == 0 else neon_y
		rib.position = Vector3(px, 2.2, pz)
		rib.rotation.y = -t
		rib.rotation.z = deg_to_rad(18.0)
		stage.add_child(rib)

	for i in 5:
		var t: float = lerpf(-1.15, 1.15, float(i) / 4.0)
		var px: float = sin(t) * 9.2
		var pz: float = cos(t) * 9.2
		var tr := MeshInstance3D.new()
		var tb := BoxMesh.new()
		tb.size = Vector3(0.18, 6.4, 0.18)
		tr.mesh = tb
		tr.material_override = truss_mat
		tr.position = Vector3(px, 3.1, pz)
		tr.rotation.y = -t
		stage.add_child(tr)

	# Overhead studio softbox light panels (warm-white, dark steel frames).
	for side_x: float in [-2.4, 2.4]:
		var frame := MeshInstance3D.new()
		var fb := BoxMesh.new()
		fb.size = Vector3(0.3, 0.12, 5.0)
		frame.mesh = fb
		var frame_mat := StandardMaterial3D.new()
		frame_mat.albedo_color = Color("141831")
		frame_mat.roughness = 0.4
		frame_mat.metallic = 0.55
		frame.material_override = frame_mat
		frame.position = Vector3(side_x, 4.9, 0.6)
		stage.add_child(frame)
		var soft := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.18, 0.05, 4.6)
		soft.mesh = sb
		var soft_mat := StandardMaterial3D.new()
		soft_mat.albedo_color = Color("fff3d6")
		soft_mat.emission_enabled = true
		soft_mat.emission = Color("fff3d6")
		soft_mat.emission_energy_multiplier = 1.8
		soft.material_override = soft_mat
		soft.position = Vector3(side_x, 4.82, 0.6)
		stage.add_child(soft)

	# Ambient workshop dust / spark motes (disabled in headless + reduced motion).
	_motes = null
	if _motes_enabled():
		var motes := CPUParticles3D.new()
		motes.name = "WorkshopMotes"
		var sphere := SphereMesh.new()
		sphere.radius = 0.035
		sphere.height = 0.07
		sphere.radial_segments = 6
		sphere.rings = 3
		var mote_mat := StandardMaterial3D.new()
		mote_mat.albedo_color = Color("9fb4ff")
		mote_mat.emission_enabled = true
		mote_mat.emission = Color("7f9cff")
		mote_mat.emission_energy_multiplier = 2.2
		mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sphere.material = mote_mat
		motes.mesh = sphere
		motes.amount = 18
		motes.lifetime = 7.0
		motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		motes.emission_box_extents = Vector3(7.0, 3.0, 4.0)
		motes.position = Vector3(0.0, 1.0, 3.2)
		motes.direction = Vector3(0.0, 1.0, 0.0)
		motes.spread = 25.0
		motes.gravity = Vector3(0.0, 0.10, 0.0)
		motes.initial_velocity_min = 0.04
		motes.initial_velocity_max = 0.16
		motes.scale_amount_min = 0.4
		motes.scale_amount_max = 1.3
		stage.add_child(motes)
		_motes = motes

	_camera.fov = 36.0
	_camera.look_at_from_position(_cam_pos_target, _cam_look_target, Vector3.UP)
	# A gentle 3/4 opening angle so the hero never reads as a flat blueprint.
	_model_root.rotation.y = deg_to_rad(-26.0)


# ==========================================================================
# HUD construction
# ==========================================================================


func _build_garage_hud() -> void:
	var hud := Control.new()
	hud.name = "GarageHUD"
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)

	_watermark = _ZzzWatermark.new()
	_watermark.name = "HeroWatermark"
	hud.add_child(_watermark)

	var fade := _BottomFade.new()
	fade.name = "HeroBottomFade"
	fade.anchor_left = 0.0
	fade.anchor_right = 1.0
	fade.anchor_top = 1.0
	fade.anchor_bottom = 1.0
	fade.offset_right = -DOCK_LEFT
	fade.offset_top = -230.0
	fade.offset_bottom = 0.0
	hud.add_child(fade)

	_build_top_header(hud)
	_build_right_dock(hud)
	_build_identity_strip(hud)


func _build_top_header(hud: Control) -> void:
	_top_bar = Control.new()
	_top_bar.name = "TopHeader"
	_top_bar.anchor_left = 0.0
	_top_bar.anchor_right = 1.0
	_top_bar.anchor_top = 0.0
	_top_bar.anchor_bottom = 0.0
	_top_bar.offset_left = 0.0
	_top_bar.offset_right = 0.0
	_top_bar.offset_top = 18.0
	_top_bar.offset_bottom = 78.0
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_top_bar)

	var left_head := HBoxContainer.new()
	left_head.name = "HeaderLeft"
	left_head.anchor_top = 0.0
	left_head.offset_left = 28.0
	left_head.offset_right = 700.0
	left_head.offset_top = -2.0
	left_head.offset_bottom = 58.0
	left_head.add_theme_constant_override("separation", 14)
	left_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(left_head)

	var garage_title := Label.new()
	garage_title.text = "GARAGE"
	garage_title.add_theme_font_override("font", TITLE_FONT)
	garage_title.add_theme_font_size_override("font_size", 36)
	garage_title.add_theme_color_override("font_color", Color("f7f9ff"))
	garage_title.add_theme_color_override("font_outline_color", INK_DEEP)
	garage_title.add_theme_constant_override("outline_size", 8)
	garage_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	garage_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_head.add_child(garage_title)

	_index_label = Label.new()
	_index_label.name = "IndexLabel"
	_index_label.text = "01 / 08"
	_index_label.add_theme_font_override("font", BODY_FONT)
	_index_label.add_theme_font_size_override("font_size", 14)
	_index_label.add_theme_color_override("font_color", Color(0.90, 0.94, 1.0))
	_index_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_index_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_index_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var index_pill := _make_pill_container(_index_label,
		Color(1.0, 1.0, 1.0, 0.26), Color(0.075, 0.085, 0.145, 0.86))
	left_head.add_child(index_pill)

	_back_button = CandyButton.new()
	_back_button.name = "BackButton"
	_back_button.text = "CANCEL" if GameSettings.vehicle_return_scene != "" else "BACK"
	_back_button.fill_color = UiPalette.RED
	_back_button.shadow_offset = 5
	_back_button.skew_px = 10.0
	_back_button.anchor_left = 1.0
	_back_button.anchor_right = 1.0
	_back_button.anchor_top = 0.0
	_back_button.anchor_bottom = 0.0
	_back_button.offset_left = -156.0
	_back_button.offset_right = -20.0
	_back_button.offset_top = 4.0
	_back_button.offset_bottom = 52.0
	_back_button.add_theme_font_size_override("font_size", 17)
	_back_button.pressed.connect(_on_back)
	_top_bar.add_child(_back_button)


func _build_right_dock(hud: Control) -> void:
	_right_dock = VBoxContainer.new()
	_right_dock.name = "GarageDock"
	_right_dock.anchor_left = 1.0
	_right_dock.anchor_right = 1.0
	_right_dock.anchor_top = 0.0
	_right_dock.anchor_bottom = 1.0
	_right_dock.offset_left = -DOCK_LEFT
	_right_dock.offset_right = -20.0
	_right_dock.offset_top = 78.0
	_right_dock.offset_bottom = -20.0
	_right_dock.add_theme_constant_override("separation", 8)
	_right_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_right_dock)

	_build_tab_bar()
	_build_main_area()
	_build_quick_paint()
	_build_launch_row()


func _build_tab_bar() -> void:
	_tab_bar = HBoxContainer.new()
	_tab_bar.name = "GarageTabs"
	_tab_bar.add_theme_constant_override("separation", 8)
	_tab_bar.custom_minimum_size = Vector2(0.0, 38.0)
	_tab_bar.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_tab_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_dock.add_child(_tab_bar)

	_tab_buttons.clear()
	var rides := _make_tab("RIDES", 116.0, TAB_RIDES)
	_tab_bar.add_child(rides)
	var specs := _make_tab("SPECS & TUNE" if _racing else "SPECS", 172.0, TAB_SPECS)
	_tab_bar.add_child(specs)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tab_bar.add_child(spacer)

	_set_tab(TAB_RIDES, false)


func _make_tab(label: String, width: float, tab_id: int) -> _ZzzTab:
	var tab := _ZzzTab.new()
	tab.name = "Tab_%d" % tab_id
	tab.text = label
	tab.custom_minimum_size = Vector2(width, 38.0)
	tab.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tab.pressed.connect(_on_tab_pressed.bind(tab_id))
	_tab_buttons.append(tab)
	return tab


func _build_main_area() -> void:
	_main_area = Control.new()
	_main_area.name = "MainArea"
	_main_area.custom_minimum_size = Vector2(0.0, MAIN_H)
	_main_area.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_main_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_dock.add_child(_main_area)

	_build_roster_scroll()
	_build_specs_view(_main_area)


func _build_roster_scroll() -> void:
	_roster_scroll = ScrollContainer.new()
	_roster_scroll.name = "RosterScroll"
	_roster_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	_roster_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_roster_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_roster_scroll.follow_focus = true
	_roster_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_apply_scrollbar_theme(_roster_scroll)
	_main_area.add_child(_roster_scroll)

	var pad := MarginContainer.new()
	pad.name = "RosterPad"
	# Both rows share ONE zero side margin, so the slanted wall stays perfectly
	# horizontally even (no cascade / staircase offsets between rows).
	pad.add_theme_constant_override("margin_left", 0)
	pad.add_theme_constant_override("margin_right", 0)
	pad.add_theme_constant_override("margin_top", 4)
	pad.add_theme_constant_override("margin_bottom", 4)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_roster_scroll.add_child(pad)

	_roster_rows = VBoxContainer.new()
	_roster_rows.name = "RosterRows"
	_roster_rows.add_theme_constant_override("separation", int(ROW_GAP))
	_roster_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(_roster_rows)

	var row_top := HBoxContainer.new()
	row_top.name = "RowTop"
	row_top.add_theme_constant_override("separation", int(CARD_GAP))
	row_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roster_rows.add_child(row_top)

	var row_bot := HBoxContainer.new()
	row_bot.name = "RowBot"
	row_bot.add_theme_constant_override("separation", int(CARD_GAP))
	row_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roster_rows.add_child(row_bot)


func _apply_scrollbar_theme(scroll: ScrollContainer) -> void:
	var hbar := scroll.get_h_scroll_bar()
	if hbar != null:
		hbar.custom_minimum_size = Vector2(0.0, 8.0)
		var track := StyleBoxFlat.new()
		track.bg_color = Color(1.0, 1.0, 1.0, 0.06)
		track.set_corner_radius_all(4)
		track.skew = Vector2(0.16, 0.0)
		track.content_margin_top = 1.0
		track.content_margin_bottom = 1.0
		var grab := StyleBoxFlat.new()
		grab.bg_color = Color(0.86, 0.90, 1.0, 0.55)
		grab.set_corner_radius_all(4)
		grab.skew = Vector2(0.16, 0.0)
		var hot := grab.duplicate() as StyleBoxFlat
		hot.bg_color = Color("dcff26")
		hbar.add_theme_stylebox_override("scroll", track)
		hbar.add_theme_stylebox_override("scroll_focus", track)
		hbar.add_theme_stylebox_override("grabber", grab)
		hbar.add_theme_stylebox_override("grabber_highlight", hot)
		hbar.add_theme_stylebox_override("grabber_pressed", hot)


func _build_specs_view(parent: Control) -> void:
	_specs_panel = _PanelPlate.new()
	_specs_panel.name = "SpecsPanel"
	_specs_panel.fill_color = PANEL_FILL
	_specs_panel.border_color = PANEL_RIM
	_specs_panel.border_width = 2.0
	_specs_panel.skew_px = 20.0
	_specs_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_specs_panel.visible = false
	parent.add_child(_specs_panel)

	var pad := MarginContainer.new()
	pad.name = "SpecsPad"
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.add_theme_constant_override("margin_left", 34)
	pad.add_theme_constant_override("margin_right", 34)
	pad.add_theme_constant_override("margin_top", 20)
	pad.add_theme_constant_override("margin_bottom", 18)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_specs_panel.add_child(pad)

	_specs_stack = VBoxContainer.new()
	_specs_stack.name = "SpecsStack"
	_specs_stack.add_theme_constant_override("separation", 13)
	_specs_stack.alignment = BoxContainer.ALIGNMENT_BEGIN
	_specs_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(_specs_stack)

	_build_specs_header()

	var metrics := HBoxContainer.new()
	metrics.name = "KeyMetrics"
	metrics.add_theme_constant_override("separation", 8)
	metrics.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_specs_stack.add_child(metrics)
	_spec_speed = _make_metric(metrics, "TOP SPEED", "104 KM/H", 1.0)
	_spec_weight = _make_metric(metrics, "WEIGHT", "750 KG", 1.0)
	_spec_drive = _make_metric(metrics, "DRIVE", "PRO V10", 1.25)

	_points_row = HBoxContainer.new()
	_points_row.name = "TunePoints"
	_points_row.add_theme_constant_override("separation", 8)
	_points_row.visible = _racing
	_points_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_specs_stack.add_child(_points_row)

	_points_badge = Label.new()
	_points_badge.text = "TUNE POINTS: 0 / 12"
	_points_badge.add_theme_font_override("font", BODY_FONT)
	_points_badge.add_theme_font_size_override("font_size", 13)
	_points_badge.add_theme_color_override("font_color", UiPalette.YELLOW)
	_points_badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_points_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_points_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_points_row.add_child(_points_badge)

	_reset_button = CandyButton.new()
	_reset_button.name = "ResetButton"
	_reset_button.text = "RESET"
	_reset_button.fill_color = UiPalette.CYAN
	_reset_button.shadow_offset = 4
	_reset_button.skew_px = 8.0
	_reset_button.custom_minimum_size = Vector2(84, 30)
	_reset_button.add_theme_font_size_override("font_size", 13)
	_reset_button.pressed.connect(_reset_allocation)
	_points_row.add_child(_reset_button)

	_stats_box = VBoxContainer.new()
	_stats_box.name = "StatsBox"
	_stats_box.add_theme_constant_override("separation", 12)
	_stats_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_specs_stack.add_child(_stats_box)

	_build_paint_box()
	_build_specs_footer()


func _build_specs_header() -> void:
	## Spec-sheet masthead: chassis name + class + grade badge, then one crisp
	## horizontal hairline (never a left stripe).
	var header := HBoxContainer.new()
	header.name = "SpecsHeader"
	header.add_theme_constant_override("separation", 10)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_specs_stack.add_child(header)

	_specs_title = Label.new()
	_specs_title.text = "SHOPPING CART"
	_specs_title.add_theme_font_override("font", TITLE_FONT)
	_specs_title.add_theme_font_size_override("font_size", 24)
	_specs_title.add_theme_color_override("font_color", Color("f7f9ff"))
	_specs_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_specs_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_specs_title.clip_text = true
	_specs_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_specs_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(_specs_title)

	_specs_class_lbl = Label.new()
	_specs_class_lbl.text = "TURBO CART"
	_specs_class_lbl.add_theme_font_override("font", BODY_FONT)
	_specs_class_lbl.add_theme_font_size_override("font_size", 11)
	_specs_class_lbl.add_theme_color_override("font_color", Color(0.68, 0.75, 0.90))
	_specs_class_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_specs_class_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(_specs_class_lbl)

	_specs_grade_lbl = Label.new()
	_specs_grade_lbl.text = "S+"
	_specs_grade_lbl.add_theme_font_override("font", BODY_FONT)
	_specs_grade_lbl.add_theme_font_size_override("font_size", 13)
	_specs_grade_lbl.add_theme_color_override("font_color", INK_DEEP)
	_specs_grade_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_specs_grade_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_specs_grade_pill = _make_pill_container(_specs_grade_lbl,
		Color(0.0, 0.0, 0.0, 0.0), LEMON)
	_specs_grade_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_specs_grade_pill)

	var divider := ColorRect.new()
	divider.name = "SpecsDivider"
	divider.color = Color(1.0, 1.0, 1.0, 0.12)
	divider.custom_minimum_size = Vector2(0.0, 1.0)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_specs_stack.add_child(divider)


func _build_specs_footer() -> void:
	## Compact chassis-profile plate shown when the PAINT SHOP is closed, so the
	## bottom of the panel is never a dead void. Uniform 1 px rim, ZERO stripe.
	_specs_footer = PanelContainer.new()
	_specs_footer.name = "SpecsFooter"
	_specs_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.040, 0.048, 0.100, 0.84)
	st.set_corner_radius_all(3)
	st.skew = Vector2(0.12, 0.0)
	st.border_color = Color(1.0, 1.0, 1.0, 0.10)
	st.set_border_width_all(1)
	st.anti_aliasing = true
	st.content_margin_left = 12
	st.content_margin_right = 12
	st.content_margin_top = 6
	st.content_margin_bottom = 6
	_specs_footer.add_theme_stylebox_override("panel", st)
	_specs_stack.add_child(_specs_footer)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_specs_footer.add_child(col)

	var caption := Label.new()
	caption.text = "CHASSIS PROFILE"
	caption.add_theme_font_override("font", BODY_FONT)
	caption.add_theme_font_size_override("font_size", 9)
	caption.add_theme_color_override("font_color", SLATE)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(caption)

	_specs_notes_lbl = Label.new()
	_specs_notes_lbl.text = ""
	_specs_notes_lbl.add_theme_font_override("font", BODY_FONT)
	_specs_notes_lbl.add_theme_font_size_override("font_size", 12)
	_specs_notes_lbl.add_theme_color_override("font_color", ICE)
	_specs_notes_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_specs_notes_lbl.custom_minimum_size = Vector2(0.0, 30.0)
	_specs_notes_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_specs_notes_lbl)


func _build_paint_box() -> void:
	_paint_box = VBoxContainer.new()
	_paint_box.name = "PaintSwatchBox"
	_paint_box.add_theme_constant_override("separation", 6)
	_paint_box.visible = false
	_paint_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_specs_stack.add_child(_paint_box)

	var paint_header := HBoxContainer.new()
	paint_header.add_theme_constant_override("separation", 8)
	paint_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paint_box.add_child(paint_header)

	var paint_lbl := Label.new()
	paint_lbl.text = "PAINT SHOP"
	paint_lbl.add_theme_font_override("font", BODY_FONT)
	paint_lbl.add_theme_font_size_override("font_size", 12)
	paint_lbl.add_theme_color_override("font_color", Color(0.72, 0.78, 0.92))
	paint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paint_header.add_child(paint_lbl)

	var paint_spacer := Control.new()
	paint_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paint_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paint_header.add_child(paint_spacer)

	_paint_name_label = Label.new()
	_paint_name_label.text = "CRIMSON"
	_paint_name_label.add_theme_font_override("font", BODY_FONT)
	_paint_name_label.add_theme_font_size_override("font_size", 12)
	_paint_name_label.add_theme_color_override("font_color", Color("e63946"))
	_paint_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_paint_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paint_header.add_child(_paint_name_label)

	var swatch_row := HBoxContainer.new()
	swatch_row.name = "PaintSwatches"
	swatch_row.add_theme_constant_override("separation", 8)
	swatch_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paint_box.add_child(swatch_row)

	for sw: Dictionary in Catalog.RACER_COLORS:
		var hex: String = str(sw.get("hex", "e63946"))
		var btn := Button.new()
		btn.name = "Paint_" + hex
		btn.text = ""
		btn.custom_minimum_size = Vector2(40, 28)
		btn.focus_mode = Control.FOCUS_ALL
		btn.set_meta("skip_kit", true)
		btn.set_meta("paint_hex", hex)
		btn.pressed.connect(_on_paint_swatch_pressed.bind(hex))
		swatch_row.add_child(btn)
		_paint_buttons.append(btn)
	_refresh_paint_swatches()


func _build_quick_paint() -> void:
	## Compact quick-livery strip that lives directly above the launch row so
	## the PRO RACER can be repainted straight from the RIDES tab.
	_quick_paint_wrap = PanelContainer.new()
	_quick_paint_wrap.name = "QuickPaintWrap"
	_quick_paint_wrap.visible = false
	_quick_paint_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quick_paint_wrap.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var wrap_st := StyleBoxFlat.new()
	wrap_st.bg_color = Color(0.055, 0.065, 0.125, 0.88)
	wrap_st.set_corner_radius_all(3)
	wrap_st.skew = Vector2(0.16, 0.0)
	wrap_st.border_color = Color(1.0, 1.0, 1.0, 0.16)
	wrap_st.set_border_width_all(1)
	wrap_st.anti_aliasing = true
	wrap_st.content_margin_left = 12
	wrap_st.content_margin_right = 12
	wrap_st.content_margin_top = 4
	wrap_st.content_margin_bottom = 4
	_quick_paint_wrap.add_theme_stylebox_override("panel", wrap_st)
	_right_dock.add_child(_quick_paint_wrap)

	_quick_paint = HBoxContainer.new()
	_quick_paint.name = "QuickPaint"
	_quick_paint.add_theme_constant_override("separation", 6)
	_quick_paint.custom_minimum_size = Vector2(0.0, 20.0)
	_quick_paint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_quick_paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quick_paint_wrap.add_child(_quick_paint)

	var label := Label.new()
	label.text = "PAINT"
	label.add_theme_font_override("font", BODY_FONT)
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", Color("dce4f7"))
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quick_paint.add_child(label)

	for sw: Dictionary in Catalog.RACER_COLORS:
		var hex: String = str(sw.get("hex", "e63946"))
		var btn := Button.new()
		btn.name = "QuickPaint_" + hex
		btn.text = ""
		btn.custom_minimum_size = Vector2(22, 20)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.focus_mode = Control.FOCUS_ALL
		btn.set_meta("skip_kit", true)
		btn.set_meta("paint_hex", hex)
		btn.pressed.connect(_on_paint_swatch_pressed.bind(hex))
		_quick_paint.add_child(btn)
		_paint_buttons.append(btn)


func _build_launch_row() -> void:
	var block := VBoxContainer.new()
	block.name = "LaunchBlock"
	block.custom_minimum_size = Vector2(0.0, 74.0)
	block.add_theme_constant_override("separation", 3)
	block.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_dock.add_child(block)

	_launch_hint = Label.new()
	_launch_hint.name = "LaunchHint"
	_launch_hint.text = "Q / E SWITCH  ·  WHEEL SCROLL  ·  ESC BACK"
	_launch_hint.add_theme_font_override("font", BODY_FONT)
	_launch_hint.add_theme_font_size_override("font_size", 10)
	_launch_hint.add_theme_color_override("font_color", Color(0.76, 0.82, 0.94, 0.96))
	_launch_hint.add_theme_color_override("font_outline_color", INK_DEEP)
	_launch_hint.add_theme_constant_override("outline_size", 3)
	_launch_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_launch_hint.clip_text = true
	_launch_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	block.add_child(_launch_hint)

	_drive_button = CandyButton.new()
	_drive_button.name = "DriveButton"
	_drive_button.text = _drive_text()
	_drive_button.fill_color = UiPalette.YELLOW
	_drive_button.shadow_offset = 6
	_drive_button.skew_px = 14.0
	_drive_button.custom_minimum_size = Vector2(0.0, 56.0)
	_drive_button.add_theme_font_size_override("font_size", 24)
	_drive_button.set_meta("sfx_confirm", true)
	_drive_button.set_meta("nav_default", true)
	_drive_button.pressed.connect(_on_drive)
	block.add_child(_drive_button)


func _drive_text() -> String:
	if _racing:
		return "SAVE & RACE"
	if GameSettings.vehicle_return_scene != "":
		return "SAVE"
	return "DRIVE"


func _build_identity_strip(hud: Control) -> void:
	## Floating typography straight over the studio floor: no boxy panel and no
	## left colour stripe, just crisp display type on a soft bottom vignette.
	_identity = Control.new()
	_identity.name = "HeroIdentity"
	_identity.anchor_left = 0.0
	_identity.anchor_right = 0.0
	_identity.anchor_top = 1.0
	_identity.anchor_bottom = 1.0
	_identity.offset_left = 30.0
	_identity.offset_right = 640.0
	_identity.offset_top = -142.0
	_identity.offset_bottom = -18.0
	_identity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_identity)

	var col := VBoxContainer.new()
	col.name = "IdentityStack"
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_identity.add_child(col)

	var meta_row := HBoxContainer.new()
	meta_row.name = "MetaRow"
	meta_row.add_theme_constant_override("separation", 10)
	meta_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(meta_row)

	_grade_label = Label.new()
	_grade_label.text = "S+"
	_grade_label.add_theme_font_override("font", BODY_FONT)
	_grade_label.add_theme_font_size_override("font_size", 13)
	_grade_label.add_theme_color_override("font_color", INK_DEEP)
	_grade_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_grade_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grade_pill = _make_pill_container(_grade_label, Color(0.0, 0.0, 0.0, 0.0), LEMON)
	_grade_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meta_row.add_child(_grade_pill)

	_class_label = Label.new()
	_class_label.text = "TURBO CART"
	_class_label.add_theme_font_override("font", BODY_FONT)
	_class_label.add_theme_font_size_override("font_size", 12)
	_class_label.add_theme_color_override("font_color", Color(0.78, 0.84, 0.96))
	_class_label.add_theme_color_override("font_outline_color", INK_DEEP)
	_class_label.add_theme_constant_override("outline_size", 3)
	_class_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_class_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta_row.add_child(_class_label)

	_spec_line = Label.new()
	_spec_line.text = "·  104 KM/H  ·  750 KG  ·  PRO V10"
	_spec_line.add_theme_font_override("font", BODY_FONT)
	_spec_line.add_theme_font_size_override("font_size", 12)
	_spec_line.add_theme_color_override("font_color", ICE)
	_spec_line.add_theme_color_override("font_outline_color", INK_DEEP)
	_spec_line.add_theme_constant_override("outline_size", 3)
	_spec_line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_spec_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spec_line.clip_text = true
	_spec_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_spec_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta_row.add_child(_spec_line)

	_name_label = Label.new()
	_name_label.name = "NameLabel"
	_name_label.text = "SHOPPING CART"
	_name_label.add_theme_font_override("font", TITLE_FONT)
	_name_label.add_theme_font_size_override("font_size", 40)
	_name_label.add_theme_color_override("font_color", Color("f7f9ff"))
	_name_label.add_theme_color_override("font_outline_color", INK_DEEP)
	_name_label.add_theme_constant_override("outline_size", 8)
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_label.clip_text = true
	_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_name_label)

	_tagline_label = Label.new()
	_tagline_label.text = "Twin nitro thrusters & razor-sharp caster drifts"
	_tagline_label.add_theme_font_override("font", BODY_FONT)
	_tagline_label.add_theme_font_size_override("font_size", 13)
	_tagline_label.add_theme_color_override("font_color", ICE)
	_tagline_label.add_theme_color_override("font_outline_color", INK_DEEP)
	_tagline_label.add_theme_constant_override("outline_size", 3)
	_tagline_label.clip_text = true
	_tagline_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_tagline_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_tagline_label)


func _make_pill_container(label: Label, rim: Color, fill: Color) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = fill
	st.set_corner_radius_all(3)
	st.skew = Vector2(0.18, 0.0)
	st.border_color = rim
	st.set_border_width_all(2)
	st.anti_aliasing = true
	st.content_margin_left = 11
	st.content_margin_right = 11
	st.content_margin_top = 2
	st.content_margin_bottom = 2
	pill.add_theme_stylebox_override("panel", st)
	pill.add_child(label)
	return pill


func _make_metric(row: HBoxContainer, title: String, value: String,
		stretch_ratio: float = 1.0) -> Label:
	## Compact slanted micro-box (label + value). Uniform full-perimeter border,
	## zero left accent wedge.
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_stretch_ratio = stretch_ratio
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.040, 0.048, 0.100, 0.90)
	st.set_corner_radius_all(3)
	st.skew = Vector2(0.14, 0.0)
	st.border_color = Color(1.0, 1.0, 1.0, 0.10)
	st.set_border_width_all(1)
	st.anti_aliasing = true
	st.content_margin_left = 12
	st.content_margin_right = 12
	st.content_margin_top = 7
	st.content_margin_bottom = 8
	box.add_theme_stylebox_override("panel", st)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(col)
	var t := Label.new()
	t.text = title
	t.add_theme_font_override("font", BODY_FONT)
	t.add_theme_font_size_override("font_size", 10)
	t.add_theme_color_override("font_color", SLATE)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(t)
	var v := Label.new()
	v.text = value
	v.add_theme_font_override("font", BODY_FONT)
	v.add_theme_font_size_override("font_size", 15)
	v.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	v.clip_text = true
	v.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(v)
	row.add_child(box)
	return v


# ==========================================================================
# Portrait wall cards
# ==========================================================================


func _build_roster_cards() -> void:
	_roster_cards.clear()
	var row_top: HBoxContainer = _roster_rows.get_node_or_null("RowTop") as HBoxContainer
	var row_bot: HBoxContainer = _roster_rows.get_node_or_null("RowBot") as HBoxContainer
	if row_top == null or row_bot == null:
		return
	for i in _entries.size():
		var entry: Dictionary = _entries[i]
		var card := _ZzzPortraitCard.new()
		card.name = "RideCard_%d" % i
		card.vehicle_name = _card_name(entry)
		card.class_text = _vehicle_class_tag(entry)
		card.index_text = "%02d" % (i + 1)
		# Grade the SAME composed (tuned) entry the bottom-left strip shows, so
		# a fully-tuned PRO RACER reads S+ on its card too.
		var grade: String = _grade_for(_entry_for_index(i))
		card.grade_text = grade
		card.grade_color = _grade_color(grade)
		# Illustrated art first: instant, sharp, and free of offscreen renders.
		var portrait: Texture2D = _load_illustrated_card(str(entry.get("id", "")))
		if portrait == null:
			portrait = _thumb_cache.get(_thumb_key(entry), null) as Texture2D
		card.thumb_tex = portrait
		card.custom_minimum_size = Vector2(CARD_W, CARD_H)
		var idx: int = i
		card.pressed.connect(func() -> void:
			if _current != idx:
				_current = idx
				_show_current(true))
		# Top row holds 0,2,4,6 and bottom row 1,3,5,7: identical widths, so the
		# whole wall stays parallel and horizontally even.
		if i % 2 == 0:
			row_top.add_child(card)
		else:
			row_bot.add_child(card)
		_roster_cards.append(card)


func _thumb_key(entry: Dictionary) -> String:
	var id: String = str(entry.get("id", ""))
	if bool(entry.get("custom_paint", false)):
		return id + ":" + GameSettings.racer_color.to_lower()
	return id


static func _load_illustrated_card(id: String) -> Texture2D:
	## Illustrated studio portrait (`card_<id>.png`) — the PRIMARY card artwork,
	## so the wall renders razor-sharp on frame one with zero capture cost.
	## Cached under the plain vehicle id inside `_thumb_cache`.
	if id.is_empty():
		return null
	if _thumb_cache.has(id):
		var cached: Variant = _thumb_cache[id]
		if cached is Texture2D:
			return cached as Texture2D
	var path: String = ILLUSTRATED_CARD_DIR + "card_%s.png" % id
	if ResourceLoader.exists(path):
		var art: Texture2D = load(path) as Texture2D
		if art != null:
			_thumb_cache[id] = art
			return art
	# A PNG created after the last import has no `.import` remap yet, so read the
	# raw file. Exported builds only ship imported textures, so skip this there.
	if OS.has_feature("standalone") or OS.has_feature("template") \
			or OS.has_feature("web"):
		return null
	var abs_path: String = ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(abs_path):
		return null
	var img: Image = Image.load_from_file(abs_path)
	if img == null or img.is_empty():
		return null
	var runtime_art: ImageTexture = ImageTexture.create_from_image(img)
	if runtime_art == null:
		return null
	_thumb_cache[id] = runtime_art
	return runtime_art


# ==========================================================================
# Real 3D card thumbnails (one lightweight SubViewport, cached statically)
# ==========================================================================


func _needs_3d_thumb() -> bool:
	## The offscreen 3D rig only exists for ids that have no illustrated art.
	for entry: Dictionary in _entries:
		if _load_illustrated_card(str(entry.get("id", ""))) == null:
			return true
	return false


func _start_thumb_capture() -> void:
	if _thumbs_capturing or _entries.is_empty():
		return
	if DisplayServer.get_name() == "headless":
		return
	if not _needs_3d_thumb():
		return
	_thumbs_capturing = true
	_capture_thumbs.call_deferred()


func _seed_thumb_world(vp: SubViewport) -> void:
	var world := WorldEnvironment.new()
	world.name = "ThumbEnv"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.052, 0.060, 0.096)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.52, 0.60, 0.82)
	env.ambient_light_energy = 0.90
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.30
	world.environment = env
	vp.add_child(world)

	# Grounding plane: the thumbnail camera looks slightly down, so a large dark
	# studio floor fills the frame and carries the key light's soft shadow.
	var floor_mi := MeshInstance3D.new()
	floor_mi.name = "ThumbFloor"
	var plane := PlaneMesh.new()
	plane.size = Vector2(120.0, 120.0)
	floor_mi.mesh = plane
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.062, 0.070, 0.105)
	floor_mat.roughness = 0.55
	floor_mat.metallic = 0.25
	floor_mi.material_override = floor_mat
	floor_mi.position.y = -0.02
	vp.add_child(floor_mi)

	var key := DirectionalLight3D.new()
	key.name = "ThumbKey"
	key.rotation_degrees = Vector3(-42.0, -38.0, 0.0)
	key.light_energy = 1.55
	key.light_color = Color("fff4de")
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 24.0
	key.shadow_bias = 0.04
	vp.add_child(key)

	var rim := DirectionalLight3D.new()
	rim.name = "ThumbRim"
	rim.rotation_degrees = Vector3(-16.0, 152.0, 0.0)
	rim.light_energy = 1.45
	rim.light_color = Color("66e2ff")
	vp.add_child(rim)


func _capture_thumbs() -> void:
	if not is_inside_tree():
		_thumbs_capturing = false
		return
	var vp := SubViewport.new()
	vp.name = "ThumbRig"
	vp.size = Vector2i(THUMB_W, THUMB_H)
	vp.own_world_3d = true
	vp.transparent_bg = false
	vp.msaa_3d = Viewport.MSAA_4X
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	_seed_thumb_world(vp)

	for i in _entries.size():
		if not is_inside_tree():
			break
		var entry: Dictionary = _entries[i]
		var key: String = _thumb_key(entry)
		if _thumb_cache.has(key):
			continue
		# Illustrated art is the card's primary portrait — never re-render it.
		if _load_illustrated_card(str(entry.get("id", ""))) != null:
			continue
		var tex: Texture2D = await _render_thumb(vp, entry)
		if tex == null:
			continue
		_thumb_cache[key] = tex
		if i < _roster_cards.size() and is_instance_valid(_roster_cards[i]):
			_roster_cards[i].set_thumb(tex)

	if is_instance_valid(vp):
		vp.queue_free()
	_thumbs_capturing = false
	if _thumb_dirty and is_inside_tree():
		# A livery swap landed mid-capture and erased a cached portrait: run one
		# more pass (the flag is only ever set by a paint change, so no loop).
		_thumb_dirty = false
		_start_thumb_capture.call_deferred()


func _render_thumb(vp: SubViewport, entry: Dictionary) -> Texture2D:
	if not is_instance_valid(vp) or not is_inside_tree():
		return null
	var stage := Node3D.new()
	stage.name = "ThumbStage"
	vp.add_child(stage)

	var holder: Node3D = VehicleVisual.build(entry)
	if holder == null:
		stage.queue_free()
		return null
	stage.add_child(holder)

	var vl: float = maxf(float(entry.get("length", 2.4)), 0.5)
	var vh: float = maxf(float(entry.get("height", 1.4)), 0.4)
	var vw: float = maxf(float(entry.get("width", vl * 0.58)), 0.4)
	var span: float = 0.5 * sqrt(vl * vl + vw * vw)
	var tan_h: float = tan(deg_to_rad(THUMB_FOV) * 0.5) * (float(THUMB_W) / float(THUMB_H))
	var dist: float = maxf(3.0, span / maxf(tan_h * THUMB_FILL, 0.04))
	var ang: float = deg_to_rad(THUMB_AZIMUTH)
	var eye := Vector3(sin(ang) * dist, dist * 0.34 + vh * 0.50, -cos(ang) * dist)

	var cam := Camera3D.new()
	cam.name = "ThumbCam"
	cam.fov = THUMB_FOV
	cam.near = 0.05
	cam.far = 90.0
	stage.add_child(cam)
	cam.look_at_from_position(eye, Vector3(0.0, vh * 0.42, 0.0), Vector3.UP)
	cam.current = true

	for _f in 3:
		if not is_inside_tree():
			break
		await get_tree().process_frame
	if not is_inside_tree():
		return null
	await RenderingServer.frame_post_draw
	if not is_inside_tree():
		return null
	var tex: ImageTexture = null
	var vp_tex: ViewportTexture = vp.get_texture() if is_instance_valid(vp) else null
	if vp_tex != null:
		var img: Image = vp_tex.get_image()
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	if is_instance_valid(cam):
		cam.current = false
	if is_instance_valid(stage):
		stage.queue_free()
	await get_tree().process_frame
	return tex


func _refresh_racer_thumb() -> void:
	## A fresh livery only invalidates a *3D-captured* PRO RACER portrait. When
	## the illustrated card art exists it stays razor-sharp on the card instead
	## of blanking into the placeholder while a new render is queued.
	var recapture: bool = false
	for i in _entries.size():
		var entry: Dictionary = _entries[i]
		if not bool(entry.get("custom_paint", false)):
			continue
		var illustrated: Texture2D = _load_illustrated_card(str(entry.get("id", "")))
		if illustrated != null:
			if i < _roster_cards.size() and is_instance_valid(_roster_cards[i]):
				_roster_cards[i].set_thumb(illustrated)
			continue
		_thumb_cache.erase(_thumb_key(entry))
		if i < _roster_cards.size() and is_instance_valid(_roster_cards[i]):
			_roster_cards[i].set_thumb(null)
		recapture = true
	if recapture:
		_thumb_dirty = true
		_start_thumb_capture()


# ==========================================================================
# Stats / tune / paint construction
# ==========================================================================


func _stat_title_label(text_val: String, width: float, align: HorizontalAlignment,
		color: Color, font_size: int = 14) -> Label:
	var label := Label.new()
	label.text = text_val
	label.custom_minimum_size = Vector2(width, 0)
	label.size_flags_horizontal = 0
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", BODY_FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _make_stat_bar(color: Color, bar_w: float) -> StatBar:
	var bar := StatBar.new()
	bar.fill_color = color
	bar.bar_height = 17.0
	bar.custom_minimum_size = Vector2(bar_w, 24.0)
	bar.size_flags_horizontal = 0
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return bar


func _build_stats() -> void:
	for stat: Dictionary in STATS:
		var key: String = str(stat["key"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_stats_box.add_child(row)

		row.add_child(_stat_title_label(str(stat["label"]), 82.0,
			HORIZONTAL_ALIGNMENT_RIGHT, Color(0.86, 0.90, 1.0), 13))
		var bar := _make_stat_bar(stat["color"] as Color, 252.0)
		row.add_child(bar)
		var rating := _stat_title_label("5/10", 46.0,
			HORIZONTAL_ALIGNMENT_LEFT, UiPalette.CYAN, 14)
		row.add_child(rating)

		_stat_bars[key] = bar
		_stat_ratings[key] = rating


func _build_racing_stats() -> void:
	for stat: Dictionary in RACING_STATS:
		var key: String = str(stat["key"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_stats_box.add_child(row)

		row.add_child(_stat_title_label(str(stat["label"]), 82.0,
			HORIZONTAL_ALIGNMENT_RIGHT, Color(0.86, 0.90, 1.0), 13))
		var bar := _make_stat_bar(stat["color"] as Color, 196.0)
		row.add_child(bar)

		var ctrl_row := HBoxContainer.new()
		ctrl_row.add_theme_constant_override("separation", 4)
		row.add_child(ctrl_row)

		var minus := _SlashStepper.new()
		minus.glyph_text = "−"
		minus.custom_minimum_size = Vector2(30, 26)
		minus.pressed.connect(_adjust_stat.bind(key, -1))
		ctrl_row.add_child(minus)

		var pts := _stat_title_label("3", 22.0, HORIZONTAL_ALIGNMENT_CENTER,
			UiPalette.YELLOW, 16)
		ctrl_row.add_child(pts)

		var plus := _SlashStepper.new()
		plus.glyph_text = "+"
		plus.custom_minimum_size = Vector2(30, 26)
		plus.pressed.connect(_adjust_stat.bind(key, 1))
		ctrl_row.add_child(plus)

		_alloc_points[key] = pts
		_alloc_minus[key] = minus
		_alloc_plus[key] = plus
		_stat_bars[key] = bar


# ==========================================================================
# Tabs
# ==========================================================================


func _on_tab_pressed(tab_id: int) -> void:
	if _tab == tab_id:
		return
	_play_select_sfx(SFX_CLICK, -22.0)
	_set_tab(tab_id, true)


func _set_tab(tab_id: int, refresh_focus: bool) -> void:
	_tab = clampi(tab_id, TAB_RIDES, TAB_SPECS)
	for i in _tab_buttons.size():
		var tab: _ZzzTab = _tab_buttons[i]
		if is_instance_valid(tab):
			tab.selected_now = i == _tab
			tab.queue_redraw()
	if _roster_scroll != null:
		_roster_scroll.visible = _tab == TAB_RIDES
	if _specs_panel != null:
		_specs_panel.visible = _tab == TAB_SPECS
	_refresh_quick_paint()
	if refresh_focus:
		MenuNav.refresh()


func _refresh_quick_paint() -> void:
	if _quick_paint_wrap == null or _quick_paint == null:
		return
	var entry: Dictionary = _composed_current()
	var has_paint: bool = not _entries.is_empty() and bool(entry.get("custom_paint", false))
	var want: bool = has_paint and _tab == TAB_RIDES
	if _quick_paint_wrap.visible != want:
		_quick_paint_wrap.visible = want
		MenuNav.refresh()


# ==========================================================================
# Selection / view update
# ==========================================================================


func _enter() -> void:
	UiAnim.slide_in(_top_bar, Vector2(0.0, -26.0), 0.26)
	UiAnim.slide_in(_right_dock, Vector2(42.0, 0.0), 0.28)
	UiAnim.slide_in(_identity, Vector2(0.0, 26.0), 0.30)
	MenuNav.refresh()
	call_deferred("_frame_active_card")
	if _entries.is_empty():
		MenuNav.focus(_back_button)
	else:
		MenuNav.focus(_drive_button)


func _frame_active_card() -> void:
	## The horizontal wall has no valid width until its first layout pass, so
	## frame the active portrait one frame later (flash-free, no tween).
	if not is_inside_tree():
		return
	await get_tree().process_frame
	_reveal_index(_current, true)


func _report_layout() -> void:
	await UiKit.report_screen(self, "vehicle_select:racing" if _racing else "vehicle_select:roster")


func _on_resized() -> void:
	## Keep the pinhole framing valid when the window (and the stretched
	## SubViewport) changes size under an already-built roster.
	if _entries.is_empty() or _holder == null or _camera == null:
		return
	_frame_camera(_composed_current())
	if not _dragging:
		_camera.fov = _cam_fov_target
		_camera.position = _cam_pos_target
		_camera.look_at(_cam_look_target, Vector3.UP)


func _show_current(animate: bool = true) -> void:
	if _entries.is_empty():
		return
	var entry: Dictionary = _composed_current()
	if entry.is_empty():
		return
	_swap_model(animate)
	_name_label.text = str(entry.get("name", "")).to_upper()
	_class_label.text = _vehicle_class_name(entry)
	_tagline_label.text = _tagline(entry)
	_index_label.text = "%02d / %02d" % [_current + 1, _entries.size()]
	if _watermark != null:
		_watermark.index_text = "%02d" % (_current + 1)
		_watermark.queue_redraw()
	for i in _roster_cards.size():
		_roster_cards[i].set_selected(i == _current)
	var paint_entry: Dictionary = entry
	var want_paint: bool = bool(paint_entry.get("custom_paint", false))
	var paint_changed: bool = _paint_box.visible != want_paint
	_paint_box.visible = want_paint
	if want_paint:
		_refresh_paint_swatches()
	_refresh_quick_paint()
	if paint_changed:
		# Newly shown / hidden swatches need explicit focus neighbours, and a
		# hidden swatch must never keep owning the ring.
		MenuNav.refresh()
	_refresh_grades_and_metrics()
	if animate:
		_reveal_index(_current, false)
	if _racing:
		_fill_racing_stats(entry)
	else:
		_fill_stats(entry)


func _grade_pill_style(color: Color) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = color
	st.set_corner_radius_all(3)
	st.skew = Vector2(0.18, 0.0)
	st.border_color = Color(1.0, 1.0, 1.0, 0.30)
	st.set_border_width_all(1)
	st.anti_aliasing = true
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 2
	st.content_margin_bottom = 2
	return st


func _reveal_index(index: int, instant: bool) -> void:
	## Keep the active portrait framed inside the horizontal wall.
	if _roster_scroll == null or not _roster_scroll.visible:
		return
	if index < 0 or index >= _roster_cards.size():
		return
	var col: int = floori(float(index) / 2.0)
	var view_w: float = _roster_scroll.size.x
	var content_w: float = _roster_content_width()
	if view_w < 10.0:
		return
	var card_left: float = float(col) * (CARD_W + CARD_GAP)
	var card_right: float = card_left + CARD_W
	var view_left: float = _roster_scroll.scroll_horizontal
	var view_right: float = view_left + view_w
	var target: float = view_left
	if card_left < view_left + 6.0:
		target = card_left - 6.0
	elif card_right > view_right - 6.0:
		target = card_right - view_w + 6.0
	target = clampf(target, 0.0, maxf(content_w - view_w, 0.0))
	if is_equal_approx(target, view_left):
		return
	if instant:
		_roster_scroll.scroll_horizontal = int(round(target))
		return
	if _roster_tween != null and _roster_tween.is_valid():
		_roster_tween.kill()
	_roster_tween = create_tween()
	_roster_tween.tween_property(_roster_scroll, "scroll_horizontal", int(round(target)), 0.22) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _roster_content_width() -> float:
	var cols: int = int(ceil(float(_entries.size()) / 2.0))
	if cols < 1:
		return 0.0
	return float(cols) * CARD_W + float(cols - 1) * CARD_GAP


func _scroll_roster_by(amount: float) -> void:
	if _roster_scroll == null or not _roster_scroll.visible:
		return
	var view_w: float = _roster_scroll.size.x
	var max_scroll: float = maxf(_roster_content_width() - view_w, 0.0)
	var target: float = clampf(
		float(_roster_scroll.scroll_horizontal) + amount, 0.0, max_scroll)
	if _roster_tween != null and _roster_tween.is_valid():
		_roster_tween.kill()
	_roster_tween = create_tween()
	_roster_tween.tween_property(_roster_scroll, "scroll_horizontal", int(round(target)), 0.18) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


# ==========================================================================
# Input
# ==========================================================================


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			var dock_left: float = size.x - DOCK_LEFT
			var in_stage: bool = mb.position.x < dock_left \
				and mb.position.y > 70.0 and mb.position.y < size.y - 120.0
			if mb.pressed and in_stage:
				_dragging = true
			elif not mb.pressed:
				_dragging = false
		elif mb.pressed and _roster_scroll != null and _roster_scroll.is_visible_in_tree():
			var over: bool = _roster_scroll.get_global_rect().has_point(mb.position)
			if over and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				UiKit.consume_input(self)
				_scroll_roster_by(-90.0)
			elif over and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				UiKit.consume_input(self)
				_scroll_roster_by(90.0)
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		if _model_root != null:
			_model_root.rotation.y = fposmod(
				_model_root.rotation.y + mm.relative.x * 0.012, TAU)
			_spin_velocity = clampf(mm.relative.x * 0.14, -4.5, 4.5)


func _notification(what: int) -> void:
	# Alt-tabbing away mid-drag used to leave `_dragging` stuck on, which froze
	# the turntable auto-spin until the next click inside the stage.
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_dragging = false


func _unhandled_input(event: InputEvent) -> void:
	if SceneLoader.is_busy():
		return
	if event.is_action_pressed("ui_cancel"):
		UiKit.consume_input(self)
		_on_back()
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo:
			if key.keycode == KEY_Q or key.keycode == KEY_PAGEUP:
				UiKit.consume_input(self)
				_step(-1)
				return
			elif key.keycode == KEY_E or key.keycode == KEY_PAGEDOWN:
				UiKit.consume_input(self)
				_step(1)
				return
	elif event is InputEventJoypadButton:
		var pad_btn := event as InputEventJoypadButton
		if pad_btn.pressed:
			if pad_btn.button_index == JOY_BUTTON_LEFT_SHOULDER:
				UiKit.consume_input(self)
				_step(-1)
				return
			elif pad_btn.button_index == JOY_BUTTON_RIGHT_SHOULDER:
				UiKit.consume_input(self)
				_step(1)
				return
	# NOTE: Left/Right are deliberately NOT bound to `_step()` here. They belong
	# to MenuNav's focus ring, so tuning a stepper or picking a paint swatch can
	# never accidentally swap the ride out from under the player. Ride cycling
	# lives on Q/E, PageUp/PageDown, LB/RB and the portrait cards themselves.


# ==========================================================================
# Per-frame showroom juice
# ==========================================================================


func _process(delta: float) -> void:
	_time += delta
	var rm: bool = GameSettings.reduce_motion
	if _model_root != null:
		if not _dragging and not rm:
			_spin_velocity = UiAnim.damp(_spin_velocity, 0.44, delta, 3.2)
			_model_root.rotation.y += delta * _spin_velocity
		# Keep the yaw bounded: letting it grow forever eventually costs float
		# precision in the transform and it can never be "reset" by a later read.
		_model_root.rotation.y = fposmod(_model_root.rotation.y, TAU)
	if _holder != null:
		var idle: float = 0.0 if rm else sin(_time * 1.9) * 0.022
		_holder.position = Vector3(_anim_pos_offset.x, idle + _anim_pos_offset.y, _anim_pos_offset.z)
		_holder.rotation_degrees = Vector3(_anim_rot_offset.x,
			_holder_yaw_deg + _anim_rot_offset.y, _anim_rot_offset.z)
	if _camera != null:
		if rm:
			# Reduced motion: no FOV easing, no orbit sway, no landing thump —
			# the camera is welded to the framing target every frame.
			_cam_thump = 0.0
			_camera.fov = _cam_fov_target
			_camera.position = _cam_pos_target
		else:
			_camera.fov = UiAnim.damp(_camera.fov, _cam_fov_target, delta, 7.5)
			var orbit_sway := Vector3(sin(_time * 0.55) * 0.14, cos(_time * 0.42) * 0.045, 0.0)
			var goal_pos: Vector3 = _cam_pos_target + orbit_sway
			if _cam_thump > 0.0001:
				_cam_thump = UiAnim.damp(_cam_thump, 0.0, delta, 7.0)
			goal_pos.y -= _cam_thump
			_camera.position = _camera.position.lerp(goal_pos, 1.0 - exp(-delta * 7.0))
		_camera.look_at(_cam_look_target, Vector3.UP)
	if _tech_ring_root != null:
		if not rm:
			_tech_ring_root.rotation.y -= delta * 0.35
		_tech_ring_root.rotation.y = fposmod(_tech_ring_root.rotation.y, TAU)
	if _ring_flash > 0.0005:
		_ring_flash = UiAnim.damp(_ring_flash, 0.0, delta, 6.0)
	if _floor_pulse > 0.0005:
		_floor_pulse = UiAnim.damp(_floor_pulse, 0.0, delta, 5.0)
	if _ring_mat != null:
		_ring_mat.emission_energy_multiplier = 2.2 + _ring_flash * 3.8
	if _tech_seg_mat != null:
		_tech_seg_mat.emission_energy_multiplier = 1.6 + _ring_flash * 3.0
	_accent_now = _accent_now.lerp(_accent_target, 1.0 - exp(-delta * 9.0))
	_apply_accent_to_materials()
	if _motes != null:
		_motes.emitting = _motes_enabled()


func _trigger_ring_flash(amount: float, floor_amount: float = 0.0) -> void:
	## Strobe feedback for a select / tune / paint action. Reduced Motion skips
	## the flash entirely instead of just shortening it (the floor shader pulse
	## is a full-screen luminance strobe, which is exactly what the setting is
	## meant to suppress).
	if GameSettings.reduce_motion:
		return
	_ring_flash = maxf(_ring_flash, amount)
	if floor_amount > 0.0:
		_floor_pulse = maxf(_floor_pulse, floor_amount)


func _apply_accent_to_materials() -> void:
	## Upload accent/pulse only when the value actually moved. This runs every
	## frame from `_process`, and a ShaderMaterial param write invalidates the
	## material, so unconditional writes used to re-upload the floor shader 60x/s.
	var accent_changed: bool = not _accent_now.is_equal_approx(_last_applied_accent)
	var pulse_changed: bool = absf(_floor_pulse - _last_applied_pulse) > 0.002
	if not accent_changed and not pulse_changed:
		return
	if accent_changed:
		_last_applied_accent = _accent_now
		if _ring_mat != null:
			_ring_mat.albedo_color = _accent_now
			_ring_mat.emission = _accent_now
		if _tech_seg_mat != null:
			_tech_seg_mat.albedo_color = _accent_now
			_tech_seg_mat.emission = _accent_now
		if _floor_mat != null:
			_floor_mat.set_shader_parameter("accent_color", _accent_now)
		if _accent_rim != null:
			_accent_rim.light_color = _accent_now
	if pulse_changed:
		_last_applied_pulse = _floor_pulse
		if _floor_mat != null:
			_floor_mat.set_shader_parameter("accent_pulse", _floor_pulse)


func _gamepad_active() -> bool:
	## Null-safe InputSetup read: the autoload can be missing in cut-down test
	## harnesses, and a hard reference there used to abort the whole screen.
	return InputSetup != null and bool(InputSetup.get("last_input_is_gamepad"))


func _ensure_input_setup_signal() -> void:
	if InputSetup == null or not InputSetup.has_signal("input_device_changed"):
		return
	if not InputSetup.input_device_changed.is_connected(_on_input_device_changed):
		InputSetup.input_device_changed.connect(_on_input_device_changed)


func _on_input_device_changed(is_gamepad: bool) -> void:
	_set_hint_text(is_gamepad)


func _set_hint_text(gamepad: bool) -> void:
	if _launch_hint == null:
		return
	_launch_hint.text = "LB / RB SWITCH  ·  B BACK" if gamepad \
		else "Q / E SWITCH  ·  WHEEL SCROLL  ·  ESC BACK"


func _motes_enabled() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	return not GameSettings.reduce_motion


func _adjust_stat(key: String, direction: int) -> void:
	if not _racing or _entries.is_empty():
		return
	var points: int = int(_allocation.get(key, 0))
	var total: int = Catalog.allocation_total(_allocation)
	if direction > 0:
		if points >= Catalog.RACING_STAT_MAX or total >= Catalog.RACING_STAT_POINTS:
			return
	elif points <= 0:
		return
	_allocation[key] = points + direction
	_play_select_sfx(SFX_CLICK, -22.0)
	_trigger_ring_flash(0.65)
	_fill_racing_stats(_composed_current())
	_refresh_grades_and_metrics()


func _reset_allocation() -> void:
	if not _racing or _entries.is_empty():
		return
	_allocation = Catalog.default_allocation()
	_play_select_sfx(SFX_CLICK, -22.0)
	_trigger_ring_flash(0.7)
	_fill_racing_stats(_composed_current())
	_refresh_grades_and_metrics()


func _entry_index(id: String) -> int:
	for index in _entries.size():
		if str(_entries[index].get("id", "")) == id:
			return index
	return 0


func _entry_for_index(idx: int) -> Dictionary:
	## One canonical "what the player actually gets" entry: a tuned racing
	## composition when racing, the stock catalog entry otherwise. Used by the
	## roster cards so their grade badges match the bottom-left strip exactly.
	if _entries.is_empty():
		return {}
	var base: Dictionary = _entries[clampi(idx, 0, _entries.size() - 1)]
	var out: Dictionary = Catalog.compose_racing_entry(str(base.get("id", "")), _allocation) \
		if _racing else base.duplicate()
	if bool(out.get("custom_paint", false)):
		out["paint_color"] = GameSettings.racer_color_value()
	return out


func _composed_current() -> Dictionary:
	if _entries.is_empty():
		return {}
	return _entry_for_index(_current)


func _spec_line_text(entry: Dictionary) -> String:
	var speed_kmh: int = roundi(float(entry.get("max_speed", 0.0)) * 3.6)
	var mass_kg: int = roundi(float(entry.get("mass", 0.0)))
	return "·  %d KM/H  ·  %d KG  ·  %s" % [speed_kmh, mass_kg, _drive_tag(entry)]


func _update_specs_header(entry: Dictionary, grade: String, grade_col: Color) -> void:
	if _specs_title != null:
		_specs_title.text = str(entry.get("name", "")).to_upper()
	if _specs_class_lbl != null:
		_specs_class_lbl.text = _vehicle_class_name(entry)
	if _specs_grade_lbl != null:
		_specs_grade_lbl.text = grade
		_specs_grade_lbl.add_theme_color_override("font_color", INK_DEEP)
	if _specs_grade_pill != null:
		_specs_grade_pill.add_theme_stylebox_override("panel", _grade_pill_style(grade_col))
	if _specs_notes_lbl != null:
		var tip: String = "Tune with − / +, then SAVE & RACE." if _racing \
			else "Q / E cycles rides  ·  drag the turntable to spin."
		_specs_notes_lbl.text = _tagline(entry) + "\n" + tip


func _sync_specs_footer() -> void:
	## The compact chassis-profile plate and the paint shop never share the
	## bottom of the SPECS panel (PAINT SHOP needs the room when it is open).
	if _specs_footer != null and _paint_box != null:
		_specs_footer.visible = not _paint_box.visible


func _refresh_grades_and_metrics() -> void:
	## Single source of truth for every grade badge + metric readout: roster
	## cards, the bottom-left strip and the SPECS header can never disagree
	## after a tune point is spent.
	if _entries.is_empty():
		return
	var entry: Dictionary = _composed_current()
	if entry.is_empty():
		return
	var grade: String = _grade_for(entry)
	var grade_col: Color = _grade_color(grade)
	for i in _roster_cards.size():
		var card: _ZzzPortraitCard = _roster_cards[i]
		if not is_instance_valid(card):
			continue
		var card_grade: String = _grade_for(_entry_for_index(i))
		card.grade_text = card_grade
		card.grade_color = _grade_color(card_grade)
		card.queue_redraw()
	if _grade_label != null:
		_grade_label.text = grade
		_grade_label.add_theme_color_override("font_color", INK_DEEP)
	if _grade_pill != null:
		_grade_pill.add_theme_stylebox_override("panel", _grade_pill_style(grade_col))
	_update_specs_header(entry, grade, grade_col)
	if _spec_speed != null:
		_spec_speed.text = "%d KM/H" % roundi(float(entry.get("max_speed", 0.0)) * 3.6)
	if _spec_weight != null:
		_spec_weight.text = "%d KG" % roundi(float(entry.get("mass", 0.0)))
	if _spec_drive != null:
		_spec_drive.text = _drive_tag(entry)
	if _spec_line != null:
		_spec_line.text = _spec_line_text(entry)
	_sync_specs_footer()


func _vehicle_class_name(entry: Dictionary) -> String:
	## Classified STRICTLY by chassis id. `Catalog.compose_racing_entry()` marks
	## every racing build with `racing = true`, so trusting that flag turned a
	## TAXI into a "PRO GRAND PRIX" in racing mode.
	match str(entry.get("id", "")):
		"shopping_cart":
			return "TURBO CART"
		"race_car":
			return "PRO GRAND PRIX"
		"sports":
			return "SUPER SPORT"
		"police":
			return "INTERCEPTOR"
		"taxi":
			return "CITY CAB"
		"van", "truck":
			return "HEAVYWEIGHT"
		_:
			if str(entry.get("id", "")).begins_with("race_car_"):
				return "PRO GRAND PRIX"
			return "STREET CLASS"


func _vehicle_class_tag(entry: Dictionary) -> String:
	match str(entry.get("id", "")):
		"shopping_cart":
			return "TURBO CART"
		"sports":
			return "SUPER"
		"police":
			return "PURSUIT"
		"race_car":
			return "GP PRO"
		"sedan":
			return "STREET"
		"taxi":
			return "CITY"
		"van":
			return "HAULER"
		"truck":
			return "HEAVY"
		_:
			return "STREET"


func _vehicle_accent_color(entry: Dictionary) -> Color:
	var id: String = str(entry.get("id", ""))
	if id == "race_car" or id.begins_with("race_car_"):
		return GameSettings.racer_color_value()
	match id:
		"shopping_cart":
			return UiPalette.YELLOW
		"sedan":
			return UiPalette.CYAN
		"sports":
			return UiPalette.RED
		"taxi":
			return Color("ffd22e")
		"van":
			return UiPalette.BLUE
		"truck":
			return UiPalette.ORANGE
		"police":
			return UiPalette.BLUE
		_:
			return UiPalette.YELLOW


func _grade_for(entry: Dictionary) -> String:
	var score: float = 0.0
	for key: String in ["top_speed", "accel", "grip"]:
		score += Catalog.stat_ratio(entry, key, _ranges)
	if score >= 2.6:
		return "S+"
	if score >= 1.9:
		return "S"
	if score >= 1.05:
		return "A"
	return "B"


func _grade_color(grade: String) -> Color:
	if grade == "S+" or grade == "S":
		return LEMON
	if grade == "A":
		return UiPalette.CYAN
	return Color("9aa6c2")


func _drive_tag(entry: Dictionary) -> String:
	match str(entry.get("id", "")):
		"race_car":
			return "PRO V10"
		"sports":
			return "TWIN JET"
		"police":
			return "PURSUIT V8"
		"truck":
			return "DIESEL RIG"
		"van":
			return "TURBO V8"
		"taxi":
			return "CITY I4"
		"sedan":
			return "INLINE-4"
		"shopping_cart":
			return "LEG POWER"
		_:
			return "STOCK"


func _tagline(entry: Dictionary) -> String:
	match str(entry.get("id", "")):
		"shopping_cart":
			return "Twin nitro thrusters & razor-sharp caster drifts"
		"sports":
			return "Apex-hungry drift whip with razor turn-in"
		"race_car":
			return "Flat-out F1 grip and pit-lane precision"
		"police":
			return "Interceptor J-turns with strobe authority"
		"taxi":
			return "Arcade hop-in, sideways city sprints"
		"van":
			return "Hydraulic bounce and heavy-duty hauls"
		"truck":
			return "Juggernaut weight that shoves through traffic"
		"sedan":
			return "Clean, planted tuner for everyday apexes"
		_:
			return "Ready to shred the slop"


func _card_name(entry: Dictionary) -> String:
	## Full catalog name on the card nameplate (`_ellipsize` trims if a future
	## vehicle ever outruns the 144 px ribbon).
	return str(entry.get("name", "RIDE")).to_upper()


# ==========================================================================
# Paint
# ==========================================================================


func _on_paint_swatch_pressed(hex: String) -> void:
	GameSettings.set_racer_color(hex)
	if Network.is_session_active():
		Network.set_local_vehicle_loadout()
	_refresh_paint_swatches()
	_play_select_sfx(SFX_CLICK, -20.0)
	_trigger_ring_flash(0.85, 0.8)
	var entry: Dictionary = _composed_current()
	# Repaint every accent surface that is already on screen before the live
	# body repaint, so the ring / floor / grade pill flip to the new livery
	# on the same frame.
	var accent: Color = _vehicle_accent_color(entry)
	_accent_target = accent
	_accent_now = accent
	if _current >= 0 and _current < _roster_cards.size():
		_roster_cards[_current].grade_color = _grade_color(_grade_for(entry))
		_roster_cards[_current].queue_redraw()
	_repaint_holder(entry)
	_refresh_racer_thumb()


func _repaint_holder(entry: Dictionary) -> void:
	## Zero-hitch live livery swap. Rebuilding the whole GLB via `_swap_model()`
	## threw away the holder's rest pose (momentary floating/squash) and re-ran
	## the outline pass for a single albedo change. This mirrors
	## `VehicleVisual._apply_custom_paint()` but duplicates the material that is
	## already on the surface, so its `next_pass` ink outline survives.
	if _holder == null or not is_instance_valid(_holder):
		return
	if not bool(entry.get("custom_paint", false)):
		return
	var paint_col: Color = GameSettings.racer_color_value()
	var target_node: String = str(entry.get("paint_node", "body")).to_lower()
	var target_surf: int = int(entry.get("paint_surface", 1))
	var queue: Array[Node] = [_holder]
	while not queue.is_empty():
		var n: Node = queue.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null \
					and (target_node == "" or mi.name.to_lower().contains(target_node)) \
					and target_surf >= 0 and target_surf < mi.mesh.get_surface_count():
				var base: Material = mi.get_active_material(target_surf)
				var paint: StandardMaterial3D
				if base is StandardMaterial3D:
					paint = (base as StandardMaterial3D).duplicate() as StandardMaterial3D
				else:
					paint = StandardMaterial3D.new()
					paint.roughness = 0.22
					paint.metallic = 0.14
					paint.clearcoat_enabled = true
					paint.clearcoat = 0.65
					paint.clearcoat_roughness = 0.14
					if base != null:
						paint.next_pass = base.next_pass
				paint.albedo_color = paint_col
				mi.set_surface_override_material(target_surf, paint)
		for child: Node in n.get_children():
			queue.append(child)


func _refresh_paint_swatches() -> void:
	var current_hex: String = GameSettings.racer_color.to_lower()
	var paint_name: String = "CUSTOM"
	var paint_col: Color = Color("e63946")
	for sw: Dictionary in Catalog.RACER_COLORS:
		if str(sw.get("hex", "e63946")).to_lower() == current_hex:
			paint_name = str(sw.get("name", "CUSTOM"))
			paint_col = Color.from_string(current_hex, paint_col)
			break
	if _paint_name_label != null:
		_paint_name_label.text = paint_name
		_paint_name_label.add_theme_color_override("font_color", paint_col)
	for btn: Button in _paint_buttons:
		if not is_instance_valid(btn):
			continue
		var hex: String = str(btn.get_meta("paint_hex", "e63946")).to_lower()
		var picked: bool = hex == current_hex
		var st := StyleBoxFlat.new()
		st.bg_color = Color.from_string(hex, Color("e63946"))
		st.set_corner_radius_all(3)
		st.set_border_width_all(2)
		st.border_color = Color(1.0, 1.0, 1.0, 0.32) if picked \
			else Color(0.0, 0.0, 0.0, 0.35)
		st.skew = Vector2(0.20, 0.0)
		st.anti_aliasing = true
		for state_name: String in ["normal", "hover", "pressed"]:
			btn.add_theme_stylebox_override(state_name, st)
		var foc := st.duplicate() as StyleBoxFlat
		foc.border_color = LIME if picked else Color.WHITE
		foc.set_border_width_all(3)
		btn.add_theme_stylebox_override("focus", foc)


# ==========================================================================
# Model / camera
# ==========================================================================


func _swap_model(animate: bool) -> void:
	if _holder != null:
		_model_root.remove_child(_holder)
		_holder.queue_free()
		_holder = null
	if _select_tween != null and _select_tween.is_valid():
		_select_tween.kill()
	_select_tween = null
	var entry: Dictionary = _composed_current()
	_holder = VehicleVisual.build(entry)
	_holder_yaw_deg = float(entry.get("yaw", 0.0))
	_model_root.add_child(_holder)
	# A rapid-switch frame used to keep the previous car's tween offsets and
	# squash scale, which left the incoming ride floating / crooked. Reset the
	# rest pose FIRST, before any branch below can start a new animation.
	_snap_select_rest()
	_frame_camera(entry)
	_accent_target = _vehicle_accent_color(entry)
	if animate:
		_trigger_ring_flash(1.0, 1.0)
		var rig: Node = _live_rig()
		if rig != null and rig.has_method("trigger_select_fx"):
			rig.trigger_select_fx()
		_play_select_sfx(_select_sfx_for(entry))
		if GameSettings.reduce_motion:
			_snap_select_rest()
			if _camera != null:
				_camera.fov = _cam_fov_target
				_camera.position = _cam_pos_target
				_camera.look_at(_cam_look_target, Vector3.UP)
		else:
			_play_select_animation(entry)
	else:
		_accent_now = _accent_target
		if _camera != null:
			_camera.fov = _cam_fov_target
			_camera.position = _cam_pos_target
			_camera.look_at(_cam_look_target, Vector3.UP)


func _frame_camera(entry: Dictionary) -> void:
	## Exact pinhole framing for the LEFT open bay (0 .. vw - 576).
	##
	## The camera sits at z = -dist looking toward +Z; in that basis world +X
	## projects to screen-LEFT. With bay_center = (vw - 576) * 0.5 the ratio
	## (bay_center - half_w) / half_w is negative (~ -0.45 at 720p), so bias_x
	## is negative and the car is pushed cleanly into the left half — never
	## touching the portrait wall. `dist` is solved from the vehicle footprint
	## against the bay's half-width so a truck / van never clips the dock.
	var vw: float = maxf(size.x, 640.0)
	var vh_px: float = maxf(size.y, 360.0)
	var half_w_px: float = vw * 0.5
	var bay_center: float = (vw - DOCK_LEFT) * 0.5
	var bay_half_frac: float = clampf(bay_center / half_w_px, 0.20, 0.90)
	var vl: float = float(entry.get("length", 2.4))
	var vh: float = float(entry.get("height", 1.5))
	var v_width: float = float(entry.get("width", vl * 0.58))
	var bound_r: float = 0.5 * sqrt(vl * vl + v_width * v_width)
	var tan_h: float = tan(deg_to_rad(_cam_fov_target) * 0.5) * (vw / vh_px)
	# Pulled back ~8-10% from the raw fit so tall/long bodies (VAN, BOX TRUCK)
	# never crowd the bottom-left title strip, and the look target sits a touch
	# lower so the car reads slightly higher in the bay.
	var dist: float = maxf(4.65 + maxf(vh * 0.36, vl * 0.28),
		(bound_r / maxf(bay_half_frac * tan_h, 0.15)) * 1.15)
	var bias_x: float = ((bay_center - half_w_px) / half_w_px) * tan_h * dist
	_cam_look_target = Vector3(bias_x, vh * 0.36, 0.0)
	_cam_pos_target = Vector3(bias_x, 1.48 + vh * 0.34, -dist)


func _live_rig() -> Node:
	if _holder == null:
		return null
	if _holder.has_meta("live_rig"):
		var meta_rig: Variant = _holder.get_meta("live_rig")
		if meta_rig is Node:
			return meta_rig as Node
	for child: Node in _holder.get_children():
		if child.name == "LiveRig":
			return child
		for grand: Node in child.get_children():
			if grand.name == "LiveRig":
				return grand
	return null


func _snap_select_rest() -> void:
	## Canonical rest pose. Called before every swap AND at the top of every
	## select animation, so a tween interrupted mid-flight can never leak its
	## offset / squash / FOV kick into the next vehicle.
	_anim_pos_offset = Vector3.ZERO
	_anim_rot_offset = Vector3.ZERO
	_cam_thump = 0.0
	_cam_fov_target = 35.0
	if _holder != null:
		_holder.scale = Vector3.ONE


func _select_sfx_for(entry: Dictionary) -> AudioStream:
	match str(entry.get("id", "")):
		"sports", "race_car":
			return SFX_IGNITE
		"police", "taxi":
			return SFX_CHIME
		"truck":
			return SFX_HEAVY
		_:
			return SFX_CLICK


func _ensure_select_player() -> void:
	if _select_player != null and is_instance_valid(_select_player):
		return
	_select_player = AudioStreamPlayer.new()
	_select_player.name = "SelectSfx"
	_select_player.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
	add_child(_select_player)


func _play_select_sfx(stream: AudioStream, volume_db: float = -14.0, pitch: float = 1.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if stream == null:
		return
	# One reusable voice: cycling the roster fast with Q/E used to stack a new
	# AudioStreamPlayer per press, overlapping (and clipping) the clicks.
	_ensure_select_player()
	if _select_player == null:
		return
	_select_player.stop()
	_select_player.stream = stream
	_select_player.volume_db = volume_db
	_select_player.pitch_scale = pitch
	_select_player.play()


func _play_select_animation(entry: Dictionary) -> void:
	## Bespoke, snappy per-vehicle entrance (0.34–0.44 s). `_anim_pos_offset` and
	## `_anim_rot_offset` are applied to the holder every frame in `_process`.
	_snap_select_rest()
	var id: String = str(entry.get("id", ""))
	_select_tween = create_tween()
	var tw: Tween = _select_tween
	match id:
		"shopping_cart":
			# Playful caster-hop & wheelie -> cartoon squash -> spring back.
			_anim_pos_offset = Vector3(0.0, 0.26, 0.0)
			_anim_rot_offset = Vector3(-11.0, 0.0, 0.0)
			_holder.scale = Vector3.ONE
			_spin_velocity = 3.4
			tw.tween_property(self, "_anim_pos_offset:y", 0.0, 0.16) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(self, "_anim_rot_offset:x", 0.0, 0.16) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(_holder, "scale", Vector3(1.14, 0.78, 1.12), 0.16) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(_holder, "scale", Vector3.ONE, 0.24) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		"sports":
			# Apex drift-whip spin-in + torque squat + sharp FOV kick.
			_anim_rot_offset = Vector3(-4.0, -150.0, 7.0)
			_holder.scale = Vector3.ONE
			_spin_velocity = 2.6
			if _camera != null:
				_camera.fov = 42.0
			tw.tween_property(self, "_anim_rot_offset:y", 0.0, 0.38) \
				.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(self, "_anim_rot_offset:z", 0.0, 0.38) \
				.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(self, "_anim_rot_offset:x", 0.0, 0.38) \
				.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		"race_car":
			# F1 pit-drop snap -> crisp compression -> low aggressive camera dip.
			_anim_pos_offset = Vector3(0.0, 0.16, 0.0)
			_holder.scale = Vector3.ONE
			_cam_thump = 0.12
			_spin_velocity = 1.4
			tw.tween_property(self, "_anim_pos_offset:y", 0.0, 0.26) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(_holder, "scale", Vector3(1.08, 0.86, 1.08), 0.26) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(_holder, "scale", Vector3.ONE, 0.18) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		"police":
			# Interceptor J-turn flick + rapid lightbar strobe burst.
			_anim_rot_offset = Vector3(0.0, -36.0, -8.0)
			_holder.scale = Vector3.ONE
			_spin_velocity = 2.2
			_trigger_ring_flash(1.4)
			tw.tween_property(self, "_anim_rot_offset:y", 9.0, 0.16) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(self, "_anim_rot_offset:z", 3.0, 0.16) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(self, "_anim_rot_offset:y", 0.0, 0.14) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			tw.parallel().tween_property(self, "_anim_rot_offset:z", 0.0, 0.14) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			tw.tween_interval(0.10)
		"taxi":
			# Arcade drift-pop: lateral hop + roll.
			_anim_pos_offset = Vector3(-0.25, 0.14, 0.0)
			_anim_rot_offset = Vector3(0.0, 0.0, 10.0)
			_holder.scale = Vector3.ONE
			_spin_velocity = 1.8
			tw.tween_property(self, "_anim_pos_offset:x", 0.0, 0.20) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(self, "_anim_pos_offset:y", 0.0, 0.20) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(self, "_anim_rot_offset:z", -3.0, 0.20) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(self, "_anim_rot_offset:z", 0.0, 0.18) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		"truck":
			# Heavy juggernaut drop-slam + camera micro-thump.
			_anim_pos_offset = Vector3(0.0, 0.36, 0.0)
			_holder.scale = Vector3.ONE
			_cam_thump = 0.14
			_spin_velocity = 0.9
			tw.tween_property(self, "_anim_pos_offset:y", 0.0, 0.15) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(_holder, "scale", Vector3(1.13, 0.78, 1.13), 0.15) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(_holder, "scale", Vector3.ONE, 0.30) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		"van":
			# Street-van hydraulic bounce (chunky nose-hop).
			_anim_pos_offset = Vector3(0.0, 0.18, 0.0)
			_anim_rot_offset = Vector3(-9.0, 0.0, 0.0)
			_holder.scale = Vector3.ONE
			_spin_velocity = 1.2
			tw.tween_property(self, "_anim_rot_offset:x", 4.0, 0.18) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(self, "_anim_pos_offset:y", 0.0, 0.18) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(self, "_anim_rot_offset:x", 0.0, 0.22) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_:
			# Sedan + fallback: clean tuner roll-in.
			_anim_pos_offset = Vector3(0.0, 0.0, 0.48)
			_anim_rot_offset = Vector3(-4.5, 0.0, 0.0)
			_holder.scale = Vector3.ONE
			_spin_velocity = 1.6
			tw.tween_property(self, "_anim_pos_offset:z", 0.0, 0.24) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(self, "_anim_rot_offset:x", 0.0, 0.24) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_holder, "scale", Vector3(1.06, 0.92, 1.06), 0.24) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(_holder, "scale", Vector3.ONE, 0.12) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ==========================================================================
# Stat fill
# ==========================================================================


func _fill_racing_stats(entry: Dictionary) -> void:
	var total: int = Catalog.allocation_total(_allocation)
	var left: int = maxi(Catalog.RACING_STAT_POINTS - total, 0)
	_points_badge.text = "TUNE POINTS: %d / %d" % [left, Catalog.RACING_STAT_POINTS]
	_points_badge.add_theme_color_override("font_color",
		LEMON if left > 0 else UiPalette.CYAN)
	var states_changed: bool = false
	for stat: Dictionary in RACING_STATS:
		var key: String = str(stat["key"])
		var points: int = int(_allocation.get(key, 0))
		var minus: Button = _alloc_minus[key] as Button
		var plus: Button = _alloc_plus[key] as Button
		var minus_off: bool = points <= 0
		var plus_off: bool = points >= Catalog.RACING_STAT_MAX \
			or total >= Catalog.RACING_STAT_POINTS
		(_alloc_points[key] as Label).text = str(points)
		(_stat_bars[key] as StatBar).set_ratio(Catalog.stat_ratio(entry, key, _ranges) * 0.90 + 0.10)
		# Disabling the stepper the player is standing on used to strand the
		# keyboard/gamepad ring on a dead control until they guessed a direction.
		# Hand focus to the enabled sibling BEFORE the button goes dead.
		if minus_off and not minus.disabled and minus.has_focus():
			minus.disabled = true
			_refocus_after_disable(plus)
		if plus_off and not plus.disabled and plus.has_focus():
			plus.disabled = true
			_refocus_after_disable(minus)
		states_changed = states_changed or minus.disabled != minus_off \
			or plus.disabled != plus_off
		minus.disabled = minus_off
		plus.disabled = plus_off
	if states_changed:
		MenuNav.refresh()


func _refocus_after_disable(primary: Control) -> void:
	## Move the ring off a stepper that just turned non-interactive: prefer its
	## sibling, then RESET, then the DRIVE CTA. Never leaves focus nowhere.
	for target: Control in [primary, _reset_button, _drive_button]:
		if not is_instance_valid(target) or not target.is_visible_in_tree():
			continue
		if target is BaseButton and (target as BaseButton).disabled:
			continue
		if MenuNav.focus(target):
			break
	MenuNav.refresh()


func _fill_stats(entry: Dictionary) -> void:
	for key: String in _stat_bars:
		var ratio: float = Catalog.stat_ratio(entry, key, _ranges)
		var rating: int = clampi(int(round(ratio * 9.0)) + 1, 1, 10)
		(_stat_bars[key] as StatBar).set_ratio(clampf(ratio * 0.90 + 0.10, 0.10, 1.0))
		if _stat_ratings.has(key):
			(_stat_ratings[key] as Label).text = "%d/10" % rating


func _step(direction: int) -> void:
	if _entries.is_empty():
		return
	_current = wrapi(_current + direction, 0, _entries.size())
	_show_current(true)


func _on_drive() -> void:
	if _entries.is_empty():
		return
	var vehicle_id: String = str(_entries[_current].get("id", Catalog.DEFAULT_ID))
	if _racing:
		GameSettings.set_racing_vehicle(vehicle_id)
		GameSettings.set_racing_allocation(_allocation)
	elif GameSettings.vehicle_edit_minigame:
		GameSettings.set_minigame_options(GameSettings.minigame_difficulty,
			GameSettings.minigame_rounds, vehicle_id)
	else:
		GameSettings.set_selected_vehicle(vehicle_id)
	GameSettings.vehicle_edit_minigame = false
	if Network.is_session_active():
		Network.set_local_vehicle_loadout()
	if GameSettings.vehicle_return_scene != "":
		var scene: String = GameSettings.vehicle_return_scene
		var title: String = GameSettings.vehicle_return_title
		GameSettings.vehicle_return_scene = ""
		GameSettings.vehicle_return_title = ""
		SceneLoader.go_to(scene, title, "")
		return
	SceneLoader.go_to(DRIVE_SCENE, "SANDBOX", "")


func _on_back() -> void:
	GameSettings.vehicle_edit_minigame = false
	if GameSettings.vehicle_return_scene != "":
		var scene: String = GameSettings.vehicle_return_scene
		var title: String = GameSettings.vehicle_return_title
		GameSettings.vehicle_return_scene = ""
		GameSettings.vehicle_return_title = ""
		SceneLoader.go_to(scene, title)
		return
	SceneLoader.go_to(BACK_SCENE, "CART SLOP GP")
