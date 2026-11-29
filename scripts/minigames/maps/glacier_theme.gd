extends RefCounted
## GLACIER PASS (`glacier`): AAA stylized alpine cathedral & aurora mountain pass circuit.
##
## Entry point called by grass_race / preview_render / preview_verify:
##   static func build(race: Node3D, spline) -> void

const GlacierWorld := preload("res://scripts/minigames/maps/glacier/glacier_world.gd")
const GlacierLife := preload("res://scripts/minigames/maps/glacier/glacier_life.gd")
const AmbientWorld := preload("res://scripts/minigames/scenery/ambient_world.gd")

const THEME_ID: String = "glacier"
const HOLDER_NAME: String = "GlacierTheme"
const META_STATS: String = "glacier_stats"
const META_DRAWS: String = "glacier_draws"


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

	_apply_alpine_atmosphere(race)

	var holder := Node3D.new()
	holder.name = HOLDER_NAME
	race.add_child(holder)

	var world_ctx: Dictionary = GlacierWorld.build(holder, track)
	var life_stats: Dictionary = GlacierLife.build(holder, race, track, world_ctx)
	AmbientWorld.build_track(holder, track, THEME_ID)

	var world_stats: Dictionary = world_ctx.get("stats", {}) as Dictionary
	var total_draws: int = int(world_stats.get("draws", 0)) + int(life_stats.get("draws", 0))
	var stats: Dictionary = {
		"objects": int(world_stats.get("objects", 0)) + int(life_stats.get("objects", 0)),
		"draws": total_draws,
		"peaks": int(world_stats.get("peaks", 0)),
		"chalets": int(world_stats.get("chalets", 0)),
		"pines": int(world_stats.get("pines", 0)),
		"crystals": int(world_stats.get("crystals", 0)),
		"barriers": int(world_stats.get("barriers", 0)),
		"props": int(world_stats.get("props", 0)) + int(life_stats.get("props", 0)),
		"lap": float(world_stats.get("lap", float(track.total_length))),
		"elevation": float(world_stats.get("elevation", 56.0)),
	}
	race.set_meta(META_STATS, stats)
	race.set_meta(META_DRAWS, total_draws)
	print("GLACIER PASS AAA: %d objects, %d draw nodes, %.1f m lap, %.1f m climb, %d peaks, %d chalets, %d pines, %d crystals" % [
		int(stats["objects"]), total_draws, float(stats["lap"]), float(stats["elevation"]),
		int(stats["peaks"]), int(stats["chalets"]), int(stats["pines"]), int(stats["crystals"])])


## Crisp balanced alpine twilight-day atmosphere: bright-alpine cobalt sky so
## shimmering emerald-cyan Northern Lights pop vividly overhead while the entire
## mountain pass, snow slopes, timber chalets & track stay 100% bright & readable
## (NEVER pitch dark and NEVER blinding snow-white blowout!).
static func _apply_alpine_atmosphere(race: Node3D) -> void:
	var world_env := race.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env != null and world_env.environment != null:
		var env: Environment = world_env.environment.duplicate() as Environment
		env.background_mode = Environment.BG_SKY
		if env.sky == null:
			env.sky = Sky.new()
		else:
			env.sky = env.sky.duplicate() as Sky
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color("16366e")
		sky_mat.sky_horizon_color = Color("7ab8e8")
		sky_mat.sky_curve = 0.22
		sky_mat.ground_horizon_color = Color("5a92c4")
		sky_mat.ground_bottom_color = Color("244a78")
		sky_mat.ground_curve = 0.16
		sky_mat.sun_angle_max = 30.0
		sky_mat.sun_curve = 0.10
		env.sky.sky_material = sky_mat
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("9ec8ee")
		env.ambient_light_energy = 0.56
		env.ambient_light_sky_contribution = 0.22
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.tonemap_exposure = 0.94
		env.adjustment_enabled = true
		env.adjustment_brightness = 1.00
		env.adjustment_contrast = 1.05
		env.adjustment_saturation = 1.16
		env.fog_enabled = true
		env.fog_light_color = Color("8cc2e8")
		env.fog_light_energy = 0.94
		env.fog_density = 0.00038
		env.fog_sun_scatter = 0.14
		env.fog_sky_affect = 0.08
		world_env.environment = env

	var sun := race.get_node_or_null("Sun") as DirectionalLight3D
	if sun == null:
		for child: Node in race.get_children():
			if child is DirectionalLight3D:
				sun = child as DirectionalLight3D
				break
	if sun != null:
		sun.light_color = Color("edf6ff")
		sun.light_energy = 1.12
		sun.shadow_opacity = 0.58
		sun.rotation_degrees = Vector3(-48.0, -34.0, 0.0)
