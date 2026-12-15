import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:domain/domain.dart';

/// What the server says on a job's live connection (AGENTS.md §7).
sealed class JobEvent {
  const JobEvent();

  /// Null for message types this version of the app does not know.
  static JobEvent? fromJson(Object? json) => switch (json) {
    {'t': 'status', 's': final String s} => JobStatusEvent(JobStatus.fromWireName(s)),
    {'t': 'pos', 'lat': final num lat, 'lng': final num lng} => ProviderPositionEvent(
      lat.toDouble(),
      lng.toDouble(),
    ),
    {'t': 'eta', 'sec': final num sec} => EtaEvent(Duration(seconds: sec.toInt())),
    _ => null,
  };
}

class JobStatusEvent extends JobEvent {
  const JobStatusEvent(this.status);
  final JobStatus status;

  bool get isFinal => const {
    JobStatus.completed,
    JobStatus.cancelledByClient,
    JobStatus.noProviderFound,
  }.contains(status);
}

class ProviderPositionEvent extends JobEvent {
  const ProviderPositionEvent(this.lat, this.lng);
  final double lat;
  final double lng;
}

class EtaEvent extends JobEvent {
  const EtaEvent(this.eta);
  final Duration eta;
}

/// An open connection. Tests supply their own.
typedef Socket = ({Stream<Object?> messages, Future<void> Function() close});
typedef SocketConnector = Future<Socket> Function(Uri url, Map<String, String> headers);

Future<Socket> connectWebSocket(Uri url, Map<String, String> headers) async {
  final socket = await WebSocket.connect(
    '$url',
    headers: headers,
  ).timeout(const Duration(seconds: 15));
  // Notices a dead mobile connection that never says goodbye.
  socket.pingInterval = const Duration(seconds: 30);
  return (messages: socket.cast<Object?>(), close: () => socket.close());
}

/// Events from `url`, reconnecting with growing pauses until the job is over or the
/// listener cancels. Missed messages do not matter: the server repeats the current
/// state on every connection.
Stream<JobEvent> jobEventStream(
  Uri url,
  Future<Map<String, String>> Function() headers,
  SocketConnector connect,
) {
  late final StreamController<JobEvent> events;
  Socket? socket;
  StreamSubscription<Object?>? messages;
  Timer? retry;
  var attempt = 0;
  var stopped = false;

  Future<void> open() async {
    void again() {
      if (stopped) return;
      retry?.cancel();
      retry = Timer(Duration(seconds: min(15, 1 << min(attempt++, 4))), open);
    }

    try {
      final opened = await connect(url, await headers());
      if (stopped) {
        await opened.close();
        return;
      }
      socket = opened;
      messages = opened.messages.listen(
        (data) {
          Object? json;
          try {
            json = jsonDecode('$data');
          } on FormatException {
            return;
          }
          final event = JobEvent.fromJson(json);
          if (event == null || stopped) return;
          attempt = 0;
          events.add(event);
          if (event is JobStatusEvent && event.isFinal) {
            stopped = true;
            unawaited(events.close());
          }
        },
        onDone: again,
        onError: (Object _) => again(),
        cancelOnError: true,
      );
    } on Exception {
      again();
    }
  }

  events = StreamController<JobEvent>(
    onListen: open,
    onCancel: () {
      stopped = true;
      retry?.cancel();
      unawaited(messages?.cancel());
      unawaited(socket?.close());
    },
  );
  return events.stream;
}
