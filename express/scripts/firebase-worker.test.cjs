const { test } = require('node:test');
const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { join } = require('node:path');
const vm = require('node:vm');
const source = readFileSync(join(__dirname, '../web/firebase-messaging-sw.js'), 'utf8');
function setup(config = { firebase: { projectId: 'test' }, scripts: ['app-sdk', 'messaging-sdk'] }) {
  const imports = [], shown = [], opened = [], listeners = {};
  let callback;
  const worker = { location: { href: 'https://example.test/app/firebase-messaging-sw.js' },
    addEventListener: (type, fn) => { listeners[type] = fn; },
    registration: { showNotification: (...args) => { shown.push(args); } },
    clients: { matchAll: async () => [], openWindow: async url => opened.push(url) } };
  vm.runInNewContext(source, { self: worker, URL,
    importScripts: (...urls) => { imports.push(...urls); if (urls[0] === './firebase-config.js') worker.MIADOUNOU_FIREBASE_CONFIG = config; },
    firebase: { initializeApp: () => {}, messaging: () => ({ onBackgroundMessage: fn => { callback = fn; } }) } });
  return { worker, imports, shown, opened, callback, listeners };
}
test('FCM notification payload is not shown twice', () => {
  const f = setup();
  f.callback({ notification: { title: 'Title' }, data: {} });
  assert.equal(f.shown.length, 0);
});
test('data-only message is displayed with an identifier', () => {
  const f = setup();
  f.callback({ data: { title: 'Commande', body: 'Prête', notificationId: 'n' } });
  assert.equal(f.shown[0][0], 'Commande');
  assert.equal(f.shown[0][1].tag, 'n');
});
test('click opens a same-origin route and strips arbitrary URLs', async () => {
  const f = setup(); let pending;
  f.listeners.notificationclick({ notification: { data: { FCM_MSG: { data: { action: 'TRACK_ORDER', route: 'https://evil.test', orderId: 'o' } } }, close() {} }, stopImmediatePropagation() {}, waitUntil: p => { pending = p; } });
  await pending;
  const url = new URL(f.opened[0]);
  assert.equal(url.origin, 'https://example.test');
  assert.equal(url.pathname, '/app/');
  assert.ok(!decodeURIComponent(url.hash).includes('evil'));
});
test('existing application receives the Firebase click event and gets focus', async () => {
  const f = setup(); let pending, message, focused = false;
  f.worker.clients.matchAll = async () => [{ url: 'https://example.test/app/#/accueil', postMessage: m => { message = m; }, focus: async () => { focused = true; } }];
  f.listeners.notificationclick({ notification: { data: { action: 'OPEN_ORDER' }, close() {} }, stopImmediatePropagation() {}, waitUntil: p => { pending = p; } });
  await pending;
  assert.equal(message.type, 'miadounou-notification-click');
  assert.equal(focused, true);
  assert.equal(f.opened.length, 0);
});
test('unconfigured worker loads no Firebase SDK', () => {
  assert.deepEqual(setup({ firebase: null, scripts: [] }).imports, ['./firebase-config.js']);
});
