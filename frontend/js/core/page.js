import { CONFIG } from './config.js';
import { live } from './live.js';
import { Shell } from './shell.js';
import { Toast } from './ui.js';

/** Template Method base class for every screen: guard -> mount shell -> boot -> keep fresh. */
export class Page {
  roles = [];            // allowed roles (empty = any signed-in user)
  showNav = true;
  liveScopes = [];       // change-counter scopes that should trigger refresh()
  periodic = false;      // refresh on a timer too (screens whose state depends on the clock)

  start() {
    this.me = Shell.guard(this.roles);
    if (!this.me) return;
    if (this.showNav) Shell.mount(this.me);
    this.boot();
    if (this.liveScopes.length) live.watch(this.liveScopes, () => this.safeRefresh());
    if (this.periodic) setInterval(() => { if (!document.hidden) this.safeRefresh(); }, CONFIG.periodicRefreshMs);
  }

  boot() { return this.refresh(); }
  async refresh() { /* override */ }
  async safeRefresh() { try { await this.refresh(true); } catch (e) { Toast.error(e); } }
}
