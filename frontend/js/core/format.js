/** Formatting and small HTML builders. Every dynamic string goes through Fmt.esc before innerHTML. */
export class Fmt {
  static esc(s) {
    return String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  }
  static dt(iso) { return iso ? new Date(iso).toLocaleString([], { dateStyle: 'medium', timeStyle: 'short' }) : '-'; }
  static date(iso) { return iso ? new Date(iso).toLocaleDateString([], { dateStyle: 'medium' }) : '-'; }
  static pct(v) { return v === null || v === undefined ? '-' : Number(v).toFixed(1) + '%'; }
  static toInput(iso) {
    const d = new Date(iso), p = n => String(n).padStart(2, '0');
    return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}T${p(d.getHours())}:${p(d.getMinutes())}`;
  }
  static fromInput(v) { return new Date(v).toISOString(); }

  static badge(text, kind) { return `<span class="badge b-${kind}">${Fmt.esc(text)}</span>`; }
  static status(s) {
    const map = { Published: ['Published', 'ok'], Draft: ['Draft', 'mute'], Submitted: ['Submitted', 'ok'],
                  TimedOut: ['Timed out', 'warn'], InProgress: ['In progress', 'info'] };
    const [t, k] = map[s] || [s, 'mute'];
    return Fmt.badge(t, k);
  }
  static grade(g) { return !g ? '-' : Fmt.badge(g, g === 'F' ? 'bad' : (g[0] === 'A' ? 'ok' : 'info')); }
  static difficulty(d) { return Fmt.badge(d, d === 'Easy' ? 'ok' : d === 'Hard' ? 'bad' : 'warn'); }

  static table(heads, rows, empty = 'Nothing to show yet.') {
    if (!rows.length) return `<div class="empty">${Fmt.esc(empty)}</div>`;
    return `<div class="table-wrap"><table><thead><tr>${heads.map(h => `<th>${h}</th>`).join('')}</tr></thead>` +
           `<tbody>${rows.join('')}</tbody></table></div>`;
  }
  static stats(pairs) { return pairs.map(([v, l]) => `<div class="stat"><div class="v">${v}</div><div class="l">${l}</div></div>`).join(''); }
  static message(text) { return `<div class="card"><p class="err">${Fmt.esc(text)}</p></div>`; }
}

export const param = k => new URLSearchParams(location.search).get(k);
export const $ = id => document.getElementById(id);
