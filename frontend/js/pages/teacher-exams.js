import { api } from '../core/api.js';
import { $, Fmt } from '../core/format.js';
import { Page } from '../core/page.js';
import { spinner } from '../core/ui.js';

class TeacherExams extends Page {
  roles = ['Teacher'];
  liveScopes = ['exams', 'attempts'];

  async refresh(silent) {
    if (!silent) $('list').innerHTML = spinner;
    try {
      const rows = await api.get('/teacher/exams');
      $('list').innerHTML = Fmt.table(['Exam', 'Status', 'Opens', 'Closes', 'Duration', 'Marks', 'Questions', 'Attempts', ''], rows.map(e => `<tr>
        <td><strong>${Fmt.esc(e.title)}</strong></td><td>${Fmt.status(e.status)}</td><td class="small">${Fmt.dt(e.start_time)}</td>
        <td class="small">${Fmt.dt(e.end_time)}</td><td>${e.duration_minutes} min</td><td>${e.total_marks}</td><td>${e.question_count}</td>
        <td>${e.finished_attempts}</td><td class="right" style="white-space:nowrap"><a class="btn sm" href="teacher-results.html?exam=${e.exam_id}">Results</a>
        <a class="btn sm" href="teacher-exam-edit.html?id=${e.exam_id}">${e.finished_attempts ? 'View' : 'Edit'}</a></td></tr>`), 'No exams yet.');
    } catch (e) { $('list').innerHTML = `<p class="err">${Fmt.esc(e.message)}</p>`; }
  }
}

new TeacherExams().start();
