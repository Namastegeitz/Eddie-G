class_name PlayerLimbs
extends RefCounted
## Your animal's legs and arms on each hop (remote switch "animal_legs").
##
## A built animal (Player3D) tags the vertices of each limb in its mesh (the
## second UV channel: 1 left front, 2 right front, 3 left hind, 4 right hind,
## 5 a snake's coils). The coat shader and the outline shader both move each
## tagged limb about its pivot by the pose set here once a frame, so the limbs
## cost no extra draw calls and the outline follows them.
##
## One hop style per kind of animal, from docs/research/animal-motion (a tile
## hop lasts about a quarter of a second, too short for a real walk, so each
## style packs one real move into it):
##   trot2      hoofed animals, bears, monkeys: one trotting stride, diagonal pairs
##   bound      cats: hind legs push, front legs reach and land first
##   halfbound  otters, capybaras, gliders: a bound with the front pair a beat apart
##   vault      chimpanzees, gorillas: knuckles plant, the legs swing through
##   walk2      walking birds, pangolins: two steps, left then right
##   hop2       hopping birds: both feet tuck, the second lands 15% after the first
##   kangaroo   tree kangaroo: both feet push together, then swing forward
##   slow       sloth, slow loris: one limb a hop, in a diagonal order
##   frog       frogs: hands sweep back at take-off, reach forward and land first
##   creep      chameleon: sprawled legs in diagonal pairs, slow and rocking
##   slither    snakes: a wave runs up the coils
## Between hops a quick turn shuffles the feet (turning moves legs).

const SLOTS := ["LF", "RF", "LH", "RH", "spine"]


static func on() -> bool:
	return RemoteConfig.enabled("animal_legs")


## The hop style for an animal: content/walk.json "player" (by id, then by
## its body kind).
static func style_for(animal_id: String, look: Dictionary) -> String:
	var pl: Dictionary = Content.walk.get("player", {})
	var by_id: Dictionary = pl.get("animals", {})
	if by_id.has(animal_id):
		return String(by_id[animal_id])
	return String(pl.get("bases", {}).get(String(look.get("base", "mammal")), "trot2"))


static func _soft(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


## A bump from 0 up to 1 and back to 0 as `x` goes from `a` to `b`.
static func _bump(x: float, a: float, b: float) -> float:
	if x <= a or x >= b:
		return 0.0
	return sin(PI * (x - a) / (b - a))


## Each limb's pose, slot by slot (SLOTS): Vector4(swing forward, roll out,
## sweep about the vertical, lift). `k` is how far through a hop it is (0
## take-off .. 1 landing; below 0 between hops). `hops` counts hops (a slow
## climber moves the next limb, a hopping bird leads with the other foot),
## `turn` how fast it turns (radians a second), `t` the clock.
static func pose(style: String, k: float, hops: int, turn: float, t: float) -> Array[Vector4]:
	var out: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
	var st: Dictionary = Content.walk.get("player", {}).get("styles", {}).get(style, {})
	var af := float(st.get("front", 0.5))
	var ah := float(st.get("hind", 0.5))
	var lf := float(st.get("lift", 0.03))
	if k < 0.0:
		if style == "slither":
			# a slow sway while it waits
			out[4] = Vector4(t * 1.6, 0.0, 0.012, 0.0)
			return out
		var shuffle := clampf((absf(turn) - 1.0) / 6.0, 0.0, 1.0)
		if shuffle > 0.0:
			# turning on the spot: little alternating steps
			var a := sin(t * 20.0) * 0.3 * shuffle
			if style == "creep":
				out[0] = Vector4(0.0, 0.0, -a, 0.0)
				out[3] = Vector4(0.0, 0.0, -a, 0.0)
				out[1] = Vector4(0.0, 0.0, a, 0.0)
				out[2] = Vector4(0.0, 0.0, a, 0.0)
			else:
				out[2] = Vector4(a, 0.0, 0.0, maxf(0.0, a) * 0.1)
				out[3] = Vector4(-a, 0.0, 0.0, maxf(0.0, -a) * 0.1)
				out[0] = Vector4(-a * 0.6, 0.0, 0.0, 0.0)
				out[1] = Vector4(a * 0.6, 0.0, 0.0, 0.0)
		return out
	k = clampf(k, 0.0, 1.0)
	match style:
		"trot2":
			# one trotting stride a hop: left front with right hind, then the other pair
			var s := sin(TAU * k)
			var up := maxf(0.0, cos(TAU * k)) * _bump(k, 0.0, 1.0)
			var dn := maxf(0.0, -cos(TAU * k)) * _bump(k, 0.0, 1.0)
			out[0] = Vector4(af * s, 0.0, 0.0, lf * up)
			out[3] = Vector4(ah * s, 0.0, 0.0, lf * up)
			out[1] = Vector4(-af * s, 0.0, 0.0, lf * dn)
			out[2] = Vector4(-ah * s, 0.0, 0.0, lf * dn)
		"walk2":
			# two steps, left foot then right; arms (a pangolin's) held up
			var s2 := sin(TAU * k)
			out[2] = Vector4(ah * s2, 0.0, 0.0, lf * maxf(0.0, s2))
			out[3] = Vector4(-ah * s2, 0.0, 0.0, lf * maxf(0.0, -s2))
			var hold := af * _bump(k, 0.0, 1.0)
			out[0] = Vector4(hold, 0.0, 0.0, 0.0)
			out[1] = Vector4(hold, 0.0, 0.0, 0.0)
		"hop2":
			# both feet tuck up; the second one lands a beat after the first,
			# and the leading foot changes each hop
			var lead := _bump(k, 0.0, 1.0)
			var lag := _bump(k, 0.0, 1.15) if k < 1.0 else 0.0
			var a1 := Vector4(ah * lead, 0.0, 0.0, lf * lead)
			var a2 := Vector4(ah * lag, 0.0, 0.0, lf * lag)
			out[2] = a1 if hops % 2 == 0 else a2
			out[3] = a2 if hops % 2 == 0 else a1
		"bound", "halfbound":
			# hind legs kick back at take-off and tuck forward in the air; the
			# front legs reach out and land first (a half-bound: a beat apart)
			var gap := 0.1 if style == "halfbound" else 0.0
			var hind := -0.8 * _bump(k, 0.0, 0.3) + 0.7 * _bump(k, 0.25, 1.0)
			out[2] = Vector4(ah * hind, 0.0, 0.0, lf * maxf(0.0, hind))
			out[3] = Vector4(ah * hind, 0.0, 0.0, lf * maxf(0.0, hind))
			var f1 := _bump(k, 0.05, 0.88)
			var f2 := _bump(k, 0.05 + gap, 0.88 + gap * 0.5) if k < 1.0 else 0.0
			out[0] = Vector4(af * f1, 0.0, 0.0, lf * f1)
			out[1] = Vector4(af * f2, 0.0, 0.0, lf * f2)
		"vault":
			# knuckles reach and plant, the body swings through between the
			# arms, the feet land in front of them
			var arm := sin(PI * k) * (1.0 - 1.6 * k)
			var leg := sin(PI * pow(k, 1.6))
			out[0] = Vector4(af * arm, 0.0, 0.0, lf * maxf(0.0, arm))
			out[1] = Vector4(af * arm, 0.0, 0.0, lf * maxf(0.0, arm))
			out[2] = Vector4(ah * leg, 0.0, 0.0, lf * leg)
			out[3] = Vector4(ah * leg, 0.0, 0.0, lf * leg)
		"kangaroo":
			# both feet push together, then swing forward to land; hands tucked
			var hk := -0.7 * _bump(k, 0.0, 0.25) + _bump(k, 0.25, 1.0)
			out[2] = Vector4(ah * hk, 0.0, 0.0, lf * maxf(0.0, hk))
			out[3] = Vector4(ah * hk, 0.0, 0.0, lf * maxf(0.0, hk))
			var tuck := af * _bump(k, 0.0, 1.0)
			out[0] = Vector4(tuck, 0.0, 0.0, 0.0)
			out[1] = Vector4(tuck, 0.0, 0.0, 0.0)
		"slow":
			# one limb a hop, in a diagonal order: left front, right hind,
			# right front, left hind
			var which: int = [0, 3, 1, 2][hops % 4]
			var b := _bump(k, 0.0, 1.0)
			out[which] = Vector4((af if which < 2 else ah) * b, 0.0, 0.0, lf * b)
		"frog":
			# hands sweep back as it pushes off, then reach forward to land first
			var hand := -0.6 * _bump(k, 0.0, 0.3) + _bump(k, 0.35, 1.0)
			out[0] = Vector4(af * hand, 0.0, 0.0, lf * maxf(0.0, hand))
			out[1] = Vector4(af * hand, 0.0, 0.0, lf * maxf(0.0, hand))
		"creep":
			# sprawled legs sweep forward in diagonal pairs and lift a little
			var s3 := sin(TAU * k)
			var up3 := maxf(0.0, cos(TAU * k)) * _bump(k, 0.0, 1.0)
			var dn3 := maxf(0.0, -cos(TAU * k)) * _bump(k, 0.0, 1.0)
			# left legs sweep forward with a turn one way, right legs the other
			out[0] = Vector4(0.0, -lf * 6.0 * up3, -af * s3, 0.0)
			out[3] = Vector4(0.0, lf * 6.0 * up3, ah * s3, 0.0)
			out[1] = Vector4(0.0, lf * 6.0 * dn3, af * s3, 0.0)
			out[2] = Vector4(0.0, -lf * 6.0 * dn3, -ah * s3, 0.0)
		"slither":
			# half a wave runs up the coils each hop
			out[4] = Vector4(t * 1.6 + PI * k, 0.0, 0.012 + af * _bump(k, 0.0, 1.0), 0.0)
	return out


## Lifts each limb just enough that its lowest points (`contacts`, per
## slot, at rest) never go below the ground, nor below where they rest: a
## foot that sits ahead of its hip would otherwise dip as it swings back.
static func grounded(pose: Array[Vector4], pivots: Array[Vector4], contacts: Array) -> Array[Vector4]:
	for i in mini(4, contacts.size()):
		var pts: PackedVector3Array = contacts[i]
		if pts.is_empty():
			continue
		var need := 0.0
		for c in pts:
			var q := move(c, pivots[i], pose[i])
			need = maxf(need, minf(c.y, 0.0) - q.y)
		pose[i].w += need
	return pose


## Where the shader puts a point of a tagged limb (the same sums as
## limb_move() in SHADER), so tests can check a limb without a GPU.
static func move(p: Vector3, pivot: Vector4, q: Vector4) -> Vector3:
	if pivot.w > 0.5:
		var up := smoothstep(pivot.y, pivot.y + 0.3, p.y)
		return p + Vector3(q.z * up * sin(q.x - p.y * 14.0), 0.0, q.z * 0.5 * up * cos(q.x - p.y * 14.0))
	var b := Basis(Vector3.UP, q.z) * Basis(Vector3.BACK, q.y) * Basis(Vector3.RIGHT, q.x)
	var pv := Vector3(pivot.x, pivot.y, pivot.z)
	return pv + b * (p - pv) + Vector3(0.0, q.w, 0.0)


## The GLSL both of Player3D's shaders include (uniforms limbs, limb_pivot,
## limb_pose; call limb_move(VERTEX, NORMAL, UV2.x) in vertex()).
const SHADER := """
uniform bool limbs = false;
uniform vec4 limb_pivot[5];
uniform vec4 limb_pose[5];
void limb_move(inout vec3 P, inout vec3 N, float tag) {
	int id = int(tag + 0.5) - 1;
	if (!limbs || id < 0 || id > 4) { return; }
	vec4 pv = limb_pivot[id];
	vec4 q = limb_pose[id];
	if (pv.w > 0.5) {
		// a snake's coils sway in a wave that runs up its body
		float up = smoothstep(pv.y, pv.y + 0.3, P.y);
		P.x += q.z * up * sin(q.x - P.y * 14.0);
		P.z += q.z * 0.5 * up * cos(q.x - P.y * 14.0);
		return;
	}
	float cx = cos(q.x); float sx = sin(q.x);
	float cz = cos(q.y); float sz = sin(q.y);
	float cy = cos(q.z); float sy = sin(q.z);
	mat3 rx = mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cx, sx), vec3(0.0, -sx, cx));
	mat3 rz = mat3(vec3(cz, sz, 0.0), vec3(-sz, cz, 0.0), vec3(0.0, 0.0, 1.0));
	mat3 ry = mat3(vec3(cy, 0.0, -sy), vec3(0.0, 1.0, 0.0), vec3(sy, 0.0, cy));
	mat3 m = ry * rz * rx;
	P = pv.xyz + m * (P - pv.xyz) + vec3(0.0, q.w, 0.0);
	N = m * N;
}
"""
