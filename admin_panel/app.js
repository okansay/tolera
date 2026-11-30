/* AiTakip hekim/araştırma paneli — bağımlılıksız tek sayfa uygulaması.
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
  token: sessionStorage.getItem("tlr_tok"),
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
  sessionStorage.removeItem("tlr_tok");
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
  ["#/reports", "Raporlar (Excel)"], ["#/instruments", "Ölçek metinleri"], ["#/education", "Eğitim videoları"], ["#/admins", "Panel kullanıcıları"], ["#/audit", "Denetim kaydı"],
];

function shell(inner) {
  const h = location.hash || "#/";
  const cur = NAV.find(([href]) => (href === "#/" ? h === "#/" || h === "" : h.startsWith(href)));
  return `<div class="topbar noprint"><button class="menu ghost" id="menu" aria-label="Menü">☰</button>
    <span class="brand"><span class="wm"><b>Ai</b><img class="t" src="t.svg" alt="T"><i>akip</i></span><span class="tag">Panel</span></span>
    <span class="cur">${cur ? cur[1] : ""}</span></div>
    <div class="scrim" id="scrim"></div>
    <div class="shell"><aside class="side" id="side">
    <div class="brand"><span class="wm"><b>Ai</b><img class="t" src="t.svg" alt="T"><i>akip</i></span><span class="tag">Panel</span></div>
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
  $app.innerHTML = `<div class="login"><div class="brand" style="justify-content:center"><span class="wm"><b>Ai</b><img class="t" src="t.svg" alt="T"><i>akip</i></span><span class="tag">Panel</span></div>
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
  sessionStorage.setItem("tlr_tok", token);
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


const MEAS = { fev1_pct: ["FEV1 (% beklenen)", "%"], fev1_l: ["FEV1", "L"], fvc_l: ["FVC", "L"], fev1_fvc: ["FEV1/FVC", "%"], pef: ["PEF", "L/dk"], feno: ["FeNO", "ppb"], blood_eos: ["Kan eozinofili", "hücre/µL"], total_ige: ["Total IgE", "kU/L"] };
const SIZE = { none: "Yok", lt_2_5: "<2,5 cm", "2_5_to_10": "2,5–10 cm", gt_10: ">10 cm" };
const SKIP = { forgot: "Unuttu", side_effect: "Yan etki", travel: "Seyahat", ran_out: "İlaç bitti", child_refused: "Çocuk istemedi", family_refused: "Aile istemedi", financial: "Ekonomik", illness: "Hastalık", asthma_flare: "Astım kötüleşmesi", oral_lesion: "Ağızda yara/diş", doctor_advice: "Hekim önerisi", no_benefit: "Fayda görmedi", taste_inconvenient: "Tat/kullanım", other: "Diğer" };

function courseSummary(c) {
  const s = c.summary || {};
  const rc = s.reaction_counts || {};
  const lr = s.last_reaction;
  const lrTxt = lr ? `${fmtD(lr.at)} · ${CAT[lr.category] || lr.category}${lr.wao_systemic_grade ? " WAO " + lr.wao_systemic_grade : ""}` : "—";
  const reasons = Object.entries(s.skip_reasons_30d || {}).map(([k, n]) => `${SKIP[k] || k} (${n})`).join(", ");
  const site = { left_arm: "Sol kol", right_arm: "Sağ kol" };
  const isScit = c.route_code === "scit";
  const PR = { side_effect: "Yan etki", illness: "Hastalık/enfeksiyon", asthma_flare: "Astım kötüleşmesi", pregnancy: "Gebelik", surgery_dental: "Ameliyat/diş", vaccination: "Aşı", travel: "Seyahat", ran_out: "İlaç bitti", financial: "Ekonomik", access_time: "Ulaşım/zaman", no_benefit: "Fayda görmeme", child_refused: "Çocuk istemedi", family_refused: "Aile istemedi", doctor_decision: "Hekim kararı", other: "Diğer" };
  const pauseTxt = (s.pauses || []).map((p) => `${fmtD(p.start_date)}–${p.end_date ? fmtD(p.end_date) : "<b>sürüyor</b>"} (${p.days} g): ${PR[p.reason] || p.reason}${p.decided_by === "doctor" ? ", hekim" : p.decided_by === "patient" ? ", hasta" : ""}${p.resume_note ? " · devam: " + esc(p.resume_note) : ""}`).join("<br>");
  const rows = isScit ? [
    ["Faz", c.phase], ["Başlangıç", fmtD(c.start)], ["İdame dozu / aralık", `${esc(c.maintenance_dose || "—")} / ${num(c.interval_days)} gün`],
    ["Son uygulama", `${fmtDT(s.last_dose_at)}${s.last_dose_amount ? " · " + esc(s.last_dose_amount) : ""}`],
    ["Son kol → öneri", `${site[s.last_site] || "—"} → ${site[s.suggested_site] || "—"}`],
    ["Sonraki uygulama", fmtD(s.next_dose_due)],
    ["Zamanında (12 ay)", s.on_time_pct != null ? `%${num(s.on_time_pct)} · ${num(s.late_injections_12m)} gecikme` : "—"],
    ["Atlanan/ertelenen (30 g)", `${num(s.doses_missed_30d)}${reasons ? " · " + esc(reasons) : ""}`],
    ["Reaksiyonlar", `lokal ${num(rc.injection_local)} · büyük lokal ${num(rc.large_local)} · sistemik ${num(rc.systemic)}`],
    ["Son reaksiyon", lrTxt],
    ["Ara verme", pauseTxt || "—"],
  ] : [
    ["Faz", c.phase], ["İlk doz", fmtD(s.first_dose_date || c.start)], ["Günlük doz", esc(c.maintenance_dose || "—")],
    ["Uygulama saati (olağan)", esc(s.usual_time || "—")], ["Son doz", fmtDT(s.last_dose_at)],
    ["Ev uyumu (kayıt)", `%${num(s.adherence_30d)} (30 g) · %${num(s.adherence_90d)} (90 g)`],
    ["Öz bildirim (4 hafta)", s.self_reported_adherence_4w != null ? `%${num(s.self_reported_adherence_4w)}` : "—"],
    ["Alınan / atlanan (30 g)", `${num(s.doses_taken_30d)} / ${num(s.doses_missed_30d)}${s.days_unrecorded_30d != null ? ` · kayıtsız gün ${s.days_unrecorded_30d}` : ""}`],
    ["Atlama nedenleri", esc(reasons || "—")],
    ["Yan etkiler", `oral lokal ${num(rc.oral_local)} · GI ${num(rc.gi_local)} · sistemik ${num(rc.systemic)}`],
    ["Son reaksiyon", lrTxt],
    ["Ara verme", pauseTxt || "—"],
  ];
  return `<div class="card"><h2>${isScit ? "SCIT" : "SLIT"} — ${esc(c.product || c.route)}${s.active_pause ? ' <span class="pill warn">Ara verildi</span>' : ""} <span class="muted small">${esc(c.allergens.join(", "))}</span></h2>
    <div class="kv">${rows.map(([k, v]) => `<div>${k}</div><div>${v}</div>`).join("")}</div></div>`;
}

function timelineSvg(tl) {
  const M = tl.monthly || [];
  const n = Math.max(M.length, 1), W = 900, L = 150, R = 10, ph = 46, gap = 8;
  const panels = [
    ["AİT dozu (adet)", M.map((m) => m.doses), "bar", "#0F766E"],
    ["Rinit skoru CSMS (0–6)", M.map((m) => m.csms), "line", "#2563EB"],
    ["İlaç skoru dMS (0–3)", M.map((m) => m.dms), "line", "#D97706"],
    ["Astım kontrolü", M.map((m) => (m.asthma_control ? m.asthma_control.value : null)), "line", "#7C3AED"],
    ["Kurtarıcı (puf/ay)", M.map((m) => m.reliever_puffs), "bar", "#DC2626"],
    ["FEV1 (% beklenen)", M.map((m) => m.fev1_pct), "line", "#059669"],
    ["FeNO (ppb)", M.map((m) => m.feno), "line", "#9333EA"],
    ["Sistemik reaksiyon", M.map((m) => m.systemic), "bar", "#B91C1C"],
  ];
  const H = panels.length * (ph + gap) + 24, step = (W - L - R) / n;
  let out = `<svg viewBox="0 0 ${W} ${H}" style="width:100%;height:auto;font-family:inherit">`;
  panels.forEach(([label, vals, kind, color], i) => {
    const y0 = i * (ph + gap);
    out += `<rect x="${L}" y="${y0}" width="${W - L - R}" height="${ph}" fill="#FAFAFB" stroke="#E5E7EB"/>`;
    out += `<text x="4" y="${y0 + ph / 2 + 4}" font-size="12" fill="#374151">${label}</text>`;
    const nums = vals.filter((v) => v != null);
    if (!nums.length || (kind === "bar" && !nums.some((v) => v > 0))) { out += `<text x="${L + 8}" y="${y0 + ph / 2 + 4}" font-size="11" fill="#9CA3AF">veri yok</text>`; return; }
    const hi = Math.max(...nums) || 1;
    out += `<text x="${L - 4}" y="${y0 + 11}" font-size="10" fill="#6B7280" text-anchor="end">${+hi.toFixed(1)}</text>`;
    let prev = null;
    vals.forEach((v, j) => {
      const cx = L + step * (j + 0.5);
      if (v == null) { if (kind === "line") prev = null; return; }
      const h = (v / hi) * (ph - 8);
      if (kind === "bar") { const bw = Math.min(step * 0.6, 26); out += `<rect x="${cx - bw / 2}" y="${y0 + ph - 2 - h}" width="${bw}" height="${Math.max(h, 1)}" fill="${color}" rx="2"><title>${M[j].month}: ${v}</title></rect>`; }
      else { const py = y0 + ph - 4 - h; if (prev) out += `<line x1="${prev[0]}" y1="${prev[1]}" x2="${cx}" y2="${py}" stroke="${color}" stroke-width="2"/>`; out += `<circle cx="${cx}" cy="${py}" r="3.5" fill="${color}"><title>${M[j].month}: ${+(+v).toFixed(2)}${kind === "line" && i === 3 && M[j].asthma_control ? " (" + M[j].asthma_control.instrument + ")" : ""}</title></circle>`; prev = [cx, py]; }
    });
  });
  M.forEach((m, j) => { out += `<text x="${L + step * (j + 0.5)}" y="${H - 6}" font-size="11" fill="#4B5563" text-anchor="middle">${m.month.slice(2).replace("-", "/")}</text>`; });
  return out + "</svg>";
}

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
    document.getElementById("body").outerHTML = `<div class="grid">
      ${card(s.patients, "Kayıtlı profil")}
      ${card(s.with_active_course, "Aktif immünoterapi")}
      ${card(s.venom, "Venom immünoterapisi")}
      ${card(num(s.mean_slit_adherence, "—", "%"), "SLIT doz uyumu (ort.)")}
      ${card(num(s.mean_csms), "Ortalama CSMS (0–6)")}
      ${card(s.diary_users, "Günlük tutan hasta")}
      ${card(s.reactions, "Yan etki kaydı")}
      ${card(s.systemic_reactions, "Sistemik reaksiyon")}
      ${card(s.unconfirmed_systemic, "Onay bekleyen sistemik")}
      ${card(s.stings, "Arı sokması")}
    </div>
    ${s.unconfirmed_systemic ? `<div class="card" style="margin-top:14px;border-color:#E07A6F"><b>${s.unconfirmed_systemic}</b> sistemik reaksiyon hekim onayı bekliyor. <a href="#/patients">Hastalar</a> listesinde "Onay bekleyen" sütununa göre sıralayın.</div>` : ""}
    <p class="small muted">CSMS: EAACI birleşik semptom–ilaç skoru. SLIT uyumu: dönemdeki doz günü / takvim günü. Reaksiyon dereceleri WAO 2013 (SLIT lokal) ve WAO 2024 (sistemik) ölçütlerine göre önerilir; hasta ayrıntısından onaylanır.</p>`;
  } catch (e) { setText("body", e.message); }
}

// ── Hastalar ────────────────────────────────────────────────────────────
let sortKey = "last_name", sortDir = 1;
async function viewPatients() {
  await loadStudies();
  const q = sessionStorage.getItem("tlr_q") || "";
  const scope = sessionStorage.getItem("tlr_scope") || "all";
  $app.innerHTML = shell(`<div class="head"><div><h1>Hastalar</h1><div class="muted small">Satıra tıklayınca hasta ayrıntısı açılır</div></div>
      <button id="xl" class="ghost">Excel'e indir</button></div>
    ${periodFilters(`<label class="f">Ara<input id="q" placeholder="Ad, e-posta ya da takip no" value="${esc(q)}"></label>
      <label class="f">Kapsam<select id="scope"><option value="all">Hepsi</option><option value="study">Çalışmadakiler</option><option value="none">Çalışmada olmayanlar</option></select></label>`)}
    <div class="card" style="padding:0"><div class="tw" id="tbl"><div class="muted" style="padding:16px">Yükleniyor…</div></div></div>`);
  bindShell();
  document.getElementById("scope").value = scope;
  const reload = () => {
    sessionStorage.setItem("tlr_q", document.getElementById("q").value);
    sessionStorage.setItem("tlr_scope", document.getElementById("scope").value);
    viewPatients();
  };
  bindFilters(reload);
  document.getElementById("q").onkeydown = (e) => { if (e.key === "Enter") reload(); };
  document.getElementById("xl").onclick = () =>
    download(`/export.xlsx${qs({ study_id: S.studyId, scope, from: S.from, to: S.to })}`, "tolera.xlsx");
  try {
    const r = await api(`/patients${qs({ study_id: S.studyId, q, scope, from: S.from, to: S.to })}`);
    const rows = r.patients;
    const cols = [
      ["study_code", "Takip no"], ["last_name", "Ad soyad"], ["age", "Yaş", 1], ["courses", "Tedavi"],
      ["slit_adherence", "SLIT uyum %", 1], ["scit_doses", "SCIT doz", 1], ["diary_days", "Günlük gün", 1],
      ["mean_csms", "Ort. CSMS", 1], ["systemic_reactions", "Sistemik", 1], ["unconfirmed_systemic", "Onay bekleyen", 1],
      ["max_wao", "En yüksek WAO", 1], ["stings", "Sokma", 1], ["last_activity", "Son etkinlik"],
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
          <td class="num">${num(p.age)}</td><td class="small">${esc(p.courses || "—")}</td>
          <td class="num">${num(p.slit_adherence)}</td><td class="num">${p.scit_doses}</td>
          <td class="num">${p.diary_days}</td><td class="num">${num(p.mean_csms)}</td>
          <td class="num">${p.systemic_reactions ? `<span class="pill bad">${p.systemic_reactions}</span>` : 0}</td>
          <td class="num">${p.unconfirmed_systemic ? `<span class="pill warn">${p.unconfirmed_systemic}</span>` : 0}</td>
          <td class="num">${num(p.max_wao)}</td><td class="num">${p.stings}</td><td>${fmtD(p.last_activity)}</td></tr>`).join("")}</tbody></table>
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

const CAT = { local_slit: "Lokal (SLIT)", local_scit: "Lokal (enjeksiyon)", large_local: "Büyük lokal", systemic: "Sistemik" };
const INSECT = { honeybee: "Bal arısı", wasp: "Yaban arısı", hornet: "Eşek arısı", unknown: "Bilinmiyor" };

async function viewPatient(id) {
  await loadStudies();
  $app.innerHTML = shell(`<div class="head"><div><a href="#/patients">← Hastalar</a><h1 id="pname">Hasta</h1><div id="psub" class="muted small"></div></div>
    <div class="row"><button id="pdf" class="ghost">PDF rapor</button></div></div>
    <div class="filters"><label class="f">Başlangıç<input type="date" id="f-from" value="${S.from}"></label>
    <label class="f">Bitiş<input type="date" id="f-to" value="${S.to}"></label><button id="f-go" class="ghost">Uygula</button></div>
    <div id="body" class="muted">Yükleniyor…</div>`);
  bindShell();
  document.getElementById("f-go").onclick = () => {
    S.from = document.getElementById("f-from").value; S.to = document.getElementById("f-to").value; viewPatient(id);
  };
  document.getElementById("pdf").onclick = () => download(`/patients/${id}/report.pdf${qs({ from: S.from, to: S.to })}`, "hasta.pdf");
  try {
    const d = await api(`/patients/${id}${qs({ from: S.from, to: S.to })}`);
    const p = d.row, pr = d.profile;
    setText("pname", `${p.first_name} ${p.last_name}`);
    setHTML("psub", `${esc(p.email)} · ${num(p.age)} yaş · ${esc(p.gender || "")} · ${esc(p.city || "")} · ${esc(p.role)}${p.study_code ? ` · <span class="pill brand">${esc(p.study_code)}</span>` : ""}`);
    const stat = (v, l) => `<div class="stat"><div class="v">${v}</div><div class="l">${l}</div></div>`;
    document.getElementById("body").outerHTML = `
      <div class="grid">
        ${stat(num(p.slit_adherence, "—", "%"), "SLIT doz uyumu")}
        ${stat(p.scit_doses, "SCIT/VIT dozu (dönem)")}
        ${stat(num(p.mean_csms), `Ort. CSMS · ${p.diary_days} gün`)}
        ${stat(num(p.mean_vas), "Ort. VAS genel")}
        ${stat(p.systemic_reactions, `Sistemik reaksiyon · en yüksek WAO ${num(p.max_wao)}`)}
        ${stat(p.stings, "Arı sokması (dönem)")}
      </div>
      <div class="card"><h2>Klinik özet</h2><div class="kv">
        <div>Yaş</div><div>${num(p.age)}</div>
        <div>Kilo / boy</div><div>${pr.weight_kg != null ? num(pr.weight_kg) + " kg" : "—"} / ${pr.height_cm != null ? num(pr.height_cm) + " cm" : "—"}${pr.bmi ? ` (VKİ ${pr.bmi})` : ""}${pr.anthropometry_date ? ` <span class="muted small">${fmtD(pr.anthropometry_date)}</span>` : ""}</div>
        <div>Tanılar</div><div>${esc((pr.diagnoses || []).join(", ") || "—")}</div>
        <div>Astım kontrol durumu</div><div>${d.asthma_control ? `<b>${esc(d.asthma_control.interpretation || String(d.asthma_control.total))}</b> <span class="muted small">(${esc(d.asthma_control.instrument)}, ${fmtD(d.asthma_control.at)})</span>` : "—"}</div>
      </div></div>
      ${d.courses.filter((c) => c.is_active).map((c) => courseSummary(c)).join("")}
      <div class="card"><h2>Birleşik seyir (son 12 ay)</h2><div id="tl" class="muted small">Yükleniyor…</div></div>
      <div class="card"><h2>Ölçümler (FEV1, FeNO, PEF…)</h2>
        <div class="filters" style="margin:0 0 8px">
          <label class="f">Tür<select id="m-kind">${Object.entries(MEAS).map(([k, v]) => `<option value="${k}">${v[0]}</option>`).join("")}</select></label>
          <label class="f">Değer<input id="m-val" type="number" step="any" style="width:110px"></label>
          <label class="f">Tarih<input id="m-date" type="date" value="${new Date().toISOString().slice(0, 10)}"></label>
          <button id="m-add" class="ghost">Ekle</button></div>
        <div class="tw"><table><thead><tr><th>Tarih</th><th>Ölçüm</th><th class="num">Değer</th><th>Giren</th><th></th></tr></thead><tbody>
        ${(d.measurements || []).map((m) => `<tr><td>${fmtD(m.date)}</td><td>${esc(m.label)}</td><td class="num">${num(m.value)} ${esc(m.unit)}</td><td>${m.source === "clinic" ? "Hekim" : "Hasta"}</td><td><button class="sm ghost" data-mdel="${m.id}">Sil</button></td></tr>`).join("") || `<tr><td colspan="5" class="muted">Ölçüm yok</td></tr>`}
        </tbody></table></div></div>
      <div class="card"><h2>Tedaviler</h2><div class="tw"><table><thead><tr><th>Grup</th><th>Alerjenler</th><th>Yol</th><th>Ürün</th><th>Protokol</th><th>Faz</th><th>Başlangıç</th><th>Plan. bitiş</th><th class="num">Uyum %</th><th>Venom</th></tr></thead><tbody>
        ${d.courses.map((c) => `<tr><td>${c.group === "venom" ? "Venom" : "Aero"}</td><td class="small">${esc(c.allergens.join(", "))}</td><td>${esc(c.route)}</td><td>${esc(c.product || "—")}</td>
          <td>${esc(c.protocol || "—")}</td><td>${esc(c.phase)}${c.is_active ? "" : ' <span class="muted small">(pasif)</span>'}</td><td>${fmtD(c.start)}</td><td>${fmtD(c.planned_end)}</td>
          <td class="num">${num(c.adherence)}</td><td class="small">${c.group === "venom" ? `triptaz ${num(c.tryptase)} · index WAO ${num(c.index_grade)} · otoenj. ${c.autoinjector ? "var" : "—"}${c.autoinjector_expiry ? " (SKT " + fmtD(c.autoinjector_expiry) + ")" : ""}` : ""}</td></tr>`).join("") || `<tr><td colspan="10" class="muted">Tedavi girilmemiş</td></tr>`}
      </tbody></table></div></div>
      <div class="two">
        <div class="card"><h2>Günlük CSMS (0–6)</h2>
          ${chartLine("c-csms", d.daily.filter((r) => r.csms !== null).map((r) => ({ x: new Date(r.date), y: r.csms, extra: `dSS ${r.dss} + dMS ${r.dms}` })), { yMin: 0, yMax: 6 })}</div>
        <div class="card"><h2>VAS genel (0–100)</h2>
          ${chartLine("c-vas", d.daily.filter((r) => r.vas !== null).map((r) => ({ x: new Date(r.date), y: r.vas })), { yMin: 0, yMax: 100, color: "#D4703C" })}</div>
      </div>
      <div class="card"><h2>Yan etkiler</h2><div class="tw"><table><thead><tr><th>Zaman</th><th>Tür</th><th>Belirtiler</th><th class="num">Başlangıç dk</th><th class="num">Boyut / foto</th><th>Tedavi</th><th>Derece</th><th></th></tr></thead><tbody>
        ${d.reactions.map((x) => `<tr><td>${fmtDT(x.occurred_at)}</td><td>${CAT[x.category] || x.category}</td><td class="small" style="white-space:normal;max-width:320px">${esc(x.symptoms.join("; "))}</td>
          <td class="num">${num(x.onset_minutes)}</td><td class="num">${SIZE[x.local_size_class] || num(x.local_size_mm)}${(x.photos || []).length ? `<div>${x.photos.map((pid) => `<img class="thumb" data-photo="${pid}" alt="fotoğraf">`).join("")}</div>` : ""}</td><td class="small">${esc((x.treatments || []).join(", "))}</td>
          <td>${x.wao_systemic_grade ? `WAO <select data-rx="${x.id}" class="g">${[1, 2, 3, 4, 5].map((g) => `<option ${g === x.wao_systemic_grade ? "selected" : ""}>${g}</option>`).join("")}</select>` : x.wao_slit_grade ? `SLIT ${x.wao_slit_grade}` : "—"}</td>
          <td>${x.confirmed ? '<span class="pill good">Onaylı</span>' : `<button class="sm" data-ok="${x.id}">Onayla</button>`}</td></tr>`).join("") || `<tr><td colspan="8" class="muted">Kayıt yok</td></tr>`}
      </tbody></table></div></div>
      <div class="two">
        <div class="card"><h2>Ölçek takvimi</h2><div class="tw"><table><thead><tr><th>Ölçek</th><th>Durum</th><th>Sonraki</th><th>Son</th><th>Sıklık</th></tr></thead><tbody>
          ${(d.questionnaire_schedule || []).map((x) => `<tr><td><b>${esc(x.short_name)}</b><div class="small muted">${esc(x.name)}</div></td><td>${{overdue: '<span class="pill bad">Gecikmiş</span>', due: '<span class="pill warn">Sırası geldi</span>', upcoming: '<span class="pill good">Planlı</span>', not_available: '<span class="pill">Form yüklenmedi</span>'}[x.status] || esc(x.status)}</td><td>${fmtD(x.next_due)}</td><td>${fmtD(x.last_completed)}</td><td class="small">${esc(x.frequency)}</td></tr>`).join("") || `<tr><td colspan="5" class="muted">Aktif tedavi yok</td></tr>`}
        </tbody></table></div></div>
        <div class="card"><h2>Ölçekler</h2><div class="tw"><table><thead><tr><th>Ölçek</th><th>Tarih</th><th class="num">Toplam</th><th>Alt skorlar</th></tr></thead><tbody>
          ${d.questionnaires.map((q) => `<tr><td>${esc(q.name)}</td><td>${fmtD(q.at)}</td><td class="num">${num(q.scores.total)}</td><td class="small">${q.scores.interpretation ? `<b>${esc(q.scores.interpretation)}</b> · ` : ""}${esc(Object.entries(q.scores).filter(([k]) => k !== "total" && k !== "interpretation").map(([k, v]) => `${k}: ${typeof v === "object" ? JSON.stringify(v) : v}`).join(" · "))}</td></tr>`).join("") || `<tr><td colspan="4" class="muted">Yanıt yok</td></tr>`}
        </tbody></table></div></div>
        <div class="card"><h2>Arı sokmaları</h2><div class="tw"><table><thead><tr><th>Tarih</th><th>Böcek</th><th>Reaksiyon</th><th class="num">WAO</th><th>Otoenj.</th><th>Acil</th></tr></thead><tbody>
          ${d.stings.map((s) => `<tr><td>${fmtD(s.occurred_at)}</td><td>${INSECT[s.insect] || s.insect}</td><td>${esc(s.reaction)}</td><td class="num">${num(s.grade)}</td><td>${s.autoinjector ? "Evet" : "—"}</td><td>${s.er ? "Evet" : "—"}</td></tr>`).join("") || `<tr><td colspan="6" class="muted">Kayıt yok</td></tr>`}
        </tbody></table></div></div>
      </div>
      <div class="card"><h2>Hesap ve onaylar</h2><div class="kv">
        <div>Kayıt</div><div>${fmtDT(p.registered_at)}</div>
        <div>KVKK / açık rıza</div><div>${fmtDT(pr.kvkk_accepted_at)}${pr.consent_version ? ` <span class="muted small">(metin ${esc(pr.consent_version)})</span>` : ""}</div>
        <div>Hekim / klinik</div><div>${esc(pr.doctor_name || "—")} ${pr.doctor_clinic ? "· " + esc(pr.doctor_clinic) : ""}</div>
        <div>Son etkinlik</div><div>${fmtDT(p.last_activity)}</div></div></div>`;
    document.getElementById("m-add").onclick = async () => {
      const v = parseFloat(document.getElementById("m-val").value);
      if (isNaN(v)) { toast("Değer girin"); return; }
      try {
        await api(`/patients/${id}/measurements`, { method: "POST", body: JSON.stringify({ kind: document.getElementById("m-kind").value, value: v, measured_on: document.getElementById("m-date").value }) });
        toast("Eklendi"); viewPatient(id);
      } catch (e) { toast(e.message); }
    };
    document.querySelectorAll("[data-mdel]").forEach((b) => (b.onclick = async () => {
      try { await api(`/measurements/${b.dataset.mdel}`, { method: "DELETE" }); viewPatient(id); } catch (e) { toast(e.message); }
    }));
    document.querySelectorAll("img[data-photo]").forEach(async (img) => {
      try {
        const r = await fetch(API + `/reaction-photos/${img.dataset.photo}`, { headers: { Authorization: `Bearer ${S.token}` } });
        if (!r.ok) return;
        const url = URL.createObjectURL(await r.blob());
        img.src = url;
        img.onclick = () => window.open(url, "_blank");
      } catch (_) { /* yoksay */ }
    });
    api(`/patients/${id}/timeline`).then((tl) => setHTML("tl", timelineSvg(tl))).catch((e) => setText("tl", e.message));
    const review = async (rid, grade) => {
      try {
        await api(`/reactions/${rid}`, { method: "PATCH", body: JSON.stringify(grade ? { wao_systemic_grade: grade, confirmed: true } : { confirmed: true }) });
        toast("Kaydedildi"); viewPatient(id);
      } catch (e) { toast(e.message); }
    };
    document.querySelectorAll("[data-ok]").forEach((b) => (b.onclick = () => {
      const sel = document.querySelector(`select[data-rx="${b.dataset.ok}"]`);
      review(b.dataset.ok, sel ? +sel.value : null);
    }));
  } catch (e) { setText("body", e.message); }
}

// ── Çalışmalar ve takip numaraları ──────────────────────────────────────
async function viewStudies() {
  await loadStudies();
  $app.innerHTML = shell(`<div class="head"><div><h1>Çalışmalar ve takip numaraları</h1>
      <div class="muted small">Numaraları burada üretip hastaya verin; hasta kayıtta ya da Ayarlar → Araştırma katılımı'ndan girer.</div></div></div>
    <div class="card"><h2>Yeni çalışma</h2><div class="filters" style="margin:0">
      <label class="f">Kısaltma (2–8 harf)<input id="sp" maxlength="8" placeholder="TLR" style="width:110px;text-transform:uppercase"></label>
      <label class="f" style="flex:1;min-width:220px">Çalışma adı<input id="sn" placeholder="örn. SLIT uyum çalışması"></label>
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

// ── Raporlar ve ölçek metinleri ─────────────────────────────────────────
async function viewReports() {
  await loadStudies();
  S.scope = S.scope || "all";
  $app.innerHTML = shell(`<div class="head"><div><h1>Raporlar</h1><div class="muted small">Excel dışa aktarım (araştırma ve klinik takip)</div></div></div>
    ${periodFilters(`<label class="f">Kapsam<select id="scope"><option value="all">Tüm hastalar</option><option value="study">Çalışmadakiler</option><option value="none">Çalışmada olmayanlar</option></select></label>`)}
    <div class="card"><h2>Excel çıktısı</h2>
      <p class="small muted" style="margin-top:0">Sayfalar: Hastalar (özet metrikler), Tedaviler, Dozlar, Günlük (6 belirti, dSS, dMS, CSMS, VAS), Reaksiyonlar (WAO), Ölçekler (yanıt + skor), Sokmalar.</p>
      <label class="chk"><input type="checkbox" id="anon"> Kimliksiz (ad ve soyad çıkarılır; kimlik olarak takip no / kısa kimlik kullanılır)</label>
      <div style="margin-top:14px"><button id="dl">Excel indir</button></div>
      <p class="small muted">Dönem filtresi kayıt tablolarına uygulanır. Tüm dışa aktarımlar denetim kaydına yazılır.</p></div>`);
  bindShell();
  document.getElementById("scope").value = S.scope;
  bindFilters(() => { S.scope = document.getElementById("scope").value; viewReports(); });
  document.getElementById("dl").onclick = () => download(`/export.xlsx${qs({
    study_id: S.studyId, scope: document.getElementById("scope").value, from: S.from, to: S.to,
    deidentify: document.getElementById("anon").checked })}`, "tolera.xlsx");
}

async function viewInstruments() {
  const list = await api("/instruments");
  $app.innerHTML = shell(`<div class="head"><div><h1>Ölçekler</h1><div class="muted small">Lisanslı / geçerliliği gösterilmiş Türkçe formların yüklenmesi</div></div></div>
    <div class="card" style="padding:0"><div class="tw"><table><thead><tr><th>Ölçek</th><th class="num">Madde</th><th>Yanıt</th><th>Sıklık / kaynak</th><th>Lisans</th><th>Türkçe geçerlilik</th><th class="num">Yüklü</th><th>Durum</th><th></th></tr></thead><tbody>
    ${list.map((i) => `<tr><td><b>${esc(i.short_name)}</b><div class="small muted">${esc(i.name)}</div></td><td class="num">${i.n_items}</td><td>${esc(i.scale)}</td>
      <td class="small" style="white-space:normal;max-width:220px">${esc(i.frequency || "")}${i.condition === "asthma" ? " · yalnızca astımlılarda" : ""}<br><span class="muted">${esc(i.eaaci_source || "")}</span></td>
      <td class="small">${esc(i.license)}<br>${esc(i.license_holder)}</td><td class="small" style="white-space:normal;max-width:240px">${esc(i.turkish_validation || "—")}</td>
      <td class="num">${i.builtin ? "yerleşik" : i.loaded_items}</td>
      <td>${i.builtin || i.is_enabled ? '<span class="pill good">Etkin</span>' : '<span class="pill">Kapalı</span>'}</td>
      <td>${i.builtin ? "" : `<button class="sm ghost" data-ed="${i.code}">Yükle / düzenle</button>`}</td></tr>`).join("")}
    </tbody></table></div></div>
    <div class="card" id="editor" hidden></div>`);
  bindShell();
  document.querySelectorAll("[data-ed]").forEach((b) => (b.onclick = () => {
    const i = list.find((x) => x.code === b.dataset.ed);
    const ed = document.getElementById("editor");
    ed.hidden = false;
    ed.innerHTML = `<h2>${esc(i.short_name)} — metin yükle</h2>
      <p class="small muted">JSON biçimi: <code>{"title": "...", "instructions": "...", "items": [{"id":"q1","text":"...","domain":"..."}], "options": [{"value":0,"label":"..."}]}</code>.
      ${esc(i.short_name)} için ${i.n_items} madde gerekir${i.required_ids && i.required_ids.length ? ` (zorunlu kimlikler: ${esc(i.required_ids.join(", "))})` : ""}${i.code === "hads" ? " (7 maddede domain:\"A\", 7 maddede domain:\"D\")" : ""}.
      Madde bazında <code>options</code>, <code>min</code>/<code>max</code>, <code>reverse</code>, <code>type:"number"</code> (saat vb.) ve koşullu gösterim için <code>show_if: {"q1": 1}</code> kullanılabilir. Yalnızca geliştiriciden/lisans sahibinden alınan geçerli Türkçe formu yükleyin.</p>
      <textarea id="js" rows="14" style="width:100%;font-family:monospace;font-size:12px"></textarea>
      <label class="chk"><input type="checkbox" id="lic"> Lisans / kullanım izni alındı</label>
      <label class="chk"><input type="checkbox" id="en"> Hastalara aç</label>
      <label class="f">Kaynak notu<input id="src" placeholder="örn. QOL Technologies izin e-postası, 2026-12-01" style="width:100%"></label>
      <div class="row" style="margin-top:10px"><button id="save">Kaydet</button></div><div class="err" id="e"></div>`;
    document.getElementById("save").onclick = async () => {
      let body;
      try { body = JSON.parse(document.getElementById("js").value); } catch (_) { setText("e", "JSON okunamadı"); return; }
      body.license_confirmed = document.getElementById("lic").checked;
      body.is_enabled = document.getElementById("en").checked;
      body.source_note = document.getElementById("src").value || null;
      try { await api(`/instruments/${i.code}`, { method: "PUT", body: JSON.stringify(body) }); toast("Kaydedildi"); viewInstruments(); }
      catch (e) { setText("e", e.message); }
    };
    ed.scrollIntoView({ behavior: "smooth" });
  }));
}

// ── Eğitim videoları ────────────────────────────────────────────────────
const EDU = { plan_anaphylaxis: "Anafilaksi acil eylem planı", plan_asthma: "Astım eylem planı", ait: "AİT nedir?", scit: "SCIT nedir?", slit: "SLIT nedir?",
  first_dose: "İlk doz sonrası", warning_signs: "Önemli belirtiler", anaphylaxis: "Anafilaksi belirtileri", autoinjector: "Otoenjektör kullanımı",
  asthma_attack: "Astım atağında ne yapılmalı?", nasal_spray: "Burun spreyi tekniği", inhaler: "İnhaler tekniği", pollen: "Polen döneminde korunma", venom_prevention: "Arı sokmasından korunma" };
async function viewEducation() {
  const d = await api("/education");
  const sup = S.me?.is_super;
  $app.innerHTML = shell(`<div class="head"><div><h1>Eğitim videoları</h1><div class="muted small">Uygulamadaki her eğitim konusuna video bağlantısı (https) atayın. Metinler uygulamada hazırdır; video yoksa yalnızca metin görünür.</div></div></div>
    <div class="card" style="padding:0"><div class="tw"><table><thead><tr><th>Konu</th><th>Video bağlantısı</th><th>Başlık</th><th>Kaynak</th><th></th></tr></thead><tbody>
    ${d.topics.map((t) => `<tr><td><b>${esc(EDU[t.topic] || t.topic)}</b><div class="small muted">${t.topic}</div></td>
      <td><input data-u="${t.topic}" value="${esc(t.url || "")}" placeholder="https://…" style="width:260px" ${sup ? "" : "disabled"}></td>
      <td><input data-t="${t.topic}" value="${esc(t.title || "")}" style="width:180px" ${sup ? "" : "disabled"}></td>
      <td><input data-s="${t.topic}" value="${esc(t.source || "")}" style="width:140px" ${sup ? "" : "disabled"}></td>
      <td class="row">${sup ? `<button class="sm" data-save="${t.topic}">Kaydet</button>${t.url ? `<button class="sm ghost" data-del="${t.topic}">Kaldır</button>` : ""}` : ""}</td></tr>`).join("")}
    </tbody></table></div></div>
    <p class="small muted">Yalnızca kullanım izni olan videoları bağlayın (kendi çekiminiz, kurumunuzun ya da açık lisanslı içerik).</p>`);
  bindShell();
  document.querySelectorAll("[data-save]").forEach((b) => (b.onclick = async () => {
    const t = b.dataset.save, q = (a) => document.querySelector(`[data-${a}="${t}"]`).value.trim() || null;
    try { await api(`/education/${t}`, { method: "PUT", body: JSON.stringify({ url: q("u"), title: q("t"), source: q("s") }) }); toast("Kaydedildi"); viewEducation(); }
    catch (e) { toast(e.message); }
  }));
  document.querySelectorAll("[data-del]").forEach((b) => (b.onclick = async () => {
    try { await api(`/education/${b.dataset.del}`, { method: "DELETE" }); viewEducation(); } catch (e) { toast(e.message); }
  }));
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
  patient_view: "Hasta görüntülendi", patient_pdf: "Hasta PDF", export_xlsx: "Excel dışa aktarım",
  reaction_review: "Reaksiyon derecesi onayı", instrument_text: "Ölçek metni",
};
async function viewAudit() {
  const rows = await api("/audit?limit=500");
  $app.innerHTML = shell(`<div class="head"><div><h1>Denetim kaydı</h1><div class="muted small">Son 500 işlem — kim, ne zaman, ne yaptı</div></div></div>
    <div class="card" style="padding:0"><div class="tw"><table><thead><tr><th>Zaman</th><th>Kullanıcı</th><th>İşlem</th><th>Hedef</th><th>Ayrıntı</th><th>IP</th></tr></thead><tbody>
    ${rows.map((a) => `<tr><td>${fmtDT(a.at)}</td><td>${esc(a.admin_email || "—")}</td><td>${esc(ACTION[a.action] || a.action)}</td>
      <td>${(a.target_type === "patient" || a.target_type === "user") && a.target_id ? `<a href="#/patients/${esc(a.target_id)}">hasta</a>` : esc([a.target_type, a.target_id].filter(Boolean).join(" "))}</td>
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
    if (h.startsWith("#/instruments")) return await viewInstruments();
    if (h.startsWith("#/education")) return await viewEducation();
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
