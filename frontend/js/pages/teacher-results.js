import { api } from '../core/api.js';
import { $, Fmt, param } from '../core/format.js';
import { Page } from '../core/page.js';
import { spinner } from '../core/ui.js';

class TeacherResults extends Page {
  roles = ['Teacher'];
  liveScopes = ['attempts'];

  async refresh(silent) {
    if (!silent) $('view').innerHTML = spinner;
    try { $('view').innerHTML = this.render(await api.get(`/teacher/exams/${param('exam')}/results`)); }
    catch (e) { $('view').innerHTML = `<div class="card"><p class="err">${Fmt.esc(e.message)}</p><a class="btn" href="teacher-exams.html">Back</a></div>`; }
  }

  render(d) {
    const s = d.stats;
    const attempts = d.attempts.map(a => `<tr><td>${Fmt.esc(a.student_name)}</td><td>${Fmt.esc(a.registration_number)}</td><td>${a.attempt_no}</td>
      <td>${Fmt.status(a.status)}</td><td>${a.score} / ${a.total_marks}</td><td>${Fmt.pct(a.percentage)}</td><td>${Fmt.grade(a.grade)}</td><td>${Fmt.dt(a.submitted_at)}</td></tr>`);
    const questions = d.questions.map(q => {
      const r = q.answered ? Math.round(100 * q.correct / q.answered) : null;
      return `<tr><td>${Fmt.esc(q.question_text)}</td><td>${q.marks}</td><td>${q.answered}</td><td>${q.correct ?? 0}</td><td style="min-width:140px">
        ${r === null ? '-' : `<div class="bar" aria-hidden="true"><i style="width:${r}%"></i></div><span class="small">${r}%</span>`}</td></tr>`;
    });
    return `<div><a href="teacher-exams.html" class="small">&larr; All exams</a><h1 class="mt">${Fmt.esc(s.title)}</h1>
      <p class="muted">${Fmt.status(s.status)} ${Fmt.dt(s.start_time)} to ${Fmt.dt(s.end_time)}</p></div>
      <div class="grid g4">${Fmt.stats([[s.participants, 'Students'], [s.finished_attempts, 'Finished attempts'], [Fmt.pct(s.avg_percentage), 'Average'],
        [`${s.passed_attempts} / ${s.finished_attempts}`, `Passed (${d.pass_percentage}%+)`], [`${s.high_score ?? '-'} / ${s.total_marks}`, 'Highest score']])}</div>
      <div class="card"><h2>Attempts</h2>${Fmt.table(['Student', 'Reg. no.', 'Try', 'Status', 'Score', '%', 'Grade', 'Submitted'], attempts, 'No finished attempts yet.')}</div>
      <div class="card"><h2>Question analysis</h2>${Fmt.table(['Question', 'Marks', 'Answered', 'Correct', 'Success rate'], questions, 'No questions.')}</div>
      <a class="btn" href="leaderboard.html?exam=${s.exam_id}">Open leaderboard</a>`;
  }
}

new TeacherResults().start();
