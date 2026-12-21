# Moment spec format

One JSON file per cinematic moment: what a power-up's interaction looks,
sounds and feels like. Written by the Moment Maker into
`quarantine/moments/`, checked by `check_moment.py`, scored by the Critic,
approved by Eddie, filed by the Librarian into `moments/`, then built into the
game behind its remote switch.

```json
{
  "id": "otter_patrol",
  "powerup": "otter_patrol",
  "ally": {"name": "Giant otter family", "kind": "otter", "count": 4},
  "chases": ["black_caiman", "caiman"],
  "maps": ["amazon", "yasuni"],
  "evidence": "documented",
  "pairing_source": "https://...",
  "caption": "Giant otters work as a team to chase caimans away.",
  "caption_source": "https://...",
  "effect": {"kind": "clear_lanes", "rows": 3, "seconds": 6.0},
  "identity": {"shape": "wave", "icon": "otter", "sound": "otter_whistle"},
  "cooldown_s": 12, "grace_s": 0.5, "skippable": true, "input_buffered": true,
  "full": {
    "duration_s": 1.2,
    "time_curve": [[0.0, 1.0], [0.1, 0.25], [0.3, 0.18], [1.0, 0.18], [1.2, 1.0]],
    "freeze_s": 0.0,
    "camera": {"move": "swing", "swing_deg": 30, "fov_punch_deg": 5, "roll_deg": 0, "shake": "rotation", "letterbox": true},
    "flashes": [],
    "haptics_ms": [15, 15],
    "particles": {"kind": "splash", "max": 40},
    "sound": ["music duck + low-pass", "otter whistles", "splash", "whoosh back"],
    "beats": [
      {"t": 0.0, "what": "sting: three rising otter whistles; music ducks"},
      {"t": 0.15, "what": "heads pop up along the river, left to right"},
      {"t": 0.5, "what": "the family surges at the caiman in a V; spray"},
      {"t": 0.8, "what": "the caiman sinks and glides away downstream"},
      {"t": 1.2, "what": "ripples stay on the water; full speed; caption"}
    ]
  },
  "mini": {"duration_s": 0.4, "...": "the same beats, compressed, no slow motion"},
  "reduce_motion": {"duration_s": 0.8, "camera": {"move": "cut"}, "...": "full speed, caption, no flash or shake"}
}
```

## Fields

| Field | Meaning |
|---|---|
| `id`, `powerup` | lower_snake_case; the power-up id in `content/powerups.json` |
| `ally` | who arrives (a real animal, or a deterrent such as bees or an alarm call) |
| `chases` | hazard ids from `content/hazards/` it sends away (empty for non-chase moments such as a big jump) |
| `maps` | jungles where the ally and that hazard really both live; the checker confirms each hazard appears there |
| `evidence` | `documented`, `anecdotal` or `debated` (from the research report) |
| `pairing_source`, `caption_source` | https links to where the behaviour and the caption fact are documented |
| `caption` | one short true line a child can repeat; no gore words |
| `effect` | what it does in play, in numbers (rows, seconds, charges) |
| `identity` | how it's recognised without colour: a shape, an icon and a sound |
| `cooldown_s` | a full version plays at most this often (at least 12 s); the mini version plays in between |
| `grace_s` | hazards stay harmless this long after the moment (at least 0.3 s) |
| `skippable`, `input_buffered` | a tap skips it; a hop pressed during it is remembered |
| `full`, `mini`, `reduce_motion` | the three versions (below) |

Each version: `duration_s`; `time_curve` (pairs of time and game speed, fed
into GameScreen's step accumulator, never `Engine.time_scale`; it ends at
1.0); `freeze_s` (a hit-stop, never inside slow motion); `camera` (move: none,
cut, fade, swing, push_in, pull_out, follow; swing, field-of-view punch and
roll in degrees; shake rotation or none; letterbox); `flashes` (time, share of
the screen, brightness change, red); `haptics_ms` (short taps); `particles`
(kind and most at once); `sound`; `beats` (what happens when).

The hard limits live in `check_moment.py` (`LIMITS`), with their sources in
the research report.
