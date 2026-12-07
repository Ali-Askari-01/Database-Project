import { api } from './api.js';
import { CONFIG } from './config.js';
import { Modal } from './ui.js';

/** Observer: polls the server's change counters (bumped by database triggers) and tells subscribers
 *  when data changed on ANY device. Paused while the tab is hidden or a dialog is open. */
export class LiveSync {
  constructor() { this.last = null; this.subs = []; this.timer = null; }

  watch(scopes, callback) {
    this.subs.push({ scopes, callback });
    if (!this.timer) {
      this.timer = setInterval(() => this.tick(), CONFIG.livePollMs);
      document.addEventListener('visibilitychange', () => { if (!document.hidden) this.tick(); });
    }
  }

  async tick() {
    if (document.hidden) return;
    let now;
    try { now = await api.get('/live/version'); } catch { return; }
    const prev = this.last; this.last = now;
    if (!prev || Modal.isOpen) { if (Modal.isOpen) this.last = prev; return; }
    for (const s of this.subs) {
      if (s.scopes.some(k => now[k] !== prev[k])) s.callback(now);
    }
  }
}

export const live = new LiveSync();
