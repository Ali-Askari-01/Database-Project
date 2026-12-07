import { api } from '../core/api.js';
import { $, Fmt, param } from '../core/format.js';
import { Session } from '../core/session.js';
import { Tabs } from '../core/ui.js';

class LoginPage {
  mode = 0; // 0 = sign in, 1 = register

  start() {
    const u = Session.user;
    if (u) { location.replace(Session.home(u.role)); return; }
    if (param('expired')) $('err').textContent = 'Your session expired. Please sign in again.';
    this.tabs = new Tabs($('tabs'), ['Sign in', 'Student registration'], i => this.setMode(i));
    this.tabs.select(param('register') ? 1 : 0);
    $('form').addEventListener('submit', e => this.submit(e));
    this.loadDemoHints();
  }

  setMode(i) {
    this.mode = i;
    $('regFields').hidden = i === 0;
    $('roleField').hidden = i === 1;
    $('submit').textContent = i === 0 ? 'Sign in' : 'Create account';
    $('password').autocomplete = i === 0 ? 'current-password' : 'new-password';
    $('err').textContent = '';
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

  validate(email, password) {
    if (!email || !password) return 'Enter your email and password.';
    if (this.mode === 1) {
      if (!$('name').value.trim() || !$('reg').value.trim()) return 'Name and registration number are required.';
      if (password.length < 8) return 'Password must be at least 8 characters.';
    }
    return '';
  }

  async submit(e) {
    e.preventDefault();
    const email = $('email').value.trim(), password = $('password').value;
    const problem = this.validate(email, password);
    $('err').textContent = problem;
    if (problem) return;
    $('submit').disabled = true;
    try {
      const data = this.mode === 0
        ? await api.post('/auth/login', { email, password, role: $('role').value || null })
        : await api.post('/auth/register', { name: $('name').value.trim(), email, password, registration_number: $('reg').value.trim() });
      Session.save(data);
      location.href = Session.home(data.user.role);
    } catch (err) { $('err').textContent = err.message; }
    finally { $('submit').disabled = false; }
  }
}

new LoginPage().start();
