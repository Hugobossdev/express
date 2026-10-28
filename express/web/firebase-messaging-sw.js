/* Public configuration is generated from .env before running or building. */
// Register before Firebase: own the click for automatic and data-only messages.
self.addEventListener('notificationclick', (event) => {
  const envelope = event.notification.data ?? {};
  const data = envelope.FCM_MSG?.data ?? envelope;
  event.notification.close();
  event.stopImmediatePropagation();
  // Never navigate to an arbitrary URL supplied in a push payload.
  const destination = new URL('./', self.location.href);
  const allowed = {};
  for (const key of ['notificationId', 'event', 'action', 'orderId', 'entityId']) {
    if (typeof data[key] === 'string') allowed[key] = data[key].slice(0, 200);
  }
  destination.hash = '/notifications?push=' + encodeURIComponent(JSON.stringify(allowed));
  event.waitUntil((async () => {
    const windows = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
    const existing = windows.find((client) => {
      const url = new URL(client.url);
      return url.origin === destination.origin && url.pathname === destination.pathname;
    });
    if (existing) {
      existing.postMessage({ type: 'miadounou-notification-click', data: allowed });
      await existing.focus();
    } else {
      await self.clients.openWindow(destination.href);
    }
  })());
});

importScripts('./firebase-config.js');
const configuration = self.MIADOUNOU_FIREBASE_CONFIG;
if (configuration?.firebase) {
  importScripts(...configuration.scripts);
  firebase.initializeApp(configuration.firebase);
  const messaging = firebase.messaging();
  messaging.onBackgroundMessage((payload) => {
    // FCM already displays notification payloads while the page is hidden.
    if (payload.notification) return;
    const data = payload.data ?? {};
    return self.registration.showNotification(data.title ?? 'Miadounou Express', {
      body: data.body ?? 'Une mise à jour est disponible.',
      icon: new URL('./icons/Icon-192.png', self.location.href).href,
      tag: data.notificationId,
      data,
    });
  });
}
