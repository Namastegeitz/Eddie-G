// FLOWSMITH Crew screen (Prompter → Crew): today's practice (look back, one better way, three questions for Ed,
// the how-we-work journal), one round per new song (purpose card, focus-group takes, the task board where agents
// hand work to each other, the song checklist, listen and learn, the next song's seed) and the standards.
// Logic lives in crew.js; this file is the UI. The Prompter passes its helpers in (createCrew(ctx)).
import * as Pm from "./prompter.js";
import * as Cw from "./crew.js";
import { putList, getList } from "./store.js";

const RUN_BY_AGENT = { packer: "write", critic: "check", refiner: "refine", release: "release", librarian: "close", intake: "purpose", coach: "practice", moderator: "done", ed: "done" };

export function createCrew(ctx) {
  const { h, $, toast, copy, getJson, reportError, busyBar, ls } = ctx;
  const K = { C: null, crew: null, rounds: [], ready: null, error: "", open: ls.get("flowsmith.crew.open", null), draft: "" };
  const P = () => ctx.P();
  const T = () => ctx.tracker();
  const C = () => K.C;
  const name = (id) => Cw.agentName(K.C, id);
  const today = () => Cw.dayOf();
  const trackOf = (r) => (r?.trackId ? T()?.tracks.find((t) => t.id === r.trackId) || null : null);
  const stateOf = (r) => Cw.songState(r, { track: trackOf(r), tracker: T() });
  const active = () => K.crew.standards.filter((s) => s.status === "active");
  const ctxFor = () => ({ P: P(), crew: K.crew, rounds: K.rounds, tracker: T(), phase: Cw.phaseOf(K.crew, K.rounds) });

  // ---------- load + save ----------
  function ensure() {
    if (K.ready) return K.ready;
    K.ready = (async () => {
      K.C = Cw.loadCrew(await getJson("data/crew.json"));
      const store = await ctx.storeReady();
      const doc = await store.getDoc("crew", null);
      K.crew = doc && doc.kind === "flowsmith.crew" ? { ...Cw.blankCrew(K.C), ...doc, settings: { ...K.C.settings, ...(doc.settings || {}) } } : Cw.blankCrew(K.C);
      K.rounds = (await getList(store, "crew-rounds")).items;
    })().catch((e) => { K.error = `Couldn't open the Crew: ${e.message}`; K.ready = null; });
    return K.ready;
  }
  let saving = Promise.resolve();
  function save() {
    if (!K.crew) return saving;
    K.crew.updatedAt = new Date().toISOString();
    const meta = JSON.parse(JSON.stringify(K.crew)), rounds = JSON.parse(JSON.stringify(K.rounds));
    saving = saving.then(async () => { const store = await ctx.storeReady(); await putList(store, "crew-rounds", rounds); await store.putDoc("crew", meta); })
      .catch((e) => toast(`Couldn't save the Crew: ${e.message}`));
    return saving;
  }
  function reset() { K.ready = null; K.crew = null; K.rounds = []; }
  let busy = Promise.resolve();
  /** Run a change, let the Moderator settle the board, save, redraw. Serialized so log hashes chain in order. */
  function act(fn) {
    busy = busy.then(async () => {
      try {
        await fn();
        for (const r of K.rounds.filter((x) => x.status === "open" || !x.seeded)) await Cw.settle(r, K.C, stateOf(r));
        await save();
      } catch (e) { reportError(e); }
      ctx.rerender();
    });
    return busy;
  }
  const roundById = (id) => K.rounds.find((r) => r.id === id);
  const current = () => roundById(K.open);
  const setOpen = (id) => { K.open = id; ls.set("flowsmith.crew.open", id); };

  // ---------- today's practice ----------
  function practiceToday() {
    const d = today();
    if (!K.crew.practice.days[d]) {
      const pr = Cw.dailyPractice(K.crew, K.rounds, K.C, { tracker: T(), P: P(), day: d });
      Cw.markAsked(K.crew, pr.questions, d);
      Cw.storeDay(K.crew, pr);
      save();
    }
    return K.crew.practice.days[d];
  }
  /** Badge for the Prompter tab: questions waiting today plus tasks waiting for Ed. */
  function badge() {
    if (!K.crew) return 0;
    const pr = K.crew.practice.days[today()];
    const qs = pr ? pr.questions.filter((q) => q.answer == null).length : 0;
    return qs + K.rounds.filter((r) => r.status === "open").reduce((s, r) => s + r.tasks.filter((t) => t.status === "open" && t.to === "ed").length, 0);
  }

  /** What an answer changes. Returns true when it changed something (that is how questions earn their keep). */
  async function applyAnswer(q, answer) {
    const a = String(answer).trim();
    const tr = T(), crew = K.crew;
    const r = q.target ? roundById(String(q.target).split("/")[0]) : null;
    switch (q.effect) {
      case "listener": case "after": if (r) { r.purpose[q.effect] = a; return true; } return false;
      case "refine": if (r) { await Cw.assign(r, K.C, { from: "coach", to: "refiner", text: `From your listening: ${a}`, why: "You said what was wrong.", run: "refine" }).catch(() => {}); return true; } return false;
      case "worked": if (r && !r.worked) { r.worked = a; r.topics.worked = Cw.topicsOf(a, K.C); return true; } crew.notes = [...crew.notes, { day: today(), text: `${q.text} ${a}` }].slice(-20); return true;
      case "standard": {
        const cand = Cw.candidates(crew, K.rounds, K.C).find((c) => c.topic === q.target);
        if (!cand) return false;
        if (/^yes/i.test(a)) { const s = Cw.approveStandard(crew, cand); await ctx.addLesson(s.text, `Crew standard after ${s.k} songs (avg ${s.avg ?? "-"}/5)`); toast("It's a standard now. Every agent follows it."); }
        else Cw.deferCandidate(crew, cand, /^no\b/i.test(a) ? 5 : 2);
        return true;
      }
      case "retire": {
        const s = crew.standards.find((x) => x.id === q.target);
        if (!s) return false;
        if (/retire/i.test(a)) { Cw.retireStandard(crew, s.id, a); return true; }
        s.note = a; return /album/i.test(a);
      }
      case "task": {
        const [rid, tid] = String(q.target).split("/");
        const rr = roundById(rid); const t = rr?.tasks.find((x) => x.id === tid);
        if (!t) return false;
        if (/drop/i.test(a)) { await Cw.setTask(rr, tid, "dropped"); return true; }
        const to = K.C.agents.find((ag) => ag.id !== t.to && ag.id !== "ed" && new RegExp(`\\b${ag.name}\\b`, "i").test(a));
        if (/hand/i.test(a) && to) { await Cw.handOn(rr, K.C, tid, to.id, "from today's questions"); return true; }
        t.today = today(); return /today/i.test(a);
      }
      case "bible": {
        const al = P().albums.filter((x) => x.lyrical).find((x) => Pm.fold(a).includes(Pm.fold(x.short)) || Pm.fold(x.title).startsWith(Pm.fold(a).split(" ")[0]));
        if (!al || !tr) return false;
        tr.settings = { ...tr.settings, bibleAlbum: al.id, bibleConfirmed: true }; await ctx.saveTracker(); return true;
      }
      case "slots": {
        const n = parseInt(a, 10);
        if (!(n >= 15 && n <= 20) || !tr) return false;
        tr.settings = { ...tr.settings, slots: n, slotsConfirmed: true }; await ctx.saveTracker(); return true;
      }
      case "cadence": crew.practice.cadence = a; return true;
      case "formula": crew.practice.formula = a; return true;
      case "era": crew.practice.era = a; return true;
      case "energy": {
        crew.nextEnergy = /calm/i.test(a) ? "calmer" : /wild/i.test(a) ? "wilder" : "the same";
        if (r && r.status === "closed") r.reprompt = Cw.reprompt(r, crew, P());
        return true;
      }
      default: crew.notes = [...crew.notes, { day: today(), text: a, q: q.text }].slice(-20); return true;
    }
  }
  function answer(q, text) {
    const a = String(text || "").trim();
    if (!a) { toast("Tap a suggestion or type an answer first."); return; }
    act(async () => { const changed = await applyAnswer(q, a); Cw.answerQuestion(K.crew, q, a, { changed, day: today() }); toast(changed ? "Thanks: that changes what the crew does next." : "Noted."); });
  }
  async function sharpen() {
    const pr = practiceToday();
    const closed = K.rounds.filter((r) => r.status === "closed").slice(-8);
    const stats = Object.entries(K.crew.questions.stats).map(([k, s]) => `${k}: asked ${s.asked}, answered ${s.answered}, changed ${s.changed}, skipped ${s.skipped}, 👍 ${s.good}, 👎 ${s.bad}`).join("\n");
    const practice = [
      `Songs closed: ${pr.numbers.songs}; open rounds: ${pr.numbers.open}; average of the last 5 ratings: ${pr.numbers.avg ?? "none"}; tasks done ${pr.numbers.tasksDone}, open ${pr.numbers.tasksOpen}.`,
      `Engine's better way for today: ${pr.tryNext?.text} (→ ${name(pr.tryNext?.agent)}).`,
      `Engine's questions: ${pr.questions.map((q) => q.text).join(" | ")}`,
      `Journal: ${pr.journal.lines.map((l) => `${name(l.agent)}: ${l.text} ${l.watch}`).join(" | ")} Lesson: ${pr.journal.lesson}`,
      Cw.standardsBrief(K.crew) ? `Standards in force:\n${Cw.standardsBrief(K.crew)}` : "No standards yet.",
    ].join("\n");
    const history = closed.map((r) => `${r.title} (${P().albumById.get(r.album)?.short}): ${r.rating}/5. Worked: ${r.worked || "-"}. Try: ${r.tryNext || "-"}`).join("\n");
    try {
      const out = await ctx.callAgent("coach", { practice, history, questionStats: stats, crewNotes: K.crew.notes.map((n) => n.text).join("\n"), C: K.C }, { label: "Coach is sharpening today's questions…" });
      await act(async () => {
        const keep = pr.questions.filter((q) => q.answer != null);
        Cw.markAsked(K.crew, out.questions, pr.day);
        pr.questions = [...keep, ...out.questions];
        if (out.tryNext) pr.tryNext = out.tryNext;
        pr.claude = { worked: out.worked, stuck: out.stuck, journal: out.journal };
        pr.source = "claude";
      });
      toast("The Coach wrote three new questions. Thumbs-up the good ones to keep them.");
    } catch (e) { reportError(e); }
  }

  // ---------- rounds ----------
  function newRound(text, { track = null } = {}) {
    const words = String(text || track?.intake || track?.title || "").trim();
    if (!words) { toast("Type a few raw words about the song first."); return; }
    act(async () => {
      const st = ctx.settings();
      const it = Pm.comprehend(words, P(), { settings: st, album: track?.album || null, title: track?.title || null });
      const continues = Pm.continuityFor(T(), P(), { album: it.album, excludeId: track?.id || null });
      const last = [...K.rounds].reverse().find((r) => r.purpose.listener || r.purpose.after);
      const r = Cw.openRound(K.rounds, { intake: words, intent: it, purpose: Cw.purposeOf(it, P(), { continues, prev: last ? { listener: "", after: last.purpose.after } : null }), title: track?.title || "" });
      if (track) { r.trackId = track.id; r.album = track.album; r.purpose.album = track.album; }
      K.rounds.push(r);
      fresh(r);
      setOpen(r.id); K.draft = "";
      toast("Round open: every crew member gave a take, and the Moderator handed out the first task.");
    });
  }
  /** New offline takes and plan (keeps Ed's answer to the question if it is the same question). */
  function fresh(r) {
    const c = ctxFor();
    r.takes = Cw.focusTakes(r, K.C, { ...c, tryNext: practiceToday()?.tryNext?.text, question: practiceToday()?.questions?.find((q) => q.answer == null)?.text });
    const m = Cw.moderate(r, K.C, c);
    r.plan = m.plan;
    if (!r.question || r.question.answer == null) r.question = m.question;
    r.source = "engine";
  }
  async function runWithClaude(r) {
    const tr = trackOf(r);
    try {
      const out = await ctx.callAgent("moderator", { round: r, brief: Cw.roundBrief(r, K.C, { crew: K.crew, st: stateOf(r), pack: tr ? Pm.packOf(tr) : null, P: P() }), pack: tr ? Pm.packOf(tr) : null, crewNotes: K.crew.notes.slice(-5).map((n) => n.text).join("\n"), C: K.C }, { label: "Moderator is running the focus group…" });
      await act(async () => {
        const kept = r.takes.filter((t) => !out.takes.some((x) => x.agent === t.agent));
        r.takes = [...out.takes, ...kept];
        r.plan = out.plan;
        if (out.question && (!r.question || r.question.answer != null)) r.question = out.question;
        let n = 0;
        for (const t of out.tasks) { try { await Cw.assign(r, K.C, { ...t, by: "claude" }); n++; } catch (e) { if (e.code !== "full") throw e; } }
        if (out.reprompt) r.nextIdea = out.reprompt;
        r.source = "claude";
        toast(`The Moderator ran the round with Claude: ${r.takes.length} takes, ${n} new task${n === 1 ? "" : "s"}.`);
      });
    } catch (e) { reportError(e); }
  }
  async function writePack(r) {
    if (trackOf(r)?.versions.length) { ctx.openTrack(r.trackId); return; }
    await act(async () => {
      const st = ctx.settings();
      let it = Pm.comprehend(r.intake, P(), { settings: st, album: r.purpose.album });
      if (it.album !== r.purpose.album) it = Pm.correct(it, { album: r.purpose.album }, P(), st);
      const tr = T();
      const continues = Pm.continuityFor(tr, P(), { album: it.album });
      const pack = Pm.buildPack(it, P(), { ...ctx.opts(), continues, used: Pm.titlesInUse(tr) });
      const t = Pm.placeTrack(tr, { album: pack.album, title: pack.title, intake: r.intake, status: "seed" });
      await Pm.addVersion(t, pack, { source: "engine", changeNote: "First pack, written for the crew round" });
      Pm.enqueue(tr, t.id);
      await ctx.saveTracker();
      r.trackId = t.id; r.title = t.title; r.album = t.album;
      toast(`v1 written: “${t.title}”, ${P().albumById.get(t.album).short} #${t.slot}, queued. The Critic has it next.`);
    });
  }
  function runChecks(r) {
    const t = trackOf(r);
    if (!t?.versions.length) { toast("There's no pack to check yet."); return; }
    act(async () => {
      const ch = Pm.packChecks(Pm.packOf(t), P(), { catalog: ctx.catalog(), settings: ctx.settings() });
      const e = Cw.recordChecks(r, t.versions.length, ch);
      toast(e.ok ? `v${e.v} passed the checks (${ch.score}/100).` : `v${e.v}: ${e.problems.length} problem(s). The Refiner has them.`);
    });
  }
  function doTask(r, t) {
    const run = t.run || RUN_BY_AGENT[t.to] || "done";
    const go = (sel) => setTimeout(() => $(sel)?.scrollIntoView({ behavior: "smooth", block: "start" }), 40);
    if (run === "write") return writePack(r);
    if (run === "check") return runChecks(r);
    if (run === "refine") { if (r.trackId) ctx.openTrack(r.trackId); else toast("Write v1 first."); return; }
    if (run === "made") { const tr = trackOf(r); if (!tr) { toast("Write v1 first."); return; } return act(async () => { Pm.setStatus(T(), tr, "generated"); await ctx.saveTracker(); }); }
    if (run === "rate" || run === "close") return go("#crew-learn");
    if (run === "release") return go("#crew-release");
    if (run === "purpose") return go("#crew-purpose");
    if (run === "practice") return go("#crew-practice");
    if (run === "seed") return go("#crew-learn");
    return act(() => Cw.setTask(r, t.id, "done"));
  }

  // ---------- small pieces ----------
  const pill = (text, cls = "") => h("span", { class: `pill ${cls}`, text });
  const light = (t) => h("span", { class: `light ${t.status === "done" ? "done" : t.status === "open" ? (t.to === "ed" ? "you" : "work") : ""}`, "aria-hidden": "true" });
  const sel = (label, value, options, onchange) => h("select", { "aria-label": label, onchange: (e) => onchange(e.target.value) }, options.map(([v, l]) => h("option", { value: v, selected: v === value }, l)));
  const agentOpts = (ids = Cw.CREW_IDS) => ids.map((id) => [id, name(id)]);

  function QuestionCard(q, { onAnswer = (txt) => answer(q, txt), rate = true } = {}) {
    const box = h("input", { type: "text", placeholder: "Or type your own answer", "aria-label": "Your answer" });
    if (q.answer != null) return h("li", { class: "crewq done" }, h("p", { class: "small", style: "margin:0" }, h("b", { text: q.text }), " ", h("span", { class: "muted", text: q.skipped ? "(skipped)" : `→ ${q.answer}` })),
      rate && !q.rated ? h("div", { class: "row" }, h("button", { class: "btn sm ghost", "aria-label": "Good question", onclick: () => act(() => Cw.rateQuestion(K.crew, q, true)) }, "👍 Good question"), h("button", { class: "btn sm ghost", "aria-label": "Not a useful question", onclick: () => act(() => Cw.rateQuestion(K.crew, q, false)) }, "👎 Not useful")) : null);
    return h("li", { class: "crewq" },
      h("p", { style: "margin:0 0 6px" }, h("b", { text: q.text }), q.why ? h("span", { class: "small muted", text: ` (${q.why})` }) : null),
      h("div", { class: "row", role: "group", "aria-label": "Suggested answers" }, q.suggestions.map((s) => h("button", { class: "btn sm soft", onclick: () => onAnswer(s) }, s))),
      h("div", { class: "row", style: "margin-top:6px" }, h("div", { style: "flex:1 1 220px" }, box),
        h("button", { class: "btn sm primary", onclick: () => onAnswer(box.value) }, "Answer"),
        rate ? h("button", { class: "btn sm ghost", onclick: () => act(() => Cw.skipQuestion(K.crew, q)) }, "Skip") : null));
  }

  function Practice() {
    const pr = practiceToday();
    const open = pr.questions.filter((q) => q.answer == null).length;
    const board = K.rounds.find((r) => r.status === "open");
    return h("details", { class: "card crewpractice", id: "crew-practice", open: open > 0 || !ls.get("flowsmith.crew.practiceSeen", "") || ls.get("flowsmith.crew.practiceSeen", "") !== pr.day, ontoggle: () => ls.set("flowsmith.crew.practiceSeen", pr.day) },
      h("summary", {}, h("b", { text: `Today's practice · ${new Date(pr.day + "T12:00").toLocaleDateString(undefined, { weekday: "long", month: "short", day: "numeric" })}` }), open ? h("span", { class: "count", text: String(open) }) : null),
      h("div", { class: "row", style: "justify-content:space-between;margin-top:8px" },
        h("p", { class: "small muted", style: "margin:0", text: "Every day the crew looks back, tries one better way and asks you a few sharp questions. Your answers teach it which questions are worth asking." }),
        h("button", { class: "btn sm soft", "data-needs-idle": "", onclick: sharpen }, "Sharpen with Claude")),
      h("div", { class: "grid2" },
        h("div", {}, h("h3", { text: "Looking back" }),
          h("ul", { class: "small" }, (pr.claude?.worked?.length ? pr.claude.worked : pr.worked).map((w) => h("li", { text: `✓ ${w}` })), !pr.worked.length && !pr.claude?.worked?.length ? h("li", { class: "muted", text: "Nothing closed since last time. Close a round to teach the crew." }) : null,
            (pr.claude?.stuck?.length ? pr.claude.stuck : pr.stuck).map((s) => h("li", { text: `⏳ ${s}` })))),
        h("div", {}, h("h3", { text: "One better way to try today" }),
          pr.tryNext ? h("p", {}, h("b", { text: pr.tryNext.text }), h("span", { class: "small muted", text: ` → ${name(pr.tryNext.agent)} · from ${pr.tryNext.from}` })) : null,
          board && pr.tryNext ? h("button", { class: "btn sm soft", onclick: () => act(async () => { await Cw.assign(board, K.C, { from: "coach", to: pr.tryNext.agent, text: `Try: ${pr.tryNext.text}`, why: "Today's better way" }); toast(`On ${board.title === "New song" ? "the open round" : `“${board.title}”`}'s board`); }) }, "Put it on the board") : null)),
      h("h3", { text: "Questions for you" }),
      h("ol", { class: "crewqs" }, pr.questions.map((q) => QuestionCard(q))),
      h("details", { class: "journal" }, h("summary", {}, h("b", { text: "How we work (the crew's journal)" })),
        h("ul", { class: "small" }, pr.journal.lines.map((l) => h("li", {}, h("b", { text: `${name(l.agent)}: ` }), l.text, l.watch ? h("span", { class: "muted", text: ` ${l.watch}` }) : null))),
        h("p", { class: "small" }, h("b", { text: "What we learned about ourselves: " }), pr.claude?.journal || pr.journal.lesson),
        K.crew.notes.length ? h("p", { class: "small muted", text: `Your notes to the crew: ${K.crew.notes.slice(-3).map((n) => n.text).join(" · ")}` }) : null));
  }

  function RoundList() {
    const tracks = (T()?.tracks || []).filter((t) => !K.rounds.some((r) => r.trackId === t.id));
    const ta = h("textarea", { id: "crew-new", rows: 2, placeholder: "The next song, in your raw words: what it's about, how it should feel…", "aria-label": "The next song in your words", value: K.draft || ctx.intakeText() || "", oninput: (e) => { K.draft = e.target.value; } });
    const rows = [...K.rounds].sort((a, b) => (a.status === "open") - (b.status === "open") || String(a.createdAt).localeCompare(String(b.createdAt))).reverse();
    return h("section", { class: "card", style: "margin-top:12px" },
      h("h2", { text: "Songs in the crew" }),
      rows.length ? h("ul", { class: "crewrounds" }, rows.map((r) => {
        const cl = Cw.checklist(r, K.C, { st: stateOf(r), crew: K.crew, track: trackOf(r), tracker: T() });
        return h("li", {}, h("button", { type: "button", class: `roundbtn ${K.open === r.id ? "on" : ""}`, "aria-pressed": String(K.open === r.id), onclick: () => { setOpen(K.open === r.id ? null : r.id); ctx.rerender(); } },
          h("span", { class: "rtitle", text: `${r.n}. ${r.title}` }), h("span", { class: "small muted", text: ` ${P().albumById.get(r.album)?.short || ""}` }),
          pill(r.status === "closed" ? `${r.rating}/5 · closed` : (() => { const n = r.tasks.filter((t) => t.status === "open").length; return `${n} open task${n === 1 ? "" : "s"}`; })(), r.status === "closed" ? "ok" : ""),
          h("span", { class: "meter", "aria-label": `${cl.pct}% of the checklist` }, h("i", { style: `width:${cl.pct}%` }))));
      })) : h("p", { class: "small muted", text: "No rounds yet. Start one for your next song: the crew gives its takes and hands out the first tasks." }),
      h("div", { class: "form", style: "margin-top:10px" }, ta,
        h("div", { class: "row" }, h("button", { class: "btn sm primary", onclick: () => newRound($("#crew-new")?.value) }, "Open a round for this song"),
          tracks.length ? sel("Or a song from your albums", "", [["", "…or a song from your albums"], ...tracks.slice(0, 120).map((t) => [t.id, `${P().albumById.get(t.album)?.short} #${t.slot} ${t.title}`])], (id) => { const t = T().tracks.find((x) => x.id === id); if (t) newRound(t.intake || t.title, { track: t }); }) : null)));
  }

  function Purpose(r) {
    const p = r.purpose;
    const set = (k, v) => act(() => { p[k] = String(v).trim(); });
    const field = (k, label, ph, chips = []) => h("label", { class: "field" }, h("span", { text: label }),
      h("input", { type: "text", value: p[k] || "", placeholder: ph, onchange: (e) => set(k, e.target.value) }),
      chips.length && !p[k] ? h("span", { class: "row", style: "margin-top:4px" }, chips.map((c) => h("button", { type: "button", class: "btn sm ghost", onclick: () => set(k, c) }, c))) : null);
    return h("section", { class: "card", id: "crew-purpose", style: "margin-top:12px" }, h("h3", { text: "Purpose: why this song exists" }),
      h("p", { class: "small muted", text: `Your words: “${r.intake}”` }),
      h("div", { class: "grid2" },
        field("feeling", "The one feeling", "joy, longing, praise…"),
        field("listener", "Who it's for, and where they hear it", "Someone on a morning walk", C().questionById.get("q-listener").suggestions),
        field("after", "What they do when it ends", "Replay it", C().questionById.get("q-after").suggestions),
        field("promise", "The promise (title + first 10 seconds say it)", "A fiddle alone, then the whole room sings"),
        h("label", { class: "field" }, h("span", { text: "Album" }), sel("Album", p.album, P().albums.map((a) => [a.id, a.title]), (v) => act(() => { p.album = v; if (!r.trackId) r.album = v; }))),
        h("label", { class: "field" }, h("span", { text: "Step in the thread" }), sel("Thread step", p.thread, P().project.steps.map((s) => [s, s]), (v) => act(() => { p.thread = v; })))));
  }

  function Focus(r) {
    const q = r.question;
    return h("section", { class: "card", style: "margin-top:12px" },
      h("div", { class: "row", style: "justify-content:space-between" }, h("h3", { style: "margin:0", text: "Focus group" }),
        h("div", { class: "row" }, h("button", { class: "btn sm ghost", onclick: () => act(() => { r.seed++; fresh(r); }) }, "New takes"),
          h("button", { class: "btn sm soft", "data-needs-idle": "", onclick: () => runWithClaude(r) }, "Run the round with Claude"))),
      h("p", { class: "small muted", text: Cw.phaseOf(K.crew, K.rounds).id === "standards" ? "Every voice speaks first; the standards come in after." : "No rules yet: every voice, every idea. Standards come later, from what works." }),
      h("ul", { class: "takes" }, r.takes.map((t) => h("li", {}, h("b", { text: `${name(t.agent)}: ` }), t.text))),
      r.plan ? h("div", { class: "grid2" },
        h("div", {}, h("b", { class: "small", text: `We agree${r.plan.by === "claude" ? " (Claude)" : ""}` }), h("ul", { class: "small" }, r.plan.agree.map((x) => h("li", { text: x })))),
        h("div", {}, h("b", { class: "small", text: "We differ" }), h("ul", { class: "small" }, r.plan.differ.map((x) => h("li", { text: x }))))) : null,
      q ? h("div", { class: "notice", style: "margin-top:8px" }, h("b", { text: "The crew asks you: " }),
        q.answer != null ? h("span", {}, q.text, h("span", { class: "muted", text: ` → ${q.answer}` })) :
          h("ol", { class: "crewqs" }, QuestionCard(q, { rate: false, onAnswer: (txt) => { const a = String(txt || "").trim(); if (!a) return; act(async () => { q.answer = a; if (q.id === "q-listener") r.purpose.listener = a; else if (q.id === "q-after") r.purpose.after = a; else K.crew.notes = [...K.crew.notes, { day: today(), text: `${q.text} ${a}` }].slice(-20); }); } }))) : null);
  }

  function Board(r) {
    const tasks = [...r.tasks].sort((a, b) => (a.status !== "open") - (b.status !== "open"));
    const from = h("select", { "aria-label": "From" }, agentOpts(Cw.CREW_IDS.filter((x) => x !== "ed")).map(([v, l]) => h("option", { value: v, selected: v === "moderator" }, l)));
    const to = h("select", { "aria-label": "To" }, agentOpts().map(([v, l]) => h("option", { value: v, selected: v === "packer" }, l)));
    const txt = h("input", { type: "text", placeholder: "One small action", "aria-label": "Task" });
    return h("section", { class: "card", style: "margin-top:12px" },
      h("h3", { text: "Task board: who tasks whom" }),
      h("p", { class: "small muted", text: "The Moderator hands out the next task the moment the last one's work shows. Anything that spends credits, posts or sends goes to you." }),
      h("ul", { class: "board" }, tasks.map((t) => {
        const on = h("select", { "aria-label": "Hand it to" }, [["", "Hand on to…"], ...agentOpts().filter(([id]) => id !== t.to)].map(([v, l]) => h("option", { value: v }, l)));
        return h("li", { class: `task ${t.status}` }, light(t),
          h("div", { class: "tbody" },
            h("div", {}, h("span", { class: "small muted", text: `${name(t.from)} → ` }), h("b", { text: name(t.to) }), h("span", { text: `: ${t.text}` }), t.by === "claude" ? h("span", { class: "small muted", text: " (Claude)" }) : null),
            t.why ? h("div", { class: "small muted", text: `Why: ${t.why}${t.hops.length ? ` · handed on ${t.hops.length}×` : ""}` }) : null,
            t.status === "open" ? h("div", { class: "row acts" },
              h("button", { class: "btn sm primary", onclick: () => doTask(r, t) }, t.to === "ed" && !["made", "rate", "close", "release", "seed"].includes(t.run) ? "Done" : "Do it"),
              h("button", { class: "btn sm soft", onclick: () => act(() => Cw.setTask(r, t.id, "done")) }, "Mark done"),
              on, h("button", { class: "btn sm ghost", onclick: () => { if (!on.value) { toast("Pick who gets it."); return; } act(() => Cw.handOn(r, K.C, t.id, on.value)); } }, "Hand on"),
              h("button", { class: "btn sm ghost", onclick: () => act(() => Cw.setTask(r, t.id, "dropped")) }, "Drop")) : h("div", { class: "small muted", text: t.status === "done" ? "Done" : "Dropped" })));
      })),
      h("div", { class: "row addtask" }, from, h("span", { text: "→" }), to, h("div", { style: "flex:1 1 200px" }, txt),
        h("button", { class: "btn sm soft", onclick: () => { if (!txt.value.trim()) { toast("Write the task first."); return; } act(() => Cw.assign(r, K.C, { from: from.value, to: to.value, text: txt.value, why: "Added by you", by: "ed" })); } }, "Add a task")));
  }

  function Checklist(r) {
    const cl = Cw.checklist(r, K.C, { st: stateOf(r), crew: K.crew, track: trackOf(r), tracker: T() });
    const tick = (id, v) => act(() => { r.ticks = { ...r.ticks, [id]: v }; });
    const plan = Cw.releasePlan(K.crew);
    return h("section", { class: "card", style: "margin-top:12px" },
      h("div", { class: "row", style: "justify-content:space-between" }, h("h3", { style: "margin:0", text: "The song checklist" }), pill(`${cl.done} of ${cl.total} · ${cl.pct}%`, cl.pct === 100 ? "ok" : "")),
      h("span", { class: "meter", style: "display:block;margin:8px 0" }, h("i", { style: `width:${cl.pct}%` })),
      cl.stages.map((s) => h("div", { class: "stage", id: s.id === "release" ? "crew-release" : null },
        h("h4", {}, s.label, h("span", { class: "small muted", text: ` · ${name(s.who)} · ${s.done}/${s.total}` })),
        s.id === "release" ? h("p", { class: "small muted", style: "margin:2px 0 6px" }, plan.text ? `Your plan: ${plan.text}.` : "Your weekly slot, title formula and era aren't set yet: the Coach will ask.") : null,
        h("ul", { class: "ticks" }, s.items.map((i) => i.manual
          ? h("li", {}, h("label", {}, h("input", { type: "checkbox", checked: i.ok, onchange: (e) => tick(i.id, e.target.checked) }), h("span", { text: i.label })))
          : h("li", { class: "autoitem" }, h("span", { class: i.ok ? "y" : "n", text: i.ok ? "✓" : "○" }), h("span", { text: i.label })))),
        s.id === "make" && cl.standards.length ? h("ul", { class: "stdhold" }, cl.standards.map((st) => h("li", {},
          h("span", { text: `Standard: ${st.text}` }),
          h("span", { class: "seg", role: "group", "aria-label": "Held or challenged" }, [["held", "Held"], ["challenged", "Challenge it"]].map(([v, l]) =>
            h("button", { type: "button", "aria-pressed": String(r.held[st.id] === v), onclick: () => act(() => Cw.holdStandard(r, st.id, v)) }, l)))))) : null)));
  }

  function Learn(r) {
    const st = stateOf(r);
    let stars = r.rating || 0;
    const starEl = h("span", { class: "stars", role: "group", "aria-label": "Rating" }, [1, 2, 3, 4, 5].map((i) => h("button", { type: "button", "aria-pressed": String(i <= stars), "aria-label": `${i} star${i > 1 ? "s" : ""}`,
      onclick: (e) => { stars = i; for (const [k, b] of [...e.currentTarget.parentNode.children].entries()) b.setAttribute("aria-pressed", String(k < i)); } }, "★")));
    const why = h("input", { type: "text", value: r.ratingWhy || "", placeholder: "Why, in one line", "aria-label": "Why that rating" });
    const worked = h("input", { type: "text", value: r.worked || "", placeholder: "One thing that worked (e.g. the fiddle alone for two bars)", "aria-label": "What worked" });
    const next = h("input", { type: "text", value: r.tryNext || "", placeholder: "One better way to try next song", "aria-label": "Better way next time" });
    if (r.status === "closed") {
      const seed = h("textarea", { rows: 2, value: r.reprompt || Cw.reprompt(r, K.crew, P()), "aria-label": "The next song's words" });
      return h("section", { class: "card", id: "crew-learn", style: "margin-top:12px" }, h("h3", { text: `Closed at ${r.rating}/5` }),
        h("p", { class: "small" }, h("b", { text: "Worked: " }), r.worked || "-", h("br"), h("b", { text: "Next time: " }), r.tryNext || "-"),
        h("h4", { text: "Seed for the next song" }), seed,
        r.nextIdea ? h("p", { class: "small muted" }, "Claude's idea: ", h("button", { class: "btn sm ghost", onclick: () => { seed.value = r.nextIdea; } }, r.nextIdea)) : null,
        h("div", { class: "row", style: "margin-top:8px" },
          h("button", { class: "btn sm primary", onclick: () => act(() => { r.reprompt = seed.value.trim(); r.seeded = true; }).then(() => ctx.startIntake(seed.value.trim())) }, "Start the next song with this"),
          h("button", { class: "btn sm soft", onclick: () => copy(seed.value, "Seed copied") }, "Copy")));
    }
    return h("section", { class: "card", id: "crew-learn", style: "margin-top:12px" },
      h("h3", { text: "Listen, then learn" }),
      !st.generated ? h("p", { class: "small muted", text: "Make it in Flow Music first (two takes), then come back to rate it." }) : null,
      h("div", { class: "row" }, starEl, h("div", { style: "flex:1 1 220px" }, why)),
      h("div", { class: "form", style: "margin-top:8px" }, worked, next),
      h("div", { class: "row", style: "margin-top:8px" },
        h("button", { class: "btn sm soft", onclick: () => { if (!stars) { toast("Tap the stars first."); return; } act(() => { r.rating = stars; r.ratingWhy = why.value.trim(); }); } }, "Save the rating"),
        h("button", { class: "btn sm primary", onclick: () => act(async () => { await Cw.closeRound(r, K.C, K.crew, { rating: stars || r.rating, why: why.value, worked: worked.value, tryNext: next.value }); r.reprompt = Cw.reprompt(r, K.crew, P()); toast("Closed. What worked goes toward the standards; the next song's seed is ready."); }) }, "Close the round")));
  }

  function Log(r) {
    const out = h("span", { class: "small muted" });
    return h("details", { class: "card", style: "margin-top:12px" }, h("summary", {}, h("b", { text: `Hand-off log (${r.log.length})` })),
      h("ol", { class: "small handlog" }, r.log.map((e) => h("li", {}, h("span", { class: "muted", text: `${new Date(e.at).toLocaleString(undefined, { month: "short", day: "numeric", hour: "numeric", minute: "2-digit" })} · ${e.kind} · ` }), e.from ? `${name(e.from)} → ${name(e.to)}: ` : "", e.text))),
      h("div", { class: "row" }, h("button", { class: "btn sm ghost", onclick: async () => { const v = await Cw.verifyLog(r.log); out.textContent = v.ok ? "✓ The chain checks out: nothing was edited." : `✗ Entry ${v.brokenAt} doesn't match: the log was changed.`; } }, "Check the log"), out));
  }

  function Standards() {
    const cands = Cw.candidates(K.crew, K.rounds, K.C);
    const act_ = active();
    const retired = K.crew.standards.filter((s) => s.status === "retired");
    const ph = Cw.phaseOf(K.crew, K.rounds);
    return h("section", { class: "card", style: "margin-top:12px" }, h("h2", { text: "Standards" }),
      h("p", { class: "small muted", text: `No rules at first. After ${ph.need} songs, anything that kept working shows up here with its proof; you decide if it becomes a standard. Standards reach every agent, and any song can challenge one.` }),
      cands.length ? h("ul", { class: "skills" }, cands.map((c) => {
        const t = h("input", { type: "text", value: c.text, "aria-label": "Word the standard" });
        return h("li", { class: "lesson" }, h("b", { class: "small", text: `${c.label}: worked in ${c.k} songs` }), t,
          h("p", { class: "small muted", text: `${c.evidence.map((e) => `${e.title} ${e.rating}/5`).join(" · ")}. ${c.verified ? `✓ Critic: those songs averaged ${c.avgWith}/5${c.avgWithout != null ? ` vs ${c.avgWithout}/5 without it` : ""}.` : `Critic: not proven yet (${c.avgWith}/5 with it vs ${c.avgWithout}/5 without).`}` }),
          h("div", { class: "row" },
            h("button", { class: "btn sm primary", onclick: () => act(async () => { const s = Cw.approveStandard(K.crew, c, t.value.trim() || c.text); await ctx.addLesson(s.text, `Crew standard after ${s.k} songs (avg ${s.avg ?? "-"}/5)`); toast("It's a standard now. Every agent follows it."); }) }, "Make it a standard"),
            h("button", { class: "btn sm soft", onclick: () => act(() => Cw.deferCandidate(K.crew, c, 2)) }, "Not yet (2 more songs)"),
            h("button", { class: "btn sm ghost", onclick: () => act(() => Cw.deferCandidate(K.crew, c, 5)) }, "No")));
      })) : h("p", { class: "small", text: ph.id === "open" ? `${ph.closed} of ${ph.need} songs closed. Keep going: the crew is still listening.` : "Nothing new has repeated enough to propose." }),
      act_.length ? h("div", {}, h("h3", { text: `In force (${act_.length})` }), h("ol", { class: "skills" }, act_.map((s) => h("li", {}, h("b", { text: s.text }),
        h("span", { class: "small muted", text: ` · after ${s.k} songs${s.avg ? `, ${s.avg}/5` : ""}${(s.challenges || []).length ? ` · ${s.challenges.length} good challenge(s)` : ""} ` }),
        h("button", { class: "btn sm ghost", onclick: () => act(() => Cw.retireStandard(K.crew, s.id, "retired by you")) }, "Retire"))))) : null,
      retired.length ? h("details", {}, h("summary", { class: "small", text: `Retired (${retired.length})` }), h("ul", { class: "small muted" }, retired.map((s) => h("li", { text: `${s.text}${s.why ? ` (${s.why})` : ""}` })))) : null);
  }

  function Roster() {
    return h("details", { class: "card", style: "margin-top:12px" }, h("summary", {}, h("b", { text: "The crew" })),
      h("ul", { class: "crewlist" }, K.C.agents.map((a) => h("li", {}, h("b", { text: a.name }), ` ${a.job} `, h("span", { class: "small muted", text: `(${a.who})` })))),
      h("p", { class: "small muted", text: "Pattern: a focus group with a Moderator (it decides who acts next), then a hand-off chain. Every hand-off is a hash-chained log entry. Only you spend Flow credits, approve standards and publish." }));
  }

  function View() {
    if (!K.crew) {
      ensure().then(() => { if (K.crew) ctx.rerender(); });
      return h("p", { class: K.error ? "notice red" : "muted", text: K.error || "Opening the Crew…" });
    }
    const r = current();
    const ph = Cw.phaseOf(K.crew, K.rounds);
    return h("div", { class: "crewtab" },
      h("div", { class: `notice phase-${ph.id}`, style: "margin:14px 0 0" }, h("b", { text: ph.id === "open" ? "Open rounds. " : ph.id === "learning" ? "Learning. " : "Standards in force. " }), ph.text),
      busyBar(),
      Practice(),
      RoundList(),
      r ? h("div", { class: "round" },
        h("h2", { style: "margin:18px 0 0", text: `${r.n}. ${r.title}` }),
        h("p", { class: "small muted", style: "margin:2px 0 0" }, `${P().albumById.get(r.album)?.title || ""} · ${r.status === "closed" ? "closed" : "open"}`, r.trackId ? [" · ", h("button", { class: "btn sm ghost", onclick: () => ctx.openTrack(r.trackId) }, "Open the song")] : null),
        Purpose(r), Focus(r), Board(r), Checklist(r), Learn(r), Log(r)) : null,
      Standards(),
      Roster());
  }

  /** From the Intake: open a round for the words Ed just typed. */
  function fromIntake(text) { K.draft = text; return newRound(text); }

  return { View, ensure, reset, badge, fromIntake, get crew() { return K.crew; }, get rounds() { return K.rounds; } };
}
