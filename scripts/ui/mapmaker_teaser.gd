extends Control
## Clean dark-slanted "COMING SOON" popup for the main-menu MAPMAKER teaser.
##
## The MAPMAKER tile is a greyed-out lock teaser that is still clickable (see
## `main_menu.gd` `_SimHeroTile.teaser`), so clicking it has to feel like a real
## menu action instead of a dead button. This overlay owns:
##   - one centred dark-glass slanted plate (UiKit.modal_panel + the shared
##     scrim), the exact `COMING SOON :D` copy and a single OK button;
##   - exactly one one-shot confetti burst per open. The burst is spawned on the
##     same frame the plate appears, is a CPUParticles2D (no viewport, no
##     process material, no texture asset — Godot draws CPUParticles2D as small
##     squares when no texture is set), and the node is retired when the
##     one-shot finishes (plus a safety timer) so it can never stack or emit
##     continuously;
##   - reduced-motion: no particles at all, the popup still opens.
##
## It joins the `nav_scope` group while visible (MenuNav picks the topmost
## visible scope), so keyboard/gamepad focus cannot escape behind it. Escape and
## a scrim click both route through `request_close()`.

signal closed

const UiAnim := preload("res://scripts/ui/ui_anim.gd")
const UiPalette := preload("res://scripts/ui/ui_palette.gd")
const TITLE_FONT: Font = preload("res://assets/ui/fonts/LuckiestGuy-Regular.ttf")

const MESSAGE: String = "COMING SOON :D"
const TITLE: String = "MAPMAKER"
const HINT: String = "Build and share your own tracks in a future update."
const PANEL_MIN_SIZE: Vector2 = Vector2(560.0, 320.0)

## One-shot particle tuning. Short, punchy, UI-space only.
const CONFETTI_AMOUNT: int = 96
const CONFETTI_LIFETIME: float = 1.4 ## s; the whole burst is over in well under 2 s.
const CONFETTI_SAFETY_SECONDS: float = 2.6 ## Free even if `finished` never lands.
const CONFETTI_GRAVITY: Vector2 = Vector2(0.0, 620.0)
const CONFETTI_SPEED_MIN: float = 180.0
const CONFETTI_SPEED_MAX: float = 520.0

var _dim: ColorRect
var _panel: PanelContainer
var _message: Label
var _ok: Button

var _burst_count: int = 0
var _skipped_bursts: int = 0
var _live_burst: CPUParticles2D = null


class _TeaserLockBadge extends Control:
	## Oversized crisp procedural lock for the popup plate (same vector language
	## as the small lock drawn on the MAPMAKER rail tile, no binary assets).
	func _ready() -> void:
		custom_minimum_size = Vector2(74.0, 74.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _round_rect_pts(rect: Rect2, radius: float,
			per_corner: int) -> PackedVector2Array:
		## Clockwise rounded-rectangle silhouette, `per_corner + 1` samples per
		## corner (top-right first) so the comic corner arcs stay smooth.
		var out := PackedVector2Array()
		var corner_centers: Array[Vector2] = [
			Vector2(rect.end.x - radius, rect.position.y + radius),
			Vector2(rect.end.x - radius, rect.end.y - radius),
			Vector2(rect.position.x + radius, rect.end.y - radius),
			Vector2(rect.position.x + radius, rect.position.y + radius),
		]
		for ci: int in range(4):
			var cc: Vector2 = corner_centers[ci]
			var a0: float = -PI * 0.5 + PI * 0.5 * float(ci)
			for i: int in range(per_corner + 1):
				var a: float = a0 + (PI * 0.5) * (float(i) / float(per_corner))
				out.append(cc + Vector2(cos(a), sin(a)) * radius)
		return out

	func _shade_band_pts(rect: Rect2, radius: float,
			per_corner: int) -> PackedVector2Array:
		## Shade-band silhouette: flat top edge + rounded bottom corners, so the
		## darker lower tone sits cleanly inside the body's rounded outline.
		var out := PackedVector2Array([rect.position,
			Vector2(rect.end.x, rect.position.y)])
		var brc: Vector2 = Vector2(rect.end.x - radius, rect.end.y - radius)
		var blc: Vector2 = Vector2(rect.position.x + radius, rect.end.y - radius)
		for i: int in range(per_corner + 1):
			var a: float = (PI * 0.5) * (float(i) / float(per_corner))
			out.append(brc + Vector2(cos(a), sin(a)) * radius)
		for i: int in range(per_corner + 1):
			var b: float = PI * 0.5 + (PI * 0.5) * (float(i) / float(per_corner))
			out.append(blc + Vector2(cos(b), sin(b)) * radius)
		return out

	func _draw() -> void:
		var center: Vector2 = size * 0.5
		var ink: Color = UiPalette.INK
		# Halo: warm radial glow (three soft washes) under a crisp double ring.
		draw_circle(center, 32.0, Color(UiPalette.YELLOW, 0.05))
		draw_circle(center, 28.0, Color(UiPalette.ORANGE, 0.05))
		draw_circle(center, 23.0, Color(UiPalette.YELLOW, 0.06))
		draw_arc(center, 27.5, 0.0, TAU, 48, Color(UiPalette.YELLOW, 0.18),
			1.2, true)
		draw_arc(center, 32.0, 0.0, TAU, 52, Color(UiPalette.YELLOW, 0.42),
			2.0, true)

		# --- Plate layout: 36 x 28 body, arch r 10.5, legs 6 px tall ---------
		var body_size := Vector2(36.0, 28.0)
		var arch_r: float = 10.5
		var leg_h: float = 6.0
		var arch_top: float = center.y - (body_size.y + leg_h + arch_r) * 0.5 + 1.5
		var body := Rect2(Vector2(center.x - body_size.x * 0.5,
			arch_top + arch_r + leg_h), body_size)
		var body_pts := _round_rect_pts(body, 7.5, 5)

		# Hard comic drop shadow under the plate.
		var shadow := PackedVector2Array()
		for p: Vector2 in body_pts:
			shadow.append(p + Vector2(3.0, 4.0))
		draw_colored_polygon(shadow, Color(0.03, 0.03, 0.10, 0.65))

		# Continuous U-shackle: left leg -> semicircular arch -> right leg, both
		# legs buried 2 px in the body so there is zero air gap at the shoulder.
		var arch_cy: float = arch_top + arch_r
		var leg_y: float = body.position.y + 2.0
		var shackle := PackedVector2Array()
		shackle.append(Vector2(center.x - arch_r, leg_y))
		shackle.append(Vector2(center.x - arch_r, arch_cy))
		for i: int in range(1, 19):
			var sa: float = PI + PI * (float(i) / 18.0)
			shackle.append(Vector2(center.x, arch_cy)
				+ Vector2(cos(sa), sin(sa)) * arch_r)
		shackle.append(Vector2(center.x + arch_r, leg_y))
		# Pass 1: bold ink outline, sealed at the leg ends so the shoulder never
		# notches where the arch meets the plate.
		draw_polyline(shackle, ink, 11.5, true)
		draw_circle(Vector2(center.x - arch_r, leg_y), 5.75, ink)
		draw_circle(Vector2(center.x + arch_r, leg_y), 5.75, ink)
		# Pass 2: brushed steel core. Pass 3: polished specular on the upper-left.
		draw_polyline(shackle, Color(0.86, 0.90, 0.98, 0.96), 6.4, true)
		draw_arc(Vector2(center.x, arch_cy), arch_r, PI + 0.35, PI + 1.35, 10,
			Color(1.0, 1.0, 1.0, 0.55), 2.2, true)

		# Two-tone plate: warm silver face + darker machined lower band.
		var steel: Color = Color(0.86, 0.90, 0.98, 0.98).lerp(
			UiPalette.CREAM, 0.20)
		draw_colored_polygon(body_pts, steel)
		var band_top: float = body.position.y + body.size.y * 0.58
		var band_rect := Rect2(body.position.x + 2.2, band_top,
			body.size.x - 4.4, body.end.y - 2.6 - band_top)
		draw_colored_polygon(_shade_band_pts(band_rect, 4.3, 6),
			steel.darkened(0.34).lerp(ink, 0.20))

		# Golden machined collar + hairline top gloss: the comic-arcade accent.
		draw_rect(Rect2(body.position + Vector2(3.4, 2.8),
			Vector2(body.size.x - 6.8, 3.4)), Color(1.0, 0.80, 0.22, 0.88))
		draw_rect(Rect2(body.position + Vector2(3.2, 1.6),
			Vector2(body.size.x - 6.4, 0.9)), Color(1.0, 1.0, 1.0, 0.20))

		# Crisp closed comic ink outline around the rounded plate.
		var closed := body_pts.duplicate()
		closed.append(body_pts[0])
		draw_polyline(closed, ink, 3.2, true)

		# Machined keyhole: bright bevel rim behind an ink bore + flaring stem.
		var bore := Vector2(center.x, body.position.y + body.size.y * 0.38)
		var bore_r: float = 4.2
		var stem := PackedVector2Array([
			Vector2(bore.x - 1.7, bore.y + bore_r * 0.45),
			Vector2(bore.x + 1.7, bore.y + bore_r * 0.45),
			Vector2(bore.x + 3.4, bore.y + bore_r * 2.9),
			Vector2(bore.x - 3.4, bore.y + bore_r * 2.9),
		])
		var bevel := PackedVector2Array()
		for p: Vector2 in stem:
			bevel.append(p + Vector2(0.0, 0.8))
		draw_circle(bore + Vector2(0.0, 0.8), bore_r + 1.1,
			Color(1.0, 1.0, 1.0, 0.28))
		draw_colored_polygon(bevel, Color(1.0, 1.0, 1.0, 0.28))
		draw_circle(bore, bore_r, ink)
		draw_colored_polygon(stem, ink)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("nav_scope")
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	hide()


func _build_ui() -> void:
	_dim = ColorRect.new()
	_dim.name = "Dim"
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiKit.apply_scrim(_dim)
	_dim.gui_input.connect(_on_dim_input)
	add_child(_dim)

	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.custom_minimum_size = PANEL_MIN_SIZE
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_theme_stylebox_override("panel", UiKit.modal_panel(44.0, 30.0))
	center.add_child(_panel)

	var body := VBoxContainer.new()
	body.name = "Body"
	body.add_theme_constant_override("separation", UiKit.SPACING_MED)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	_panel.add_child(body)

	body.add_child(_TeaserLockBadge.new())

	var title := Label.new()
	title.name = "Title"
	title.text = TITLE
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", TITLE_FONT)
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", UiPalette.TEXT_DIM)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(title)

	_message = Label.new()
	_message.name = "Message"
	_message.text = MESSAGE
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.add_theme_font_override("font", TITLE_FONT)
	_message.add_theme_font_size_override("font_size", 40)
	_message.add_theme_color_override("font_color", UiPalette.YELLOW)
	_message.add_theme_color_override("font_outline_color", UiPalette.INK)
	_message.add_theme_constant_override("outline_size", 8)
	_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(_message)

	var hint := Label.new()
	hint.name = "Hint"
	hint.text = HINT
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", int(UiKit.CAPTION_SIZE))
	hint.add_theme_color_override("font_color", UiPalette.TEXT_DIM)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(hint)

	_ok = UiKit.tile("OK", UiPalette.YELLOW, 54.0, 24)
	_ok.name = "OkButton"
	_ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiKit.cap_button(_ok, 190.0)
	_ok.pressed.connect(close)
	body.add_child(_ok)


func open() -> void:
	## Show the plate, hand it the focus scope and fire the one-shot burst.
	show()
	visible = true
	UiAnim.modal_open(_panel, _dim)
	_fire_burst()
	MenuNav.refresh()
	MenuNav.focus(_ok)


func close() -> void:
	if not visible:
		return
	hide()
	_retire_all_bursts()
	_panel.scale = Vector2.ONE
	_panel.modulate = Color.WHITE
	MenuNav.refresh()
	closed.emit()


func request_close() -> void:
	close()


func _on_dim_input(event: InputEvent) -> void:
	## WS5P3-16: the scrim closes on a LEFT click only, matching the rest of the
	## slanted UI. A right/middle click at the popup must not dismiss it.
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		close()


# --------------------------------------------------------------------------
# Confetti: one tagged one-shot CPUParticles2D per open, freed afterwards.
# --------------------------------------------------------------------------


func _reduced_motion() -> bool:
	var settings: Node = get_node_or_null("/root/GameSettings")
	return settings != null and bool(settings.get("reduce_motion"))


func _confetti_gradient() -> Gradient:
	var gradient := Gradient.new()
	gradient.set_color(0, UiPalette.YELLOW)
	gradient.set_color(1, UiPalette.PINK)
	gradient.add_point(0.33, UiPalette.CYAN)
	gradient.add_point(0.66, UiPalette.GRASS)
	return gradient


func _fire_burst() -> void:
	_retire_all_bursts()
	if _reduced_motion():
		_skipped_bursts += 1
		return
	var burst := CPUParticles2D.new()
	burst.name = "ConfettiBurst"
	burst.set_meta("ws2_confetti", true)
	burst.one_shot = true
	burst.amount = CONFETTI_AMOUNT
	burst.lifetime = CONFETTI_LIFETIME
	burst.explosiveness = 1.0
	burst.randomness = 0.55
	burst.local_coords = false
	burst.direction = Vector2(0.0, -1.0)
	burst.spread = 180.0
	burst.gravity = CONFETTI_GRAVITY
	burst.initial_velocity_min = CONFETTI_SPEED_MIN
	burst.initial_velocity_max = CONFETTI_SPEED_MAX
	burst.angular_velocity_min = -540.0
	burst.angular_velocity_max = 540.0
	burst.angle_min = 0.0
	burst.angle_max = 360.0
	burst.scale_amount_min = 2.5
	burst.scale_amount_max = 6.0
	burst.color_ramp = _confetti_gradient()
	burst.z_index = 20
	burst.position = get_viewport_rect().size * 0.5
	add_child(burst)
	_live_burst = burst
	_burst_count += 1
	# Both retirement paths resolve the burst by instance id instead of binding
	# the node: `finished` and the safety timer race each other, and whichever
	# lands second would otherwise hand a freed CPUParticles2D to a typed
	# parameter ("Cannot convert" runtime error in ws2_ui_checks).
	var burst_id: int = burst.get_instance_id()
	burst.finished.connect(_retire_burst_by_id.bind(burst_id))
	get_tree().create_timer(CONFETTI_SAFETY_SECONDS).timeout.connect(
		_retire_burst_by_id.bind(burst_id))
	burst.restart()
	burst.emitting = true


func _retire_burst_by_id(burst_id: int) -> void:
	## Id-based retirement: a burst may already be gone when the other trigger
	## fires, so resolve first and bail out on a freed/absent object.
	var obj: Object = instance_from_id(burst_id)
	if obj == null or not is_instance_valid(obj):
		return
	_retire_burst(obj as CPUParticles2D)


func _retire_burst(burst: CPUParticles2D) -> void:
	if burst == null or not is_instance_valid(burst):
		return
	if _live_burst == burst:
		_live_burst = null
	burst.emitting = false
	if not burst.is_queued_for_deletion():
		burst.queue_free()


func _retire_all_bursts() -> void:
	if is_instance_valid(_live_burst):
		_retire_burst(_live_burst)
	_live_burst = null


func live_burst_count() -> int:
	## Test hook: live (not queued-for-deletion) tagged confetti emitters.
	var count: int = 0
	for child: Node in get_children():
		if child.has_meta("ws2_confetti") and is_instance_valid(child) \
				and not child.is_queued_for_deletion():
			count += 1
	return count


func burst_count() -> int:
	## Test hook: how many one-shot bursts this popup has fired.
	return _burst_count


func skipped_burst_count() -> int:
	## Test hook: bursts suppressed by the player's reduced-motion setting.
	return _skipped_bursts


func message_text() -> String:
	return _message.text if _message != null else ""


func ok_button() -> Button:
	return _ok
