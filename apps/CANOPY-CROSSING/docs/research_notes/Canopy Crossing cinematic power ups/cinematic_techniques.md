# Cinematic techniques for short live-gameplay moments (Canopy Crossing power-ups)

Reading notes. Tags after a source: **[read]** means I opened the page itself. **[snippet]** means I saw only the search engine's summary of the page, so check it before quoting it word for word. **[aggregator]** means a secondary collection that cites other sources, and it may be AI-written. Several primary hosts could not be reached from this session: archive.org, mathforgameprogrammers.com and media.gdcvault.com (all three hold Eiserloh's slides), gamedeveloper.com, sourcegaming.info (Sakurai's column), dragdown.wiki, sharik.fr and fmod.com. Facts from those hosts come from search summaries only.

Frame maths used below: 1 frame at 60 fps = 16.7 ms. A Canopy Crossing hop of 0.14 s is about 8.4 frames.

---

## 1. Hit-stop, hit-pause and freeze frames: durations and scaling

### Takeaway
Real shipped values are tiny. Celeste freezes the whole game for 0.05 s (3 frames) when a dash starts and 0.1 s when an explosion launches the player. Vlambeer's "sleep" on a deadly hit is about 20 ms. Fighting games scale the freeze with damage: Smash adds roughly 1 frame per 2.6% damage on top of a 5-frame base, up to a 30-frame cap (0.5 s). Freezes longer than about 0.2 s are rare, and a freeze is skipped when the game is already in slow motion.

### Cited Findings
- **Celeste, dash start:** `if (Engine.TimeRate > 0.25f) Celeste.Freeze(.05f);` in `DashBegin`. The 0.05 s freeze, 3 frames at 60 fps, is skipped when the game already runs at 25% speed or less. This is shipped code. — [NoelFB/Celeste Player.cs](https://raw.githubusercontent.com/NoelFB/Celeste/master/Source/Player/Player.cs) [read]
- **Celeste, other freezes:** `RedDashBegin` (booster launch) `Freeze(.05f)`; `ExplodeLaunch` (bumper or explosion) `Freeze(.1f)`; the exit from a dream-block dash `Freeze(.05f)`; smashing a crystal spinner while falling `Freeze(0.01f)`. Freeze length rises with the size of the event: 0.01 s for a tiny hit, 0.05 s for the core action, 0.1 s for an explosion. — [Celeste Player.cs](https://raw.githubusercontent.com/NoelFB/Celeste/master/Source/Player/Player.cs) [read]
- **Celeste, shake and rumble paired with the freeze:** the dash also calls `DirectionalShake(DashDir, .2f)`, a 0.2 s shake along the dash direction, and `Input.Rumble(RumbleStrength.Strong, RumbleLength.Medium)`. `SuperBounce` uses `DirectionalShake(-Vector2.UnitY, .1f)` with Medium/Medium rumble. A big temple fall uses `DirectionalShake(new Vector2(0,1f), 0.5f)`. — [Celeste Player.cs](https://raw.githubusercontent.com/NoelFB/Celeste/master/Source/Player/Player.cs) [read]
- **Celeste, timing constants that set the game's feel:** `DashTime = .15f`, `DashCooldown = .2f`, `JumpGraceTime = 0.1f` (coyote time), `VarJumpTime = .2f`. — [Celeste Player.cs](https://raw.githubusercontent.com/NoelFB/Celeste/master/Source/Player/Player.cs) [read]
- **Players notice these freezes:** a well-known Celeste mod, ExtendedVariantMode, has an option to disable "the freeze frames that happen when you dash, collect crystals, etc." — [ExtendedVariantMode](https://github.com/maddie480/ExtendedVariantMode) [snippet]
- **Vlambeer, "The Art of Screenshake" (Jan Willem Nijman, 2013):** about 30 small changes applied live to a dull shooter. The "sleep" trick is a deadly hit sleeping for about 20 ms, "barely visible" but it adds weight. A freeze of a frame or two when enemies die, the player is hit or things explode must stay under the threshold where players notice it. The simplest hit animation is turning the enemy flat white for a fraction of a second. — [bluetengu experiments](https://www.bluetengu.com/2014/12/12/art-of-screenshake-experiments/) [snippet]; [artificials.ch "Juice up your game"](http://artificials.ch/juice-up-your-game/) [snippet]
- **Sakurai (Smash Bros. director), Famitsu column 490:** "the more damage an attack inflicts, the longer the hitstop", individual attacks carry their own modifiers, and Ryu was given greatly increased hitstop in Smash to match the feel of Street Fighter II. — [Sourcegaming translation](https://sourcegaming.info/2015/11/11/thoughts-on-hitstop-sakurais-famitsu-column-vol-490-1/) [snippet; page host blocked]
- **Smash 4 hitlag formula:** `INT(((d/2.6+5)*e)*h)*c - 1` frames, where d is damage, e the electric multiplier, h the move's hitlag multiplier and c the crouch multiplier, with a 30-frame maximum. The source's brackets are garbled, so check the page. — [Kurogane Hammer formulas](https://kuroganehammer.com/Smash4/Formulas) [snippet]
- **Smash Ultimate:** hitlag is capped at 30 frames, or 20 when crouch-cancelling. Shield-stop is about 0.66 times the hitstop. — [Dragdown wiki SSBU](https://dragdown.wiki/wiki/SSBU/System_Mechanics/Hitting_the_Opponent) [snippet; host blocked]
- **Measured indie values:** an open-source effects library measured 62 hits: freeze minimum 0.015 s, median 0.08 s, maximum 0.22 s. A 2–4 px screen shake keeps counting down during the freeze. The contact pose uses an eased pre-contact key, then a "snap" key 0.02 s later. The timings come from the project "hollow-crown", not from Hollow Knight. — [m4bwav game-juice RESEARCH.md citing patch-gg/pixelfx](https://github.com/m4bwav/game-juice/blob/main/skills/juice-principles/RESEARCH.md) [aggregator, read]
- **Squash and flash values (Godot tutorial):** hit squash to scale 1.25 × 0.75 in 0.06 s, elastic return over about 0.2 s, and a `modulate` flash to 2 that returns in 0.15 s. — [m4bwav RESEARCH.md citing Matula Games "Juice in Godot #1"](https://github.com/m4bwav/game-juice/blob/main/skills/juice-principles/RESEARCH.md) [aggregator]
- **Perception threshold (Steve Swink, *Game Feel*):** a response fuses with its cause within about 100 ms, and a correction cycle takes about 240 ms. — [m4bwav RESEARCH.md citing Swink](https://github.com/m4bwav/game-juice/blob/main/skills/juice-principles/RESEARCH.md) [aggregator]

### Inferences
- With the Smash 4 formula, 10% damage gives (10/2.6 + 5) ≈ 8.8, so about 8 frames (≈ 133 ms). 20% damage gives about 12 frames (≈ 200 ms). The 30-frame cap equals 0.5 s. A sensible Canopy Crossing scale is 1–3 frames (17–50 ms) for small pickups and taps, 3–6 frames (50–100 ms) for a clutch dodge or a hawk strike, and no more than about 12 frames (200 ms) for the biggest single moment.
- A 0.05 s Celeste-style freeze is about a third of one Canopy Crossing hop, enough to "punctuate" without eating input. Freezes should run on unscaled real time, like Celeste's `Freeze`, and they should not reset the hop. Input taken during the freeze should be buffered.
- Follow Celeste's `TimeRate > 0.25` guard: do not add a hit-stop when the planned 18% slow motion is already running. Stacking them makes the moment feel stuck rather than heavy.
- Pair every freeze with a 0.1–0.2 s directional shake toward the force (as Celeste does) plus a white flash on the struck animal. That lets a 50 ms freeze read clearly even on a small phone screen.

### Gaps
- No frame-exact Street Fighter hitstop table was found. Commonly quoted values (for example "light ≈ 11 frames") could not be verified, so they are left out.
- No sourced Hollow Knight hit-pause value was found. A blog that may contain one (sharik.fr) was blocked.
- Sakurai's full column and the Dragdown page could not be opened. Their content above comes from search summaries.

---

## 2. Slow motion and bullet time: durations, caps, skipping, handing control back

### Takeaway
Shipped games give the player control of slow motion, or keep slow motion very short and tied to a payoff. They limit it with a meter or a frequency setting, and they let players turn the camera part off. No source gave an exact slow-motion percentage for Max Payne, Burnout or SSX. The best-sourced design rules are: keep the player in control (Max Payne, Burnout Aftertouch), never punish during a moment the player can't cancel (Spider-Man finishers), and offer a frequency or off setting (Sniper Elite, Burnout).

### Cited Findings
- **Max Payne (Remedy):** Petri Järvilehto said the team first tied cinematic shots and the shootdodge to slow motion, "and eventually we came to the conclusion that it was the most fun when the player got to control the slow motion". Early on, time slowed at set points in levels. — [GameSpot Max Payne Q&A](https://www.gamespot.com/articles/max-payne-qanda/1100-2828189/) [snippet]
- **Max Payne meter:** an on-screen meter shows how long the effect will last and how long until it can be used again. — [search summary of Max Payne reviews; see GameSpot video review](https://gamespot.com/videos/max-payne-video-review/2300-2831496/) [snippet, weak]
- **Max Payne 3 (Rockstar):** the bullet-time meter refills faster with accurate, grouped shots ("skill-based multipliers"). — [GamesRadar, Max Payne 3 design and technology video](https://www.gamesradar.com/au/new-max-payne-3-design-and-technology-video-looks-under-hood-shooters-tech) [snippet]
- **Max Payne 2:** bullet-time sequences last longer the more enemies the player clears, so slow motion is extended as a reward. — [Game Developer, legacy of Max Payne 2](https://gamedeveloper.com/design/looking-back-at-the-legacy-of-i-remedy-s-max-payne-2-i-) [snippet; host blocked]
- **Burnout 3: Takedown:** the slow-motion crash phase is called "Impact Time". During it, "Aftertouch" lets the player steer the wreck into rivals. — [Wikipedia](https://en.wikipedia.org/wiki/Burnout_3:_Takedown) [snippet]. Pressing a button slows time to a crawl so the player can nudge the wreck. An Aftertouch takedown restores the boost multiplier and refills boost. — [GameSpot preview](https://www.gamespot.com/articles/burnout-3-takedown-feature-preview/1100-6104476/) [snippet]
- **Burnout 3 takedown camera:** reviewers describe the slow motion as lasting "a second or two". The camera follows the rival's car through the air, then "snaps back to top speed". — [burnoutaholics](https://burnoutaholics.com/comment/5559) [snippet, fan site]. The takedown camera can be turned off, and it does not always frame incoming opponents well. — [Gaming Pastime review](https://gamingpastime.com/burnout-3-takedown-xbox-review/) [snippet]
- **Sniper Elite 5 kill cam:** a menu setting controls how often kill cams appear, from none to frequently. X-ray is a separate on/off toggle, and there are separate melee kill-cam and HUD-overlay toggles. — [Rebellion, Sniper Elite 5 accessibility](https://rebellion.com/accessibility/sniper-elite-5-accessibility); [Xbox Wire](https://news.xbox.com/en-us/?p=166176) [snippets]. No source mentioned a skip mid-cam.
- **Marvel's Spider-Man (2018):** finishers cannot be cancelled, "but enemies don't try to hit you during those and the camera changes zoom and focus to hide that fact". — [Game Developer design analysis](https://gamedeveloper.com/design/marvel-s-spider-man-design-analysis) [snippet; host blocked]. In finishers the camera "moves in to show off slowed-down close-ups". — [Game Informer hands-on](https://www.gameinformer.com/b/features/archive/2018/04/04/exclusive-hands-on-impressions-of-spider-man.aspx) [snippet]. Elan Ruskin's GDC 2019 talk covered how the camera was designed "to increase the sense of speed, power, and enjoyment". Only the preview was found. — [GDC news preview](https://gdconf.com/news/swing-gdc-and-learn-about-making-marvels-spider-man-top-bottom) [snippet]
- **Superhot:** time moves normally only when the player moves or fires, and otherwise it is slowed. Sources disagree on whether it nearly stops or just moves "very leisurely". No official slow factor was found. — [Wikipedia](https://en.wikipedia.org/wiki/Superhot) [snippet]
- **Hi-Fi Rush (Tango Gameworks):** the team animated at 120 BPM against 60 fps, so one beat = 0.5 s = 30 frames, with key poses on the beat. — [Hitmarker](https://hitmarker.net/news/syncing-music-with-gameplay-a-closer-look-at-this-rhythm-based-action-game-519880) [snippet]. Wind-up animations "adjust its animation timing to make sure the finishing point of the action hit on the beat". A system adjusts each player hit's timing so it lands on the beat. — [Unreal Engine developer interview](https://www.unrealengine.com/en-US/developer-interviews/hi-fi-rush-was-inspired-by-shaun-of-the-dead-and-futurama) [snippet]. Character animation, background and UI motion all follow the BPM (CEDEC 2023, John Johanas). — [GameBusiness.jp](https://www.gamebusiness.jp/article/2023/08/30/22144_2.html) [snippet]. GDC 2024 talk: "Developing 'Hi-Fi RUSH' Backwards…" — [GDC schedule](https://schedule.gdconf.com/session/developing-hi-fi-rush-backwards-and-finding-our-positive-gameplay-loop/899845) [snippet]
- **Near-miss slow motion in runners and racers:** only community posts and reviews were found. A general explainer says near-miss mechanics trigger multipliers, slow-motion effects or combo chains. Player comments on a "slow down" style runner say a strong slowdown "feels a bit jarring" and breaks the sense of fluid motion. — [Pocket Gamer, Danger Racer review](https://www.pocketgamer.com/danger-racer/review/); [itch.io comments](https://itch.io/post/11396300) [snippets, anecdotal; I could not tell which page held which quote]
- **Godot implementation facts:** `Engine.time_scale` "affects Timer, SceneTreeTimer, and all other simulations that make use of delta time". It does **not** change audio speed; use `AudioServer.playback_speed_scale` for that. "It's recommended to keep this property above 0.0." `physics_ticks_per_second` defaults to 60 and `max_physics_steps_per_frame` to 8. — [Godot Engine class docs](https://docs.godotengine.org/en/stable/classes/class_engine.html) [read]
- **Wwise:** Audiokinetic describes using the Wwise Time Stretch plug-in for "slow-motion and fast-motion effects essential for highlighting cinematic moments". — [Audiokinetic blog, using Wwise to drive in-game cinematics](https://audiokinetic.com/en/using-wwise-to-drive-in-game-cinematics) [snippet]

### Inferences
- The planned 1.1 s scene (near-freeze, then 18% speed) shows about 0.15–0.2 s of game time, roughly one hop. That suits a "one decisive beat" moment. Keep it on a **game-time** accumulator, as planned, so the HUD, tap-to-skip and audio stay on real time. This matches Godot: `time_scale` does not touch audio, so audio must be slowed or filtered on purpose.
- Max Payne and Burnout suggest the strongest version lets the player **act inside** the slow motion: a tap steers or picks the dodge lane. Accept and buffer inputs during the slow motion, and apply the first buffered hop as the ease-back ends, not before.
- Spider-Man's rule maps directly onto "never cost a life": while a moment is playing, hazards cannot hurt the player, and the camera hides this by framing.
- Sniper Elite and Burnout both expose a frequency or off option. Canopy Crossing's 12 s cooldown plus a "Cinematic moments: Full / Short / Off" setting matches that practice.
- Hi-Fi Rush suggests landing the moment's impact frame (the hawk strike, the snake recoil) on a music beat. At 120 BPM a beat is 0.5 s, so a 1.1 s moment spans about 2 beats.

### Gaps
- No sourced slow-motion percentages or durations were found for Max Payne, SSX, Forza or Mario Kart photo finishes, God of War, Returnal or Ghost of Tsushima standoffs. Searches returned nothing usable, so these titles are left out rather than guessed.
- No source described input buffering inside bullet time in a specific shipped game.
- Two Game Developer articles that looked relevant could not be opened (host blocked): "The art of designing visceral and engaging bullet time gunplay" and the Spider-Man design analysis.

---

## 3. Camera language for 1–2 second moments

### Takeaway
The best-sourced tools are trauma-based shake (Eiserloh), directional shake along the force (Celeste), a small FOV punch of about 5–10° that goes in fast and comes out slower, and a takedown-style chase camera that snaps back. Accessibility guidance asks for 0–100% sliders for shake, radial blur and speed lines.

### Cited Findings
- **Trauma model (Squirrel Eiserloh, GDC 2016, "Math for Game Programmers: Juicing Your Cameras With Math"):** keep a trauma value from 0 to 1. Events add to it and it decays linearly. Shake = trauma² or trauma³, so trauma 0.30 / 0.60 / 0.90 gives roughly 3% / 22% / 73% shake (the cubed curve). 2D cameras get translational and rotational shake. 3D cameras should get rotational shake only. — [GDC 2016 slides (PDF)](https://media.gdcvault.com/gdc2016/Presentations/Eiserloh_Squirrel_JuicingYourCameras.pdf); [archive.org transcript](https://archive.org/stream/GDC2016Eiserloh/GDC2016-Eiserloh_djvu.txt) [both snippets; hosts blocked]
- **Directional shake:** Celeste shakes along the dash direction for 0.2 s, along the up axis for 0.1 s on a super bounce, and down for 0.5 s on a big fall. — [Celeste Player.cs](https://raw.githubusercontent.com/NoelFB/Celeste/master/Source/Player/Player.cs) [read]
- **Camera kick (Vlambeer):** the camera kicks back opposite the direction of fire, and screen shake is used on explosions. — [bluetengu](https://www.bluetengu.com/2014/12/12/art-of-screenshake-experiments/) [snippet]
- **FOV punch:** a common rule of thumb is +5–10° on sprint. One example uses 5–8° over 0.15 s on sprint start and returns over 0.3 s. This comes from a single blog. — [gamejuice camera article](https://gamejuice.pages.dev/articles/camera-juice-framing-fov-cinematography) [snippet]. Project Haste maps FOV to the player's change in velocity, with dash lines that scale with speed. — [Game Developer, Project Haste](https://gamedeveloper.com/programming/how-wall-running-and-high-speed-movement-works-in-project-haste) [snippet]. A UE5 demo makes an identical speed feel much faster with a 90°→140° FOV jump plus other effects. — [80.lv](https://80.lv/articles/see-how-you-can-fake-extreme-speeds-in-unreal-engine-5) [snippet]
- **FOV and nausea:** players report speed-driven FOV increases as too strong and ask for a slider. — [Minecraft feedback thread](https://feedback.minecraft.net/hc/en-us/community/posts/17765198730765-Turn-FOV-altered-by-gameplay-into-a-slider) [snippet]
- **Accessibility sliders:** Xbox Accessibility Guideline 117 gives 0–100% sliders for screen shake, radial blur and speed lines as examples. — [XAG 117](https://learn.microsoft.com/en-us/xbox/accessibility/xbox-accessibility-guidelines/117) via [m4bwav RESEARCH.md](https://github.com/m4bwav/game-juice/blob/main/skills/juice-principles/RESEARCH.md) [aggregator]
- **Takedown and chase camera:** in Burnout 3 the camera follows the rival's car through the air, then snaps back to the race. — [burnoutaholics](https://burnoutaholics.com/comment/5559) [snippet]. Takedowns show heavy motion blur and swing the camera to show the wreckage. — [Grokipedia](https://grokipedia.com/page/Burnout_3_Takedown) [snippet; AI-generated encyclopedia, low confidence]
- **Zoom and focus to hide a lock-out:** Spider-Man changes zoom and focus during finishers. — [Game Developer design analysis](https://gamedeveloper.com/design/marvel-s-spider-man-design-analysis) [snippet]

### Inferences
- For the 3D behind view and first person, use **rotational-only** trauma shake, following Eiserloh. For the bird's-eye 2D view, use translation plus small rotation. The planned 40° low side swing is a deliberate camera move, not shake. Keep shake small during the swing so the arc stays readable.
- Recommended camera beat for a 1.1 s moment, built from the sources: a 1–3 frame freeze → a 0.15 s FOV punch in (about 5–8°, or the 2D equivalent of a 3–6% zoom) → hold the slowed framing → a 0.3 s ease back. That follows the "fast in, slow out" FOV rule and the Burnout snap-back.
- Make the hazard field readable after the moment by easing back to the exact gameplay camera before slow motion ends. Spider-Man and Burnout both return to the normal camera before control matters.

### Gaps
- No primary numbers were found for Dutch angle degrees, dolly zoom, letterbox bar height or timing, depth-of-field focus pulls, chromatic aberration strength, or the freeze-frame-with-text styles of Persona, Jet Set Radio and Sifu. These searches were not run within the tool budget, so treat these as open.
- Eiserloh's slides were blocked. His exact maxAngle and maxOffset examples and his Perlin-noise recommendation could not be checked. Perlin noise is widely reported as part of his talk but is unverified here.

---

## 4. Sound design: ducking, low-pass, risers, stingers, adaptive music

### Takeaway
The standard toolkit is a low-pass filter on the music and ambience bus driven by a parameter, sidechain ducking of music under key SFX, mix "snapshots" for a slow-motion state, and either time-stretching or crossfading to a second music layer. Godot has the low-pass filter, sidechain compressor and pitch-shift built in. `Engine.time_scale` does not slow audio, so slow-motion audio must be built on purpose.

### Cited Findings
- **Godot low-pass filter:** it "attenuates frequencies higher than the cutoff point and allows lower frequencies to pass unchanged". The docs suggest it for "muffled" sounds such as underwater or distant audio. — [Godot audio effects docs](https://docs.godotengine.org/en/stable/tutorials/audio/audio_effects.html) [read]
- **Godot compressor with sidechain:** the compressor "can be sidechained by another sound source" to duck music under SFX or voice, which the docs call "very common in video game mixing". A slower attack "lets louder parts go through before they are compressed". — [Godot audio effects docs](https://docs.godotengine.org/en/stable/tutorials/audio/audio_effects.html) [read]
- **Godot pitch shift** changes pitch "independently of its speed". — [Godot audio effects docs](https://docs.godotengine.org/en/stable/tutorials/audio/audio_effects.html) [read]. `AudioServer.playback_speed_scale` changes audio speed, which `Engine.time_scale` does not. — [Godot Engine docs](https://docs.godotengine.org/en/stable/classes/class_engine.html) [read]
- **Parameter-driven low-pass:** one example ties a low-pass cutoff on a mixer bus to a game parameter (player health), so the muffling deepens as the value changes. — [Splice, dynamic game audio mix](https://splice.com/blog/dynamic-game-audio-mix/) [snippet]
- **Low-pass on music only:** one Wwise showcase cut the high frequencies of music and ambience while keeping the low end, because most SFX sit in the high range and then stand out. — [Wwise interactive sound design showcase](https://bjrichardliu.github.io/academia/posts/wwise-showcase) [snippet]
- **Snapshots:** a mixer snapshot changes the mix state at once. One example: a menu snapshot ducks the SFX bus by 10 dB and adds reverb to the music. — [search summary of FMOD mixing docs and secondary sources](https://www.fmod.com/docs/2.03/studio/mixing.html) [snippet; host blocked; the 10 dB example may come from a secondary page]
- **Two-layer music swap:** one indie developer starts two music tracks together, one at zero volume, and swaps their volumes when slow motion starts. — [itch.io post](https://itch.io/post/3146313) [snippet; anecdotal]
- **Time-stretch:** Wwise Time Stretch is used for slow-motion and fast-motion cinematic moments. — [Audiokinetic](https://audiokinetic.com/en/using-wwise-to-drive-in-game-cinematics) [snippet]

### Inferences
- A Godot recipe for the 1.1 s moment: on trigger, set a "Moment" state that sweeps the music bus `AudioEffectLowPassFilter` cutoff from about 20 kHz down to about 500–800 Hz over 0.1 s, and ducks music by about 6–10 dB through a sidechain compressor keyed by the SFX bus. Play the predator's cry dry and unfiltered on the SFX bus. On ease-back, sweep the filter open over 0.3 s, matching the camera ease. The cutoff and dB numbers are starting points to tune by ear, not sourced values.
- A "silence before impact" beat fits naturally into the near-freeze phase. Cut ambience and leave a riser or heartbeat, then the stinger and the animal cry on the impact frame. Snap the stinger to the next music beat where possible, following Hi-Fi Rush.

### Gaps
- No primary sources were found for risers, stingers, heartbeat or call-and-response design, or for typical ducking attack and release times. The FMOD docs were blocked.
- No source gave real-game low-pass cutoff values for slow motion.

---

## 5. Phone haptics (iOS, Android, Godot)

### Takeaway
Godot's built-in `Input.vibrate_handheld(duration_ms=500, amplitude=-1.0)` gives only a duration and one strength, with no shaping of the pulse. Android's guidelines warn that long one-shot vibrations feel "buzzy" and that no haptics beats buzzy haptics. Use very short pulses of about 10–30 ms in sequences, keep them in sync with audio and visuals, and offer an off switch. Rich shaped effects (Core Haptics, Android composition primitives) need a native plugin.

### Cited Findings
- **Godot API:** `void vibrate_handheld(duration_ms: int = 500, amplitude: float = -1.0)`. Amplitude runs 0.0–1.0, and -1.0 uses the device default. Works only on Android, iOS and Web. Android needs the `VIBRATE` permission in the export preset, "or the method does nothing". On iOS, setting a duration needs iOS 13 or later. On Web, amplitude can't be changed, and Safari and Firefox for Android don't support it. The device's vibration, do-not-disturb or haptics settings can suppress it. — [Godot Input class docs](https://docs.godotengine.org/en/stable/classes/class_input.html) [read]
- **Godot internals:** the amplitude commit maps amplitude to an integer from 1 to 255 on Android, and -1 means no amplitude is set. — [Godot commit mirror](https://remotebranch.eu/Stowage/godot/commit/789c6ebdfd72ec9141e04ef162471983e7fdee94) [snippet]
- **iOS fallback in other engines:** libGDX documents that older iPhones or iOS before 13 vibrate for a fixed 400 ms whatever duration is asked. — [libGDX vibrator wiki](https://libgdx.com/wiki/input/vibrator) [snippet]. An old Godot 3 community module says duration is ignored on iOS. — [Shin-NiL Godot-Mobile-Vibration](https://github.com/Shin-NiL/Godot-Mobile-Vibration) [snippet]
- **Android haptics principles:** "When it comes to haptic feedback on mobile devices, less is more." "Given the choice of buzzy haptics or no haptics for touch feedback, choose no haptics." The guidelines: favour clear and rich haptics over buzzy, be consistent, and match strength to how important and how frequent the event is. Effects for frequent events "should be very subtle", and effects can grow stronger "as the interaction reaches a target". — [Android Developers, haptics principles](https://developer.android.com/develop/ui/views/haptics/haptics-principles) [read]
- **Android timing numbers:** "A good keyclick haptic feedback signal should last between 10 to 20 milliseconds. However, the actuator may continue to ring for another 20 to 50 milliseconds after a 20-millisecond input". The guidelines advise avoiding legacy one-shot vibrations (`VibrationEffect.createOneShot`, `Vibrator.vibrate(long)`) for feedback because they feel buzzy. — [Android Developers](https://developer.android.com/develop/ui/views/haptics/haptics-principles) [read]
- **Android sync rule:** "We strongly recommend co-design of visual, audio, and haptic effects". Haptics played out of sync can make the user "perceive the haptic actuator to be broken". Rich haptics come from `VibrationEffect.Composition` primitives and are supported by fewer devices, so a fallback is needed. — [Android Developers](https://developer.android.com/develop/ui/views/haptics/haptics-principles) [read]
- **Celeste rumble vocabulary:** the dash, explosion launch and big landings use Strong/Medium. Bounces use Medium/Medium. Ordinary landings and item drops use Light/Short. — [Celeste Player.cs](https://raw.githubusercontent.com/NoelFB/Celeste/master/Source/Player/Player.cs) [read]

### Inferences
- With stock Godot, build "patterns" from timed short calls: for a hawk strike, 25 ms at amplitude 1.0, a 60 ms gap, then 15 ms at 0.5. Give a clutch dodge a single 15 ms tick and a big jump 20 ms at take-off and 30 ms at landing. Keep each pulse under about 30 ms to avoid the 20–50 ms ring-out turning into buzz. Never use the 500 ms default. These are design suggestions drawn from the Android numbers, not shipped values.
- Godot's `vibrate_handheld` takes a single duration and amplitude, so it probably maps to the one-shot style that Android advises against. This is unverified. Shaped iOS effects (Core Haptics transient and continuous events) or Android `Composition` primitives would need a native plugin.
- Give haptics a "Haptics: On/Off" toggle separate from Reduce motion.

### Gaps
- Apple's Human Interface Guidelines page "Playing haptics" returned no body text, so no Apple guidance is quoted here. Core Haptics details (transient vs continuous events, intensity and sharpness from 0 to 1) are standard API knowledge but were not verified in this session.

---

## 6. Particles and trails for spectacle

### Takeaway
Little primary, numeric material was found within the budget. The sourced principles are "permanence" (debris that stays a while, from Vlambeer), speed lines and dash lines that scale with speed (Project Haste), and motion blur in takedowns (Burnout).

### Cited Findings
- **Permanence:** Vlambeer's tricks include leaving things in the world, such as ejected shells that stay in the room. — [bluetengu](https://www.bluetengu.com/2014/12/12/art-of-screenshake-experiments/) [snippet]
- **Dash lines that scale with speed:** used in Project Haste. — [Game Developer, Project Haste](https://gamedeveloper.com/programming/how-wall-running-and-high-speed-movement-works-in-project-haste) [snippet]
- **Motion blur on crashes:** Burnout 3 takedowns. — [Grokipedia](https://grokipedia.com/page/Burnout_3_Takedown) [snippet; low confidence]
- **Flash limits for bursts:** WCAG allows no more than 3 flashes per second. XAG 118 defines a flash as a 10% change in luminance, with the failure zone at roughly more than 3 flashes per second across about 20% or more of the screen. — [WCAG 2.2](https://www.w3.org/WAI/WCAG22/Understanding/three-flashes-or-below-threshold.html); [XAG 118](https://learn.microsoft.com/en-us/xbox/accessibility/xbox-accessibility-guidelines/118) via [m4bwav RESEARCH.md](https://github.com/m4bwav/game-juice/blob/main/skills/juice-principles/RESEARCH.md) [aggregator]

### Inferences
- Applied to Canopy Crossing: feathers and leaves that settle and stay on the lane for 1–2 s after a hawk strike (permanence); a short feather or comet trail that follows the hawk's arc (it makes the arc readable at 18% speed); dust puffs on a big-jump landing. A white "impact flash" should be one frame and cover well under 20% of the screen, to stay within the flash limits.

### Gaps
- No sourced particle counts, lifetimes or trail settings were found for feathers, dust, leaves or "comet" trails. This topic was not searched in depth.

---

## 7. Rules of thumb: length, frequency, first-time vs repeat, skip, never cost a life, readability

### Takeaway
The sources agree on four points. Let players skip or turn off cinematic moments. Players hate re-watching, especially right before a hard part. Nothing should be able to hurt the player while a moment is playing. Moments the player controls beat scripted ones. No study was found that gives an exact "annoyance" threshold in seconds. The nearest hard numbers are Vlambeer's "keep freezes below notice", Swink's 100 ms fusion window, and Sniper Elite's frequency slider.

### Cited Findings
- **Sakurai:** make all cutscenes, credits included, skippable, because players' time matters. — [AUTOMATON](https://automaton-media.com/en/?p=34004) [snippet]
- **Rewatching:** skip matters most for scenes before challenging content that players will retry. — [bugnet.io cutscene system guide](https://bugnet.io/blog/how-to-implement-a-cutscene-system) [snippet]. A scene "will seem much worse the second time round". — [PC Gamer, game design crimes](https://pcgamer.com/game-design-sins) [snippet]
- **Scott Rogers, *Level Up!*:** many players will skip cutscenes "to 'get to the game'". Ask first whether the action could be delivered through gameplay instead. — [O'Reilly, Level Up! ch.16](https://www.oreilly.com/library/view/level-up-the/9780470688670/ch16.html) [snippet]
- **Frequency control:** Sniper Elite 5 kill cams can be set from none to frequently. — [Rebellion accessibility](https://rebellion.com/accessibility/sniper-elite-5-accessibility) [snippet]. Burnout 3's takedown camera can be turned off. — [Gaming Pastime](https://gamingpastime.com/burnout-3-takedown-xbox-review/) [snippet]
- **Grace while locked out:** in Spider-Man's uncancellable finishers, enemies do not attack. — [Game Developer](https://gamedeveloper.com/design/marvel-s-spider-man-design-analysis) [snippet]
- **Player-controlled beats scripted:** Max Payne's slow motion was "most fun when the player got to control" it. — [GameSpot](https://www.gamespot.com/articles/max-payne-qanda/1100-2828189/) [snippet]
- **Interruption in runners:** strong slow-down in an endless runner "feels a bit jarring" and breaks the fluid motion. — [itch.io comments](https://itch.io/post/11396300) [snippet; anecdotal]
- **Forgiveness:** Celeste's coyote time is 0.1 s (`JumpGraceTime`). — [Celeste Player.cs](https://raw.githubusercontent.com/NoelFB/Celeste/master/Source/Player/Player.cs) [read]. Maddy Thorson's "Celeste & Forgiveness" lists ten such mechanics. — [Celeste & Forgiveness](https://www.maddymakesgames.com/articles/celeste_and_forgiveness/index.html) via [m4bwav](https://github.com/m4bwav/game-juice/blob/main/skills/juice-principles/RESEARCH.md) [aggregator]

### Inferences
- The plan (1.1 s full version, 0.35 s mini, 12 s cooldown, tap to skip, Reduce motion) fits every sourced rule. Suggested additions:
  1. Show the full version the **first time** each power-up type fires, then the mini version (about 0.35 s), with a full version again only for "special" events such as a new personal best or a first-ever predator. This is the "rewatching is worse" rule.
  2. Make hazards harmless for the whole moment plus a **0.3–0.5 s grace window** afterwards (about 2–3 hops), so the player can re-read the lanes before danger resumes. This is the Spider-Man rule.
  3. Accept input during the moment. A tap both skips and buffers a hop, applied on the first real-time frame after the camera returns.
  4. Add a settings slider: Cinematic moments Full / Short / Off (Sniper Elite), plus separate Shake and Haptics toggles (XAG 117).
- Readability: before ease-back finishes, despawn or push back any hazard that would reach the player's lane within the grace window, and keep the lane layout identical through the camera swing. The moment must never change the puzzle the player was solving.

### Gaps
- No empirical study was found that gives a maximum tolerated length or frequency for in-play cinematics. The 1–2 s figure rests on reviewers' descriptions of Burnout ("a second or two"), not on research.

---

## 8. How a rescue ally arrives, and believable animal choreography

### Takeaway
Little specific was found on how Pikmin, Okami, Loftwing, Sonic's friends, Yoshi, Ori's Sein or Jetpack Joyride's Profit Bird enter the screen. The sourced animation rules are still directly usable. Player-controlled characters get little or no anticipation, so they stay responsive. Non-player actors, like the hawk, get longer, readable wind-ups (telegraphs). Follow-through should play out unless new input cuts it, with a frame chosen by the animator where control returns.

### Cited Findings
- **Anticipation vs responsiveness:** anticipation "is sometimes at odds with the needs of good game design". A jump with several frames of wind-up may look better "but it'll feel worse (less responsive)". Player characters "tend to have either faster anticipation, or none at all", while enemy telegraphing is "desirably longer" because it tells the player something is coming. — [Game Developer, "The 12 principles of animation in video games" (excerpt from Jonathan Cooper, *Game Anim*)](https://www.gamedeveloper.com/production/the-12-principles-of-animation-in-video-games) [snippet; host blocked]
- **Follow-through and control:** let the animator set a frame where the player regains control, so follow-through plays fully unless new input arrives. Otherwise animators are forced to cut actions short. — [Game Developer, 12 principles](https://www.gamedeveloper.com/production/the-12-principles-of-animation-in-video-games) [snippet]
- **Blending hides anticipation:** "if our crossfade blend is too long, the players do not see the anticipation in our animation". — [Game Developer, adding weight: anticipation](https://gamedeveloper.com/design/adding-weight-to-your-game-design-part-2-anticipation) [snippet]
- **Jetpack Joyride's Profit Bird:** a bird-shaped plane that "propels itself by expelling money". It opens its mouth when collecting coins, and the player taps to make it rise. — [Giant Bomb wiki](https://giantbomb.com/wiki/Games/Jetpack_Joyride) [snippet]. Its arrival animation was not documented.
- **Hi-Fi Rush:** wind-ups are re-timed so the "finishing point of the action" lands on the beat. — [Unreal Engine interview](https://www.unrealengine.com/en-US/developer-interviews/hi-fi-rush-was-inspired-by-shaun-of-the-dead-and-futurama) [snippet]

### Inferences
- Hawk choreography for a 1.1 s moment:
  1. **Off-screen tell (0–0.15 s):** the cry, plus a shadow sweeping over the lane in the top-down view, or a silhouette against the sky in the behind and first-person views.
  2. **Anticipation (during the near-freeze):** wings fold, the body tips into a stoop. This is the long, readable telegraph, because the hawk is not the player.
  3. **Strike on an arc (at 18% speed):** the hawk follows a curved path, never a straight line. Talons forward. Feathers trail.
  4. **Impact frame:** a 1–3 frame hit-stop, the snake flashes white, a directional shake along the strike line.
  5. **Follow-through and overlap (during ease-back):** the hawk pumps its wings and climbs out while tail and primary feathers lag behind. The snake's recoil and retreat (squash, then stretch as it flees) overlaps the hawk's exit.
- The player's critter should **not** get long anticipation during any of this. Its hop stays instant, in line with the "player gets little or none" rule.
- Time the impact frame to land on a music beat, following Hi-Fi Rush.

### Gaps
- No sourced descriptions or timings were found for ally arrivals in Pikmin, Okami, Zelda's Loftwing, Sonic, Yoshi or Ori's Sein. These searches were not run within the tool budget. A video frame-by-frame study (for example with the watch-video skill on gameplay clips) would be the way to measure them.
- No primary source on predator–prey animal behaviour for animation reference was consulted.
