extends RefCounted
## SHIPYARD / DOCKYARD QUAY (`dockyard`): AAA stylized coastal container port circuit.
##
## Entry point called by grass_race / preview_render / preview_verify:
##   static func build(race: Node3D, spline) -> void
##
## Architecture:
##   * `dockyard_course.gd` builds the banked variable-width 3D RibbonTrack
##     (2,149.5 m lap, +2.2..+11.4 m elevation, Mega Cargo Ship "SS SLOPFREIGHT"
##     steel deck, Elevated Container-Catwalk split route & 14.5 m Bascule
##     Drawbridge shipping-canal chasm jump).
##   * `dockyard_world.gd` builds the realistic turquoise ocean harbor bay,
##     grounded concrete piers & timber wharves, Mega Cargo Ship hull/bridge &
##     container canyon, 4 STS Gantry Cranes, Bascule Drawbridge towers,
##     Harbor Warehouses, Wooden Drydock, "SHIPYARD CIRCUIT" Start Arch,
##     Striped Coastal Lighthouse, 360° coastal hills, distant suspension
##     bridge silhouette & sunlit cumulus clouds.
##   * `dockyard_life.gd` runs the weight-balanced Bascule Drawbridge jump
##     physics (60 Hz), animated moving gantry crane trolleys with swinging
##     containers, 4 cruising tugboats/barges, spinning ship radar + steam
##     plumes, sweeping lighthouse beacon beam, fluttering nautical signal
##     flags & startling coastal seagull flocks.

const DockyardWorld := preload("res://scripts/minigames/maps/dockyard/dockyard_world.gd")
const DockyardLife := preload("res://scripts/minigames/maps/dockyard/dockyard_life.gd")
const AmbientWorld := preload("res://scripts/minigames/scenery/ambient_world.gd")

const THEME_ID: String = "dockyard"
const HOLDER_NAME: String = "DockyardTheme"
const META_STATS: String = "dockyard_stats"
const META_DRAWS: String = "dockyard_draws"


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

	_apply_harbor_atmosphere(race)

	var holder := Node3D.new()
	holder.name = HOLDER_NAME
	race.add_child(holder)

	var world_ctx: Dictionary = DockyardWorld.build(holder, track)
	var life_stats: Dictionary = DockyardLife.build(holder, race, track, world_ctx)
	AmbientWorld.build_track(holder, track, THEME_ID)

	var world_stats: Dictionary = world_ctx.get("stats", {}) as Dictionary
	var total_draws: int = int(world_stats.get("draws", 0)) + int(life_stats.get("draws", 0))
	var stats: Dictionary = {
		"objects": int(world_stats.get("objects", 0)) + int(life_stats.get("objects", 0)),
		"draws": total_draws,
		"containers": int(world_stats.get("containers", 0)),
		"cranes": int(world_stats.get("cranes", 4)),
		"bollards": int(world_stats.get("bollards", 0)),
		"barriers": int(world_stats.get("barriers", 0)),
		"props": int(world_stats.get("props", 0)) + int(life_stats.get("props", 0)),
		"lap": float(world_stats.get("lap", float(track.total_length))),
		"elevation": float(world_stats.get("elevation", 11.4)),
	}
	race.set_meta(META_STATS, stats)
	race.set_meta(META_DRAWS, total_draws)
	print("SHIPYARD QUAY AAA: %d objects, %d draw nodes, %.1f m lap, %d containers, %d gantry cranes, %d bollards, %d barriers" % [
		int(stats["objects"]), total_draws, float(stats["lap"]),
		int(stats["containers"]), int(stats["cranes"]),
		int(stats["bollards"]), int(stats["barriers"])])


## Balanced sunny seaside harbor atmosphere: crisp azure sky, natural sky-blue
## fill (zero pitch-black shadows and zero blown-out white!), warm coastal sun,
## and light sea-air clarity so concrete reads as warm grey-tan and containers pop!
static func _apply_harbor_atmosphere(race: Node3D) -> void:
	var world_env := race.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env != null and world_env.environment != null:
		var env: Environment = world_env.environment.duplicate() as Environment
		env.background_mode = Environment.BG_SKY
		if env.sky == null:
			env.sky = Sky.new()
		else:
			env.sky = env.sky.duplicate() as Sky
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color("2484db")
		sky_mat.sky_horizon_color = Color("bee8fc")
		sky_mat.sky_curve = 0.20
		sky_mat.ground_bottom_color = Color("2c7ea6")
		sky_mat.ground_horizon_color = Color("8ed2ec")
		sky_mat.ground_curve = 0.16
		sky_mat.sun_angle_max = 32.0
		sky_mat.sun_curve = 0.10
		env.sky.sky_material = sky_mat
		# Balanced coastal fill so shadows are soft sky-blue without washing out surfaces
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("b6d8f2")
		env.ambient_light_energy = 0.50
		env.ambient_light_sky_contribution = 0.25
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.tonemap_exposure = 0.94
		env.adjustment_enabled = true
		env.adjustment_brightness = 1.00
		env.adjustment_contrast = 1.06
		env.adjustment_saturation = 1.14
		env.fog_enabled = true
		env.fog_light_color = Color("b8e2f5")
		env.fog_light_energy = 0.94
		env.fog_density = 0.00042
		env.fog_sun_scatter = 0.16
		env.fog_sky_affect = 0.10
		world_env.environment = env

	var sun := race.get_node_or_null("Sun") as DirectionalLight3D
	if sun == null:
		for child: Node in race.get_children():
			if child is DirectionalLight3D:
				sun = child as DirectionalLight3D
				break
	if sun != null:
		sun.light_color = Color("fff2d6")
		sun.light_energy = 1.12
		sun.shadow_opacity = 0.62
		sun.rotation_degrees = Vector3(-52.0, -36.0, 0.0)
