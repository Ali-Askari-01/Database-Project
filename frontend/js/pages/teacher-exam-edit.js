import { api } from '../core/api.js';
import { $, Fmt, param } from '../core/format.js';
import { Page } from '../core/page.js';
import { Toast } from '../core/ui.js';

/** Exam schedule + question picker. No live refresh here: it is a form and must not be overwritten. */
class ExamEditor extends Page {
  roles = ['Teacher'];
  exam = null; bank = []; picked = {}; locked = false;

  async boot() {
    this.bank = await api.get('/teacher/questions');
    $('sub').textContent = this.me.subject_name;
    $('qs').addEventListener('change', e => this.onPick(e));
    $('total').addEventListener('input', () => this.paintSum());
    $('form').onsubmit = ev => this.saveHeader(ev);
    $('saveQ').onclick = () => this.saveQuestions();
    $('pub').onclick = () => this.togglePublish();
    const id = param('id');
    if (!id) return this.defaults();
    this.exam = await api.get('/teacher/exams/' + id);
    this.fill();
  }

  defaults() {
    const t = new Date(Date.now() + 3600e3); t.setMinutes(0, 0, 0);
    $('start').value = Fmt.toInput(t);
    $('end').value = Fmt.toInput(new Date(t.getTime() + 24 * 3600e3));
  }

  fill() {
    const e = this.exam;
    $('h').textContent = e.title; $('title').value = e.title;
    $('start').value = Fmt.toInput(e.start_time); $('end').value = Fmt.toInput(e.end_time);
    $('dur').value = e.duration_minutes; $('total').value = e.total_marks; $('att').value = e.max_attempts; $('rel').value = e.result_release;
    e.questions.forEach(q => { this.picked[q.question_id] = q.marks; });
    e.questions.forEach(q => { if (!this.bank.some(b => b.question_id === q.question_id)) this.bank.push(q); });   // keep retired ones visible
    this.locked = e.has_attempts;
    $('locked').hidden = !this.locked;
    if (this.locked) ['start', 'end', 'dur', 'total', 'att'].forEach(k => { $(k).disabled = true; });
    $('qcard').hidden = false; $('saveQ').disabled = this.locked;
    this.paintStatus(); this.paintQuestions();
  }

  headerBody() {
    return { title: $('title').value.trim(), start_time: Fmt.fromInput($('start').value), end_time: Fmt.fromInput($('end').value),
      duration_minutes: +$('dur').value, total_marks: +$('total').value, max_attempts: +$('att').value || 1, result_release: $('rel').value };
  }

  items() { return Object.entries(this.picked).map(([q, m]) => ({ question_id: +q, marks: +m })); }
  sum() { return Object.values(this.picked).reduce((a, b) => a + (+b || 0), 0); }

  paintSum() {
    const s = this.sum(), t = +$('total').value;
    $('sum').innerHTML = `<span class="small muted">Selected ${Object.keys(this.picked).length}</span> ${Fmt.badge(`Marks ${s} / ${t}`, s === t ? 'ok' : 'warn')}`;
  }

  paintQuestions() {
    $('qs').innerHTML = this.bank.length ? Fmt.table(['', 'Question', 'Level', 'Marks'], this.bank.map(q => `<tr>
      <td><input type="checkbox" style="width:auto" data-q="${q.question_id}" ${this.picked[q.question_id] ? 'checked' : ''} ${this.locked ? 'disabled' : ''} aria-label="Include question ${q.question_id}"></td>
      <td>${Fmt.esc(q.question_text)}</td><td>${Fmt.badge(q.difficulty, 'mute')}</td><td style="width:90px">
      <input type="number" min="1" data-m="${q.question_id}" value="${this.picked[q.question_id] || ''}" ${this.picked[q.question_id] && !this.locked ? '' : 'disabled'} aria-label="Marks"></td></tr>`))
      : '<div class="empty">Your question bank is empty. <a href="teacher-questions.html">Add questions first.</a></div>';
    this.paintSum();
  }

  onPick(e) {
    const q = e.target.dataset.q, m = e.target.dataset.m;
    if (q) { if (e.target.checked) this.picked[q] = this.picked[q] || 1; else delete this.picked[q]; this.paintQuestions(); }
    if (m) { this.picked[m] = Math.max(1, +e.target.value || 1); this.paintSum(); }
  }

  paintStatus() {
    const published = this.exam.status === 'Published', b = $('pub');
    $('status').innerHTML = Fmt.status(this.exam.status);
    b.textContent = published ? 'Unpublish' : 'Publish exam';
    b.className = 'btn ' + (published ? '' : 'primary');
    b.disabled = this.locked && published;
  }

  async saveHeader(ev) {
    ev.preventDefault(); $('e1').textContent = '';
    if (!$('start').value || !$('end').value) { $('e1').textContent = 'Choose the opening and closing times.'; return; }
    try {
      if (this.exam) { await api.put('/teacher/exams/' + this.exam.exam_id, this.headerBody()); Toast.ok('Schedule saved'); this.paintSum(); }
      else { const r = await api.post('/teacher/exams', this.headerBody()); location.replace('teacher-exam-edit.html?id=' + r.exam_id); }
    } catch (e) { $('e1').textContent = e.message; }
  }

  /** Saves the schedule form first so the database checks marks against what the teacher sees on screen. */
  async persistSchedule() {
    if (this.locked) return;
    await api.put('/teacher/exams/' + this.exam.exam_id, this.headerBody());
    this.exam.total_marks = +$('total').value;
  }

  async saveQuestions() {
    $('e2').textContent = '';
    try {
      await this.persistSchedule();
      const r = await api.put(`/teacher/exams/${this.exam.exam_id}/questions`, { items: this.items() });
      Toast.ok(`Saved ${r.question_count} questions (${r.marks_sum} of ${this.exam.total_marks} marks)`);
    } catch (e) { $('e2').textContent = e.message; }
  }

  async togglePublish() {
    $('e2').textContent = '';
    try {
      const publish = this.exam.status !== 'Published', id = this.exam.exam_id;
      if (!this.locked) { await this.persistSchedule(); await api.put(`/teacher/exams/${id}/questions`, { items: this.items() }); }
      await api.post(`/teacher/exams/${id}/${publish ? 'publish' : 'unpublish'}`);
      this.exam.status = publish ? 'Published' : 'Draft';
      this.paintStatus();
      Toast.ok(publish ? 'Exam published to students' : 'Exam moved back to draft');
    } catch (e) { $('e2').textContent = e.message; }
  }
}

new ExamEditor().start();

