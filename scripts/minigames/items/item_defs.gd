extends RefCounted
## Canonical item ability definitions and comeback-weighted loot table for
## Cart Slop GP Mystery Boxes.
##
## Intentionally contains NO immunity or invincibility power-ups — every
## ability creates pure high-speed chaos, counterplay, and dramatic comebacks
## so last place can always claw back into first regardless of vehicle tier.

const ID_ULTRA_BOOST: String = "ultra_boost"
const ID_SHOCKWAVE: String = "shockwave"
const ID_SLOP_TRAP: String = "slop_trap"
const ID_HOMING_ROCKET: String = "homing_rocket"
const ID_TRIPLE_TURBO: String = "triple_turbo"

const ALL_IDS: PackedStringArray = [
	"ultra_boost",
	"shockwave",
	"slop_trap",
	"homing_rocket",
	"triple_turbo",
]

const _DEFS: Dictionary = {
	"ultra_boost": {
		"id": "ultra_boost",
		"name": "ULTRA BOOST",
		"short_name": "ULTRA",
		"duration": 12.0,
		"charges": 1,
		"color": Color("00e5ff"),
		"accent": Color("ffd426"),
		"tagline": "12s HYPER OVERDRIVE!",
	},
	"shockwave": {
		"id": "shockwave",
		"name": "MEGA SHOCKWAVE",
		"short_name": "SHOCKWAVE",
		"radius": 26.0,
		"duration": 0.0,
		"charges": 1,
		"color": Color("ff38b8"),
		"accent": Color("ffe042"),
		"tagline": "BLAST EVERYONE NEAR YOU!",
	},
	"slop_trap": {
		"id": "slop_trap",
		"name": "SLOP TRAP",
		"short_name": "SLOP TRAP",
		"duration": 0.0,
		"charges": 2,
		"color": Color("76ff26"),
		"accent": Color("ff9e1b"),
		"tagline": "DROP HAZARD TRAPS!",
	},
	"homing_rocket": {
		"id": "homing_rocket",
		"name": "SLOP SEEKER",
		"short_name": "SEEKER",
		"duration": 0.0,
		"charges": 1,
		"color": Color("ff3b30"),
		"accent": Color("ffd426"),
		"tagline": "LOCKS ONTO RIVAL AHEAD!",
	},
	"triple_turbo": {
		"id": "triple_turbo",
		"name": "TRIPLE TURBO",
		"short_name": "3x TURBO",
		"duration": 1.6,
		"charges": 3,
		"color": Color("ff8c1a"),
		"accent": Color("fff266"),
		"tagline": "3x INSTANT NITRO BURSTS!",
	},
}


## Returns the canonical definition dictionary for `item_id`, or an empty
## dictionary if `item_id` is unknown.
static func get_def(item_id: String) -> Dictionary:
	if _DEFS.has(item_id):
		return _DEFS[item_id] as Dictionary
	return {}


## Rolls an item weighted heavily toward comeback power for racers in the back
## or trailing far behind the leader.
static func roll_item_for(place: int, field_size: int,
		gap_behind_leader_m: float, rng: RandomNumberGenerator) -> String:
	var rank_t: float = clampf(
		float(place - 1) / float(maxi(field_size - 1, 1)), 0.0, 1.0)
	var comeback_t: float = clampf(
		maxf(rank_t, gap_behind_leader_m / 180.0), 0.0, 1.0)

	var weights: Dictionary
	if comeback_t < 0.15:
		# 1st place: defensive traps and light speed bursts, never Ultra Boost.
		weights = {
			ID_SLOP_TRAP: 48,
			ID_TRIPLE_TURBO: 36,
			ID_SHOCKWAVE: 14,
			ID_HOMING_ROCKET: 2,
			ID_ULTRA_BOOST: 0,
		}
	elif comeback_t < 0.45:
		# 2nd - 3rd place: tactical skirmish mix with rare Ultra Boost.
		weights = {
			ID_SLOP_TRAP: 24,
			ID_TRIPLE_TURBO: 28,
			ID_HOMING_ROCKET: 24,
			ID_SHOCKWAVE: 18,
			ID_ULTRA_BOOST: 6,
		}
	elif comeback_t < 0.75:
		# Mid-back pack: heavy offensive & catch-up firepower.
		weights = {
			ID_ULTRA_BOOST: 30,
			ID_HOMING_ROCKET: 26,
			ID_SHOCKWAVE: 24,
			ID_TRIPLE_TURBO: 14,
			ID_SLOP_TRAP: 6,
		}
	else:
		# Last / far behind: massive chance for 12s ULTRA SPEED comeback!
		weights = {
			ID_ULTRA_BOOST: 62,
			ID_HOMING_ROCKET: 18,
			ID_SHOCKWAVE: 16,
			ID_TRIPLE_TURBO: 4,
			ID_SLOP_TRAP: 0,
		}

	var total: int = 0
	for id: String in ALL_IDS:
		total += int(weights.get(id, 0))
	if total <= 0:
		return ID_TRIPLE_TURBO

	var roller: RandomNumberGenerator = rng
	if roller == null:
		roller = RandomNumberGenerator.new()
		roller.randomize()

	var roll: int = roller.randi_range(0, total - 1)
	var acc: int = 0
	for id: String in ALL_IDS:
		acc += int(weights.get(id, 0))
		if roll < acc:
			return id
	return ID_ULTRA_BOOST


## Target top speed during the 12-second ULTRA BOOST overdrive.
## Guarantees at least 52.0 m/s (~187 km/h) so even a Shopping Cart can rocket
## past Pro Racers from dead last.
static func ultra_boost_target_speed(base_max_speed: float) -> float:
	return maxf(base_max_speed * 1.68, 52.0)
