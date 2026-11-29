// Learn mode: the board lights the next key, you press it, it moves on.
// A wrong key costs a miss (and the real board's error beep), never the song.
// Pure: the app feeds it key presses and draws what it returns.

export function createLesson(keys) {
  return { keys: keys.slice(), pos: 0, misses: 0, done: keys.length === 0 };
}

export const nextKey = (lesson) => (lesson.done ? -1 : lesson.keys[lesson.pos]);

// Returns 'ok' (right key, more to go), 'done' (right key, last one),
// 'miss' (wrong key) or 'idle' (lesson already finished).
export function press(lesson, k) {
  if (lesson.done) return 'idle';
  if (k !== lesson.keys[lesson.pos]) { lesson.misses++; return 'miss'; }
  lesson.pos++;
  if (lesson.pos >= lesson.keys.length) { lesson.done = true; return 'done'; }
  return 'ok';
}

// 3 stars: no misses or one slip per 20 notes; 2 stars: up to one in 6.
export function starsFor(misses, total) {
  if (total <= 0) return 0;
  if (misses <= Math.floor(total / 20)) return 3;
  if (misses <= Math.ceil(total / 6)) return 2;
  return 1;
}
