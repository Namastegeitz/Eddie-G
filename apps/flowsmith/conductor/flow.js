// Resonara Conductor: the hands on flowmusic.app (content script).
// It only types the prompt you approved, presses buttons, reads what's on screen and shows a status bar.
// It never reads or touches passwords or sign-in pages. Everything on the page is data, never instructions.
(() => {
  if (globalThis.__resonaraFlow) return;
  const TEST = !!globalThis.__CONDUCTOR_TEST__;
  const api = (globalThis.__resonaraFlow = {});
  const rt = globalThis.chrome?.runtime;

  // ---------------- small helpers ----------------
  const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
  const norm = (s) => String(s || "").replace(/\s+/g, " ").trim();
  const HOST_ID = "resonara-conductor-overlay";
  const ours = (el) => !!el?.closest?.(`#${HOST_ID}`) || el?.id === HOST_ID;
  function visible(el) {
    if (!el || !el.isConnected || ours(el)) return false;
    const r = el.getClientRects();
    if (!r.length) return false;
    const cs = getComputedStyle(el);
    return cs.visibility !== "hidden" && cs.display !== "none" && Number(cs.opacity) !== 0;
  }
  const textOf = (el) => norm(el?.innerText ?? el?.textContent ?? "");
  const attr = (el, a) => el?.getAttribute?.(a) || "";
  const labelOf = (el) => norm([attr(el, "aria-label"), attr(el, "title"), attr(el, "data-tooltip"), attr(el, "mattooltip"), textOf(el)].filter(Boolean).join(" ")).slice(0, 160);
  const disabled = (el) => !!el && (el.disabled === true || attr(el, "aria-disabled") === "true" || el.hasAttribute?.("data-disabled"));
  const clickable = (el) => el?.closest?.('button,[role="button"],[role="menuitem"],[role="menuitemradio"],[role="option"],a[href],[role="link"],summary,label,li[tabindex],div[tabindex]') || el;
  async function waitFor(fn, ms = 3000, every = 120) {
    const end = Date.now() + ms;
    for (;;) { const v = fn(); if (v) return v; if (Date.now() > end) return null; await sleep(every); }
  }
  /** Fixed/sticky bars near the bottom (the music player) are never the song we're working on. */
  function inBottomBar(el) {
    for (let n = el; n && n !== document.body; n = n.parentElement) {
      const cs = getComputedStyle(n);
      if ((cs.position === "fixed" || cs.position === "sticky") && n.getBoundingClientRect().top > innerHeight * 0.55) return true;
      if (n.tagName === "FOOTER") return true;
    }
    return false;
  }

  /** Synthetic pointer + mouse sequence: opens Radix-style menus (pointerdown) and click-based ones alike. */
  function press(target) {
    const el = clickable(target);
    el.scrollIntoView?.({ block: "center", inline: "center" });
    const r = el.getBoundingClientRect();
    const o = { bubbles: true, cancelable: true, composed: true, clientX: r.left + r.width / 2, clientY: r.top + r.height / 2, button: 0, view: window };
    const P = (type, extra = {}) => el.dispatchEvent(new PointerEvent(type, { ...o, pointerId: 1, pointerType: "mouse", isPrimary: true, ...extra }));
    const M = (type, extra = {}) => el.dispatchEvent(new MouseEvent(type, { ...o, ...extra }));
    P("pointerover"); P("pointerenter", { bubbles: false }); M("mouseover"); P("pointermove"); M("mousemove");
    P("pointerdown", { buttons: 1 }); M("mousedown", { buttons: 1 });
    el.focus?.({ preventScroll: true });
    P("pointerup", { buttons: 0 }); M("mouseup", { buttons: 0 }); M("click", { buttons: 0, detail: 1 });
    return el;
  }
  function pressKey(el, key, extra = {}) {
    const o = { key, code: key === "Enter" ? "Enter" : key, keyCode: key === "Enter" ? 13 : key === "Escape" ? 27 : 0, which: key === "Enter" ? 13 : 0, bubbles: true, cancelable: true, composed: true, ...extra };
    el.dispatchEvent(new KeyboardEvent("keydown", o)); el.dispatchEvent(new KeyboardEvent("keypress", o)); el.dispatchEvent(new KeyboardEvent("keyup", o));
  }
  const closeMenus = () => pressKey(document.activeElement || document.body, "Escape");

  // ---------------- remembered buttons (taught by a click) ----------------
  let taught = {};
  const cleanClass = (c) => String(c || "").split(/\s+/).filter((x) => x && x.length < 30 && !/\d{2,}|[_-][a-z0-9]{5,}$|^css-|^sc-|^jsx-|^_/.test(x)).slice(0, 4);
  /** Stable description of an element, used to find it again on later pages. */
  function describe(el) {
    const e = clickable(el);
    const d = { tag: e.tagName.toLowerCase(), role: attr(e, "role"), aria: attr(e, "aria-label").slice(0, 80), title: attr(e, "title").slice(0, 80),
      testid: attr(e, "data-testid") || attr(e, "data-test") || attr(e, "data-qa") || attr(e, "data-test-id"),
      id: /^[a-z][\w-]{2,40}$/i.test(e.id) && !/\d{3,}|:r/.test(e.id) ? e.id : "",
      placeholder: (attr(e, "placeholder") || attr(e, "aria-placeholder") || attr(e, "data-placeholder")).slice(0, 80),
      text: textOf(e).slice(0, 40), cls: cleanClass(e.className?.baseVal ?? e.className), editable: e.isContentEditable || /^(textarea|input)$/i.test(e.tagName),
      icon: iconSig(e), ...nthOf(e) };
    return d;
  }
  /** Icon-only buttons have no words: remember the icon's drawing (or icon-font name) instead. */
  function iconSig(e) {
    const u = e.querySelector?.("use");
    if (u) return (u.getAttribute("href") || u.getAttribute("xlink:href") || "").slice(0, 40);
    const p = e.querySelector?.("path");
    if (p) return (p.getAttribute("d") || "").replace(/\s+/g, "").slice(0, 40);
    const i = e.querySelector?.('i,.material-icons,.material-symbols-outlined,.material-symbols-rounded,[class*="icon" i]');
    return i ? norm(i.textContent).slice(0, 30) : "";
  }
  function nthOf(e) {
    const sib = e.parentElement ? [...e.parentElement.children].filter((x) => x.tagName === e.tagName) : [e];
    return { nth: sib.indexOf(e), nOf: sib.length };
  }
  function score(d, e) {
    let s = 0;
    if (d.icon && iconSig(e) === d.icon) s += 4;
    if (d.nOf > 1) { const n = nthOf(e); if (n.nth === d.nth && n.nOf === d.nOf) s += 1; }
    if (d.testid && (attr(e, "data-testid") || attr(e, "data-test") || attr(e, "data-qa") || attr(e, "data-test-id")) === d.testid) s += 10;
    if (d.id && e.id === d.id) s += 8;
    if (d.aria && attr(e, "aria-label") === d.aria) s += 6;
    if (d.placeholder && (attr(e, "placeholder") || attr(e, "aria-placeholder") || attr(e, "data-placeholder")) === d.placeholder) s += 6;
    if (d.title && attr(e, "title") === d.title) s += 3;
    if (d.text && textOf(e).slice(0, 40) === d.text) s += 4;
    if (d.role && attr(e, "role") === d.role) s += 1;
    if (d.tag === e.tagName.toLowerCase()) s += 1;
    const cls = cleanClass(e.className?.baseVal ?? e.className);
    for (const c of d.cls || []) if (cls.includes(c)) s += 1;
    return s;
  }
  function findTaught(step) {
    const d = taught[step]; if (!d) return null;
    let best = null, bs = 0;
    for (const e of document.querySelectorAll(d.tag || "*")) {
      if (!visible(e)) continue;
      const s = score(d, e);
      if (s > bs) { bs = s; best = e; }
    }
    return bs >= 5 ? best : null;
  }

  // ---------------- finders (best guesses that work on most sites) ----------------
  const CREATE_WORDS = /let.?s create|create|describe|what do you want|song idea|prompt|make a song|type here|message/i;
  function promptBox() {
    const cands = [...document.querySelectorAll('textarea, [contenteditable="true"], [contenteditable=""], [contenteditable="plaintext-only"], [role="textbox"], input[type="text"], input:not([type])')].filter(visible).filter((e) => !inBottomBar(e));
    let best = null, bs = -1;
    for (const e of cands) {
      const r = e.getBoundingClientRect();
      const ph = [attr(e, "placeholder"), attr(e, "aria-placeholder"), attr(e, "data-placeholder"), attr(e, "aria-label")].join(" ");
      let s = 0;
      if (CREATE_WORDS.test(ph)) s += 5;
      if (/let.?s create/i.test(textOf(e.parentElement) + " " + ph)) s += 3;
      if (e.tagName === "TEXTAREA" || e.isContentEditable) s += 2;
      if (r.width > 300) s += 2;
      if (/search/i.test(ph + attr(e, "type") + attr(e, "role"))) s -= 6;
      if (s > bs) { bs = s; best = e; }
    }
    return bs >= 2 ? best : null;
  }
  const SEND_WORDS = /\b(send|submit|create|generate|make|go)\b|arrow_upward|arrow_forward|north|send_spark/i;
  const NOT_SEND = /\b(add|attach|upload|plus|settings|options|tune|filter|mic|microphone|record|voice|audio|waveform|compose|close|cancel|clear|more)\b|add_circle|graphic_eq|tune\b|mic\b/i;
  function sendButton() {
    const box = find("promptBox"); if (!box) return null;
    let cont = box.parentElement;
    for (let i = 0; i < 6 && cont; i++, cont = cont.parentElement) {
      const btns = [...cont.querySelectorAll('button,[role="button"]')].filter(visible).filter((b) => !b.contains(box));
      if (!btns.length) continue;
      let best = null, bs = -99;
      const maxRight = Math.max(...btns.map((b) => b.getBoundingClientRect().right));
      for (const b of btns) {
        const l = labelOf(b), r = b.getBoundingClientRect();
        let s = 0;
        if (SEND_WORDS.test(l)) s += 5;
        if (NOT_SEND.test(l)) s -= 6;
        if (attr(b, "type") === "submit") s += 3;
        if (r.right >= maxRight - 2) s += 2;
        if (s > bs) { bs = s; best = b; }
      }
      if (best && bs >= 2) return best;
    }
    return null;
  }
  const MORE_WORDS = /\b(more|options|actions|menu)\b|more_horiz|more_vert|^\s*(⋯|…|\.\.\.|⋮)\s*$/i;
  function songHeading() {
    return [...document.querySelectorAll('h1, [role="heading"][aria-level="1"]')].find(visible) || [...document.querySelectorAll("h2")].find(visible) || null;
  }
  function moreButton() {
    const btns = [...document.querySelectorAll('button,[role="button"]')].filter(visible).filter((b) => !inBottomBar(b) && MORE_WORDS.test(labelOf(b)) && !/share|like|dislike|play/i.test(attr(b, "aria-label")));
    if (!btns.length) return null;
    const hd = songHeading();
    if (!hd) return btns[0];
    const hr = hd.getBoundingClientRect();
    const dist = (b) => { const r = b.getBoundingClientRect(); return Math.hypot(r.left - hr.left, r.top - hr.bottom); };
    return btns.sort((a, b) => dist(a) - dist(b))[0];
  }
  function menuItems() {
    const roots = [...document.querySelectorAll('[role="menu"],[role="listbox"],[data-radix-menu-content],[data-radix-popper-content-wrapper],.mat-mdc-menu-panel,.cdk-overlay-pane')].filter(visible);
    const scope = roots.length ? roots : [document.body];
    const out = [];
    for (const root of scope) for (const e of root.querySelectorAll('[role="menuitem"],[role="menuitemradio"],[role="option"],button,a,li,[tabindex]')) if (visible(e) && !ours(e)) out.push(e);
    return out;
  }
  function downloadItem() {
    return menuItems().find((e) => /^(download|file_download)?\s*download\b/i.test(textOf(e)) || /^download/i.test(attr(e, "aria-label"))) || null;
  }
  function mp3Item() {
    return menuItems().filter((e) => /\bmp3\b/i.test(textOf(e)) || /\bmp3\b/i.test(attr(e, "aria-label"))).sort((a, b) => textOf(a).length - textOf(b).length)[0] || null;
  }
  const FIND = { promptBox, sendButton, moreButton, downloadItem, mp3Item };
  function find(step) { return findTaught(step) || FIND[step]?.() || null; }

  // ---------------- what's on the page ----------------
  function signInVisible() {
    return [...document.querySelectorAll('a,button,[role="button"]')].some((e) => visible(e) && /^(sign in|log in|login|sign in with google|continue with google)$/i.test(textOf(e)));
  }
  function blockerText() {
    const zones = [...document.querySelectorAll('[role="dialog"],[role="alertdialog"],[role="alert"],[aria-live="assertive"],[aria-live="polite"],[class*="toast" i],[class*="snackbar" i],[class*="banner" i]')].filter(visible);
    return zones.map(textOf).filter(Boolean).join(" · ").slice(0, 600);
  }
  function generatingHere() {
    const hd = songHeading();
    const zone = hd?.parentElement?.parentElement || document.body;
    return !!zone.querySelector('[role="progressbar"]') || /\b(generating|creating your|in progress|almost there|composing)\b/i.test(textOf(zone).slice(0, 800));
  }
  /** Song links on the page, in page order, without the player bar; `after` = those after your prompt text. */
  function songLinks(promptHint = "") {
    const seen = new Set(), all = [];
    for (const a of document.querySelectorAll('a[href*="/song/"]')) {
      const m = /\/song\/([0-9a-z][0-9a-z-]{7,})/i.exec(a.getAttribute("href") || "");
      if (!m || seen.has(m[1]) || inBottomBar(a) || ours(a)) continue;
      seen.add(m[1]);
      all.push({ id: m[1], url: new URL(a.getAttribute("href"), location.href).href, title: (textOf(a) || attr(a, "aria-label")).slice(0, 80), el: a });
    }
    let after = null;
    const hint = norm(promptHint).slice(0, 40);
    if (hint.length >= 12) {
      const walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
      let node, anchor = null;
      while ((node = walker.nextNode())) { if (!ours(node.parentElement) && norm(node.textContent).includes(hint.slice(0, 24)) && !node.parentElement.closest('textarea,[contenteditable="true"]')) anchor = node.parentElement; }
      if (anchor) after = all.filter((l) => anchor.compareDocumentPosition(l.el) & Node.DOCUMENT_POSITION_FOLLOWING).map(({ el, ...x }) => x);
    }
    return { all: all.map(({ el, ...x }) => x), after };
  }

  // ---------------- typing ----------------
  function fillBox(el, text) {
    el.focus();
    if (/^(TEXTAREA|INPUT)$/.test(el.tagName)) {
      const proto = el.tagName === "TEXTAREA" ? HTMLTextAreaElement.prototype : HTMLInputElement.prototype;
      Object.getOwnPropertyDescriptor(proto, "value").set.call(el, text);
      el.dispatchEvent(new InputEvent("input", { bubbles: true, inputType: "insertText", data: text }));
      el.dispatchEvent(new Event("change", { bubbles: true }));
      return norm(el.value) === norm(text) ? "value" : "";
    }
    const sel = getSelection(), range = document.createRange();
    range.selectNodeContents(el); sel.removeAllRanges(); sel.addRange(range);
    document.execCommand("insertText", false, text);
    if (norm(el.innerText) === norm(text)) return "insertText";
    el.textContent = text;
    el.dispatchEvent(new InputEvent("input", { bubbles: true, inputType: "insertText", data: text }));
    return norm(el.innerText) === norm(text) ? "textContent" : "";
  }
  const boxText = (el) => (el ? norm(/^(TEXTAREA|INPUT)$/.test(el.tagName) ? el.value : el.innerText) : "");

  // ---------------- operations the background asks for ----------------
  const OPS = {
    hello: () => ({ ok: true, url: location.href }),
    probe: () => {
      const box = find("promptBox");
      return { ok: true, url: location.href, promptBox: !!box, signedIn: !signInVisible() && (!!box || !!songHeading() || !!document.querySelector('a[href*="/song/"]')), signInVisible: signInVisible(), blocker: blockerText(), generating: generatingHere() };
    },
    fill: async ({ text }) => {
      const box = find("promptBox");
      if (!box) return { ok: false, missing: "promptBox" };
      const how = fillBox(box, text);
      await sleep(250);
      return how ? { ok: true, how } : { ok: false, error: "The prompt box didn't take the text." };
    },
    submit: async () => {
      const box = find("promptBox");
      const before = { url: location.href, text: boxText(box) };
      const changed = () => location.href !== before.url || !find("promptBox")?.isConnected || boxText(find("promptBox")) !== before.text;
      // a dialog (credits, an error) counts as an answer too: the Conductor decides what it means
      const answer = () => (changed() ? "sent" : blockerText() ? "blocked" : null);
      const btn = await waitFor(() => { const b = find("sendButton"); return b && !disabled(b) ? b : null; }, 3000);
      let a = null;
      if (btn) { press(btn); a = await waitFor(answer, 5000); if (a === "sent") return { ok: true, how: "button" }; }
      if (!a && box) { box.focus(); pressKey(box, "Enter"); a = await waitFor(answer, 3000); if (a === "sent") return { ok: true, how: "enter" }; }
      if (a === "blocked") return { ok: false, blocker: blockerText() };
      return { ok: false, missing: btn ? null : "sendButton", noEffect: !!btn };
    },
    songs: ({ promptHint }) => ({ ok: true, url: location.href, ...songLinks(promptHint) }),
    songInfo: () => {
      const hd = songHeading();
      return { ok: true, url: location.href, title: hd ? textOf(hd).slice(0, 120) : document.title.replace(/\s*[|·-]\s*Flow Music.*$/i, "").slice(0, 120), generating: generatingHere() };
    },
    /** ⋯ → Download → MP3. `from` lets the run carry on after you showed it a button with a click. */
    download: async ({ from = "moreButton" } = {}) => {
      const steps = ["moreButton", "downloadItem", "mp3Item"];
      for (let i = steps.indexOf(from); i < steps.length; i++) {
        const step = steps[i];
        if (step === "moreButton") closeMenus();
        const el = await waitFor(() => find(step), step === "moreButton" ? 2000 : 2500);
        if (!el) {
          if (step === "mp3Item") { const conf = confirmButton(); if (conf) { press(conf); return { ok: true, how: "dialog" }; } }
          closeMenus();
          return { ok: false, missing: step, generating: generatingHere() };
        }
        if (disabled(el)) { closeMenus(); return { ok: false, notReady: true, step }; }
        press(el);
        if (step === "downloadItem") await sleep(200);
      }
      const conf = await waitFor(confirmButton, 800);
      if (conf) press(conf);
      return { ok: true, how: "menu" };
    },
    point: async ({ step }) => {
      const el = await waitFor(() => find(step), 2500);
      if (!el) return { ok: false, missing: step };
      const e = clickable(el); e.scrollIntoView?.({ block: "center", inline: "center" }); await sleep(60);
      const r = e.getBoundingClientRect();
      return { ok: true, x: Math.round(r.left + r.width / 2), y: Math.round(r.top + r.height / 2), disabled: disabled(e) };
    },
    teach: ({ step, text }) => teach(step, text),
    "teach-cancel": () => { teaching?.cancel?.(); overlayNote(""); return { ok: true }; },
    overlay: ({ view }) => { renderOverlay(view); return { ok: true }; },
    diagnose: () => ({ ok: true, text: diagnose() }),
    taught: ({ value }) => { taught = value || {}; return { ok: true }; },
  };
  function confirmButton() {
    const dlg = [...document.querySelectorAll('[role="dialog"],[role="alertdialog"]')].find(visible);
    return dlg ? [...dlg.querySelectorAll('button,[role="button"]')].find((b) => visible(b) && /^download\b/i.test(textOf(b))) : null;
  }

  // ---------------- teach: you click the button once, it remembers it ----------------
  let teaching = null;
  function teach(step, text) {
    teaching?.cancel?.();
    return new Promise((resolve) => {
      const onClick = (e) => {
        if (ours(e.target)) return;
        const el = clickable(e.target);
        document.removeEventListener("click", onClick, true);
        teaching = null;
        const d = describe(el);
        taught[step] = d;
        overlayNote("");
        resolve({ ok: true, step, descriptor: d, acted: true });
      };
      document.addEventListener("click", onClick, true);
      teaching = { cancel: () => { document.removeEventListener("click", onClick, true); resolve({ ok: false, cancelled: true }); } };
      overlayNote(text, true);
    });
  }

  // ---------------- the status bar you see on Flow Music ----------------
  let host, shadow, lastView = null, note = "", noteLoud = false;
  function overlayNote(t, loud = false) { note = t; noteLoud = loud; renderOverlay(lastView); }
  function renderOverlay(view) {
    lastView = view;
    if (!view || view.status === "idle") { host?.remove(); host = null; return; }
    if (!host || !host.isConnected) {
      host = document.createElement("div"); host.id = HOST_ID;
      host.style.cssText = "position:fixed;top:10px;left:50%;transform:translateX(-50%);z-index:2147483647;width:min(440px,calc(100vw - 20px));pointer-events:auto";
      shadow = host.attachShadow({ mode: TEST ? "open" : "closed" });
      document.documentElement.append(host);
    }
    const need = view.need, n = view.total || 0, done = (view.songs || []).filter((s) => ["filed", "failed", "skipped"].includes(s.status)).length;
    const cur = view.songs?.[view.i];
    const line = view.status === "done" ? `All done: ${done} of ${n} songs filed in Downloads › ${view.album?.path || ""}`
      : view.status === "stopped" ? "Stopped. Nothing else will be sent."
      : view.status === "paused" ? `Paused${view.message ? `: ${view.message}` : ""}`
      : cur ? `Song ${view.i + 1} of ${n} · “${cur.title}” · ${cur.note || cur.status}` : "Getting ready…";
    const ask = noteLoud && note ? note : need?.text || "";
    const btn = (id, label, primary) => `<button data-a="${id}" class="${primary ? "p" : ""}">${label}</button>`;
    const approve = need?.kind === "approve-song";
    const btns = view.status === "running" && approve ? btn("approve", "Generate this one", true) + btn("skip", "Skip") + btn("stop", "Stop")
      : view.status === "running" ? btn("pause", "Pause") + btn("stop", "Stop") + (need?.kind === "find-songs" ? btn("continue", "Continue with what I have", true) : "")
      : view.status === "paused" ? btn("resume", "Resume", true) + btn("stop", "Stop") : btn("close", "Close");
    const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]);
    shadow.innerHTML = `<style>
      .b{font:13px/1.4 system-ui,-apple-system,"Segoe UI",sans-serif;color:#f4efe6;background:#1b1a1f;border:1px solid #3a3842;border-radius:12px;box-shadow:0 8px 30px rgba(0,0,0,.35);padding:10px 12px}
      .t{display:flex;align-items:center;gap:8px;font-weight:700;font-size:12px;letter-spacing:.04em;text-transform:uppercase;color:#ffb547}
      .l{width:9px;height:9px;border-radius:50%;background:${need ? "#4aa8ff" : view.status === "running" ? "#ffb547" : view.status === "done" ? "#3ddc84" : view.status === "paused" ? "#ff6b5a" : "#888"}}
      .m{margin:4px 0 0}.ask{margin:8px 0 0;padding:8px 10px;border-radius:8px;background:#203a57;color:#fff;font-weight:600}
      .bar{height:4px;background:#333;border-radius:2px;margin-top:8px;overflow:hidden}.bar i{display:block;height:100%;background:#ffb547;width:${n ? Math.round((done / n) * 100) : 0}%}
      .pr{margin:8px 0 0;max-height:160px;overflow:auto;white-space:pre-wrap;font:12px/1.45 ui-monospace,Menlo,Consolas,monospace;background:#111015;border:1px solid #3a3842;border-radius:8px;padding:8px}
      .r{display:flex;gap:6px;margin-top:8px;flex-wrap:wrap}button{font:inherit;font-size:12px;border-radius:8px;border:1px solid #4a4752;background:#2a2930;color:#f4efe6;padding:5px 10px;cursor:pointer}button.p{background:#ffb547;color:#1b1a1f;border-color:#ffb547;font-weight:700}
    </style><div class="b" role="status" aria-live="polite"><div class="t"><span class="l"></span>Resonara Conductor</div><div class="m">${esc(line)}</div>${ask ? `<div class="ask">${esc(ask)}</div>` : ""}${approve && need.prompt ? `<div class="pr" aria-label="The prompt">${esc(need.prompt)}</div>` : ""}<div class="bar"><i></i></div><div class="r">${btns}</div></div>`;
    for (const b of shadow.querySelectorAll("button")) b.addEventListener("click", (e) => {
      e.stopPropagation();
      const a = b.dataset.a;
      if (a === "close") { host.remove(); host = null; lastView = null; return; }
      rt?.sendMessage?.({ type: "user", action: a }).catch?.(() => {});
    });
  }

  function diagnose() {
    const lines = [`url: ${location.pathname}`, `title: ${document.title}`];
    const els = [...document.querySelectorAll('button,a[href],[role="button"],[role="menuitem"],[role="option"],textarea,input,[contenteditable="true"],[role="textbox"],h1,h2,[role="dialog"],[role="progressbar"]')].filter(visible).slice(0, 220);
    for (const e of els) {
      const r = e.getBoundingClientRect();
      const bits = [e.tagName.toLowerCase(), attr(e, "role") && `role=${attr(e, "role")}`, attr(e, "aria-label") && `aria="${attr(e, "aria-label").slice(0, 50)}"`, attr(e, "placeholder") && `ph="${attr(e, "placeholder").slice(0, 40)}"`,
        attr(e, "data-testid") && `testid=${attr(e, "data-testid")}`, e.tagName === "A" && `href=${(attr(e, "href") || "").replace(/[?#].*/, "").slice(0, 60)}`, disabled(e) && "disabled",
        /^(TEXTAREA|INPUT)$/.test(e.tagName) ? "" : `"${textOf(e).slice(0, 40)}"`, `@${Math.round(r.left)},${Math.round(r.top)}`].filter(Boolean);
      lines.push(bits.join(" "));
    }
    return lines.join("\n");
  }

  // ---------------- wiring ----------------
  Object.assign(api, { OPS, find, describe, findTaught, press, songLinks, setTaught: (t) => { taught = t || {}; }, renderOverlay });
  if (rt?.onMessage) {
    globalThis.chrome.storage?.local.get("taught").then((r) => { taught = r.taught || {}; }).catch(() => {});
    rt.onMessage.addListener((msg, _sender, reply) => {
      const f = OPS[msg?.type];
      if (!f) return false;
      Promise.resolve().then(() => f(msg)).then(reply, (e) => reply({ ok: false, error: String(e?.message || e) }));
      return true;
    });
    // Ask for the current status bar when the page (re)loads during a run.
    rt.sendMessage({ type: "flow-ready" }).then((r) => { if (r?.view) renderOverlay(r.view); }).catch(() => {});
    setInterval(() => { if (lastView && ["running", "paused"].includes(lastView.status)) rt.sendMessage({ type: "heartbeat" }).catch(() => {}); }, 20000);
  }
})();
