# Crocodilian motion: crocodiles, alligators, caimans, gharials

Research notes for animating the caiman backs (floating platforms that dive) and the surfacers (lurkers that rise and snap) in Canopy Crossing. Compiled 2026-12-31 from written sources only: papers, university and zoo pages, and gait studies built on video.

**How to read the tags.** **M** = measured in a study. **D** = derived by me from measured values (the working is shown). **Q** = a qualitative description from a source. **E** = my own estimate or a design choice, not a measurement. `S#` points to the source list at the end.

**Access caveat.** This session's network blocks publisher hosts, so no full text could be opened. Every number comes from abstracts or search-indexed excerpts of the papers. Where excerpts disagree (Fish 1984's amplitude, for one), I say so.

---

## 1. Animation spec

L = total body length. BL/s = body lengths per second. "Freeboard" = how far a part sits above the waterline.

| # | Parameter | Value to plug in | Tag | Source |
|---|---|---|---|---|
| **Swimming** |||||
| 1 | Gait by speed | < 0.5 BL/s: all four limbs paddle, tail nearly still. 0.5–1.6 BL/s: tail and limbs together. Fast (1–2 BL/s): tail only, all limbs held still and close to the body. | M | S3 |
| 2 | Leg pose at cruise | Legs adducted (pressed) against the flanks, soles angled toward the body; the tail is the only propeller | Q | S1, S4, S8 |
| 3 | Paddle stroke (slow mode) | Hind feet do the work (their webs are much bigger than the front webs). Toes spread to open the web on the backstroke. Fold them on the return stroke (E). | Q/E | S3 |
| 4 | Tail-beat frequency, juvenile | f (Hz) = 1.03·(U/L) + 1.07, e.g. 0.3 BL/s → 1.38 Hz, 1 BL/s → 2.1 Hz | M | S1 |
| 5 | Tail-beat frequency, wild adult | 0.47 Hz at 0.31 m/s during submerged swims lasting about 59 s (a later paper quotes 0.58 Hz) | M | S5 |
| 6 | Frequency vs size | Falls as the body gets longer (S4), though S2 found no size effect. Game: small caiman 1.0–1.4 Hz, big croc 0.5–0.8 Hz. | M/E | S2, S4, S5 |
| 7 | Tail amplitude | Stays constant as speed rises and grows with body size. It increases steadily toward the tail tip; speed comes from frequency, not amplitude. | M | S1, S2 |
| 8 | Tail-tip amplitude size | ≈ 0.2 L peak to peak, i.e. half-amplitude 0.08–0.10 L. This is the general value for undulatory swimmers; the crocodilian excerpts are garbled (one reads 11 cm on ≈0.5 m juveniles, also ≈0.2 L). | M (other taxa)/E | S6, S1 |
| 9 | Head / trunk sway | The wave is mostly on the tail, with a small wave ahead of the hips. Head half-amplitude ≤ 0.01–0.02 L; keep the head almost steady. | Q/E | S1, S3 |
| 10 | Wave travel speed | The wave runs backward at ≈ 1.33× swim speed (U/V = 0.75 at 1 BL/s) | M | S1 |
| 11 | Wavelength / phase lag | λ ≈ 0.5–0.6 L (from rows 4 and 10). That is about 1 cycle of phase lag along the tail and ≈ 2 along the whole body, though ahead of the hips the amplitude is tiny. | D | S1 |
| 12 | Strouhal check | f·A/U ≈ 2.1 × 0.2 / 1 ≈ 0.42, just above the 0.2–0.4 "efficient" band, which matches reports that alligators swim above it | D | S38 |
| 13 | Steering | An occasional single hind-limb stroke to correct yaw | Q | S4 |
| 14 | Speeds | Wild adult cruise 0.31 m/s (≈ 0.1 BL/s for a 3 m animal). Flume juveniles 13–95 cm/s. Burst 24–29 km/h (government safety page, not a study). | M/Q | S5, S1, S39 |
| **Floating / idle (caiman back at rest)** |||||
| 15 | Waterline | Constant to within a couple of mm, just below the eye | M | S7 |
| 16 | What shows | "Minimum exposure": eyes, cranial platform, ear slits, nostril disc. The back shows only in the dominant "inflated posture" (back high, body pumped up) or in sea water, where the whole animal rests at the surface. | Q | S8, S9, S3 |
| 17 | Limbs while floating | Held out from the body as stabilisers: hind limbs splayed with toes and webs spread, front limbs sometimes tucked. In deep water the body hangs almost vertical with the head at the surface. | Q | S7, S8, S10 |
| 18 | Idle motion | Tiny hind-foot sculls to hold position (Q, S10). Slow drift with the current (rows 19–20). A head turn toward any ripple when the jaw is at the waterline (Q, S11). Third-eyelid blink before going under (Q, S15). | Q/E | S10, S11, S15 |
| 19 | Drifting | Real saltwater crocs ride surface currents and stay at the surface while travelling. They dive to the bottom or haul out when the current turns against them, so a drifting, diving caiman is realistic. | M/Q | S12 |
| 20 | Drift pose | When drifting rather than swimming: tail straight or a lazy 0.2–0.3 Hz sway of ≤ 0.02 L, legs splayed, no paddling except corrections | E | from 1, 17, 19 |
| **Sinking (caiman back: 1.2 s warning)** |||||
| 21 | Mechanism | Exhale first: lung volume must drop a lot before going under (dive specific gravity ≈ 1.028). Then the lungs are pulled tailward by the diaphragmaticus muscle, so the centre of buoyancy moves back and the head tips down. No leg or tail motion is needed. | M/Q | S13, S14, S15 |
| 22 | Quiet-sink pose | Raise the spread limbs and the animal sinks backwards with little surface disturbance. Front limbs raised nearly vertical push the head down for a head-first dive. | Q | S8 |
| 23 | Disappearance order | Back scutes and tail first, then the top of the head, then the eyes and nostrils last (they sit highest) | D/E | S7, S8 |
| 24 | Pitch | Nose down 5–8° during the sink, level out once under | E | direction S14 |
| 25 | Timeline (1.2 s) | 0–0.25 s: exhale puff, 2–4 bubbles at the nostrils, body settles about 30% of its freeboard. 0.25–1.2 s: ease-in-out sink. Back under at ≈ 0.8 s, eyes under at 1.2 s, then one ripple ring. | E | — |
| 26 | Depth under | Real resting dives are shallow (mean 0.5–0.75 m; most C. johnstoni dives < 0.4 m). Game: hold 0.3–0.5 body heights down, as a dark shape still visible. | M/E | S5, S16 |
| 27 | Real duration | Minutes: juvenile alligators 5.9 min average, adults 310–332 s. The game's 1.8 s is pure compression. | M | S17, S5 |
| **Rising (end of the 1.8 s under; mirror of the sink)** |||||
| 28 | Mechanism | Lungs pushed toward the head → rises head-up, again without leg or tail motion; one-sided muscle pull gives a roll | Q | S14 |
| 29 | Appearance order | Nostril disc at the snout tip first, then eyes and cranial platform, then back scutes | E | anatomy S8 |
| 30 | Pitch / timing | Nose up 5–8°, settling to level. Same ease curve and duration as the sink (≈ 0.9 s): snout breaks the surface at −0.6 s, eyes at −0.4 s, back at 0 s. | E | owner request |
| **Surfacer (1.1 s ripples, then 1.0 s up)** |||||
| 31 | Lurk | Sit-and-wait in shallow, motionless dives (mean 0.75 m, 310 s). Attacks made from under water succeed twice as often as surface attacks. | M | S5, S18 |
| 32 | Ripple phase | Concentric rings over the snout while the shadow rises slowly (ease-in) and sharpens. Real crocs do not telegraph like this; it is a fairness cue. | E | — |
| 33 | Vertical lunge | Hind legs swing forward and the webs open, the tail bends to ≈ 90°, then hind legs and tail drive back together. The mouth starts to open as the snout clears the surface. | Q | S3 (via S20) |
| 34 | Gape | Caiman feeding gape 46°, gape cycle 300 ms, 3–4 bites/s (M, S21). Juvenile alligator bout 0.21–0.23 s, gape opening speed 0.36–0.38 m/s; mouth already part-open when approaching prey under water (M, S22). Game: open to 40–45°. | M/E | S21, S22 |
| 35 | Timeline (1.0 s, kid-paced) | 0–0.30 s rise head-up 25–35°. 0.30–0.55 s jaws open. 0.55–0.70 s hold. 0.70–0.80 s snap shut (fast). 0.80–1.0 s slide back down tail-first. Real bites are 2–3× faster. | E | 33, 34 |
| 36 | Sideways strike variant | Long, thin snouts (gharial) sweep the head sideways and snap | Q | S19 |
| **On land** |||||
| 37 | Walk gait | High walk = a walking trot / diagonal couplets: limb phase 0.30–0.63, duty factor 0.56–0.92. Footfalls: LH+RF, then RH+LF. | M | S23 |
| 38 | Posture | High walk: femur ≈ 55° below horizontal. Sprawl ("low walk"): ≈ 20°, otherwise within 5–10% of the high walk | M | S24 |
| 39 | Speeds | Treadmill alligators chose 0.10–0.20 m/s. 15 species covered 0.15–4.35 m/s. Every crocodilian tops out near 18 km/h. | M | S24, S25, S29 |
| 40 | Spine sway | Caiman high walk: body ±2.5 cm, i.e. 3.5% of snout–vent length to each side | M | S26 |
| 41 | Tail | Front half of the tail lifted in the high walk, the rest drags. The tail is ≈ 28% of body mass, and its drag makes all four legs push harder. | Q/M | S27, S28 |
| 42 | Belly crawl / slide | Chest, belly and tail flat on the ground; the usual way into water. On steep mud banks they slide with the limbs dragging and the tail swinging. | Q | S27, S8 |
| 43 | Gallop / bound | Crocodiles only (7–8 species), mostly small ones (< 2 m saltwater crocs). Spine flexes up-and-down, not sideways. ≈ 9 SVL/s at 0.3 m SVL. Alligators and caimans never go beyond a trot. | M/Q | S25, S29, S30 |
| **Water effects** |||||
| 44 | V-wake | Half-angle 19.47° (whole V ≈ 39°). The croc's length Froude number is ≈ 0.06 (0.31/√(9.8·2.5)), far below 0.5, so the classic Kelvin angle applies. | M/D | S33, S34 |
| 45 | Ripple rings | The shortest ripples travel at ≥ 0.23 m/s, longer ones faster. Expand rings at 0.25–0.5 m/s real scale and fade them within ≈ 1 s (E). | M/E | S35 |
| 46 | Bubbles | Only at the exhale before a sink; no trail while under. A quiet sink leaves little disturbance. | Q/E | S13, S15, S8 |

**Fit with the current rig** (`content/walk.json` "swim": tail 0.09, head 0.008, waves 0.85, tuck 0.85). Those values already sit in the researched range (rows 8, 9, 11). What is missing: (a) frequency should follow speed (row 4) and body size (row 6); (b) at slow drift the legs should be out and splayed (rows 1, 17, 20), not tucked; (c) depth and pitch need curves for the sink and the rise (rows 21–30).

---

## 2. Sourced notes

### 2.1 Surface swimming (question 1)
- Fish 1984 swam five juvenile American alligators in a flume at 13–95 cm/s. During steady swimming the legs were adducted against the body and the laterally flattened tail was the propeller. Frequency rose linearly with speed, f = 1.03 U/L + 1.07, while tail amplitude and wavelength stayed constant. The propulsive wave was confined to the tail and grew toward its tip, and U/V was 0.75 at 1 BL/s. Search excerpts give the amplitude as "11.0 ± 0.3 cm", "0.5 cm" or "0.3 cm", which looks like OCR damage, so treat the absolute value as unverified. — https://www.wcupa.edu/sciences-mathematics/biology/fFish/documents/1984CopeiaKinematics.pdf , https://www.researchgate.net/publication/255587466_Kinematics_of_Undulatory_Swimming_in_the_American_Alligator
- Seebacher, Elsworth & Franklin 2003 (*Crocodylus porosus* of several sizes): propulsion was mainly by the tail, with limbs used only by very small animals or at low speeds. Frequency rose with speed but did not differ between sizes. Amplitude did not change with speed but grew with body length. Kinematic efficiency was comparable to fully aquatic mammals, though they are slow swimmers. — https://publish.csiro.au/zo/ZO02036
- Davenport & Sayer 1989 (video of young *C. porosus*): below 0.5 BL/s they use all four limbs with little tail motion. At 0.5–1.6 BL/s tail and limbs work together. Faster swimming (1–2 BL/s) uses travelling waves along body and tail, with the limbs immobile and close to the body. Unlike Fish, they say the wave starts ahead of the tail at much smaller amplitude. The hind-foot webs are much larger than the front ones, and the digits spread on the power stroke. — https://www.thebhs.org/publications/the-herpetological-journal/volume-1-number-8-december-1989/1206-06-observations-on-the-aquatic-locomotion-of-young-salt-water-crocodiles-crocodylus-porosus-schneider
- Manchester thesis on alligator swimming energetics: limbs were held to the side with soles angled toward the body. Hind-limb strokes were used now and then to correct yaw, and "very slow" swimming is limb paddling (citing Manter 1940). Frequency rose with speed and fell with body length. Tail waves are not truly sinusoidal: amplitude rises and wavelength shortens toward the tip. — https://pure.manchester.ac.uk/ws/portalfiles/portal/328566143/FULL_TEXT.PDF
- Wild adults (Watanabe et al. 2013, data loggers, Banana River, Florida): submerged swimming bouts lasted 59 s on average, at 0.31 m/s and a tail-beat frequency of 0.47 Hz. — https://www.int-res.com/abstracts/ab/v18/n1/p1-8/
- Across swimmers in general, tail amplitude is ≈ 0.2 L and speed is about proportional to frequency (not a crocodilian measurement). — https://www.nature.com/articles/s41467-023-41368-6 . Alligator Strouhal numbers sit above the 0.2–0.4 optimum. — https://www.americanscientist.org/article/not-just-going-with-the-flow
- The IUCN Crocodile Specialist Group (CSG) describes the swim as limbs against the body, with an undulating wave from head to tail tip. — https://www.iucncsg.org/pages/Locomotion.html

### 2.2 Floating and resting (question 2)
- Fauna of Australia: crocodilians are denser than water and reach neutral buoyancy by inflating the lungs. Breathing shallowly, they can float for long periods with the waterline constant within a couple of mm just below the eye. When floating, the limbs are held out from the body as stabilisers. — https://www.dcceew.gov.au/sites/default/files/env/pages/dc11235d-8b3b-43f7-b991-8429f477a1d4/files/40-fauna-2a-crocodylia-morphology.pdf , https://www.dcceew.gov.au/sites/default/files/env/pages/dc11235d-8b3b-43f7-b991-8429f477a1d4/files/39-fauna-2a-crocodylia-general.pdf
- IUCN CSG: in the "minimum exposure" posture only the eyes, cranial platform, ears and nostrils lie above the surface, and the nostrils sit on a nasal disc at the snout tip. Floating or very slow animals splay the hind limbs with toes and webs extended. In that posture the head is at the surface while the body hangs almost vertically. — https://iucncsg.org/pages/The-Crocodilian-Body.html , https://www.iucncsg.org/pages/Locomotion.html
- Crocodilian Biology Database: the front and back legs splay out as stabilisers to stop rolling. The hind-foot webbing gives area to push against the water, to hold position and even to move slowly. — http://crocodilian.com/cnhc/cbd-gb7.htm
- Davenport & Sayer 1989: in fresh water only the top of the head is held out; in sea water the whole animal rests at the surface (S3 above).
- Social postures (Garrick & Lang 1977, via a review). The inflated posture, with the body arched and pumped up so much of the back shows, is a dominance or territory signal. The head-emergent tail-arched posture can turn into the head-oblique tail-arched (bellow) posture. Headslaps happen only in water. — https://link.springer.com/rwe/10.1007/978-3-319-55065-7_950 . Raising the snout signals submission. — https://australian.museum/learn/animals/reptiles/estuarine-crocodile/
- Idle sensing: alligators with their face at the air–water line turned their heads, or lunged and bit, toward a single drop of water in total darkness. It did not work when fully submerged or with the head out of the water (Soares 2002, *Nature* 417:241). — https://faculty.washington.edu/chudler/alli.html , https://www.cbc.ca/news/science/alligators-detect-silent-ripples-when-hunting-1.320458
- Drifting: tagged adult *C. porosus* stayed at the surface while travelling and timed trips to the tide. They dived to the riverbed or hauled out when the flow turned against them; 96% of long ocean trips went with the current. — https://researchonline.jcu.edu.au/17325/ , https://www.nature.com/articles/news.2010.282
- Spectacled caimans are mostly immobile, floating with eyes and nostrils above water, or basking partly submerged. — https://www.fao.org/3/T0750E/t0750e0b.htm , https://animaldiversity.org/accounts/Caiman_crocodilus/

### 2.3 Submerging (question 3)
- Lung volume must be cut sharply before a voluntary dive: freely diving *C. porosus* average a specific gravity of 1.028, i.e. slightly negative buoyancy (Wright & Kirshner 1987). — https://cob.silverchair.com/jeb/article-pdf/130/1/433/3281497/jexbio_130_1_433.pdf . They exhale just before diving and the nostrils close tightly. — https://en.wikipedia.org/wiki/Crocodylia
- Uriona & Farmer 2008 (*J Exp Biol* 211:1141): electrodes on juvenile alligators showed the diaphragmaticus, ischiopubis, rectus abdominis and internal intercostals active during head-down dives from a level posture. Pulling the lungs toward the tail moves the centre of buoyancy back and the animal dives. Pushing them forward makes it rise, and pushing them sideways rolls it, all without moving legs or tail. Small weights taped under the jaw made these muscles work harder. — https://www.nationalgeographic.com/science/article/stealthy-alligators-dive-rise-and-roll-by-moving-their-lungs , https://archive.unews.utah.edu/news_releases/how-alligators-rock-and-roll/
- IUCN CSG: raising the spread limbs makes the animal sink backwards quickly with little surface disturbance, and front limbs raised nearly vertical push the head down (S8 above). No source gives a sink rate in cm/s; the timings in the spec are estimates.
- The disappearance order (back first, eyes and nostrils last) follows from what sits highest in the float (S7, S8). It is my inference: no source describes the order directly.
- The nictitating membrane (third eyelid) covers the eyes during dives, and ear flaps close. — https://animaldiversity.org/accounts/Crocodylia/
- Dive depth and length. Wild adult alligators: 72 dives with mean depth 0.5 m and mean length 332 s; the deepest was 3.2 m. Repeated shallow, motionless dives (0.75 m, 310 s) look like sit-and-wait foraging. Escape dives just after release went to 1.4–3.7 m for 17–68 s (S5). Wild *C. johnstoni*: most dive time went to dives < 45 min and < 0.4 m deep; the longest was 119.6 min. — https://www.journals.uchicago.edu/doi/abs/10.1086/425192 . Juvenile alligators averaged 5.9 min, and 11 min after swallowing stones (2.5% of body mass). — https://www.ncbi.nlm.nih.gov/pmc/articles/PMC7671140/

### 2.4 Resurfacing (question 4)
- The rise is the mirror of the dive: lungs shifted toward the head, rising head-up without leg or tail strokes (S14). The nostrils sit on a disc at the snout tip and the eyes on top of the head (S8), so a head-up rise brings the nostrils out first. This is inferred, not observed in a source.
- Most of a crocodilian is under water at rest, so a rise is a few centimetres of vertical travel; forward swimming is not needed. Alligators take a breath every 20–30 min while diving. — https://nationalzoo.si.edu/node/17018

### 2.5 Lunge and ambush (question 5, kid-safe)
- Crittercam on 15 adult wild alligators: 0.49 attacks per hour, 52% success, and twice the capture rate when attacking from under water. An attack was counted as a head-strike or jaw-snap. — https://journals.plos.org/plosone/article?id=10.1371/journal.pone.0083953
- Jump (Davenport & Sayer 1989, as summarised secondhand): hind legs brought forward and webs opened, the tail bent to a right angle to the body, then hind limbs and tail pushed back together to thrust upward. The mouth opens as the snout clears the surface (S3). — https://a-z-animals.com/video/crocodile-explodes-out-of-water-in-gravity-defying-vertical-jump/ . The "2 m jump" in popular articles has no measured source.
- Jaw timing. Caiman (cineradiography, Cleuren & De Vree 1992): gape cycle 300 ms and gape angle 46°, read from a comparison table. — https://journals.biologists.com/jeb/article/210/22/3897/17148/Morphology-and-kinematics-of-feeding-in-hagfish , https://onlinelibrary.wiley.com/doi/abs/10.1002/jmor.1052120205 . Bites come 3–4 per second. Juvenile alligators: maximum gape 35–42 mm, gape speed 0.36–0.38 m/s, feeding bout 0.21–0.23 s, no difference above or under water, and the mouth part-open when approaching prey under water. — https://www.ncbi.nlm.nih.gov/pmc/articles/PMC5192416/
- Long, thin snouts give the jaw tip a high angular speed during sideways head sweeps. Gharials catch fish with lightning-fast lateral swipes, then jerk the head up to reposition the catch. — https://pmc.ncbi.nlm.nih.gov/articles/PMC5522899/table/joa12626-tbl-0001 , https://ielc.libguides.com/sdzg/factsheets/gharial/diet . Kid-safe: snap shut on empty air, never show prey.

### 2.6 On land (question 6)
- Reilly & Elias 1998: in the high walk the femur sits about 55° below horizontal, and it can drop to ≈ 20° in a sprawl. Sprawl and high walk kinematics are within 5–10% of each other, so the sprawl is a "low walk". Treadmill speeds were 0.102–0.195 m/s. — https://ui.adsabs.harvard.edu/abs/1998JExpB.201.2559R
- Alligators across a 1000-fold mass range (*Integr Comp Biol* 2023) all used a trot or diagonal-couplet gait: limb phase 0.30–0.63, duty factor 0.56–0.92, √Froude 0.05–0.48. — https://dx.doi.org/10.1093/icb/icad056
- Hutchinson et al. 2019 (42 animals, 15 species, 0.15–4.35 m/s): asymmetrical gaits (bound, gallop) appear only in crocodiles (Crocodyloidea), with a higher stride frequency and duty factor below 0.5. No alligatoroid truly bounds or gallops, and larger animals use less extreme kinematics. — https://www.nature.com/articles/s41598-019-55768-6 . The RVC press release adds that all can move at about the same top speed, no more than 18 km/h. — https://www.rvc.ac.uk/research/research-centres-and-facilities/structure-and-motion/news/coming-along-in-leaps-and-bounds-crocodiles-can-gallop-but-alligators-can-t-new-study-finds
- Webb & Gans 1982: *C. johnstoni* gallop when released, using a bounding gait that clears rocks and logs. Small animals bound more often, at ≈ 9 SVL/s versus ≈ 1 SVL/s trotting. — https://journals.australian.museum/webb-and-gans-1982-rec-aust-mus-3414-607618/ . In bounding and galloping the spine switches from side-to-side to up-and-down undulation (S25).
- Tail: the high walk lifts the trunk and at least the front half of the tail clear of the ground. — https://crocodilian.com/cnhc/cbd-gb5.htm . The belly crawl keeps chest, belly and tail flat and is the usual way into the water. — https://crocodilian.com/cnhc/cbd-gb4.htm . The tail is ≈ 28% of body mass, and its drag makes both limb pairs work harder to push (Willey et al. 2004). — https://journals.biologists.com/jeb/article/207/3/553/15304/The-tale-of-the-tail-limb-function-and-locomotor
- Lateral sway: a caiman's body moved about 2.5 cm each side of the midline, 3.5% of snout–vent length (trackway study). — https://doc.rero.ch/record/16689/files/PAL_E3678.pdf
- Slide into water: on steep mud banks crocodiles sometimes just slide, limbs dragging, the tail swinging side to side for extra push (S8).

### 2.7 Group differences worth showing (question 7)
- **Caiman** (e.g. spectacled, typically 1.5–2 m): short, rounded snout with a bony ridge between the eyes, and the most static floater (S37). Trot only, never gallops (S29).
- **Alligator**: broad U-shaped snout. Trot only (S25). The touch-sensing domes are on the head and jaws only, whereas crocodiles have them all over the body. — https://www.nationalgeographic.com/science/article/crocodile-faces-are-more-sensitive-than-human-fingertips , https://www.blueplanetaquarium.com/blog/crocodile-caiman-alligator/
- **Crocodile**: V-shaped snout. Small ones can bound and gallop (S25, S30). Saltwater crocs ride currents and are the most aggressive in juvenile tests, with side head-strikes and tail wags. — https://ris.cdu.edu.au/ws/portalfiles/portal/18132920/Brien_ML_etal_2013_THe_good_the_bad_and_the_ugly.pdf
- **Gharial**: very long, thin snout; adult males carry a bulb ("ghara") on the tip. It is the most aquatic, leaving water only to bask and nest, and its weak legs mean belly-sliding on land. — https://nationalzoo.si.edu/animals/gharial . Gharials over ≈ 2 m seem to manage only the belly slide, though young ones up to 10 months were seen to high walk. — https://ielc.libguides.com/sdzg/factsheets/gharial/behavior , https://www.originalwisdom.com/wp-content/uploads/bsk-pdf-manager/2019/03/Singh-and-Bustard_1977_LOCOMOTORY-BEHAVIOUR-DURING-BASKING-AND-SPOOR-FORMATION-IN-THE-GHARIAL.pdf . Swims with the limbs folded; uses sideways strikes (S19). Long-snouted species lift their heads out of the way in fights instead of head-striking (Brien et al.).

### 2.8 Water effects (question 8)
- Deep-water wakes form a V with a half-angle of arcsin(1/3) ≈ 19.47° at any speed. — https://en.wikipedia.org/wiki/Kelvin_wake_pattern . The angle narrows only above a hull Froude number of ≈ 0.5 (Rabaud & Moisy 2013), and crocodiles sit near 0.06. — https://arxiv.org/pdf/1304.2653
- The shortest surface ripples (λ ≈ 1.7 cm) travel at a minimum of ≈ 0.23 m/s; longer gravity ripples are faster. — https://en.wikipedia.org/wiki/Capillary_wave
- A bow wave at the snout, rings when the head breaks or leaves the surface, and the bubble puff at the exhale are my staging choices (E). They are consistent with S8 ("little disturbance") and S15 (exhale before a dive). No source counts bubbles.

---

## 3. Sources
S1 Fish 1984 *Copeia* 1984(4):839–843 · S2 Seebacher, Elsworth & Franklin 2003 *Aust J Zool* 51:15 · S3 Davenport & Sayer 1989 *Herpetol J* 1:356–361 · S4 Univ. of Manchester thesis, alligator swimming kinematics and energetics · S5 Watanabe et al. 2013 *Aquat Biol* 18:1–8 · S6 "Scaling the tail beat frequency and swimming speed in underwater undulatory swimming", *Nat Commun* 2023 · S7 Fauna of Australia 2A, Crocodylia · S8 IUCN CSG pages "Locomotion" and "The Crocodilian Body" · S9 Garrick & Lang 1977 *Am Zool* 17:225, via Springer "Crocodylia Communication" · S10 Crocodilian Biology Database (crocodilian.com) · S11 Soares 2002 *Nature* 417:241 · S12 Campbell et al. 2010 *J Anim Ecol* 79:955 · S13 Wright & Kirshner 1987 *J Exp Biol* 130:433 · S14 Uriona & Farmer 2008 *J Exp Biol* 211:1141 · S15 Wikipedia "Crocodylia"; ADW Crocodylia · S16 Seebacher, Franklin & Read 2005 *Physiol Biochem Zool* · S17 Uriona, Lyon & Farmer 2019 *Integr Org Biol* · S18 Nifong et al. 2014 *PLoS ONE* 9:e83953 · S19 San Diego Zoo gharial diet sheet; *J Anat* table (PMC5522899) · S20 A-Z Animals jump summary (secondary) · S21 Cleuren & De Vree 1992 *J Morphol* 212:141 · S22 "How Doth the Little Crocodilian", *Biology* 2016 5:36 · S23 *Integr Comp Biol* 2023 icad056 · S24 Reilly & Elias 1998 *J Exp Biol* 201:2559 · S25 Hutchinson et al. 2019 *Sci Rep* 9:19302 · S26 doc.rero.ch PAL_E3678 trackway study · S27 crocodilian.com high walk and belly crawl pages · S28 Willey et al. 2004 *J Exp Biol* 207:553 · S29 RVC press release, 17 Dec 2019 · S30 Webb & Gans 1982 *Rec Aust Mus* 34:607 · S31 Smithsonian National Zoo, gharial · S32 San Diego Zoo gharial behaviour; Bustard & Singh 1977 · S33 Kelvin wake pattern · S34 Rabaud & Moisy 2013 *Phys Rev Lett* · S35 Capillary wave · S36 Leitch & Catania 2012 *J Exp Biol* 215:4217 · S37 FAO caiman account; ADW *Caiman crocodilus* · S38 *American Scientist*, "Not Just Going with the Flow" · S39 NT Government, Be Crocwise
