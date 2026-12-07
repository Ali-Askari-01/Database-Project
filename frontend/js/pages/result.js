import { api } from '../core/api.js';
import { $, Fmt, param } from '../core/format.js';
import { Page } from '../core/page.js';
import { spinner } from '../core/ui.js';

class ResultPage extends Page {
  roles = ['Student'];

  async refresh() {
    const v = $('view'); v.innerHTML = spinner;
    try { v.innerHTML = this.render(await api.get('/student/attempts/' + param('attempt') + '/result')); }
    catch (e) { v.innerHTML = `<div class="card"><p class="err">${Fmt.esc(e.message)}</p><a class="btn" href="student.html">Back</a></div>`; }
  }

  render(r) {
    const rank = r.rank ? `<div class="stat"><div class="v">#${r.rank.rank}</div><div class="l">Rank among ${r.rank.participants} student${r.rank.participants > 1 ? 's' : ''}</div></div>` : '';
    return `<div><a href="student.html" class="small">&larr; Back to my exams</a><h1 class="mt">${Fmt.esc(r.exam_title)}</h1>
      <p class="muted">${Fmt.esc(r.subject_name)} · Attempt ${r.attempt_no} · ${Fmt.status(r.status)} · ${Fmt.dt(r.submitted_at)}</p></div>
      ${r.status === 'TimedOut' ? '<div class="card" style="border-color:var(--warning)">Time ran out, so your saved answers were submitted automatically.</div>' : ''}
      <div class="grid g4"><div class="stat"><div class="score-ring">${r.score}<span class="muted" style="font-size:20px"> / ${r.total_marks}</span></div><div class="l">Score</div></div>
      <div class="stat"><div class="v">${Fmt.pct(r.percentage)}</div><div class="l">Percentage</div></div>
      <div class="stat"><div class="v">${Fmt.grade(r.grade)}</div><div class="l">Grade</div></div>${rank}</div>
      <div class="card"><h2>Answer review</h2>${r.review ? r.review.map((q, i) => this.reviewItem(q, i)).join('')
        : `<div class="empty">${Fmt.esc(r.review_message || 'Review is not available for this exam.')}</div>`}</div>
      <div class="row"><a class="btn" href="leaderboard.html?exam=${r.exam_id}">View leaderboard</a><a class="btn primary" href="student.html">Done</a></div>`;
  }

  reviewItem(q, i) {
    const verdict = q.is_correct ? Fmt.badge('Correct +' + q.marks_awarded, 'ok')
      : Fmt.badge(q.selected_option_id ? `Wrong 0/${q.marks}` : `Unanswered 0/${q.marks}`, 'bad');
    const opts = q.options.map(o => {
      const right = o.option_id === q.correct_option_id, mine = o.option_id === q.selected_option_id;
      return `<div class="opt ${right ? 'is-right' : (mine ? 'is-wrong' : '')}" style="cursor:default">${right ? '&#10003;' : (mine ? '&#10007;' : '&nbsp;')}
        <span>${Fmt.esc(o.text)}${mine ? ' <span class="small muted">(your answer)</span>' : ''}${right && !mine ? ' <span class="small muted">(correct answer)</span>' : ''}</span></div>`;
    }).join('');
    return `<div class="mb" style="padding-bottom:12px;border-bottom:1px solid var(--border)"><div class="row between">
      <strong>${i + 1}. ${Fmt.esc(q.question_text)}</strong>${verdict}</div>${opts}</div>`;
  }
}

new ResultPage().start();
