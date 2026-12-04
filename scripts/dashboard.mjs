#!/usr/bin/env node
/**
 * Builds wiki/pages/reports/dashboard.html from every raw/metrics/*.json file, with no
 * AI call and no packages. Usage: node dashboard.mjs <wiki dir>
 * Shows, per repo: team KPIs for the last 28 days against the 28 before, the same for
 * your own PRs (the "me" block written by collect.sh), and line charts of each metric
 * over the days collected. Your numbers sit beside the team's; no other person is
 * shown or ranked. Days without a "me" block simply have no "me" point.
 */
import { readdirSync, readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { join } from 'node:path';

const wiki = process.argv[2];
if (!wiki) {
  console.error('usage: node dashboard.mjs <wiki dir>');
  process.exit(1);
}
const dir = join(wiki, 'raw', 'metrics');
const days = readdirSync(dir)
  .filter((f) => /^\d{4}-\d{2}-\d{2}\.json$/.test(f))
  .sort()
  .map((f) => JSON.parse(readFileSync(join(dir, f), 'utf8')));
if (days.length === 0) {
  console.error(`dashboard: no metrics in ${dir}; run collect.sh first`);
  process.exit(1);
}

const METRICS = [
  { key: 'merged', label: 'PRs merged (28 days)', unit: '', better: 'up' },
  { key: 'cycle_hours_median', label: 'Open → merge, median', unit: 'h', better: 'down' },
  { key: 'first_review_hours_median', label: 'Wait for first human review, median', unit: 'h', better: 'down' },
];

/** Escapes text for HTML, because repo names and dates go straight into markup. */
const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' })[c]);

/** Formats a number with its unit, or an em dash when the value is missing. */
const fmt = (v, unit) => (v == null ? '—' : `${Math.round(v * 10) / 10}${unit ? ' ' + unit : ''}`);

/**
 * Returns the change from previous to current as an arrow, a percentage, and whether it
 * is good, using the metric's "better" direction; null when either value is missing.
 */
function delta(cur, prev, better) {
  if (cur == null || prev == null || prev === 0) return null;
  const pct = Math.round(((cur - prev) / prev) * 100);
  if (pct === 0) return { text: '→ 0%', tone: 'flat' };
  const up = pct > 0;
  const good = (up && better === 'up') || (!up && better === 'down');
  return { text: `${up ? '↑' : '↓'} ${Math.abs(pct)}%`, tone: good ? 'good' : 'bad' };
}

/** Renders one KPI tile: value, unit, and the change against the previous 28 days. */
function tile(label, cur, prev, m) {
  const d = delta(cur, prev, m.better);
  return `<div class="tile"><div class="tl">${esc(label)}</div><div class="tv">${fmt(cur, m.unit)}</div>
    <div class="td ${d ? d.tone : ''}">${d ? `${d.text} <span>vs ${fmt(prev, m.unit)}</span>` : '<span>no earlier data</span>'}</div></div>`;
}

/**
 * Draws a small SVG line chart of team (solid) and me (dashed) over the collected days.
 * Values share one scale from zero so the two lines compare honestly.
 */
function chart(series, unit) {
  const W = 360, H = 150, L = 40, R = 12, T = 12, B = 26;
  const all = series.flatMap((s) => s.points.map((p) => p.v)).filter((v) => v != null);
  if (all.length === 0) return '<p class="empty">No data yet.</p>';
  const max = Math.max(...all) * 1.15 || 1;
  const n = days.length;
  const x = (i) => (n === 1 ? L + (W - L - R) / 2 : L + (i * (W - L - R)) / (n - 1));
  const y = (v) => T + (H - T - B) * (1 - v / max);
  const lines = series
    .map((s) => {
      const pts = s.points.map((p, i) => (p.v == null ? null : [x(i), y(p.v)])).filter(Boolean);
      if (pts.length === 0) return '';
      const d = pts.map(([px, py], i) => `${i ? 'L' : 'M'}${px.toFixed(1)} ${py.toFixed(1)}`).join('');
      const dots = pts.map(([px, py]) => `<circle cx="${px.toFixed(1)}" cy="${py.toFixed(1)}" r="3" class="${s.cls}"/>`).join('');
      const last = s.points.filter((p) => p.v != null).at(-1);
      const [lx, ly] = pts.at(-1);
      return `<path d="${d}" class="ln ${s.cls}"/>${dots}<text x="${(lx + 6).toFixed(1)}" y="${(ly + 4).toFixed(1)}" class="lab ${s.cls}">${esc(s.name)} ${fmt(last.v, unit)}</text>`;
    })
    .join('');
  const first = days[0].date, lastDate = days.at(-1).date;
  return `<svg viewBox="0 0 ${W + 90} ${H}" role="img" aria-label="${esc(series.map((s) => s.name).join(' and '))} over time">
    <line x1="${L}" y1="${H - B}" x2="${W - R}" y2="${H - B}" class="ax"/>
    <text x="${L - 6}" y="${y(max / 1.15) + 4}" class="tick" text-anchor="end">${fmt(max / 1.15, unit)}</text>
    <text x="${L - 6}" y="${H - B + 4}" class="tick" text-anchor="end">0</text>
    <text x="${L}" y="${H - 6}" class="tick">${esc(first)}</text>
    ${n > 1 ? `<text x="${W - R}" y="${H - 6}" class="tick" text-anchor="end">${esc(lastDate)}</text>` : ''}
    ${lines}</svg>`;
}

/** Renders one repo's section: team tiles, my tiles, then one chart per metric. */
function repoSection(name) {
  const rows = days.map((d) => d.repos.find((r) => r.repo === name));
  const latest = rows.filter(Boolean).at(-1);
  const me = latest.me;
  const teamTiles = METRICS.map((m) => tile(m.label, latest.last_28d?.[m.key], latest.previous_28d?.[m.key], m)).join('');
  const waiting = `<div class="tile"><div class="tl">Open PRs waiting review &gt; 2 days</div><div class="tv">${fmt(latest.open_prs_waiting_review_over_2d, '')}</div><div class="td"><span>right now</span></div></div>`;
  const meTiles = me
    ? METRICS.map((m) => tile(m.label, me.last_28d?.[m.key], me.previous_28d?.[m.key], m)).join('') +
      `<div class="tile"><div class="tl">Teammates' PRs I reviewed (merged, 28 days)</div><div class="tv">${fmt(me.reviewed_merged_prs_28d, '')}</div><div class="td"><span>help given</span></div></div>`
    : '<p class="empty">Your own numbers appear after the next nightly collection.</p>';
  const share =
    me && latest.last_28d?.merged ? Math.round((me.last_28d.merged / latest.last_28d.merged) * 1000) / 10 : null;
  const charts = METRICS.map((m) => {
    const series = [
      { name: 'Team', cls: 'team', points: rows.map((r) => ({ v: r?.last_28d?.[m.key] ?? null })) },
      { name: 'Me', cls: 'me', points: rows.map((r) => ({ v: r?.me?.last_28d?.[m.key] ?? null })) },
    ];
    return `<figure><figcaption>${esc(m.label)}${m.better === 'down' ? ' · lower is better' : ''}</figcaption>${chart(series, m.unit)}</figure>`;
  }).join('');
  return `<section><h2>${esc(name)}</h2>
    <h3>Team · last 28 days vs the 28 before</h3><div class="tiles">${teamTiles}${waiting}</div>
    <h3>Me in the team${share != null ? ` · ${share}% of merged PRs` : ''}</h3><div class="tiles">${meTiles}</div>
    <h3>Over time (one point per nightly collection)</h3><div class="charts">${charts}</div></section>`;
}

const repos = [...new Set(days.flatMap((d) => d.repos.map((r) => r.repo)))];
const html = `<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Team performance</title><style>
:root{--bg:#f7f5f0;--fg:#1d232b;--dim:#5d6570;--line:#d9d4c8;--card:#fff;--team:#2f5d8a;--me:#b4532a;--good:#2e7d4f;--bad:#b23b3b}
@media (prefers-color-scheme:dark){:root{--bg:#14181d;--fg:#e6e9ed;--dim:#9aa3ad;--line:#39414b;--card:#1b2026;--team:#7fb0e0;--me:#f0a27a;--good:#6cc58f;--bad:#f08080}}
body{margin:0;background:var(--bg);color:var(--fg);font:15px/1.5 -apple-system,"Segoe UI",Helvetica,Arial,sans-serif}
main{max-width:1100px;margin:0 auto;padding:24px 16px 48px}h1{margin:0 0 4px;font-size:28px}
.meta{color:var(--dim);margin:0 0 24px}h2{margin:32px 0 8px;font-size:20px;border-bottom:1px solid var(--line);padding-bottom:6px}
h3{margin:18px 0 8px;font-size:14px;color:var(--dim);font-weight:600}
.tiles{display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:10px}
.tile{background:var(--card);border:1px solid var(--line);border-radius:8px;padding:12px}
.tl{font-size:12px;color:var(--dim)}.tv{font-size:26px;font-weight:700;font-variant-numeric:tabular-nums}
.td{font-size:13px;font-variant-numeric:tabular-nums}.td span{color:var(--dim)}.good{color:var(--good)}.bad{color:var(--bad)}.flat{color:var(--dim)}
.charts{display:grid;grid-template-columns:repeat(auto-fit,minmax(320px,1fr));gap:10px}
figure{margin:0;background:var(--card);border:1px solid var(--line);border-radius:8px;padding:10px}
figcaption{font-size:12px;color:var(--dim);margin-bottom:4px}svg{width:100%;height:auto}
.ln{fill:none;stroke-width:2}.ln.team{stroke:var(--team)}.ln.me{stroke:var(--me);stroke-dasharray:5 4}
circle.team{fill:var(--team)}circle.me{fill:var(--me)}.lab{font-size:11px}.lab.team{fill:var(--team)}.lab.me{fill:var(--me)}
.ax{stroke:var(--line)}.tick{font-size:10px;fill:var(--dim)}.empty{color:var(--dim);font-size:13px}
.legend{display:flex;gap:16px;font-size:13px;color:var(--dim)}.k{display:inline-block;width:18px;height:0;border-top:2px solid var(--team);vertical-align:middle;margin-right:6px}.k.me{border-top:2px dashed var(--me)}
</style></head><body><main>
<h1>Team performance</h1>
<p class="meta">From ${days.length} nightly collection${days.length > 1 ? 's' : ''}, ${esc(days[0].date)} to ${esc(days.at(-1).date)} · PR-based proxies for delivery speed · AI and bot reviews not counted as human review</p>
<p class="legend"><span><span class="k"></span>Team</span><span><span class="k me"></span>Me</span></p>
${repos.map(repoSection).join('')}
</main></body></html>`;

const out = join(wiki, 'pages', 'reports', 'dashboard.html');
mkdirSync(join(wiki, 'pages', 'reports'), { recursive: true });
writeFileSync(out, html);
console.log(`dashboard: wrote ${out}`);
