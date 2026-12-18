/* The Entangled lineup (Quantum Entanglements difficulty): beings that exist in two states at
   once. Split and mirrored bodies, ghostly doubles, superposition blur, twins tied by a dashed
   entanglement thread. Iridescent violet, cyan and magenta; hand-drawn SVG, light from the
   top-left. Shared shapes live in defs and are drawn twice with <use>.
   Every id is prefixed "ent-". */
export default {
  key: 'entangled',
  names: ['Twin Spin', 'Probability Wisp', 'Superposition Sprite', 'Wave-Particle Wraith', 'Tunneling Ghost', 'Uncertainty Eye', 'Entangled Pair', 'Qubit Moth', 'Paradox Cat'],
  colors: ['#9B6BFF', '#3FE6FF', '#FFD84A', '#4D7CFF', '#E6DEFF', '#FF5A6E', '#FF4FCB', '#9EF04A', '#FF9A3C'],
  defs: `<linearGradient id="ent-iri" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#5FF4FF"/><stop offset=".5" stop-color="#B47BFF"/><stop offset="1" stop-color="#FF5AD6"/></linearGradient>`
    + `<linearGradient id="ent-thread" gradientUnits="userSpaceOnUse" x1="24" y1="40" x2="40" y2="24"><stop offset="0" stop-color="#5FF4FF"/><stop offset=".5" stop-color="#FFFFFF"/><stop offset="1" stop-color="#FF5AD6"/></linearGradient>`
    + `<radialGradient id="ent-glowC"><stop offset="0" stop-color="#5FF4FF" stop-opacity=".8"/><stop offset="1" stop-color="#5FF4FF" stop-opacity="0"/></radialGradient>`
    + `<radialGradient id="ent-glowM"><stop offset="0" stop-color="#FF5AD6" stop-opacity=".8"/><stop offset="1" stop-color="#FF5AD6" stop-opacity="0"/></radialGradient>`
    + `<radialGradient id="ent-glowV"><stop offset="0" stop-color="#C8A0FF" stop-opacity=".85"/><stop offset="1" stop-color="#B47BFF" stop-opacity="0"/></radialGradient>`
    + `<radialGradient id="ent-twC" cx=".35" cy=".25" r=".9"><stop offset="0" stop-color="#E4FCFF"/><stop offset=".45" stop-color="#8F7BFF"/><stop offset="1" stop-color="#2A1470"/></radialGradient>`
    + `<radialGradient id="ent-twM" cx=".35" cy=".25" r=".9"><stop offset="0" stop-color="#FFE6F8"/><stop offset=".45" stop-color="#A45CF0"/><stop offset="1" stop-color="#3A0E6A"/></radialGradient>`
    + `<radialGradient id="ent-cyan" cx=".4" cy=".3" r=".85"><stop offset="0" stop-color="#F0FFFF"/><stop offset=".45" stop-color="#3FE6FF"/><stop offset="1" stop-color="#0A5A7A"/></radialGradient>`
    + `<radialGradient id="ent-gold" cx=".38" cy=".3" r=".8"><stop offset="0" stop-color="#FFFCE0"/><stop offset=".45" stop-color="#FFD84A"/><stop offset="1" stop-color="#B07A0A"/></radialGradient>`
    + `<radialGradient id="ent-blue" cx=".35" cy=".25" r=".85"><stop offset="0" stop-color="#E0ECFF"/><stop offset=".45" stop-color="#4D7CFF"/><stop offset="1" stop-color="#12207A"/></radialGradient>`
    + `<linearGradient id="ent-wave" gradientUnits="userSpaceOnUse" x1="16" y1="0" x2="62" y2="0"><stop offset="0" stop-color="#4D7CFF"/><stop offset=".6" stop-color="#6FA8FF"/><stop offset="1" stop-color="#A8F4FF"/></linearGradient>`
    + `<radialGradient id="ent-ghostG" cx=".35" cy=".25" r=".9"><stop offset="0" stop-color="#FFFFFF"/><stop offset=".5" stop-color="#E6DEFF"/><stop offset="1" stop-color="#7A68C0"/></radialGradient>`
    + `<linearGradient id="ent-wall" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#2A1260"/><stop offset=".5" stop-color="#4A2A9A"/><stop offset="1" stop-color="#1A0A40"/></linearGradient>`
    + `<radialGradient id="ent-sclera" cx=".42" cy=".38" r=".62"><stop offset="0" stop-color="#FFFFFF"/><stop offset=".7" stop-color="#F0E8FF"/><stop offset="1" stop-color="#B49CE0"/></radialGradient>`
    + `<radialGradient id="ent-iris" cx=".45" cy=".4" r=".6"><stop offset="0" stop-color="#FFE0E6"/><stop offset=".4" stop-color="#FF5A6E"/><stop offset="1" stop-color="#7A0A2A"/></radialGradient>`
    + `<radialGradient id="ent-lid" cx=".35" cy=".25" r=".9"><stop offset="0" stop-color="#E8D8FF"/><stop offset=".45" stop-color="#9B6BFF"/><stop offset="1" stop-color="#2E1070"/></radialGradient>`
    + `<radialGradient id="ent-mag" cx=".35" cy=".25" r=".85"><stop offset="0" stop-color="#FFE0F6"/><stop offset=".45" stop-color="#FF4FCB"/><stop offset="1" stop-color="#7A0A5A"/></radialGradient>`
    + `<radialGradient id="ent-lime" cx=".38" cy=".3" r=".85"><stop offset="0" stop-color="#F4FFE0"/><stop offset=".45" stop-color="#9EF04A"/><stop offset="1" stop-color="#2E6A0A"/></radialGradient>`
    + `<radialGradient id="ent-limeD" cx=".4" cy=".3" r=".85"><stop offset="0" stop-color="#D8FFB0"/><stop offset=".5" stop-color="#5ACB3A"/><stop offset="1" stop-color="#14503A"/></radialGradient>`
    + `<radialGradient id="ent-bloch" cx=".4" cy=".35" r=".6"><stop offset="0" stop-color="#FFFFFF" stop-opacity=".95"/><stop offset="1" stop-color="#E0FFF8" stop-opacity=".35"/></radialGradient>`
    + `<radialGradient id="ent-fuzz" cx=".4" cy=".3" r=".8"><stop offset="0" stop-color="#D8C8FF"/><stop offset=".5" stop-color="#6A3ACC"/><stop offset="1" stop-color="#1E0A50"/></radialGradient>`
    + `<radialGradient id="ent-orng" cx=".35" cy=".28" r=".85"><stop offset="0" stop-color="#FFE8CC"/><stop offset=".45" stop-color="#FF9A3C"/><stop offset="1" stop-color="#9A3A00"/></radialGradient>`
    + `<radialGradient id="ent-ghostV" cx=".6" cy=".3" r=".8"><stop offset="0" stop-color="#F4EEFF" stop-opacity=".95"/><stop offset=".55" stop-color="#B47BFF" stop-opacity=".72"/><stop offset="1" stop-color="#5A2AA0" stop-opacity=".62"/></radialGradient>`
    + `<linearGradient id="ent-box" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#4A2A9A"/><stop offset="1" stop-color="#160642"/></linearGradient>`
    + `<linearGradient id="ent-flap" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#7A5ACC"/><stop offset="1" stop-color="#3A1A80"/></linearGradient>`
    + `<clipPath id="ent-cutL"><rect x="-1" y="-1" width="31" height="66"/></clipPath>`
    + `<clipPath id="ent-cutR"><rect x="36" y="-1" width="29" height="66"/></clipPath>`
    + `<clipPath id="ent-halfL"><rect x="-1" y="-1" width="33" height="66"/></clipPath>`
    + `<clipPath id="ent-halfR"><rect x="32" y="-1" width="33" height="66"/></clipPath>`
    + `<g id="ent-twin" stroke-linejoin="round" stroke-linecap="round"><path d="M27 9.5L23 3.6M37 9.5L41 3.6" fill="none" stroke="#1A0A40" stroke-width="1.6"/><circle cx="23" cy="3.6" r="2" fill="currentColor" stroke="#1A0A40" stroke-width="1"/><circle cx="41" cy="3.6" r="2" fill="currentColor" stroke="#1A0A40" stroke-width="1"/><path d="M32 6.5C40 6.5 45 12 45 18.5C45 21.5 44 23.8 42 25.8C47 27.2 50 29.6 51 32H13C14 29.6 17 27.2 22 25.8C20 23.8 19 21.5 19 18.5C19 12 24 6.5 32 6.5Z" stroke="#1A0A40" stroke-width="2.2"/><ellipse cx="24.5" cy="12" rx="3.4" ry="1.6" transform="rotate(-32 24.5 12)" fill="#fff" opacity=".5"/><ellipse cx="27" cy="17.5" rx="3.3" ry="4.1" fill="#fff" stroke="#1A0A40" stroke-width="1.1"/><ellipse cx="37" cy="17.5" rx="3.3" ry="4.1" fill="#fff" stroke="#1A0A40" stroke-width="1.1"/><circle cx="27.4" cy="16" r="1.8" fill="#120630"/><circle cx="37.4" cy="16" r="1.8" fill="#120630"/><path d="M29 23.2Q32 24.8 35 23.2" fill="none" stroke="#1A0A40" stroke-width="1.2"/><path d="M32 31V26M29.4 28.4L32 25.6L34.6 28.4" fill="none" stroke="currentColor" stroke-width="1.9"/></g>`
    + `<path id="ent-star" d="M32 8L38.8 24.7L56.7 26L42.9 37.6L47.3 55L32 45.5L16.7 55L21.1 37.6L7.3 26L25.2 24.7Z" stroke-linejoin="round"/>`
    + `<path id="ent-ghost" d="M6 36C6 20 14.5 10 26 10C37.5 10 46 20 46 36V53L42 49.5L38 54L34 49.5L30 54L26 49.5L22 54L18 49.5L14 54L10 49.5L6 53Z" stroke-linejoin="round"/>`
    + `<g id="ent-blob" stroke-linejoin="round" stroke-linecap="round"><path d="M11 31.5L8 25M19.5 31L22 24.5" fill="none" stroke="#3A0A30" stroke-width="1.5"/><circle cx="8" cy="25" r="1.9" fill="currentColor" stroke="#3A0A30" stroke-width="1"/><circle cx="22" cy="24.5" r="1.9" fill="currentColor" stroke="#3A0A30" stroke-width="1"/><path d="M8.5 49.5Q7.5 54 10.5 55M15.5 51.5Q15.5 56 18.5 56.2M21.5 49Q23.5 53 26 52.6" fill="none" stroke="#3A0A30" stroke-width="3.4"/><path d="M4.5 42C3.5 35 8.5 30 15.5 30C22.5 30 26.5 35.5 26 42C25.5 48 21 52 15.5 52C10 52 5 48 4.5 42Z" stroke="#3A0A30" stroke-width="2.2"/><ellipse cx="9.2" cy="35.5" rx="2" ry="3.4" transform="rotate(32 9.2 35.5)" fill="#fff" opacity=".5"/><circle cx="17" cy="40" r="5.4" fill="#fff" stroke="#3A0A30" stroke-width="1.1"/><circle cx="19.2" cy="40" r="2.9" fill="#3A0A30"/><circle cx="20" cy="38.9" r="1" fill="#fff"/><path d="M9.5 46.5Q12 48.2 14.5 46.5" fill="none" stroke="#3A0A30" stroke-width="1.2"/></g>`
    + `<path id="ent-cathead" d="M13 44C12 33 15 25 20.5 21L18.5 8L28.5 16C30.8 15.4 33.2 15.4 35.5 16L45.5 8L43.5 21C49 25 52 33 51 44Z" stroke-linejoin="round"/>`,
  symbols: [
    // 1. Twin Spin: one being in two states, spin up and spin down, turning on one axis.
    `<g stroke-linejoin="round" stroke-linecap="round">`
    + `<path d="M5 32A27 6.5 0 0 1 59 32" transform="rotate(-8 32 32)" fill="none" stroke="#1A0A40" stroke-width="4"/>`
    + `<path d="M5 32A27 6.5 0 0 1 59 32" transform="rotate(-8 32 32)" fill="none" stroke="url(#ent-iri)" stroke-width="2.2"/>`
    + `<use href="#ent-twin" fill="url(#ent-twC)" color="#5FF4FF"/>`
    + `<use href="#ent-twin" fill="url(#ent-twM)" color="#FF5AD6" transform="rotate(180 32 32)"/>`
    + `<path d="M59 32A27 6.5 0 0 1 5 32" transform="rotate(-8 32 32)" fill="none" stroke="#1A0A40" stroke-width="4"/>`
    + `<path d="M59 32A27 6.5 0 0 1 5 32" transform="rotate(-8 32 32)" fill="none" stroke="url(#ent-iri)" stroke-width="2.2"/>`
    + `<circle cx="6.8" cy="35.2" r="2.2" fill="#5FF4FF" stroke="#1A0A40" stroke-width="1"/><circle cx="57.2" cy="28.8" r="2.2" fill="#FF5AD6" stroke="#1A0A40" stroke-width="1"/></g>`,

    // 2. Probability Wisp: a flame of maybe, ringed by the dotted cloud of where it could be.
    `<g stroke-linejoin="round" stroke-linecap="round">`
    + `<circle cx="32" cy="34" r="24" fill="url(#ent-glowC)" opacity=".55"/>`
    + `<ellipse cx="32" cy="37" rx="28" ry="9.5" transform="rotate(-20 32 37)" fill="none" stroke="#9FF6FF" stroke-width="2.1" stroke-dasharray="0 3.3"/>`
    + `<ellipse cx="32" cy="37" rx="28" ry="9.5" transform="rotate(20 32 37)" fill="none" stroke="#D8B8FF" stroke-width="2.1" stroke-dasharray="0 3.3"/>`
    + `<path d="M32 3C35 9 42 13 45.5 22C49 31 48.5 43 42 50C38.5 54 35 55.5 32 55.5C29 55.5 25.5 54 22 50C15.5 43 15 33 19 25C21 21 24 19 26 14C27 18 28 20 30 21C29.5 14 30 8 32 3Z" fill="url(#ent-cyan)" stroke="#052A3A" stroke-width="2.2"/>`
    + `<path d="M32 22C36 27 41 32 40.5 40.5C40 46.5 36.5 50.5 32 50.5C27.5 50.5 24 46.5 23.5 41C23 35 27.5 30.5 32 22Z" fill="#E8FFFF" opacity=".42"/>`
    + `<ellipse cx="24.5" cy="25" rx="1.8" ry="5" transform="rotate(24 24.5 25)" fill="#fff" opacity=".5"/>`
    + `<path d="M23.5 35.5Q27.5 31.5 31 35.5Q27.5 39.5 23.5 35.5ZM33 35.5Q36.5 31.5 40.5 35.5Q36.5 39.5 33 35.5Z" fill="#052A3A"/>`
    + `<circle cx="28.4" cy="34.6" r="1.1" fill="#fff"/><circle cx="37.9" cy="34.6" r="1.1" fill="#fff"/>`
    + `<path d="M28 43Q30 44.6 32 43Q34 41.4 36 43" fill="none" stroke="#052A3A" stroke-width="1.4"/>`
    + `<circle cx="32" cy="59" r="1.5" fill="#9FF6FF"/><circle cx="28" cy="61.6" r="1" fill="#9FF6FF"/><circle cx="36.4" cy="61.8" r=".9" fill="#9FF6FF"/>`
    + `<circle cx="12" cy="22" r="1.2" fill="#9FF6FF" opacity=".85"/><circle cx="52.5" cy="17.5" r="1" fill="#D8B8FF" opacity=".8"/><circle cx="54.5" cy="47" r="1.3" fill="#9FF6FF" opacity=".8"/><circle cx="9" cy="47.5" r=".9" fill="#D8B8FF" opacity=".8"/><circle cx="48" cy="7.5" r=".8" fill="#9FF6FF" opacity=".55"/><circle cx="14" cy="10" r=".7" fill="#D8B8FF" opacity=".55"/></g>`,

    // 3. Superposition Sprite: a star imp caught in two places at once (and a third, mostly).
    `<g stroke-linejoin="round" stroke-linecap="round">`
    + `<use href="#ent-star" transform="translate(-5 1) rotate(-9 32 34)" fill="#5FF4FF" stroke="#5FF4FF" stroke-width="4.4" opacity=".45"/>`
    + `<use href="#ent-star" transform="translate(5 -1) rotate(9 32 34)" fill="#FF5AD6" stroke="#FF5AD6" stroke-width="4.4" opacity=".45"/>`
    + `<use href="#ent-star" fill="#3A2402" stroke="#3A2402" stroke-width="7.4"/>`
    + `<use href="#ent-star" fill="url(#ent-gold)" stroke="url(#ent-gold)" stroke-width="4.2"/>`
    + `<ellipse cx="22" cy="27.5" rx="3.4" ry="1.4" transform="rotate(-14 22 27.5)" fill="#fff" opacity=".6"/>`
    + `<path d="M24.5 27.6L29.5 29M39.5 27.6L34.5 29" fill="none" stroke="#3A2402" stroke-width="1.6"/>`
    + `<ellipse cx="27.6" cy="33" rx="2.6" ry="3.6" fill="#2A1A02"/><ellipse cx="36.4" cy="33" rx="2.6" ry="3.6" fill="#2A1A02"/>`
    + `<circle cx="28.4" cy="31.7" r="1" fill="#fff"/><circle cx="37.2" cy="31.7" r="1" fill="#fff"/>`
    + `<path d="M26.5 39Q32 44.5 37.5 39Q32 41.2 26.5 39Z" fill="#2A1A02" stroke="#2A1A02" stroke-width="1"/>`
    + `<path d="M29 40L30 42L31 40.4ZM33 40.4L34 42L35 40Z" fill="#fff"/>`
    + `<ellipse cx="23.5" cy="37.5" rx="2.2" ry="1.2" fill="#FF7A5A" opacity=".5"/><ellipse cx="40.5" cy="37.5" rx="2.2" ry="1.2" fill="#FF7A5A" opacity=".5"/>`
    + `<path d="M8 9l.8 2.2 2.2.8-2.2.8-.8 2.2-.8-2.2-2.2-.8 2.2-.8zM57 11l.7 1.8 1.8.7-1.8.7-.7 1.8-.7-1.8-1.8-.7 1.8-.7z" fill="#9FF6FF"/>`
    + `<path d="M57.5 49l.7 1.8 1.8.7-1.8.7-.7 1.8-.7-1.8-1.8-.7 1.8-.7zM6.5 50l.8 2 2 .8-2 .8-.8 2-.8-2-2-.8 2-.8z" fill="#FFA8EC"/></g>`,

    // 4. Wave-Particle Wraith: a hooded wraith whose body is a wave until it breaks into particles.
    `<g transform="translate(0 4.5)" stroke-linejoin="round" stroke-linecap="round">`
    + `<path d="M17 37C23 29 28 29 33 37C38 45 45 46 49 38C52 32 56 31 60 35" fill="none" stroke="#8FB8FF" stroke-width="1" stroke-dasharray="2 2.4" opacity=".6"/>`
    + `<path d="M25.3 34.7L26.2 33.3L27.1 32.2L27.7 31.3L28.2 30.8L28.5 30.5L28.5 30.4L28.3 30.3L28 30.1L27.9 29.9L28 29.9L28.5 30.2L29.1 30.8L29.9 31.7L30.7 33L31.9 35L33.1 36.8L34.5 38.4L36.1 39.7L37.8 40.7L39.6 41.4L41.6 41.8L43.6 41.6L45.5 41L47.1 39.9L48.6 38.6L49.8 37.1L50.8 35.3L51.7 33.3L52.2 32.3L52.6 31.4L53.1 30.6L53.5 30L53.9 29.5L54.3 29.1L54.7 28.8L55.1 28.6L55.5 28.5L56.1 28.5L56.7 28.6L57.4 28.9L58.2 29.3L59.1 29.9L60.9 28.1L60 27.1L59.1 26.3L58.1 25.6L57.1 25.1L56 24.7L54.8 24.6L53.6 24.7L52.4 25L51.2 25.5L50.1 26.2L49.1 27.1L48.1 28.1L47.2 29.3L46.3 30.7L45.4 32.1L44.6 33.1L43.8 33.7L43.2 34.1L42.8 34.2L42.5 34.1L42.4 34L42.2 33.8L42 33.6L41.6 33.1L41.1 32.5L40.5 31.6L39.9 30.4L39.3 29L38.4 26.9L37.3 25L36.1 23.2L34.6 21.7L32.8 20.4L30.6 19.4L28.3 19L25.8 19.2L23.6 19.8L21.6 20.8L19.7 22.1L18 23.6L16.3 25.3L14.7 27.3Z" fill="url(#ent-wave)" stroke="#0A1240" stroke-width="2"/>`
    + `<path d="M25.9 29.2L26.7 28.5L27.4 28.1L27.9 27.8L28.3 27.7L28.6 27.7L29 27.8L29.5 28.1L30.2 28.6L31 29.5L31.8 30.6L32.6 32.1L33.7 34L34.8 35.6L36 37L37.3 38.2L38.7 39.1L40.2 39.7L41.8 40L43.4 39.9L44.9 39.4L46.3 38.6L47.5 37.5L48.6 36.2L49.6 34.6L50.5 32.7L51 31.6L51.6 30.6L52.2 29.8L52.7 29.1L53.3 28.6" fill="none" stroke="#E8F2FF" stroke-width="1.2" opacity=".55"/>`
    + `<circle cx="62.2" cy="31.6" r="1.4" fill="#A8F4FF"/><circle cx="59.8" cy="36" r="1.1" fill="#A8F4FF"/><circle cx="63" cy="37.5" r=".8" fill="#A8F4FF"/><circle cx="61" cy="25" r=".9" fill="#A8F4FF" opacity=".8"/>`
    + `<path d="M4 33C3 23 9 14 18 12.5C22 12 26 13 29.5 10.5L28.2 16C30 19 30.6 23 29.6 27C28 34 22 39 15 39.5C9 40 4.5 37.5 4 33Z" fill="url(#ent-blue)" stroke="#0A1240" stroke-width="2.2"/>`
    + `<ellipse cx="15.5" cy="27.5" rx="8" ry="8.4" transform="rotate(-10 15.5 27.5)" fill="#050A24" stroke="#0A1240" stroke-width="1.2"/>`
    + `<ellipse cx="16" cy="27.5" rx="7" ry="3.5" fill="url(#ent-glowC)"/>`
    + `<path d="M10 25.6L15 27.2L14 29Q11 28.8 10 25.6ZM22 25.6L17.4 27.2L18.4 29Q21 28.8 22 25.6Z" fill="#E8FFFF"/>`
    + `<path d="M12 33.5L13.2 32.5L14.4 33.5L15.6 32.5L16.8 33.5L18 32.5L19.2 33.5" fill="none" stroke="#5FF4FF" stroke-width=".9" opacity=".8"/>`
    + `<ellipse cx="9" cy="19.5" rx="1.6" ry="3.6" transform="rotate(40 9 19.5)" fill="#fff" opacity=".5"/></g>`,

    // 5. Tunneling Ghost: halfway through a wall it could never climb, and out the other side.
    `<g stroke-linejoin="round" stroke-linecap="round">`
    + `<use href="#ent-ghost" clip-path="url(#ent-cutR)" fill="url(#ent-ghostG)" opacity=".42" stroke="#7A68C0" stroke-width="1.6" stroke-dasharray="2.2 2"/>`
    + `<ellipse cx="41" cy="28" rx="2.4" ry="3.2" fill="#1A0A40" opacity=".35"/>`
    + `<rect x="30" y="3.5" width="6" height="57" rx="1.5" fill="url(#ent-wall)" stroke="#0A0420" stroke-width="1.6"/>`
    + `<path d="M31.6 5.5V58.5M34.4 5.5V58.5" fill="none" stroke="#5FF4FF" stroke-width=".8" stroke-dasharray="3 2" opacity=".75"/>`
    + `<use href="#ent-ghost" clip-path="url(#ent-cutL)" fill="url(#ent-ghostG)" stroke="#2A1A5A" stroke-width="2.2"/>`
    + `<ellipse cx="12" cy="20" rx="2.4" ry="5" transform="rotate(32 12 20)" fill="#fff" opacity=".65"/>`
    + `<ellipse cx="15.5" cy="28" rx="3.2" ry="4.2" fill="#1A0A40"/><ellipse cx="24.5" cy="28" rx="3.2" ry="4.2" fill="#1A0A40"/>`
    + `<circle cx="16.8" cy="26.6" r="1.2" fill="#fff"/><circle cx="25.8" cy="26.6" r="1.2" fill="#fff"/>`
    + `<ellipse cx="20" cy="37.5" rx="2" ry="2.6" fill="#1A0A40"/>`
    + `<ellipse cx="11.5" cy="34" rx="2" ry="1.1" fill="#C8A0FF" opacity=".5"/>`
    + `<path d="M2 59C4 56 6 56 8 59S12 62 14 59S18 56 20 59S24 61.5 26 59S29 57.5 30 59M36 59.3C37 58.6 38 58.6 39 59.3S41 60 42 59.3S44 58.6 45 59.3" fill="none" stroke="url(#ent-iri)" stroke-width="1.4"/></g>`,

    // 6. Uncertainty Eye: the closer you look, the less sure it is where it is looking.
    `<g stroke-linejoin="round" stroke-linecap="round">`
    + `<path d="M31.5 50C30.5 55 33 59.5 37.5 59C41.5 58.5 42 53.5 39 52.5" fill="none" stroke="#2A0A30" stroke-width="5.4"/>`
    + `<path d="M31.5 50C30.5 55 33 59.5 37.5 59C41.5 58.5 42 53.5 39 52.5" fill="none" stroke="#C04A8A" stroke-width="3"/>`
    + `<circle cx="32" cy="30" r="21.5" fill="url(#ent-sclera)" stroke="#2A0A30" stroke-width="2.4"/>`
    + `<path d="M11.5 33Q16 32 18.5 35M13 41Q17 39 20 41.5M52.5 33Q48 32 45.5 35M51 41Q47 39 44 41.5" fill="none" stroke="#FF5AD6" stroke-width=".9" opacity=".6"/>`
    + `<circle cx="32" cy="31" r="13.6" fill="none" stroke="url(#ent-iri)" stroke-width="1.6" stroke-dasharray="1.4 2.2"/>`
    + `<circle cx="32" cy="31" r="10.5" fill="url(#ent-iris)" stroke="#5A0A20" stroke-width="1"/>`
    + `<ellipse cx="27" cy="31" rx="3.6" ry="4.6" fill="#0A3A4A" opacity=".5"/><ellipse cx="37" cy="31" rx="3.6" ry="4.6" fill="#4A0A3A" opacity=".5"/>`
    + `<ellipse cx="32" cy="31" rx="4" ry="5" fill="#12040E"/>`
    + `<circle cx="29.6" cy="27.6" r="1.8" fill="#fff"/><circle cx="34.6" cy="34" r=".9" fill="#fff" opacity=".8"/>`
    + `<path d="M11.1 25A21.5 21.5 0 0 1 52.9 25C45.5 18.5 18.5 18.5 11.1 25Z" fill="url(#ent-lid)" stroke="#2A0A30" stroke-width="2"/>`
    + `<ellipse cx="22" cy="14.5" rx="4" ry="1.4" transform="rotate(-22 22 14.5)" fill="#fff" opacity=".5"/>`
    + `<path d="M19 12.2L15.5 5.6M32 8.5V2M45 12.2L48.5 5.6M25.2 9.6L23.4 3.2M38.8 9.6L40.6 3.2" fill="none" stroke="#2A0A30" stroke-width="2"/>`
    + `<path d="M15 42Q32 53 49 42" fill="none" stroke="#2A0A30" stroke-width="1.2" opacity=".3"/></g>`,

    // 7. Entangled Pair: two halves of one secret, mirrored, tied by a thread no distance can cut.
    `<g stroke-linejoin="round" stroke-linecap="round">`
    + `<circle cx="32" cy="32" r="8" fill="url(#ent-glowV)"/>`
    + `<path d="M25.5 38.5Q27.5 33.5 28 32M36 32Q37 30 38.5 25.5" fill="none" stroke="url(#ent-thread)" stroke-width="1.9" stroke-dasharray="2 1.6"/>`
    + `<path d="M28 32C28 29 31 29 32 32C33 35 36 35 36 32C36 29 33 29 32 32C31 35 28 35 28 32Z" fill="none" stroke="url(#ent-iri)" stroke-width="1.7"/>`
    + `<use href="#ent-blob" fill="url(#ent-mag)" color="#5FF4FF"/>`
    + `<use href="#ent-blob" fill="url(#ent-mag)" color="#FFE0F6" transform="matrix(-1 0 0 1 64 -16)"/>`
    + `<path d="M3.5 33V25.5M1.2 27.8L3.5 25.2L5.8 27.8" fill="none" stroke="#5FF4FF" stroke-width="1.7"/>`
    + `<path d="M60.5 30.5V38M58.2 35.7L60.5 38.3L62.8 35.7" fill="none" stroke="#FF9AE6" stroke-width="1.7"/></g>`,

    // 8. Qubit Moth: wings marked with two Bloch spheres, one state on each side.
    `<g stroke-linejoin="round" stroke-linecap="round">`
    + `<path d="M30 15C27 9 23 6 18.5 5M34 15C37 9 41 6 45.5 5" fill="none" stroke="#1A3A0A" stroke-width="1.3"/>`
    + `<path d="M26.5 10.5L25 12.8M24 8.3L22.6 10.6M21.5 6.6L20.5 9M37.5 10.5L39 12.8M40 8.3L41.4 10.6M42.5 6.6L43.5 9" fill="none" stroke="#1A3A0A" stroke-width="1"/>`
    + `<path d="M30 31C23 32 14 36 12 44C10.5 51 16 55.5 21.5 52C26.5 48.5 29 41 30.5 35ZM34 31C41 32 50 36 52 44C53.5 51 48 55.5 42.5 52C37.5 48.5 35 41 33.5 35Z" fill="url(#ent-limeD)" stroke="#1A3A0A" stroke-width="2"/>`
    + `<path d="M30 24C25 13 15 7 7.5 10C1.5 12.5 1.5 21 5 26C9 31.5 18 33.5 30 29ZM34 24C39 13 49 7 56.5 10C62.5 12.5 62.5 21 59 26C55 31.5 46 33.5 34 29Z" fill="url(#ent-lime)" stroke="#1A3A0A" stroke-width="2"/>`
    + `<path d="M27.5 22C23.5 14 15 9.5 8.5 12C4.5 13.8 4.3 19.5 6.6 23.8M36.5 22C40.5 14 49 9.5 55.5 12C59.5 13.8 59.7 19.5 57.4 23.8" fill="none" stroke="url(#ent-iri)" stroke-width="1.2" opacity=".85"/>`
    + `<circle cx="16" cy="19.5" r="6.4" fill="url(#ent-bloch)" stroke="#1A3A0A" stroke-width="1.2"/><circle cx="48" cy="19.5" r="6.4" fill="url(#ent-bloch)" stroke="#1A3A0A" stroke-width="1.2"/>`
    + `<ellipse cx="16" cy="19.5" rx="6.4" ry="2" fill="none" stroke="#1A3A0A" stroke-width=".8" stroke-dasharray="1.2 1"/><ellipse cx="48" cy="19.5" rx="6.4" ry="2" fill="none" stroke="#1A3A0A" stroke-width=".8" stroke-dasharray="1.2 1"/>`
    + `<path d="M16 19.5L19.2 14.2M48 19.5L44.8 24.8" fill="none" stroke="#2A1470" stroke-width="1.4"/>`
    + `<circle cx="19.4" cy="13.8" r="1.5" fill="#FF5AD6" stroke="#2A1470" stroke-width=".7"/><circle cx="44.6" cy="25.2" r="1.5" fill="#5FF4FF" stroke="#2A1470" stroke-width=".7"/>`
    + `<circle cx="20" cy="45" r="3.8" fill="#2A1470" stroke="#1A3A0A" stroke-width="1"/><circle cx="20" cy="45" r="1.8" fill="#5FF4FF"/><circle cx="44" cy="45" r="3.8" fill="#2A1470" stroke="#1A3A0A" stroke-width="1"/><circle cx="44" cy="45" r="1.8" fill="#FF5AD6"/>`
    + `<path d="M29.2 30C28.6 39 30 47 32 52.5C34 47 35.4 39 34.8 30Z" fill="url(#ent-fuzz)" stroke="#120630" stroke-width="1.5"/>`
    + `<path d="M29.6 35H34.4M29.9 39.5H34.1M30.6 44H33.4" fill="none" stroke="#120630" stroke-width=".9"/>`
    + `<ellipse cx="32" cy="25" rx="3.8" ry="6" fill="url(#ent-fuzz)" stroke="#120630" stroke-width="1.5"/>`
    + `<circle cx="32" cy="17.5" r="3.8" fill="url(#ent-fuzz)" stroke="#120630" stroke-width="1.4"/>`
    + `<circle cx="30.5" cy="17.2" r="1.2" fill="#5FF4FF"/><circle cx="33.5" cy="17.2" r="1.2" fill="#FF5AD6"/></g>`,

    // 9. Paradox Cat: in the box, both here and not here, until someone opens the lid.
    `<g stroke-linejoin="round" stroke-linecap="round">`
    + `<path d="M10 40L2.5 33L9 30.5L17.5 40ZM54 40L61.5 33L55 30.5L46.5 40Z" fill="url(#ent-flap)" stroke="#0A0420" stroke-width="1.8"/>`
    + `<use href="#ent-cathead" clip-path="url(#ent-halfR)" fill="url(#ent-ghostV)" stroke="#B47BFF" stroke-width="1.6" stroke-dasharray="2.4 1.8"/>`
    + `<use href="#ent-cathead" clip-path="url(#ent-halfL)" fill="url(#ent-orng)" stroke="#3A1A02" stroke-width="2.2"/>`
    + `<path d="M21.2 19.6L20.4 12L26.6 16.9Z" fill="#FFB0A0"/><path d="M42.8 19.6L43.6 12L37.4 16.9Z" fill="#F4EEFF" opacity=".5"/>`
    + `<ellipse cx="17.5" cy="25.5" rx="1.8" ry="3.4" transform="rotate(28 17.5 25.5)" fill="#fff" opacity=".5"/>`
    + `<path d="M32 15.6L33.2 19L30.8 22.5L33.2 26L30.8 29.5L33.2 33L30.8 36.5L32 40" fill="none" stroke="url(#ent-iri)" stroke-width="1.4"/>`
    + `<path d="M19 28.5Q23.5 23.8 28 28.5Q23.5 33.2 19 28.5Z" fill="#D8FF6A" stroke="#3A1A02" stroke-width="1.2"/>`
    + `<ellipse cx="23.5" cy="28.5" rx="1" ry="3.4" fill="#1A0A02"/><circle cx="24.6" cy="27" r=".8" fill="#fff"/>`
    + `<ellipse cx="40" cy="28.5" rx="5" ry="3.6" fill="url(#ent-glowV)"/>`
    + `<path d="M37 26L42.5 31.2M42.5 26L37 31.2" fill="none" stroke="#7A3ACC" stroke-width="2"/>`
    + `<path d="M30.2 33.4H33.8L32 35.4Z" fill="#FF7A8A" stroke="#3A1A02" stroke-width=".8"/>`
    + `<path d="M32 35.4Q30 38.2 27.8 36.8" fill="none" stroke="#3A1A02" stroke-width="1.2"/><path d="M32 35.4Q34 38.2 36.2 36.8" fill="none" stroke="#7A3ACC" stroke-width="1.2" stroke-dasharray="1.2 1.2"/>`
    + `<path d="M22 35.6L11.5 33.4M22 37.6L11.5 38.8" fill="none" stroke="#3A1A02" stroke-width="1.1"/>`
    + `<path d="M42 35.6L52.5 33.4M42 37.6L52.5 38.8" fill="none" stroke="#9B6BFF" stroke-width="1.1" stroke-dasharray="1 1.6"/>`
    + `<rect x="10" y="40" width="44" height="21" rx="1.5" fill="url(#ent-box)" stroke="#0A0420" stroke-width="2.2"/>`
    + `<path d="M11.5 41.6H52.5" fill="none" stroke="#7A5ACC" stroke-width="1.1"/>`
    + `<path d="M17 42.2C16.6 39.6 18.4 38.2 21 38.2C23.6 38.2 25.4 39.6 25 42.2Z" fill="url(#ent-orng)" stroke="#3A1A02" stroke-width="1.3"/><path d="M19.8 39.6V41.6M22.2 39.6V41.6" fill="none" stroke="#3A1A02" stroke-width=".9"/>`
    + `<path d="M39 42.2C38.6 39.6 40.4 38.2 43 38.2C45.6 38.2 47.4 39.6 47 42.2Z" fill="url(#ent-ghostV)" stroke="#B47BFF" stroke-width="1.2" stroke-dasharray="1.6 1.2"/>`
    + `<path d="M26.5 46C26.5 51 28.5 53 32 53C35.5 53 37.5 51 37.5 46M32 45V58" fill="none" stroke="url(#ent-iri)" stroke-width="2.1"/></g>`,
  ],
};
