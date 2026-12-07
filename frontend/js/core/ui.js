import { CONFIG } from './config.js';
import { Fmt } from './format.js';

export class Toast {
  static show(msg, type = '') {
    let box = document.getElementById('toasts');
    if (!box) { box = document.createElement('div'); box.id = 'toasts'; box.setAttribute('aria-live', 'polite'); document.body.appendChild(box); }
    const t = document.createElement('div');
    t.className = 'toast ' + type; t.textContent = msg; box.appendChild(t);
    setTimeout(() => t.remove(), type === 'bad' ? CONFIG.toastErrorMs : CONFIG.toastMs);
  }
  static error(e) { Toast.show(e.message || String(e), 'bad'); }
  static ok(msg) { Toast.show(msg, 'good'); }
}

export class Modal {
  static get isOpen() { return !!document.querySelector('.overlay'); }

  constructor(html, { wide = false } = {}) {
    this.overlay = document.createElement('div');
    this.overlay.className = 'overlay';
    this.overlay.innerHTML = `<div class="modal ${wide ? 'wide' : ''}" role="dialog" aria-modal="true">${html}</div>`;
    document.body.appendChild(this.overlay);
    this.el = this.overlay.firstElementChild;
    this.overlay.addEventListener('mousedown', e => { if (e.target === this.overlay) this.close(); });
    this._onKey = e => { if (e.key === 'Escape') this.close(); };
    document.addEventListener('keydown', this._onKey);
    const first = this.el.querySelector('input,select,textarea,button');
    if (first) first.focus();
  }
  $(sel) { return this.el.querySelector(sel); }
  close() { document.removeEventListener('keydown', this._onKey); this.overlay.remove(); }
}

export class Dialog {
  static confirm(title, message, okLabel = 'Confirm', danger = false) {
    return new Promise(resolve => {
      const m = new Modal(`<h2>${Fmt.esc(title)}</h2><p>${message}</p><div class="actions">
        <button class="btn" data-no>Cancel</button><button class="btn ${danger ? 'danger' : 'primary'}" data-yes>${Fmt.esc(okLabel)}</button></div>`);
      m.$('[data-no]').onclick = () => { m.close(); resolve(false); };
      m.$('[data-yes]').onclick = () => { m.close(); resolve(true); };
    });
  }
}

export class Tabs {
  constructor(el, names, onChange) {
    this.el = el; this.onChange = onChange; this.index = 0;
    el.innerHTML = names.map((n, i) => `<button class="tab" data-i="${i}">${Fmt.esc(n)}</button>`).join('');
    el.onclick = e => { const b = e.target.closest('.tab'); if (b) this.select(+b.dataset.i); };
  }
  select(i) {
    this.index = i;
    this.el.querySelectorAll('.tab').forEach((b, j) => b.classList.toggle('active', i === j));
    this.onChange(i);
  }
}

export const spinner = '<div class="spinner" role="status" aria-label="Loading"></div>';
