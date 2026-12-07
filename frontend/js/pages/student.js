import { api } from '../core/api.js';
import { $, Fmt } from '../core/format.js';
import { Page } from '../core/page.js';
import { Session } from '../core/session.js';
import { Tabs, Toast, spinner } from '../core/ui.js';

const STATE = { open: ['Open now', 'ok'], in_progress: ['In progress', 'info'], upcoming: ['Upcoming', 'warn'],
                completed: ['Completed', 'mute'], missed: ['Closed', 'bad'] };

class StudentPage extends Page {
  roles = ['Student'];
  liveScopes = ['exams', 'attempts'];
  periodic = true;
  exams = []; hist = null;

  boot() {
    this.tabs = new Tabs($('tabs'), ['Exams', 'History', 'Profile'], () => this.render());
    this.tabs.index = +(Session.get('student_tab') || 0);
    $('tabs').addEventListener('click', e => { const b = e.target.closest('.tab'); if (b) Session.set('student_tab', b.dataset.i); });
    $('view').innerHTML = spinner;
    return this.refresh();
  }

  async refresh() {
    try {
      [this.exams, this.hist] = await Promise.all([api.get('/student/exams'), api.get('/student/history')]);
    } catch (e) { $('view').innerHTML = Fmt.message(e.message); return; }
    const s = this.hist.summary, open = this.exams.filter(e => ['open', 'in_progress'].includes(e.state)).length;
    $('hello').textContent = 'Welcome, ' + this.me.name.split(' ')[0];
    $('sub').textContent = 'Registration no. ' + (this.me.registration_number || '-');
    $('stats').innerHTML = Fmt.stats([[open, 'Exams open now'], [s.completed, 'Completed attempts'], [Fmt.pct(s.avg_percentage), 'Average score'], [Fmt.pct(s.best_percentage), 'Best score']]);
    this.tabs.select(this.tabs.index);
  }

  render() {
    [() => this.renderExams(), () => this.renderHistory(), () => this.renderProfile()][this.tabs.index]();
  }

  examCard(e) {
    const [label, kind] = STATE[e.state];
    const actions = { open: `<a class="btn primary" href="exam.html?exam=${e.exam_id}">Start exam</a>`,
      in_progress: `<a class="btn primary" href="exam.html?attempt=${e.open_attempt_id}">Resume</a>`,
      upcoming: `<span class="small muted">Opens ${Fmt.dt(e.start_time)}</span>`,
      missed: `<span class="small muted">Closed ${Fmt.dt(e.end_time)}</span>`, completed: '' };
    return `<div class="card"><div class="row between"><h3>${Fmt.esc(e.title)}</h3>${Fmt.badge(label, kind)}</div>
      <p class="muted small">${Fmt.esc(e.subject_name)} · ${e.question_count} questions · ${e.total_marks} marks · ${e.duration_minutes} min</p>
      <p class="small mt">Window: ${Fmt.dt(e.start_time)} to ${Fmt.dt(e.end_time)}</p>
      <p class="small">Attempts used: ${e.attempts_used} / ${e.max_attempts}${e.best_score !== null ? ` · Best score: <strong>${e.best_score}/${e.total_marks}</strong>` : ''}</p>
      <div class="row between mt">${actions[e.state] || '<span></span>'}</div></div>`;
  }

  renderExams() {
    const live = this.exams.filter(e => ['open', 'in_progress', 'upcoming'].includes(e.state));
    const rest = this.exams.filter(e => !live.includes(e));
    $('view').innerHTML = (live.length ? `<div class="grid g2">${live.map(e => this.examCard(e)).join('')}</div>`
      : '<div class="card empty">No exams are open or scheduled right now.</div>')
      + (rest.length ? `<h2 class="mt">Finished or closed</h2><div class="grid g2 mt">${rest.map(e => this.examCard(e)).join('')}</div>` : '');
  }

  renderHistory() {
    const rows = this.hist.attempts.map(a => `<tr><td>${Fmt.esc(a.exam_title)}<div class="small muted">${Fmt.esc(a.subject_name)}</div></td><td>${a.attempt_no}</td>
      <td>${Fmt.status(a.status)}</td><td>${Fmt.dt(a.submitted_at || a.started_at)}</td><td>${a.score === null ? '-' : a.score + ' / ' + a.total_marks}</td>
      <td>${Fmt.pct(a.percentage)}</td><td>${Fmt.grade(a.grade)}</td><td class="right">${a.status === 'InProgress'
        ? `<a class="btn sm primary" href="exam.html?attempt=${a.attempt_id}">Resume</a>` : `<a class="btn sm" href="result.html?attempt=${a.attempt_id}">View result</a>`}</td></tr>`);
    $('view').innerHTML = `<div class="card"><h2>Attempt history</h2>${Fmt.table(['Exam', 'Try', 'Status', 'Date', 'Score', '%', 'Grade', ''], rows, 'You have not attempted any exam yet.')}</div>`;
  }

  renderProfile() {
    if ($('pf')) return;                                   // do not wipe a form the user may be typing in
    const u = Session.user;
    $('view').innerHTML = `<div class="grid g2"><form class="card" id="pf"><h2>Profile</h2>
      <div class="field"><label for="n">Name</label><input id="n" value="${Fmt.esc(u.name)}" required></div>
      <div class="field"><label for="e">Email</label><input id="e" type="email" value="${Fmt.esc(u.email)}" required></div>
      <div class="field"><label>Registration number</label><input value="${Fmt.esc(u.registration_number)}" disabled></div>
      <button class="btn primary">Save profile</button></form>
      <form class="card" id="pw"><h2>Change password</h2>
      <div class="field"><label for="c">Current password</label><input id="c" type="password" autocomplete="current-password" required></div>
      <div class="field"><label for="p">New password (8+ characters)</label><input id="p" type="password" autocomplete="new-password" minlength="8" required></div>
      <button class="btn primary">Update password</button></form></div>`;
    $('pf').onsubmit = ev => this.saveProfile(ev);
    $('pw').onsubmit = ev => this.changePassword(ev);
  }

  async saveProfile(ev) {
    ev.preventDefault();
    try { Session.updateUser(await api.put('/auth/me', { name: $('n').value, email: $('e').value })); Toast.ok('Profile saved'); }
    catch (e) { Toast.error(e); }
  }

  async changePassword(ev) {
    ev.preventDefault();
    try { await api.post('/auth/change-password', { current_password: $('c').value, new_password: $('p').value }); Toast.ok('Password updated'); ev.target.reset(); }
    catch (e) { Toast.error(e); }
  }
}

new StudentPage().start();
