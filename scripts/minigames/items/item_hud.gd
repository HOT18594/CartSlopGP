extends Control
## Mystery Box Item HUD & Animation Overlay for Cart Slop GP.
## Self-contained full-viewport overlay mounted on the race CanvasLayer with
## 100% dedicated zero-overlap screen zones:
##   - Left-upper-middle glossy comic Mystery Item Slot (116x116 at x=24..140, y=166..282)
##   - Curved swooping golden-cyan Mystery '?' pickup comet from kart to Left Item Slot (0.26s)
##   - Physically scrolling clipped vertical slot-machine reel with speed-blur streaks & elastic lock-in
##   - Circular charges counter pill (x3, x2) at lower-right corner (x=106..148, y=246..288)
##   - Slanted dark-glass [E]/[LB] USE ITEM prompt directly below the slot (x=16..152, y=288..312)
##   - Left-aligned sliding comic action/acquired ribbon to the right of the card (x=154..460, y=196..250)
##   - Slanted dark-glass INCOMING SEEKER warning badge at top-center (y=84..122)
##   - Bottom-center 12-second HYPER OVERDRIVE progress bar (y=-126..-84) & speed-lines

signal roulette_tick(pitch: float)
signal roulette_locked(item_id: String)

const UiPalette := preload("res://scripts/ui/ui_palette.gd")
const TITLE_FONT: Font = preload("res://assets/ui/fonts/LuckiestGuy-Regular.ttf")
const BODY_FONT: Font = preload("res://assets/ui/fonts/Fredoka-Bold.ttf")

const ITEM_POOL: PackedStringArray = [
	"ultra_boost",
	"shockwave",
	"slop_trap",
	"homing_rocket",
	"triple_turbo",
]

const ITEM_DEFS: Dictionary = {
	"mystery": {
		"name": "MYSTERY BOX",
		"tagline": "ROLLING...",
		"accent": Color("ffd22e"),
		"secondary": Color("38d6f0"),
		"bg": Color(0.14, 0.11, 0.30, 0.96),
	},
	"ultra_boost": {
		"name": "ULTRA BOOST",
		"tagline": "12s HYPER OVERDRIVE!",
		"accent": Color("38f6ff"),
		"secondary": Color("ffd22e"),
		"bg": Color(0.05, 0.17, 0.29, 0.96),
	},
	"shockwave": {
		"name": "MEGA SHOCKWAVE",
		"tagline": "BLAST NEARBY RIVALS!",
		"accent": Color("b46cff"),
		"secondary": Color("ff4ce6"),
		"bg": Color(0.17, 0.08, 0.30, 0.96),
	},
	"slop_trap": {
		"name": "SLOP TRAP",
		"tagline": "DROP TOXIC HAZARD!",
		"accent": Color("65ff36"),
		"secondary": Color("ffd22e"),
		"bg": Color(0.07, 0.21, 0.11, 0.96),
	},
	"homing_rocket": {
		"name": "SEEKER ROCKET",
		"tagline": "LOCKS ONTO RIVAL AHEAD!",
		"accent": Color("f2545b"),
		"secondary": Color("ff922b"),
		"bg": Color(0.27, 0.08, 0.12, 0.96),
	},
	"triple_turbo": {
		"name": "TRIPLE TURBO",
		"tagline": "3x NITRO SURGE BURSTS!",
		"accent": Color("ff922b"),
		"secondary": Color("ffd22e"),
		"bg": Color(0.27, 0.13, 0.05, 0.96),
	},
}

const SHADOW_COLOR := Color(0.05, 0.04, 0.13, 0.88)

# Left-Upper-Middle Item Card zone (cleanly below RacePlaque y=144, above Boost Bar y=636).
const CARD_LEFT_X: float = 24.0
const CARD_TOP_Y: float = 166.0
const CARD_SIZE: float = 116.0
const CARD_PAD: float = 28.0
const SLOT_BASE_X: float = CARD_LEFT_X - CARD_PAD # -4.0 -> card spans x = 24..140
const SLOT_BASE_Y: float = CARD_TOP_Y - CARD_PAD # 138.0 -> card spans y = 166..282

# Charges badge lower-right of Left Item Card (x = 106..148, y = 246..288).
const CHARGES_SIZE: float = 42.0
const CHARGES_REL_X: float = 106.0 - SLOT_BASE_X # 110.0 inside _slot_holder
const CHARGES_REL_Y: float = 246.0 - SLOT_BASE_Y # 108.0 inside _slot_holder

# Keybind prompt pill directly below Left Item Card (x = 16..152, y = 288..312).
const KEYBIND_LEFT_X: float = 16.0
const KEYBIND_TOP_Y: float = 288.0
const KEYBIND_WIDTH: float = 136.0
const KEYBIND_HEIGHT: float = 24.0

# Left-aligned sliding comic ribbon to the right of Left Item Card (x = 154..460, y = 196..250).
const BANNER_BASE_X: float = 154.0
const BANNER_TOP_Y: float = 196.0
const BANNER_HEIGHT: float = 54.0
const BANNER_MIN_WIDTH: float = 204.0
const BANNER_MAX_WIDTH: float = 306.0

# Bottom-center 12-second HYPER OVERDRIVE bar (x = center - 170..+170, y = bottom - 126..-84).
# B5: sits cleanly above the bottom-center HintLabel band even at hud_scale 1.5.
const ULTRA_BAR_HALF_W: float = 170.0
const ULTRA_BAR_TOP_OFF: float = -126.0
const ULTRA_BAR_BOT_OFF: float = -84.0

# Top-center incoming Seeker Rocket warning badge (x = center - 190..+190, y = 84..122).
const INCOMING_WARNING_HALF_W: float = 190.0
const INCOMING_WARNING_TOP_Y: float = 84.0
const INCOMING_WARNING_HEIGHT: float = 38.0
const INCOMING_WARNING_DEFAULT: float = 2.5

# Swooping pickup comet flight duration (seconds).
const ORB_FLIGHT_DURATION: float = 0.26
const ORB_BURST_DURATION: float = 0.24


class _DrawUtil:
	static func rounded_rect(rect: Rect2, radius: float, corner_steps: int = 6) -> PackedVector2Array:
		var r: float = clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5)
		var pts := PackedVector2Array()
		if r <= 0.5:
			pts.append(rect.position)
			pts.append(Vector2(rect.end.x, rect.position.y))
			pts.append(rect.end)
			pts.append(Vector2(rect.position.x, rect.end.y))
			return pts
		var centers: Array[Vector2] = [
			Vector2(rect.end.x - r, rect.position.y + r),
			Vector2(rect.end.x - r, rect.end.y - r),
			Vector2(rect.position.x + r, rect.end.y - r),
			Vector2(rect.position.x + r, rect.position.y + r),
		]
		var starts: Array[float] = [-PI * 0.5, 0.0, PI * 0.5, PI]
		for c in 4:
			var center: Vector2 = centers[c]
			var a0: float = starts[c]
			for s in range(corner_steps + 1):
				var ang: float = a0 + (PI * 0.5) * (float(s) / float(corner_steps))
				pts.append(center + Vector2(cos(ang), sin(ang)) * r)
		return pts

	static func closed(pts: PackedVector2Array) -> PackedVector2Array:
		var out := pts.duplicate()
		if not out.is_empty():
			out.append(out[0])
		return out

	static func star(center: Vector2, outer_r: float, inner_r: float,
			tips: int, rot: float = -PI * 0.5) -> PackedVector2Array:
		var pts := PackedVector2Array()
		var total: int = tips * 2
		for i in total:
			var r: float = outer_r if i % 2 == 0 else inner_r
			var a: float = rot + TAU * float(i) / float(total)
			pts.append(center + Vector2(cos(a), sin(a)) * r)
		return pts

	static func quad_bezier(p0: Vector2, p1: Vector2, p2: Vector2, t: float) -> Vector2:
		var inv: float = 1.0 - t
		return p0 * (inv * inv) + p1 * (2.0 * inv * t) + p2 * (t * t)


static func _item_meta(item_id: String) -> Dictionary:
	if ITEM_DEFS.has(item_id):
		return ITEM_DEFS[item_id] as Dictionary
	return ITEM_DEFS["mystery"] as Dictionary


# --------------------------------------------------------------------------
# Inner custom-drawn canvases


class _UltraSpeedLines extends Control:
	## Full-viewport radial comic speed streaks for 12-second ULTRA SUPER BOOST.
	var alpha: float = 0.0
	var phase: float = 0.0
	var reduce_motion: bool = false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func _draw() -> void:
		if alpha <= 0.01 or size.x < 40.0 or size.y < 40.0:
			return
		var center: Vector2 = size * 0.5
		var min_dim: float = minf(size.x, size.y)
		if reduce_motion:
			var edge_w: float = clampf(min_dim * 0.028, 12.0, 26.0)
			var cyan_edge := Color(0.22, 0.94, 1.0, 0.24 * alpha)
			var gold_edge := Color(1.0, 0.82, 0.18, 0.16 * alpha)
			draw_rect(Rect2(0.0, 0.0, size.x, edge_w), cyan_edge)
			draw_rect(Rect2(0.0, size.y - edge_w, size.x, edge_w), cyan_edge)
			draw_rect(Rect2(0.0, 0.0, edge_w, size.y), gold_edge)
			draw_rect(Rect2(size.x - edge_w, 0.0, edge_w, size.y), gold_edge)
			return

		var outer_r: float = center.length() * 1.12
		var inner_base: float = min_dim * 0.37
		var rays: int = 38
		for i in rays:
			var fi: float = float(i)
			var jitter: float = sin(fi * 4.73 + floor(phase * 14.0) * 0.35) * 0.035
			var ang: float = TAU * fi / float(rays) + jitter
			var flicker: float = 0.5 + 0.5 * sin(phase * 26.0 + fi * 2.91)
			var surge: float = 0.5 + 0.5 * cos(phase * 19.0 - fi * 1.73)
			var dir := Vector2(cos(ang), sin(ang))
			var perp := Vector2(-dir.y, dir.x)
			var r_in: float = inner_base + (0.45 + 0.55 * flicker) * min_dim * 0.11
			var tip: Vector2 = center + dir * r_in
			var base_p: Vector2 = center + dir * outer_r
			var half_w: float = lerpf(2.2, 6.2, surge) * (0.65 + 0.45 * flicker)
			var col: Color
			var bucket: int = i % 3
			if bucket == 0:
				col = Color(0.22, 0.96, 1.0, 0.46 * alpha * (0.45 + 0.55 * flicker))
			elif bucket == 1:
				col = Color(1.0, 1.0, 1.0, 0.38 * alpha * (0.40 + 0.60 * surge))
			else:
				col = Color(1.0, 0.84, 0.22, 0.44 * alpha * (0.45 + 0.55 * flicker))
			draw_colored_polygon(PackedVector2Array([
				tip,
				base_p + perp * half_w,
				base_p - perp * half_w,
			]), col)

			if i % 2 == 0 and flicker > 0.42:
				var needle_in: float = r_in + min_dim * 0.04
				var needle_tip: Vector2 = center + dir * needle_in
				var needle_w: float = maxf(1.2, half_w * 0.32)
				draw_colored_polygon(PackedVector2Array([
					needle_tip,
					base_p + perp * needle_w,
					base_p - perp * needle_w,
				]), Color(1.0, 1.0, 1.0, 0.42 * alpha * flicker))


class _PickupFlyOrb extends Control:
	## Animated glowing golden-cyan Mystery '?' orb + sparkle comet trail that
	## swoops up-left from above the player's kart into the Left Item Slot center
	## over 0.26s, exploding into a crisp impact starburst on arrival!
	var active: bool = false
	var flight_t: float = 0.0 ## 0..1 curve flight
	var burst_t: float = 0.0 ## 0..1 post-arrival impact starburst
	var arrived: bool = false
	var start_pos: Vector2 = Vector2(640.0, 446.0)
	var ctrl_pos: Vector2 = Vector2(460.0, 180.0)
	var end_pos: Vector2 = Vector2(82.0, 224.0)
	var scale_mult: float = 1.0
	var time_sec: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func _curve_eased(t: float) -> float:
		var ct: float = clampf(t, 0.0, 1.0)
		var smooth: float = ct * ct * (3.0 - 2.0 * ct)
		return lerpf(smooth, ct * ct, 0.28)

	func _draw() -> void:
		if not active or size.x < 40.0 or size.y < 40.0:
			return

		var s: float = maxf(scale_mult, 0.55)
		var head_u: float = _curve_eased(flight_t)

		# 1. Glowing tapered golden-cyan comet ribbon + sparkle trail along the curve.
		var trail_alpha: float = 1.0 if not arrived else clampf(1.0 - burst_t * 2.4, 0.0, 1.0)
		if trail_alpha > 0.01:
			var samples: int = 16
			var trail_span: float = 0.44
			var prev_pt: Vector2 = _DrawUtil.quad_bezier(start_pos, ctrl_pos, end_pos, head_u)
			for k in range(1, samples + 1):
				var frac: float = float(k) / float(samples)
				var u: float = maxf(0.0, head_u - trail_span * frac)
				var pt: Vector2 = _DrawUtil.quad_bezier(start_pos, ctrl_pos, end_pos, u)
				if pt.distance_squared_to(prev_pt) > 0.25:
					var fade: float = pow(1.0 - frac, 1.35) * trail_alpha
					var outer_w: float = lerpf(28.0, 2.0, frac) * s
					var mid_w: float = lerpf(16.0, 1.2, frac) * s
					var core_w: float = lerpf(7.5, 0.6, frac) * s
					draw_line(prev_pt, pt, Color(0.22, 0.95, 1.0, 0.42 * fade), outer_w, true)
					draw_line(prev_pt, pt, Color(1.0, 0.84, 0.22, 0.72 * fade), mid_w, true)
					draw_line(prev_pt, pt, Color(1.0, 1.0, 0.96, 0.88 * fade), core_w, true)
				prev_pt = pt

			# Sparkle comet trail: 12 4-point comic diamond stars scattering along the wake!
			var spark_count: int = 12
			for i in spark_count:
				var fi: float = float(i)
				var frac_s: float = (fi + 0.5) / float(spark_count)
				var su: float = head_u - trail_span * frac_s * 1.15
				if su <= 0.0:
					continue
				var sp: Vector2 = _DrawUtil.quad_bezier(start_pos, ctrl_pos, end_pos, su)
				var sp_next: Vector2 = _DrawUtil.quad_bezier(start_pos, ctrl_pos, end_pos, minf(su + 0.03, 1.0))
				var tang: Vector2 = (sp_next - sp).normalized()
				var norm := Vector2(-tang.y, tang.x)
				var scatter: float = sin(fi * 3.7 + time_sec * 16.0) * lerpf(6.0, 24.0, frac_s) * s
				var pos: Vector2 = sp + norm * scatter
				var inv_f: float = (1.0 - frac_s) * trail_alpha
				var r_star: float = lerpf(11.5, 4.0, frac_s) * s * (0.75 + 0.25 * sin(time_sec * 24.0 + fi * 2.1))
				var scol: Color
				if i % 3 == 0:
					scol = Color(1.0, 1.0, 1.0, 0.95 * inv_f)
				elif i % 3 == 1:
					scol = Color(0.22, 0.96, 1.0, 0.92 * inv_f)
				else:
					scol = Color(1.0, 0.84, 0.18, 0.92 * inv_f)
				var pts: PackedVector2Array = _DrawUtil.star(pos, r_star, r_star * 0.32, 4, time_sec * 6.0 + fi)
				draw_colored_polygon(pts, scol)

		# 2. Flying glowing golden-cyan Mystery '?' orb head (while in flight).
		if not arrived:
			var orb_pos: Vector2 = _DrawUtil.quad_bezier(start_pos, ctrl_pos, end_pos, head_u)
			var orb_scale: float = (1.18 + 0.26 * sin(flight_t * PI)) * s
			var orb_r: float = 24.0 * orb_scale

			# Outer cyan & gold aura halos.
			draw_circle(orb_pos, orb_r * 1.75, Color(0.22, 0.95, 1.0, 0.24))
			draw_circle(orb_pos, orb_r * 1.32, Color(1.0, 0.84, 0.22, 0.42))
			# Shadow + thick comic ink ring + cyan inner rim + golden core.
			draw_circle(orb_pos + Vector2(3.0, 4.0) * s, orb_r + 2.0 * s, SHADOW_COLOR)
			draw_circle(orb_pos, orb_r + 3.0 * s, UiPalette.OUTLINE)
			draw_circle(orb_pos, orb_r, Color("38f6ff"))
			draw_circle(orb_pos, orb_r * 0.82, UiPalette.YELLOW)
			# Specular top highlight crescent.
			draw_arc(orb_pos, orb_r * 0.64, PI * 1.12, PI * 1.84, 10,
				Color(1.0, 1.0, 1.0, 0.80), 3.2 * s, true)

			# Crisp '?' glyph tilted subtly into the motion.
			var p_ahead: Vector2 = _DrawUtil.quad_bezier(start_pos, ctrl_pos, end_pos, minf(head_u + 0.04, 1.0))
			var vel: Vector2 = p_ahead - orb_pos
			var tilt: float = clampf(vel.x * 0.008, -0.28, 0.28)
			draw_set_transform(orb_pos, tilt, Vector2.ONE)
			var fsz: int = maxi(14, int(round(orb_r * 1.25)))
			var q_sz: Vector2 = TITLE_FONT.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, fsz)
			var q_asc: float = TITLE_FONT.get_ascent(fsz)
			var q_pos := Vector2(-q_sz.x * 0.5, q_asc * 0.40)
			draw_string_outline(TITLE_FONT, q_pos, "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, 6, UiPalette.OUTLINE)
			draw_string(TITLE_FONT, q_pos, "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color.WHITE)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 3. Arrival Impact Flash Burst at Left Item Slot center!
		if arrived and burst_t < 1.0:
			var bt: float = clampf(burst_t, 0.0, 1.0)
			var inv: float = 1.0 - bt
			var ease_out: float = 1.0 - inv * inv
			var flash_r: float = lerpf(26.0, 72.0, ease_out) * s
			# Central white-gold impact bloom.
			draw_circle(end_pos, lerpf(42.0, 10.0, bt) * s, Color(1.0, 0.98, 0.82, 0.82 * inv * inv))
			# Twin expanding shock rings (cyan + gold).
			draw_arc(end_pos, flash_r, 0.0, TAU, 36,
				Color(0.22, 0.96, 1.0, 0.90 * inv), lerpf(8.5, 1.5, bt) * s, true)
			draw_arc(end_pos, flash_r * 0.74, 0.0, TAU, 32,
				Color(1.0, 0.86, 0.20, 0.85 * inv), lerpf(5.5, 1.0, bt) * s, true)
			# 8 flying comic burst sparkles radiating from impact center.
			for i in 8:
				var a: float = TAU * float(i) / 8.0 + 0.22
				var dist: float = lerpf(16.0, 82.0, ease_out) * s * (1.0 if i % 2 == 0 else 0.78)
				var sp_pos: Vector2 = end_pos + Vector2(cos(a), sin(a)) * dist
				var sr: float = lerpf(12.0, 2.5, bt) * s
				var scol: Color = Color.WHITE if i % 2 == 0 else (UiPalette.CYAN if i % 4 == 1 else UiPalette.YELLOW)
				scol.a = 0.92 * inv
				var spts: PackedVector2Array = _DrawUtil.star(sp_pos, sr, sr * 0.32, 4, a + bt * 2.5)
				draw_colored_polygon(spts, scol)


class _ItemSlotFrame extends Control:
	## 116x116 glossy rounded cartoon card with outer glow, burst ring & flash.
	var accent_color: Color = Color("ffd22e")
	var secondary_color: Color = Color("38d6f0")
	var bg_color: Color = Color(0.14, 0.11, 0.30, 0.96)
	var time_sec: float = 0.0
	var reduce_motion: bool = false
	var flash_alpha: float = 0.0
	var burst_progress: float = 1.0 ## 0..1 expanding lock-in burst ring; >= 1 hidden
	var is_rolling: bool = false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var card_rect := Rect2(
			Vector2(CARD_PAD, CARD_PAD),
			Vector2(CARD_SIZE, CARD_SIZE)
		)
		var center: Vector2 = card_rect.get_center()
		var pulse: float = 0.5 if reduce_motion else (0.5 + 0.5 * sin(time_sec * (10.0 if is_rolling else 4.5)))

		# 1. Expanding lock-in / arrival radial burst ring & comic rays.
		if burst_progress < 0.999:
			var bt: float = clampf(burst_progress, 0.0, 1.0)
			var inv: float = 1.0 - bt
			var ring_r: float = lerpf(CARD_SIZE * 0.42, CARD_SIZE * 0.86, 1.0 - inv * inv)
			var ring_col := Color(accent_color.r, accent_color.g, accent_color.b, 0.85 * inv)
			draw_arc(center, ring_r, 0.0, TAU, 40, ring_col, lerpf(9.0, 1.8, bt), true)
			draw_arc(center, ring_r * 0.88, 0.0, TAU, 36,
				Color(1.0, 1.0, 1.0, 0.72 * inv), lerpf(4.5, 1.0, bt), true)
			var ray_count: int = 12
			for i in ray_count:
				var a: float = TAU * float(i) / float(ray_count) + bt * 0.25
				var dir := Vector2(cos(a), sin(a))
				var r0: float = ring_r * 0.72
				var r1: float = ring_r * (1.06 + (0.12 if i % 2 == 0 else 0.0))
				var rcol: Color = Color.WHITE if i % 2 == 0 else secondary_color
				rcol.a = 0.82 * inv
				draw_line(center + dir * r0, center + dir * r1, rcol, lerpf(4.2, 1.2, bt), true)

		# 2. Outer item-colored neon glow layers.
		for layer in range(3, 0, -1):
			var grow: float = float(layer) * (3.6 + pulse * 1.3)
			var glow_rect: Rect2 = card_rect.grow(grow)
			var glow_a: float = (0.11 + 0.06 * pulse) * (4.0 - float(layer)) / 3.0
			var gcol := Color(accent_color.r, accent_color.g, accent_color.b, glow_a)
			draw_colored_polygon(_DrawUtil.rounded_rect(glow_rect, 22.0 + grow * 0.5, 6), gcol)

		# 3. Hard cartoon drop shadow.
		var shadow_rect := Rect2(card_rect.position + Vector2(4.0, 6.0), card_rect.size)
		draw_colored_polygon(_DrawUtil.rounded_rect(shadow_rect, 21.0, 6), SHADOW_COLOR)

		# 4. Outer thick comic navy shell.
		var outer_pts: PackedVector2Array = _DrawUtil.rounded_rect(card_rect, 20.0, 7)
		draw_colored_polygon(outer_pts, UiPalette.OUTLINE)

		# 5. Dynamic item-colored glow rim (inset 4px inside navy outline).
		var rim_rect: Rect2 = card_rect.grow(-4.0)
		var rim_col: Color = accent_color.lerp(Color.WHITE, 0.18 * pulse)
		draw_colored_polygon(_DrawUtil.rounded_rect(rim_rect, 16.5, 7), rim_col)

		# 6. Inner dark-navy / tinted card face (inset 8px).
		var inner_rect: Rect2 = card_rect.grow(-8.0)
		var inner_pts: PackedVector2Array = _DrawUtil.rounded_rect(inner_rect, 13.0, 6)
		draw_colored_polygon(inner_pts, bg_color)

		# Subtle radial spotlight inside the badge behind the vector icon.
		draw_circle(center, CARD_SIZE * 0.34,
			Color(accent_color.r, accent_color.g, accent_color.b, 0.22 + 0.08 * pulse))
		draw_circle(center, CARD_SIZE * 0.20,
			Color(secondary_color.r, secondary_color.g, secondary_color.b, 0.14))

		# Subtle bottom depth band inside the card for extra 3D button feel.
		var bot_rect := Rect2(
			Vector2(inner_rect.position.x + 2.0, inner_rect.end.y - 22.0),
			Vector2(inner_rect.size.x - 4.0, 20.0)
		)
		draw_colored_polygon(_DrawUtil.rounded_rect(bot_rect, 9.0, 4), Color(0.03, 0.02, 0.09, 0.34))

		# 7. Crisp inner navy hairline + glossy top highlight dome.
		draw_polyline(_DrawUtil.closed(inner_pts), UiPalette.OUTLINE, 2.5, true)
		var gloss_rect := Rect2(
			Vector2(inner_rect.position.x + 5.0, inner_rect.position.y + 4.0),
			Vector2(inner_rect.size.x - 10.0, inner_rect.size.y * 0.34)
		)
		var gloss_pts: PackedVector2Array = _DrawUtil.rounded_rect(gloss_rect, 10.0, 5)
		draw_colored_polygon(gloss_pts, Color(1.0, 1.0, 1.0, 0.20))

		# Specular pill glint top-left.
		var glint_rect := Rect2(
			Vector2(inner_rect.position.x + 10.0, inner_rect.position.y + 7.0),
			Vector2(28.0, 6.0)
		)
		draw_colored_polygon(_DrawUtil.rounded_rect(glint_rect, 3.0, 3), Color(1.0, 1.0, 1.0, 0.42))

		# Final crisp outer ink border stroke.
		draw_polyline(_DrawUtil.closed(outer_pts), UiPalette.OUTLINE, 3.5, true)

		# 8. Impact / lock-in flash overlay.
		if flash_alpha > 0.01:
			draw_colored_polygon(outer_pts, Color(1.0, 1.0, 1.0, clampf(flash_alpha, 0.0, 0.88)))


class _ItemIconCanvas extends Control:
	## Clipped physical slot-machine reel window inside the 116x116 card.
	## Renders BOTH outgoing and incoming icons scrolling smoothly vertically upward
	## during every roulette tick, with vertical speed-blur streaks while fast and
	## a snappy overshoot settle on final lock-in!
	var item_id: String = ""
	var prev_item_id: String = ""
	var slide_t: float = 1.0 ## 0..1 continuous vertical scroll progress
	var slide_duration: float = 0.08 ## synced to live roulette tick interval
	var reel_speed: float = 0.0 ## 0..1 normalized rolling speed for speed-blur streaks
	var lock_overshoot: bool = false ## elastic vertical overshoot on final lock-in
	var time_sec: float = 0.0
	var reduce_motion: bool = false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true

	func _draw() -> void:
		if item_id == "" and prev_item_id == "":
			return
		var center: Vector2 = size * 0.5
		var radius: float = minf(size.x, size.y) * 0.44
		var blur: float = 0.0 if reduce_motion else clampf(reel_speed, 0.0, 1.0)

		# Subtle vertical speed-blur streaks behind the icons while spinning fast.
		if blur > 0.08:
			_draw_speed_blur_streaks(blur, 0.35)

		if slide_t < 0.999 and not reduce_motion:
			var t: float = clampf(slide_t, 0.0, 1.0)
			var travel: float = size.y * 1.04
			if lock_overshoot:
				# Crisp Back-Out overshoot curve: glides upward past center by ~7px and snaps back!
				var c1: float = 1.95
				var c3: float = c1 + 1.0
				var xm1: float = t - 1.0
				var over: float = 1.0 + c3 * xm1 * xm1 * xm1 + c1 * xm1 * xm1
				if prev_item_id != "":
					var out_y: float = center.y - travel * minf(t * 1.35, 1.2)
					var out_sy: float = lerpf(1.0, 0.72, clampf(t * 1.3, 0.0, 1.0))
					_draw_icon_transformed(prev_item_id, Vector2(center.x, out_y), radius, 1.0, out_sy)
				if item_id != "":
					var in_y: float = center.y + travel * (1.0 - over)
					var in_sy: float = lerpf(0.84, 1.0, clampf(t * 1.25, 0.0, 1.0))
					_draw_icon_transformed(item_id, Vector2(center.x, in_y), radius, 1.0, in_sy)
			else:
				# Continuous physical drum scroll: linear when blazing fast, ease-out when slowing.
				var ease_out: float = 1.0 - pow(1.0 - t, 2.35)
				var scroll: float = lerpf(ease_out, t, blur * 0.78)
				var stretch_x: float = 1.0 - 0.07 * blur
				var stretch_y: float = 1.0 + 0.16 * blur
				if prev_item_id != "":
					var out_y: float = center.y - travel * scroll
					var drum_sy_out: float = lerpf(1.0, 0.70, scroll) * stretch_y
					_draw_icon_transformed(prev_item_id, Vector2(center.x, out_y), radius, stretch_x, drum_sy_out)
				if item_id != "":
					var in_y: float = center.y + travel * (1.0 - scroll)
					var drum_sy_in: float = lerpf(0.70, 1.0, scroll) * stretch_y
					_draw_icon_transformed(item_id, Vector2(center.x, in_y), radius, stretch_x, drum_sy_in)
		else:
			if item_id != "":
				_draw_icon_transformed(item_id, center, radius, 1.0, 1.0)

		# Foreground subtle vertical speed-blur streaks + drum top/bottom recessed glass shading.
		if blur > 0.14:
			_draw_speed_blur_streaks(blur, 0.24)
		if blur > 0.04 or slide_t < 0.999:
			var shade_a: float = 0.24 + 0.20 * blur
			draw_rect(Rect2(0.0, 0.0, size.x, 12.0), Color(0.04, 0.03, 0.12, shade_a))
			draw_rect(Rect2(0.0, size.y - 12.0, size.x, 12.0), Color(0.04, 0.03, 0.12, shade_a))

	func _draw_speed_blur_streaks(blur: float, alpha_scale: float) -> void:
		var streak_count: int = 7
		for i in streak_count:
			var fi: float = float(i)
			var x: float = lerpf(10.0, size.x - 10.0, (fi + 0.5) / float(streak_count))
			var x_jit: float = sin(fi * 5.1 + floor(time_sec * 30.0) * 0.7) * 3.0
			var speed_px: float = 420.0 + 180.0 * fposmod(fi * 0.37, 1.0)
			var seg_h: float = lerpf(18.0, 44.0, blur) * (0.75 + 0.35 * sin(fi * 2.3))
			var y_top: float = size.y - fposmod(time_sec * speed_px + fi * 29.0, size.y + seg_h)
			var col: Color
			if i % 3 == 0:
				col = Color(1.0, 1.0, 1.0, alpha_scale * blur)
			elif i % 3 == 1:
				col = Color(0.22, 0.95, 1.0, alpha_scale * blur * 0.92)
			else:
				col = Color(1.0, 0.86, 0.24, alpha_scale * blur * 0.85)
			draw_line(
				Vector2(x + x_jit, y_top),
				Vector2(x + x_jit, y_top + seg_h),
				col, lerpf(1.6, 3.2, blur), true)

	func _draw_icon_transformed(id: String, center: Vector2, radius: float,
			scale_x: float, scale_y: float) -> void:
		draw_set_transform(center, 0.0, Vector2(scale_x, scale_y))
		match id:
			"ultra_boost":
				_draw_ultra_boost(radius)
			"shockwave":
				_draw_shockwave(radius)
			"slop_trap":
				_draw_slop_trap(radius)
			"homing_rocket":
				_draw_homing_rocket(radius)
			"triple_turbo":
				_draw_triple_turbo(radius)
			_:
				_draw_mystery(radius)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _draw_mystery(r: float) -> void:
		var bob: float = 0.0 if reduce_motion else sin(time_sec * 4.5) * 2.5
		draw_circle(Vector2(0.0, bob), r * 0.80, Color(1.0, 0.84, 0.22, 0.20))
		draw_circle(Vector2(0.0, bob), r * 0.54, Color(0.22, 0.85, 0.96, 0.18))

		for i in 4:
			var ang: float = float(i) * (PI * 0.5) + (0.35 if reduce_motion else time_sec * 2.2)
			var orbit_r: float = r * (0.86 if i % 2 == 0 else 0.74)
			var pos := Vector2(cos(ang) * orbit_r, sin(ang) * orbit_r)
			var sp_r: float = r * (0.19 if i % 2 == 0 else 0.14)
			var sp_col: Color = Color.WHITE if i % 2 == 0 else UiPalette.CYAN
			var sp_pts: PackedVector2Array = _DrawUtil.star(pos, sp_r, sp_r * 0.34, 4, ang)
			draw_colored_polygon(sp_pts, sp_col)
			draw_polyline(_DrawUtil.closed(sp_pts), UiPalette.OUTLINE, 1.6, true)

		var font_sz: int = int(round(r * 1.68))
		var text: String = "?"
		var str_sz: Vector2 = TITLE_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz)
		var ascent: float = TITLE_FONT.get_ascent(font_sz)
		var text_pos := Vector2(-str_sz.x * 0.5, ascent * 0.42 + bob)
		draw_string_outline(TITLE_FONT, text_pos + Vector2(2.5, 4.0), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, 12, SHADOW_COLOR)
		draw_string_outline(TITLE_FONT, text_pos, text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, 11, UiPalette.OUTLINE)
		draw_string(TITLE_FONT, text_pos, text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, UiPalette.YELLOW)
		draw_arc(Vector2(-r * 0.06, -r * 0.36 + bob), r * 0.17, PI * 1.15, PI * 1.72, 10,
			Color(1.0, 1.0, 1.0, 0.85), 3.0, true)

	func _draw_ultra_boost(r: float) -> void:
		var pulse: float = 0.5 if reduce_motion else (0.5 + 0.5 * sin(time_sec * 12.0))
		draw_circle(Vector2.ZERO, r * 0.90, Color(0.22, 0.96, 1.0, 0.22 + 0.10 * pulse))
		draw_circle(Vector2.ZERO, r * 0.56, Color(1.0, 0.86, 0.22, 0.24))

		for side_i in 2:
			var s: float = -1.0 if side_i == 0 else 1.0
			var w1 := PackedVector2Array([
				Vector2(s * r * 0.18, -r * 0.08),
				Vector2(s * r * 0.96, -r * 0.44),
				Vector2(s * r * 0.78, -r * 0.06),
				Vector2(s * r * 0.24, r * 0.08),
			])
			draw_colored_polygon(w1, Color("38f6ff"))
			draw_polyline(_DrawUtil.closed(w1), UiPalette.OUTLINE, 2.6, true)

			var w2 := PackedVector2Array([
				Vector2(s * r * 0.22, r * 0.06),
				Vector2(s * r * 0.86, -r * 0.04),
				Vector2(s * r * 0.66, r * 0.28),
				Vector2(s * r * 0.20, r * 0.24),
			])
			draw_colored_polygon(w2, Color("62f4ff").lerp(Color.WHITE, 0.28 * pulse))
			draw_polyline(_DrawUtil.closed(w2), UiPalette.OUTLINE, 2.4, true)

		var flame_outer := PackedVector2Array([
			Vector2(0.0, r * 0.96),
			Vector2(-r * 0.34, r * 0.42),
			Vector2(0.0, r * 0.56),
			Vector2(r * 0.34, r * 0.42),
		])
		draw_colored_polygon(flame_outer, UiPalette.ORANGE)
		draw_polyline(_DrawUtil.closed(flame_outer), UiPalette.OUTLINE, 2.4, true)

		var bolt := PackedVector2Array([
			Vector2(r * 0.16, -r * 0.92),
			Vector2(-r * 0.36, -r * 0.02),
			Vector2(-r * 0.02, -r * 0.02),
			Vector2(-r * 0.22, r * 0.82),
			Vector2(r * 0.40, -r * 0.16),
			Vector2(r * 0.05, -r * 0.16),
		])
		var bolt_sh := PackedVector2Array()
		for p: Vector2 in bolt:
			bolt_sh.append(p + Vector2(2.5, 3.5))
		draw_colored_polygon(bolt_sh, SHADOW_COLOR)
		draw_colored_polygon(bolt, UiPalette.YELLOW)
		var core := PackedVector2Array([
			Vector2(r * 0.08, -r * 0.60),
			Vector2(-r * 0.18, -r * 0.08),
			Vector2(r * 0.04, -r * 0.08),
			Vector2(-r * 0.08, r * 0.42),
			Vector2(r * 0.21, -r * 0.14),
			Vector2(r * 0.02, -r * 0.14),
		])
		draw_colored_polygon(core, Color(1.0, 1.0, 0.94, 0.92))
		draw_polyline(_DrawUtil.closed(bolt), UiPalette.OUTLINE, 3.2, true)

	func _draw_shockwave(r: float) -> void:
		var rot: float = 0.0 if reduce_motion else time_sec * 1.9
		var pulse: float = 0.5 if reduce_motion else (0.5 + 0.5 * sin(time_sec * 10.0))

		var outer_pts: PackedVector2Array = _DrawUtil.star(
			Vector2.ZERO, r * (0.94 + 0.04 * pulse), r * 0.72, 10, rot)
		draw_colored_polygon(outer_pts, Color(0.66, 0.38, 1.0, 0.28))
		draw_polyline(_DrawUtil.closed(outer_pts), UiPalette.OUTLINE, 5.2, true)
		draw_polyline(_DrawUtil.closed(outer_pts), Color("c47cff"), 2.8, true)

		var mid_pts: PackedVector2Array = _DrawUtil.star(
			Vector2.ZERO, r * 0.68, r * 0.48, 8, -rot * 1.4 + 0.3)
		draw_colored_polygon(mid_pts, Color(0.22, 0.88, 1.0, 0.25))
		draw_polyline(_DrawUtil.closed(mid_pts), UiPalette.OUTLINE, 4.4, true)
		draw_polyline(_DrawUtil.closed(mid_pts), Color("38f6ff"), 2.4, true)

		for i in 6:
			var a: float = TAU * float(i) / 6.0 + rot * 0.5
			var d := Vector2(cos(a), sin(a))
			var p := Vector2(-d.y, d.x)
			var zap := PackedVector2Array([
				d * (r * 0.26),
				d * (r * 0.52) + p * (r * 0.09),
				d * (r * 0.66) - p * (r * 0.07),
				d * (r * 0.90),
			])
			draw_polyline(zap, Color.WHITE, 2.2, true)

		var core_pts: PackedVector2Array = _DrawUtil.star(
			Vector2.ZERO, r * 0.44, r * 0.20, 8, rot * 0.8)
		draw_colored_polygon(core_pts, UiPalette.YELLOW)
		draw_polyline(_DrawUtil.closed(core_pts), UiPalette.OUTLINE, 2.8, true)
		draw_circle(Vector2.ZERO, r * 0.16, Color.WHITE)

	func _draw_slop_trap(r: float) -> void:
		var wobble: float = 0.0 if reduce_motion else time_sec * 3.8

		var splat := PackedVector2Array()
		var steps: int = 28
		for i in steps:
			var a: float = TAU * float(i) / float(steps)
			var lobe: float = 0.72 + 0.18 * sin(a * 5.0 + 0.4) + 0.10 * cos(a * 3.0 - 0.8)
			var rx: float = r * 0.96 * lobe
			var ry: float = r * 0.62 * lobe
			splat.append(Vector2(cos(a) * rx, r * 0.26 + sin(a) * ry))

		var splat_sh := PackedVector2Array()
		for p: Vector2 in splat:
			splat_sh.append(p + Vector2(2.0, 3.5))
		draw_colored_polygon(splat_sh, SHADOW_COLOR)
		draw_colored_polygon(splat, Color("5cff2e"))
		var inner_splat := PackedVector2Array()
		for p: Vector2 in splat:
			inner_splat.append(Vector2(p.x * 0.76, r * 0.28 + (p.y - r * 0.26) * 0.72))
		draw_colored_polygon(inner_splat, Color("24c938"))
		draw_polyline(_DrawUtil.closed(splat), UiPalette.OUTLINE, 3.0, true)

		var drops: Array[Vector3] = [
			Vector3(-r * 0.78, -r * 0.18, r * 0.11),
			Vector3(r * 0.80, -r * 0.10, r * 0.12),
			Vector3(r * 0.66, r * 0.66, r * 0.09),
		]
		for d: Vector3 in drops:
			var pos := Vector2(d.x, d.y)
			draw_circle(pos, d.z + 2.0, UiPalette.OUTLINE)
			draw_circle(pos, d.z, Color("68ff38"))

		var bubbles: Array[Vector3] = [
			Vector3(-r * 0.48, r * 0.32, r * 0.13),
			Vector3(r * 0.50, r * 0.28, r * 0.15),
			Vector3(-r * 0.18, r * 0.56, r * 0.10),
		]
		for i in bubbles.size():
			var b: Vector3 = bubbles[i]
			var br: float = b.z * (1.0 + 0.14 * sin(wobble + float(i) * 2.1))
			var bpos := Vector2(b.x, b.y)
			draw_circle(bpos, br + 2.0, UiPalette.OUTLINE)
			draw_circle(bpos, br, Color("a6ff4f"))
			draw_circle(bpos + Vector2(-br * 0.30, -br * 0.30), br * 0.28, Color.WHITE)

		var tri := PackedVector2Array([
			Vector2(0.0, -r * 0.84),
			Vector2(r * 0.56, r * 0.18),
			Vector2(-r * 0.56, r * 0.18),
		])
		var tri_sh := PackedVector2Array([
			tri[0] + Vector2(2.0, 3.0),
			tri[1] + Vector2(2.0, 3.0),
			tri[2] + Vector2(2.0, 3.0),
		])
		draw_colored_polygon(tri_sh, SHADOW_COLOR)
		draw_colored_polygon(tri, UiPalette.YELLOW)
		draw_polyline(_DrawUtil.closed(tri), UiPalette.OUTLINE, 3.4, true)

		var ex_stem := PackedVector2Array([
			Vector2(-r * 0.09, -r * 0.46),
			Vector2(r * 0.09, -r * 0.46),
			Vector2(r * 0.06, -r * 0.08),
			Vector2(-r * 0.06, -r * 0.08),
		])
		draw_colored_polygon(ex_stem, UiPalette.OUTLINE)
		draw_circle(Vector2(0.0, r * 0.05), r * 0.075, UiPalette.OUTLINE)

	func _draw_homing_rocket(r: float) -> void:
		var ret_rot: float = 0.0 if reduce_motion else time_sec * 1.4
		var pulse: float = 0.5 if reduce_motion else (0.5 + 0.5 * sin(time_sec * 9.0))

		var ret_r: float = r * 0.84
		var ret_col: Color = UiPalette.RED.lerp(Color("ff8855"), 0.35 * pulse)
		for q in 4:
			var a0: float = ret_rot + float(q) * (PI * 0.5) + 0.20
			var a1: float = ret_rot + float(q + 1) * (PI * 0.5) - 0.20
			draw_arc(Vector2.ZERO, ret_r, a0, a1, 10, UiPalette.OUTLINE, 5.2, true)
			draw_arc(Vector2.ZERO, ret_r, a0, a1, 10, ret_col, 2.8, true)

		for q in 4:
			var a: float = float(q) * (PI * 0.5)
			var d := Vector2(cos(a), sin(a))
			draw_line(d * (ret_r - r * 0.16), d * (ret_r + r * 0.14), UiPalette.OUTLINE, 5.2, true)
			draw_line(d * (ret_r - r * 0.16), d * (ret_r + r * 0.14), Color("ff5c62"), 2.6, true)

		var ang: float = -PI * 0.25
		var fwd := Vector2(cos(ang), sin(ang))
		var right := Vector2(-fwd.y, fwd.x)

		var flame_len: float = r * (0.46 + 0.12 * pulse)
		var flame_out := PackedVector2Array([
			-fwd * (r * 0.34) - right * (r * 0.16),
			-fwd * (r * 0.34 + flame_len),
			-fwd * (r * 0.34) + right * (r * 0.16),
		])
		draw_colored_polygon(flame_out, UiPalette.ORANGE)
		draw_polyline(_DrawUtil.closed(flame_out), UiPalette.OUTLINE, 2.2, true)
		var flame_in := PackedVector2Array([
			-fwd * (r * 0.34) - right * (r * 0.08),
			-fwd * (r * 0.34 + flame_len * 0.62),
			-fwd * (r * 0.34) + right * (r * 0.08),
		])
		draw_colored_polygon(flame_in, UiPalette.YELLOW)

		for side_i in 2:
			var s: float = -1.0 if side_i == 0 else 1.0
			var fin := PackedVector2Array([
				-fwd * (r * 0.10) + right * (s * r * 0.17),
				-fwd * (r * 0.44) + right * (s * r * 0.42),
				-fwd * (r * 0.42) + right * (s * r * 0.14),
			])
			draw_colored_polygon(fin, UiPalette.RED)
			draw_polyline(_DrawUtil.closed(fin), UiPalette.OUTLINE, 2.6, true)

		var body := PackedVector2Array([
			fwd * (r * 0.34) - right * (r * 0.18),
			fwd * (r * 0.34) + right * (r * 0.18),
			-fwd * (r * 0.34) + right * (r * 0.16),
			-fwd * (r * 0.34) - right * (r * 0.16),
		])
		draw_colored_polygon(body, UiPalette.CREAM)
		draw_polyline(_DrawUtil.closed(body), UiPalette.OUTLINE, 2.8, true)

		var nose := PackedVector2Array([
			fwd * (r * 0.78),
			fwd * (r * 0.30) + right * (r * 0.19),
			fwd * (r * 0.30) - right * (r * 0.19),
		])
		draw_colored_polygon(nose, UiPalette.RED)
		draw_polyline(_DrawUtil.closed(nose), UiPalette.OUTLINE, 2.8, true)

		var win_pos: Vector2 = fwd * (r * 0.06)
		draw_circle(win_pos, r * 0.125, UiPalette.OUTLINE)
		draw_circle(win_pos, r * 0.092, UiPalette.CYAN)
		draw_circle(win_pos + Vector2(-r * 0.03, -r * 0.03), r * 0.032, Color.WHITE)

	func _draw_triple_turbo(r: float) -> void:
		var wave: float = 0.0 if reduce_motion else fposmod(time_sec * 4.5, 3.0)
		var colors: Array[Color] = [
			Color("ff4f2e"),
			UiPalette.ORANGE,
			UiPalette.YELLOW,
		]
		var y_offsets: Array[float] = [r * 0.50, 0.04 * r, -r * 0.42]
		var widths: Array[float] = [r * 0.78, r * 0.82, r * 0.86]
		var thick: float = r * 0.27
		var peak: float = r * 0.34

		for i in 3:
			var yc: float = y_offsets[i]
			var hw: float = widths[i]
			var boost_lit: float = 0.0 if reduce_motion else maxf(0.0, 1.0 - absf(wave - float(i)) * 1.15)
			var col: Color = colors[i].lerp(Color.WHITE, boost_lit * 0.45)

			var chev := PackedVector2Array([
				Vector2(0.0, yc - peak),
				Vector2(hw, yc + peak * 0.35),
				Vector2(hw * 0.76, yc + peak * 0.35 + thick),
				Vector2(0.0, yc - peak + thick * 1.08),
				Vector2(-hw * 0.76, yc + peak * 0.35 + thick),
				Vector2(-hw, yc + peak * 0.35),
			])
			var chev_sh := PackedVector2Array()
			for p: Vector2 in chev:
				chev_sh.append(p + Vector2(2.0, 3.2))
			draw_colored_polygon(chev_sh, SHADOW_COLOR)
			draw_colored_polygon(chev, col)

			draw_line(
				Vector2(0.0, yc - peak + 3.0),
				Vector2(hw * 0.74, yc + peak * 0.24),
				Color(1.0, 1.0, 1.0, 0.52), 2.2, true)
			draw_polyline(_DrawUtil.closed(chev), UiPalette.OUTLINE, 3.0, true)

		var spark_y: float = r * 0.62
		draw_circle(Vector2(-r * 0.68, spark_y), r * 0.065, UiPalette.YELLOW)
		draw_circle(Vector2(r * 0.68, spark_y), r * 0.065, UiPalette.YELLOW)


class _ChargesBadge extends Control:
	## Bold circular comic counter pill ('x3', 'x2') at bottom-right of Left Item Card.
	var charges: int = 0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func _draw() -> void:
		if charges <= 1:
			return
		var center: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.43
		draw_circle(center + Vector2(2.5, 3.5), r + 1.0, SHADOW_COLOR)
		draw_circle(center, r + 2.5, UiPalette.OUTLINE)
		draw_circle(center, r - 0.5, UiPalette.YELLOW)
		draw_arc(center, r - 4.0, PI * 1.12, PI * 1.88, 12, Color(1.0, 1.0, 1.0, 0.62), 3.0, true)

		var txt: String = "x%d" % charges
		var font_sz: int = 20
		var str_sz: Vector2 = TITLE_FONT.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz)
		var ascent: float = TITLE_FONT.get_ascent(font_sz)
		var pos := Vector2(center.x - str_sz.x * 0.5, center.y + ascent * 0.36)
		draw_string_outline(TITLE_FONT, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, 5, UiPalette.OUTLINE)
		draw_string(TITLE_FONT, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, UiPalette.CREAM)


class _KeybindPill extends Control:
	## Slanted dark-glass '[E] / [LB] USE ITEM' prompt directly beneath the Left
	## Item Card. Clean flat parallelogram plate: crisp ink outer outline plus a
	## subtle uniform accent rim hugging all four slanted edges. Never a left-side
	## accent bar. The keycap glyph is device-aware ("E" on keyboard/mouse, "LB" on
	## a gamepad) and shrinks to fit the cap.
	var time_sec: float = 0.0
	var reduce_motion: bool = false
	var key_text: String = "E"

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func _draw() -> void:
		var pulse: float = 0.5 if reduce_motion else (0.5 + 0.5 * sin(time_sec * 6.5))
		var sk: float = 8.0
		var pad_x: float = 3.0
		var pad_y: float = 2.5
		var body_w: float = size.x - pad_x * 2.0 - sk - 2.0
		var body_h: float = size.y - pad_y * 2.0 - 3.0
		if body_w < 24.0 or body_h < 14.0:
			return

		var pts := PackedVector2Array([
			Vector2(pad_x + sk, pad_y),
			Vector2(pad_x + sk + body_w, pad_y),
			Vector2(pad_x + body_w, pad_y + body_h),
			Vector2(pad_x, pad_y + body_h),
		])

		# Hard ink drop shadow, then one flat dark-glass plate.
		var sh := PackedVector2Array([
			pts[0] + Vector2(2.5, 3.0),
			pts[1] + Vector2(2.5, 3.0),
			pts[2] + Vector2(2.5, 3.0),
			pts[3] + Vector2(2.5, 3.0),
		])
		draw_colored_polygon(sh, SHADOW_COLOR)
		var glass: Color = UiPalette.SURFACE_CARD
		glass.a = 0.96
		draw_colored_polygon(pts, glass)

		# Clean uniform frame: crisp dark ink outer outline plus one subtle accent
		# rim hugging ALL four slanted edges evenly. Never a left-side accent bar.
		var accent_rim: Color = UiPalette.CYAN.lerp(UiPalette.TEXT, 0.10 * pulse)
		accent_rim.a = 0.58 + 0.18 * pulse
		draw_polyline(_DrawUtil.closed(pts), UiPalette.INK, 2.6, true)
		var rim_inset: float = 2.6
		var rim := PackedVector2Array([
			pts[0] + Vector2(rim_inset, rim_inset),
			pts[1] + Vector2(-rim_inset, rim_inset),
			pts[2] + Vector2(-rim_inset, -rim_inset),
			pts[3] + Vector2(rim_inset, -rim_inset),
		])
		draw_polyline(_DrawUtil.closed(rim), accent_rim, 1.5, true)

		# Keycap: small slanted ink plate that fits "E" or the two-character "LB".
		var cap_sk: float = 3.0
		var cap_h: float = maxf(body_h - 4.0, 12.0)
		var cap_txt: String = key_text.strip_edges()
		if cap_txt == "":
			cap_txt = "E"
		var key_sz: int = 12
		while key_sz > 8 and BODY_FONT.get_string_size(
				cap_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, key_sz).x > 20.0:
			key_sz -= 1
		var cap_w: float = maxf(BODY_FONT.get_string_size(
			cap_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, key_sz).x + 9.0, cap_h)
		cap_w = minf(cap_w, body_w * 0.42)
		var cap_x: float = pad_x + 5.0
		var cap_y: float = pad_y + (body_h - cap_h) * 0.5
		var cap_pts := PackedVector2Array([
			Vector2(cap_x + cap_sk, cap_y),
			Vector2(cap_x + cap_sk + cap_w, cap_y),
			Vector2(cap_x + cap_w, cap_y + cap_h),
			Vector2(cap_x, cap_y + cap_h),
		])
		draw_colored_polygon(cap_pts, UiPalette.INK)
		var cap_txt_sz: Vector2 = BODY_FONT.get_string_size(
			cap_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, key_sz)
		var cap_asc: float = BODY_FONT.get_ascent(key_sz)
		var cap_pos := Vector2(
			cap_x + (cap_w - cap_txt_sz.x) * 0.5,
			cap_y + cap_h * 0.5 + cap_asc * 0.36
		)
		draw_string(BODY_FONT, cap_pos, cap_txt,
			HORIZONTAL_ALIGNMENT_LEFT, -1, key_sz, UiPalette.CREAM)

		# Label to the right of the keycap.
		var label_sz: int = 13
		var text: String = "USE ITEM"
		var tx_size: Vector2 = TITLE_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, label_sz)
		var tx_asc: float = TITLE_FONT.get_ascent(label_sz)
		var area_left: float = cap_x + cap_w + 5.0
		var area_right: float = pts[1].x - 7.0
		var tx_x: float = (area_left + area_right - tx_size.x) * 0.5
		var tx_y: float = pad_y + body_h * 0.5 + tx_asc * 0.36
		draw_string_outline(TITLE_FONT, Vector2(tx_x, tx_y), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, label_sz, 3, UiPalette.INK)
		draw_string(TITLE_FONT, Vector2(tx_x, tx_y), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, label_sz, UiPalette.CREAM)


class _UltraBoostBar extends Control:
	## Bold glowing bottom-center progress bar:
	## "HYPER OVERDRIVE  11.4s" pulsing with fiery cyan-to-gold gradient!
	var remaining: float = 0.0
	var max_duration: float = 12.0
	var time_sec: float = 0.0
	var reduce_motion: bool = false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func _draw() -> void:
		if remaining <= 0.0 or size.x < 40.0 or size.y < 16.0:
			return
		var ratio: float = clampf(remaining / maxf(max_duration, 0.001), 0.0, 1.0)
		var pulse: float = 0.5 if reduce_motion else (0.5 + 0.5 * sin(time_sec * 11.0))
		var urgent: bool = remaining <= 2.5
		var urgent_flash: float = 0.0 if (reduce_motion or not urgent) else (0.5 + 0.5 * sin(time_sec * 20.0))

		var sk: float = 11.0
		var pad_l: float = 6.0
		var pad_t: float = 5.0
		var pad_r: float = 8.0
		var pad_b: float = 7.0
		var w: float = size.x - pad_l - pad_r - sk
		var h: float = size.y - pad_t - pad_b
		if w <= 20.0 or h <= 10.0:
			return

		var frame_pts := PackedVector2Array([
			Vector2(pad_l + sk, pad_t),
			Vector2(pad_l + sk + w, pad_t),
			Vector2(pad_l + w, pad_t + h),
			Vector2(pad_l, pad_t + h),
		])

		var halo_col: Color = Color("38f6ff").lerp(UiPalette.YELLOW, 0.45 + 0.40 * pulse)
		halo_col.a = 0.24 + 0.12 * pulse
		var halo_pts := PackedVector2Array([
			frame_pts[0] + Vector2(-4.0, -4.0),
			frame_pts[1] + Vector2(5.0, -4.0),
			frame_pts[2] + Vector2(4.0, 4.0),
			frame_pts[3] + Vector2(-5.0, 4.0),
		])
		draw_colored_polygon(halo_pts, halo_col)

		var sh_pts := PackedVector2Array([
			frame_pts[0] + Vector2(3.5, 4.5),
			frame_pts[1] + Vector2(3.5, 4.5),
			frame_pts[2] + Vector2(3.5, 4.5),
			frame_pts[3] + Vector2(3.5, 4.5),
		])
		draw_colored_polygon(sh_pts, SHADOW_COLOR)
		draw_colored_polygon(frame_pts, Color(0.07, 0.08, 0.18, 0.94))

		var fill_w: float = w * ratio
		if fill_w > 2.0:
			var segs: int = 8
			for i in segs:
				var t0: float = float(i) / float(segs)
				var t1: float = float(i + 1) / float(segs)
				if t0 >= ratio:
					break
				var ct1: float = minf(t1, ratio)
				var x0: float = pad_l + w * t0
				var x1: float = pad_l + w * ct1
				var c0: Color = _grad_color(t0, pulse, urgent_flash)
				var c1: Color = _grad_color(ct1, pulse, urgent_flash)
				var seg_pts := PackedVector2Array([
					Vector2(x0 + sk, pad_t + 2.0),
					Vector2(x1 + sk, pad_t + 2.0),
					Vector2(x1, pad_t + h - 2.0),
					Vector2(x0, pad_t + h - 2.0),
				])
				draw_polygon(seg_pts, PackedColorArray([c0, c1, c1, c0]))

			if not reduce_motion and fill_w > 18.0:
				var wave_x: float = fposmod(time_sec * 240.0, fill_w + 56.0) - 28.0
				var wx0: float = clampf(wave_x, 0.0, fill_w)
				var wx1: float = clampf(wave_x + 28.0, 0.0, fill_w)
				if wx1 - wx0 > 2.0:
					var wave_pts := PackedVector2Array([
						Vector2(pad_l + sk + wx0, pad_t + 2.0),
						Vector2(pad_l + sk + wx1, pad_t + 2.0),
						Vector2(pad_l + wx1, pad_t + h - 2.0),
						Vector2(pad_l + wx0, pad_t + h - 2.0),
					])
					draw_colored_polygon(wave_pts, Color(1.0, 1.0, 1.0, 0.34))

			var sheen_h: float = h * 0.34
			var sheen_pts := PackedVector2Array([
				Vector2(pad_l + sk + 2.0, pad_t + 2.5),
				Vector2(pad_l + sk + maxf(fill_w - 2.0, 2.0), pad_t + 2.5),
				Vector2(pad_l + sk * 0.66 + maxf(fill_w - 2.0, 2.0), pad_t + 2.5 + sheen_h),
				Vector2(pad_l + sk * 0.66 + 2.0, pad_t + 2.5 + sheen_h),
			])
			draw_colored_polygon(sheen_pts, Color(1.0, 1.0, 1.0, 0.32))

			draw_line(
				Vector2(pad_l + sk + fill_w, pad_t + 1.5),
				Vector2(pad_l + fill_w, pad_t + h - 1.5),
				Color.WHITE, 3.0, true)

		draw_polyline(_DrawUtil.closed(frame_pts), UiPalette.OUTLINE, 3.4, true)
		var inner_rim := PackedVector2Array([
			frame_pts[0] + Vector2(1.5, 1.5),
			frame_pts[1] + Vector2(-1.5, 1.5),
			frame_pts[2] + Vector2(-1.5, -1.5),
			frame_pts[3] + Vector2(1.5, -1.5),
		])
		var inner_rim_col: Color = Color(1.0, 0.96, 0.85, 0.55 if urgent_flash > 0.5 else 0.32)
		draw_polyline(_DrawUtil.closed(inner_rim), inner_rim_col, 1.6, true)

		var label_text: String = "HYPER OVERDRIVE  %.1fs" % maxf(remaining, 0.0)
		var font_sz: int = 17
		var str_sz: Vector2 = TITLE_FONT.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz)
		var asc: float = TITLE_FONT.get_ascent(font_sz)
		var tx_pos := Vector2(
			pad_l + sk * 0.5 + (w - str_sz.x) * 0.5,
			pad_t + h * 0.5 + asc * 0.36
		)
		var text_col: Color = UiPalette.CREAM.lerp(UiPalette.YELLOW, urgent_flash * 0.65)
		draw_string_outline(TITLE_FONT, tx_pos + Vector2(1.5, 2.0), label_text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, 6, SHADOW_COLOR)
		draw_string_outline(TITLE_FONT, tx_pos, label_text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, 6, UiPalette.OUTLINE)
		draw_string(TITLE_FONT, tx_pos, label_text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, text_col)

	func _grad_color(t: float, pulse: float, urgent_flash: float) -> Color:
		var c: Color
		if t < 0.48:
			c = Color("28d8ff").lerp(Color("4cf6ff"), t / 0.48)
		elif t < 0.80:
			c = Color("4cf6ff").lerp(UiPalette.YELLOW, (t - 0.48) / 0.32)
		else:
			c = UiPalette.YELLOW.lerp(UiPalette.ORANGE, (t - 0.80) / 0.20)
		c = c.lerp(Color.WHITE, 0.16 * pulse + 0.32 * urgent_flash)
		return c


class _ComicBanner extends Control:
	## Left-aligned sliding comic ribbon positioned cleanly to the right of the
	## Left Item Card (x = 154..460, y = 196..250). Supports crisp 1-line or
	## automatic 2-line (headline + subtitle) layout so text stays huge and legible.
	var headline: String = ""
	var subtitle: String = ""
	var accent_color: Color = Color("ffd22e")

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func _draw() -> void:
		if headline == "" or size.x < 40.0 or size.y < 20.0:
			return
		var sk: float = 9.0
		var pad_l: float = 4.0
		var pad_t: float = 3.0
		var pad_r: float = 8.0
		var pad_b: float = 7.0
		var w: float = size.x - pad_l - pad_r - sk
		var h: float = size.y - pad_t - pad_b
		if w <= 24.0 or h <= 14.0:
			return

		var pts := PackedVector2Array([
			Vector2(pad_l + sk * 0.45, pad_t),
			Vector2(pad_l + sk + w, pad_t),
			Vector2(pad_l + w, pad_t + h),
			Vector2(pad_l, pad_t + h),
		])
		var sh := PackedVector2Array([
			pts[0] + Vector2(4.0, 5.0),
			pts[1] + Vector2(4.0, 5.0),
			pts[2] + Vector2(4.0, 5.0),
			pts[3] + Vector2(4.0, 5.0),
		])
		draw_colored_polygon(sh, SHADOW_COLOR)

		# Flat dark-glass parallelogram body (racing-sim telemetry plate).
		var glass: Color = UiPalette.SHELL_FILL
		glass.a = 0.96
		draw_colored_polygon(pts, glass)

		# Single subtle top glass highlight band (no multi-layer neon blur).
		var gloss_h: float = h * 0.30
		var gloss := PackedVector2Array([
			pts[0] + Vector2(2.0, 2.0),
			pts[1] + Vector2(-2.0, 2.0),
			Vector2(pts[1].x - sk * 0.34 - 2.0, pad_t + 2.0 + gloss_h),
			Vector2(pts[0].x - sk * 0.15 + 2.0, pad_t + 2.0 + gloss_h),
		])
		draw_colored_polygon(gloss, Color(1.0, 1.0, 1.0, 0.06))

		# One crisp ink border (2.8 px) + one subtle accent rim inset evenly around
		# ALL four slanted edges. Never a left-side accent bar.
		draw_polyline(_DrawUtil.closed(pts), UiPalette.INK, 2.8, true)
		var rim_col: Color = accent_color.lerp(UiPalette.TEXT, 0.16)
		rim_col.a = 0.72
		var rim_inset: float = 2.8
		var rim := PackedVector2Array([
			pts[0] + Vector2(rim_inset, rim_inset),
			pts[1] + Vector2(-rim_inset, rim_inset),
			pts[2] + Vector2(-rim_inset, -rim_inset),
			pts[3] + Vector2(rim_inset, -rim_inset),
		])
		draw_polyline(_DrawUtil.closed(rim), rim_col, 1.5, true)

		# Left-aligned typography inside the ribbon.
		var text_left: float = pad_l + sk * 0.45 + 10.0
		var avail_w: float = maxf(w - 18.0, 40.0)
		var head_col: Color = accent_color.lerp(UiPalette.TEXT, 0.38)

		if subtitle == "":
			var font_sz: int = 19
			var str_sz: Vector2 = TITLE_FONT.get_string_size(headline, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz)
			if str_sz.x > avail_w and str_sz.x > 1.0:
				font_sz = maxi(12, int(floor(float(font_sz) * (avail_w / str_sz.x))))
			var asc: float = TITLE_FONT.get_ascent(font_sz)
			var tx_pos := Vector2(text_left, pad_t + h * 0.5 + asc * 0.36)
			draw_string_outline(TITLE_FONT, tx_pos + Vector2(1.5, 2.5), headline,
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, 6, SHADOW_COLOR)
			draw_string_outline(TITLE_FONT, tx_pos, headline,
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, 6, UiPalette.OUTLINE)
			draw_string(TITLE_FONT, tx_pos, headline,
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, head_col)
		else:
			var h_sz: int = 17
			var head_w: float = TITLE_FONT.get_string_size(headline, HORIZONTAL_ALIGNMENT_LEFT, -1, h_sz).x
			if head_w > avail_w and head_w > 1.0:
				h_sz = maxi(12, int(floor(float(h_sz) * (avail_w / head_w))))
			var h_asc: float = TITLE_FONT.get_ascent(h_sz)
			var h_pos := Vector2(text_left, pad_t + h * 0.34 + h_asc * 0.35)
			draw_string_outline(TITLE_FONT, h_pos + Vector2(1.2, 2.0), headline,
				HORIZONTAL_ALIGNMENT_LEFT, -1, h_sz, 5, SHADOW_COLOR)
			draw_string_outline(TITLE_FONT, h_pos, headline,
				HORIZONTAL_ALIGNMENT_LEFT, -1, h_sz, 5, UiPalette.OUTLINE)
			draw_string(TITLE_FONT, h_pos, headline,
				HORIZONTAL_ALIGNMENT_LEFT, -1, h_sz, head_col)

			var s_sz: int = 12
			var sub_w: float = BODY_FONT.get_string_size(subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, s_sz).x
			if sub_w > avail_w and sub_w > 1.0:
				s_sz = maxi(9, int(floor(float(s_sz) * (avail_w / sub_w))))
			var s_asc: float = BODY_FONT.get_ascent(s_sz)
			var s_pos := Vector2(text_left, pad_t + h * 0.74 + s_asc * 0.34)
			draw_string_outline(BODY_FONT, s_pos, subtitle,
				HORIZONTAL_ALIGNMENT_LEFT, -1, s_sz, 4, UiPalette.OUTLINE)
			draw_string(BODY_FONT, s_pos, subtitle,
				HORIZONTAL_ALIGNMENT_LEFT, -1, s_sz, UiPalette.CREAM)


class _IncomingWarning extends Control:
	## Top-center slanted dark-glass warning badge for an inbound Seeker Rocket:
	## "! INCOMING SEEKER !" in vibrant red/amber. Pulses gently, or holds a
	## steady solid border when Reduced Motion is enabled.
	var time_sec: float = 0.0
	var reduce_motion: bool = false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func _draw() -> void:
		if size.x < 120.0 or size.y < 20.0:
			return
		var pulse: float = 0.5 if reduce_motion else (0.5 + 0.5 * sin(time_sec * 9.0))
		var sk: float = 10.0
		var pad: float = 4.0
		var body_w: float = size.x - sk - pad * 2.0
		var body_h: float = size.y - pad * 2.0
		if body_w < 60.0 or body_h < 14.0:
			return

		var pts := PackedVector2Array([
			Vector2(pad + sk, pad),
			Vector2(pad + sk + body_w, pad),
			Vector2(pad + body_w, pad + body_h),
			Vector2(pad, pad + body_h),
		])
		var sh := PackedVector2Array([
			pts[0] + Vector2(2.5, 3.0),
			pts[1] + Vector2(2.5, 3.0),
			pts[2] + Vector2(2.5, 3.0),
			pts[3] + Vector2(2.5, 3.0),
		])
		draw_colored_polygon(sh, SHADOW_COLOR)

		var glass: Color = UiPalette.SURFACE_CARD
		glass.a = 0.96
		draw_colored_polygon(pts, glass)

		# Crisp uniform full-perimeter frame: dark ink outer outline plus one alert
		# rim inset evenly on ALL four slanted edges. Never a left-side alert bar.
		var accent: Color = UiPalette.RED.lerp(UiPalette.ORANGE, 0.25 + 0.30 * pulse)
		draw_polyline(_DrawUtil.closed(pts), UiPalette.INK, 2.8, true)
		var rim_inset: float = 2.8
		var rim := PackedVector2Array([
			pts[0] + Vector2(rim_inset, rim_inset),
			pts[1] + Vector2(-rim_inset, rim_inset),
			pts[2] + Vector2(-rim_inset, -rim_inset),
			pts[3] + Vector2(rim_inset, -rim_inset),
		])
		draw_polyline(_DrawUtil.closed(rim), accent, 1.5, true)

		var text: String = "! INCOMING SEEKER !"
		var font_sz: int = 15
		var avail: float = maxf(body_w - 20.0, 40.0)
		while font_sz > 10 and TITLE_FONT.get_string_size(
				text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz).x > avail:
			font_sz -= 1
		var str_sz: Vector2 = TITLE_FONT.get_string_size(
			text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz)
		var asc: float = TITLE_FONT.get_ascent(font_sz)
		var tx: float = pad + sk * 0.5 + (body_w - str_sz.x) * 0.5
		var ty: float = pad + body_h * 0.5 + asc * 0.36
		var text_col: Color = UiPalette.RED.lerp(UiPalette.YELLOW, 0.28 + 0.34 * pulse)
		draw_string_outline(TITLE_FONT, Vector2(tx, ty), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, 5, UiPalette.INK)
		draw_string(TITLE_FONT, Vector2(tx, ty), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, text_col)


# --------------------------------------------------------------------------
# State & child references

var _built: bool = false
var _hud_scale_factor: float = 1.0
var _time: float = 0.0

var _speed_lines: _UltraSpeedLines
var _left_cluster: Control
var _bottom_cluster: Control
var _pickup_orb: _PickupFlyOrb
var _slot_holder: Control
var _slot_frame: _ItemSlotFrame
var _icon_canvas: _ItemIconCanvas
var _charges_badge: _ChargesBadge
var _keybind_pill: _KeybindPill
var _ultra_bar: _UltraBoostBar
var _banner: _ComicBanner
var _incoming_warning: _IncomingWarning

var _item_id: String = ""
var _charges: int = 0
## Q02: the last input device seen, so the keycap glyph can read "E" or "LB".
var _is_gamepad: bool = false
var _incoming_timer: float = 0.0

var _roulette_active: bool = false
var _roulette_elapsed: float = 0.0
var _roulette_duration: float = 1.35
var _roulette_step_timer: float = 0.0
var _roulette_step_count: int = 0
var _roulette_final_id: String = ""
var _roulette_final_charges: int = 1
var _roulette_shown_id: String = ""
var _roulette_pool_cursor: int = 0

var _ultra_remaining: float = 0.0
var _ultra_max: float = 12.0
var _ultra_bar_shown: bool = false
var _speedline_alpha: float = 0.0

var _slot_tween: Tween
var _charges_tween: Tween
var _keybind_tween: Tween
var _banner_tween: Tween
var _ultra_tween: Tween
var _flash_tween: Tween
var _burst_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ensure_built()
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs != null and gs.has_signal("changed"):
		var cb := Callable(self, "_apply_display_settings")
		if not gs.is_connected("changed", cb):
			gs.connect("changed", cb)
	if not resized.is_connected(_apply_display_settings):
		resized.connect(_apply_display_settings)
	# Q02: redraw the keycap instantly when the player swaps keyboard ↔ gamepad.
	# InputSetup is an autoload, but stay defensive: an older build without the
	# signal/property must still boot and simply keep the "E" prompt.
	var input_setup: Node = InputSetup
	if input_setup != null and input_setup.has_signal("input_device_changed"):
		var device_cb := Callable(self, "_on_input_device_changed")
		if not input_setup.is_connected("input_device_changed", device_cb):
			input_setup.connect("input_device_changed", device_cb)
	_refresh_input_device()
	_apply_display_settings()
	call_deferred("_apply_display_settings")


func _ensure_built() -> void:
	if _built:
		return
	_built = true

	# Layer 0: Full-viewport radial speed lines for Ultra Boost (never scaled).
	_speed_lines = _UltraSpeedLines.new()
	_speed_lines.name = "UltraSpeedLines"
	_speed_lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_speed_lines)

	# Layer 1: Left-Upper-Middle scaled Mystery Box HUD cluster
	# (100% clear of RacePlaque y=16..144, Top-Center warnings y=92..190,
	# Center Countdown y=250..470, and Bottom-Left Boost Bar y=636..698).
	_left_cluster = Control.new()
	_left_cluster.name = "ItemLeftCluster"
	_left_cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left_cluster.anchor_left = 0.0
	_left_cluster.anchor_right = 0.0
	_left_cluster.anchor_top = 0.0
	_left_cluster.anchor_bottom = 0.0
	_left_cluster.offset_left = 0.0
	_left_cluster.offset_right = 476.0
	_left_cluster.offset_top = 0.0
	_left_cluster.offset_bottom = 332.0
	_left_cluster.pivot_offset = Vector2.ZERO
	add_child(_left_cluster)

	# Sliding left-aligned comic ribbon behind _slot_holder so it slides out smoothly
	# from the right edge of the Left Item Card (x = 154..460, y = 196..250).
	_banner = _ComicBanner.new()
	_banner.name = "ActionBanner"
	_banner.anchor_left = 0.0
	_banner.anchor_right = 0.0
	_banner.anchor_top = 0.0
	_banner.anchor_bottom = 0.0
	_banner.position = Vector2(BANNER_BASE_X, BANNER_TOP_Y)
	_banner.size = Vector2(BANNER_MAX_WIDTH, BANNER_HEIGHT)
	_banner.pivot_offset = Vector2(0.0, BANNER_HEIGHT * 0.5)
	_left_cluster.add_child(_banner)

	# Mystery Item Slot Holder (116x116 card at x = 24..140, y = 166..282
	# plus 28px outer glow/burst padding each side).
	var frame_dim: float = CARD_SIZE + CARD_PAD * 2.0
	_slot_holder = Control.new()
	_slot_holder.name = "ItemSlotHolder"
	_slot_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slot_holder.anchor_left = 0.0
	_slot_holder.anchor_right = 0.0
	_slot_holder.anchor_top = 0.0
	_slot_holder.anchor_bottom = 0.0
	_slot_holder.position = Vector2(SLOT_BASE_X, SLOT_BASE_Y)
	_slot_holder.size = Vector2(frame_dim, frame_dim)
	_slot_holder.pivot_offset = Vector2(frame_dim * 0.5, frame_dim * 0.5)
	_slot_holder.visible = false
	_left_cluster.add_child(_slot_holder)

	_slot_frame = _ItemSlotFrame.new()
	_slot_frame.name = "ItemSlotFrame"
	_slot_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_slot_holder.add_child(_slot_frame)

	# Clipped inner reel window (98x98 px inside the 116x116 card rim).
	_icon_canvas = _ItemIconCanvas.new()
	_icon_canvas.name = "ItemIconCanvas"
	_icon_canvas.position = Vector2(CARD_PAD + 9.0, CARD_PAD + 9.0)
	_icon_canvas.size = Vector2(CARD_SIZE - 18.0, CARD_SIZE - 18.0)
	_slot_holder.add_child(_icon_canvas)

	# Circular charges badge at lower-right corner of Left Item Card (x = 106..148, y = 246..288).
	_charges_badge = _ChargesBadge.new()
	_charges_badge.name = "ChargesBadge"
	_charges_badge.position = Vector2(CHARGES_REL_X, CHARGES_REL_Y)
	_charges_badge.size = Vector2(CHARGES_SIZE, CHARGES_SIZE)
	_charges_badge.pivot_offset = _charges_badge.size * 0.5
	_slot_holder.add_child(_charges_badge)

	# Keybind prompt pill directly below Left Item Card (x = 16..152, y = 288..312).
	_keybind_pill = _KeybindPill.new()
	_keybind_pill.name = "KeybindPill"
	_keybind_pill.anchor_left = 0.0
	_keybind_pill.anchor_right = 0.0
	_keybind_pill.anchor_top = 0.0
	_keybind_pill.anchor_bottom = 0.0
	_keybind_pill.position = Vector2(KEYBIND_LEFT_X, KEYBIND_TOP_Y)
	_keybind_pill.size = Vector2(KEYBIND_WIDTH, KEYBIND_HEIGHT)
	_keybind_pill.pivot_offset = Vector2(KEYBIND_WIDTH * 0.5, KEYBIND_HEIGHT * 0.5)
	_left_cluster.add_child(_keybind_pill)

	# Layer 2: Bottom-Center scaled cluster for the 12-second HYPER OVERDRIVE bar
	# (right between Bottom-Left Boost Bar and Bottom-Right Speedometer).
	_bottom_cluster = Control.new()
	_bottom_cluster.name = "ItemBottomCluster"
	_bottom_cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_cluster.anchor_left = 0.5
	_bottom_cluster.anchor_right = 0.5
	_bottom_cluster.anchor_top = 1.0
	_bottom_cluster.anchor_bottom = 1.0
	_bottom_cluster.offset_left = -180.0
	_bottom_cluster.offset_right = 180.0
	_bottom_cluster.offset_top = -90.0
	_bottom_cluster.offset_bottom = 0.0
	_bottom_cluster.pivot_offset = Vector2(180.0, 90.0)
	add_child(_bottom_cluster)

	_ultra_bar = _UltraBoostBar.new()
	_ultra_bar.name = "UltraBoostBar"
	_ultra_bar.anchor_left = 0.5
	_ultra_bar.anchor_right = 0.5
	_ultra_bar.anchor_top = 1.0
	_ultra_bar.anchor_bottom = 1.0
	_ultra_bar.offset_left = -ULTRA_BAR_HALF_W
	_ultra_bar.offset_right = ULTRA_BAR_HALF_W
	_ultra_bar.offset_top = ULTRA_BAR_TOP_OFF
	_ultra_bar.offset_bottom = ULTRA_BAR_BOT_OFF
	_ultra_bar.pivot_offset = Vector2(ULTRA_BAR_HALF_W, (ULTRA_BAR_BOT_OFF - ULTRA_BAR_TOP_OFF) * 0.5)
	_bottom_cluster.add_child(_ultra_bar)

	# Layer 2.5: Top-center slanted INCOMING SEEKER warning badge (y = 84..122),
	# clear of the top-left RacePlaque and the top-right ping/standings stack.
	_incoming_warning = _IncomingWarning.new()
	_incoming_warning.name = "IncomingWarning"
	_incoming_warning.anchor_left = 0.5
	_incoming_warning.anchor_right = 0.5
	_incoming_warning.anchor_top = 0.0
	_incoming_warning.anchor_bottom = 0.0
	_incoming_warning.offset_left = -INCOMING_WARNING_HALF_W
	_incoming_warning.offset_right = INCOMING_WARNING_HALF_W
	_incoming_warning.offset_top = INCOMING_WARNING_TOP_Y
	_incoming_warning.offset_bottom = INCOMING_WARNING_TOP_Y + INCOMING_WARNING_HEIGHT
	add_child(_incoming_warning)

	# Layer 3: Full-viewport curved swooping pickup comet & impact burst overlay.
	_pickup_orb = _PickupFlyOrb.new()
	_pickup_orb.name = "PickupFlyOrb"
	_pickup_orb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_pickup_orb)


func _is_reduce_motion() -> bool:
	if not is_inside_tree():
		return false
	var gs: Node = get_node_or_null("/root/GameSettings")
	return bool(gs.get("reduce_motion")) if gs != null else false


func _on_input_device_changed(_device: Variant = null) -> void:
	## Q02: InputSetup.input_device_changed may carry a device id/bool; the
	## optional parameter keeps both arities safe.
	_refresh_input_device()


func _input_player_is_gamepad() -> bool:
	## Safe read: older builds / headless boots may not expose the property.
	return InputSetup != null and bool(InputSetup.get("last_input_is_gamepad"))


func _refresh_input_device() -> void:
	## Q02: swaps the keycap glyph between "E" and "LB" without touching the
	## stored prompt labels. Polled once per frame as a fallback in case the
	## autoload predates the device-changed signal.
	if not _built:
		return
	var pad: bool = _input_player_is_gamepad()
	if pad == _is_gamepad:
		return
	_is_gamepad = pad
	if _keybind_pill != null:
		_keybind_pill.key_text = "LB" if _is_gamepad else "E"
		_keybind_pill.queue_redraw()


func _current_scale_factor() -> float:
	var pref: float = 1.0
	if is_inside_tree():
		var gs: Node = get_node_or_null("/root/GameSettings")
		if gs != null:
			pref = float(gs.get("hud_scale"))
	var view_w: float = size.x if size.x > 1.0 else 1280.0
	var view_h: float = size.y if size.y > 1.0 else 720.0
	var avail: float = minf(view_w / 850.0, view_h / 480.0)
	return minf(clampf(pref, 0.75, 1.5), maxf(avail, 0.5))


func _apply_display_settings() -> void:
	if not _built:
		return
	_hud_scale_factor = _current_scale_factor()
	if _left_cluster != null:
		_left_cluster.pivot_offset = Vector2.ZERO
		_left_cluster.scale = Vector2.ONE * _hud_scale_factor
	if _bottom_cluster != null:
		var view_w: float = size.x if size.x > 1.0 else 1280.0
		# Ensure the bottom-center bar never touches Boost Meter or Speedometer even at 1.5x HUD scale.
		var safe_center_w: float = maxf(view_w - 640.0 * _hud_scale_factor, 240.0)
		var bottom_scale: float = minf(_hud_scale_factor, safe_center_w / (ULTRA_BAR_HALF_W * 2.0 + 20.0))
		_bottom_cluster.pivot_offset = Vector2(_bottom_cluster.size.x * 0.5, _bottom_cluster.size.y)
		_bottom_cluster.scale = Vector2.ONE * maxf(bottom_scale, 0.6)
	if _pickup_orb != null and _pickup_orb.active:
		_update_pickup_orb_endpoints()
	# Keep the top-center alert clear of the (scaled) top-left RacePlaque and the
	# top-right ping/standings stack at every HUD scale.
	if _incoming_warning != null:
		var view_w: float = size.x if size.x > 1.0 else 1280.0
		var side_guard: float = 22.0 + 332.0 * _hud_scale_factor + 12.0
		var max_half: float = maxf(view_w * 0.5 - side_guard, 110.0)
		var half_w: float = minf(INCOMING_WARNING_HALF_W, max_half)
		_incoming_warning.offset_left = -half_w
		_incoming_warning.offset_right = half_w


func _slot_screen_center() -> Vector2:
	var local_center := Vector2(
		CARD_LEFT_X + CARD_SIZE * 0.5,
		CARD_TOP_Y + CARD_SIZE * 0.5
	)
	return local_center * _hud_scale_factor


func _update_pickup_orb_endpoints() -> void:
	var view_w: float = size.x if size.x > 1.0 else 1280.0
	var view_h: float = size.y if size.y > 1.0 else 720.0
	var p0 := Vector2(view_w * 0.5, view_h * 0.62)
	var p2: Vector2 = _slot_screen_center()
	# Sweeping high up-left arc from above the player's kart straight into the Left Item Slot!
	var p1 := Vector2(
		lerpf(p0.x, p2.x, 0.30),
		maxf(p2.y - 42.0 * _hud_scale_factor, 96.0)
	)
	_pickup_orb.start_pos = p0
	_pickup_orb.ctrl_pos = p1
	_pickup_orb.end_pos = p2
	_pickup_orb.scale_mult = _hud_scale_factor


func _launch_pickup_orb(reduce: bool) -> void:
	if _pickup_orb == null:
		return
	if reduce or not is_inside_tree():
		_pickup_orb.active = false
		_pickup_orb.visible = false
		return
	_update_pickup_orb_endpoints()
	_pickup_orb.active = true
	_pickup_orb.arrived = false
	_pickup_orb.flight_t = 0.0
	_pickup_orb.burst_t = 0.0
	_pickup_orb.time_sec = _time
	_pickup_orb.visible = true
	_pickup_orb.queue_redraw()


func _on_orb_arrived() -> void:
	if not _slot_holder.visible or not is_inside_tree():
		return
	var reduce: bool = _is_reduce_motion()
	_slot_holder.position = Vector2(SLOT_BASE_X, SLOT_BASE_Y)
	_slot_holder.modulate = Color.WHITE
	if reduce:
		return
	# Crisp impact flash + arrival burst ring + punchy slot catch bounce!
	_kill_tween(_flash_tween)
	_slot_frame.flash_alpha = 0.78
	_flash_tween = create_tween()
	_flash_tween.tween_property(_slot_frame, "flash_alpha", 0.0, 0.24) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	_kill_tween(_burst_tween)
	_slot_frame.burst_progress = 0.0
	_burst_tween = create_tween()
	_burst_tween.tween_property(_slot_frame, "burst_progress", 1.0, 0.34) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	if _roulette_active:
		_kill_tween(_slot_tween)
		_slot_holder.scale = Vector2(1.22, 0.86)
		_slot_tween = create_tween()
		_slot_tween.tween_property(_slot_holder, "scale", Vector2(0.95, 1.08), 0.08) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_slot_tween.tween_property(_slot_holder, "scale", Vector2.ONE, 0.10) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if not _built:
		return
	_time += delta
	var reduce: bool = _is_reduce_motion()
	_refresh_input_device()

	# 1. Tick curved swooping Mystery Box pickup comet.
	if _pickup_orb != null and _pickup_orb.active:
		_pickup_orb.time_sec = _time
		if not _pickup_orb.arrived:
			_pickup_orb.flight_t = minf(_pickup_orb.flight_t + delta / ORB_FLIGHT_DURATION, 1.0)
			if _pickup_orb.flight_t >= 1.0:
				_pickup_orb.arrived = true
				_pickup_orb.burst_t = 0.0
				_on_orb_arrived()
		else:
			_pickup_orb.burst_t = minf(_pickup_orb.burst_t + delta / ORB_BURST_DURATION, 1.0)
			if _pickup_orb.burst_t >= 1.0:
				_pickup_orb.active = false
				_pickup_orb.visible = false
		if _pickup_orb.visible:
			_pickup_orb.queue_redraw()

	# 2. Tick slot-machine roulette with logarithmic slowdown.
	if _roulette_active:
		_tick_roulette(delta, reduce)

	# 3. Animate item slot & clipped scrolling reel when visible.
	if _slot_holder.visible:
		_slot_frame.time_sec = _time
		_slot_frame.reduce_motion = reduce
		_slot_frame.is_rolling = _roulette_active
		_icon_canvas.time_sec = _time
		_icon_canvas.reduce_motion = reduce
		if _icon_canvas.slide_t < 1.0:
			var step_dur: float = maxf(_icon_canvas.slide_duration, 0.035)
			_icon_canvas.slide_t = minf(_icon_canvas.slide_t + delta / step_dur, 1.0)
		if not _roulette_active and _icon_canvas.reel_speed > 0.0:
			_icon_canvas.reel_speed = maxf(_icon_canvas.reel_speed - delta * 6.5, 0.0)
		if _roulette_active and _slot_frame.flash_alpha > 0.0:
			_slot_frame.flash_alpha = maxf(_slot_frame.flash_alpha - delta * 2.4, 0.0)
		if not reduce or _icon_canvas.slide_t < 1.0 or _slot_frame.burst_progress < 1.0 or _slot_frame.flash_alpha > 0.01:
			_slot_frame.queue_redraw()
			_icon_canvas.queue_redraw()

	# 4. Animate keybind pill pulse.
	if _keybind_pill.visible:
		_keybind_pill.time_sec = _time
		_keybind_pill.reduce_motion = reduce
		if not reduce and (_keybind_tween == null or not _keybind_tween.is_valid()):
			var p: float = 1.0 + 0.045 * sin(_time * 6.5)
			_keybind_pill.scale = Vector2(p, p)
			_keybind_pill.queue_redraw()
		elif reduce:
			_keybind_pill.scale = Vector2.ONE

	# 5. Animate Ultra Boost bottom-center bar & full-screen comic speed lines.
	var target_speed_alpha: float = 1.0 if _ultra_remaining > 0.0 else 0.0
	var blend_rate: float = 6.5 if target_speed_alpha > _speedline_alpha else 3.8
	_speedline_alpha = move_toward(_speedline_alpha, target_speed_alpha, delta * blend_rate)
	if _speedline_alpha > 0.01:
		_speed_lines.visible = true
		_speed_lines.alpha = _speedline_alpha
		_speed_lines.phase = _time
		_speed_lines.reduce_motion = reduce
		_speed_lines.queue_redraw()
	elif _speed_lines.visible:
		_speed_lines.visible = false

	if _ultra_bar.visible:
		_ultra_bar.time_sec = _time
		_ultra_bar.reduce_motion = reduce
		_ultra_bar.queue_redraw()

	# 6. Top-center incoming Seeker Rocket warning badge.
	if _incoming_timer > 0.0:
		_incoming_timer = maxf(_incoming_timer - delta, 0.0)
		if _incoming_warning != null:
			_incoming_warning.time_sec = _time
			_incoming_warning.reduce_motion = reduce
			if _incoming_timer <= 0.0:
				_incoming_warning.visible = false
			else:
				_incoming_warning.queue_redraw()


func _tick_roulette(delta: float, reduce: bool) -> void:
	_roulette_elapsed += delta
	if _roulette_elapsed >= _roulette_duration:
		_finish_roulette(reduce)
		return

	var progress: float = clampf(_roulette_elapsed / maxf(_roulette_duration, 0.05), 0.0, 1.0)
	var slowdown: float = pow(progress, 2.15)
	_icon_canvas.reel_speed = 0.0 if reduce else clampf(1.0 - slowdown * 0.92, 0.08, 1.0)

	_roulette_step_timer -= delta
	if _roulette_step_timer > 0.0:
		return

	# Logarithmic / exponential deceleration: rapid 0.048s clicks slowing cleanly to ~0.235s.
	var next_interval: float = lerpf(0.048, 0.235, slowdown)
	# Ensure the final tick before lock-in does not land on final_item_id so lock-in visibly snaps.
	var near_end: bool = (_roulette_elapsed + next_interval) >= _roulette_duration
	var next_id: String = _pick_next_roulette_item(near_end)

	_roulette_step_timer = next_interval
	_roulette_step_count += 1
	_roulette_shown_id = next_id

	_icon_canvas.prev_item_id = _icon_canvas.item_id
	_icon_canvas.item_id = next_id
	_icon_canvas.lock_overshoot = false
	_icon_canvas.slide_duration = maxf(next_interval * 0.94, 0.044)
	_icon_canvas.slide_t = 1.0 if reduce else 0.0
	_apply_slot_theme(next_id)
	# Q12/B6: reduced motion never strobes the card on every roulette tick.
	# The only highlight is the single gentle lock-in fade in _lock_in_item().
	if not reduce:
		_slot_frame.flash_alpha = maxf(_slot_frame.flash_alpha, 0.20)
	_slot_frame.queue_redraw()
	_icon_canvas.queue_redraw()

	var pitch: float = lerpf(0.84, 1.52, progress)
	roulette_tick.emit(pitch)


func _pick_next_roulette_item(avoid_final: bool) -> String:
	var pool_size: int = ITEM_POOL.size()
	for _attempt in pool_size:
		_roulette_pool_cursor = (_roulette_pool_cursor + 1) % pool_size
		var candidate: String = ITEM_POOL[_roulette_pool_cursor]
		if candidate == _roulette_shown_id:
			continue
		if avoid_final and candidate == _roulette_final_id:
			continue
		return candidate
	return ITEM_POOL[0]


func _lock_in_item(locked_id: String, locked_charges: int, reduce: bool, emit_signal: bool) -> void:
	_roulette_active = false
	_item_id = locked_id
	_charges = locked_charges

	_icon_canvas.prev_item_id = _icon_canvas.item_id if _icon_canvas.item_id != locked_id else _roulette_shown_id
	_icon_canvas.item_id = locked_id
	_icon_canvas.lock_overshoot = not reduce
	_icon_canvas.slide_duration = 0.17
	_icon_canvas.reel_speed = 0.0
	_icon_canvas.slide_t = 1.0 if reduce else 0.0
	_apply_slot_theme(locked_id)
	_slot_frame.is_rolling = false
	_slot_holder.position = Vector2(SLOT_BASE_X, SLOT_BASE_Y)
	_slot_holder.visible = true
	_slot_holder.modulate = Color.WHITE
	_slot_frame.queue_redraw()
	_icon_canvas.queue_redraw()

	_update_charges_badge(locked_charges, true)
	_set_keybind_visible(locked_id != "" and locked_id != "mystery", true)
	_play_lock_in_juice(reduce)

	var meta: Dictionary = _item_meta(locked_id)
	var title: String = str(meta.get("name", locked_id.to_upper()))
	var tagline: String = str(meta.get("tagline", ""))
	var banner_text: String = "%s — %s" % [title, tagline] if tagline != "" else title
	var accent: Color = meta.get("accent", UiPalette.YELLOW) as Color
	show_banner(banner_text, accent, 1.75)

	if emit_signal:
		roulette_locked.emit(locked_id)


func _finish_roulette(reduce: bool) -> void:
	var locked_id: String = _roulette_final_id
	var locked_charges: int = maxi(_roulette_final_charges, 1)
	_lock_in_item(locked_id, locked_charges, reduce, true)


func _apply_slot_theme(id: String) -> void:
	var meta: Dictionary = _item_meta(id)
	_slot_frame.accent_color = meta.get("accent", UiPalette.YELLOW) as Color
	_slot_frame.secondary_color = meta.get("secondary", UiPalette.CYAN) as Color
	_slot_frame.bg_color = meta.get("bg", Color(0.14, 0.11, 0.30, 0.96)) as Color


func _update_charges_badge(charges: int, animate: bool) -> void:
	var should_show: bool = charges > 1 and not _roulette_active and _item_id != ""
	var prev_charges: int = _charges_badge.charges
	_charges_badge.charges = charges
	_charges_badge.visible = should_show
	_charges_badge.queue_redraw()
	if not should_show:
		return
	if animate and is_inside_tree() and (prev_charges != charges):
		_kill_tween(_charges_tween)
		if _is_reduce_motion():
			_charges_badge.scale = Vector2.ONE
			return
		_charges_badge.scale = Vector2(0.48, 0.48) if prev_charges <= 1 else Vector2(1.38, 1.38)
		_charges_tween = create_tween()
		_charges_tween.tween_property(_charges_badge, "scale", Vector2(1.24, 1.24), 0.10) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_charges_tween.tween_property(_charges_badge, "scale", Vector2(0.92, 0.92), 0.08) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_charges_tween.tween_property(_charges_badge, "scale", Vector2.ONE, 0.10) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _set_keybind_visible(should_show: bool, animate: bool = false) -> void:
	var was_visible: bool = _keybind_pill.visible
	_keybind_pill.visible = should_show
	if not should_show:
		_kill_tween(_keybind_tween)
		_keybind_pill.scale = Vector2.ONE
		_keybind_pill.position = Vector2(KEYBIND_LEFT_X, KEYBIND_TOP_Y)
		return
	_keybind_pill.queue_redraw()
	if animate and not was_visible and is_inside_tree() and not _is_reduce_motion():
		_kill_tween(_keybind_tween)
		_keybind_pill.position = Vector2(KEYBIND_LEFT_X - 24.0, KEYBIND_TOP_Y)
		_keybind_pill.scale = Vector2(0.76, 0.76)
		_keybind_pill.modulate = Color(1.0, 1.0, 1.0, 0.0)
		_keybind_tween = create_tween().set_parallel(true)
		_keybind_tween.tween_property(_keybind_pill, "position:x", KEYBIND_LEFT_X, 0.16) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_keybind_tween.tween_property(_keybind_pill, "scale", Vector2.ONE, 0.16) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_keybind_tween.tween_property(_keybind_pill, "modulate:a", 1.0, 0.12)
	else:
		_keybind_pill.position = Vector2(KEYBIND_LEFT_X, KEYBIND_TOP_Y)
		_keybind_pill.scale = Vector2.ONE
		_keybind_pill.modulate = Color.WHITE


func _play_lock_in_juice(reduce: bool) -> void:
	if not is_inside_tree():
		_slot_holder.scale = Vector2.ONE
		_slot_frame.flash_alpha = 0.0
		_slot_frame.burst_progress = 1.0
		return
	_kill_tween(_slot_tween)
	_kill_tween(_flash_tween)
	_kill_tween(_burst_tween)

	if reduce:
		_slot_holder.scale = Vector2.ONE
		_slot_frame.flash_alpha = 0.35
		_flash_tween = create_tween()
		_flash_tween.tween_property(_slot_frame, "flash_alpha", 0.0, 0.25)
		return

	# Exact juicy overshoot curve: 1.0 -> 1.28 -> 0.94 -> 1.0.
	_slot_holder.scale = Vector2.ONE
	_slot_tween = create_tween()
	_slot_tween.tween_property(_slot_holder, "scale", Vector2(1.28, 1.28), 0.11) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_slot_tween.tween_property(_slot_holder, "scale", Vector2(0.94, 0.94), 0.10) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_slot_tween.tween_property(_slot_holder, "scale", Vector2.ONE, 0.12) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

	# White flash fade.
	_slot_frame.flash_alpha = 0.82
	_flash_tween = create_tween()
	_flash_tween.tween_property(_slot_frame, "flash_alpha", 0.0, 0.32) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# Expanding radial burst ring.
	_slot_frame.burst_progress = 0.0
	_burst_tween = create_tween()
	_burst_tween.tween_property(_slot_frame, "burst_progress", 1.0, 0.44) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _split_banner_lines(clean: String) -> PackedStringArray:
	var dash_idx: int = clean.find(" — ")
	if dash_idx > 0:
		return PackedStringArray([
			clean.substr(0, dash_idx).strip_edges(),
			clean.substr(dash_idx + 3).strip_edges(),
		])
	var bang_idx: int = clean.find("! ")
	if bang_idx > 0 and bang_idx < clean.length() - 2:
		return PackedStringArray([
			clean.substr(0, bang_idx + 1).strip_edges(),
			clean.substr(bang_idx + 2).strip_edges(),
		])
	return PackedStringArray([clean, ""])


func _kill_tween(tw: Tween) -> void:
	if tw != null and tw.is_valid():
		tw.kill()


# --------------------------------------------------------------------------
# Public API


func start_roulette(final_item_id: String, final_charges: int, duration: float = 1.35) -> void:
	## Launches the swooping Mystery '?' comet into the Left Item Slot and runs
	## the physically scrolling slot-machine reel decelerating into `final_item_id`.
	_ensure_built()
	_kill_tween(_slot_tween)

	var reduce: bool = _is_reduce_motion()
	_roulette_active = true
	_roulette_elapsed = 0.0
	_roulette_duration = maxf(duration, 0.15)
	_roulette_step_timer = 0.0
	_roulette_step_count = 0
	_roulette_final_id = final_item_id if final_item_id != "" else ITEM_POOL[0]
	_roulette_final_charges = maxi(final_charges, 1)
	_roulette_shown_id = "mystery"
	_roulette_pool_cursor = randi() % ITEM_POOL.size()

	_item_id = "mystery"
	_charges = 0
	_icon_canvas.prev_item_id = ""
	_icon_canvas.item_id = "mystery"
	_icon_canvas.lock_overshoot = false
	_icon_canvas.slide_duration = 0.055
	_icon_canvas.reel_speed = 0.0 if reduce else 1.0
	_icon_canvas.slide_t = 1.0
	_apply_slot_theme("mystery")
	_slot_frame.is_rolling = true
	_slot_frame.burst_progress = 1.0
	_slot_frame.flash_alpha = 0.0

	_charges_badge.visible = false
	_charges_badge.charges = 0
	_set_keybind_visible(false)

	# Pop & slide the Left Item Slot crisply in from the left (offset_x: -60 -> 0).
	_slot_holder.visible = true
	if is_inside_tree() and not reduce:
		_slot_holder.position = Vector2(SLOT_BASE_X - 60.0, SLOT_BASE_Y)
		_slot_holder.scale = Vector2(0.56, 0.56)
		_slot_holder.modulate = Color(1.0, 1.0, 1.0, 0.0)
		_slot_tween = create_tween()
		_slot_tween.tween_property(_slot_holder, "position:x", SLOT_BASE_X, 0.20) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_slot_tween.parallel().tween_property(_slot_holder, "scale", Vector2(1.10, 1.10), 0.15) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_slot_tween.parallel().tween_property(_slot_holder, "modulate:a", 1.0, 0.12) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_slot_tween.tween_property(_slot_holder, "scale", Vector2.ONE, 0.08) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		_slot_holder.position = Vector2(SLOT_BASE_X, SLOT_BASE_Y)
		_slot_holder.scale = Vector2.ONE
		_slot_holder.modulate = Color.WHITE

	# Trigger curved swooping golden-cyan Mystery '?' orb from player's kart into the slot!
	_launch_pickup_orb(reduce)

	_slot_frame.queue_redraw()
	_icon_canvas.queue_redraw()


func set_item(item_id: String, charges: int) -> void:
	## Immediately sets held item & charge count, handles early roulette lock-in,
	## or smoothly shrinks/fades out when cleared ("").
	_ensure_built()
	var was_rolling: bool = _roulette_active
	_roulette_active = false
	_slot_frame.is_rolling = false

	if item_id == "" or charges <= 0:
		var was_visible: bool = _slot_holder.visible
		_item_id = ""
		_charges = 0
		_icon_canvas.reel_speed = 0.0
		_charges_badge.visible = false
		_charges_badge.charges = 0
		_set_keybind_visible(false)
		if not was_visible:
			_slot_holder.visible = false
			return
		_kill_tween(_slot_tween)
		if is_inside_tree() and not _is_reduce_motion():
			_slot_tween = create_tween()
			_slot_tween.tween_property(_slot_holder, "scale", Vector2(1.12, 1.12), 0.06) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			_slot_tween.tween_property(_slot_holder, "scale", Vector2(0.05, 0.05), 0.18) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			_slot_tween.parallel().tween_property(_slot_holder, "position:x", SLOT_BASE_X - 36.0, 0.18) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			_slot_tween.parallel().tween_property(_slot_holder, "modulate:a", 0.0, 0.16)
			_slot_tween.tween_callback(func() -> void:
				_slot_holder.visible = false
				_slot_holder.position = Vector2(SLOT_BASE_X, SLOT_BASE_Y)
				_slot_holder.scale = Vector2.ONE
				_slot_holder.modulate = Color.WHITE
				_icon_canvas.item_id = ""
				_icon_canvas.prev_item_id = "")
		else:
			_slot_holder.visible = false
			_slot_holder.position = Vector2(SLOT_BASE_X, SLOT_BASE_Y)
			_slot_holder.scale = Vector2.ONE
			_slot_holder.modulate = Color.WHITE
			_icon_canvas.item_id = ""
			_icon_canvas.prev_item_id = ""
		return

	# Early lock-in (player tapped E mid-roulette): play the full juicy lock-in reveal!
	if was_rolling:
		_lock_in_item(item_id, charges, _is_reduce_motion(), false)
		return

	var same_item: bool = (_item_id == item_id and _slot_holder.visible)
	_item_id = item_id
	_charges = charges
	_apply_slot_theme(item_id)

	_slot_holder.visible = true
	_slot_holder.modulate = Color.WHITE
	if not same_item:
		_icon_canvas.prev_item_id = ""
		_icon_canvas.item_id = item_id
		_icon_canvas.lock_overshoot = false
		_icon_canvas.reel_speed = 0.0
		_icon_canvas.slide_t = 1.0
		_kill_tween(_slot_tween)
		if is_inside_tree() and not _is_reduce_motion():
			_slot_holder.position = Vector2(SLOT_BASE_X - 60.0, SLOT_BASE_Y)
			_slot_holder.scale = Vector2(0.56, 0.56)
			_slot_holder.modulate = Color(1.0, 1.0, 1.0, 0.0)
			_slot_tween = create_tween()
			_slot_tween.tween_property(_slot_holder, "position:x", SLOT_BASE_X, 0.20) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_slot_tween.parallel().tween_property(_slot_holder, "scale", Vector2(1.12, 1.12), 0.14) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_slot_tween.parallel().tween_property(_slot_holder, "modulate:a", 1.0, 0.12)
			_slot_tween.tween_property(_slot_holder, "scale", Vector2.ONE, 0.10) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		else:
			_slot_holder.position = Vector2(SLOT_BASE_X, SLOT_BASE_Y)
			_slot_holder.scale = Vector2.ONE

	_update_charges_badge(charges, true)
	_set_keybind_visible(item_id != "mystery", not same_item)
	_slot_frame.queue_redraw()
	_icon_canvas.queue_redraw()


func flash_use() -> void:
	## Punchy scale recoil & radial burst ring when firing an item.
	_ensure_built()
	if not _slot_holder.visible:
		return
	if not is_inside_tree():
		return
	var reduce: bool = _is_reduce_motion()
	_kill_tween(_flash_tween)
	_kill_tween(_burst_tween)

	_slot_frame.flash_alpha = 0.45 if reduce else 0.85
	_flash_tween = create_tween()
	_flash_tween.tween_property(_slot_frame, "flash_alpha", 0.0, 0.24) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	if reduce:
		return

	_slot_frame.burst_progress = 0.0
	_burst_tween = create_tween()
	_burst_tween.tween_property(_slot_frame, "burst_progress", 1.0, 0.34) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	_kill_tween(_slot_tween)
	_slot_holder.position = Vector2(SLOT_BASE_X, SLOT_BASE_Y)
	_slot_tween = create_tween()
	_slot_tween.tween_property(_slot_holder, "scale", Vector2(0.80, 0.80), 0.06) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_slot_tween.tween_property(_slot_holder, "scale", Vector2(1.18, 1.18), 0.11) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_slot_tween.tween_property(_slot_holder, "scale", Vector2.ONE, 0.11) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func set_ultra_boost(remaining: float, max_duration: float) -> void:
	## Updates the bottom-center 12-second HYPER OVERDRIVE bar & radial comic speed lines.
	_ensure_built()
	_ultra_remaining = maxf(remaining, 0.0)
	_ultra_max = maxf(max_duration, 0.1)
	_ultra_bar.remaining = _ultra_remaining
	_ultra_bar.max_duration = _ultra_max

	var active: bool = _ultra_remaining > 0.0
	if active and not _ultra_bar_shown:
		_ultra_bar_shown = true
		_ultra_bar.visible = true
		_ultra_bar.modulate = Color.WHITE
		_kill_tween(_ultra_tween)
		if is_inside_tree() and not _is_reduce_motion():
			_ultra_bar.offset_top = ULTRA_BAR_TOP_OFF + 22.0
			_ultra_bar.offset_bottom = ULTRA_BAR_BOT_OFF + 22.0
			_ultra_bar.scale = Vector2(0.76, 0.76)
			_ultra_bar.modulate = Color(1.0, 1.0, 1.0, 0.0)
			_ultra_tween = create_tween()
			_ultra_tween.tween_property(_ultra_bar, "offset_top", ULTRA_BAR_TOP_OFF, 0.18) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_ultra_tween.parallel().tween_property(_ultra_bar, "offset_bottom", ULTRA_BAR_BOT_OFF, 0.18) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_ultra_tween.parallel().tween_property(_ultra_bar, "scale", Vector2(1.07, 1.07), 0.14) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_ultra_tween.parallel().tween_property(_ultra_bar, "modulate:a", 1.0, 0.12)
			_ultra_tween.tween_property(_ultra_bar, "scale", Vector2.ONE, 0.10) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		else:
			_ultra_bar.offset_top = ULTRA_BAR_TOP_OFF
			_ultra_bar.offset_bottom = ULTRA_BAR_BOT_OFF
			_ultra_bar.scale = Vector2.ONE
	elif not active and _ultra_bar_shown:
		_ultra_bar_shown = false
		_kill_tween(_ultra_tween)
		if is_inside_tree() and not _is_reduce_motion():
			_ultra_tween = create_tween()
			_ultra_tween.tween_property(_ultra_bar, "offset_top", ULTRA_BAR_TOP_OFF + 18.0, 0.22) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			_ultra_tween.parallel().tween_property(_ultra_bar, "offset_bottom", ULTRA_BAR_BOT_OFF + 18.0, 0.22) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			_ultra_tween.parallel().tween_property(_ultra_bar, "modulate:a", 0.0, 0.22) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			_ultra_tween.tween_callback(func() -> void:
				_ultra_bar.visible = false
				_ultra_bar.offset_top = ULTRA_BAR_TOP_OFF
				_ultra_bar.offset_bottom = ULTRA_BAR_BOT_OFF
				_ultra_bar.modulate = Color.WHITE)
		else:
			_ultra_bar.visible = false
			_ultra_bar.offset_top = ULTRA_BAR_TOP_OFF
			_ultra_bar.offset_bottom = ULTRA_BAR_BOT_OFF
			_ultra_bar.modulate = Color.WHITE

	if _ultra_bar.visible:
		_ultra_bar.queue_redraw()


func show_banner(text: String, color: Color, duration: float = 1.8) -> void:
	## Slides out a left-aligned comic ribbon to the right of the Left Item Card
	## (x = 154..460, y = 196..250), completely clear of top-center warnings & countdown.
	_ensure_built()
	var clean: String = text.strip_edges().to_upper()
	if clean == "":
		return

	var lines: PackedStringArray = _split_banner_lines(clean)
	_banner.headline = lines[0]
	_banner.subtitle = lines[1]
	_banner.accent_color = color

	var head_w: float = TITLE_FONT.get_string_size(
		_banner.headline, HORIZONTAL_ALIGNMENT_LEFT, -1, 19 if _banner.subtitle == "" else 17
	).x
	var sub_w: float = BODY_FONT.get_string_size(
		_banner.subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 12
	).x if _banner.subtitle != "" else 0.0
	var needed_w: float = maxf(head_w, sub_w) + 56.0
	var banner_w: float = clampf(needed_w, BANNER_MIN_WIDTH, BANNER_MAX_WIDTH)
	_banner.size = Vector2(banner_w, BANNER_HEIGHT)
	_banner.pivot_offset = Vector2(0.0, BANNER_HEIGHT * 0.5)
	_banner.visible = true
	_banner.queue_redraw()

	_kill_tween(_banner_tween)
	if not is_inside_tree():
		_banner.position = Vector2(BANNER_BASE_X, BANNER_TOP_Y)
		_banner.scale = Vector2.ONE
		_banner.modulate = Color.WHITE
		return

	var hold: float = maxf(duration - 0.44, 0.35)
	if _is_reduce_motion():
		_banner.position = Vector2(BANNER_BASE_X, BANNER_TOP_Y)
		_banner.scale = Vector2.ONE
		_banner.modulate = Color.WHITE
		_banner_tween = create_tween()
		_banner_tween.tween_interval(maxf(duration, 0.5))
		_banner_tween.tween_callback(func() -> void:
			_banner.visible = false
			_banner.modulate = Color.WHITE)
		return

	# Crisp horizontal slide-out from behind the right edge of the Left Item Card!
	_banner.position = Vector2(BANNER_BASE_X - 44.0, BANNER_TOP_Y)
	_banner.scale = Vector2(0.84, 0.92)
	_banner.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner, "position:x", BANNER_BASE_X, 0.18) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.parallel().tween_property(_banner, "scale", Vector2(1.04, 1.02), 0.14) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.parallel().tween_property(_banner, "modulate:a", 1.0, 0.12) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_property(_banner, "scale", Vector2.ONE, 0.08) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_interval(hold)
	_banner_tween.tween_property(_banner, "position:x", BANNER_BASE_X - 28.0, 0.22) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_banner_tween.parallel().tween_property(_banner, "modulate:a", 0.0, 0.22) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_banner_tween.tween_callback(func() -> void:
		_banner.visible = false
		_banner.position = Vector2(BANNER_BASE_X, BANNER_TOP_Y)
		_banner.scale = Vector2.ONE
		_banner.modulate = Color.WHITE)


func show_incoming_warning(duration: float = INCOMING_WARNING_DEFAULT) -> void:
	## QoL: flashes the top-center "! INCOMING SEEKER !" badge for `duration`
	## seconds. Steady border under Reduced Motion (no pulsing).
	_ensure_built()
	_incoming_timer = maxf(duration, 0.0)
	if _incoming_warning != null:
		_incoming_warning.time_sec = _time
		_incoming_warning.reduce_motion = _is_reduce_motion()
		_incoming_warning.queue_redraw()
		_incoming_warning.visible = _incoming_timer > 0.0


func reset_hud() -> void:
	## Clears slot, pickup orb, roulette, ultra boost bar, speed lines, and banners cleanly on restart.
	_ensure_built()
	_kill_tween(_slot_tween)
	_kill_tween(_charges_tween)
	_kill_tween(_keybind_tween)
	_kill_tween(_banner_tween)
	_kill_tween(_ultra_tween)
	_kill_tween(_flash_tween)
	_kill_tween(_burst_tween)

	_roulette_active = false
	_roulette_elapsed = 0.0
	_roulette_step_timer = 0.0
	_roulette_step_count = 0
	_roulette_final_id = ""
	_roulette_final_charges = 1
	_roulette_shown_id = ""

	_item_id = ""
	_charges = 0
	_icon_canvas.item_id = ""
	_icon_canvas.prev_item_id = ""
	_icon_canvas.lock_overshoot = false
	_icon_canvas.reel_speed = 0.0
	_icon_canvas.slide_t = 1.0

	_slot_frame.is_rolling = false
	_slot_frame.flash_alpha = 0.0
	_slot_frame.burst_progress = 1.0
	_slot_holder.visible = false
	_slot_holder.position = Vector2(SLOT_BASE_X, SLOT_BASE_Y)
	_slot_holder.scale = Vector2.ONE
	_slot_holder.modulate = Color.WHITE

	_charges_badge.charges = 0
	_charges_badge.visible = false
	_charges_badge.scale = Vector2.ONE

	_keybind_pill.visible = false
	_keybind_pill.position = Vector2(KEYBIND_LEFT_X, KEYBIND_TOP_Y)
	_keybind_pill.scale = Vector2.ONE
	_keybind_pill.modulate = Color.WHITE

	_ultra_remaining = 0.0
	_ultra_max = 12.0
	_ultra_bar_shown = false
	_ultra_bar.remaining = 0.0
	_ultra_bar.visible = false
	_ultra_bar.offset_top = ULTRA_BAR_TOP_OFF
	_ultra_bar.offset_bottom = ULTRA_BAR_BOT_OFF
	_ultra_bar.scale = Vector2.ONE
	_ultra_bar.modulate = Color.WHITE

	_speedline_alpha = 0.0
	_speed_lines.alpha = 0.0
	_speed_lines.visible = false

	_pickup_orb.active = false
	_pickup_orb.arrived = false
	_pickup_orb.flight_t = 0.0
	_pickup_orb.burst_t = 0.0
	_pickup_orb.visible = false

	_banner.headline = ""
	_banner.subtitle = ""
	_banner.visible = false
	_banner.position = Vector2(BANNER_BASE_X, BANNER_TOP_Y)
	_banner.scale = Vector2.ONE
	_banner.modulate = Color.WHITE

	_incoming_timer = 0.0
	if _incoming_warning != null:
		_incoming_warning.visible = false
		_incoming_warning.queue_redraw()
