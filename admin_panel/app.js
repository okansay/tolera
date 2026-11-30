/* NefesAl yönetim paneli — bağımlılıksız tek sayfa uygulaması.
 * API: /api/v1/admin/*. Oturum anahtarı sessionStorage'da (sekme kapanınca silinir).
 */
"use strict";
const API = "/api/v1/admin";
const $app = document.getElementById("app");
const $tip = document.getElementById("tip");

// ── Yardımcılar ─────────────────────────────────────────────────────────
const esc = (v) => String(v ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
const fmtD = (s) => (s ? new Date(s).toLocaleDateString("tr-TR") : "—");
const fmtDT = (s) => (s ? new Date(s).toLocaleString("tr-TR", { dateStyle: "short", timeStyle: "short" }) : "—");
const num = (v, d = "—", suf = "") => (v === null || v === undefined ? d : `${v}${suf}`);
const iso = (d) => d.toISOString().slice(0, 10);
const today = () => new Date();
const daysAgo = (n) => { const d = new Date(); d.setDate(d.getDate() - n); return d; };

const S = {
  token: sessionStorage.getItem("nfs_tok"),
  me: null,
  from: iso(daysAgo(29)),
  to: iso(today()),
  studyId: "",
  studies: [],
};

function toast(msg) {
  const t = document.createElement("div");
  t.className = "toast";
  t.textContent = msg;
  document.body.appendChild(t);
  setTimeout(() => t.remove(), 2800);
}

async function api(path, opts = {}) {
  const headers = Object.assign({ "Content-Type": "application/json" }, opts.headers || {});
  if (S.token) headers.Authorization = `Bearer ${S.token}`;
  const r = await fetch(API + path, Object.assign({}, opts, { headers }));
  if (r.status === 401 && S.token && !path.startsWith("/auth/login")) {
    logout("Oturum süresi doldu, tekrar giriş yapın.");
    throw new Error("401");
  }
  if (!r.ok) {
    let msg = `Hata (${r.status})`;
    try {
      const j = await r.json();
      if (typeof j.detail === "string") msg = j.detail;
      else if (Array.isArray(j.detail)) msg = j.detail.map((d) => d.msg).join(", ");
    } catch (_) {}
    throw new Error(msg);
  }
  if (r.status === 204) return null;
  return r.json();
}

async function download(path, fallbackName) {
  const r = await fetch(API + path, { headers: { Authorization: `Bearer ${S.token}` } });
  if (!r.ok) { toast("İndirilemedi"); return; }
  const blob = await r.blob();
  const cd = r.headers.get("Content-Disposition") || "";
  const m = cd.match(/filename="([^"]+)"/);
  const a = document.createElement("a");
  a.href = URL.createObjectURL(blob);
  a.download = m ? m[1] : fallbackName;
  document.body.appendChild(a);
  a.click();
  setTimeout(() => { URL.revokeObjectURL(a.href); a.remove(); }, 1000);
}

function logout(msg) {
  S.token = null; S.me = null;
  sessionStorage.removeItem("nfs_tok");
  if (location.hash === "#/login") route(); else location.hash = "#/login";
  if (msg) setTimeout(() => toast(msg), 50);
}

function qs(o) {
  const p = new URLSearchParams();
  Object.entries(o).forEach(([k, v]) => { if (v !== "" && v !== null && v !== undefined) p.set(k, v); });
  const s = p.toString();
  return s ? `?${s}` : "";
}

// ── Kabuk ───────────────────────────────────────────────────────────────
const NAV = [
  ["#/", "Özet"], ["#/patients", "Hastalar"], ["#/studies", "Çalışmalar ve takip no"],
  ["#/reports", "Raporlar (web + Excel)"], ["#/admins", "Panel kullanıcıları"], ["#/audit", "Denetim kaydı"],
];

function shell(inner) {
  const h = location.hash || "#/";
  const cur = NAV.find(([href]) => (href === "#/" ? h === "#/" || h === "" : h.startsWith(href)));
  return `<div class="topbar noprint"><button class="menu ghost" id="menu" aria-label="Menü">☰</button>
    <span class="brand"><span><b>Nefes</b><i>Al</i></span><span class="tag">Panel</span></span>
    <span class="cur">${cur ? cur[1] : ""}</span></div>
    <div class="scrim" id="scrim"></div>
    <div class="shell"><aside class="side" id="side">
    <div class="brand"><span><b>Nefes</b><i>Al</i></span><span class="tag">Panel</span></div>
    <nav class="nav">${NAV.map(([href, t]) => {
      const on = href === "#/" ? h === "#/" || h === "" : h.startsWith(href);
      return `<a href="${href}" class="${on ? "on" : ""}">${t}</a>`;
    }).join("")}</nav>
    <div class="me">${esc(S.me?.full_name)}<br>${esc(S.me?.email)}${S.me?.is_super ? " · süper admin" : ""}<br>
    <a href="#/password">Şifre değiştir</a> · <a href="#" id="logout">Çıkış</a></div>
  </aside><main class="main">${inner}</main></div>`;
}

function bindShell() {
  const lo = document.getElementById("logout");
  if (lo) lo.onclick = (e) => { e.preventDefault(); logout(); };
  const side = document.getElementById("side"), scrim = document.getElementById("scrim"), menu = document.getElementById("menu");
  const close = () => document.body.classList.remove("nav-open");
  if (menu) menu.onclick = () => document.body.classList.toggle("nav-open");
  if (scrim) scrim.onclick = close;
  if (side) side.querySelectorAll("a").forEach((a) => a.addEventListener("click", close));
}

function periodFilters(extra = "") {
  return `<div class="filters">
    <label class="f">Çalışma<select id="f-study"><option value="">Tüm hastalar</option>${S.studies
      .map((s) => `<option value="${s.id}" ${s.id === S.studyId ? "selected" : ""}>${esc(s.prefix)} — ${esc(s.name)}</option>`)
      .join("")}</select></label>
    <label class="f">Başlangıç<input type="date" id="f-from" value="${S.from}"></label>
    <label class="f">Bitiş<input type="date" id="f-to" value="${S.to}"></label>
    ${extra}
    <button id="f-apply" class="ghost">Uygula</button>
  </div>`;
}

function bindFilters(onApply) {
  const go = () => {
    S.studyId = document.getElementById("f-study").value;
    S.from = document.getElementById("f-from").value || S.from;
    S.to = document.getElementById("f-to").value || S.to;
    onApply();
  };
  document.getElementById("f-apply").onclick = go;
  document.getElementById("f-study").onchange = go;
}

async function loadStudies() {
  try { S.studies = await api("/studies"); } catch (_) { S.studies = []; }
}

// ── Giriş ───────────────────────────────────────────────────────────────
function viewLogin() {
  $app.innerHTML = `<div class="login"><div class="brand" style="justify-content:center"><span><b>Nefes</b><i>Al</i></span><span class="tag">Panel</span></div>
  <div class="card" id="lc">
    <h2>Giriş</h2>
    <input id="em" type="email" placeholder="E-posta" autocomplete="username">
    <input id="pw" type="password" placeholder="Şifre" autocomplete="current-password">
    <div class="err" id="err"></div>
    <button id="go" style="width:100%;justify-content:center">Giriş yap</button>
    <p class="small muted" style="margin-top:12px">Panel yalnızca yetkili hekim ve araştırmacılar içindir. Tüm görüntüleme ve dışa aktarma işlemleri kayıt altındadır.</p>
  </div></div>`;
  const submit = async () => {
    setText("err", "");
    const body = { email: document.getElementById("em").value.trim(), password: document.getElementById("pw").value };
    try {
      const r = await api("/auth/login", { method: "POST", body: JSON.stringify(body) });
      if (r.status === "ok") loggedIn(r.token, r.admin);
    } catch (e) { setText("err", e.message); }
  };
  document.getElementById("go").onclick = submit;
  $app.querySelectorAll("input").forEach((i) => (i.onkeydown = (e) => { if (e.key === "Enter") submit(); }));
}

function loggedIn(token, admin) {
  S.token = token; S.me = admin;
  sessionStorage.setItem("nfs_tok", token);
  const target = admin.must_change_password ? "#/password" : "#/";
  // Adres değişirse hashchange zaten route() çağırır; ikinci çağrı sayfayı
  // iki kez çizip yarışa (null öğeye yazma) yol açıyordu.
  if (location.hash === target) route(); else location.hash = target;
}

// Sayfa değiştikten sonra gelen eski yanıtlar artık var olmayan öğelere
// yazmaya çalışmasın.
function setText(id, text) { const n = document.getElementById(id); if (n) n.textContent = text; }
function setHTML(id, html) { const n = document.getElementById(id); if (n) n.innerHTML = html; return !!n; }
let ROUTE_SEQ = 0;

function viewPassword() {
  const forced = S.me?.must_change_password;
  const inner = `<div class="card" style="max-width:420px">
    <h2>${forced ? "Geçici şifrenizi değiştirin" : "Şifre değiştir"}</h2>
    ${forced ? `<p class="small muted">Size verilen geçici şifreyle giriş yaptınız. Devam etmek için kendi şifrenizi belirleyin.</p>` : ""}
    <label class="f">Mevcut şifre<input type="password" id="cp"></label><br>
    <label class="f">Yeni şifre (en az 10 karakter)<input type="password" id="np"></label><br>
    <label class="f">Yeni şifre tekrar<input type="password" id="np2"></label>
    <div class="err" id="err"></div>
    <button id="save">Kaydet</button></div>`;
  $app.innerHTML = forced ? `<div class="login">${inner}</div>` : shell(`<div class="head"><h1>Şifre</h1></div>${inner}`);
  bindShell();
  document.getElementById("save").onclick = async () => {
    const np = document.getElementById("np").value;
    if (np !== document.getElementById("np2").value) { setText("err", "Yeni şifreler eşleşmiyor"); return; }
    try {
      S.me = await api("/auth/change-password", { method: "POST", body: JSON.stringify({ current_password: document.getElementById("cp").value, new_password: np }) });
      toast("Şifre değiştirildi");
      location.hash = "#/";
    } catch (e) { setText("err", e.message); }
  };
}

// ── Grafikler (SVG, tek seri; üzerine gelince değer) ─────────────────────
function showTip(e, html) {
  $tip.innerHTML = html; $tip.hidden = false;
  const x = Math.min(e.clientX + 12, window.innerWidth - 270);
  $tip.style.left = `${x}px`; $tip.style.top = `${e.clientY + 12}px`;
}
function hideTip() { $tip.hidden = true; }

function chartLine(id, pts, { yMin, yMax, color = "#0090A0", ref = null, refLabel = "", unit = "" }) {
  // pts: [{x: Date, y: number, label: string}]
  const W = 640, H = 190, L = 36, R = 10, T = 10, B = 24;
  if (!pts.length) return `<div class="muted small" style="padding:30px 0;text-align:center">Bu dönemde kayıt yok</div>`;
  const xs = pts.map((p) => +p.x);
  let x0 = Math.min(...xs), x1 = Math.max(...xs);
  if (x0 === x1) { x0 -= 864e5; x1 += 864e5; }
  const lo = yMin ?? Math.min(...pts.map((p) => p.y)) * 0.9, hi = yMax ?? Math.max(...pts.map((p) => p.y)) * 1.1;
  const X = (v) => L + ((v - x0) / (x1 - x0)) * (W - L - R);
  const Y = (v) => T + (1 - (v - lo) / (hi - lo || 1)) * (H - T - B);
  const ticks = 4;
  let g = "";
  for (let i = 0; i <= ticks; i++) {
    const v = lo + ((hi - lo) * i) / ticks;
    g += `<line x1="${L}" x2="${W - R}" y1="${Y(v)}" y2="${Y(v)}"/><text x="${L - 6}" y="${Y(v) + 3}" text-anchor="end">${Math.round(v)}</text>`;
  }
  const d = pts.map((p, i) => `${i ? "L" : "M"}${X(+p.x).toFixed(1)},${Y(p.y).toFixed(1)}`).join("");
  const refEl = ref !== null ? `<line x1="${L}" x2="${W - R}" y1="${Y(ref)}" y2="${Y(ref)}" stroke="#9aa0ab" stroke-dasharray="4 4"/><text x="${W - R}" y="${Y(ref) - 4}" text-anchor="end">${esc(refLabel)}</text>` : "";
  const first = new Date(x0).toLocaleDateString("tr-TR"), last = new Date(x1).toLocaleDateString("tr-TR");
  const dots = pts.map((p, i) => `<circle cx="${X(+p.x)}" cy="${Y(p.y)}" r="4" fill="${color}" stroke="#fff" stroke-width="2"/>
      <circle cx="${X(+p.x)}" cy="${Y(p.y)}" r="12" fill="transparent" data-i="${i}" class="hit"/>`).join("");
  setTimeout(() => {
    const el = document.getElementById(id);
    if (!el) return;
    el.querySelectorAll(".hit").forEach((c) => {
      const p = pts[+c.dataset.i];
      c.onmousemove = (e) => showTip(e, `${esc(p.label || fmtDT(p.x))}<br><b>${p.y}${unit}</b>${p.extra ? `<br>${esc(p.extra)}` : ""}`);
      c.onmouseleave = hideTip;
    });
  });
  return `<svg id="${id}" class="chart" viewBox="0 0 ${W} ${H}" role="img">
    <g class="grid">${g}</g>${refEl}
    <path d="${d}" fill="none" stroke="${color}" stroke-width="2" stroke-linejoin="round"/>${dots}
    <text x="${L}" y="${H - 6}">${first}</text><text x="${W - R}" y="${H - 6}" text-anchor="end">${last}</text></svg>`;
}

function chartBars(id, rows, { color = "#0090A0", unit = "", max = null }) {
  // rows: [{date, v}]
  const W = 640, H = 150, L = 30, R = 8, T = 8, B = 22;
  if (!rows.length) return "";
  const hi = Math.max(max ?? 0, ...rows.map((r) => r.v || 0), 1);
  const bw = (W - L - R) / rows.length;
  const Y = (v) => T + (1 - v / hi) * (H - T - B);
  let bars = "";
  rows.forEach((r, i) => {
    const v = r.v || 0;
    const x = L + i * bw + 1, w = Math.max(1, bw - 2);
    if (v > 0) bars += `<rect x="${x}" y="${Y(v)}" width="${w}" height="${H - B - Y(v)}" rx="${Math.min(4, w / 2)}" fill="${color}"/>`;
    bars += `<rect x="${L + i * bw}" y="${T}" width="${bw}" height="${H - T - B}" fill="transparent" data-i="${i}" class="hit"/>`;
  });
  setTimeout(() => {
    const el = document.getElementById(id);
    if (!el) return;
    el.querySelectorAll(".hit").forEach((c) => {
      const r = rows[+c.dataset.i];
      c.onmousemove = (e) => showTip(e, `${fmtD(r.date)}<br><b>${r.v ?? 0}${unit}</b>`);
      c.onmouseleave = hideTip;
    });
  });
  return `<svg id="${id}" class="chart" viewBox="0 0 ${W} ${H}" role="img">
    <g class="grid"><line x1="${L}" x2="${W - R}" y1="${Y(0)}" y2="${Y(0)}"/><line x1="${L}" x2="${W - R}" y1="${Y(hi)}" y2="${Y(hi)}"/></g>
    <text x="${L - 5}" y="${Y(hi) + 4}" text-anchor="end">${hi}</text><text x="${L - 5}" y="${Y(0)}" text-anchor="end">0</text>
    ${bars}<text x="${L}" y="${H - 5}">${fmtD(rows[0].date)}</text><text x="${W - R}" y="${H - 5}" text-anchor="end">${fmtD(rows[rows.length - 1].date)}</text></svg>`;
}

const levelPill = (l) => (!l ? "—" : `<span class="pill ${l === "Kontrol altında" ? "good" : l === "Kısmen kontrol" ? "warn" : "bad"}">${esc(l)}</span>`);

// ── Özet ────────────────────────────────────────────────────────────────
async function viewHome() {
  await loadStudies();
  $app.innerHTML = shell(`<div class="head"><div><h1>Özet</h1><div class="muted small">Seçilen dönem ve kapsam için</div></div></div>
    ${periodFilters()}<div id="body" class="muted">Yükleniyor…</div>`);
  bindShell();
  bindFilters(viewHome);
  try {
    const s = await api(`/reports/summary${qs({ study_id: S.studyId, from: S.from, to: S.to })}`);
    const card = (v, l) => `<div class="stat"><div class="v">${v}</div><div class="l">${l}</div></div>`;
    const lv = s.act_levels || {};
    document.getElementById("body").outerHTML = `<div class="grid">
      ${card(s.patients, "Hasta")}
      ${card(s.enrolled, "Çalışmada (aktif katılımcı)")}
      ${card(s.withdrawn, "Çalışmadan ayrılan")}
      ${card(s.active_7d, "Son 7 günde etkin")}
      ${card(num(s.mean_last_act), "Ortalama son ACT/C-ACT")}
      ${card(num(s.controlled_pct, "—", "%"), "Kontrol altında (son skor)")}
      ${card(num(s.mean_adherence_planned, "—", "%"), "İlaç uyumu (planlanan doza göre)")}
      ${card(num(s.reliever_per_week), "Kurtarıcı kullanım / hafta (ort.)")}
      ${card(num(s.mean_symptom_days), "Semptomlu gün (ort.)")}
      ${card(num(s.mean_exercise_adherence, "—", "%"), "Egzersiz uyumu (ort.)")}
      ${card(s.pef_records, "PEF ölçümü")}
    </div>
    <div class="card" style="margin-top:14px"><h2>Son skora göre astım kontrolü</h2>
      <div class="row">${["Kontrol altında", "Kısmen kontrol", "Kontrol dışı"].map((k) => `${levelPill(k)} <b>${lv[k] ?? 0}</b>`).join(" &nbsp; ")}
      <span class="muted small">(${s.with_act} hastanın skoru var)</span></div></div>
    <p class="small muted">Uyum (planlanan): alınan doz / planlanan düzenli doz; işaretlenmeyen doz alınmadı sayılır. Ayrıntılı rapor ve Excel için <a href="#/reports">Raporlar</a>.</p>`;
  } catch (e) { setText("body", e.message); }
}

// ── Hastalar ────────────────────────────────────────────────────────────
let sortKey = "last_name", sortDir = 1;
async function viewPatients() {
  await loadStudies();
  const q = sessionStorage.getItem("nfs_q") || "";
  const scope = sessionStorage.getItem("nfs_scope") || "all";
  $app.innerHTML = shell(`<div class="head"><div><h1>Hastalar</h1><div class="muted small">Satıra tıklayınca hasta ayrıntısı açılır</div></div>
      <button id="xl" class="ghost">Listeyi Excel'e indir</button></div>
    ${periodFilters(`<label class="f">Ara<input id="q" placeholder="Ad, e-posta ya da takip no" value="${esc(q)}"></label>
      <label class="f">Kapsam<select id="scope"><option value="all">Hepsi</option><option value="study">Çalışmadakiler</option><option value="none">Çalışmada olmayanlar</option></select></label>`)}
    <div class="card" style="padding:0"><div class="tw" id="tbl"><div class="muted" style="padding:16px">Yükleniyor…</div></div></div>`);
  bindShell();
  document.getElementById("scope").value = scope;
  const reload = () => {
    sessionStorage.setItem("nfs_q", document.getElementById("q").value);
    sessionStorage.setItem("nfs_scope", document.getElementById("scope").value);
    viewPatients();
  };
  bindFilters(reload);
  document.getElementById("q").onkeydown = (e) => { if (e.key === "Enter") reload(); };
  document.getElementById("xl").onclick = () =>
    download(`/reports/export.xlsx${qs({ study_id: S.studyId, scope, from: S.from, to: S.to, sheets: "ozet,hastalar" })}`, "hastalar.xlsx");
  try {
    const r = await api(`/patients${qs({ study_id: S.studyId, q, scope, from: S.from, to: S.to })}`);
    const rows = r.patients;
    const cols = [
      ["study_code", "Takip no"], ["last_name", "Ad soyad"], ["age", "Yaş", 1], ["city", "İl"],
      ["last_act", "Son skor", 1], ["last_act_level", "Kontrol"], ["adherence_planned", "Uyum %", 1],
      ["reliever_events", "Kurtarıcı", 1], ["symptom_days", "Semptom gün", 1], ["pef_count", "PEF", 1],
      ["exercise_adherence", "Egzersiz %", 1], ["last_activity", "Son etkinlik"],
    ];
    const draw = () => {
      rows.sort((a, b) => {
        const x = a[sortKey], y = b[sortKey];
        if (x === y) return 0;
        if (x === null || x === undefined) return 1;
        if (y === null || y === undefined) return -1;
        return (x > y ? 1 : -1) * sortDir;
      });
      setHTML("tbl", !rows.length
        ? `<div class="muted" style="padding:16px">Kayıt yok</div>`
        : `<table><thead><tr>${cols.map(([k, t, n]) => `<th data-k="${k}" class="${n ? "num" : ""}">${t}${sortKey === k ? (sortDir > 0 ? " ▲" : " ▼") : ""}</th>`).join("")}</tr></thead>
        <tbody>${rows.map((p) => `<tr class="click" data-id="${p.user_id}">
          <td>${p.study_code ? `<span class="pill ${p.study_status === "Ayrıldı" ? "" : "brand"}">${esc(p.study_code)}</span>` : `<span class="muted">—</span>`}</td>
          <td><b>${esc(p.first_name)} ${esc(p.last_name)}</b><div class="small muted">${esc(p.email)}</div></td>
          <td class="num">${num(p.age)}</td><td>${esc(p.city || "—")}</td>
          <td class="num">${p.last_act !== null ? `${p.last_act} <span class="small muted">${esc(p.last_act_tool || "")}</span>` : "—"}</td>
          <td>${levelPill(p.last_act_level)}</td>
          <td class="num">${num(p.adherence_planned)}</td><td class="num">${p.reliever_events}</td>
          <td class="num">${p.symptom_days}</td><td class="num">${p.pef_count}</td>
          <td class="num">${num(p.exercise_adherence)}</td><td>${fmtD(p.last_activity)}</td></tr>`).join("")}</tbody></table>
        <div class="small muted" style="padding:8px 10px">${rows.length} hasta · ${fmtD(r.from)} – ${fmtD(r.to)}</div>`);
      document.querySelectorAll("th[data-k]").forEach((th) => (th.onclick = () => {
        if (sortKey === th.dataset.k) sortDir *= -1; else { sortKey = th.dataset.k; sortDir = 1; }
        draw();
      }));
      document.querySelectorAll("tr.click").forEach((tr) => (tr.onclick = () => (location.hash = `#/patients/${tr.dataset.id}`)));
    };
    draw();
  } catch (e) { setHTML("tbl", `<div class="err" style="padding:16px">${esc(e.message)}</div>`); }
}

async function viewPatient(id) {
  await loadStudies();
  $app.innerHTML = shell(`<div class="head"><div><a href="#/patients">← Hastalar</a><h1 id="pname">Hasta</h1><div id="psub" class="muted small"></div></div>
    <div class="row"><button id="pdf" class="ghost">PDF rapor</button><button id="xl">Tüm verisi (Excel)</button></div></div>
    <div class="filters"><label class="f">Başlangıç<input type="date" id="f-from" value="${S.from}"></label>
    <label class="f">Bitiş<input type="date" id="f-to" value="${S.to}"></label><button id="f-go" class="ghost">Uygula</button></div>
    <div id="body" class="muted">Yükleniyor…</div>`);
  bindShell();
  document.getElementById("f-go").onclick = () => {
    S.from = document.getElementById("f-from").value; S.to = document.getElementById("f-to").value; viewPatient(id);
  };
  document.getElementById("pdf").onclick = () => download(`/patients/${id}/report.pdf${qs({ from: S.from, to: S.to })}`, "hasta.pdf");
  document.getElementById("xl").onclick = () => download(`/reports/export.xlsx${qs({ user_id: id, from: S.from, to: S.to })}`, "hasta.xlsx");
  try {
    const d = await api(`/patients/${id}${qs({ from: S.from, to: S.to })}`);
    const p = d.patient;
    setText("pname", `${p.first_name} ${p.last_name}`);
    setHTML("psub", `${esc(p.email)} · ${num(p.age)} yaş · ${esc(p.gender || "")} · ${esc(p.city || "")}${p.district ? " / " + esc(p.district) : ""} · ${esc(p.role)}`);
    const stat = (v, l) => `<div class="stat"><div class="v">${v}</div><div class="l">${l}</div></div>`;
    const tool = d.act.length ? d.act[d.act.length - 1].tool : "ACT";
    const cact = tool && tool.toUpperCase().includes("C");
    const plan = d.action_plan?.details;
    const g = plan?.green || {}, y = plan?.yellow || {}, rz = plan?.red || {};
    document.getElementById("body").outerHTML = `
      <div class="grid">
        ${stat(p.study_code ? esc(p.study_code) : "—", d.study ? `${esc(d.study.name)}${d.study.withdrawn_at ? " (ayrıldı " + fmtD(d.study.withdrawn_at) + ")" : ""}` : "Takip no")}
        ${stat(p.last_act !== null ? p.last_act : "—", `Son ${esc(p.last_act_tool || "skor")} · ${fmtD(p.last_act_at)}`)}
        ${stat(num(p.adherence_planned, "—", "%"), `Uyum (planlanan) · ${p.doses_taken}/${p.doses_planned} doz`)}
        ${stat(p.reliever_events, `Kurtarıcı kullanım · ${p.reliever_puffs} puf`)}
        ${stat(p.symptom_days, `Semptomlu gün · gece ${p.nocturnal_days}`)}
        ${stat(num(p.pef_mean), `PEF ort. · ${p.pef_count} ölçüm`)}
        ${stat(num(p.exercise_adherence, "—", "%"), `Egzersiz · ${p.exercise_complete_days} tam gün`)}
      </div>
      <div class="two" style="margin-top:14px">
        <div class="card"><h2>${cact ? "C-ACT" : "ACT"} skoru (tüm zamanlar)</h2>
          ${chartLine("c-act", d.act.map((a) => ({ x: new Date(a.at), y: a.total, label: `${fmtD(a.at)} · ${a.tool}`, extra: a.level })),
            { yMin: cact ? 0 : 5, yMax: cact ? 27 : 25, ref: 20, refLabel: "20 = kontrol altı sınırı" })}</div>
        <div class="card"><h2>PEF (L/dk)</h2>
          ${chartLine("c-pef", d.pef.map((x) => ({ x: new Date(x.at), y: x.value, extra: x.zone ? `Bölge: ${x.zone}` : "" })),
            { color: "#6B5BD6", unit: " L/dk", ref: d.pef.length && d.pef[d.pef.length - 1].best ? d.pef[d.pef.length - 1].best : null, refLabel: "kişisel en iyi" })}</div>
        <div class="card"><h2>Alınan düzenli doz / gün</h2>${chartBars("c-taken", d.daily.map((r) => ({ date: r.date, v: r.taken })), { unit: " doz" })}</div>
        <div class="card"><h2>Kurtarıcı kullanımı (puf) / gün</h2>${chartBars("c-rel", d.daily.map((r) => ({ date: r.date, v: r.reliever })), { color: "#D4703C", unit: " puf" })}</div>
      </div>
      <div class="card"><h2>İlaçlar</h2><div class="tw"><table><thead><tr><th>İlaç</th><th>Kullanım</th><th>Form</th><th>Doz</th><th>Sıklık / saat</th><th class="num">Kalan</th><th>Durum</th></tr></thead><tbody>
        ${d.medications.map((m) => `<tr><td><b>${esc(m.name)}</b></td><td>${esc(m.usage || m.group)}</td><td>${esc(m.device || "—")}${m.spacer ? " · " + esc(m.spacer) : ""}</td>
          <td>${esc(m.dose || "—")}</td><td>${esc(m.frequency || "—")} ${m.times.length ? "· " + esc(m.times.join(", ")) : ""}</td>
          <td class="num">${m.pack_size ? `${num(m.doses_remaining)} / ${m.pack_size}` : "—"}</td><td>${m.is_active ? "Aktif" : '<span class="muted">Silindi</span>'}</td></tr>`).join("") || `<tr><td colspan="7" class="muted">İlaç girilmemiş</td></tr>`}
      </tbody></table></div></div>
      <div class="two">
        <div class="card"><h2>Eylem planı</h2>${plan ? `<div class="kv">
          <div>Kişisel en iyi PEF</div><div>${num(plan.personal_best, "—", " L/dk")}</div>
          <div>MART</div><div>${plan.mart ? "Evet" : "Hayır"}</div>
          <div>Koruyucu</div><div>${esc(g.preventer?.name || "—")} · sabah ${num(g.preventer_morning)} / akşam ${num(g.preventer_evening)}</div>
          <div>Kurtarıcı</div><div>${esc(g.reliever?.name || "—")} · ${num(g.reliever_puffs)} puf</div>
          <div>Sarı bölge PEF &lt;</div><div>${num(y.pef_below ?? d.action_plan.yellow_pef)}</div>
          <div>Kırmızı bölge PEF &lt;</div><div>${num(rz.pef_below ?? d.action_plan.red_pef)}</div>
          <div>Hekimle dolduruldu</div><div>${plan.reviewed_with_doctor ? "Evet" : "Hayır"}</div>
          <div>Güncelleme</div><div>${fmtDT(d.action_plan.updated_at)}</div></div>` : `<div class="muted">Eylem planı yok</div>`}</div>
        <div class="card"><h2>Hesap ve onaylar</h2><div class="kv">
          <div>Kayıt</div><div>${fmtDT(p.registered_at)}</div>
          <div>KVKK / açık rıza</div><div>${fmtDT(d.profile.kvkk_accepted_at)}${d.profile.consent_version ? ` <span class="muted small">(metin ${esc(d.profile.consent_version)})</span>` : ""}</div>
          <div>Tıbbi bilgilendirme onayı</div><div>${fmtDT(d.profile.disclaimer_accepted_at)}</div>
          <div>Egzersiz hekim onayı</div><div>${fmtDT(d.profile.exercise_consent_at)}</div>
          <div>Çalışmaya katılım</div><div>${d.study ? fmtDT(d.study.assigned_at) : "—"}</div>
          <div>Astım tipi</div><div>${esc(d.profile.asthma_type || "—")} ${d.profile.diagnosis_year ? "· tanı " + d.profile.diagnosis_year : ""}</div>
          <div>Hekim / klinik</div><div>${esc(d.profile.doctor_name || "—")} ${d.profile.doctor_clinic ? "· " + esc(d.profile.doctor_clinic) : ""}</div>
          <div>Son etkinlik</div><div>${fmtDT(p.last_activity)}</div></div></div>
      </div>`;
  } catch (e) { setText("body", e.message); }
}

// ── Çalışmalar ve takip numaraları ──────────────────────────────────────
async function viewStudies() {
  await loadStudies();
  $app.innerHTML = shell(`<div class="head"><div><h1>Çalışmalar ve takip numaraları</h1>
      <div class="muted small">Numaraları burada üretip hastaya verin; hasta kayıtta ya da Ayarlar → Araştırma katılımı'ndan girer.</div></div></div>
    <div class="card"><h2>Yeni çalışma</h2><div class="filters" style="margin:0">
      <label class="f">Kısaltma (2–8 harf)<input id="sp" maxlength="8" placeholder="NFS" style="width:110px;text-transform:uppercase"></label>
      <label class="f" style="flex:1;min-width:220px">Çalışma adı<input id="sn" placeholder="örn. Evde solunum egzersizi RKÇ"></label>
      <button id="sadd">Oluştur</button></div><div class="err" id="serr"></div></div>
    <div class="card" style="padding:0"><div class="tw"><table><thead><tr><th>Kısaltma</th><th>Ad</th><th class="num">Numara</th><th class="num">Katılımcı</th><th class="num">Ayrılan</th><th>Durum</th><th></th></tr></thead><tbody>
      ${S.studies.map((s) => `<tr class="click" data-id="${s.id}"><td><span class="pill brand">${esc(s.prefix)}</span></td><td><b>${esc(s.name)}</b></td>
        <td class="num">${s.codes_total}</td><td class="num">${s.codes_assigned}</td><td class="num">${s.codes_withdrawn}</td>
        <td>${s.is_active ? '<span class="pill good">Açık</span>' : '<span class="pill warn">Kapalı — katılım yok</span>'}</td><td>Numaralar →</td></tr>`).join("") || `<tr><td colspan="7" class="muted">Henüz çalışma yok</td></tr>`}
    </tbody></table></div></div>`);
  bindShell();
  document.querySelectorAll("tr.click").forEach((tr) => (tr.onclick = () => (location.hash = `#/studies/${tr.dataset.id}`)));
  document.getElementById("sadd").onclick = async () => {
    try {
      await api("/studies", { method: "POST", body: JSON.stringify({ prefix: document.getElementById("sp").value.trim(), name: document.getElementById("sn").value.trim() }) });
      toast("Çalışma oluşturuldu"); viewStudies();
    } catch (e) { setText("serr", e.message); }
  };
}

async function viewStudy(id) {
  await loadStudies();
  const s = S.studies.find((x) => x.id === id);
  if (!s) { $app.innerHTML = shell(`<a href="#/studies">← Çalışmalar</a><p>Çalışma bulunamadı</p>`); bindShell(); return; }
  $app.innerHTML = shell(`<div class="head"><div><a href="#/studies">← Çalışmalar</a><h1>${esc(s.prefix)} — ${esc(s.name)}</h1>
      <div class="muted small">Numara biçimi ${esc(s.prefix)}-001-X · son harf kontrol harfidir (yanlış yazımda numara kabul edilmez)</div></div>
      <div class="row"><button id="xl" class="ghost">Numara listesi (Excel)</button><button id="tog" class="${s.is_active ? "danger" : ""}">${s.is_active ? "Çalışmayı kapat" : "Çalışmayı aç"}</button></div></div>
    ${s.is_active ? "" : `<div class="note" style="margin-bottom:14px"><b>Çalışma kapalı.</b> Bu çalışmanın numaralarıyla uygulamadan yeni katılım yapılamaz; hasta “çalışma yeni katılım almıyor” uyarısı görür. Mevcut katılımcıların verisi toplanmaya devam eder. Açmak için sağ üstteki “Çalışmayı aç” düğmesini kullanın.</div>`}
    <div class="card"><div class="filters" style="margin:0">
      <label class="f">Kaç numara üretilsin?<input id="cnt" type="number" min="1" max="500" value="10" style="width:120px"></label>
      <label class="f" style="flex:1;min-width:200px">Not (isteğe bağlı, örn. merkez/kol)<input id="cnote" maxlength="200"></label>
      <button id="gen">Numara üret</button></div><div class="err" id="gerr"></div></div>
    <div class="card" style="padding:0"><div class="tw" id="codes"><div class="muted" style="padding:16px">Yükleniyor…</div></div></div>`);
  bindShell();
  document.getElementById("xl").onclick = () => download(`/studies/${id}/codes.xlsx`, "takip-no.xlsx");
  document.getElementById("tog").onclick = async () => {
    if (s.is_active && !confirm("Çalışma kapatılsın mı?\n\nKapalıyken bu çalışmanın numaralarıyla uygulamadan yeni katılım yapılamaz. İstediğiniz zaman yeniden açabilirsiniz.")) return;
    await api(`/studies/${id}`, { method: "PATCH", body: JSON.stringify({ is_active: !s.is_active }) });
    toast(s.is_active ? "Çalışma kapatıldı (yeni katılım alınmaz)" : "Çalışma açıldı");
    viewStudy(id);
  };
  document.getElementById("gen").onclick = async () => {
    try {
      const r = await api(`/studies/${id}/codes`, { method: "POST", body: JSON.stringify({ count: +document.getElementById("cnt").value, note: document.getElementById("cnote").value || null }) });
      toast(`${r.length} numara üretildi`); viewStudy(id);
    } catch (e) { setText("gerr", e.message); }
  };
  const codes = await api(`/studies/${id}/codes`);
  const lab = { free: "Boş", active: "Katılımcı", withdrawn: "Ayrıldı" };
  const cls = { free: "", active: "good", withdrawn: "warn" };
  setHTML("codes", `<table><thead><tr><th>Takip no</th><th>Durum</th><th>Hasta</th><th>Eşleşme</th><th>Ayrılma</th><th>Not</th><th></th></tr></thead><tbody>
    ${codes.map((c) => `<tr><td><b style="font-family:ui-monospace,monospace;letter-spacing:.5px">${esc(c.code)}</b></td><td><span class="pill ${cls[c.status]}">${lab[c.status]}</span></td>
      <td>${c.user_id ? `<a href="#/patients/${c.user_id}">${esc(c.patient_name || "hasta")}</a>` : "—"}</td><td>${fmtD(c.assigned_at)}</td><td>${fmtD(c.withdrawn_at)}</td>
      <td>${esc(c.note || "")}</td><td class="row">
        <button class="sm ghost" data-copy="${esc(c.code)}">Kopyala</button>
        ${c.user_id ? `<button class="sm danger" data-rel="${c.id}">Eşleşmeyi kaldır</button>` : c.assigned_at ? "" : `<button class="sm danger" data-del="${c.id}">Sil</button>`}</td></tr>`).join("") || `<tr><td colspan="7" class="muted">Numara yok — yukarıdan üretin</td></tr>`}
  </tbody></table>`);
  document.querySelectorAll("[data-copy]").forEach((b) => (b.onclick = () => { navigator.clipboard?.writeText(b.dataset.copy); toast("Kopyalandı"); }));
  document.querySelectorAll("[data-rel]").forEach((b) => (b.onclick = async () => {
    if (!confirm("Bu numaranın hastayla eşleşmesi kaldırılsın mı? Hastanın verileri silinmez; numara yeniden kullanılabilir hale gelir.")) return;
    await api(`/codes/${b.dataset.rel}/release`, { method: "POST" }); viewStudy(id);
  }));
  document.querySelectorAll("[data-del]").forEach((b) => (b.onclick = async () => {
    if (!confirm("Kullanılmamış numara silinsin mi?")) return;
    await api(`/codes/${b.dataset.del}`, { method: "DELETE" }); viewStudy(id);
  }));
}

// ── Raporlar ────────────────────────────────────────────────────────────
const SHEETS = [
  ["ozet", "Özet"], ["hastalar", "Hasta listesi + metrikler"], ["act", "ACT / C-ACT"], ["aqlq", "AQLQ"],
  ["semptom", "Semptomlar"], ["pef", "PEF"], ["ilac", "İlaçlar"], ["ilac_kayit", "İlaç kayıtları (alındı/almadı/kurtarıcı)"],
  ["egzersiz", "Egzersiz"], ["plan", "Eylem planı"],
];
async function viewReports() {
  await loadStudies();
  S.scope = S.scope || "all";
  $app.innerHTML = shell(`<div class="head noprint"><div><h1>Raporlar</h1><div class="muted small">Web üzerinde ayrıntılı rapor ya da Excel çıktısı</div></div></div>
    <div class="noprint">${periodFilters(`<label class="f">Kapsam<select id="scope"><option value="all">Tüm hastalar</option><option value="study">Çalışmadakiler</option><option value="none">Çalışmada olmayanlar</option></select></label>`)}</div>
    <div class="card noprint"><h2>Web raporu</h2>
      <p class="small muted" style="margin-top:0">Özet, tüm hastaların metrik tablosu ve her hasta için ayrı bölüm (takip no, skor gidişi, ilaçlar, eylem planı). Yazdırabilir ya da tarayıcıdan PDF olarak kaydedebilirsiniz.</p>
      <div class="row"><button id="web">Raporu ekranda göster</button><button id="print" class="ghost" disabled>Yazdır / PDF</button></div></div>
    <div id="webreport"></div>
    <div class="card noprint"><h2>Excel çıktısı</h2>
      <div>${SHEETS.map(([k, t]) => `<label class="chk"><input type="checkbox" class="sh" value="${k}" checked> ${t}</label>`).join("")}</div>
      <div class="row" style="margin-top:8px"><button class="sm ghost" id="all">Tümü</button><button class="sm ghost" id="none">Hiçbiri</button></div>
      <hr style="border:0;border-top:1px solid var(--line);margin:14px 0">
      <label class="chk"><input type="checkbox" id="anon"> Kimliksiz (ad, soyad, e-posta çıkarılır; doğum tarihi yerine yıl — istatistik için)</label>
      <div style="margin-top:14px"><button id="dl">Excel indir</button></div>
      <h3 style="margin-top:18px">Hazır Excel raporları</h3><div class="row">
      <button class="ghost" data-q="ozet,hastalar">Hasta listesi ve metrikler</button>
      <button class="ghost" data-q="ozet,act,aqlq">Skorlar (ACT/C-ACT, AQLQ)</button>
      <button class="ghost" data-q="ozet,ilac,ilac_kayit">İlaç uyumu ve kurtarıcı kullanımı</button>
      <button class="ghost" data-q="ozet,semptom,pef">Semptom ve PEF</button>
      <button class="ghost" data-q="ozet,egzersiz">Egzersiz programı</button></div>
      <p class="small muted">Dönem filtresi kayıt tablolarına uygulanır; hasta listesi her zaman tamdır. Tüm dışa aktarımlar ve rapor görüntülemeleri denetim kaydına yazılır.</p></div>`);
  bindShell();
  document.getElementById("scope").value = S.scope;
  bindFilters(() => { S.scope = document.getElementById("scope").value; viewReports(); });
  const get = (sheets) => {
    const identify = !document.getElementById("anon").checked;
    download(`/reports/export.xlsx${qs({ study_id: S.studyId, scope: document.getElementById("scope").value, from: S.from, to: S.to, identify, sheets })}`, "rapor.xlsx");
  };
  document.getElementById("all").onclick = () => document.querySelectorAll(".sh").forEach((c) => (c.checked = true));
  document.getElementById("none").onclick = () => document.querySelectorAll(".sh").forEach((c) => (c.checked = false));
  document.getElementById("dl").onclick = () => {
    const s = [...document.querySelectorAll(".sh:checked")].map((c) => c.value).join(",");
    if (!s) { toast("En az bir sayfa seçin"); return; }
    get(s);
  };
  document.querySelectorAll("[data-q]").forEach((b) => (b.onclick = () => get(b.dataset.q)));
  document.getElementById("print").onclick = () => window.print();
  document.getElementById("web").onclick = async () => {
    S.scope = document.getElementById("scope").value;
    S.studyId = document.getElementById("f-study").value;
    S.from = document.getElementById("f-from").value || S.from;
    S.to = document.getElementById("f-to").value || S.to;
    const box = document.getElementById("webreport");
    box.innerHTML = `<div class="card muted">Rapor hazırlanıyor…</div>`;
    try {
      const r = await api(`/reports/detailed${qs({ study_id: S.studyId, scope: S.scope, from: S.from, to: S.to })}`);
      box.innerHTML = renderWebReport(r);
      document.getElementById("print").disabled = false;
      box.scrollIntoView({ behavior: "smooth" });
    } catch (e) { box.innerHTML = `<div class="card err">${esc(e.message)}</div>`; }
  };
}

function sparkAct(hist) {
  if (!hist.length) return `<span class="muted small">Skor yok</span>`;
  const W = 220, H = 46, P = 4;
  const cact = (hist[hist.length - 1].tool || "").toUpperCase().includes("C");
  const lo = cact ? 0 : 5, hi = cact ? 27 : 25;
  const xs = hist.map((h) => +new Date(h.at));
  let x0 = Math.min(...xs), x1 = Math.max(...xs);
  if (x0 === x1) { x0 -= 864e5; x1 += 864e5; }
  const X = (v) => P + ((v - x0) / (x1 - x0)) * (W - 2 * P);
  const Y = (v) => P + (1 - (v - lo) / (hi - lo)) * (H - 2 * P);
  const d = hist.map((h, i) => `${i ? "L" : "M"}${X(+new Date(h.at)).toFixed(1)},${Y(h.total).toFixed(1)}`).join("");
  return `<svg class="spark" viewBox="0 0 ${W} ${H}" width="${W}" height="${H}" role="img" aria-label="Skor gidişi">
    <line x1="${P}" x2="${W - P}" y1="${Y(20)}" y2="${Y(20)}" stroke="#c9ccd3" stroke-dasharray="3 3"/>
    <path d="${d}" fill="none" stroke="#0090A0" stroke-width="2" stroke-linejoin="round"/>
    ${hist.map((h) => `<circle cx="${X(+new Date(h.at))}" cy="${Y(h.total)}" r="3" fill="#0090A0"><title>${fmtD(h.at)} · ${h.tool} ${h.total}</title></circle>`).join("")}</svg>`;
}

function renderWebReport(r) {
  const s = r.summary, P = r.patients;
  const stat = (v, l) => `<div class="stat"><div class="v">${v}</div><div class="l">${l}</div></div>`;
  const scopeName = S.studyId ? (S.studies.find((x) => x.id === S.studyId) || {}).name : { all: "Tüm hastalar", study: "Çalışmadaki hastalar", none: "Çalışmada olmayanlar" }[S.scope];
  const lv = s.act_levels || {};
  return `<div class="report">
  <div class="card"><div class="row" style="justify-content:space-between"><div><h1 style="margin:0">NefesAl — Ayrıntılı rapor</h1>
    <div class="muted small">${esc(scopeName || "")} · ${fmtD(s.from)} – ${fmtD(s.to)} · oluşturan ${esc(S.me?.full_name)} · ${fmtDT(new Date())}</div></div></div></div>
  <div class="grid">${stat(s.patients, "Hasta")}${stat(s.enrolled, "Aktif katılımcı")}${stat(s.withdrawn, "Ayrılan")}${stat(s.active_7d, "Son 7 günde etkin")}
    ${stat(num(s.mean_last_act), "Ort. son ACT/C-ACT")}${stat(num(s.controlled_pct, "—", "%"), "Kontrol altında")}
    ${stat(num(s.mean_adherence_planned, "—", "%"), "İlaç uyumu (planlanan)")}${stat(num(s.reliever_per_week), "Kurtarıcı / hafta")}
    ${stat(num(s.mean_symptom_days), "Semptomlu gün (ort.)")}${stat(num(s.mean_exercise_adherence, "—", "%"), "Egzersiz uyumu")}</div>
  <div class="card" style="margin-top:14px"><h2>Astım kontrolü (son skor)</h2><div class="row">${["Kontrol altında", "Kısmen kontrol", "Kontrol dışı"].map((k) => `${levelPill(k)} <b>${lv[k] ?? 0}</b>`).join(" &nbsp; ")}<span class="muted small">(${s.with_act} hastanın skoru var)</span></div></div>
  <div class="card" style="padding:0"><h2 style="padding:14px 16px 0">Tüm hastalar</h2><div class="tw"><table><thead><tr>
    <th>#</th><th>Takip no</th><th>Ad soyad</th><th>Durum</th><th class="num">Yaş</th><th>Cinsiyet</th><th>İl</th><th class="num">Son skor</th><th>Kontrol</th>
    <th class="num">Ort. skor</th><th class="num">Uyum % (plan)</th><th class="num">Uyum % (kayıt)</th><th class="num">Doz</th><th class="num">Kurtarıcı</th>
    <th class="num">Semptom gün</th><th class="num">Gece</th><th class="num">PEF ort.</th><th class="num">PEF yeşil %</th><th class="num">Egzersiz %</th><th>Son etkinlik</th></tr></thead><tbody>
    ${P.map((p, i) => `<tr><td class="num">${i + 1}</td><td>${p.study_code ? `<b>${esc(p.study_code)}</b>` : "—"}</td><td><a href="#/patients/${p.user_id}">${esc(p.first_name)} ${esc(p.last_name)}</a></td>
      <td>${esc(p.study_status || "—")}</td><td class="num">${num(p.age)}</td><td>${esc(p.gender || "—")}</td><td>${esc(p.city || "—")}</td>
      <td class="num">${num(p.last_act)}</td><td>${levelPill(p.last_act_level)}</td><td class="num">${num(p.mean_act)}</td>
      <td class="num">${num(p.adherence_planned)}</td><td class="num">${num(p.adherence_recorded)}</td><td class="num">${p.doses_taken}/${p.doses_planned}</td>
      <td class="num">${p.reliever_events}</td><td class="num">${p.symptom_days}</td><td class="num">${p.nocturnal_days}</td><td class="num">${num(p.pef_mean)}</td>
      <td class="num">${num(p.pef_green_pct)}</td><td class="num">${num(p.exercise_adherence)}</td><td>${fmtD(p.last_activity)}</td></tr>`).join("") || `<tr><td colspan="20" class="muted">Hasta yok</td></tr>`}
  </tbody></table></div></div>
  <h2 style="margin:18px 2px 10px">Hasta bazında ayrıntı</h2>
  ${P.map((p, i) => `<div class="card pcard">
    <div class="row" style="justify-content:space-between;align-items:flex-start">
      <div><div class="muted small">${i + 1} / ${P.length}</div><h2 style="margin:2px 0">${esc(p.first_name)} ${esc(p.last_name)}
        ${p.study_code ? `<span class="pill brand" style="font-size:12px;vertical-align:2px">${esc(p.study_code)}</span>` : ""}</h2>
        <div class="small muted">${num(p.age)} yaş · ${esc(p.gender || "")} · ${esc(p.city || "")}${p.district ? " / " + esc(p.district) : ""} · ${esc(p.study_name || "Çalışmada değil")}${p.study_status ? " (" + esc(p.study_status) + ")" : ""} · ${esc(p.email)}</div></div>
      <div>${sparkAct(p.act_history)}<div class="small muted" style="text-align:right">Skor gidişi (kesikli: 20)</div></div></div>
    <div class="kv kv4" style="margin-top:10px">
      <div>Son skor</div><div>${p.last_act !== null ? `${p.last_act} ${esc(p.last_act_tool || "")} · ${fmtD(p.last_act_at)} ${levelPill(p.last_act_level)}` : "—"}</div>
      <div>Dönem ort. skor</div><div>${num(p.mean_act)} (${p.act_count} kayıt)</div>
      <div>İlaç uyumu (planlanan)</div><div>${num(p.adherence_planned, "—", "%")} · ${p.doses_taken}/${p.doses_planned} doz</div>
      <div>İlaç uyumu (kaydedilen)</div><div>${num(p.adherence_recorded, "—", "%")}</div>
      <div>Kurtarıcı kullanımı</div><div>${p.reliever_events} kez · ${p.reliever_puffs} puf</div>
      <div>Semptomlu gün</div><div>${p.symptom_days} (gece ${p.nocturnal_days})</div>
      <div>PEF</div><div>${p.pef_count} ölçüm · ort. ${num(p.pef_mean)} · yeşil %${num(p.pef_green_pct)}</div>
      <div>Egzersiz</div><div>${num(p.exercise_adherence, "—", "%")} · ${p.exercise_complete_days} tam gün</div>
    </div>
    <h3 style="margin-top:12px">İlaçlar</h3>
    ${p.medications.length ? `<table><tbody>${p.medications.map((m) => `<tr><td><b>${esc(m.name)}</b></td><td>${esc(m.usage || m.group)}</td><td>${esc(m.device || "")}${m.spacer ? " · " + esc(m.spacer) : ""}</td><td>${esc(m.dose || "")}</td><td>${esc(m.frequency || "")} ${m.times.length ? "· " + esc(m.times.join(", ")) : ""}</td><td class="num">${m.pack_size ? `kalan ${num(m.doses_remaining)}/${m.pack_size}` : ""}</td></tr>`).join("")}</tbody></table>` : `<div class="muted small">İlaç girilmemiş</div>`}
    <h3 style="margin-top:12px">Eylem planı</h3>
    ${p.action_plan ? `<div class="small">Koruyucu: <b>${esc(p.action_plan.preventer || "—")}</b> · Kurtarıcı: <b>${esc(p.action_plan.reliever || "—")}</b>${p.action_plan.mart ? " · MART" : ""} · Kişisel en iyi PEF ${num(p.action_plan.personal_best)} · Sarı &lt; ${num(p.action_plan.yellow_pef)} · Kırmızı &lt; ${num(p.action_plan.red_pef)} · ${p.action_plan.reviewed ? "hekimle dolduruldu" : "hekim onayı işaretlenmemiş"} · ${fmtD(p.action_plan.updated_at)}</div>` : `<div class="muted small">Eylem planı yok</div>`}
  </div>`).join("")}
  <p class="small muted">Uyum (planlanan): alınan doz / planlanan düzenli doz; işaretlenmeyen doz alınmadı sayılır. Uyum (kaydedilen): alındı / (alındı + almadım).</p>
  </div>`;
}

// ── Panel kullanıcıları ─────────────────────────────────────────────────
async function viewAdmins() {
  const list = await api("/admins");
  const sup = S.me?.is_super;
  $app.innerHTML = shell(`<div class="head"><div><h1>Panel kullanıcıları</h1><div class="muted small">${sup ? "Süper admin olarak kullanıcı ekleyip silebilirsiniz." : "Kullanıcı ekleme/silme yalnızca süper admindedir."}</div></div></div>
    ${sup ? `<div class="card"><h2>Yeni kullanıcı</h2><div class="filters" style="margin:0">
      <label class="f">Ad soyad<input id="an" placeholder="Dr. Ad Soyad"></label>
      <label class="f">E-posta<input id="ae" type="email"></label>
      <label class="chk" style="margin-bottom:8px"><input type="checkbox" id="as"> Süper admin</label>
      <button id="aadd">Ekle</button></div><div class="err" id="aerr"></div><div id="tmp"></div></div>` : ""}
    <div class="card" style="padding:0"><div class="tw"><table><thead><tr><th>Ad</th><th>E-posta</th><th>Yetki</th><th>Şifre</th><th>Son giriş</th><th></th></tr></thead><tbody>
      ${list.map((a) => `<tr><td><b>${esc(a.full_name)}</b></td><td>${esc(a.email)}</td><td>${a.is_super ? '<span class="pill brand">Süper admin</span>' : "Admin"}</td>
        <td>${a.must_change_password ? '<span class="pill warn">Geçici — ilk girişte değişecek</span>' : '<span class="pill good">Kendi şifresi</span>'}</td><td>${fmtDT(a.last_login_at)}</td>
        <td class="row">${sup && a.id !== S.me.id ? `<button class="sm ghost" data-reset="${a.id}">Şifre sıfırla</button><button class="sm danger" data-del="${a.id}">Sil</button>` : ""}</td></tr>`).join("")}
    </tbody></table></div></div>`);
  bindShell();
  const showTmp = (email, pw) => {
    setHTML("tmp", `<div class="note ok" style="margin-top:10px"><b>${esc(email)}</b> için geçici şifre: <code style="font-size:15px">${esc(pw)}</code><br>
      Bu şifre yalnızca şimdi gösterilir. Kişiye güvenli yoldan iletin; ilk girişte kendi şifresini belirleyecek.</div>`);
  };
  if (!sup) return;
  document.getElementById("aadd").onclick = async () => {
    try {
      const r = await api("/admins", { method: "POST", body: JSON.stringify({ full_name: document.getElementById("an").value.trim(), email: document.getElementById("ae").value.trim(), is_super: document.getElementById("as").checked }) });
      await viewAdmins(); showTmp(r.admin.email, r.temp_password);
    } catch (e) { setText("aerr", e.message); }
  };
  document.querySelectorAll("[data-reset]").forEach((b) => (b.onclick = async () => {
    if (!confirm("Şifre sıfırlansın mı? Kullanıcıya yeni geçici şifre verilecek; ilk girişte kendi şifresini belirleyecek.")) return;
    const r = await api(`/admins/${b.dataset.reset}/reset`, { method: "POST" });
    await viewAdmins(); showTmp(r.admin.email, r.temp_password);
  }));
  document.querySelectorAll("[data-del]").forEach((b) => (b.onclick = async () => {
    if (!confirm("Bu panel kullanıcısı silinsin mi?")) return;
    try { await api(`/admins/${b.dataset.del}`, { method: "DELETE" }); toast("Silindi"); viewAdmins(); } catch (e) { toast(e.message); }
  }));
}

// ── Denetim kaydı ───────────────────────────────────────────────────────
const ACTION = {
  login: "Giriş", login_failed: "Hatalı giriş", totp_enabled: "2FA kuruldu", password_changed: "Şifre değişti",
  admin_created: "Kullanıcı eklendi", admin_deleted: "Kullanıcı silindi", admin_reset: "Kullanıcı sıfırlandı",
  study_created: "Çalışma oluşturuldu", study_updated: "Çalışma güncellendi", codes_generated: "Numara üretildi",
  code_released: "Eşleşme kaldırıldı", code_deleted: "Numara silindi", code_note: "Numara notu",
  view_patient: "Hasta görüntülendi", export: "Dışa aktarım",
};
async function viewAudit() {
  const rows = await api("/audit?limit=500");
  $app.innerHTML = shell(`<div class="head"><div><h1>Denetim kaydı</h1><div class="muted small">Son 500 işlem — kim, ne zaman, ne yaptı</div></div></div>
    <div class="card" style="padding:0"><div class="tw"><table><thead><tr><th>Zaman</th><th>Kullanıcı</th><th>İşlem</th><th>Hedef</th><th>Ayrıntı</th><th>IP</th></tr></thead><tbody>
    ${rows.map((a) => `<tr><td>${fmtDT(a.at)}</td><td>${esc(a.admin_email || "—")}</td><td>${esc(ACTION[a.action] || a.action)}</td>
      <td>${a.target_type === "patient" && a.target_id ? `<a href="#/patients/${esc(a.target_id)}">hasta</a>` : esc([a.target_type, a.target_id].filter(Boolean).join(" "))}</td>
      <td class="small muted" style="white-space:normal;max-width:360px">${esc(a.detail ? Object.entries(a.detail).map(([k, v]) => `${k}: ${Array.isArray(v) ? v.join(",") : v}`).join(" · ") : "")}</td>
      <td class="small muted">${esc(a.ip || "")}</td></tr>`).join("")}
    </tbody></table></div></div>`);
  bindShell();
}

// ── Yönlendirme ─────────────────────────────────────────────────────────
async function route() {
  const seq = ++ROUTE_SEQ;
  hideTip();
  const h = location.hash || "#/";
  if (!S.token) { if (h !== "#/login") { location.hash = "#/login"; return; } viewLogin(); return; }
  try {
    if (!S.me) S.me = await api("/auth/me");
  } catch (_) { return; }
  if (S.me.must_change_password && h !== "#/password") { location.hash = "#/password"; return; }
  try {
    let m;
    if (h === "#/login") { location.hash = "#/"; return; }
    if (h === "#/password") return viewPassword();
    if ((m = h.match(/^#\/patients\/([\w-]+)$/))) return await viewPatient(m[1]);
    if (h.startsWith("#/patients")) return await viewPatients();
    if ((m = h.match(/^#\/studies\/([\w-]+)$/))) return await viewStudy(m[1]);
    if (h.startsWith("#/studies")) return await viewStudies();
    if (h.startsWith("#/reports")) return await viewReports();
    if (h.startsWith("#/admins")) return await viewAdmins();
    if (h.startsWith("#/audit")) return await viewAudit();
    return await viewHome();
  } catch (e) {
    if (seq !== ROUTE_SEQ) return; // kullanıcı başka sayfaya geçti; eski hatayı gösterme
    if (e.message !== "401") { $app.innerHTML = shell(`<div class="err">${esc(e.message)}</div>`); bindShell(); }
  }
}
window.addEventListener("hashchange", route);
route();
