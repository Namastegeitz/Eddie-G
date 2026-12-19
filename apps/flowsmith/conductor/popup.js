import { CONFIG } from "./config.js";
import { SONG_STATUS } from "./lib.js";

const $ = (s) => document.querySelector(s);
const send = (msg) => chrome.runtime.sendMessage(msg);
const esc = (s) => String(s ?? "").replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]);
const say = (t, bad) => { $("#msg").textContent = t; $("#msg").className = bad ? "bad" : "muted"; };

async function refresh() {
  const r = await send({ type: "popup-get" });
  const v = r.view, s = r.settings;
  $("#ver").textContent = `v${chrome.runtime.getManifest().version}`;
  $("#light").style.background = v.need ? "#4aa8ff" : v.status === "running" ? "#ffb547" : v.status === "done" ? "#3ddc84" : v.status === "paused" ? "#ff6b5a" : "#777";
  for (const k of ["paceSec", "maxWaitMin", "dailyCap"]) if (document.activeElement !== $(`#${k}`)) $(`#${k}`).value = s[k];
  $("#realClicks").checked = !!s.realClicks;
  $("#today").textContent = `(${r.today} used today)`;
  if (v.status === "idle") { $("#status").innerHTML = `<p class="muted">Nothing running. Plan an album in FLOWSMITH's Agents tab, then start it there.</p>`; return; }
  const approve = v.status === "running" && v.need?.kind === "approve-song";
  const btns = approve ? `<button data-a="approve" class="p">Generate this one</button><button data-a="skip">Skip</button><button data-a="stop">Stop</button>`
    : v.status === "running" ? `<button data-a="pause">Pause</button><button data-a="stop">Stop</button>`
    : v.status === "paused" ? `<button data-a="resume" class="p">Resume</button><button data-a="stop">Stop</button>` : "";
  $("#status").innerHTML = `<h2>${esc(v.album.title)}</h2>
    <p>${v.status === "done" ? "Done." : v.status === "stopped" ? "Stopped." : v.status === "paused" ? "Paused." : `Song ${v.i + 1} of ${v.total}.`} ${esc(v.message)}</p>
    ${v.need ? `<p class="ask">${esc(v.need.text)}</p>` : ""}${approve && v.need.prompt ? `<pre class="prompt">${esc(v.need.prompt)}</pre>` : ""}
    <p class="muted">Saving to Downloads › ${esc(v.album.path.replace(/\//g, " › "))}</p>
    <ol>${v.songs.map((x) => `<li class="${x.status === "filed" ? "ok" : x.status === "failed" ? "bad" : ""}">${esc(x.title)}: ${esc(x.note || SONG_STATUS[x.status] || x.status)}</li>`).join("")}</ol>
    <div class="row">${btns}<button data-a="show">Show Flow window</button></div>`;
  for (const b of $("#status").querySelectorAll("button")) b.onclick = async () => { if (b.dataset.a === "show") await send({ type: "open-flow" }); else { const x = await send({ type: "user", action: b.dataset.a }); if (!x.ok) say(x.error, true); } refresh(); };
}

$("#start").onclick = async () => {
  let job;
  try { job = JSON.parse($("#job").value.trim()); } catch { say("That doesn't look like a job. In FLOWSMITH press Copy job, then paste it here.", true); return; }
  const n = job?.songs?.length || 0;
  if (!confirm(`Send ${n} prompt${n === 1 ? "" : "s"} to Flow Music? Flow makes ${n * (job.takes || 2)} songs and uses your Flow credits.`)) return;
  const r = await send({ type: "popup-start", job });
  if (r.ok) { say("Started. Watch the Flow Music window."); $("#job").value = ""; } else say(r.error, true);
  refresh();
};
$("#openFlow").onclick = () => send({ type: "open-flow" });
$("#openApp").onclick = () => chrome.tabs.create({ url: CONFIG.flowsmithUrl });
$("#realClicks").onchange = async (e) => {
  let on = e.target.checked;
  if (on) on = await chrome.permissions.request({ permissions: ["debugger"] }).catch(() => false);
  if (!on) e.target.checked = false;
  await send({ type: "settings", patch: { realClicks: on } });
  say(on ? "Real clicks on. Your browser shows a notice while the Conductor clicks; that's expected." : "Real clicks off.");
};
for (const k of ["paceSec", "maxWaitMin", "dailyCap"]) $(`#${k}`).onchange = (e) => send({ type: "settings", patch: { [k]: Number(e.target.value) } }).then(refresh);
$("#forget").onclick = async () => { await send({ type: "forget" }); say("Forgotten. It will ask again if it can't find a button."); };
$("#diag").onclick = async () => {
  const r = await send({ type: "diagnose" });
  if (!r?.ok) { say(r?.error || "Open Flow Music first.", true); return; }
  await navigator.clipboard.writeText(r.text);
  say("Copied a list of the buttons on the Flow page (no passwords or typed text). Paste it to Claude if something needs fixing.");
};
refresh();
setInterval(refresh, 2000);
