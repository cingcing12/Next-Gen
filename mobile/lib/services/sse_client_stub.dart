import 'sse_client.dart';

class _StubSseClient implements SseClient {
  @override
  Future<SseConnection> connect(
    String url, {
    required void Function(String event, String data) onEvent,
    required void Function() onErrorOrDone,
  }) {
    throw UnsupportedError('SSE is not supported on this platform');
  }
}

SseClient createPlatformSseClient() => _StubSseClient();
