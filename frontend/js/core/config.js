export const CONFIG = Object.freeze({
  livePollMs: 4000,        // how often a visible tab asks the server whether data changed on any device
  periodicRefreshMs: 30000, // time-driven screens (exam windows opening/closing) refresh at least this often
  toastMs: 3500,
  toastErrorMs: 6000,
  apiBase: '/api',
});
