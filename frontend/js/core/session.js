/** Browser session (token + user) kept per tab. Storage failures never break the page. */
export class Session {
  static TOKEN = 'oems_token';
  static USER = 'oems_user';

  static get(key) { try { return sessionStorage.getItem(key); } catch { return null; } }
  static set(key, value) { try { sessionStorage.setItem(key, value); } catch { /* storage blocked */ } }
  static del(key) { try { sessionStorage.removeItem(key); } catch { /* ignore */ } }

  static get token() { return Session.get(Session.TOKEN); }
  static get user() { try { return JSON.parse(Session.get(Session.USER)); } catch { return null; } }
  static save(data) { Session.set(Session.TOKEN, data.access_token); Session.set(Session.USER, JSON.stringify(data.user)); }
  static updateUser(patch) { Session.set(Session.USER, JSON.stringify({ ...Session.user, ...patch })); }

  static home(role) {
    return { Student: 'student.html', Teacher: 'teacher.html', Admin: 'admin.html' }[role] || 'signin.html';
  }

  static end(expired = false) {
    Session.del(Session.TOKEN); Session.del(Session.USER);
    location.href = 'signin.html' + (expired ? '?expired=1' : '');
  }
}

