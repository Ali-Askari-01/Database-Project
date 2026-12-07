import { api } from '../core/api.js';
import { $, Fmt } from '../core/format.js';
import { Page } from '../core/page.js';
import { Dialog, Modal, Toast, spinner } from '../core/ui.js';

class QuestionEditor {
  /** Dialog for creating/editing one question; calls onSaved() after a successful save. */
  constructor(question, onSaved) {
    this.q = question; this.onSaved = onSaved;
    this.opts = question ? question.options.map(o => ({ text: o.option_text, is_correct: o.is_correct }))
      : [true, false, false, false].map(c => ({ text: '', is_correct: c }));
    this.modal = new Modal(`<h2>${question ? 'Edit' : 'New'} question</h2><form id="qf" novalidate>
      <div class="field"><label for="t">Question text</label><textarea id="t" required>${Fmt.esc(question?.question_text)}</textarea></div>
      <div class="field"><label for="df">Difficulty</label><select id="df">${['Easy', 'Medium', 'Hard'].map(x =>
        `<option ${(question ? question.difficulty : 'Medium') === x ? 'selected' : ''}>${x}</option>`).join('')}</select></div>
      <label>Options (select the one correct answer)</label><div id="ops"></div>
      <button type="button" class="btn sm" id="add">Add option</button><div class="err" id="e" role="alert"></div>
      <div class="actions"><button type="button" class="btn" id="cancel">Cancel</button><button class="btn primary">Save question</button></div></form>`);
    this.paint(); this.bind();
  }

  paint() {
    this.modal.$('#ops').innerHTML = this.opts.map((o, i) => `<div class="row mb" style="flex-wrap:nowrap">
      <input type="radio" name="c" style="width:auto" ${o.is_correct ? 'checked' : ''} data-c="${i}" aria-label="Option ${i + 1} is correct">
      <input data-t="${i}" value="${Fmt.esc(o.text)}" placeholder="Option ${i + 1}" aria-label="Option ${i + 1} text">
      ${this.opts.length > 2 ? `<button type="button" class="btn sm" data-x="${i}" aria-label="Remove option ${i + 1}">&times;</button>` : ''}</div>`).join('');
    this.modal.$('#add').disabled = this.opts.length >= 6;
  }

  bind() {
    const el = this.modal.el;
    el.addEventListener('input', e => { if (e.target.dataset.t !== undefined) this.opts[+e.target.dataset.t].text = e.target.value; });
    el.addEventListener('change', e => { if (e.target.dataset.c !== undefined) this.opts.forEach((o, i) => o.is_correct = i === +e.target.dataset.c); });
    el.addEventListener('click', e => {
      if (e.target.dataset.x === undefined) return;
      const i = +e.target.dataset.x, wasCorrect = this.opts[i].is_correct;
      this.opts.splice(i, 1);
      if (wasCorrect) this.opts[0].is_correct = true;
      this.paint();
    });
    this.modal.$('#add').onclick = () => { this.opts.push({ text: '', is_correct: false }); this.paint(); };
    this.modal.$('#cancel').onclick = () => this.modal.close();
    this.modal.$('#qf').onsubmit = ev => this.save(ev);
  }

  async save(ev) {
    ev.preventDefault();
    const body = { text: this.modal.$('#t').value.trim(), difficulty: this.modal.$('#df').value,
      options: this.opts.filter(o => o.text.trim()).map(o => ({ text: o.text.trim(), isCorrect: o.is_correct })) };
    const err = this.modal.$('#e');
    if (body.text.length < 3) { err.textContent = 'Enter the question text.'; return; }
    if (body.options.length < 2) { err.textContent = 'Provide at least two options.'; return; }
    if (body.options.filter(o => o.isCorrect).length !== 1) { err.textContent = 'Mark exactly one non-empty option as correct.'; return; }
    try {
      await (this.q ? api.put('/teacher/questions/' + this.q.question_id, body) : api.post('/teacher/questions', body));
      this.modal.close(); Toast.ok('Question saved'); this.onSaved();
    } catch (e) { err.textContent = e.message; }
  }
}

class QuestionBank extends Page {
  roles = ['Teacher'];
  liveScopes = ['catalog'];
  timer = null;

  boot() {
    $('new').onclick = () => new QuestionEditor(null, () => this.refresh());
    ['q', 'd', 'ret'].forEach(id => $(id).addEventListener('input', () => { clearTimeout(this.timer); this.timer = setTimeout(() => this.refresh(), 250); }));
    return this.refresh();
  }

  async refresh(silent) {
    if (!silent) $('list').innerHTML = spinner;
    const q = new URLSearchParams({ search: $('q').value, difficulty: $('d').value, include_retired: $('ret').checked });
    try {
      const rows = await api.get('/teacher/questions?' + q);
      $('sub').textContent = `${rows.length} question${rows.length === 1 ? '' : 's'} in ${this.me.subject_name}`;
      $('list').innerHTML = rows.length ? rows.map(r => this.card(r)).join('') : '<div class="card empty">No questions match. Create the first one.</div>';
      const byId = Object.fromEntries(rows.map(r => [r.question_id, r]));
      $('list').querySelectorAll('[data-edit]').forEach(b => b.onclick = () => new QuestionEditor(byId[b.dataset.edit], () => this.refresh()));
      $('list').querySelectorAll('[data-del]').forEach(b => b.onclick = () => this.remove(byId[b.dataset.del]));
    } catch (e) { $('list').innerHTML = Fmt.message(e.message); }
  }

  card(r) {
    return `<div class="card mb" style="${r.is_active ? '' : 'opacity:.6'}"><div class="row between"><div><strong>${Fmt.esc(r.question_text)}</strong>
      <div class="small muted">${Fmt.difficulty(r.difficulty)} by ${Fmt.esc(r.author_name)} · used in ${r.used_in_exams} exam${r.used_in_exams === 1 ? '' : 's'}${r.is_active ? '' : ' · ' + Fmt.badge('Retired', 'mute')}</div></div>
      <div class="row">${r.is_active ? `<button class="btn sm" data-edit="${r.question_id}">Edit</button>
      <button class="btn sm danger" data-del="${r.question_id}">${r.used_in_exams ? 'Retire' : 'Delete'}</button>` : ''}</div></div>
      <ol type="A" style="margin:10px 0 0 22px">${r.options.map(o => `<li style="${o.is_correct ? 'color:var(--success);font-weight:600' : ''}">${Fmt.esc(o.option_text)}${o.is_correct ? ' &#10003;' : ''}</li>`).join('')}</ol></div>`;
  }

  async remove(r) {
    const used = r.used_in_exams > 0;
    if (!await Dialog.confirm(used ? 'Retire question?' : 'Delete question?', used
      ? 'This question is used in an exam, so it will be retired (hidden from new exams) and kept for history.'
      : 'This permanently deletes the question and its options.', used ? 'Retire' : 'Delete', true)) return;
    try { const x = await api.delete('/teacher/questions/' + r.question_id); Toast.ok('Question ' + x.result); this.refresh(); }
    catch (e) { Toast.error(e); }
  }
}

new QuestionBank().start();
