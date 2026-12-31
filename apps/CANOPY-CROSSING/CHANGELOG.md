# **CANOPY CROSSING: CHANGELOG**

What changed for players, newest first. Version numbers follow
`MAJOR.MINOR.PATCH`; every store build also gets a build number (the commit
count, set by the release workflow).

## Unreleased: every animal walks, crocodiles swim, and an angled trail view

- **Every animal's legs move.** Your own animal steps on each hop in its own
  way: cats bound (hind legs push, front legs reach and land first), otters,
  capybaras, gliders and the lemur half-bound, hoofed animals, bears and
  monkeys trot, chimpanzees, bonobos, gorillas and orangutans knuckle-walk,
  walking birds and the pangolin take two steps, toucans, hornbills and
  other hopping birds tuck both feet (one lands a beat after the other),
  the tree kangaroo pushes off with both feet, the sloth and slow loris move
  one limb a hop, frogs sweep their hands back and reach forward to land,
  the chameleon creeps in diagonal pairs and snakes send a wave up their
  coils. Turning on the spot shuffles the feet. The same moves show in the
  bird's-eye view. No foot or hand ever goes through the ground, and every
  leg stays joined at its hip or shoulder. The orangutan now faces straight
  down the trail (its model was made turned a little to one side, so from
  behind it looked to walk crabwise).
- **Crossing animals walk the way they really do**: elephants in a lateral
  walk (left hind, left fore, right hind, right fore), giraffes in same-side
  pairs with a rocking neck, cassowaries in a grounded run, and the tiger in
  a rotary gallop as it charges. Hooves stay flat while planted. Animals
  without a model (mule trains, pygmy hippos, the zebu cart and the simple
  herds) now have legs that step. Snakes and tigers strike out fast, hold
  while they can bite, and draw back.
- **Crocodiles and caimans swim**: a slow sink and an equally slow rise, a
  swimming tail, paddling legs when drifting and legs folded back when
  swimming fast, and a wake.
- **The angled trail view**: a fourth view on the eye button (after the view
  from behind), up and off to the side, looking along the trail at a slant.
- **The desktop shortcut starts a brand-new game** again (the web page
  opened with `#fresh`): it plays in a save of its own, begun again each
  time, so every player's saved game on the device stays as it was.
- Looks only: every level plays exactly as before. Remote switches
  `animal_legs`, `croc_swim`, `angled_view` and `fresh_shortcut`.

## Unreleased: Gold and Diamonds, a saved game for each player, and the Endless Challenge

- **Two currencies.** Gold is earned by playing: 20 for a level's first
  clear, 5 for a replay clear, and 1 for every 10 rows run. Replays, endless
  and daily runs share 250 Gold a day; past that they pay a quarter until
  tomorrow (first clears always pay in full). Weekends and the Gold Doubler
  pay 2x. Gold buys animals (Common 125, Rare 300; Legendary 2,000 or 400
  Diamonds), looks, power-ups and skill upgrades, and opens things early:
  the next locked level for 60 Gold (or 6 Diamonds), a whole jungle for 750
  Gold (or 75 Diamonds). Diamonds are the premium currency: packs of 100,
  550, 1,200 and 3,000 for $0.99, $4.99, $9.99 and $19.99 (test builds say
  "Test purchase - no real money" and charge nothing; Google Play and the
  App Store show their own sheet in the player's currency). Diamonds buy
  Gold (10 = 100, 50 = 550, 120 = 1,400, 300 = 3,750), revives and looks.
  Free Diamonds: 10 for finishing each jungle, 5 on day 7 of daily rewards.
  Shop: new Gold and Diamonds pages; the top bar shows both balances.
- **Berries and Amber become trail pickups you trade.** The Trading Post
  (Shop > Gold, and Trade now on the results card) swaps 20 Berries for 10
  Gold (200 for 110) and 1 Amber for 25 Gold (10 for 275). A jar shows the
  Berries toward the next trade. New pickups on the trail: figs (2 Berries),
  passion fruit (4), mangoes (5) and cacao pods (6), and Amber turns up
  about five times as often. Hazards and level layouts are unchanged: only
  which pickup appears differs.
- **Existing saves convert once, nothing lost**: Amber becomes the same
  number of Diamonds, Berries become Gold at the old shop rate (2 Berries =
  1 Gold), a running Berry Doubler becomes the Gold Doubler, and a copy of
  the old save is kept (`canopy_save.v1.json`). A one-time card on Home
  explains it. Welcome gift: 150 Gold and 10 Diamonds (enough for a first
  animal).
- **Players.** Several people can play on one device, each with their own
  saved game: levels, Gold, Diamonds, Berries, Amber, animals, looks,
  power-ups, the pass and personal settings (left-handed, colour help,
  reduce motion...). Sound and graphics settings stay with the device.
  "Who's playing?" opens from the name on Home's top bar and from Settings >
  Players (switch, add, rename, remove), and when the game opens with two or
  more players (can be turned off). Up to 6 players; names up to 16 letters
  (an empty name becomes "Player 2", a taken one "Maya 2"). The existing save
  becomes Player 1, in the same file. Jungle and animal packs bought with
  money open for every player on the device; Diamonds stay with whoever
  bought them. Removing a player sets their save file aside, never deletes
  it. Names stay on the device (privacy policy updated). Local only: no
  server, no sign-in; the code has a seam for a server later
  (`docs/ACCOUNTS.md`).
- **Endless Challenge: how far can you go?** Each player has a personal
  leaderboard of their best Endless runs (My best runs: top 10 in a jungle or
  across all jungles, with distance, points, animal and date, and a note when
  a revive or power-ups helped). During a run the top of the screen shows the
  best to beat and how far to go, then "NEW BEST!" once you pass it, with
  toasts at 25, 50, 75 and 100 rows and every 50 after. The results card says
  where the run landed ("Your #3 best run... 19 to beat it"); World > Endless
  shows the top 3 and "Beat 120 rows". Older Endless bests become the first
  row of each jungle's board. Runs stay on the device: no online leaderboard
  yet, but each run is saved with what a worldwide board will need
  (`docs/LEADERBOARD.md`). Remote switch `endless_challenge`; tests: phase
  audit `--only=challenge`.
- A look is shown only if this player owns it.
- Remote switches: `player_accounts`, `trading_post`, `diamond_exchange`,
  `early_unlocks`, `more_collectibles`, `free_diamonds`. Tests: phase audit
  `--only=economy` and `--only=accounts`. Report: `docs/ECONOMY.md`.

## Unreleased: look around (neural pilot, gate 0)

- Free look in the 3D views: hold your finger still for a third of a second,
  then drag up or down to tilt the camera from -85° (down at your animal's
  feet) to +85° (up into the canopy and sky). From behind, the camera swings
  around your animal; in first person, looking down shows your own legs and
  feet. Let go and it eases back behind your animal (at once with Reduce
  motion). A quick tap still hops and a swipe still hops that way; a held
  tap that never drags still hops. On a computer: the mouse wheel, a
  right-drag or Page Up/Down; on a gamepad: the right stick. A one-time tip
  explains it a few hops into the first 3D run. Settings > "Look around";
  remote switch `free_look`. Looks only: nothing in the run reads it.
- Neural-rendering pilot (skill `.claude/skills/neural-rendering`), reports in
  `docs/neural/`: gate 0 (`gate0.md`, free look), gate 1 (`baseline.md`, the
  inventory and baseline: 75.03 MB first visit, engine 39.51 MB, game data
  35.19 MB; helpers in `tools/neural/`) and gate 2 (`assessment.md`, the
  rebuild plan; nothing in it is applied until Eddie approves it).

## Unreleased: an easier start

- The game opens on Home, always, and a new player plays straight away: no
  training run first (Eddie's choice). Their first run gives the training's
  welcome gift (250 Berries). The training stays in Settings > Replay the
  tutorial, and switch `training_first` puts it back in front of the first
  Play. Switch `open_home`.
- Home is the live jungle: your next level in 3D from behind, your animal
  waiting at the start while the animals cross, the title and a row with the
  film and what's on at the top, Play, Fly / Endless / Daily, the promo bar
  and the bottom bar. Play (or a tap on the jungle) goes straight into the
  level from behind, after the jungle's first dive story. Low graphics or no
  graphics chip: the planet instead. Switch `live_home`.
- No second intro: right after a jungle's dive story, its facts card no
  longer stops the first run (it is still in Pause > About). Switch
  `dive_replaces_intro`.
- Every run starts in the view from behind (Journey, Endless, Daily, the
  training run, and the jump-in dive lands there). The eye button still
  switches views; Settings > "Start every run" can go back to the last view
  used. Not on a machine without a graphics chip, where 3D is too slow.
  Switch `start_from_behind`.
- The bottom bar (Home, World, Animals, Store, Pass) is on every main screen,
  the screen you are on lit, so anything is one tap away. Switch
  `bottom_bar_everywhere`.
- Settings > "Home layout (preview)": the live jungle, today's earlier home,
  A "Tidy" and C "Level path" (the jungle's levels as stepping stones), while
  choosing. Switch `home_layout_picker`.

## Unreleased: animals that really walk, one elephant, monarchs

- Monarchs only where they really live: the seven American jungles. In
  Africa, Asia, Australia and Madagascar the butterflies keep their own
  species' colours (blue morpho, swallowtail, birdwing, glasswing, owl
  butterfly, the trail's colour), in the same bigger, flapping style.

- **Animals take real steps:** every animal that crosses the lanes now walks with its legs, in all three views. A foot that is down stays where it was put while the body goes over it, then lifts and swings ahead. Each has its own gait: elephants put down one foot at a time, gaur, buffalo, peccaries, boar and dholes trot on diagonal pairs, cassowaries run on two legs, kangaroos push off together and fly, water monitors and caimans bend from side to side with their tail swinging after them, soldier ants walk three legs at a time and land crabs four. Fast animals take longer strides instead of blurring their legs, and an animal that paces back and forth turns round and walks forward each way. The body dips a little as each foot lands.
- **One elephant, not two:** the elephant in the 3D views has been made again. The old one had a head at both ends, so it looked like two elephants pressed together; the new one has one head with its trunk and tusks at the front and a tail at the back.
- **Monarch butterflies:** the butterflies fluttering over the trail and through the jungle are now bright orange monarchs with black veins and white-dotted black edges, paler underneath, about half as big again, beating their wings and gliding now and then. Reduce motion slows their wing beat.
- Nothing about play changes: the animals are exactly where they were, as fast as they were, and your saved game is untouched.

## Unreleased: promo codes

- **A promo code bar on Home:** just above the bottom bar, type a code and tap Redeem. The code **travel** opens every jungle on the planet, free, and a card says how many new jungles you got, with a button straight to World. Capitals and spaces don't matter, and typing it again after an update brings any jungle added since. In the browser the code goes in a text box from the page itself, so a phone's keyboard comes up.
- **Prices stay in the stores:** the Google Play and App Store versions don't show the bar and keep their map packs and prices exactly as they were. The bar is in the free web version, desktop and test builds.
- Your saved game is untouched: the jungles a code opens are kept like ones you opened by playing.

## Unreleased: a livelier view from behind

- **Your animal stands out:** in the view from behind it now has a thin dark outline (like the drawings in the bird's-eye view) and a soft rim of light, so it reads clearly against the jungle, with a proper shadow under its feet that shrinks and fades as it hops up. Small animals like the poison dart frog are a little bigger there.
- **Smoother, sharper 3D on phones and in the browser:** edges in the 3D views are smoothed (2x anti-aliasing at Medium graphics, skipped where a browser has to draw without a graphics chip), and the textures on logs, pads and creatures stay sharp when you see them at a slant.
- **More life in every hop:** a crouch and a long stretch on take-off, a little waddle from side to side, a squash on landing that bounces back past round before it settles, a nod, a flop of the ears and tail, a flutter of wings and a puff of dust where it lands. Turns are snappier. Between hops your animal shifts its weight, glances about now and then, and sways to keep its balance on a log or a turtle; swimmers paddle from side to side.
- **A closer camera:** the view from behind now sits closer and a little steeper, so your animal is about half as big again on screen, with the rows ahead and to the sides still in view. It rises a little with each hop and leans gently into moves to the side; Reduce motion keeps it steady.
- **Softer landing dust:** the puffs are earthy and faint instead of bright.

## Unreleased: a new way in

- **A friendlier home screen:** one big Play button that already knows your next jungle and level (with ten stones showing how far you've got), a "Fly to the planet" card, Endless and Daily side by side, a strip of what's on this week, and a bar along the bottom for Home, World, Animals, Store and Pass, like most phone games. Settings is on the gear. Every button is thumb-sized.
- **The real Earth:** the World globe now shows NASA's pictures of the real planet, with your jungles pinned on it.
- **Free flight:** fly around the planet sightseeing in a supersonic craft, from 0 to 5,000 mph (Mach 6.5). Pick a stop (your jungles, Mount Everest, the Sahara, the Great Barrier Reef, the Grand Canyon, the Nile, Antarctica) and the autopilot takes you there with a fact on arrival, or steer by hand. At full throttle a **MACH 6.6** button lights up in the cockpit; it only turns on when you press it, and easing off the throttle turns it off. Open it from Home, or "Fly there" on World.
- **Jump in:** playing a jungle level now starts with a dive from space: the Earth swings round to your jungle, down through the clouds, over the river where the ten levels are stepping stones, onto a leaf as big as a bed, and your animal shrinks until the grass is taller than trees. 3, 2, 1, HOP! and you land in first person. The whole story plays the first time in each jungle; after that it's a two-second dive. Tap to skip it, or switch it off in Settings ("Jump-in dive"). With Reduce motion on, it fades from step to step instead of zooming.
- Your saved game is untouched.
- **Smaller download:** about 6 MB less to load before you can play in a browser (the 3D models' nearly flat shine and bump pictures are now stored small; the game looks the same).

## Unreleased: richer levels

- **Every level looks better, and each one richer than the last:** the grass is thicker and fuller, with drifts of wildflowers, clover, leafy plants, pebbles and fallen leaves, and its green changes in broad sunlit and shady sweeps instead of one flat colour. Level by level more grows: ferns along the banks from the start, then flowering shrubs, mossy rocks, tall heliconias and fallen logs with mushrooms, more plants and creatures by the paths, and under the canopy more trees, ferns, vines and sunbeams. The light moves on through the day too, from morning white on level 1 to a warm afternoon glow on level 10. Endless runs grow richer the further you go.
- Phones and the web player (Medium graphics) now get the flowers and clover in the grass as well.
- Everything inside the nine columns you hop along stays ankle-high, so nothing new hides what's coming.

## Unreleased: ready for Google Play (1.0.0)

- **Real purchases on Google Play:** Amber, map packs, animal packs, bundles and the Expedition Pass are bought through Google Play's own payment sheet, with prices in your currency. Settings > Restore purchases brings back everything you own after a reinstall. Purchases that are waiting for payment (for example, cash at a shop) unlock as soon as Google Play confirms them.
- **No ads:** the game has no adverts, so there's no Remove Ads item, no "watch a video" buttons and no ads setting.
- **Privacy policy and terms of use** in Settings, readable offline.
- Every jungle still opens by playing: the packs only open jungles sooner.

## Unreleased: three views

- **New view from behind:** tap the eye once to follow your own animal in 3D, from behind and above (it hops, turns, swims, rides logs and wears its shield; under a canopy the camera drops below the leaves). Tap again for first person, and again to fly back up to bird's-eye. Every one of the 50 animals has a 3D body in its own colours and skin.
- **First person sees the whole picture:** the eye sits further back and higher, the view is no longer stretched tall on phones, and the paws, beak and canopy leaves at the screen edges are smaller, so the way ahead is in full view.
- The canopy has a sunlit leafy top, seen from above in the view from behind.

## Unreleased: the 2026-11-27 upgrade

- **Graphics options:** a new **Ultra** setting for strong computers (soft contact shadows, softer sun shadows, sharper 3D), a **Frame rate** choice (Max, 60, or 30 to save battery) and **First-person resolution** (Auto, 100%, 75%, 50%).
- **Smoother from above:** each animal, hazard and pickup is drawn in one go, so the busiest screens send the graphics chip over 80% fewer drawing calls (about 10% faster frames in our tests).
- **Pause when you switch away:** a call, a notification or another app opens the pause menu, so you never come back mid-hop (Settings switch, on).
- **Rating card:** after you clear a level, now and then, the store's own "rate this game" card (at most every four months).
- **Update reminders:** the home screen says when a newer version is out.
- **Optional crash reports** help fix problems (Settings > Send crash reports; no personal data).
- **Credits and licences** in Settings: who made what, and the open-source licences the game uses.
- **Fixed:** memory slowly filling up during long play sessions.
- **Fixed:** the Settings page was a little wider than some phone screens.
- More reliable map-pack downloads on weak connections.

## 2026-11-18

- **High-definition jungles:** every jungle's grass, roads, rivers, canopy and side jungle are far more detailed, in both views.

## 2026-11-17

- Switch view with a tap, a click or the **X** key.

## 2026-11-12

- **Silly faces:** now and then an animal looks right at you and pulls a face.
- **Trade roads** with trucks, market stalls, giraffes, kangaroos, macaws and bees.
- **The Bee and the Giraffe**, a short film (Home screen).

## 2026-11-11

- Detailed 3D creatures and scenery in first person; a live **mini-map**; jumps that follow the ground.

## 2026-11-07

- **Jungles open as you play**, two new jungles (El Yunque, Cardamom Mountains), waterfalls and new creatures.
- Wider first-person view (Wide, Extra wide, Classic).

## 2026-11-06

- **Upgradeable animal skills**, smoother runs, an easier start and a steadier difficulty curve.
- **Calm music** (every song tuned to 528 or 963 Hz), with the classic songs one tap away.
- Beta for phones (web link and Android APK).

## 2026-11-05

- Sharper animals and hazards, 80 themed first-person scenes, a digital globe, realistic logs, caimans and giant red soldier ants carrying cheese.

## 2026-11-04

- **First version:** 50 real animals, 22 real rainforests x 10 levels, bird's-eye and first-person views, Journey, Endless and Daily modes.
