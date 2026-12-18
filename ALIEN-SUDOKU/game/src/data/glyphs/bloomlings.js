/* Bloomlings (Easy, new species #1): flower and plant aliens in the Soft Visitors
   style. Soft colored outlines, gentle gradients, light from the top left;
   every id is prefixed "blm-". */
import { softKit, INK } from './soft-kit.js';

const { url, rg, lg, eyeDefs, eye, happy, blush, smile, mouth, oh, shine, dot } = softKit('blm');

// Two-tone stroke (dark outline, light core) for stems and vines.
const stem = (d, dark, light, w = 4.4) => `<path d="${d}" fill="none" stroke="${dark}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round"/>`
  + `<path d="${d}" fill="none" stroke="${light}" stroke-width="${+(w * 0.48).toFixed(2)}" stroke-linecap="round" stroke-linejoin="round"/>`;
const LEAF_OUT = '#2F8A4E';
const leaf = (d) => `<path d="${d}" fill="${url('leaf')}" stroke="${LEAF_OUT}" stroke-width="1.8" stroke-linejoin="round"/>`;

// Sunflower petals: twelve lenses around the face.
const PETAL = 'M0 -23.5C5.2 -19 5.4 -13 0 -9.5C-5.4 -13 -5.2 -19 0 -23.5Z';
const petals = (cx, cy, k0, fill, stroke, s = 1) => Array.from({ length: 12 }, (_, k) =>
  `<path d="${PETAL}" transform="translate(${cx} ${cy}) rotate(${k * 30 + k0}) scale(${s})" fill="${fill}" stroke="${stroke}" stroke-width="1.6" stroke-linejoin="round"/>`).join('');

export default {
  key: 'bloomlings',
  names: ['Sunnybud', 'Rosebud', 'Toadstool Tot', 'Pumpkin Pip', 'Sproutling', 'Prickle Pal', 'Dingle Bell', 'Tulip Twirl', 'Acorn Cap'],
  colors: ['#FFD95A', '#FF9CC9', '#FF7F86', '#FFAE5C', '#B9EC7A', '#6FD9A6', '#8DB8FF', '#C3A2FF', '#D9A06A'],
  defs: eyeDefs
    + rg('sun', '#FFFBE0', '#FFE066', '#F5BC2E')
    + rg('sunback', '#FFE9A8', '#F7C54A', '#E8A024')
    + rg('seed', '#FFF0D8', '#EDBE84', '#CF9358')
    + rg('rose', '#FFF0F6', '#FFA8CC', '#EE76AA')
    + rg('cap', '#FFECEA', '#FF8D88', '#E5535E')
    + rg('stalk', '#FFFDF7', '#F7EAD3', '#E2C9A0')
    + rg('pump', '#FFF1DE', '#FFB866', '#F08A2E')
    + rg('lime', '#F8FFEC', '#C9F08C', '#92CF55')
    + rg('leaf', '#F0FFF2', '#8FE3A3', '#4DBD6F')
    + rg('cactus', '#F0FFF8', '#8BE2BC', '#46B98B')
    + rg('pot', '#FFEADF', '#F5A782', '#D9784F')
    + rg('bell', '#F4F8FF', '#AACDFF', '#6F9CEE')
    + rg('tulip', '#FAF4FF', '#CDAAFF', '#9B73EC')
    + rg('nut', '#FFF3E2', '#F2C792', '#D49A5C')
    + rg('acorncap', '#E9D2AE', '#B98C5C', '#8C6038')
    + lg('basket', '#E9C99A', '#B98A55'),
  symbols: [
    // 1. Sunnybud: sunflower head, a ring of sunny petals around a toasty face
    stem('M32 44C32.5 50 31.5 55 32 60.5', '#2F8A4E', '#8FE3A3', 4.4)
    + leaf('M32 55C26 49 18.5 48.5 13.5 52C19 58 26.5 58.5 32 55Z')
    + leaf('M32 52C38 46 45.5 45.5 50.5 49C45 55 37.5 55.5 32 52Z')
    + petals(32, 26, 15, url('sunback'), '#C78A1A', 0.93)
    + petals(32, 26, 0, url('sun'), '#C08A1A')
    + `<circle cx="32" cy="26" r="13.2" fill="${url('seed')}" stroke="#A8692F" stroke-width="2"/>`
    + `<circle cx="32" cy="26" r="10.6" fill="none" stroke="#C98A4E" stroke-width="1.1" stroke-dasharray="1.2 2.2" opacity=".8"/>`
    + shine(26.5, 18.5, 4.2, 2, -28)
    + eye(27.3, 25.5, 3.3, 4) + eye(36.7, 25.5, 3.3, 4)
    + blush(23.2, 31, 2.7, 1.6) + blush(40.8, 31, 2.7, 1.6)
    + smile(32, 31, 2.4),

    // 2. Rosebud: a round rose with a swirl of petals for hair, leaves held out like arms
    leaf('M24 48C16 45 9.5 47 6.5 52.5C13 56.5 20.5 54.5 25.5 50.5Z')
    + leaf('M40 48C48 45 54.5 47 57.5 52.5C51 56.5 43.5 54.5 38.5 50.5Z')
    + stem('M32 50V60.5', '#2F8A4E', '#8FE3A3', 4.4)
    + `<path d="M32 51C19.5 51 11 43.5 11 31.5C11 22 15.5 14.5 22 12C22.5 15.5 25 17 28 15.5C29 11.5 31 9.5 33.5 9.5C36.5 9.5 38.5 11.5 39 14.5C42 16.5 45 15.5 46 12.5C51.5 15.5 53 23 53 31.5C53 43.5 44.5 51 32 51Z" fill="${url('rose')}" stroke="#C2457F" stroke-width="2.2" stroke-linejoin="round"/>`
    + `<path d="M33 25.5C28.5 26 26.5 22 29 19.5C31.5 17 36.5 18 36.5 22C36.5 26.5 30 28.5 25.5 26C21.5 23.8 21.5 18.5 24.5 16" fill="none" stroke="#D2559A" stroke-width="1.8" stroke-linecap="round"/>`
    + `<path d="M15.5 25C19 30 25 32 32 32C39 32 45 30 48.5 25" fill="none" stroke="#D2559A" stroke-width="1.6" stroke-linecap="round" opacity=".85"/>`
    + shine(18.5, 22.5, 2.2, 4.6, 24)
    + eye(25.5, 38.5, 3.6, 4.3) + eye(38.5, 38.5, 3.6, 4.3)
    + blush(19.5, 44, 3, 1.8) + blush(44.5, 44, 3, 1.8)
    + mouth(32, 43, 2.8, 3.4),

    // 3. Toadstool Tot: a big spotted cap over a chubby stalk
    `<path d="M19.5 34C18.5 42 17 50 19.5 55C22 59.5 42 59.5 44.5 55C47 50 45.5 42 44.5 34Z" fill="${url('stalk')}" stroke="#B48A5A" stroke-width="2.2" stroke-linejoin="round"/>`
    + `<path d="M5.5 31C5.5 16.5 17 7 32 7C47 7 58.5 16.5 58.5 31C58.5 35 55.5 36.5 51 35.8C42 34.6 22 34.6 13 35.8C8.5 36.5 5.5 35 5.5 31Z" fill="${url('cap')}" stroke="#B53A47" stroke-width="2.2" stroke-linejoin="round"/>`
    + `<circle cx="19.5" cy="18" r="4.6" fill="#FFF8F4" stroke="#E4A7A8" stroke-width="1"/><circle cx="35" cy="13.5" r="3.4" fill="#FFF8F4" stroke="#E4A7A8" stroke-width="1"/>`
    + `<circle cx="46.5" cy="23" r="4.2" fill="#FFF8F4" stroke="#E4A7A8" stroke-width="1"/><circle cx="11.8" cy="27.5" r="2.4" fill="#FFF8F4" stroke="#E4A7A8" stroke-width="1"/><circle cx="29" cy="26" r="2.8" fill="#FFF8F4" stroke="#E4A7A8" stroke-width="1"/><circle cx="53.5" cy="30" r="1.8" fill="#FFF8F4" stroke="#E4A7A8" stroke-width="1"/>`
    + shine(13.5, 19.5, 2, 4, 32, '.6')
    + eye(26.5, 44.5, 3.4, 4.2) + eye(37.5, 44.5, 3.4, 4.2)
    + blush(22, 50.5, 2.6, 1.6) + blush(42, 50.5, 2.6, 1.6)
    + smile(32, 50.5, 2.4),

    // 4. Pumpkin Pip: a plump ribbed pumpkin with a curly vine
    stem('M34 19C36 12 43.5 9 47.5 12C51 14.5 49 19 45.5 18', '#2F8A4E', '#8FE3A3', 3.8)
    + leaf('M30.5 18.5C26 11.5 19 10 14 13C17.5 19.5 24 21.5 30.5 18.5Z')
    + `<path d="M29 22.5C29.5 18.5 30 15.5 31.5 13.5L35.5 14.5C34.5 17 34.5 19.5 35 22.5Z" fill="#9C7A45" stroke="#6E5230" stroke-width="1.6" stroke-linejoin="round"/>`
    + `<ellipse cx="19" cy="39.5" rx="13.5" ry="16.5" fill="${url('pump')}" stroke="#BF611C" stroke-width="2.2"/>`
    + `<ellipse cx="45" cy="39.5" rx="13.5" ry="16.5" fill="${url('pump')}" stroke="#BF611C" stroke-width="2.2"/>`
    + `<ellipse cx="32" cy="39.5" rx="14" ry="18" fill="${url('pump')}" stroke="#BF611C" stroke-width="2.2"/>`
    + shine(25, 27.5, 4, 2, -30)
    + eye(25.5, 39, 3.5, 4.3) + eye(38.5, 39, 3.5, 4.3)
    + blush(19, 45, 3, 1.8) + blush(45, 45, 3, 1.8)
    + mouth(32, 44.5, 3, 3.4),

    // 5. Sproutling: a little bean that just sprouted two leaves
    stem('M32 30V18', '#2F8A4E', '#8FE3A3', 4.2)
    + leaf('M31.5 19C27 9.5 17 6 8.5 9.5C11.5 19 21.5 23.5 31.5 19Z')
    + leaf('M32.5 18C36.5 10.5 45 7.5 52 10.5C49.5 18 41 21.5 32.5 18Z')
    + `<path d="M31 18.5C25 14.5 18 12 12 11M33.5 17.6C38.5 14.5 44 12.6 49 12" fill="none" stroke="#3FA060" stroke-width="1.2" stroke-linecap="round" opacity=".7"/>`
    + `<path d="M32 27C43.5 27 50.5 34 50.5 43C50.5 52.5 42.5 58 32 58C21.5 58 13.5 52.5 13.5 43C13.5 34 20.5 27 32 27Z" fill="${url('lime')}" stroke="#5E9A2E" stroke-width="2.2"/>`
    + shine(22.5, 33.5, 4.4, 2.1, -30)
    + eye(25.5, 42.5, 3.8, 4.6) + eye(38.5, 42.5, 3.8, 4.6)
    + blush(19, 48.5, 3.2, 1.9) + blush(45, 48.5, 3.2, 1.9)
    + oh(32, 49.5, 1.9),

    // 6. Prickle Pal: a cactus in a terracotta pot, arms up, a flower on top
    `<path d="M23 37H16.5C13 37 11 34.5 11 31V23.5C11 21 13 19.5 15 19.5C17 19.5 19 21 19 23.5V29H23Z" fill="${url('cactus')}" stroke="#2A8A64" stroke-width="2" stroke-linejoin="round"/>`
    + `<path d="M41 31H47.5C51 31 53 28.5 53 25V17.5C53 15 51 13.5 49 13.5C47 13.5 45 15 45 17.5V23H41Z" fill="${url('cactus')}" stroke="#2A8A64" stroke-width="2" stroke-linejoin="round"/>`
    + `<rect x="21.5" y="12" width="21" height="38" rx="10.5" fill="${url('cactus')}" stroke="#2A8A64" stroke-width="2.2"/>`
    + `<path d="M25.5 17.5l-1.6-1.2M38.5 17.5l1.6-1.2M23.5 40l-1.8.2M40.5 40l1.8.2M14 24.5l-1.6-.6M50 18.5l1.6-.6" stroke="#2A8A64" stroke-width="1.2" stroke-linecap="round"/>`
    + shine(26, 19.5, 1.8, 4, 0, '.7')
    + `<circle cx="28" cy="11" r="3" fill="#FFB8D6" stroke="#D2608E" stroke-width="1.2"/><circle cx="36" cy="11" r="3" fill="#FFB8D6" stroke="#D2608E" stroke-width="1.2"/><circle cx="32" cy="7.5" r="3" fill="#FFB8D6" stroke="#D2608E" stroke-width="1.2"/><circle cx="32" cy="10.5" r="2" fill="#FFE27A" stroke="#D2A03A" stroke-width="1"/>`
    + `<rect x="16" y="46" width="32" height="6" rx="2.5" fill="${url('pot')}" stroke="#A8532F" stroke-width="2"/>`
    + `<path d="M19 52H45L42.5 60.5H21.5Z" fill="${url('pot')}" stroke="#A8532F" stroke-width="2" stroke-linejoin="round"/>`
    + eye(27.5, 29, 3.1, 3.9) + eye(36.5, 29, 3.1, 3.9)
    + blush(24.5, 35, 2.3, 1.4) + blush(39.5, 35, 2.3, 1.4)
    + smile(32, 34.5, 2.2),

    // 7. Dingle Bell: a bluebell hanging from its arched stem
    stem('M13 60.5C10.5 40 14.5 15 30 8.5C37.5 5.5 42 9 40 16.5', '#2F8A4E', '#8FE3A3', 4)
    + leaf('M13.5 47C5.5 44 3.5 35.5 6 30C12.5 33.5 15.5 40.5 13.5 47Z')
    + `<path d="M39 17C29.5 17 24.5 25 24.5 34.5C24.5 40.5 22.5 44.5 19.5 47.5C23.5 50.5 26.5 48.5 28.5 51C30.5 53.5 33.5 51.5 35.5 53C37.5 54.5 41 54.5 43 53C45 51.5 48 53.5 50 51C52 48.5 55 50.5 59 47.5C56 44.5 54 40.5 54 34.5C54 25 48.5 17 39 17Z" fill="${url('bell')}" stroke="#4570C0" stroke-width="2.2" stroke-linejoin="round"/>`
    + `<path d="M34.5 17.8L36.5 14.5L39 16.5L41.5 14.5L43.5 17.8Z" fill="${url('leaf')}" stroke="${LEAF_OUT}" stroke-width="1.5" stroke-linejoin="round"/>`
    + shine(30, 24.5, 2, 4.4, 22)
    + eye(33.8, 34, 3.3, 4.1) + eye(44.2, 34, 3.3, 4.1)
    + blush(29.5, 40, 2.6, 1.6) + blush(48.5, 40, 2.6, 1.6)
    + smile(39, 40, 2.2),

    // 8. Tulip Twirl: a three-petal tulip cup on a stem with two long leaves
    stem('M32 46V60.5', '#2F8A4E', '#8FE3A3', 4.2)
    + leaf('M31 60.5C22 58.5 15 52.5 13.5 43.5C21 45.5 28 51 31 60.5Z')
    + leaf('M33 60.5C42 58.5 49 52 50.5 43C43 45 36 51 33 60.5Z')
    + `<path d="M14.5 12C18.5 14 21.5 17.5 23 21.5C25 15 28 10.5 32 7.5C36 10.5 39 15 41 21.5C42.5 17.5 45.5 14 49.5 12C52.5 20 52.5 31 48 38.5C44.5 44.5 38.5 47.5 32 47.5C25.5 47.5 19.5 44.5 16 38.5C11.5 31 11.5 20 14.5 12Z" fill="${url('tulip')}" stroke="#6A48B8" stroke-width="2.2" stroke-linejoin="round"/>`
    + `<path d="M23 21.5C23.5 28 27 31.5 32 31.5C37 31.5 40.5 28 41 21.5" fill="none" stroke="#8461CF" stroke-width="1.6" stroke-linecap="round"/>`
    + shine(18.5, 24, 1.9, 4.6, 12)
    + eye(26.5, 36.5, 3.2, 3.9) + eye(37.5, 36.5, 3.2, 3.9)
    + blush(21.5, 41.5, 2.6, 1.5) + blush(42.5, 41.5, 2.6, 1.5)
    + smile(32, 41.5, 2.2),

    // 9. Acorn Cap: a round acorn in a woolly little cap with a leaf on top
    `<path d="M12.5 29C12.5 44.5 21 55.5 32 60C43 55.5 51.5 44.5 51.5 29Z" fill="${url('nut')}" stroke="#A86E36" stroke-width="2.2" stroke-linejoin="round"/>`
    + `<path d="M10 29C10 19 19.5 12.5 32 12.5C44.5 12.5 54 19 54 29C54 32.5 51.5 33.8 48 33.2C38 31.6 26 31.6 16 33.2C12.5 33.8 10 32.5 10 29Z" fill="${url('acorncap')}" stroke="#6A4426" stroke-width="2.2" stroke-linejoin="round"/>`
    + `<path d="M16 25.5q2.2-2.6 4.4 0q2.2-2.6 4.4 0q2.2-2.6 4.4 0q2.2-2.6 4.4 0q2.2-2.6 4.4 0q2.2-2.6 4.4 0q2.2-2.6 4.4 0M19.5 19.5q2.2-2.6 4.4 0q2.2-2.6 4.4 0q2.2-2.6 4.4 0q2.2-2.6 4.4 0q2.2-2.6 4.4 0" fill="none" stroke="#7A5232" stroke-width="1.1" stroke-linecap="round" opacity=".8"/>`
    + stem('M32 13C31.5 9 33 6 36 5', '#6A4426', '#B98C5C', 3.6)
    + leaf('M35 7C38.5 2 45.5 1.5 48.5 4.5C45 9 39 9.5 35 7Z')
    + shine(20.5, 37.5, 2.2, 4.4, 18)
    + eye(25.5, 42, 3.6, 4.4) + eye(38.5, 42, 3.6, 4.4)
    + blush(19.5, 48, 3, 1.8) + blush(44.5, 48, 3, 1.8)
    + smile(32, 48, 2.4),
  ],
};
