import { CONFIG } from './config.js';
import { Session } from './session.js';

/** The only place that calls fetch(). Adds the token, parses JSON, turns errors into Error objects. */
export class ApiClient {
  async request(path, { method = 'GET', body } = {}) {
    const headers = { 'Content-Type': 'application/json' };
    const token = Session.token;
    if (token) headers.Authorization = 'Bearer ' + token;
    let res;
    try {
      res = await fetch(CONFIG.apiBase + path, { method, headers, body: body === undefined ? undefined : JSON.stringify(body) });
    } catch { throw new Error('Cannot reach the server. Is the backend running?'); }
    let data = null;
    try { data = await res.json(); } catch { /* empty body */ }
    if (res.status === 401 && token) { Session.end(true); throw new Error('Session expired'); }
    if (!res.ok) throw ApiClient.toError(res.status, data);
    return data;
  }

  static toError(status, data) {
    let msg = data && data.detail;
    if (Array.isArray(msg)) msg = msg.map(e => (e.loc ? e.loc.slice(1).join('.') + ': ' : '') + e.msg).join('; ');
    const err = new Error(msg || `Request failed (${status})`);
    err.status = status;
    return err;
  }

  get(path) { return this.request(path); }
  post(path, body) { return this.request(path, { method: 'POST', body }); }
  put(path, body) { return this.request(path, { method: 'PUT', body }); }
  delete(path) { return this.request(path, { method: 'DELETE' }); }
}

export const api = new ApiClient();
