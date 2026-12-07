import { api } from '../core/api.js';
import { $, Fmt, param } from '../core/format.js';
import { Session } from '../core/session.js';

class LoginPage {
  start() {
    const u = Session.user;
    if (u) { location.replace(Session.home(u.role)); return; }
    if (param('expired')) $('err').textContent = 'Your session expired. Please sign in again.';
    $('form').addEventListener('submit', e => this.submit(e));
    this.loadDemoHints();
  }

  /** Demo links are offered by the API in dev only (no credentials live in the HTML). */
  async loadDemoHints() {
    try {
      const d = await api.get('/auth/demo-accounts');
      if (!d.enabled) return;
      const box = $('demo');
      box.hidden = false;
      box.innerHTML = '<strong>Demo accounts</strong> (dev only): ' +
        d.accounts.map(a => `<button type="button" data-e="${Fmt.esc(a.email)}">${Fmt.esc(a.role)}: ${Fmt.esc(a.email)}</button>`).join(' ');
      box.onclick = e => {
        const b = e.target.closest('button');
        if (b) { $('email').value = b.dataset.e; $('password').value = d.password; }
      };
    } catch { /* hints are optional */ }
  }

  async submit(e) {
    e.preventDefault();
    const email = $('email').value.trim(), password = $('password').value;
    const problem = email && password ? '' : 'Enter your email and password.';
    $('err').textContent = problem;
    if (problem) return;
    $('submit').disabled = true;
    try {
      const data = await api.post('/auth/login', { email, password, role: $('role').value || null });
      Session.save(data);
      location.href = Session.home(data.user.role);
    } catch (err) { $('err').textContent = err.message; }
    finally { $('submit').disabled = false; }
  }
}

new LoginPage().start();
