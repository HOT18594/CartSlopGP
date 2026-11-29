extends Node
## One-time in-engine REAL 3D map preview capturer for the 5 racing circuits
## (`stadium`, `meadow`, `canyon`, `dockyard`, `glacier`).
##
## Runs ONCE silently on first boot (skipped in `--headless`, exported
## standalone/template builds and web, where the shipped pack is read-only)
## whenever `STAMP_FILE` does not match `STAMP_VERSION`. Captures crisp,
## **FOG-FREE** `1600x900` real 3D map screenshots (`preview_<id>.png`) from
## dramatic hero angles and saves them permanently to `res://assets/ui/art/`.
##
## IMPORTANT: NEVER overwrites the Main Screen AI hero art (`bg_hero_*.png`)!

signal preview_ready(map_id: String, texture: Texture2D)
signal capture_finished

const TrackDefs := preload("res://scripts/minigames/track_defs.gd")
const KenneyTiles := preload("res://scripts/minigames/tiles/kenney_tiles.gd")
const VisualGrade := preload("res://scripts/systems/visual_grade.gd")
const Catalog := preload("res://scripts/vehicles/vehicle_catalog.gd")
const VehicleVisual := preload("res://scripts/vehicles/vehicle_visual.gd")
const ArtBackdrop := preload("res://scripts/ui/art_backdrop.gd")

const ART_DIR: String = "res://assets/ui/art/"
const STAMP_FILE: String = "res://assets/ui/art/.real_previews_v088"
const STAMP_VERSION: String = "0.8.8-real-3d-nofog-hero-v3"
const WIDTH: int = 1600
const HEIGHT: int = 900
const SETTLE_FRAMES: int = 6

const TARGET_IDS: Array[String] = [
	"stadium",
	"meadow",
	"canyon",
	"dockyard",
	"glacier",
]

const PREVIEW_VEHICLES: Array[String] = [
	"shopping_cart", "van", "truck", "sports",
]

## Dramatic low-to-mid altitude hero map preview cameras (strictly below cloud
## deck so zero clouds photobomb, full-frame composition, ZERO fog!).
const HERO_VIEWS: Dictionary = {
	"stadium": {
		"eye": Vector3(172.0, 92.0, 206.0),
		"target": Vector3(-4.0, 12.0, -14.0),
		"fov": 46.0,
	},
	"meadow": {
		"eye": Vector3(-378.0, 76.0, 265.0),
		"target": Vector3(-195.0, 14.0, 88.0),
		"fov": 48.0,
	},
	"canyon": {
		"eye": Vector3(-245.0, 88.0, 265.0),
		"target": Vector3(-55.0, 22.0, -45.0),
		"fov": 48.0,
	},
	"dockyard": {
		"eye": Vector3(-68.0, 82.0, 315.0),
		"target": Vector3(145.0, 14.0, -35.0),
		"fov": 48.0,
	},
	"glacier": {
		"eye": Vector3(-235.0, 108.0, 285.0),
		"target": Vector3(-20.0, 32.0, -95.0),
		"fov": 48.0,
	},
}

static var _running: bool = false
static var _completed_ids: Dictionary = {}
## Memoised `needs_capture()` verdict: -1 unknown, 0 no capture needed, 1 needed.
## Screens ask per-card while building, so the filesystem probe runs once.
static var _needs_capture_cache: int = -1

var _viewport: SubViewport = null


static func needs_capture() -> bool:
	if _needs_capture_cache >= 0:
		return _needs_capture_cache == 1
	if DisplayServer.get_name() == "headless":
		_needs_capture_cache = 0
		return false
	# `standalone`/`template` are exported builds and `web` cannot write to the
	# shipped PCK: never attempt a capture write there.
	if OS.has_feature("standalone") or OS.has_feature("template") \
			or OS.has_feature("web"):
		_needs_capture_cache = 0
		return false
	var abs_stamp: String = ProjectSettings.globalize_path(STAMP_FILE)
	if not FileAccess.file_exists(abs_stamp):
		_needs_capture_cache = 1
		return true
	var f: FileAccess = FileAccess.open(abs_stamp, FileAccess.READ)
	if f == null:
		_needs_capture_cache = 1
		return true
	var ver: String = f.get_as_text().strip_edges()
	f.close()
	if ver != STAMP_VERSION:
		_needs_capture_cache = 1
		return true
	for id: String in TARGET_IDS:
		var abs_png: String = ProjectSettings.globalize_path(ART_DIR + "preview_" + id + ".png")
		if not FileAccess.file_exists(abs_png):
			_needs_capture_cache = 1
			return true
	_needs_capture_cache = 0
	return false


static func is_id_ready(map_id: String) -> bool:
	if _completed_ids.has(map_id):
		return true
	return not needs_capture()


func start_capture() -> void:
	if _running or not needs_capture():
		capture_finished.emit()
		queue_free()
		return
	_running = true
	_capture_all.call_deferred()


func _exit_tree() -> void:
	## A screen switch can tear this node down mid-capture. Never leave the
	## static latch armed (that would block every later capture) or leak the
	## SubViewport render target.
	_running = false
	if is_instance_valid(_viewport):
		_viewport.queue_free()
		_viewport = null


func _wait_frame() -> bool:
	## Frame step that is safe across tree exits: `await get_tree()` on a node
	## that left the tree is a hard error, and resuming into a freed viewport is
	## worse. Callers bail out when this returns false.
	if not is_inside_tree():
		return false
	var tree: SceneTree = get_tree()
	if tree == null:
		return false
	await tree.process_frame
	return is_inside_tree()


func _capture_all() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "LivePreviewSubViewport"
	_viewport.size = Vector2i(WIDTH, HEIGHT)
	_viewport.own_world_3d = true
	# UPDATE_ONCE: re-armed per settle frame in `_snap_camera`, so the preview
	# viewport does not keep rendering between shots.
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	_viewport.use_debanding = true
	add_child(_viewport)

	if not await _wait_frame():
		return

	var all_ok: bool = true
	for map_id: String in TARGET_IDS:
		if not is_inside_tree():
			all_ok = false
			break
		var tex: Texture2D = await _capture_one(map_id)
		if tex != null:
			_completed_ids[map_id] = true
			ArtBackdrop.set_cached_texture(ART_DIR + "preview_" + map_id + ".png", tex)
			preview_ready.emit(map_id, tex)
		else:
			all_ok = false

	if all_ok:
		var abs_stamp: String = ProjectSettings.globalize_path(STAMP_FILE)
		var sf: FileAccess = FileAccess.open(abs_stamp, FileAccess.WRITE)
		if sf != null:
			sf.store_string(STAMP_VERSION)
			sf.close()
		print("LIVE PREVIEW CAPTURER: Saved 5 crisp fog-free real 3D map previews (%s)" % STAMP_VERSION)

	if is_instance_valid(_viewport):
		_viewport.queue_free()
		_viewport = null
	_running = false
	_needs_capture_cache = 0
	capture_finished.emit()
	queue_free()


func _capture_one(map_id: String) -> Texture2D:
	if not is_instance_valid(_viewport):
		return null
	var preset: Dictionary = TrackDefs.get_preset(map_id)
	if preset.is_empty():
		return null

	var stage := Node3D.new()
	stage.name = "LivePreviewStage_" + map_id
	_viewport.add_child(stage)

	# Baseline gameplay sky + directional sun so each theme grades the scene naturally
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	var base_env := Environment.new()
	var base_sky := Sky.new()
	base_sky.sky_material = ProceduralSkyMaterial.new()
	base_env.sky = base_sky
	world_env.environment = base_env
	stage.add_child(world_env)
	VisualGrade.apply(world_env, "race")

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-50.0, -34.0, 0.0)
	stage.add_child(sun)
	VisualGrade.apply_sun(sun)
	sun.directional_shadow_max_distance = 520.0

	var rows: PackedStringArray = TrackDefs.grid_of(preset)
	var theme_dict: Dictionary = {"id": TrackDefs.theme_id_of(preset)}
	var spline: RefCounted = KenneyTiles.build(stage, rows, theme_dict)
	if spline == null:
		stage.queue_free()
		return null

	var theme_path: String = TrackDefs.theme_path_of(preset)
	if theme_path != "" and ResourceLoader.exists(theme_path):
		var theme_script: Script = load(theme_path) as Script
		if theme_script != null and theme_script.has_method("build"):
			theme_script.call("build", stage, spline)

	# REMOVE FOG COMPLETELY during preview photo capture and boost color punch so
	# distant mountains, bridges, waterfalls, mesas & cranes are razor-sharp!
	if world_env != null and world_env.environment != null:
		world_env.environment.fog_enabled = false
		world_env.environment.volumetric_fog_enabled = false
		world_env.environment.adjustment_enabled = true
		world_env.environment.adjustment_contrast = 1.12
		world_env.environment.adjustment_saturation = 1.24

	_stage_karts(stage, spline)

	var view: Dictionary = HERO_VIEWS.get(map_id, {}) as Dictionary
	var eye: Vector3 = view.get("eye", Vector3(0.0, 120.0, 280.0)) as Vector3
	var target: Vector3 = view.get("target", Vector3.ZERO) as Vector3
	var fov: float = float(view.get("fov", 48.0))

	var cam := Camera3D.new()
	cam.name = "HeroPreviewCamera"
	cam.fov = fov
	cam.near = 0.8
	cam.far = 6000.0
	stage.add_child(cam)
	cam.look_at_from_position(eye, target, Vector3.UP)
	cam.current = true

	var out_tex: Texture2D = await _snap_camera("preview_" + map_id + ".png", SETTLE_FRAMES)

	if is_instance_valid(cam):
		cam.current = false
	if is_instance_valid(stage):
		stage.queue_free()
	if not await _wait_frame():
		return null
	return out_tex


func _snap_camera(file_name: String, settle: int) -> Texture2D:
	for _f in settle:
		if not is_inside_tree():
			return null
		# Re-arm the one-shot render target for this settle frame only.
		if is_instance_valid(_viewport):
			_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		if not await _wait_frame():
			return null
	if not is_inside_tree():
		return null
	await RenderingServer.frame_post_draw
	if not is_inside_tree() or not is_instance_valid(_viewport):
		return null
	var vp_tex: ViewportTexture = _viewport.get_texture()
	var img: Image = vp_tex.get_image() if vp_tex != null else null
	if img == null or img.is_empty():
		return null
	var abs_png: String = ProjectSettings.globalize_path(ART_DIR + file_name)
	var err: int = img.save_png(abs_png)
	if err != OK:
		push_warning("LivePreviewCapturer: failed to save %s (err=%d)" % [abs_png, err])
		return null
	return ImageTexture.create_from_image(img)


func _stage_karts(stage: Node3D, spline: RefCounted) -> void:
	if spline == null or not spline.has_method("sample"):
		return
	var total: float = maxf(float(spline.get("total_length")), 100.0)
	for i in PREVIEW_VEHICLES.size():
		var entry: Dictionary = Catalog.find(PREVIEW_VEHICLES[i])
		if entry.is_empty():
			continue
		var s: float = fposmod(22.0 + float(i) * 10.5, total)
		var fr: Dictionary = spline.call("sample", s) as Dictionary
		var pos: Vector3 = fr.get("position", Vector3.ZERO) as Vector3
		var fwd: Vector3 = fr.get("forward", Vector3.FORWARD) as Vector3
		var right: Vector3 = fr.get("right", Vector3.RIGHT) as Vector3
		var up: Vector3 = fr.get("up", Vector3.UP) as Vector3
		var lat: float = (-3.2 if i % 2 == 0 else 3.2)
		var wp: Vector3 = pos + right * lat + up * (KenneyTiles.ROAD_SURFACE + 0.06)
		var kart_root := Node3D.new()
		kart_root.name = "PreviewKart_%d" % i
		var visual: Node3D = VehicleVisual.build(entry)
		if visual != null:
			kart_root.add_child(visual)
		var yaw: float = atan2(-fwd.x, -fwd.z)
		kart_root.transform = Transform3D(Basis(Vector3.UP, yaw), wp)
		stage.add_child(kart_root)
