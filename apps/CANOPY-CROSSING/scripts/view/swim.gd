class_name Swim
extends RefCounted
## Crocodiles and caimans in the water (remote switch "croc_swim"). Looks
## only: the sim still decides when a caiman's back carries you and when a
## lurking crocodile bites, to the same hundredth of a second. This works
## out how deep each one sits at every moment, so both views let it sink
## slowly and rise slowly, with its eyes and nostrils the last to go under
## and the first to come up, the way real crocodilians do (see
## docs/research/animal-motion/crocodilians.md).
##
## The rule a player can read: while a caiman's back is out of the water it
## carries you; when only its eyes and nostrils show, it doesn't. It sinks
## to its eyes during the warning (you ride it down a little), then goes
## under, comes back up to its eyes before it's solid again, and lifts its
## back out just after.
##
## Depth: 0 riding high, AWASH only the eyes, nostrils and top of the head
## out, 1 gone. Below 0, a lurking crocodile lunging up out of the water.

const AWASH := 0.42          # depth where only eyes, nostrils and the top of the head show
const SINK_UNDER := 0.6      # seconds from awash to gone, once the dive starts
const RISE_UNDER := 0.65     # seconds from gone back up to awash, before it carries you again
const RISE_UP := 0.5         # seconds from awash to riding high, once it carries you
const EYES_FIRST := 0.6      # a lurking crocodile's eyes and nostrils come up this long before it lunges
const LUNGE := 0.22          # seconds to burst up out of the water
const SINK_AFTER := 0.9      # its slow sink back down after it snaps
const LURK_AWASH := 0.5      # how much of a lurker shows before it lunges (eyes and brow)


static func on() -> bool:
	return RemoteConfig.enabled("croc_swim")


## A slow start and a slow finish (the ease of a body sinking or rising).
static func soft(x: float) -> float:
	var k := clampf(x, 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


## How deep a diving caiman's back is at lane time `lt` (0..1, see above).
static func back_depth(e: Ent, lt: float) -> float:
	if e.dive_period <= 0.0:
		return 0.0
	return depth_at(fposmod(lt + e.dive_phase, e.dive_period), e.dive_warn, e.dive_under)


## The same from the time into its dive cycle (u, seconds): warning, under, up.
static func depth_at(u: float, warn: float, under: float) -> float:
	if u < warn:
		# still carrying you: it settles lower and lower until only its eyes show
		return AWASH * soft(u / maxf(0.01, warn))
	u -= warn
	if u < under:
		var sink := minf(SINK_UNDER, under * 0.4)
		var rise := minf(RISE_UNDER, under * 0.4)
		if u < sink:
			return lerpf(AWASH, 1.0, soft(u / sink))
		if u > under - rise:
			return lerpf(1.0, AWASH, soft((u - (under - rise)) / rise))
		return 1.0
	u -= under
	if u < RISE_UP:
		return AWASH * (1.0 - soft(u / RISE_UP))
	return 0.0


## How fast it is going down (+) or up (-), per second, for ripples and bubbles.
static func back_change(e: Ent, lt: float) -> float:
	return (back_depth(e, lt + 0.05) - back_depth(e, lt - 0.05)) * 10.0


## A lurking crocodile (a "surfacer" predator) at time `t`: depth (below 0
## when it lunges out), jaw 0 shut .. 1 wide, pitch 0 level .. 1 nose up,
## and whether any of it shows. The bite itself is the sim's "active" window:
## it never shows less of itself than that.
static func lurker(p: Dictionary, t: float) -> Dictionary:
	var out := {"depth": 1.0, "jaw": 0.0, "pitch": 0.0, "show": false, "rising": 0.0}
	if t < float(p.get("distracted_until", -1.0)):
		return out
	var period := float(p.get("period", 6.0))
	var warn := float(p.get("warn", 1.0))
	var act := float(p.get("active", 1.0))
	var u := fposmod(t + float(p.get("phase", 0.0)) + float(p.get("shift", 0.0)), period)
	return lurker_at(u, warn, act, period)


static func lurker_at(u: float, warn: float, act: float, period: float) -> Dictionary:
	var out := {"depth": 1.0, "jaw": 0.0, "pitch": 0.0, "show": false, "rising": 0.0}
	if u < warn:
		# ripples first, then its eyes and nostrils slide up
		var up := warn - minf(EYES_FIRST, warn * 0.6)
		if u >= up:
			var k := soft((u - up) / maxf(0.01, warn - up))
			out.depth = lerpf(1.0, LURK_AWASH, k)
			out.rising = k
	elif u < warn + act:
		var a := u - warn
		# bursts up, nose high, jaws wide; snaps shut; then starts to settle
		var burst := soft(a / LUNGE)
		var settle := soft((a - act * 0.6) / maxf(0.01, act * 0.4))
		out.depth = lerpf(LURK_AWASH, -0.25, burst) + settle * 0.55
		out.pitch = burst * (1.0 - settle * 0.6)
		var open := soft((a - 0.05) / 0.25)
		var snap := soft((a - act * 0.5) / 0.08)
		out.jaw = open * (1.0 - snap)
		out.rising = 1.0
	else:
		# a slow sink back down, eyes last
		var s := u - warn - act
		if s < SINK_AFTER:
			var k2 := soft(s / SINK_AFTER)
			out.depth = lerpf(0.3, 1.0, k2)
			out.pitch = 0.4 * (1.0 - k2)
	out.show = float(out.depth) < 0.985
	return out


## How far a caiman's back sits below its floating height at `depth`
## (metres in 3D): a quarter of its length takes all of it under.
static func back_y(depth: float, length: float) -> float:
	return -depth * 0.25 * length


## Where a lurking crocodile's head pivot (its eyes) sits in 3D, and its
## nose-up tilt (degrees), for a pose from lurker().
static func lurk_head_y(depth: float) -> float:
	return -0.09 + (LURK_AWASH - depth) * 0.76


static func lurk_pitch(pose: Dictionary) -> float:
	return lerpf(2.0, 32.0, float(pose.get("pitch", 0.0)))


## A tail beat for a crocodile that isn't travelling (a lurker, or a caiman
## idling): cycles of its swimming wave at time t, slow and a little uneven.
static func idle_cycles(t: float, seed := 0.0) -> float:
	return t * 0.55 + 0.12 * sin(t * 0.7 + seed) + seed
