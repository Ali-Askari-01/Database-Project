import { api } from '../core/api.js';
import { $, Fmt, param } from '../core/format.js';
import { Page } from '../core/page.js';
import { spinner } from '../core/ui.js';

class LeaderboardPage extends Page {
  liveScopes = ['attempts', 'exams'];
  filters = null;

  async boot() {
    this.filters = await api.get('/leaderboard/filters');
    $('subject').innerHTML += this.filters.subjects.map(s => `<option value="${s.subject_id}">${Fmt.esc(s.subject_name)}</option>`).join('');
    if (this.me.role === 'Teacher' && this.filters.subjects.length === 1) $('subject').value = this.filters.subjects[0].subject_id;
    this.fillExams();
    const pre = param('exam'), e = pre && this.filters.exams.find(x => x.exam_id === +pre);
    if (e) { $('subject').value = e.subject_id; this.fillExams(); $('exam').value = pre; }
    $('subject').onchange = () => { this.fillExams(); this.refresh(); };
    $('exam').onchange = () => this.refresh();
    return this.refresh();
  }

  fillExams() {
    const s = $('subject').value, keep = $('exam').value;
    $('exam').innerHTML = '<option value="">All exams</option>' + this.filters.exams.filter(e => !s || e.subject_id === +s)
      .map(e => `<option value="${e.exam_id}">${Fmt.esc(e.title)}</option>`).join('');
    if ([...$('exam').options].some(o => o.value === keep)) $('exam').value = keep;
  }

  async refresh(silent) {
    if (!silent) $('out').innerHTML = spinner;
    const q = new URLSearchParams();
    if ($('subject').value) q.set('subject_id', $('subject').value);
    if ($('exam').value) q.set('exam_id', $('exam').value);
    try {
      const d = await api.get('/leaderboard?' + q);
      $('policy').textContent = 'Tie policy: ' + d.tie_policy;
      $('out').innerHTML = this.render(d.rows) || '<div class="card empty">No graded attempts match these filters yet.</div>';
    } catch (e) { $('out').innerHTML = Fmt.message(e.message); }
  }

  render(rows) {
    const staff = this.me.role !== 'Student', groups = {};
    rows.forEach(r => (groups[r.exam_id] ||= { title: `${r.exam_title} · ${r.subject_name}`, rows: [] }).rows.push(r));
    const medal = r => (r.rank <= 3 ? ['', '&#129351;', '&#129352;', '&#129353;'][r.rank] + ' ' : '') + r.rank;
    return Object.values(groups).map(g => `<div class="card mb"><h2>${Fmt.esc(g.title)}</h2>` +
      Fmt.table(['Rank', 'Student', ...(staff ? ['Reg. no.'] : []), 'Score', '%', 'Grade'], g.rows.map(r =>
        `<tr class="${r.is_me ? 'me' : ''}"><td class="${r.rank <= 3 ? 'rank-' + r.rank : ''}">${medal(r)}</td>
        <td>${Fmt.esc(r.student_name)}${r.is_me ? ' <span class="badge b-info">you</span>' : ''}</td>${staff ? `<td>${Fmt.esc(r.registration_number)}</td>` : ''}
        <td>${r.score} / ${r.total_marks}</td><td>${Fmt.pct(r.percentage)}</td><td>${Fmt.grade(r.grade)}</td></tr>`)) + '</div>').join('');
  }
}

new LeaderboardPage().start();
