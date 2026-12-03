/* The Visitors' ship (ui/encounter.js), also rasterized by the Deep Field for background traffic
   and the Visitors' faces. One <g class="enc-visitor v v-<mood>"> per mood. */

/** The ship: hull, rim lights, glass dome with a visitor looking out. */
export const SHIP_SVG = `<svg class="enc-ship-svg" viewBox="0 0 480 300" aria-hidden="true">
  <defs>
    <radialGradient id="encs-glow" cx="50%" cy="50%" r="50%">
      <stop offset="0%" stop-color="#9ff6ff" stop-opacity="0.75"/><stop offset="60%" stop-color="#5ff0ff" stop-opacity="0.18"/><stop offset="100%" stop-color="#5ff0ff" stop-opacity="0"/>
    </radialGradient>
    <linearGradient id="encs-hull" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#e9f1ff"/><stop offset="35%" stop-color="#a9b8d6"/><stop offset="60%" stop-color="#5e6c90"/><stop offset="100%" stop-color="#2a3150"/>
    </linearGradient>
    <linearGradient id="encs-band" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#3b4468"/><stop offset="100%" stop-color="#171b33"/>
    </linearGradient>
    <linearGradient id="encs-under" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#3a4266"/><stop offset="100%" stop-color="#11142a"/>
    </linearGradient>
    <radialGradient id="encs-dome" cx="40%" cy="30%" r="75%">
      <stop offset="0%" stop-color="#f4ffff" stop-opacity="0.95"/><stop offset="35%" stop-color="#9df3ff" stop-opacity="0.65"/><stop offset="100%" stop-color="#2a8fb8" stop-opacity="0.55"/>
    </radialGradient>
    <radialGradient id="encs-core" cx="50%" cy="50%" r="50%">
      <stop offset="0%" stop-color="#ffffff"/><stop offset="45%" stop-color="#b9fbff"/><stop offset="100%" stop-color="#39d8ff" stop-opacity="0"/>
    </radialGradient>
    <linearGradient id="encs-alien" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#9dffb8"/><stop offset="100%" stop-color="#3fb36f"/>
    </linearGradient>
    <linearGradient id="encs-hull-soft" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#fff4fb"/><stop offset="45%" stop-color="#ffc6e4"/><stop offset="100%" stop-color="#b98ad9"/>
    </linearGradient>
    <linearGradient id="encs-hull-hostile" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#9aa0aa"/><stop offset="40%" stop-color="#4a4f5a"/><stop offset="100%" stop-color="#16181d"/>
    </linearGradient>
    <linearGradient id="encs-hull-gnarly" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#7a2a33"/><stop offset="45%" stop-color="#3d0f16"/><stop offset="100%" stop-color="#120305"/>
    </linearGradient>
    <radialGradient id="encs-skin-soft" cx="40%" cy="35%" r="70%"><stop offset="0%" stop-color="#ffe3f1"/><stop offset="100%" stop-color="#ff9cc9"/></radialGradient>
    <linearGradient id="encs-skin-hostile" x1="0" y1="0" x2="0" y2="1"><stop offset="0%" stop-color="#b8c0cc"/><stop offset="100%" stop-color="#5d6676"/></linearGradient>
    <linearGradient id="encs-skin-gnarly" x1="0" y1="0" x2="0" y2="1"><stop offset="0%" stop-color="#8fae5a"/><stop offset="100%" stop-color="#3c4f22"/></linearGradient>
    <radialGradient id="encs-skin-cadet" cx="40%" cy="32%" r="72%"><stop offset="0%" stop-color="#ffd0ea"/><stop offset="55%" stop-color="#ff6fbb"/><stop offset="100%" stop-color="#d42a86"/></radialGradient>
    <linearGradient id="encs-hull-cadet" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#e8fdff"/><stop offset="40%" stop-color="#7fe9f5"/><stop offset="100%" stop-color="#2a3a8a"/>
    </linearGradient>
  </defs>
  <ellipse cx="240" cy="168" rx="230" ry="110" fill="url(#encs-glow)"/>
  <path d="M152 132 Q156 46 240 40 Q324 46 328 132 Z" fill="url(#encs-dome)" stroke="#d9fbff" stroke-opacity="0.7" stroke-width="3"/>
  <g class="enc-visitor v v-normal" opacity="0.9">
    <path d="M240 64 C214 64 200 84 202 104 C204 122 222 134 240 140 C258 134 276 122 278 104 C280 84 266 64 240 64 Z" fill="url(#encs-alien)" stroke="#1d5a3a" stroke-width="3"/>
    <path d="M214 98 C220 88 234 90 236 102 C232 112 218 112 214 98 Z" fill="#06140d"/>
    <path d="M266 98 C260 88 246 90 244 102 C248 112 262 112 266 98 Z" fill="#06140d"/>
    <ellipse class="enc-eye-shine" cx="222" cy="97" rx="3.5" ry="2.5" fill="#ffffff"/>
    <ellipse class="enc-eye-shine" cx="252" cy="97" rx="3.5" ry="2.5" fill="#ffffff"/>
    <path d="M232 126 Q240 129 248 126" fill="none" stroke="#1d5a3a" stroke-width="2.5" stroke-linecap="round"/>
  </g>
  <g class="enc-visitor v v-soft">
    <circle cx="240" cy="102" r="38" fill="url(#encs-skin-soft)" stroke="#c45a8f" stroke-width="3"/>
    <circle cx="224" cy="98" r="9" fill="#3a2040"/><circle cx="256" cy="98" r="9" fill="#3a2040"/>
    <circle cx="227" cy="94" r="3.5" fill="#fff"/><circle cx="259" cy="94" r="3.5" fill="#fff"/>
    <ellipse cx="212" cy="114" rx="7" ry="4" fill="#ff7fb2" opacity="0.7"/><ellipse cx="268" cy="114" rx="7" ry="4" fill="#ff7fb2" opacity="0.7"/>
    <path d="M232 116 Q240 124 248 116" fill="none" stroke="#7a2d55" stroke-width="3" stroke-linecap="round"/>
    <path d="M226 66 Q220 52 212 50 M254 66 Q260 52 268 50" fill="none" stroke="#c45a8f" stroke-width="3" stroke-linecap="round"/>
    <circle cx="211" cy="49" r="5" fill="#ff8fc8"/><circle cx="269" cy="49" r="5" fill="#ff8fc8"/>
  </g>
  <g class="enc-visitor v v-cadet">
    <path d="M200 138 Q240 124 280 138 L276 146 Q240 136 204 146 Z" fill="#1e2a5a" stroke="#0c1236" stroke-width="2.5"/>
    <path d="M214 74 Q208 58 200 54 M266 74 Q272 58 280 54" fill="none" stroke="#a31f66" stroke-width="3.5" stroke-linecap="round"/>
    <circle cx="199" cy="53" r="5.5" fill="#22e1ff" stroke="#0c6e85" stroke-width="2"/><circle cx="281" cy="53" r="5.5" fill="#22e1ff" stroke="#0c6e85" stroke-width="2"/>
    <path d="M240 64 C214 64 202 82 203 102 C204 122 220 134 240 136 C260 134 276 122 277 102 C278 82 266 64 240 64 Z" fill="url(#encs-skin-cadet)" stroke="#a31f66" stroke-width="3"/>
    <ellipse cx="225" cy="100" rx="9" ry="11" fill="#1b0b2e"/><ellipse cx="255" cy="100" rx="9" ry="11" fill="#1b0b2e"/>
    <circle cx="228" cy="95" r="3.6" fill="#fff"/><circle cx="258" cy="95" r="3.6" fill="#fff"/>
    <path d="M228 119 Q240 129 252 119" fill="none" stroke="#6b0f3e" stroke-width="3" stroke-linecap="round"/>
    <path d="M240 133 l2.4 4.9 5.4.8-3.9 3.8.9 5.4-4.8-2.6-4.8 2.6.9-5.4-3.9-3.8 5.4-.8z" fill="#ffd23f" stroke="#a87a00" stroke-width="1.2" transform="translate(16 -1) scale(.85)"/>
  </g>
  <g class="enc-visitor v v-hostile">
    <path d="M240 62 C212 62 198 84 200 106 C202 124 222 136 240 142 C258 136 278 124 280 106 C282 84 268 62 240 62 Z" fill="url(#encs-skin-hostile)" stroke="#20242c" stroke-width="3"/>
    <path d="M208 90 L234 100 L232 108 Q218 108 210 98 Z" fill="#ff2a2a"/><path d="M272 90 L246 100 L248 108 Q262 108 270 98 Z" fill="#ff2a2a"/>
    <path d="M204 84 L236 96 M276 84 L244 96" stroke="#20242c" stroke-width="5" stroke-linecap="round"/>
    <path d="M226 128 Q240 120 254 128" fill="none" stroke="#20242c" stroke-width="3" stroke-linecap="round"/>
  </g>
  <g class="enc-visitor v v-gnarly">
    <path d="M240 60 C206 60 194 86 198 110 C202 130 222 142 240 146 C258 142 278 130 282 110 C286 86 274 60 240 60 Z" fill="url(#encs-skin-gnarly)" stroke="#1a2208" stroke-width="3"/>
    <circle cx="222" cy="86" r="6" fill="#ff2a2a"/><circle cx="258" cy="86" r="6" fill="#ff2a2a"/><circle cx="240" cy="78" r="5" fill="#ff2a2a"/>
    <circle cx="212" cy="102" r="4" fill="#ffe23b"/><circle cx="268" cy="102" r="4" fill="#ffe23b"/><circle cx="240" cy="96" r="4.5" fill="#ff2a2a"/>
    <path d="M214 116 Q240 142 266 116 Q240 126 214 116 Z" fill="#1a0306"/>
    <path d="M220 118 l4 8 l4 -7 l4 9 l4 -9 l4 10 l4 -10 l4 9 l4 -9 l4 8 l4 -7" fill="#f2ead2" stroke="#1a0306" stroke-width="1.2"/>
  </g>
  <path d="M178 70 Q196 52 222 48" fill="none" stroke="#ffffff" stroke-opacity="0.75" stroke-width="7" stroke-linecap="round"/>
  <ellipse class="hull" cx="240" cy="150" rx="224" ry="46" fill="url(#encs-hull)" stroke="#0d1024" stroke-width="4"/>
  <path d="M28 150 Q240 214 452 150 Q440 180 240 196 Q40 180 28 150 Z" fill="url(#encs-under)" stroke="#0d1024" stroke-width="3"/>
  <ellipse cx="240" cy="144" rx="196" ry="22" fill="none" stroke="#ffffff" stroke-opacity="0.35" stroke-width="3"/>
  <path d="M60 136 Q240 104 420 136" fill="none" stroke="#ffffff" stroke-opacity="0.55" stroke-width="5" stroke-linecap="round"/>
  <path d="M30 152 Q240 206 450 152" fill="none" stroke="url(#encs-band)" stroke-width="12"/>
  <g class="enc-lights">
    <circle cx="70" cy="166" r="8" fill="#ff5cf6"/><circle cx="112" cy="176" r="8" fill="#5ff0ff"/>
    <circle cx="156" cy="183" r="8" fill="#39ff9c"/><circle cx="198" cy="187" r="8" fill="#ffd36b"/>
    <circle cx="240" cy="188" r="8" fill="#ff5cf6"/><circle cx="282" cy="187" r="8" fill="#5ff0ff"/>
    <circle cx="324" cy="183" r="8" fill="#39ff9c"/><circle cx="368" cy="176" r="8" fill="#ffd36b"/>
    <circle cx="410" cy="166" r="8" fill="#ff5cf6"/>
  </g>
  <ellipse class="enc-core" cx="240" cy="200" rx="46" ry="12" fill="url(#encs-core)"/>
</svg>`;
