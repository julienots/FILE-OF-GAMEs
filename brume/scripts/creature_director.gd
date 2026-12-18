class_name CreatureDirector
extends Node3D
## Decides where the deep things hunt (danger zones), spawns/despawns sharks and the giant squid
## around the player's boat, and relays their attacks to main.gd.

signal boat_hit(damage: float, source: String)
signal creature_killed(kind: String)
signal creature_seen(kind: String)
signal squid_repelled
signal grip_changed(on: bool)

const MAX_SHARKS := 4
const SHARK_ZONES := ["dents", "recif", "phoque", "corbeaux", "guet"]
const LIGHT_SAFE_R := 330.0 # a lit lighthouse keeps the hunters away within this radius
const PORT_SAFE_R := 380.0
const SQUID_COOLDOWN := 150.0

var boat: Boat
var world: Node3D
var weather: Node
var sharks: Array = []
var squid: Node3D
var enabled := true
var _think := 0.0
var _squid_cool := 40.0 # first possible appearance
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 7741

# ------------------------------------------------------------------ zones (pure, testable)
static func lit_lighthouse_near(p: Vector2, lit: Array, lh_pos: Dictionary, r: float) -> bool:
	for id in lit:
		if lh_pos.has(id) and (lh_pos[id] as Vector2).distance_to(p) < r:
			return true
	return false

static func near_port(p: Vector2) -> bool:
	var v: Dictionary = Terrain.island_by_id("vesper")
	return (v["pos"] as Vector2).distance_to(p) < float(v["r"]) + PORT_SAFE_R

## Distance to the nearest island shore (negative inside an island's radius).
static func shore_dist(p: Vector2) -> float:
	var best := 1e9
	for isl in Terrain.ISLANDS:
		best = minf(best, (isl["pos"] as Vector2).distance_to(p) - float(isl["r"]))
	return best

## 0..1: how likely sharks roam here.
static func shark_danger(p: Vector2, brume: float, night: float, lit: Array, lh_pos: Dictionary) -> float:
	if near_port(p) or lit_lighthouse_near(p, lit, lh_pos, LIGHT_SAFE_R * 0.6):
		return 0.0
	var reef := 0.0
	for id in SHARK_ZONES:
		var isl: Dictionary = Terrain.island_by_id(id)
		if isl.is_empty():
			continue
		var d := (isl["pos"] as Vector2).distance_to(p) - float(isl["r"])
		reef = maxf(reef, 1.0 - smoothstep(60.0, 320.0, d))
	return clampf(reef * 0.8 + brume * 0.45 + night * 0.25, 0.0, 1.0)

## 0..1: how hungry the Mère-Encre is here (deep water, far from light, night/brume/storm, the Œil).
static func squid_danger(p: Vector2, brume: float, night: float, storm: float, lit: Array, lh_pos: Dictionary, oeil_lit: bool) -> float:
	if near_port(p) or lit_lighthouse_near(p, lit, lh_pos, LIGHT_SAFE_R):
		return 0.0
	var deep := smoothstep(140.0, 300.0, shore_dist(p))
	var oeil := 0.0
	if not oeil_lit:
		# she guards the Œil: always awake around it until it burns again
		oeil = 1.0 - smoothstep(180.0, 520.0, p.length())
	var mood := clampf(brume * 0.7 + night * 0.6 + storm * 0.5, 0.0, 1.0)
	if oeil_lit:
		mood *= 0.5
	return clampf(maxf(deep * mood, oeil * 0.9), 0.0, 1.0)

func _lh_positions() -> Dictionary:
	var d := {}
	if world:
		for id in world.lighthouses:
			var p: Vector3 = world.lighthouses[id].global_position
			d[id] = Vector2(p.x, p.z)
	return d

func _env() -> Array:
	var brume: float = weather.get("brume") if weather else 0.0
	var night: float = weather.night_amount() if weather and weather.has_method("night_amount") else 0.0
	var storm: float = weather.get("storm") if weather else 0.0
	return [brume, night, storm]

## Safe from hunters (used by creatures to give up).
func is_safe(p: Vector2) -> bool:
	return near_port(p) or lit_lighthouse_near(p, Game.state["lit"], _lh_positions(), LIGHT_SAFE_R)

# ------------------------------------------------------------------ spawning
func _process(delta: float) -> void:
	if boat == null:
		return
	var dt := clampf(delta, 0.0, 0.1)
	_squid_cool = maxf(_squid_cool - dt, 0.0)
	_think -= dt
	if _think > 0.0:
		return
	_think = 1.0
	var bp := Vector2(boat.global_position.x, boat.global_position.z)
	# despawn far creatures
	for s in sharks.duplicate():
		if not is_instance_valid(s) or s.is_queued_for_deletion():
			sharks.erase(s)
			continue
		var sp := Vector2(s.global_position.x, s.global_position.z)
		if sp.distance_to(bp) > 260.0 or s.done:
			sharks.erase(s)
			s.queue_free()
	if squid and (not is_instance_valid(squid) or squid.done):
		if is_instance_valid(squid):
			squid.queue_free()
		squid = null
		_squid_cool = SQUID_COOLDOWN
		grip_changed.emit(false)
	if not enabled:
		return
	var e := _env()
	var lit: Array = Game.state["lit"]
	var lhp := _lh_positions()
	var sd := shark_danger(bp, e[0], e[1], lit, lhp)
	var want := int(round(sd * MAX_SHARKS))
	if sharks.size() < want and _rng.randf() < 0.35:
		_spawn_shark(bp)
	if squid == null and _squid_cool <= 0.0:
		var qd := squid_danger(bp, e[0], e[1], e[2], lit, lhp, bool(Game.state["oeil_lit"]))
		# a few seconds of exposure in her waters and she comes (≈ every 20-60 s at full danger)
		if qd > 0.25 and _rng.randf() < qd * 0.05:
			spawn_squid()

func _spawn_shark(bp: Vector2) -> void:
	for _try in 8:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(80.0, 150.0)
		var p := bp + Vector2(cos(a), sin(a)) * r
		if Terrain.height(p.x, p.y) > -6.0:
			continue
		var s := Shark.new()
		s.director = self
		s.boat = boat
		add_child(s)
		s.spawn(Vector3(p.x, 0, p.y), _rng.randi())
		sharks.append(s)
		return

func spawn_squid() -> void:
	if squid != null:
		return
	var bp := boat.global_position
	var back := -boat.forward()
	var p := bp + back * 60.0
	squid = GiantSquid.new()
	squid.director = self
	squid.boat = boat
	add_child(squid)
	squid.spawn(Vector3(p.x, 0, p.z))

## Everything alive that a weapon can target.
func targets() -> Array:
	var out: Array = []
	for s in sharks:
		if is_instance_valid(s) and s.targetable():
			out.append(s)
	if squid and is_instance_valid(squid) and squid.targetable():
		out.append(squid)
	return out

## Flare: scares every shark within 90 m and makes the squid let go.
func flare(at: Vector3) -> void:
	for s in sharks:
		if is_instance_valid(s) and s.global_position.distance_to(at) < 90.0:
			s.scare(20.0)
	if squid and is_instance_valid(squid) and squid.global_position.distance_to(at) < 120.0:
		squid.scare(8.0)

func clear_all() -> void:
	for s in sharks:
		if is_instance_valid(s):
			s.queue_free()
	sharks.clear()
	if squid and is_instance_valid(squid):
		squid.queue_free()
	squid = null
	_squid_cool = SQUID_COOLDOWN * 0.5
	grip_changed.emit(false)

func any_hunting() -> bool:
	for s in sharks:
		if is_instance_valid(s) and s.hunting():
			return true
	return squid != null and is_instance_valid(squid) and squid.hunting()
