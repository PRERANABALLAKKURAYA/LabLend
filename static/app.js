/* LabLend frontend: every action calls a stored procedure / query, then the Query Inspector
   shows the SQL, the steps, the triggers that fired and the before/after table changes. */
const $ = (s, el = document) => el.querySelector(s);
const $$ = (s, el = document) => [...el.querySelectorAll(s)];
const esc = v => String(v ?? "").replace(/[&<>"]/g, c => ({"&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;"}[c]));
const REDUCE = matchMedia("(prefers-reduced-motion: reduce)").matches;
let STATE = null, QUERIES = [], curQ = null;

async function api(path, body) {
  const opt = body === undefined ? {} : {method: "POST", headers: {"Content-Type": "application/json"}, body: JSON.stringify(body)};
  const r = await fetch(path, opt);
  try { return await r.json(); }
  catch (e) { throw new Error(`The server answered ${r.status} ${r.statusText} for ${path}. Look at the terminal running app.py for the real error (usually MySQL is not running, or the password in config.py is wrong).`); }
}
/* any failed request shows up in the Query Inspector instead of failing silently */
function showFailure(err) {
  const msg = (err && err.message) || String(err);
  if (/Failed to fetch|NetworkError|Load failed/i.test(msg))
    return inspect({ok: false, title: "Cannot reach the server", error: "The browser could not reach the Flask server. Is python app.py still running?"});
  inspect({ok: false, title: "Request failed", error: msg});
}
addEventListener("unhandledrejection", e => { e.preventDefault(); showFailure(e.reason); });
const form = f => Object.fromEntries(new FormData(f).entries());

/* ---------- tables ---------- */
const BADGE = {BLOCKED: "bad", OVERDUE: "bad", UNPAID: "bad", "OUT OF STOCK": "bad", LOW: "warn", BORROWED: "warn",
               ACTIVE: "ok", PAID: "ok", RETURNED: "ok", OK: "ok", LATE: "warn", DAMAGE: "bad"};
function cell(v) {
  if (v === null || v === undefined) return '<span style="color:var(--mute)">NULL</span>';
  const s = String(v);
  return BADGE[s] ? `<span class="badge b-${BADGE[s]}">${esc(s)}</span>` : esc(s);
}
function table(cols, rows) {
  if (!rows.length) return '<p class="empty">No rows.</p>';
  return `<table><thead><tr>${cols.map(c => `<th>${esc(c)}</th>`).join("")}</tr></thead><tbody>` +
    rows.map(r => `<tr>${cols.map(c => `<td>${cell(r[c])}</td>`).join("")}</tr>`).join("") + "</tbody></table>";
}
const sqlHtml = s => esc(s).replace(/\b(SELECT|FROM|JOIN|ON|WHERE|GROUP BY|ORDER BY|HAVING|LIMIT|AND|OR|NOT|EXISTS|AS|CALL|INSERT INTO|VALUES|UPDATE|SET|DESC|DISTINCT|COUNT|SUM|AVG|CASE|WHEN|THEN|ELSE|END|BEGIN|IF|DECLARE|SIGNAL|CREATE|TRIGGER|PROCEDURE|FUNCTION|FOR EACH ROW|AFTER|BEFORE|START TRANSACTION|COMMIT|ROLLBACK|IN|OUT|INTO|NULL|IS|DELETE|DATEDIFF|CURDATE|COALESCE|RETURNS|RETURN|READS SQL DATA|THEN)\b/g, '<span class="k">$1</span>');

/* ---------- Query Inspector ---------- */
function inspect(r) {
  let h = `<div class="ins-title"><span>${esc(r.title || "")}</span><span class="status ${r.ok ? "ok" : "bad"}">${r.ok ? "SUCCESS" : "REJECTED"}</span></div>`;
  h += r.ok ? (r.message ? `<div class="okbox">${esc(r.message)}</div>` : "")
            : `<div class="errbox">${esc(r.error || "Error")}${r.diff ? "<br><small>Transaction rolled back, nothing was saved.</small>" : ""}</div>`;
  if (r.sql) h += `<div class="ins"><h4>1. SQL sent to the database</h4><pre>${sqlHtml(r.sql)}</pre></div>`;
  if (r.steps && r.steps.length) h += `<div class="ins"><h4>2. What happens inside</h4><ol class="steps">${r.steps.map(s => `<li>${esc(s)}</li>`).join("")}</ol></div>`;
  if (r.ok === false && /^(trg_|sp_)/.test(r.error || "")) {
    const n = r.error.split(":")[0];
    h += `<div class="ins"><h4>Rejected by</h4><div class="trig"><span class="n">!</span><div><b>${esc(n)}</b>${esc(r.error.slice(n.length + 1))}</div></div></div>`;
  }
  if (r.triggers && r.triggers.length)
    h += `<div class="ins"><h4>3. Triggers fired (live from Audit_Log)</h4>${r.triggers.map((t, i) =>
      `<div class="trig" style="animation-delay:${i * .12}s"><span class="n">${i + 1}</span><div><b>${esc(t.trigger_name)}</b>${esc(t.message)}</div></div>`).join("")}</div>`;
  if (r.diff) {
    h += `<div class="ins"><h4>4. Database changes</h4>`;
    if (!r.diff.length) h += `<div class="nochange">No table was modified.</div>`;
    r.diff.forEach(d => {
      h += `<div class="diff"><b>${esc(d.table)}</b>`;
      d.inserted.forEach(row => h += `<div class="ln new"><em>+ NEW ROW</em> ${Object.entries(row).filter(([, v]) => v !== null).map(([k, v]) => `${esc(k)}=<b>${esc(v)}</b>`).join(", ")}</div>`);
      d.updated.forEach(u => h += `<div class="ln chg"><b>${esc(d.pk)} ${esc(u.id)}</b>: ${Object.entries(u.changes).map(([c, [o, n]]) => `${esc(c)} <s>${esc(o)}</s> &rarr; <em>${esc(n)}</em>`).join(" &middot; ")}</div>`);
      h += `</div>`;
    });
    h += `</div>`;
  }
  $("#ins-body").innerHTML = h;
  const ins = $("#inspector");
  ins.scrollTop = 0;
  const b = ins.getBoundingClientRect();           // narrow windows put the inspector below the forms
  if (b.top > innerHeight - 120 || b.bottom < 80) ins.scrollIntoView({behavior: REDUCE ? "auto" : "smooth", block: "start"});
}

const safe = fn => { try { return fn(); } catch (e) { console.warn("home effect skipped:", e); } };

/* ---------- animated numbers ---------- */
function countTo(el, to, prefix = "") {
  const end = Number(to);
  if (!isFinite(end)) { el.textContent = prefix + to; return; }
  const from = Number(el.dataset.v ?? 0);
  el.dataset.v = end;
  if (REDUCE || from === end) { el.textContent = prefix + end; return; }
  const t0 = performance.now(), dur = 900;
  const tick = now => {
    const p = Math.min(1, (now - t0) / dur), e = 1 - Math.pow(1 - p, 3);
    el.textContent = prefix + Math.round(from + (end - from) * e);
    if (p < 1) requestAnimationFrame(tick);
  };
  requestAnimationFrame(tick);
}

/* ---------- state / dropdowns ---------- */
async function refresh() {
  STATE = await api("/api/state");
  const s = STATE.stats;
  const tiles = [
    ["Active borrows", s.active_borrows, "", ""], ["Overdue", s.overdue, s.overdue ? "bad" : "", ""],
    ["Unpaid fines", s.unpaid_total, s.unpaid_total > 0 ? "warn" : "", "Rs."], ["Blocked students", s.blocked, s.blocked ? "bad" : "", ""],
    ["Low-stock items", s.low_stock, s.low_stock ? "warn" : "", ""], ["Students", s.students, "", ""]];
  if ($$("#stats .stat").length !== tiles.length)
    $("#stats").innerHTML = tiles.map(([l]) => `<div class="stat"><b>0</b><span>${l}</span></div>`).join("");
  $$("#stats .stat").forEach((el, i) => {
    el.className = "stat " + tiles[i][2];
    countTo($("b", el), tiles[i][1], tiles[i][3]);
  });
  countTo($("#h-active"), s.active_borrows);
  countTo($("#h-overdue"), s.overdue);
  countTo($("#h-fines"), s.unpaid_total, "Rs.");
  const keep = id => $(id).value;
  const fill = (id, items, fn) => { const old = keep(id); $(id).innerHTML = items.map(fn).join(""); if (old) $(id).value = old; };
  const stu = x => `<option value="${x.student_id}">${esc(x.usn)} - ${esc(x.name)}${x.account_status === "BLOCKED" ? " [BLOCKED]" : ""} (holding ${x.holding}/${x.borrow_limit})</option>`;
  fill("#s-student", STATE.students, stu);
  fill("#r-student", STATE.students, stu);
  fill("#s-equip", STATE.equipment, x => `<option value="${x.equipment_id}">${esc(x.name)} - ${x.available_qty}/${x.total_qty} available</option>`);
  fill("#s-borrow", STATE.active, x => `<option value="${x.borrow_id}">#${x.borrow_id} ${esc(x.equipment)} x${x.quantity} - ${esc(x.student)} (due ${x.due_date}${x.days_over > 0 ? ", " + x.days_over + "d late" : ""})</option>`);
  if (!STATE.active.length) $("#s-borrow").innerHTML = "<option value=''>nothing to return</option>";
  fill("#s-fine", STATE.fines, x => `<option value="${x.fine_id}">#${x.fine_id} ${esc(x.student)} - ${x.fine_type} Rs.${x.amount}</option>`);
  if (!STATE.fines.length) $("#s-fine").innerHTML = "<option value=''>no unpaid fines</option>";
  if (!$("#r-lab").options.length) $("#r-lab").innerHTML = '<option value="all">All labs</option>' + STATE.labs.map(l => `<option value="${l.lab_id}">${esc(l.lab_name)}</option>`).join("");
  $("#active-tbl").innerHTML = table(["borrow_id", "student", "equipment", "quantity", "due_date", "status", "days_over"],
    STATE.active.map(a => ({...a, days_over: a.days_over > 0 ? a.days_over + " days late" : "-"})));
  if ($("#tab-tables").classList.contains("on")) loadTable();
}

async function act(path, body) {
  const r = await api(path, body);
  inspect(r);
  try { await refresh(); } catch (e) { console.warn("refresh failed", e); }
  return r;
}

/* ---------- navigation (Home + tabs, hash based so Back works) ---------- */
const TABS = ["home", "operate", "queries", "reports", "tables", "code", "schema"];
function show(tab) {
  if (!TABS.includes(tab)) tab = "home";
  document.body.dataset.view = tab === "home" ? "home" : "app";
  $$("#tabs button").forEach(x => x.classList.toggle("on", x.dataset.tab === tab));
  $$(".tab").forEach(t => t.classList.toggle("on", t.id === "tab-" + tab));
  scope.running = tab === "home";
  if (tab === "home") scope.start();
  if (tab === "tables") loadTable();
  if (tab === "code") loadCode();
  if (tab === "schema") loadSchema();
  window.scrollTo(0, 0);
}
function go(tab) { location.hash === "#" + tab ? show(tab) : (location.hash = tab); }
window.addEventListener("hashchange", () => show(location.hash.slice(1)));
$$("#tabs button").forEach(b => b.onclick = () => go(b.dataset.tab));
$$("[data-go]").forEach(b => b.onclick = e => { e.preventDefault(); go(b.dataset.go); });

/* ---------- forms ---------- */
$("#f-issue").onsubmit = e => { e.preventDefault(); act("/api/issue", form(e.target)); };
$("#f-return").onsubmit = e => { e.preventDefault(); act("/api/return", form(e.target)); };
$("#f-pay").onsubmit = e => { e.preventDefault(); act("/api/pay", {fine_id: $("#s-fine").value}); };
$("#b-overdue").onclick = () => act("/api/overdue", {});
$("#f-student").onsubmit = async e => {
  e.preventDefault();
  const r = await act("/api/student", form(e.target));
  if (r.ok) e.target.reset();
};
$("#b-lab").onclick = async () => {
  const r = await act("/api/lab_report", {lab_id: $("#r-lab").value});
  $("#report-out").innerHTML = r.ok ? `<div class="tblwrap glass">${table(r.results[0].columns, r.results[0].rows)}</div>` : "";
};
$("#b-stmt").onclick = async () => {
  const r = await act("/api/statement", {student_id: $("#r-student").value});
  if (!r.ok) return;
  $("#report-out").innerHTML = ["Student summary", "Items still held"].map((t, i) =>
    `<h3 class="sec">${t}</h3><div class="tblwrap glass">${table(r.results[i].columns, r.results[i].rows)}</div>`).join("");
};

/* ---------- queries ---------- */
async function loadQueries() {
  QUERIES = await api("/api/queries");
  $("#q-list").innerHTML = QUERIES.map(q => `<li data-id="${q.id}"><b>Q${q.id}.</b> ${esc(q.title)}<small>${esc(q.tables.join(" + "))}</small></li>`).join("");
  $$("#q-list li").forEach(li => li.onclick = () => showQuery(+li.dataset.id));
  showQuery(1);
}
function showQuery(id) {
  curQ = QUERIES.find(q => q.id === id);
  $$("#q-list li").forEach(li => li.classList.toggle("on", +li.dataset.id === id));
  $("#q-detail").innerHTML = `<div class="qd"><h3>Q${curQ.id}. ${esc(curQ.title)}</h3><div>${esc(curQ.question)}</div>
    <div class="chips"><span class="chip">${esc(curQ.concept)}</span>${curQ.tables.map(t => `<span class="chip">${esc(t)}</span>`).join("")}</div>
    <pre>${sqlHtml(curQ.sql)}</pre>
    <div class="explainbox"><h4 class="subh">How it works</h4>
    <ol class="steps">${curQ.explain.map(s => `<li>${esc(s)}</li>`).join("")}</ol></div>
    <div class="row-actions"><button class="primary" id="q-run">Run query</button>
    <label><input type="checkbox" id="q-explain"> also show EXPLAIN (optimizer plan)</label></div>
    <div id="q-out"></div></div>`;
  $("#q-run").onclick = runQuery;
}
async function runQuery() {
  const r = await api(`/api/query/${curQ.id}`, {explain: $("#q-explain").checked});
  inspect(r);
  let h = r.ok ? `<div class="tblwrap glass">${table(r.results[0].columns, r.results[0].rows)}</div>` : "";
  if (r.explain) h += `<h4 class="subh" style="margin:14px 0 6px">EXPLAIN</h4><div class="tblwrap glass">${table(r.explain.columns, r.explain.rows)}</div>`;
  $("#q-out").innerHTML = h;
}

/* ---------- tables ---------- */
const TABLES = ["Students", "Student_Profile", "Labs", "Categories", "Equipment", "Borrow_Records", "Returns", "Fines", "Audit_Log"];
$("#t-select").innerHTML = TABLES.map(t => `<option>${t}</option>`).join("");
$("#t-select").value = "Equipment";
async function loadTable() {
  const d = await api("/api/table/" + $("#t-select").value);
  $("#t-out").innerHTML = table(d.columns, d.rows);
}
$("#t-select").onchange = loadTable; $("#t-refresh").onclick = loadTable;

/* ---------- code ---------- */
async function loadCode() {
  const items = await api("/api/code");
  const order = {function: 0, trigger: 1, procedure: 2, view: 3};
  items.sort((a, b) => order[a.type] - order[b.type]);
  $("#code-list").innerHTML = items.map(i => `<div class="codeitem" data-kind="${i.type}" data-name="${esc(i.name)}">
    <span class="chip t">${esc(i.type)}</span><b>${esc(i.name)}</b><small>${esc(i.info)}</small><div style="margin-top:4px;font-size:12px">${esc(i.note)}</div></div>`).join("");
  $$(".codeitem").forEach(el => el.onclick = () => showSource(el.dataset.kind, el.dataset.name, el.querySelector("div").textContent));
}
async function showSource(kind, name, note = "") {
  const d = await api(`/api/source/${kind}/${name}`);
  $("#src-title").textContent = `${kind}: ${name}`; $("#src-note").textContent = note;
  $("#src-code").innerHTML = sqlHtml(d.source);
  $("#src-dlg").showModal();
}
$$("a.src").forEach(a => a.onclick = () => showSource(a.dataset.kind, a.dataset.name));
$("#src-close").onclick = () => $("#src-dlg").close();

/* ---------- schema ---------- */
let schemaLoaded = false;
async function loadSchema() {
  if (schemaLoaded) return; schemaLoaded = true;
  const d = await api("/api/schema");
  const fk = new Set(d.fks.map(f => f.t + "." + f.c)), by = {};
  d.columns.forEach(c => (by[c.t] = by[c.t] || []).push(c));
  $("#schema-cards").innerHTML = Object.entries(by).map(([t, cols]) => `<div class="sch"><b>${esc(t)}</b>` +
    cols.map(c => `<div><span class="${c.k === "PRI" ? "pk" : fk.has(t + "." + c.c) ? "fk" : ""}">${esc(c.c)}${c.k === "PRI" ? " (PK)" : fk.has(t + "." + c.c) ? " (FK)" : ""}</span><span>${esc(c.ty)}</span></div>`).join("") + "</div>").join("");
}

/* =====================================================================
   HOME PAGE
   ===================================================================== */

/* headline: split into letters so they drop in one after another, once on load */
safe(function splitHeadline() {
  let n = 0;
  $$("[data-split]").forEach(el => {
    const words = el.textContent.trim().split(" ");
    el.textContent = "";
    words.forEach((w, wi) => {
      const ws = document.createElement("span"); ws.className = "w";
      [...w].forEach(c => { const s = document.createElement("span"); s.className = "ch"; s.textContent = c; s.style.setProperty("--n", n++); ws.append(s); });
      el.append(ws);
      if (wi < words.length - 1) el.append(" ");
    });
  });
});

/* the cycling component name */
safe(function cycleWords() {
  const track = $("#cycle-track"), count = track.children.length;
  let i = 0;
  if (REDUCE) return;
  setInterval(() => {
    if (document.body.dataset.view !== "home") return;
    i++;
    track.style.setProperty("--i", i);
    if (i === count) {                       // after the clone of word 1, jump back without animating
      setTimeout(() => {
        track.style.transition = "none"; i = 0; track.style.setProperty("--i", 0);
        track.offsetHeight; track.style.transition = "";
      }, 900);
    }
  }, 2300);
  track.appendChild(track.children[0].cloneNode(true));   // seamless loop
});

/* marquee of real components from the sample data */
safe(function marquee() {
  const items = ["Oscilloscope 20MHz", "Arduino Uno R3", "Digital Multimeter", "Breadboard", "Raspberry Pi 4", "ESP32 DevKit", "Function Generator",
    "Soldering Iron", "STM32 Nucleo", "IC 555 Timer", "Servo Motor SG90", "Bench Power Supply", "8051 Trainer Kit", "Ultrasonic Sensor", "Resistor Kit"];
  const dots = ["#b4bf5a", "#7f9a3a", "#4f6b2a"];
  const row = items.map((t, i) => `<span style="--c:${dots[i % 3]}">${t}</span>`).join("");
  $("#marquee").innerHTML = row + row;
});

/* the oscilloscope trace behind the headline; reacts to the pointer */
const scope = safe(() => {
  const cv = $("#scope"), ctx = cv.getContext("2d");
  let w = 0, h = 0, t = 0, mx = .5, my = .5, tx = .5, ty = .5, raf = 0;
  const ctl = {running: true};
  const traces = [
    {c: "rgba(195,206,108,.95)", f: 1.0, a: .26, p: 0,   s: .9,  lw: 2.2},
    {c: "rgba(195,206,108,.45)", f: 1.7, a: .17, p: 1.7, s: -.6, lw: 1.5},
    {c: "rgba(238,241,220,.28)", f: .7,  a: .12, p: 3.1, s: .4,  lw: 1.3}];
  function size() {
    const dpr = Math.min(devicePixelRatio || 1, 2), r = cv.getBoundingClientRect();
    w = r.width; h = r.height; cv.width = w * dpr; cv.height = h * dpr; ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  }
  function frame() {
    mx += (tx - mx) * .06; my += (ty - my) * .06;
    ctx.clearRect(0, 0, w, h);
    ctx.strokeStyle = "rgba(238,241,220,.07)"; ctx.lineWidth = 1; ctx.beginPath();
    for (let x = 0; x <= w; x += w / 10) { ctx.moveTo(x, 0); ctx.lineTo(x, h); }
    for (let y = 0; y <= h; y += h / 4) { ctx.moveTo(0, y); ctx.lineTo(w, y); }
    ctx.stroke();
    const amp = .45 + my * 1.1, freq = 1.4 + mx * 4.5;
    traces.forEach((tr, k) => {
      ctx.beginPath(); ctx.strokeStyle = tr.c; ctx.lineWidth = tr.lw; ctx.lineJoin = "round";
      for (let x = 0; x <= w; x += 3) {
        const u = x / w, ph = u * Math.PI * 2 * tr.f * freq + t * tr.s + tr.p;
        const y = h * (.5 + k * .04) - Math.sin(ph) * h * tr.a * amp - Math.sin(ph * 3 + t) * h * tr.a * .22 * amp * (k === 0 ? 1 : .4);
        x ? ctx.lineTo(x, y) : ctx.moveTo(x, y);
      }
      ctx.stroke();
    });
    t += .016;
    raf = (ctl.running && !REDUCE) ? requestAnimationFrame(frame) : 0;
  }
  ctl.start = () => { if (!raf) { size(); raf = requestAnimationFrame(frame); } };
  addEventListener("resize", () => { if (ctl.running) size(); });
  $("#hero").addEventListener("pointermove", e => {
    const r = $("#hero").getBoundingClientRect();
    tx = (e.clientX - r.left) / r.width; ty = 1 - (e.clientY - r.top) / r.height;
  });
  size(); frame();
  return ctl;
}) || {running: false, start() {}};

/* soft light that follows the pointer on every page (fine pointers only) */
safe(function cursorGlow() {
  const g = $("#glow");
  if (!matchMedia("(pointer: fine)").matches || REDUCE) return;
  addEventListener("pointermove", e => { g.classList.add("on"); g.style.transform = `translate(${e.clientX}px,${e.clientY}px)`; }, {passive: true});
  document.addEventListener("pointerleave", () => g.classList.remove("on"));
});

/* the line through the three steps draws itself the first time it scrolls into view */
safe(function journeyLine() {
  const el = $("#journey");
  if (!("IntersectionObserver" in window)) return el.classList.add("in");
  const io = new IntersectionObserver(es => es.forEach(e => { if (e.isIntersecting) { el.classList.add("in"); io.disconnect(); } }), {threshold: .35});
  io.observe(el);
});

/* gentle fade-up as each home section enters view; the big numbers count up */
safe(function reveal() {
  if (!("IntersectionObserver" in window) || REDUCE) return;
  const targets = $$(".marquee, .band .eyebrow, .band .big-h, .count-line, .journey li, .tile, .nums, .rules-r, .finale");
  const io = new IntersectionObserver(es => es.forEach(e => {
    if (!e.isIntersecting) return;
    e.target.classList.add("in"); io.unobserve(e.target);
    $$("b[data-count]", e.target).forEach(b => { b.textContent = "0"; b.dataset.v = 0; countTo(b, b.dataset.count); });
  }), {threshold: .12});
  targets.forEach(el => {
    el.classList.add("reveal");
    if (el.matches(".journey li, .tile")) el.style.setProperty("--d", ([...el.parentElement.children].indexOf(el) % 3 * .1) + "s");
    io.observe(el);
  });
});

/* the "rules in action" feed beside the headline: a few lines that rotate */
safe(function benchFeed() {
  const feed = $("#feed");
  const msgs = [
    ["sp_issue_equipment", "3 x Arduino Uno issued", "ok"],
    ["trg_borrow_validate", "blocked student rejected", "bad"],
    ["trg_equipment_low_stock", "stock at 20%, warning logged", "warn"],
    ["sp_return_equipment", "1 damaged unit, fine created", "ok"],
    ["sp_pay_fine", "Rs.150 paid, account unblocked", "ok"],
    ["trg_return_validate", "damaged more than borrowed", "bad"]];
  let i = 0;
  const add = () => {
    const [name, text, kind] = msgs[i++ % msgs.length];
    const li = document.createElement("li");
    li.style.setProperty("--c", kind === "ok" ? "var(--ok)" : kind === "bad" ? "var(--bad)" : "var(--warn)");
    li.innerHTML = `<i></i><code>${name}</code><span>${text}</span>`;
    feed.append(li);
    const live = $$("li:not(.out)", feed);
    if (live.length > 3) { const old = live[0]; old.classList.add("out"); setTimeout(() => old.remove(), 600); }
  };
  add(); add(); add();
  if (REDUCE) return;
  setInterval(() => { if (document.body.dataset.view === "home") add(); }, 2800);
});

try { show(location.hash.slice(1) || "home"); } catch (e) { console.error(e); document.body.dataset.view = "home"; }
refresh().catch(e => { ["#h-active", "#h-overdue", "#h-fines"].forEach(s => $(s).textContent = "-"); showFailure(e); });
loadQueries().catch(showFailure);