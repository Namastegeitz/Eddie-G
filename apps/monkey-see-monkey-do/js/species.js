// Which animal (or character) each skin is, and the move only it can pull off.
// Every skin is a monkey underneath; the animal skins also move like their
// animal, and the Robo-Monkey, Ghost and Ninja (added 31 Dec 2026) like what
// they are: their own groove between moves (js/signatures.js GROOVES) and a
// signature move (SIGNATURES), shown when you try the skin on, after every
// other round you clear, in the level-complete dance and now and then on the
// title screen. Never while you watch or copy: skins are looks only, and the
// six dance moves look the same on every skin.
// Pure data (tests/unit.mjs checks it in Node).

export const SPECIES = {
  monkey: { name: 'Monkey', move: 'Ooh-Ooh Ah-Ah', how: 'Bounces, scratching its head with one hand and its armpit with the other, then swaps.', dur: 1.9, skins: [] },
  tiger: { name: 'Tiger', move: 'Pounce and Roar', how: 'Wiggles low, pounces and lets out a roar that shakes the stage.', dur: 2.2, skins: ['tiger'] },
  leopard: { name: 'Leopard', move: 'Prowl', how: 'Stalks low and silent, then looks right at you.', dur: 2.2, skins: ['leopard'] },
  snowleopard: { name: 'Snow Leopard', move: 'Mountain Leap', how: 'Leaps high, tail swinging, and lands balanced on one foot.', dur: 2.2, skins: ['snowleopard'] },
  cheetah: { name: 'Cheetah', move: 'Sprint Blur', how: 'Runs on the spot faster than anyone, then skids to a stop.', dur: 2.0, skins: ['cheetah'] },
  zebra: { name: 'Zebra', move: 'Buck Kick', how: 'Kicks both back legs high, twice, with a toss of the head.', dur: 2.0, skins: ['zebra'] },
  giraffe: { name: 'Giraffe', move: 'Treetop Stretch', how: 'Stretches up tall to munch the treetops.', dur: 2.2, skins: ['giraffe'] },
  panda: { name: 'Panda', move: 'Panda Roll', how: 'Plops down, rolls right over and pats its belly.', dur: 2.4, skins: ['panda'] },
  redpanda: { name: 'Red Panda', move: 'Stand Tall', how: 'Rears up with its arms high to look as big as it can.', dur: 2.0, skins: ['redpanda'] },
  raccoon: { name: 'Raccoon', move: 'Wash and Sneak', how: 'Washes its paws, checks nobody is looking, and tiptoes.', dur: 2.4, skins: ['raccoon'] },
  dalmatian: { name: 'Dalmatian', move: 'Tail Chase', how: 'Spins round and round after its own tail.', dur: 2.2, skins: ['dalmatian'] },
  cow: { name: 'Moo Cow', move: 'Over the Moon', how: 'Jumps right over the moon and lands with a thud.', dur: 2.2, skins: ['cow'] },
  dragon: { name: 'Dragon', move: 'Fire Breath', how: 'Rears up on beating wings and breathes fire.', dur: 2.4, skins: ['dragon'] },
  phoenix: { name: 'Phoenix', move: 'Rise from the Ashes', how: 'Curls into an ember, then bursts up in flames.', dur: 2.4, skins: ['phoenix'] },
  unicorn: { name: 'Unicorn', move: 'Rainbow Prance', how: 'Prances, rears up and sparkles from the horn.', dur: 2.2, skins: ['unicorn'] },
  mermonkey: { name: 'Mer-Monkey', move: 'Splash Dive', how: 'Dives with a splash and swims back up on a wave.', dur: 2.2, skins: ['mermonkey'] },
  jazzcat: { name: 'Jazz Cat', move: 'Snap and Slide', how: 'Snaps to the beat, slides away and back, jazz hands.', dur: 2.2, skins: ['jazz'] },
  // not animals, but they move like nobody else too
  robot: { name: 'Robo-Monkey', move: 'Reboot', how: 'Powers down, boots back up one joint at a time and spins its head right round.', dur: 2.4, skins: ['robot'] },
  ghost: { name: 'Ghost', move: 'Vanish and Boo', how: 'Floats up, fades nearly out of sight, then pops back right in front of you: Boo!', dur: 2.4, skins: ['ghost'] },
  ninja: { name: 'Ninja', move: 'Shadow Flip', how: 'Salutes, flips through a puff of smoke, lands without a sound, slices the air and bows.', dur: 2.4, skins: ['ninja'] },
};

const BY_SKIN = new Map();
for (const [id, sp] of Object.entries(SPECIES)) for (const skin of sp.skins) BY_SKIN.set(skin, id);

/** The animal or character a skin is ('monkey' for every skin that moves like a monkey). */
export function speciesFor(skinId) {
  return BY_SKIN.get(skinId) || 'monkey';
}

/** Card text for a skin: its signature move, and whether only it can do it. */
export function signatureText(skinId) {
  const id = speciesFor(skinId);
  const sp = SPECIES[id];
  // short: the skin card has little room on a phone (Wardrobe help has the full list)
  return id === 'monkey' ? '' : `Signature move: ${sp.move}`;
}
