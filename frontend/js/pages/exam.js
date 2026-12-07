import { api } from '../core/api.js';
import { $, Fmt, param } from '../core/format.js';
import { Page } from '../core/page.js';
import { Dialog, Toast } from '../core/ui.js';

/** Exam-taking screen. Time is driven by the server's remaining_seconds, never by the PC clock. */
class ExamPage extends Page {
  roles = ['Student'];
  showNav = false;
  cur = 0; answers = {}; submitting = false; saving = 0; saveFailed = false; timerId = null;

  async boot() {
    const root = $('root');
    try {
      if (param('attempt')) return this.begin(await api.get('/student/attempts/' + param('attempt')));
      const e = (await api.get('/student/exams')).find(x => x.exam_id === +param('exam'));
      if (!e) { root.innerHTML = '<main class="container"><div class="card empty">Exam not found.</div></main>'; return; }
      if (e.open_attempt_id) return location.replace('exam.html?attempt=' + e.open_attempt_id);
      this.intro(e);
    } catch (err) {
      root.innerHTML = `<main class="container"><div class="card"><p class="err">${Fmt.esc(err.message)}</p><a class="btn" href="student.html">Back</a></div></main>`;
    }
  }

  intro(e) {
    $('root').innerHTML = `<main class="container" style="max-width:640px"><div class="card stack">
      <div><h1>${Fmt.esc(e.title)}</h1><p class="muted">${Fmt.esc(e.subject_name)}</p></div>
      <ul style="padding-left:18px"><li>${e.question_count} questions, ${e.total_marks} marks</li>
      <li>Time limit: <strong>${e.duration_minutes} minutes</strong>. The timer starts when you press Begin and is enforced by the server.</li>
      <li>Attempts used: ${e.attempts_used} of ${e.max_attempts}</li><li>Your answers are saved automatically until you submit.</li>
      <li>When time runs out the exam is submitted for you.</li></ul>
      <div class="row"><button class="btn primary" id="go" ${e.state !== 'open' ? 'disabled' : ''}>Begin exam</button><a class="btn" href="student.html">Cancel</a></div>
      <div class="err" id="e" role="alert"></div></div></main>`;
    $('go').onclick = async ev => {
      ev.target.disabled = true;
      try { this.begin(await api.post(`/student/exams/${e.exam_id}/start`)); }
      catch (err) { $('e').textContent = err.message; ev.target.disabled = false; }
    };
  }

  begin(att) {
    if (att.finished) { location.replace('result.html?attempt=' + att.attempt_id); return; }
    this.A = att;
    this.answers = Object.fromEntries(Object.entries(att.answers).map(([k, v]) => [+k, v]));
    this.endAt = performance.now() + att.remaining_seconds * 1000;
    this.render(); this.tick();
    this.timerId = setInterval(() => this.tick(), 500);
    window.onbeforeunload = e => { if (!this.submitting) { e.preventDefault(); e.returnValue = ''; } };
  }

  render() {
    const A = this.A, q = A.questions[this.cur], n = A.questions.length, done = Object.keys(this.answers).length;
    $('root').innerHTML = `<div class="exam-top"><div class="topbar-in"><div><strong>${Fmt.esc(A.title)}</strong>
      <div class="small muted">Question ${this.cur + 1} of ${n} · ${done} answered · <span id="save" aria-live="polite">${this.saveFailed ? 'Not saved - will retry' : 'Saved'}</span></div></div>
      <div style="flex:1"></div><div class="timer" id="timer" role="timer" aria-label="Time remaining">--:--</div>
      <button class="btn primary" id="submit">Submit exam</button></div>
      <div class="progress" role="progressbar" aria-label="Questions answered" aria-valuemin="0" aria-valuemax="${n}" aria-valuenow="${done}"><i style="width:${Math.round(100 * done / n)}%"></i></div></div>
      <main class="container"><div class="exam-layout"><section class="card" aria-live="polite">
      <div class="row between"><span class="badge b-info">${q.marks} mark${q.marks > 1 ? 's' : ''}</span>
      <button class="btn sm" id="clear" ${this.answers[q.question_id] ? '' : 'disabled'}>Clear answer</button></div>
      <h2 style="margin-top:12px;font-size:18px;line-height:1.5">${Fmt.esc(q.question_text)}</h2>
      <div role="radiogroup" aria-label="Answer options">${q.options.map(o => `<label class="opt ${this.answers[q.question_id] === o.option_id ? 'sel' : ''}">
      <input type="radio" name="o" value="${o.option_id}" ${this.answers[q.question_id] === o.option_id ? 'checked' : ''}><span>${Fmt.esc(o.text)}</span></label>`).join('')}</div>
      <div class="row between mt"><button class="btn" id="prev" ${this.cur === 0 ? 'disabled' : ''}>Previous</button>
      <button class="btn" id="next" ${this.cur === n - 1 ? 'disabled' : ''}>Next</button></div></section>
      <aside class="card"><h3 class="mb">Questions</h3><div class="qnav">${A.questions.map((x, i) => `<button data-i="${i}"
      class="${this.answers[x.question_id] ? 'done' : ''} ${i === this.cur ? 'cur' : ''}" aria-label="Question ${i + 1}${this.answers[x.question_id] ? ', answered' : ''}">${i + 1}</button>`).join('')}</div>
      <p class="small muted mt">Green = answered</p></aside></div></main>`;
    this.bind(q);
  }

  bind(q) {
    $('prev').onclick = () => this.go(this.cur - 1);
    $('next').onclick = () => this.go(this.cur + 1);
    $('submit').onclick = () => this.confirmSubmit();
    $('clear').onclick = () => this.choose(q.question_id, null);
    $('root').querySelectorAll('.qnav button').forEach(b => b.onclick = () => this.go(+b.dataset.i));
    $('root').querySelectorAll('input[name=o]').forEach(r => r.onchange = () => this.choose(q.question_id, +r.value));
    this.tick();
  }

  go(i) { this.cur = i; this.render(); }

  async choose(qid, oid) {
    const prev = this.answers[qid];
    if (oid === null) delete this.answers[qid]; else this.answers[qid] = oid;
    this.render(); this.saving++;
    try {
      await api.put(`/student/attempts/${this.A.attempt_id}/answers`, { question_id: qid, option_id: oid });
      this.saveFailed = false;
    } catch (e) {
      this.saveFailed = true;
      if (prev === undefined) delete this.answers[qid]; else this.answers[qid] = prev;   // UI mirrors the database
      Toast.error(e); this.render();
      if (e.status === 409) this.finish();
    } finally { this.saving--; }
  }

  tick() {
    const t = $('timer');
    if (!t) return;
    const left = Math.max(0, Math.round((this.endAt - performance.now()) / 1000));
    t.textContent = String(Math.floor(left / 60)).padStart(2, '0') + ':' + String(left % 60).padStart(2, '0');
    t.classList.toggle('low', left <= 60);
    if (left === 0 && !this.submitting) { Toast.show('Time is up - submitting your exam', 'bad'); this.doSubmit(); }
  }

  async confirmSubmit() {
    const missing = this.A.questions.length - Object.keys(this.answers).length;
    const msg = missing ? `You have <strong>${missing}</strong> unanswered question${missing > 1 ? 's' : ''}. You cannot change answers after submitting.`
                        : 'You cannot change your answers after submitting.';
    if (await Dialog.confirm('Submit exam?', msg, 'Submit')) this.doSubmit();
  }

  async doSubmit() {
    if (this.submitting) return;
    this.submitting = true; clearInterval(this.timerId);
    try { await api.post(`/student/attempts/${this.A.attempt_id}/submit`); }
    catch (e) {
      if (e.status !== 409) { this.submitting = false; this.timerId = setInterval(() => this.tick(), 500); Toast.error(e); return; }
    }
    this.finish();
  }

  finish() { this.submitting = true; window.onbeforeunload = null; location.replace('result.html?attempt=' + this.A.attempt_id); }
}

new ExamPage().start();
