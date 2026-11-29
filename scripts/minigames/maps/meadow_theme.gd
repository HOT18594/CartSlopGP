extends RefCounted
## REDWOOD VALLEY (`meadow`): AAA Great Smoky Mountains autumn redwood circuit.
##
## Entry point called by grass_race / preview_render / preview_verify:
##   static func build(race: Node3D, spline) -> void

const RedwoodWorld := preload("res://scripts/minigames/maps/meadow/redwood_world.gd")
const RedwoodLife := preload("res://scripts/minigames/maps/meadow/redwood_life.gd")
const AmbientWorld := preload("res://scripts/minigames/scenery/ambient_world.gd")

const THEME_ID: String = "meadow"
const HOLDER_NAME: String = "MeadowDressing"
const META_STATS: String = "meadow_stats"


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

	_apply_smoky_atmosphere(race)

	var holder := Node3D.new()
	holder.name = HOLDER_NAME
	race.add_child(holder)

	var world_stats: Dictionary = RedwoodWorld.build(holder, track)
	var life_stats: Dictionary = RedwoodLife.build(holder, race, track)
	AmbientWorld.build_track(holder, track, THEME_ID)

	var stats: Dictionary = {
		"objects": int(world_stats.get("objects", 0)) + int(life_stats.get("objects", 0)),
		"draws": int(world_stats.get("draws", 0)) + int(life_stats.get("draws", 0)),
		"barriers": int(world_stats.get("guardrails", 0)),
		"trees": int(world_stats.get("trees", 0)),
		"flora": int(life_stats.get("flora", 0)),
		"props": int(world_stats.get("props", 0)) + int(life_stats.get("props", 0)),
		"cliffs": int(world_stats.get("cliffs", 0)),
	}
	race.set_meta(META_STATS, stats)
	print("REDWOOD VALLEY: %d objects, %d draw nodes, %d guardrail spans, %d trees, %d ferns/grass, %d props, %d cliffs" % [
		int(stats["objects"]), int(stats["draws"]),
		int(stats["barriers"]), int(stats["trees"]),
		int(stats["flora"]), int(stats["props"]),
		int(stats["cliffs"])])


## Applies a bright-cloudy Great Smoky Mountains autumn sky, soft golden sun
## breaking through clouds, and luminous Smoky blue-gold valley mist.
static func _apply_smoky_atmosphere(race: Node3D) -> void:
	var world_env := race.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env != null and world_env.environment != null:
		var env: Environment = world_env.environment.duplicate() as Environment
		env.background_mode = Environment.BG_SKY
		if env.sky == null:
			env.sky = Sky.new()
		else:
			env.sky = env.sky.duplicate() as Sky
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color("7ea4bd")
		sky_mat.sky_horizon_color = Color("f2e6cf")
		sky_mat.sky_curve = 0.22
		sky_mat.ground_bottom_color = Color("4b5c49")
		sky_mat.ground_horizon_color = Color("d8dfd6")
		sky_mat.ground_curve = 0.14
		sky_mat.sun_angle_max = 38.0
		sky_mat.sun_curve = 0.12
		env.sky.sky_material = sky_mat
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_color = Color("e8e3d6")
		env.ambient_light_energy = 0.72
		env.fog_enabled = true
		env.fog_light_color = Color("d8dfd6")
		env.fog_light_energy = 1.05
		env.fog_density = 0.00105
		env.fog_sun_scatter = 0.28
		env.fog_sky_affect = 0.24
		world_env.environment = env

	var sun := race.get_node_or_null("Sun") as DirectionalLight3D
	if sun == null:
		for child: Node in race.get_children():
			if child is DirectionalLight3D:
				sun = child as DirectionalLight3D
				break
	if sun != null:
		sun.light_color = Color("ffe8be")
		sun.light_energy = 1.18
		sun.rotation_degrees = Vector3(-36.0, 142.0, 0.0)
