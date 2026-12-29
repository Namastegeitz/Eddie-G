class_name PlayerDriver
extends RefCounted
## Feeds a local player's controls into their racer: eases the stick, sets
## the handling (setting "handling": stiff | classic) and runs the driving
## assists (setting "assists", DriveAssist).

var slot := 0
var assist := DriveAssist.new()
var _steer := 0.0


func _init(p_slot: int) -> void:
	slot = p_slot


func drive(r: Racer, dt: float) -> void:
	steer_with(r, InputRouter.controls(slot), dt)


## The driving itself, from any set of controls (tests and benches make their own).
func steer_with(r: Racer, c: InputRouter.Controls, dt: float) -> void:
	r.stiff = String(Save.setting("handling")) == "stiff"
	r.assist = assist
	# Keys and touch buttons are all-or-nothing: ease them in (about 0.13 s
	# to full lock, quicker back to centre) so taps make small corrections.
	# Analogue sticks and tilt pass straight through.
	# Stiff handling: full lock in 0.09 s, back to centre in 0.05 s.
	var want := c.steer
	if want == 0.0 or absf(want) == 1.0:
		var rate_in := 11.0 if r.stiff else 7.5
		var rate_back := 20.0 if r.stiff else 12.0
		var rate := rate_in if (absf(want) > absf(_steer) and signf(want) == signf(_steer)) or _steer == 0.0 else rate_back
		_steer = move_toward(_steer, want, rate * dt)
	else:
		# Analogue (joystick, pad, tilt): a light filter takes out thumb
		# jitter without adding noticeable lag. Stiff: firmer round the
		# centre (small moves steer less, full lock is the same) and quicker.
		if r.stiff:
			want = signf(want) * pow(absf(want), 1.2)
		_steer = lerpf(_steer, want, 1.0 - exp(-(32.0 if r.stiff else 22.0) * dt))
	r.in_drift = c.drift
	# On the grid only a real press of GAS counts (auto-drive used to hold
	# it from the first second of the countdown, which always stalled).
	assist.level = String(Save.setting("assists"))
	assist.apply(r, _steer, c.gas if r.frozen else c.throttle, c.brake, dt)
	if assist.drop_drift:
		r.in_drift = false
	r.in_steer = assist.steer
	r.in_throttle = assist.throttle
	r.in_brake = assist.brake
	r.in_item = c.item
	r.in_look_back = c.look_back
	r.in_glide = c.glide
	r.in_wonder = c.wonder
	# Touch players (and anyone who asks in Settings) get the wings
	# automatically whenever they're airborne long enough.
	r.auto_glide = InputRouter.touch.active or bool(Save.setting("glide_auto"))
