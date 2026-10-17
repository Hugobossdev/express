/* Firebase Messaging service worker for Miadounou Express Web. */
importScripts(
  'https://www.gstatic.com/firebasejs/10.13.2/firebase-app-compat.js',
);
importScripts(
  'https://www.gstatic.com/firebasejs/10.13.2/firebase-messaging-compat.js',
);

firebase.initializeApp({
  apiKey: 'AIzaSyAEDY-4r2E25aDZfDnrrngIqsiMlmq9CQc',
  authDomain: 'miadounou-staging.firebaseapp.com',
  projectId: 'miadounou-staging',
  storageBucket: 'miadounou-staging.firebasestorage.app',
  messagingSenderId: '174145196536',
  appId: '1:174145196536:web:6224cb980789cbd286460d',
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
  const notification = payload.notification ?? {};
  const title = notification.title ?? 'Miadounou Express';
  const options = {
    body: notification.body ?? '',
    icon: '/icons/Icon-192.png',
    data: payload.data ?? {},
  };

  self.registration.showNotification(title, options);
});
