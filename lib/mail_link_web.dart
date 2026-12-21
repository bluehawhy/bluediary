import 'dart:js_interop';

@JS('BroadcastChannel')
extension type _Channel._(JSObject _) implements JSObject {
  external _Channel(JSString name);
  external set onmessage(JSFunction callback);
  external void postMessage(JSString value);
  external void close();
}

extension type _Message._(JSObject _) implements JSObject {
  external JSAny? get data;
}

@JS('globalThis.BroadcastChannel')
external JSFunction? get _channelConstructor;

bool get supportsMailLink => _channelConstructor != null;

// Only the waiting tab exchanges the email proof for a session. Never send
// an email address, diary data or session credentials back to the link page.
class MailLink {
  _Channel? _channel;

  bool listen(String? id, void Function(String) receive) {
    close();
    if (id == null || !supportsMailLink) return false;
    try {
      final channel = _Channel('bluediary-mail-$id'.toJS);
      _channel = channel;
      channel.onmessage = ((_Message event) {
        if (_channel != channel) return;
        final value = event.data.dartify();
        if (value is String && RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(value)) {
          receive(value);
        }
      }).toJS;
      return true;
    } catch (_) {
      close();
      return false;
    }
  }

  void reply(String state) => _channel?.postMessage(state.toJS);

  void close() {
    _channel?.close();
    _channel = null;
  }
}
