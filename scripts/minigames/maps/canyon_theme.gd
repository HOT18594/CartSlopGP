extends RefCounted
## SUNSET CANYON (`canyon`): AAA stylized red-rock mesa, oasis & mine-trestle circuit.
##
## Entry point called by grass_race / preview_render / preview_verify:
##   static func build(race: Node3D, spline) -> void
##
## Architecture:
##   * `canyon_course.gd` builds the banked variable-width 3D RibbonTrack
##     (2,323.5 m lap, +2.5..+48.0 m vertical elevation climb, Eagle Rim
##     Sky-Plateau + RimMesaSplit timber-trestle shortcut & real 15.5 m Old-West
##     Mine Trestle chasm jump over the Turquoise Canyon River Gorge).
##   * `canyon_world.gd` builds 360° towering 100-170 m stratified red-rock
##     mesas & hoodoo spires, sculpted canyon terrain, realistic turquoise canyon
##     river & cascading 32 m desert-oasis waterfall, colossal drive-through
##     natural sandstone arch, Old-West mine trestle & cliffside railroad viaduct,
##     "SUNSET CANYON" start arch, adobe pueblos, gold-mine portals, wooden water
##     towers, saguaro cacti & lush desert-oasis date palms.
##   * `canyon_life.gd` runs the weight-balanced Mine Trestle chasm jump physics
##     (60 Hz), animated steaming Desert Mine Steam Train, 8 soaring red-tailed
##     canyon eagles + 5 startling desert bird flocks, 3 swirling golden dust
##     devils, 5 spinning Old-West windmills, 4 nodding pumpjacks, flickering
##     mine lanterns & gently swaying oasis palm fronds.

const CanyonWorld := preload("res://scripts/minigames/maps/canyon/canyon_world.gd")
const CanyonLife := preload("res://scripts/minigames/maps/canyon/canyon_life.gd")
const AmbientWorld := preload("res://scripts/minigames/scenery/ambient_world.gd")

const THEME_ID: String = "canyon"
const HOLDER_NAME: String = "CanyonTheme"
const META_STATS: String = "canyon_stats"
const META_DRAWS: String = "canyon_draws"


static func build(race: Node3D, spline) -> void:
	if race == null or spline == null:
		return
	if race.has_node(HOLDER_NAME):
		return
	var track: RefCounted = spline as RefCounted
	if track == null:
		return

	var meadow_ground: Node3D = race.get_node_or_null("MeadowGround") as Node3D
	if meadow_ground != null:
		meadow_ground.visible = false

	_apply_golden_canyon_atmosphere(race)

	var holder := Node3D.new()
	holder.name = HOLDER_NAME
	race.add_child(holder)

	var world_ctx: Dictionary = CanyonWorld.build(holder, track)
	var life_stats: Dictionary = CanyonLife.build(holder, race, track, world_ctx)
	AmbientWorld.build_track(holder, track, THEME_ID)

	var world_stats: Dictionary = world_ctx.get("stats", {}) as Dictionary
	var total_draws: int = int(world_stats.get("draws", 0)) + int(life_stats.get("draws", 0))
	var stats: Dictionary = {
		"objects": int(world_stats.get("objects", 0)) + int(life_stats.get("objects", 0)),
		"draws": total_draws,
		"mesas": int(world_stats.get("mesas", 0)),
		"arches": int(world_stats.get("arches", 1)),
		"cliffs": int(world_stats.get("cliffs", 0)),
		"barriers": int(world_stats.get("barriers", 0)),
		"palms": int(world_stats.get("palms", 0)),
		"cacti": int(world_stats.get("cacti", 0)),
		"props": int(world_stats.get("props", 0)) + int(life_stats.get("props", 0)),
		"lap": float(world_stats.get("lap", float(track.total_length))),
		"elevation": float(world_stats.get("elevation", 48.0)),
	}
	race.set_meta(META_STATS, stats)
	race.set_meta(META_DRAWS, total_draws)
	print("SUNSET CANYON AAA: %d objects, %d draw nodes, %.1f m lap, +%.1f m elevation, %d mesas, %d cliffs, %d palms, %d cacti" % [
		int(stats["objects"]), total_draws, float(stats["lap"]), float(stats["elevation"]),
		int(stats["mesas"]), int(stats["cliffs"]), int(stats["palms"]), int(stats["cacti"])])


## Balanced golden-hour Sunset Canyon atmosphere: rich indigo-to-apricot sunset
## sky, warm-peach fill (zero pitch-black shadows and zero blown-out white!),
## golden late-afternoon canyon sun & warm atmospheric depth haze.
static func _apply_golden_canyon_atmosphere(race: Node3D) -> void:
	var world_env := race.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env != null and world_env.environment != null:
		var env: Environment = world_env.environment.duplicate() as Environment
		env.background_mode = Environment.BG_SKY
		if env.sky == null:
			env.sky = Sky.new()
		else:
			env.sky = env.sky.duplicate() as Sky
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color("3c4f8a")
		sky_mat.sky_horizon_color = Color("ffab66")
		sky_mat.sky_curve = 0.22
		sky_mat.ground_horizon_color = Color("d98652")
		sky_mat.ground_bottom_color = Color("6b3520")
		sky_mat.ground_curve = 0.18
		sky_mat.sun_angle_max = 36.0
		sky_mat.sun_curve = 0.12
		env.sky.sky_material = sky_mat

		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("e8b896")
		env.ambient_light_energy = 0.54
		env.ambient_light_sky_contribution = 0.25
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.tonemap_exposure = 0.94
		env.adjustment_enabled = true
		env.adjustment_brightness = 1.00
		env.adjustment_contrast = 1.06
		env.adjustment_saturation = 1.15
		env.fog_enabled = true
		env.fog_light_color = Color("f0ae78")
		env.fog_light_energy = 0.96
		env.fog_density = 0.00048
		env.fog_sun_scatter = 0.22
		env.fog_sky_affect = 0.14
		world_env.environment = env

	var sun := race.get_node_or_null("Sun") as DirectionalLight3D
	if sun == null:
		for child: Node in race.get_children():
			if child is DirectionalLight3D:
				sun = child as DirectionalLight3D
				break
	if sun != null:
		sun.light_color = Color("ffcf8a")
		sun.light_energy = 1.18
		sun.shadow_opacity = 0.60
		sun.rotation_degrees = Vector3(-42.0, -48.0, 0.0)
