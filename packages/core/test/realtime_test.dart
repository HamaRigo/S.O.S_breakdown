import 'dart:async';
import 'dart:convert';

import 'package:core/core.dart';
import 'package:test/test.dart';

String status(String s) => jsonEncode({'t': 'status', 's': s});

void main() {
  final url = Uri.parse('wss://api.test/v1/jobs/1/socket');
  Future<Map<String, String>> headers() async => {};

  test('reconnects after a drop, and ends when the job is over', () async {
    final sockets = <StreamController<Object?>>[];
    Future<Socket> connect(Uri url, Map<String, String> headers) async {
      final socket = StreamController<Object?>();
      sockets.add(socket);
      if (sockets.length == 1) {
        socket
          ..add(status('on_the_way'))
          ..add('not json')
          ..add(jsonEncode({'t': 'something new'}));
        unawaited(socket.close());
      } else {
        socket.add(status('completed'));
      }
      return (messages: socket.stream, close: () async {});
    }

    final events = await jobEventStream(url, headers, connect).toList();
    expect(events.map((e) => (e as JobStatusEvent).status), [
      JobStatus.onTheWay,
      JobStatus.completed,
    ]);
    expect(sockets, hasLength(2));
  });

  test('closes the socket when nobody is listening', () async {
    var closed = false;
    final connected = Completer<void>();
    final subscription = jobEventStream(url, headers, (_, _) async {
      connected.complete();
      return (messages: StreamController<Object?>().stream, close: () async => closed = true);
    }).listen((_) {});
    await connected.future;
    await Future<void>.delayed(Duration.zero);
    await subscription.cancel();
    expect(closed, isTrue);
  });
}
