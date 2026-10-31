import 'dart:async';
import 'dart:js_interop';

@JS('navigator.serviceWorker')
external _WorkerContainer? get _serviceWorker;

extension type _WorkerContainer(JSObject _) implements JSObject {
  external void addEventListener(String type, JSFunction listener);
  external void removeEventListener(String type, JSFunction listener);
}

extension type _MessageEvent(JSObject _) implements JSObject {
  external JSAny? get data;
}

Stream<Map<String, dynamic>> webNotificationClicks() {
  late StreamController<Map<String, dynamic>> controller;
  final listener = ((_MessageEvent event) {
    final value = event.data.dartify();
    if (value is! Map || value['type'] != 'miadounou-notification-click') {
      return;
    }
    final data = value['data'];
    if (data is Map) controller.add(Map<String, dynamic>.from(data));
  }).toJS;
  controller = StreamController<Map<String, dynamic>>(
    onListen: () => _serviceWorker?.addEventListener('message', listener),
    onCancel: () => _serviceWorker?.removeEventListener('message', listener),
  );
  return controller.stream;
}
