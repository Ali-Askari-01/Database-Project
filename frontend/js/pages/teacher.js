import { api } from '../core/api.js';
import { $, Fmt } from '../core/format.js';
import { Page } from '../core/page.js';
import { spinner } from '../core/ui.js';

class TeacherDashboard extends Page {
  roles = ['Teacher'];
  liveScopes = ['exams', 'attempts', 'catalog'];

  async refresh(silent) {
    if (!silent) $('view').innerHTML = spinner;
    try { $('view').innerHTML = this.render(await api.get('/teacher/dashboard')); }
    catch (e) { $('view').innerHTML = Fmt.message(e.message); }
  }

  render(d) {
    const t = d.totals;
    const exams = d.exams.map(e => `<tr><td><strong>${Fmt.esc(e.title)}</strong></td><td>${Fmt.status(e.status)}</td>
      <td class="small">${Fmt.dt(e.start_time)}<br>${Fmt.dt(e.end_time)}</td><td>${e.question_count}</td><td>${e.participants}</td>
      <td>${Fmt.pct(e.avg_percentage)}</td><td>${e.high_score ?? '-'} / ${e.total_marks}</td><td class="right">
      <a class="btn sm" href="teacher-results.html?exam=${e.exam_id}">Results</a>
      <a class="btn sm" href="teacher-exam-edit.html?id=${e.exam_id}">${e.finished_attempts ? 'View' : 'Edit'}</a></td></tr>`);
    const recent = d.recent_results.map(r => `<tr><td>${Fmt.esc(r.student_name)}</td><td>${Fmt.esc(r.exam_title)}</td><td>${r.score} / ${r.total_marks}</td>
      <td>${Fmt.pct(r.percentage)}</td><td>${Fmt.grade(r.grade)}</td><td>${Fmt.dt(r.submitted_at)}</td></tr>`);
    return `<div class="row between"><div><h1>${Fmt.esc(d.subject.subject_name)}</h1><p class="muted">${Fmt.esc(d.subject.subject_code)} · everything here is limited to your subject</p></div>
      <div class="row"><a class="btn" href="teacher-questions.html">Question bank</a><a class="btn primary" href="teacher-exam-edit.html">New exam</a></div></div>
      <div class="grid g4">${Fmt.stats([[t.questions, 'Active questions'], [t.exams, 'Exams'], [t.active_exams, 'Open or upcoming'], [t.students, 'Students assessed'], [Fmt.pct(t.avg_percentage), 'Average score']])}</div>
      <div class="card"><h2>Exams</h2>${Fmt.table(['Exam', 'Status', 'Window', 'Questions', 'Participants', 'Avg', 'High', ''], exams, 'No exams yet. Create your first exam.')}</div>
      <div class="card"><h2>Latest results</h2>${Fmt.table(['Student', 'Exam', 'Score', '%', 'Grade', 'Submitted'], recent, 'No submissions yet.')}</div>`;
  }
}

new TeacherDashboard().start();
