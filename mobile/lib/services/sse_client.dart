import 'sse_client_stub.dart'
    if (dart.library.html) 'sse_client_web.dart'
    if (dart.library.io) 'sse_client_io.dart' as impl;

abstract class SseConnection {
  void close();
}

abstract class SseClient {
  Future<SseConnection> connect(
    String url, {
    required void Function(String event, String data) onEvent,
    required void Function() onErrorOrDone,
  });
}

SseClient createSseClient() => impl.createPlatformSseClient();
