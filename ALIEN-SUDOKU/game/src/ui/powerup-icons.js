/* ============================================================
   Power-up icons: small line drawings in the style of the UI
   icons (dom.js), drawn in currentColor with a soft tinted fill,
   so every lineup's colors carry them. Plus the Salvage Crate
   for the results card (its lid lifts open: styles/powerups.css).
   ============================================================ */

const S = (body) =>
  `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" focusable="false">${body}</svg>`;
const TINT = 'fill="currentColor" fill-opacity="0.2"';

export const PU_ICONS = {
  // A probe hovering over one 3x3 box, its beam on the box.
  probe: S(`<ellipse cx="12" cy="4.6" rx="5" ry="1.7"/><path d="M9.6 3.9a2.4 2.4 0 014.8 0"/>`
    + `<path d="M10 6.6L7.4 13.4h9.2L14 6.6" ${TINT} stroke-opacity="0.75"/>`
    + `<rect x="7.4" y="13.4" width="9.2" height="8.2" rx="1"/><path d="M10.5 13.4v8.2M13.5 13.4v8.2M7.4 16.1h9.2M7.4 18.9h9.2" stroke-width="1.2"/>`),
  // A radar sweep with two blips.
  radar: S(`<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="5" stroke-opacity="0.5" stroke-width="1.3"/>`
    + `<path d="M12 3a9 9 0 016.4 2.6L12 12z" ${TINT} stroke="none"/><path d="M12 12l6.4-6.4"/>`
    + `<circle cx="8.2" cy="15" r="1.4" fill="currentColor" stroke="none"/><circle cx="15.6" cy="15.8" r="1" fill="currentColor" stroke="none"/>`),
  // An energy shield with a hex cell at its heart.
  shield: S(`<path d="M12 2.6l7.6 3v5.6c0 4.8-3.3 8.4-7.6 10.4-4.3-2-7.6-5.6-7.6-10.4V5.6z" ${TINT}/>`
    + `<path d="M12 7.6l3 1.7v3.5L12 14.5l-3-1.7V9.3z"/><path d="M12 14.5v3M9 12.8l-2.2 1.3M15 12.8l2.2 1.3" stroke-width="1.2" stroke-opacity="0.7"/>`),
  // A stopwatch with an ice crystal for a face.
  freeze: S(`<circle cx="12" cy="13.6" r="7.6" ${TINT}/><path d="M10 2.8h4M12 2.8V6M18.2 6.6l1.4-1.4"/>`
    + `<path d="M12 9.6v8M8.5 11.6l7 4M15.5 11.6l-7 4" stroke-width="1.5"/>`),
  // The rival held inside a field.
  stasis: S(`<circle cx="12" cy="12" r="9.6" stroke-dasharray="2.6 2.1"/>`
    + `<path d="M12 6.2c-2.9 0-4.9 2.1-4.9 4.9 0 3 2.4 5.8 4.9 6.8 2.5-1 4.9-3.8 4.9-6.8 0-2.8-2-4.9-4.9-4.9z" ${TINT}/>`
    + `<path d="M9.4 11.1l2 .9M14.6 11.1l-2 .9"/>`),
  // Two chevrons at warp speed, a spark ahead of them.
  warp: S(`<path d="M3.6 6.5L9 12l-5.4 5.5" stroke-opacity="0.6"/><path d="M9.6 5l7 7-7 7" ${TINT}/>`
    + `<path d="M19.8 3.4v3.2M18.2 5h3.2" stroke-width="1.4"/><path d="M18.6 12h2.6" stroke-width="1.4"/>`),
  // A grid caught in a quantum orbit.
  sweep: S(`<rect x="7.2" y="7.2" width="9.6" height="9.6" rx="1.2" ${TINT}/><path d="M12 7.2v9.6M7.2 12h9.6" stroke-width="1.2" stroke-opacity="0.7"/>`
    + `<ellipse cx="12" cy="12" rx="10.4" ry="4.1" transform="rotate(-32 12 12)"/>`
    + `<circle cx="20.1" cy="6.9" r="1.5" fill="currentColor" stroke="none"/><circle cx="3.9" cy="17.1" r="1" fill="currentColor" stroke="none"/>`),
  // The power-up button: a tech core.
  power: S(`<path d="M12 2.4l8.3 4.8v9.6L12 21.6l-8.3-4.8V7.2z" ${TINT}/>`
    + `<path d="M12 7.2l1.35 3.45L16.8 12l-3.45 1.35L12 16.8l-1.35-3.45L7.2 12l3.45-1.35z" fill="currentColor" stroke-width="1.2"/>`),
};

/** <span class="ico pu-ico ..."> with a power-up icon (like dom.js icon()). */
export function puIcon(name, cls = '') {
  const span = document.createElement('span');
  span.className = `ico pu-ico ${cls}`.trim();
  span.innerHTML = PU_ICONS[name] || PU_ICONS.power;
  return span;
}

/** The Salvage Crate: a salvaged alien cargo box. The lid is its own group so it can open.
 *  Colors come from the lineup through classes (styles/powerups.css). */
export const CRATE_SVG = `<svg class="crate-svg" viewBox="0 0 72 64" fill="none" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" focusable="false">
  <defs>
    <linearGradient id="puCrateBody" x1="0" y1="0" x2="0" y2="1"><stop offset="0" class="cr-stop-a"/><stop offset="1" class="cr-stop-b"/></linearGradient>
    <radialGradient id="puCrateGlow" cx="0.5" cy="0.9" r="0.6"><stop offset="0" class="cr-glow-a"/><stop offset="1" class="cr-glow-b"/></radialGradient>
  </defs>
  <ellipse class="crate-glow" cx="36" cy="27" rx="26" ry="16" fill="url(#puCrateGlow)"/>
  <g class="crate-base">
    <path class="cr-shell" d="M9 28h54v26a4 4 0 01-4 4H13a4 4 0 01-4-4z" fill="url(#puCrateBody)" stroke-width="2"/>
    <path class="cr-line" d="M9 36h54" stroke-width="1.5"/>
    <path class="cr-strap" d="M20 28v30M52 28v30" stroke-width="2.5"/>
    <path class="cr-core" d="M36 40.5l4.2 2.4v4.9L36 50.2l-4.2-2.4v-4.9z" stroke-width="1.6"/>
    <circle class="cr-dot" cx="36" cy="45.4" r="1.3"/>
  </g>
  <g class="crate-lid">
    <path class="cr-shell" d="M6 20.5a3 3 0 013-3h54a3 3 0 013 3V28H6z" fill="url(#puCrateBody)" stroke-width="2"/>
    <path class="cr-strap" d="M20 17.5V28M52 17.5V28" stroke-width="2.5"/>
    <path class="cr-handle" d="M30 22.5h12" stroke-width="2.4"/>
  </g>
</svg>`;
