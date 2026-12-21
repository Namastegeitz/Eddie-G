# Power-up design patterns in endless runners, crossing games and arcade action games (for Canopy Crossing)

Research note on method: web search only. Page fetches to subwaysurf.fandom.com, gamedeveloper.com and mariowiki.com failed (those hosts are outside this cloud session's allowed network), so the findings below come from search-engine summaries of those pages and secondary sources. Exact numbers that only appear on fan wikis are marked as such. Several items the brief asked for could not be confirmed and are listed under Gaps rather than filled from memory.

## 1. How the reference games design their power-ups (durations, spawn rates, rarity, upgrades, stacking)

### Takeaway
Across the genre, timed power-ups sit in a short band: roughly 6 s (Pac-Man, level 1) to 10 s (Mario's Star), and up to 25-30 s in endless runners only after paid-with-coins upgrades. The strongest power-ups are the rarest (Jetpack Joyride vehicles are its rarest pickup), and racing/kart games hand out stronger items to players who are further behind. One-hit shields are everywhere. Stacking rules are usually "the bigger effect pauses the smaller one's timer" rather than adding the two together.

### Cited Findings
**Subway Surfers**
- Four power-ups can be upgraded with coins: Coin Magnet, Jetpack, Super Sneakers and 2X Multiplier. Each has six levels. — [Subway Surfers Wiki: Power-Ups](https://subwaysurf.fandom.com/wiki/Power-Ups); [Tom's Guide forum](https://forums.tomsguide.com/faq/how-to-purchase-upgrades-in-subway-surfers.22746/)
- Each upgrade level adds about 5 s of duration. The cap is 30 s, except the Jetpack, which caps at 25 s. — [Subway Surfers Wiki: Power-Ups](https://subwaysurf.fandom.com/wiki/Power-Ups); [Breezewiki mirror](https://breezewiki.discard.no/subwaysurf/wiki/Power-Ups); [Theria Games guide](https://theriagames.com/subway-surfers/guides/power-ups)
- Upgrade prices (wiki) are 500, 1,000, 3,000, 10,000 and 60,000 coins, the same for all four upgradable power-ups. That is a steep, roughly exponential curve. — [Breezewiki mirror of Subway Surfers Wiki](https://breezewiki.discard.no/subwaysurf/wiki/Power-Ups)
- Super Sneakers give a jump boost. The Jetpack gives flight and lets you collect coins in the air. — [Subway Surfers Wiki: Super Sneakers](https://subwaysurf.fandom.com/wiki/Super_Sneakers); [Subway Surfers Wiki: Power-Ups](https://subwaysurf.fandom.com/wiki/Power-Ups)
- Stacking rule: Super Sneakers and Hoverboard timers pause while the Jetpack is active and resume when you land. — [Subway Surfers Wiki: Power-Ups](https://subwaysurf.fandom.com/wiki/Power-Ups)

**Temple Run 2**
- Shield lets you survive one obstacle hit, and upgrades lengthen it. One guide gives +25%/50%/75%/100%/150% duration across the upgrade levels. — [BrowserGamesHQ Temple Run 2 guide](https://browsergameshq.com/blog/temple-run-2-power-ups-guide); [SuperCheats: Abilities](https://www.supercheats.com/temple-run-2/walkthrough/abilities)
- Coin Magnet collects nearby coins automatically, so you do not need to tilt. One guide says its five upgrade levels cost 1,000 to 25,000 coins. — [BrowserGamesHQ](https://browsergameshq.com/blog/temple-run-2-power-ups-guide)
- Boost gives speed and invulnerability while active. Its upgrade adds distance (one source says +50 m per level). — [SuperCheats: Abilities](https://www.supercheats.com/temple-run-2/walkthrough/abilities); [Temple Run Wiki](https://templerun.fandom.com/wiki/Temple_Run_2)
- Gems can temporarily strengthen a power-up, up to 10 times. One example: a level-5 gem shield or magnet adds 10 s. — [Temple Run Wiki: Gems](https://templerun.fandom.com/wiki/Gems)
- Sources disagree on exact percentages and costs, and some pages are old. — [BrowserGamesHQ](https://browsergameshq.com/blog/temple-run-2-power-ups-guide) vs [SuperCheats](https://www.supercheats.com/temple-run-2/walkthrough/abilities)

**Sonic Dash**
- Shield (one hit), Magnet (rings), Head Start (a dash boost at the start of the run), Dash Boost (a burst of speed that destroys everything in your path) and Revive Token (continue once after losing). The shield and magnet last only briefly, and upgrades extend them. No durations in seconds were found. — [Sonic Wiki: Shield](https://sonic.fandom.com/wiki/Shield); [TV Tropes: Sonic Dash](https://tvtropes.org/pmwiki/pmwiki.php/VideoGame/SonicDash); [Wikipedia: Sonic Dash](https://en.wikipedia.org/wiki/Sonic_Dash)

**Jetpack Joyride (vehicles)**
- Vehicle pickups are the rarest collectible, behind coins and slot-machine tokens. — [Giant Bomb: Jetpack Joyride](https://giantbomb.com/wiki/Games/Jetpack_Joyride)
- Vehicle tokens only spawn in the top half of the screen. — [Jetpack Joyride Wiki: Vehicles](https://jetpackjoyride.fandom.com/wiki/Jetpack_Joyride/Vehicles)
- A token gives a random vehicle from the pool (for example Bad As Hog, Lil' Stomper, Profit Bird), excluding S.A.M. Vehicles can be upgraded. — [Halfbrick Help Center](https://halfbrick.helpshift.com/hc/en/4-jetpack-joyride/faq/689-how-do-i-upgrade-vehicles/?p=mac); [Jetpack Joyride Wiki: Vehicles](https://jetpackjoyride.fandom.com/wiki/Jetpack_Joyride/Vehicles)

**Pac-Man (power pellet: the hunter becomes the hunted)**
- Eating a power pellet makes all four ghosts frightened, and Pac-Man can then eat them. Each ghost eaten in a chain doubles the points: 200, 400, 800, 1,600. — [Pac-Man Wiki: Power Pellet](https://pacman.fandom.com/wiki/Power_Pellet); [The Pac-Man Dossier (Game Developer)](https://www.gamedeveloper.com/design/the-pac-man-dossier)
- Frightened time at level 1 is 6 s, ending with 5 flashes as a warning. Levels 2-6 are 5, 4, 3, 2 and 5 s; levels 7-8 are 2 s. One table gives level 9 as 1 s with 3 flashes. — [mrpacman.com power pellet guide](https://mrpacman.com/pacman-power-pellets/); [GitHub Pac-Man frightened table](https://github.com/martinnsanzz/Pac-Man/issues/178)
- At higher levels the duration reaches zero, but ghosts still reverse direction when a pellet is eaten. Sources disagree on the exact level (17, 19 or 21). — [Pac-Man Dossier](https://www.gamedeveloper.com/design/the-pac-man-dossier); [mrpacman.com](https://mrpacman.com/pacman-power-pellets/)

**Super Mario (Star)**
- The Star gives about 10 s of invincibility (10-15 s depending on the game). Its own invincibility theme replaces the stage music while it lasts. — [Mario Wiki (fandom): Star](https://mario.fandom.com/wiki/Star); [Codex Gamicus: Super Star](https://gamicus.fandom.com/wiki/Super_Star); [Super Mario Wiki: Invincibility BGM](https://www.mariowiki.com/Starman_(theme))
- The Star does not protect against pits, lava or the timer running out. Its rules are clear and its limits are environmental. — [Codex Gamicus: Super Star](https://gamicus.fandom.com/wiki/Super_Star)

**Mario Kart (item distribution as rubber-banding)**
- Mario Kart Tour and older games up to Mario Kart Wii choose the item table from your race position when you open the box. Mario Kart 7 battle mode uses the point gap to first place. — [Super Mario Wiki: Mario Kart Tour item probability](https://www.mariowiki.com/Mario_Kart_Tour_item_probability_distributions); [Super Mario Wiki: Mario Kart 7 item probability](https://mariowiki.com/Mario_Kart_7_item_probability_distributions); [Super Mario Wiki: Mario Kart Wii item probability](https://www.mariowiki.com/Mario_Kart_Wii_item_probability_distributions)
- In Mario Kart 8 Deluxe, the odds depend on your distance from the leader, not your rank. Fan wikis put the Spiny (Blue) Shell band at about 5,500-13,000 distance units behind the frontrunner (community-documented, not official). — [Mario Kart Wiki: Spiny Shell](https://mariokart.fandom.com/wiki/Spiny_Shell); [Mario Kart Wiki: Item](https://mariokart.fandom.com/wiki/Item)
- Players far behind can get strong items such as the Bullet Bill, which makes you invincible and drives you forward at great speed. — [Wikipedia: Mario Kart](https://en.wikipedia.org/wiki/Mario_Kart)
- A fan analysis of Mario Kart World footage concluded it uses a position-based system again. — [Nintendo Soup](https://nintendosoup.com/?p=274466)
- Opinion pieces say leaders get weaker pickups and are the Blue Shell's target, and that this can feel "rigged". — [Kotaku](https://kotaku.com/either-im-paranoid-or-mario-kart-8-deluxes-ai-is-cheati-1795819005); [CheatCC](https://www.cheatcc.com/articles/why-mario-kart-s-rubber-band-ai-feels-rigged-not-just-hard/)

**Hades (boon rarity)**
- Rarity is colour-coded, though sources differ slightly on the colours: Common white, Rare blue, Epic purple, Heroic red, Legendary orange, Duo green. — [Prima Games](https://primagames.com/gaming/hades-guide-legendary-heroic-duo-boons); [dbltap](https://www.dbltap.com/posts/hades-boon-rarity-guide-to-standard-and-special-boons-01ek30qqebzt); [GameFAQs thread](https://gamefaqs.gamespot.com/boards/298295-hades/79194906)
- Rarity and boon level are separate. A high-level common boon can beat a low-level rare one. — [Hades game-mechanics guide](https://saschb2b.github.io/game-mechanics/games/hades/boons-and-gods); [Hades Wiki: Boons](https://hades.fandom.com/wiki/Boons)

**Vampire Survivors (evolution as a delayed transformation)**
- To evolve a weapon you need it at max level, plus its matching passive item, and then you must open a qualifying treasure chest. On most stages, only chests from bosses at or after the 10-minute mark count. The base weapon is replaced by the evolved one, and usually only one weapon evolves per chest. — [Twinfinite](https://twinfinite.net/guides/vampire-survivors-evolution-chart/); [Attack of the Fanboy](https://attackofthefanboy.com/guides/vampire-survivors-evolution-chart/); [Steam guide](https://steamcommunity.com/sharedfiles/filedetails/?id=2763945512)

**Peggle (Extreme Fever)**
- "Extreme Fever" comes from the "fever" moments in pachinko. The celebration started as text and fireworks. A rainbow flying across the screen was added, then Beethoven's Ode to Joy. The music began as a joke by designer Brian Rothstein but stayed through development, and PopCap later licensed it. — [PC Gamer: The Making of Peggle](https://www.pcgamer.com/the-making-of-peggle/2/); [Peggle Wiki: Making of Peggle](https://peggle.fandom.com/wiki/Peggle_Deluxe/Making_of_Peggle)
- Peggle Nights added Peggle Master Marina, whose power is a high-risk, high-reward shot. — [Wikipedia: Peggle Nights](https://en.wikipedia.org/wiki/Peggle_Nights)

**Crossy Road (the genre baseline)**
- Crossy Road began as a one-tap game like Flappy Bird. Matt Hall: "Swiping all the time was really fatiguing." — [Thumbsticks](https://www.thumbsticks.com/crossy-road-how-hipster-whale-reinvented-free-to-play/)
- Its success is largely put down to simplicity: straightforward controls and score-chasing. — [GameSpot](https://www.gamespot.com/articles/crossy-road-s-surprising-success-future-secrets-do/1100-6424376/); [Thumbsticks](https://www.thumbsticks.com/crossy-road-how-hipster-whale-reinvented-free-to-play/)
- Only a non-authoritative clone site says Crossy Road has "no confusing power-ups". No developer source confirming a deliberate no-power-up decision was found. — [unblockedgamers.com](https://www.unblockedgamers.com/crossy-road/)

### Inferences
- Duration anchors for Canopy Crossing: arcade "role reversal" and invincibility power-ups run about 6-10 s (Pac-Man 6 s, Star ~10 s). Runners reach 25-30 s only after upgrades. A one-tile hopper is denser per second than a runner, so 4-8 s timed effects (Moonflower 4 s, Dragonfly Dash 5 s) are in the right range. A "predator ally" sequence lasting 3-6 s, with the player still controlling the animal, fits the arcade band.
- Counted charges ("3 big jumps", "block one hit") are the genre's other main unit, alongside seconds. Temple Run 2, Sonic Dash and Subway Surfers all treat a one-hit shield as a basic power-up. Beetle Shell is therefore a familiar, readable pick.
- Rarity tiers: Jetpack Joyride makes its most spectacular power-up (vehicles) its rarest drop. Canopy can do the same, with common utility pickups (Magnet, Nectar Rush) and a rare "cinematic" tier (predator allies, Sky Launch). Hades shows that tiers are easiest to read when each has its own colour.
- Stacking: Subway Surfers' "big effect pauses small effect timers" is a simple, fair rule. If a predator-ally sequence runs while a Moonflower slow is active, pause the Moonflower timer rather than burning it.
- Catch-up weighting (Mario Kart): weighting drops towards struggling players works. For a kids' game it should only ever help, never punish the leader. A Blue Shell equivalent would read as unfair.

### Gaps
- Exact base (level 1) durations for Subway Surfers power-ups, and Hoverboard rules (duration, crash protection, cooldown), could not be confirmed: the wiki fetch was blocked.
- No numeric spawn rate was found for Jetpack Joyride vehicle tokens. The claim that vehicles absorb one hit (the vehicle is destroyed and the player continues on foot) is widely repeated but was not verified here.
- No source was found for Mario Kart roulette spin length or exact per-position percentages, since the Super Mario Wiki tables could not be fetched.
- Super Mario's Star end warning (the music/sound cue before it ends) was not confirmed by any source found.
- No sourced data was found on Alto's Odyssey (wingsuit, magnet, Lotus), Hill Climb Racing, Rayman Jungle Run, Super Mario Run (bubble), Downwell (gem high) or Peggle master powers. Peggle Extreme's specifics were not found either.

## 2. What makes a power-up feel great (role reversal, visible ally or vehicle, transformation, spectacle vs control, anticipation, end warning, audio identity)

### Takeaway
The best-loved power-ups flip a relationship: Pac-Man's hunter becomes the hunted, and Mario's Star makes enemies harmless. They also announce themselves with their own music (Star theme, Ode to Joy), show a clear warning before they end (Pac-Man's flashing ghosts), and are rare enough to feel like an event. A big spectacle works best when the outcome is already safe or decided, as in Peggle's Extreme Fever, so the player can watch without losing control at a dangerous moment.

### Cited Findings
- Role reversal with escalating reward: Pac-Man's pellet turns ghosts into prey, and the doubling chain (200→1,600) rewards being bold while the window is open. — [Pac-Man Dossier](https://www.gamedeveloper.com/design/the-pac-man-dossier); [Pac-Man Wiki: Power Pellet](https://pacman.fandom.com/wiki/Power_Pellet)
- Clear end warning: frightened ghosts flash 5 times at level 1 before returning to normal. The flash count is itself a tuned parameter (3 flashes at higher levels in one table). — [mrpacman.com](https://mrpacman.com/pacman-power-pellets/); [GitHub frightened table](https://github.com/martinnsanzz/Pac-Man/issues/178)
- Audio identity: the Star's theme replaces the stage music for the whole effect, and the stage music resets afterwards. — [Super Mario Wiki: Invincibility BGM](https://www.mariowiki.com/Starman_(theme)); [SmashWiki: Super Star](https://www.ssbwiki.com/Super_Star)
- Spectacle at the moment of success: Peggle's Extreme Fever grew from text and fireworks, to a rainbow across the screen, to Ode to Joy, and the team kept it because of how players reacted. — [PC Gamer: The Making of Peggle](https://www.pcgamer.com/the-making-of-peggle/2/)
- Transformation or vehicle: Bullet Bill turns the kart into an invincible missile on autopilot. The game takes control during the spectacle, and the item is limited to players far behind. — [Wikipedia: Mario Kart](https://en.wikipedia.org/wiki/Mario_Kart)
- Delayed big transformation: Vampire Survivors weapon evolutions need setup (a max-level weapon plus a matching passive) and pay off when a boss chest opens. — [Twinfinite](https://twinfinite.net/guides/vampire-survivors-evolution-chart/)
- Design questions for any power-up: what does it do, how are its effects shown visually and aurally, and what does the player give up to use it (some reduce speed, mobility or available moves)? — [O'Reilly: Level Up! The Guide to Great Video Game Design, ch. 13](https://www.oreilly.com/library/view/level-up-the/9780470688670/ch13.html)
- A time limit can raise tension when the power-up's usefulness depends on achieving other goals while it lasts. — [Eliens, Power-Ups design pattern](https://math.vu.nl/~eliens/demo/pattern-power-ups.html)
- Power-ups create micro-goals: a small reward is always "one good move away". — [PlayAmong: Designing Rewarding Power-ups](https://onlineliveexclusive.github.io/PlayAmong/posts/designing-rewarding-powerups.html) (informal blog)
- Swink defines game feel as "real-time control of virtual objects in a simulated space, with interactions emphasized by polish". He lists five experiences it gives players: aesthetic sensation of control, pleasure of learning a skill, extension of the senses, extension of identity, and interaction with a unique physical reality. — [Wikipedia: Game feel](https://Www.wikipedia.org/wiki/Game_feel); [Game Feel ch. 1 PDF](https://puccjogos.github.io/balanceamento-2017-1s/materiais/GameFeel_Chap1.pdf)

### Inferences
- The "predator chases the hazard away" idea is a third-party version of the Pac-Man role reversal: the threat becomes prey, but someone else does the hunting. Keeping the player in control while the ally acts (the hazard flees and the lane is briefly safe) respects Swink's "real-time control" core. Taking control away entirely, as Bullet Bill does, is a bigger and riskier step, best saved for the rarest tier.
- A cinematic recipe that combines the cited techniques (details in section 6):
  1. Audio sting before the visual: a hawk cry, which is anticipation.
  2. The ally enters from off-screen, on the edge it would come from in nature.
  3. 2-4 frames of hit-stop or a brief slow-motion as it strikes or chases.
  4. A small camera kick towards the action.
  5. The hazard flees off-screen with particles.
  6. A trace stays behind: a feather or dropped leaves, which is permanence.
  7. The ally's own short music layer plays for as long as the area is "protected".
  8. A Pac-Man-style flashing warning plays before the protection ends.
- Pair each cinematic ally with a scoring hook, like Pac-Man's chain (for example, points for each hazard chased off). Then the spectacle also rewards the player instead of being something to sit through.
- Use spectacle-heavy moments when the player is safe (invulnerable during the ally sequence), as in Peggle, where the fever plays after the outcome is decided.

### Gaps
- No primary designer interview on Pac-Man's role-reversal intent (Iwatani) was retrieved, because the Dossier page could not be fetched.
- No measured data (playtest or analytics) was found comparing "spectacle" power-ups with "control" power-ups for retention or enjoyment.

## 3. Readability on a small portrait screen (icons, colour coding, timers, the warning before it runs out, colourblind safety)

### Takeaway
Never show essential state through colour alone. Every power-up needs a unique silhouette or icon, and colour is a secondary cue. Timers and end warnings need a shape, count or motion cue (Pac-Man's flashes), not just a colour change. Rarity colours (as in Hades) work as a secondary layer.

### Cited Findings
- Game Accessibility Guidelines: "Ensure no essential information is conveyed by a colour alone." — [abratabia: Game accessibility guidelines and standards](https://www.abratabia.com/game-accessibility/accessibility-guidelines.php); [IGDA GA-SIG Game Accessibility Top Ten](https://igda-gasig.org/how/game-accessibility-top-ten-se/)
- Xbox Accessibility Guideline 103: never convey information through colour alone; pair it with shape, pattern, text or icons. — [abratabia: Game accessibility guidelines and standards](https://www.abratabia.com/game-accessibility/accessibility-guidelines.php)
- One developer's colourblind redesign gave enemies distinct shapes and border styles, gave power-ups unique icons and patterns, and made UI states use both colour and texture. — [Lion Gaming Zone: colour-blind-friendly games](https://liongamingzone.com/articles/colour-blind-friendly-games/)
- Pac-Man's end warning is a motion/flash cue with a set count (5 flashes at level 1), so it does not depend on hue. — [mrpacman.com](https://mrpacman.com/pacman-power-pellets/)
- Hades separates rarity (colour) from power level (number), showing two independent visual axes. — [Hades game-mechanics guide](https://saschb2b.github.io/game-mechanics/games/hades/boons-and-gods)
- Placement as a readability tool: Jetpack Joyride spawns vehicle tokens only in the top half of the screen, which keeps a consistent "where to look" zone. — [Jetpack Joyride Wiki: Vehicles](https://jetpackjoyride.fandom.com/wiki/Jetpack_Joyride/Vehicles)
- Full-viewport screen shake can trigger motion sickness for some players. — [valdemird: Game feel on the web](https://valdemird.com/blog/game-feel-on-the-web/)

### Inferences
- For a portrait hopper:
  - Show held power-ups as 2 large thumb-reach buttons, each with a unique silhouette (leaf, dragonfly, beetle, flower) and a border style per rarity.
  - Show active effects as a radial ring around the player's animal or the button, emptying as time runs out.
  - In the last ~1-1.5 s, flash the ring and the effect a fixed number of times (3-5), and fade the effect's music layer.
- Show counted charges ("3 big jumps", "1 shield") as pips, not timers.
- Offer a reduced-shake / reduced-flash setting. The predator cinematics rely on camera moves, and some players get motion sick.
- Limit simultaneous active effects shown (for example, at most 2 timers on screen). This matches the 2 held slots and avoids visual noise.

### Gaps
- No source gave mobile-specific minimum icon sizes or touch-target sizes for power-up buttons in games. Platform UI guidelines (Apple HIG / Material) would be the place to check; they were not retrieved.
- No source addressed how long a power-up end warning should be in seconds. Only Pac-Man's flash counts were found.

## 4. Holding/inventory vs instant use; slot count; auto-use vs tap; hoarding risk

### Takeaway
Held power-ups give players a choice, but they invite hoarding: players avoid spending items they lose for good, especially when drops are rare or unpredictable, or the items feel too powerful. The fix is to make drops frequent and predictable, keep slots few, and make not using an item cost something. Many runners avoid the problem entirely by firing power-ups the moment they are picked up.

### Cited Findings
- Loss avoidance: if using something means giving it up for good, many players never use it. Potions and scrolls in RPGs are the classic case. — [Bottomfeeder: Understanding the Player Brain, Pt. 1: Loss Avoidance](https://bottomfeeder.substack.com/p/understanding-the-player-brain-pt)
- A summary of a Design Doc video lists the design causes of hoarding: items too powerful, rare items too rare, and difficulty that doesn't match the items given. The remedy is to reduce anxiety about scarcity. — [Eric Garneau: The gamer urge to hoard items](https://ericcgarneau.substack.com/p/the-gamer-urge-to-hoard-items)
- An indie developer found that unpredictable drops make players feel they must hoard, so they never use consumables at all. — [itch.io developer post](https://itch.io/post/2940880)
- Counterpoint: some "hoarding" is really players being too busy to press the button mid-action. — [Bottomfeeder comments](https://bottomfeeder.substack.com/p/understanding-the-player-brain-pt/comments)
- Opposite failure: when consumables are too plentiful, they stop mattering (S.T.A.L.K.E.R. 2 player complaints). — [Steam discussion](https://steamcommunity.com/app/1643320/discussions/0/594012931508705981)
- Instant-use precedents: in Subway Surfers, Temple Run 2 and Sonic Dash, power-ups such as the magnet, shield and boost start when collected. Sonic Dash's Head Start is used at the start of a run. — [Subway Surfers Wiki: Power-Ups](https://subwaysurf.fandom.com/wiki/Power-Ups); [BrowserGamesHQ](https://browsergameshq.com/blog/temple-run-2-power-ups-guide); [TV Tropes: Sonic Dash](https://tvtropes.org/pmwiki/pmwiki.php/VideoGame/SonicDash)
- Held-item precedent: Mario Kart items are held until fired, and what you get depends on position or distance, so the hold slot is a tactical tool. — [Mario Kart Wiki: Item](https://mariokart.fandom.com/wiki/Item)
- Crossy Road's creator found constant swiping fatiguing and started from one-tap input, which argues against extra input load. — [Thumbsticks](https://www.thumbsticks.com/crossy-road-how-hipster-whale-reinvented-free-to-play/)

### Inferences
- Canopy's plan (hold up to 2, tap to use, a pickup every 14-20 rows) is a frequent, predictable supply, which is the anti-hoarding condition named above. Ways to reduce hoarding further:
  1. When a third power-up is collected with both slots full, the oldest fires automatically (or offer a swap), so a full inventory is never wasted.
  2. Turn power-ups still held at the end of a run into a small fruit or score bonus, so they are never "lost".
  3. Offer an optional "auto-use" mode for young kids.
  4. Fire cinematic predator allies on pickup rather than holding them, since they are rare event moments and should not be saved forever.
- Mixed model: utility power-ups are held and tapped (choice, skill). Rare cinematic allies fire instantly, which guarantees the spectacle is seen and avoids saving them up.
- Two slots match the genre's light input load. More slots would add menu-like decisions in a game whose core is one-tap or swipe.

### Gaps
- No published retention or analytics comparison of held vs instant power-ups in mobile runners was found.
- No data was found on how often children use held items compared with adults.

## 5. Pitfalls (trivialising difficulty, unclear rules, visual noise, pay-to-win criticism, kids and fairness)

### Takeaway
The main risks are:
- power-ups so common or long that the player becomes a "bulletproof maniac";
- unclear limits on what a power-up protects against;
- effect overload;
- monetised power that feels unfair.

Crossy Road's cosmetics-only model is the genre's clearest example of avoiding pay-to-win. Fan commentary about Mario Kart shows that hidden catch-up rules can feel "rigged".

### Cited Findings
- Avoid lots of shields lying around and long-lasting shields; they turn the player into a "bulletproof maniac". — [Medium: Power Ups and How Long Should They Last?](https://medium.com/@sizilstank/power-ups-and-how-long-should-they-last-b2c5418f27) (informal)
- Power-up objects are generally made scarce in game design. — [DiGRA paper](https://dl.digra.org/index.php/dl/article/download/574/574)
- A Game Developer article argues for leaving power-ups out entirely to keep a challenge simple ("Designing for challenge simplicity, or why there are no powerups in Particle Mace"). Only the title and summary were seen. — [Game Developer](https://gamedeveloper.com/design/designing-for-challenge-simplicity-or-why-there-are-no-powerups-in-particle-mace-)
- Lovers in a Dangerous Spacetime's power-up design was "massively influenced by playtesting". The team avoided adding complexity to the controls. — [Game Developer: Game Design Deep Dive: Power-ups in Lovers in a Dangerous Spacetime](https://gamedeveloper.com/design/game-design-deep-dive-power-ups-in-i-lovers-in-a-dangerous-spacetime-i-)
- Unclear limits: the Star does not protect against pits, lava or the timer. These limits have to be learned. — [Codex Gamicus: Super Star](https://gamicus.fandom.com/wiki/Super_Star)
- Perceived unfairness: commentators describe Mario Kart's distribution as making leaders targets and feeling "rigged". — [Kotaku](https://kotaku.com/either-im-paranoid-or-mario-kart-8-deluxes-ai-is-cheati-1795819005); [CheatCC](https://www.cheatcc.com/articles/why-mario-kart-s-rubber-band-ai-feels-rigged-not-just-hard/)
- A Medium analysis argues Mario Kart Tour's rubber-banding conflicts with its monetisation. Only the title was seen. — [Medium: Mario Kart Tour's Rubber-Banding is at Odds with its Monetisation](https://medium.com/game-design-post/mario-kart-tours-rubber-banding-is-at-odds-with-its-monetisation-1f5b43909348)
- Crossy Road has no paywalls, timers or pay-to-win features; all purchases are cosmetic characters. Matt Hall says monetisation can be "enormously restrictive on game design". — [PocketGamer.biz: making of Crossy Road](https://www.pocketgamer.biz/making-of-crossy-road/); [Thumbsticks](https://www.thumbsticks.com/crossy-road-how-hipster-whale-reinvented-free-to-play/)
- Juice can be overdone: Folmer Kelly argued the "juice it" approach can cost immersion, and screen shake can cause motion sickness. — [gdad.wiki: Juice It or Lose It](https://gdad.wiki/wiki/sources/source-juice-it-or-lose-it); [valdemird](https://valdemird.com/blog/game-feel-on-the-web/)
- Subway Surfers' upgrade costs climb steeply, to 60,000 coins for the last level, which ties power-up strength to grind or spending. — [Breezewiki mirror of Subway Surfers Wiki](https://breezewiki.discard.no/subwaysurf/wiki/Power-Ups)

### Inferences
- Canopy already has 14 signature abilities, many of which overlap with planned power-ups (dash, shield, time slow, magnet, invincibility). The biggest trivialisation risk is stacking: an animal with a Shield signature also holding Beetle Shell. Limit to one active protective effect at a time, or have a duplicate turn into a different reward (for example, points).
- Never sell power-ups or power-up upgrades for real money. Following Crossy Road, sell only cosmetics. This also avoids pay-to-win criticism from parents.
- Keep any catch-up weighting invisible and one-directional: more drops after repeated early deaths. There should be no "leader punishment", which kids read as unfair.
- Write each power-up's limits in one short line on its first pickup (for example, "Blocks one bump — not rivers"), so the rules are never unclear.
- Cap screen effects: one cinematic at a time, and queue the others.

### Gaps
- No primary source was found on children's specific perception of fairness with power-ups or rubber-banding.
- No store-policy or regulatory source on paid power-ups in kids' games was retrieved for this note. This may be covered by another research thread.

## 6. Design talks and postmortems on power-up design, game feel and juice

### Takeaway
"Juice it or lose it" (Jonasson & Purho), "The art of screenshake" (Nijman) and Swink's *Game Feel* give a concrete toolkit for cinematic power-up moments. It includes tweening with ease-out, overshoot and bounce, particles, sound, short hit-stop (about 0.1-0.2 s or a few frames), camera kick and permanence. Each should be built as a separate layer that can be switched off.

### Cited Findings
- "Juice it or lose it" (Martin Jonasson and Petri Purho; most sources say GDC Europe 2012, one says 2010) starts from a plain Breakout clone. It adds one effect category at a time: colour, tweening and easing, squash and stretch, sound, particles and screen shake. — [gdad.wiki: Juice It or Lose It](https://gdad.wiki/wiki/sources/source-juice-it-or-lose-it); [gamedesign.gg](https://gamedesign.gg/watch/juice-it-or-lose-it/); [Game Dev Treasure](https://www.richtaur.com/GameDevTreasure/post/juice-it-or-lose-it/)
- In the demo, blocks fall in with ease-out, overshoot ("back") and bounce easing, plus random delays. Each effect can be switched on and off live. — [m4bwav game-juice RESEARCH.md](https://github.com/m4bwav/game-juice/blob/main/skills/juice-principles/RESEARCH.md); [rpgplayground: Making a juicy game](https://rpgplayground.com/research-making-a-juicy-game/)
- Jan Willem Nijman (Vlambeer), "The art of screenshake", INDIGO Classes 2013, lists about 30 game-feel tweaks. They include:
  - a "sleep" (hit-stop) of about 0.2 s on hits;
  - camera kick in the direction of the action (some notes say opposite to shooting);
  - permanence, such as leaving corpses or ejected shells in the world. — [Mary Rose Cook's notes](http://notebook.maryrosecook.com/Theartofscreenshake,JanWillemNijman.html); [artificials.ch: Juice up your game](http://artificials.ch/juice-up-your-game/); [YouTube talk](https://www.youtube.com/watch?v=AJdEqssNZ-U)
- Follow-up experiments found that freezing for a frame or two on deaths, hits or explosions builds impact, as long as players don't consciously notice the freeze. — [Blue Tengu: Art of Screenshake experiments](https://www.bluetengu.com/2014/12/12/art-of-screenshake-experiments/)
- Steve Swink's *Game Feel* (2008/2009) gives the definition and five experiences quoted in section 2. Polish means animation, sound, particles and camera shake. — [Wikipedia: Game feel](https://Www.wikipedia.org/wiki/Game_feel); [arXiv game feel survey](https://arxiv.org/pdf/2011.09201)
- Postmortems specific to power-ups: Lovers in a Dangerous Spacetime (playtesting-led, no added control complexity), Particle Mace (no power-ups, for challenge simplicity) and "How to power up players with upgrades". Titles and summaries were found; full texts were not retrieved. — [Game Developer: Lovers deep dive](https://gamedeveloper.com/design/game-design-deep-dive-power-ups-in-i-lovers-in-a-dangerous-spacetime-i-); [Game Developer: Particle Mace](https://gamedeveloper.com/design/designing-for-challenge-simplicity-or-why-there-are-no-powerups-in-particle-mace-); [Game Developer: How to power up players with upgrades](https://gamedeveloper.com/design/how-to-power-up-players-with-upgrades)
- Scott Rogers's *Level Up!* has a chapter on power-ups with the "what does it do / how is it shown / what's the trade-off" framework. — [O'Reilly: Level Up! ch. 13](https://www.oreilly.com/library/view/level-up-the/9780470688670/ch13.html)
- The Pac-Man Dossier (Jamey Pittman) documents frightened mode, flash counts and per-level difficulty tables (Table A.1 level specs, Table A.2 difficulty specs). — [Game Developer: The Pac-Man Dossier](https://www.gamedeveloper.com/design/the-pac-man-dossier)

### Inferences
- A starting "cinematic budget" for a predator-ally moment, drawn from the talks above. These are suggested values to tune, not sourced numbers:

| Element | Suggested value | Basis |
|---|---|---|
| Audio sting | 0.2-0.4 s before the ally appears | Anticipation |
| Hit-stop at contact | 2-4 frames (~0.03-0.07 s); never more than ~0.2 s | Nijman's ~0.2 s "sleep"; frame-level freeze experiments |
| Camera kick | Small, towards the ally | Nijman |
| Ally entry and hazard exit | Ease-out / overshoot | Juice it or lose it |
| Particles | Leaves or feathers | Juice it or lose it |
| Permanence | A trace left for the rest of the screen | Nijman |
| End warning | Flash 3-5 times | Pac-Man |

- Build every juice layer as its own toggle, as in the Jonasson & Purho demo. This lets the designer A/B test cinematic intensity and gives a natural "reduced motion" accessibility setting.

### Gaps
- The full numbered list of Nijman's ~30 tips was not retrieved; only secondary summaries were.
- The full texts of the Game Developer power-up postmortems were not retrieved, because the host was blocked. Their specific lessons beyond the summaries are unknown.
- No GDC Vault talk specifically about endless-runner power-up tuning (for example, from Kiloo/SYBO, Imangi or Halfbrick) was found in this pass.
