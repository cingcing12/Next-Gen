// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:html' as html;
import 'sse_client.dart';

class _WebSseConnection implements SseConnection {
  final html.EventSource _source;
  final List<StreamSubscription<html.Event>> _subs;

  _WebSseConnection(this._source, this._subs);

  @override
  void close() {
    for (final sub in _subs) {
      sub.cancel();
    }
    _source.close();
  }
}

class _WebSseClient implements SseClient {
  static const _events = [
    'notification_created',
    'order_updated',
    'user_blocked',
    'user_deleted',
  ];

  @override
  Future<SseConnection> connect(
    String url, {
    required void Function(String event, String data) onEvent,
    required void Function() onErrorOrDone,
  }) async {
    final source = html.EventSource(url);
    final subs = <StreamSubscription<html.Event>>[];
    var closed = false;

    for (final eventName in _events) {
      source.addEventListener(eventName, (html.Event e) {
        if (closed) return;
        final msg = e as html.MessageEvent;
        final data = msg.data?.toString() ?? '';
        if (data.isNotEmpty) {
          onEvent(eventName, data);
        }
      });
    }

    subs.add(source.onError.listen((_) {
      if (closed) return;
      closed = true;
      for (final sub in subs) {
        sub.cancel();
      }
      source.close();
      onErrorOrDone();
    }));

    return _WebSseConnection(source, subs);
  }
}

SseClient createPlatformSseClient() => _WebSseClient();
