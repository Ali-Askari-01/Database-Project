import { api } from '../core/api.js';
import { $, Fmt } from '../core/format.js';
import { Page } from '../core/page.js';
import { Dialog, Modal, Tabs, Toast, spinner } from '../core/ui.js';

const V = () => $('view');

/** Generic create/edit dialog used by the Subjects and Teachers tabs. */
function formDialog(title, fieldsHtml, onSubmit) {
  const m = new Modal(`<h2>${title}</h2><form id="f" novalidate>${fieldsHtml}<div class="err" id="er" role="alert"></div>
    <div class="actions"><button type="button" class="btn" id="x">Cancel</button><button class="btn primary">Save</button></div></form>`);
  m.$('#x').onclick = () => m.close();
  m.$('#f').onsubmit = async ev => {
    ev.preventDefault();
    try { await onSubmit(m); m.close(); } catch (e) { m.$('#er').textContent = e.message; }
  };
  return m;
}

class AdminPage extends Page {
  roles = ['Admin'];
  liveScopes = ['catalog', 'exams', 'attempts'];
  subjects = [];

  boot() {
    this.tabs = new Tabs($('tabs'), ['Overview', 'Subjects', 'Teachers', 'Students', 'Exams & activity'], () => this.refresh());
    this.tabs.select(0);
  }

  async refresh(silent) {
    if (!silent) V().innerHTML = spinner;
    try { await [() => this.overview(), () => this.subjectsTab(), () => this.teachersTab(), () => this.studentsTab(), () => this.activityTab()][this.tabs.index](); }
    catch (e) { V().innerHTML = Fmt.message(e.message); }
  }

  async overview() {
    const d = await api.get('/admin/summary'), t = d.totals;
    V().innerHTML = `<div class="grid g4">${Fmt.stats([[t.subjects, 'Subjects'], [t.teachers, 'Teachers'], [t.students, 'Students'], [t.questions, 'Questions'],
      [t.exams, 'Exams'], [t.open_or_upcoming_exams, 'Open or upcoming'], [t.completed_attempts, 'Completed attempts'], [Fmt.pct(t.avg_percentage), 'Average score']])}</div>
      <div class="grid g2 mt"><div class="card"><h2>Subjects</h2>${Fmt.table(['Code', 'Subject', 'Teachers', 'Questions', 'Exams'],
        d.subjects.map(s => `<tr><td>${Fmt.esc(s.subject_code)}</td><td>${Fmt.esc(s.subject_name)}</td><td>${s.teachers}</td><td>${s.questions}</td><td>${s.exams}</td></tr>`))}</div>
      <div class="card"><h2>Recent exams</h2>${Fmt.table(['Exam', 'Subject', 'Status', 'Students', 'Avg'], d.recent_exams.map(e =>
        `<tr><td>${Fmt.esc(e.title)}</td><td>${Fmt.esc(e.subject_name)}</td><td>${Fmt.status(e.status)}</td><td>${e.participants}</td><td>${Fmt.pct(e.avg_percentage)}</td></tr>`))}</div></div>`;
  }

  subjectForm(s) {
    formDialog(`${s ? 'Edit' : 'New'} subject`,
      `<div class="field"><label for="c">Code</label><input id="c" value="${Fmt.esc(s?.subject_code)}" maxlength="20" required></div>
       <div class="field"><label for="n">Name</label><input id="n" value="${Fmt.esc(s?.subject_name)}" maxlength="100" required></div>`,
      async m => {
        await api.request('/admin/subjects' + (s ? '/' + s.subject_id : ''), { method: s ? 'PUT' : 'POST', body: { code: m.$('#c').value, name: m.$('#n').value } });
        Toast.ok('Subject saved'); this.refresh(true);
      });
  }

  async subjectsTab() {
    this.subjects = await api.get('/admin/subjects');
    V().innerHTML = `<div class="card"><div class="row between mb"><h2 style="margin:0">Subjects</h2><button class="btn primary" id="add">New subject</button></div>` +
      Fmt.table(['Code', 'Name', 'Created', ''], this.subjects.map(s => `<tr><td>${Fmt.esc(s.subject_code)}</td><td>${Fmt.esc(s.subject_name)}</td><td>${Fmt.dt(s.created_at)}</td>
      <td class="right"><button class="btn sm" data-e="${s.subject_id}">Edit</button> <button class="btn sm danger" data-d="${s.subject_id}">Delete</button></td></tr>`)) + '</div>';
    $('add').onclick = () => this.subjectForm(null);
    V().querySelectorAll('[data-e]').forEach(b => b.onclick = () => this.subjectForm(this.subjects.find(s => s.subject_id === +b.dataset.e)));
    V().querySelectorAll('[data-d]').forEach(b => b.onclick = async () => {
      if (!await Dialog.confirm('Delete subject?', 'This cannot be undone. Subjects that still have teachers, questions or exams cannot be deleted.', 'Delete', true)) return;
      try { await api.delete('/admin/subjects/' + b.dataset.d); Toast.ok('Subject deleted'); this.refresh(true); } catch (e) { Toast.error(e); }
    });
  }

  teacherForm(t) {
    formDialog(`${t ? 'Edit' : 'New'} teacher`,
      `<div class="field"><label for="n">Name</label><input id="n" value="${Fmt.esc(t?.name)}" required></div>
       <div class="field"><label for="e">Email</label><input id="e" type="email" value="${Fmt.esc(t?.email)}" required></div>
       <div class="field"><label for="s">Assigned subject</label><select id="s">${this.subjects.map(s => `<option value="${s.subject_id}" ${t?.subject_id === s.subject_id ? 'selected' : ''}>${Fmt.esc(s.subject_name)}</option>`).join('')}</select></div>
       <div class="field"><label for="p">${t ? 'New password (leave empty to keep)' : 'Password (8+ characters)'}</label><input id="p" type="password" autocomplete="new-password"></div>
       <div class="field"><label><input type="checkbox" id="a" style="width:auto" ${!t || t.is_active ? 'checked' : ''}> Active</label></div>`,
      async m => {
        const body = { name: m.$('#n').value, email: m.$('#e').value, subject_id: +m.$('#s').value, password: m.$('#p').value || null, is_active: m.$('#a').checked };
        await api.request('/admin/teachers' + (t ? '/' + t.teacher_id : ''), { method: t ? 'PUT' : 'POST', body });
        Toast.ok('Teacher saved'); this.refresh(true);
      });
  }

  async teachersTab() {
    const [ts, ss] = await Promise.all([api.get('/admin/teachers'), api.get('/admin/subjects')]);
    this.subjects = ss;
    V().innerHTML = `<div class="card"><div class="row between mb"><h2 style="margin:0">Teachers</h2><button class="btn primary" id="add">New teacher</button></div>` +
      Fmt.table(['Name', 'Email', 'Subject', 'Exams', 'Status', ''], ts.map(t => `<tr><td>${Fmt.esc(t.name)}</td><td>${Fmt.esc(t.email)}</td><td>${Fmt.esc(t.subject_name)}</td><td>${t.exams}</td>
      <td>${t.is_active ? Fmt.badge('Active', 'ok') : Fmt.badge('Disabled', 'mute')}</td><td class="right"><button class="btn sm" data-e="${t.teacher_id}">Edit</button>
      <button class="btn sm danger" data-d="${t.teacher_id}">Remove</button></td></tr>`)) + '</div>';
    $('add').onclick = () => this.teacherForm(null);
    V().querySelectorAll('[data-e]').forEach(b => b.onclick = () => this.teacherForm(ts.find(t => t.teacher_id === +b.dataset.e)));
    V().querySelectorAll('[data-d]').forEach(b => b.onclick = async () => {
      if (!await Dialog.confirm('Remove teacher?', 'Teachers who own questions or exams are disabled instead of deleted, so history stays intact.', 'Remove', true)) return;
      try { const r = await api.delete('/admin/teachers/' + b.dataset.d); Toast.ok('Teacher ' + r.result); this.refresh(true); } catch (e) { Toast.error(e); }
    });
  }

  studentForm() {
    formDialog('New student',
      `<div class="field"><label for="n">Full name</label><input id="n" autocomplete="off" required></div>
       <div class="field"><label for="r">Registration number</label><input id="r" autocomplete="off" required></div>
       <div class="field"><label for="e">Email</label><input id="e" type="email" autocomplete="off" required></div>
       <div class="field"><label for="p">Password (8+ characters, letters and digits)</label><input id="p" type="password" autocomplete="new-password" required></div>`,
      async m => {
        await api.post('/admin/students', { name: m.$('#n').value, registration_number: m.$('#r').value, email: m.$('#e').value, password: m.$('#p').value });
        Toast.ok('Student created'); this.refresh(true);
      });
  }

  async studentsTab() {
    const ss = await api.get('/admin/students');
    V().innerHTML = `<div class="card"><div class="row between mb"><h2 style="margin:0">Students</h2><button class="btn primary" id="add">New student</button></div>` + Fmt.table(['Name', 'Reg. no.', 'Email', 'Attempts', 'Average', 'Status', ''], ss.map(s =>
      `<tr><td>${Fmt.esc(s.name)}</td><td>${Fmt.esc(s.registration_number)}</td><td>${Fmt.esc(s.email)}</td><td>${s.attempts}</td><td>${Fmt.pct(s.avg_percentage)}</td>
      <td>${s.is_active ? Fmt.badge('Active', 'ok') : Fmt.badge('Disabled', 'mute')}</td><td class="right"><button class="btn sm" data-t="${s.student_id}" data-a="${s.is_active ? 0 : 1}">${s.is_active ? 'Disable' : 'Enable'}</button></td></tr>`)) + '</div>';
    $('add').onclick = () => this.studentForm();
    V().querySelectorAll('[data-t]').forEach(b => b.onclick = async () => {
      try { await api.put('/admin/students/' + b.dataset.t, { is_active: b.dataset.a === '1' }); this.refresh(true); } catch (e) { Toast.error(e); }
    });
  }

  async activityTab() {
    const [ex, at] = await Promise.all([api.get('/admin/exams'), api.get('/admin/attempts')]);
    V().innerHTML = `<div class="card mb"><h2>All exams</h2>${Fmt.table(['Exam', 'Subject', 'Status', 'Opens', 'Questions', 'Students', 'Avg', 'Passed'], ex.map(e =>
      `<tr><td>${Fmt.esc(e.title)}</td><td>${Fmt.esc(e.subject_name)}</td><td>${Fmt.status(e.status)}</td><td class="small">${Fmt.dt(e.start_time)}</td><td>${e.question_count}</td>
      <td>${e.participants}</td><td>${Fmt.pct(e.avg_percentage)}</td><td>${e.passed_attempts}/${e.finished_attempts}</td></tr>`))}</div>
      <div class="card"><h2>Latest attempts</h2>${Fmt.table(['Student', 'Exam', 'Status', 'Score', '%', 'Grade', 'Submitted'], at.map(a =>
      `<tr><td>${Fmt.esc(a.student_name)}</td><td>${Fmt.esc(a.exam_title)}</td><td>${Fmt.status(a.status)}</td><td>${a.score} / ${a.total_marks}</td><td>${Fmt.pct(a.percentage)}</td>
      <td>${Fmt.grade(a.grade)}</td><td>${Fmt.dt(a.submitted_at)}</td></tr>`), 'No attempts yet.')}</div>`;
  }
}

new AdminPage().start();
