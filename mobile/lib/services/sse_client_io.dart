import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'sse_client.dart';

class _IoSseConnection implements SseConnection {
  final http.Client _client;
  final StreamSubscription<String>? _sub;

  _IoSseConnection(this._client, this._sub);

  @override
  void close() {
    _sub?.cancel();
    _client.close();
  }
}

class _IoSseClient implements SseClient {
  @override
  Future<SseConnection> connect(
    String url, {
    required void Function(String event, String data) onEvent,
    required void Function() onErrorOrDone,
  }) async {
    final client = http.Client();
    final req = http.Request('GET', Uri.parse(url));
    req.headers['Accept'] = 'text/event-stream';
    req.headers['Cache-Control'] = 'no-cache';

    final streamed = await client.send(req);
    if (streamed.statusCode != 200) {
      client.close();
      throw Exception('SSE HTTP ${streamed.statusCode}');
    }

    var currentEvent = '';
    final dataLines = <String>[];
    var doneNotified = false;

    void notifyDone() {
      if (doneNotified) return;
      doneNotified = true;
      client.close();
      onErrorOrDone();
    }

    final sub = streamed.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
      (line) {
        if (line.isEmpty) {
          if (dataLines.isNotEmpty) {
            onEvent(currentEvent, dataLines.join('\n'));
          }
          currentEvent = '';
          dataLines.clear();
        } else if (line.startsWith('event:')) {
          currentEvent = line.substring(6).trim();
        } else if (line.startsWith('data:')) {
          dataLines.add(line.substring(5).trim());
        }
      },
      onError: (_) => notifyDone(),
      onDone: notifyDone,
      cancelOnError: true,
    );

    return _IoSseConnection(client, sub);
  }
}

SseClient createPlatformSseClient() => _IoSseClient();
