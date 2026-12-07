import { Fmt } from './format.js';
import { Session } from './session.js';

const NAV = {
  Student: [['student.html', 'My Exams'], ['leaderboard.html', 'Leaderboard']],
  Teacher: [['teacher.html', 'Dashboard'], ['teacher-questions.html', 'Question Bank'], ['teacher-exams.html', 'Exams'], ['leaderboard.html', 'Leaderboard']],
  Admin: [['admin.html', 'Administration'], ['leaderboard.html', 'Leaderboard']],
};

/** Top bar + route guard. */
export class Shell {
  /** Returns the signed-in user, or redirects and returns null. */
  static guard(roles) {
    const user = Session.user;
    if (!user || !Session.token) { location.replace('signin.html'); return null; }
    if (roles && roles.length && !roles.includes(user.role)) { location.replace(Session.home(user.role)); return null; }
    return user;
  }

  static mount(user) {
    const here = location.pathname.split('/').pop() || 'signin.html';
    const bar = document.createElement('header');
    bar.className = 'topbar';
    bar.innerHTML = `<div class="topbar-in"><span class="brand">OEMS</span>
      <nav class="nav" aria-label="Main">${NAV[user.role].map(([h, l]) => `<a href="${h}" class="${h === here ? 'active' : ''}">${l}</a>`).join('')}</nav>
      <div class="who"><span class="chip">${Fmt.esc(user.role)}${user.subject_name ? ' · ' + Fmt.esc(user.subject_name) : ''}</span>
      <span class="small muted">${Fmt.esc(user.name)}</span><button class="btn sm" id="logout">Sign out</button></div></div>`;
    document.body.prepend(bar);
    bar.querySelector('#logout').onclick = () => Session.end(false);
  }
}

