import 'dart:async';
import 'dart:convert';

import 'package:client_app/main.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui_kit/ui_kit.dart';

class MemoryTokens implements TokenStore {
  MemoryTokens([this.token]);
  String? token;

  @override
  Future<String?> read() async => token;
  @override
  Future<void> write(String value) async => token = value;
  @override
  Future<void> clear() async => token = null;
}

/// Just enough of the backend for the client app.
class FakeServer {
  final cars = <Map<String, Object?>>[];
  Map<String, Object?>? request;
  String status = 'searching';
  bool paid = false;
  int? stars;

  /// The live connection, as the app sees it.
  final socket = StreamController<Object?>.broadcast();
  final connections = <(Uri, Map<String, String>)>[];
  void push(Map<String, Object?> message) => socket.add(jsonEncode(message));

  Future<http.Response> handle(http.Request r) async {
    http.Response reply(Object body, [int code = 200]) => http.Response(jsonEncode(body), code);
    switch ('${r.method} ${r.url.path}') {
      case 'POST /v1/auth/otp/request':
        return reply({'ok': true});
      case 'POST /v1/auth/otp/verify':
        return reply({'token': 't', 'user': _user});
      case 'GET /v1/me':
        return reply({'user': _user});
      case 'GET /v1/me/vehicles':
        return reply({'items': cars, 'nextOffset': null});
      case 'POST /v1/me/vehicles':
        cars.add({'id': 'car1', ...jsonDecode(r.body) as Map<String, Object?>});
        return reply(cars.last, 201);
      case 'GET /v1/jobs/current':
        return reply({'jobId': null});
      case 'POST /v1/jobs':
        request = jsonDecode(r.body) as Map<String, Object?>;
        return reply({
          'job': {'id': 'abcd1234'},
        }, 201);
      case 'GET /v1/jobs/abcd1234':
        final accepted = status != 'searching';
        return reply({
          'job': {
            'id': 'abcd1234',
            'status': status,
            'service': 'battery',
            'sos': false,
            'pickup': {'lat': 25.0, 'lng': 51.0},
            'finalPrice': status == 'completed' ? 15000 : null,
            'paid': paid,
            'myStars': stars,
          },
          'other': accepted
              ? {'name': 'Elena', 'phone': '+97412345678', 'truckPlate': 'KRS-214'}
              : null,
        });
      case 'POST /v1/jobs/abcd1234/rating':
        stars = (jsonDecode(r.body) as Map<String, Object?>)['stars']! as int;
        return reply({'stars': stars});
      case 'GET /v1/me/jobs':
        final first = r.url.queryParameters['offset'] == '0';
        return reply({
          'items': [
            {
              'id': first ? 'abcd1234' : 'older',
              'service': first ? 'battery' : 'tow',
              'status': first ? 'completed' : 'cancelled_by_client',
              'createdAt': '2026-12-10T08:00:00.000Z',
              'finalPrice': first ? 15000 : null,
              'myStars': stars,
            },
          ],
          'nextOffset': first ? 1 : null,
        });
      case 'POST /v1/jobs/abcd1234/actions':
        status = 'cancelled_by_client';
        return reply({'job': <String, Object?>{}});
    }
    return reply({'error': 'NOT_FOUND'}, 404);
  }

  static const _user = {'id': 'u', 'phone': '+97455512345'};
}

Widget app(FakeServer server, MemoryTokens tokens, {List<Uri>? opened}) => ProviderScope(
  retry: noRetry,
  overrides: [
    apiProvider.overrideWithValue(
      BreakdownApi(
        ApiClient(
          baseUrl: Uri.parse('https://api.test'),
          tokens: tokens,
          client: MockClient(server.handle),
        ),
        connect: (url, headers) async {
          server.connections.add((url, headers));
          return (messages: server.socket.stream, close: () async {});
        },
      ),
    ),
    locationProvider.overrideWithValue(() async => (lat: 25.0, lng: 51.0)),
    launcherProvider.overrideWithValue((uri) async => opened?.add(uri)),
  ],
  child: const ClientApp(),
);

/// A job on screen keeps polling and animating, so it never "settles".
Future<void> poll(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.tap(find.text(text));
}

void main() {
  testWidgets('logs in, adds a car and requests help', (tester) async {
    final server = FakeServer();
    final tokens = MemoryTokens();
    await tester.pumpWidget(app(server, tokens));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('phone')), '+974 5551 2345');
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('code')), '123456');
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(tokens.token, 't');

    await tapText(tester, 'Add a car to continue');
    await tester.pumpAndSettle();
    for (final (key, value) in [
      ('make', 'Toyota'),
      ('model', 'Camry'),
      ('colour', 'Silver'),
      ('plate', '12345'),
    ]) {
      await tester.enterText(find.byKey(Key(key)), value);
    }
    await tapText(tester, 'Save');
    await tester.pumpAndSettle();

    await tapText(tester, 'Battery jump');
    await tester.pump();
    await tapText(tester, 'Request roadside help');
    await tester.pump();
    await poll(tester);

    expect(server.request, containsPair('service', 'battery'));
    expect(server.request, containsPair('vehicleId', 'car1'));
    expect(find.text('Finding the nearest provider'), findsOneWidget);

    server.status = 'on_the_way';
    await poll(tester);
    expect(find.text('Help is on the way'), findsOneWidget);
    expect(find.text('KRS-214'), findsOneWidget);

    // No waiting for the next poll from here: the live connection brings these.
    expect(server.connections.single.$1, Uri.parse('wss://api.test/v1/jobs/abcd1234/socket'));
    expect(server.connections.single.$2, {'Authorization': 'Bearer t'});
    server.push({'t': 'pos', 'lat': 25.01, 'lng': 51.0});
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('1.1 km away (straight line)'), findsOneWidget);
    server.push({'t': 'eta', 'sec': 350});
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Arriving in about 6 min'), findsOneWidget);

    server.status = 'completed';
    server.push({'t': 'status', 's': 'completed'});
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Pay in cash: 150.00'), findsOneWidget);

    server.paid = true;
    await poll(tester);
    expect(find.text('Payment confirmed'), findsOneWidget);

    await tester.ensureVisible(find.byTooltip('4 of 5 stars'));
    await tester.tap(find.byTooltip('4 of 5 stars'));
    await tester.pump();
    await tapText(tester, 'Send rating');
    await tester.pump();
    await poll(tester);
    expect(server.stars, 4);
    expect(find.text('Thanks for your rating'), findsOneWidget);
  });

  testWidgets('the SOS button offers to call emergency services', (tester) async {
    final opened = <Uri>[];
    await tester.pumpWidget(app(FakeServer(), MemoryTokens('t'), opened: opened));
    await tester.pumpAndSettle();

    await tester.tap(find.text('SOS'));
    await tester.pumpAndSettle();
    expect(find.textContaining('not available yet'), findsOneWidget);
    await tester.tap(find.text('Call 999'));

    expect(opened, [Uri.parse('tel:999')]);
  });

  testWidgets('shows history a page at a time and rates a past job', (tester) async {
    final server = FakeServer();
    await tester.pumpWidget(app(server, MemoryTokens('t')));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(PopupMenuButton<VoidCallback>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('Job completed · 150.00'), findsNothing);
    expect(find.textContaining('150.00'), findsOneWidget);

    await tester.tap(find.text('Load more'));
    await tester.pumpAndSettle();
    expect(find.text('Towing'), findsOneWidget);
    expect(find.text('Load more'), findsNothing);

    await tester.tap(find.text('Battery jump'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('5 of 5 stars'));
    await tester.pump();
    await tester.tap(find.text('Send rating'));
    await tester.pumpAndSettle();
    expect(server.stars, 5);
    expect(find.text('History'), findsOneWidget);
  });
}
