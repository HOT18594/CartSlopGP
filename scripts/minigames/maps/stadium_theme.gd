extends RefCounted
## STADIUM CIRCUIT: AAA bright sunny championship mega-stadium race circuit.
##
## Entry point called by grass_race once per race:
##   static func build(race: Node3D, spline) -> void
##
## Architecture:
##   * `stadium_course.gd` builds the banked variable-width 3D RibbonTrack
##     (~2,107 m lap, 0..15 m elevation, +18.6 m Skywalk Jump split route,
##     terracotta rallycross infield sector, and watertight barrier colliders).
##   * `stadium_arena.gd` builds the enclosed 360° two-tier mega-stadium bowl,
##     glowing LED ribbon board, exposed roof trusses, VIP press boxes,
##     4 floodlight towers, 2 Mega-Jumbotrons, Pit Complex, Start/Finish Arch,
##     translucent cyan energy-barrier walls, viaduct piers & sunlit clouds.
##   * `stadium_life.gd` brings the stadium alive with wind-swaying 3D infield
##     grass, startling stadium birds, cheering crowds with a rolling Mexican
##     stadium wave, confetti cannons, synced LED pace pods, volumetric corner
##     spotlights, autonomous broadcast drones, chicane energy gates, roof
##     pennants, and celebratory spark fountains.

const StadiumArena := preload("res://scripts/minigames/maps/stadium/stadium_arena.gd")
const StadiumLife := preload("res://scripts/minigames/maps/stadium/stadium_life.gd")
const AmbientWorld := preload("res://scripts/minigames/scenery/ambient_world.gd")

const THEME_ID: String = "stadium"
const HOLDER_NAME: String = "StadiumDressing"
const META_STATS: String = "stadium_dressing_stats"


## Builds the full AAA Stadium Circuit arena and live atmosphere under `race`.
static func build(race: Node3D, spline) -> void:
	if race == null:
		push_warning("StadiumTheme: build() needs the race root.")
		return
	if spline == null:
		push_warning("StadiumTheme: build() needs the race spline; nothing was dressed.")
		return
	if race.has_node(HOLDER_NAME):
		return
	var track: RefCounted = spline as RefCounted
	if track == null:
		push_warning("StadiumTheme: the spline is not a RefCounted; nothing was dressed.")
		return

	var meadow_ground: Node3D = race.get_node_or_null("MeadowGround") as Node3D
	if meadow_ground != null:
		meadow_ground.visible = false

	_apply_arena_atmosphere(race)

	var holder := Node3D.new()
	holder.name = HOLDER_NAME
	race.add_child(holder)

	var arena_ctx: Dictionary = StadiumArena.build(holder, track)
	var life: Node3D = StadiumLife.build(holder, race, track, arena_ctx)
	AmbientWorld.build_track(holder, track, THEME_ID)

	var stats: Dictionary = arena_ctx.get("stats", {}) as Dictionary
	# The arena only knows its own nodes; StadiumLife and AmbientWorld parent the
	# live layer (wind grass, birds, crowd, drones, gates, horizon) to the same
	# holder, so fold that layer into the totals instead of quoting the arena
	# alone. Draws are measured over the finished dressing, lighting included.
	stats["objects"] = int(stats.get("objects", 0)) + _count_objects(life)
	stats["draws"] = _count_draws(holder)
	print("STADIUM CIRCUIT: %d objects, %d draw nodes, %d barrier segs, %d stands, %d garages, %d lights, %d flags, %.1f m lap, %.1f m elevation" % [
		int(stats.get("objects", 0)), int(stats.get("draws", 0)),
		int(stats.get("barriers", 0)), int(stats.get("stands", 0)),
		int(stats.get("pit", 0)), int(stats.get("lights", 0)),
		int(stats.get("flags", 0)),
		float(stats.get("lap", 0.0)),
		float(stats.get("elevation", 0.0))])
	race.set_meta(META_STATS, stats)


## Draw nodes under `root`: one per MeshInstance3D / MultiMeshInstance3D, the
## same accounting dockyard_world.gd uses for its draw budget.
static func _count_draws(root: Node) -> int:
	var count: int = 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D or cur is MultiMeshInstance3D:
			count += 1
		for child: Node in cur.get_children():
			stack.append(child)
	return count


## Content nodes the live layer added: one per mesh, MultiMesh, particle emitter,
## light or 3D label, which is the granularity the arena counts its own props at.
static func _count_objects(root: Node) -> int:
	if root == null:
		return 0
	var count: int = 0
	var stack: Array[Node] = []
	for child: Node in root.get_children():
		stack.append(child)
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D or cur is MultiMeshInstance3D \
				or cur is GPUParticles3D or cur is Light3D or cur is Label3D:
			count += 1
		for child: Node in cur.get_children():
			stack.append(child)
	return count


## Bright sunny championship festival day grade: vivid azure sky, crisp warm
## sun, and light sunlit sky haze so the entire stadium bowl sparkles.
static func _apply_arena_atmosphere(race: Node3D) -> void:
	var world_env := race.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env != null and world_env.environment != null:
		var env: Environment = world_env.environment.duplicate() as Environment
		env.fog_enabled = true
		env.fog_light_color = Color("cde9f8")
		env.fog_density = 0.00065
		env.fog_sky_affect = 0.14
		if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
			var sky: ProceduralSkyMaterial = env.sky.sky_material as ProceduralSkyMaterial
			sky.sky_top_color = Color("1f84e0")
			sky.sky_horizon_color = Color("b8e6ff")
			sky.ground_horizon_color = Color("86cf72")
			sky.ground_bottom_color = Color("3a7838")
		world_env.environment = env
	var sun := race.get_node_or_null("Sun") as DirectionalLight3D
	if sun != null:
		sun.light_color = Color("fff6e0")
		sun.light_energy = 1.28
